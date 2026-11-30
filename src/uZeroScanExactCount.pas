unit uZeroScanExactCount;

{
  Contagem exata de linhas em segundo plano para o Zero Scan: percorre o
  ficheiro inteiro sem UI e sem indice temporario. O chamador consulta Snapshot
  para progresso e, no fim, substitui a contagem estimada pelo total real.

  Caminho rapido (ANSI/UTF-8): o mesmo pipeline parallel/direct-read do Automatic
  (TryParallelExactLineCount) — so conta, sem gravar temp.txt/ckpt. Fallback MMF
  + ScanBufferForLineFeeds. UTF-16/32 mantem TProgressiveLineScanner.

  Cancelamento via Terminate; ficheiro so leitura com partilha total.
}

interface

uses
  Windows, Classes, SysUtils, SyncObjs, uTextEncoding;

type
  TZeroScanExactCountStatus = (zcsRunning, zcsComplete, zcsCancelled, zcsFailed);

  TZeroScanExactCountSnapshot = record
    Status: TZeroScanExactCountStatus;
    BytesTotal: Int64;
    BytesRead: Int64;
    { Valido apenas com Status = zcsComplete: linhas fisicas do ficheiro
      (um terminador final nao cria linha extra; ficheiro vazio = 0). }
    LineCount: Int64;
    ErrorText: string;
  end;

  TZeroScanExactCountThread = class(TThread)
  private
    FPath: string;
    FKind: TEncodedLineScanKind;
    FMaxBytes: Int64;
    FLock: TCriticalSection;
    FSnapshot: TZeroScanExactCountSnapshot;
    FLineCount: Int64;
    FLastPublishTick: DWORD;
    procedure Publish(const ABytesTotal, ABytesRead: Int64);
    procedure PublishProgress(const ABytesTotal, ABytesRead: Int64);
    procedure SetDone(AStatus: TZeroScanExactCountStatus;
      const ALineCount: Int64; const AError: string);
    function ShouldStop: Boolean;
    procedure CountBytePath(const ATotal: Int64; out ALineCount: Int64);
    procedure CountBytePathMmf(const ATotal: Int64; out ALineCount: Int64);
    procedure CountWidePath(const ATotal: Int64; out ALineCount: Int64);
  protected
    procedure Execute; override;
  public
    { AMaxBytes > 0 limita a contagem ao tamanho capturado na abertura
      (ficheiros em crescimento); <= 0 usa o tamanho atual do ficheiro. }
    constructor Create(const APath: string; AKind: TEncodedLineScanKind;
      const AMaxBytes: Int64);
    destructor Destroy; override;
    function Snapshot: TZeroScanExactCountSnapshot;
    property Path: string read FPath;
  end;

implementation

uses
  uMMF, uLineIndexScan, uProgressiveLineScan, uEolPolicy;

constructor TZeroScanExactCountThread.Create(const APath: string;
  AKind: TEncodedLineScanKind; const AMaxBytes: Int64);
begin
  FLock := TCriticalSection.Create;
  FPath := APath;
  FKind := AKind;
  FMaxBytes := AMaxBytes;
  FSnapshot.Status := zcsRunning;
  FSnapshot.BytesTotal := AMaxBytes;
  FreeOnTerminate := False;
  inherited Create(False);
end;

destructor TZeroScanExactCountThread.Destroy;
begin
  Terminate;
  inherited Destroy;
  FreeAndNil(FLock);
end;

procedure TZeroScanExactCountThread.Publish(const ABytesTotal, ABytesRead: Int64);
begin
  FLock.Acquire;
  try
    FSnapshot.BytesTotal := ABytesTotal;
    FSnapshot.BytesRead := ABytesRead;
  finally
    FLock.Release;
  end;
end;

procedure TZeroScanExactCountThread.PublishProgress(const ABytesTotal, ABytesRead: Int64);
const
  PUBLISH_MIN_MS = 80;
var
  NowTick: DWORD;
begin
  NowTick := GetTickCount;
  if (FLastPublishTick <> 0) and (NowTick - FLastPublishTick < PUBLISH_MIN_MS) and
     (ABytesRead < ABytesTotal) then
    Exit;
  FLastPublishTick := NowTick;
  Publish(ABytesTotal, ABytesRead);
end;

procedure TZeroScanExactCountThread.SetDone(AStatus: TZeroScanExactCountStatus;
  const ALineCount: Int64; const AError: string);
begin
  FLock.Acquire;
  try
    FSnapshot.Status := AStatus;
    FSnapshot.LineCount := ALineCount;
    FSnapshot.ErrorText := AError;
    if AStatus in [zcsComplete, zcsCancelled, zcsFailed] then
      FSnapshot.BytesRead := FSnapshot.BytesTotal;
  finally
    FLock.Release;
  end;
end;

function TZeroScanExactCountThread.Snapshot: TZeroScanExactCountSnapshot;
begin
  FLock.Acquire;
  try
    Result := FSnapshot;
  finally
    FLock.Release;
  end;
end;

function TZeroScanExactCountThread.ShouldStop: Boolean;
begin
  Result := Terminated;
end;

procedure TZeroScanExactCountThread.CountBytePathMmf(const ATotal: Int64;
  out ALineCount: Int64);
const
  SCAN_SLICE_BYTES = 64 * 1024 * 1024;
var
  MMF: TMMFReader;
  TermByte: Byte;
  P: PByte;
  Contiguous: Cardinal;
  AbsOffset, Total: Int64;
  RegionBase, RegionSize, SliceLen: Integer;
  EndsWithTerm: Boolean;
  OnLf: TLineFeedFoundProc;
begin
  ALineCount := 0;
  FLineCount := 0;
  TermByte := LineTermByteForFile(FPath);
  OnLf := procedure(const ALfPos0: Int64)
  begin
    Inc(FLineCount);
  end;
  MMF := TMMFReader.Create(FPath);
  try
    Total := ATotal;
    if (Total <= 0) or (Total > MMF.FileSize) then
      Total := MMF.FileSize;
    AbsOffset := 0;
    FLastPublishTick := 0;
    Publish(Total, 0);
    while (AbsOffset < Total) and (not Terminated) do
    begin
      P := MMF.PtrAt(AbsOffset, 1, Contiguous);
      if (P = nil) or (Contiguous = 0) then
        Break;
      if Contiguous > Cardinal(Total - AbsOffset) then
        Contiguous := Cardinal(Total - AbsOffset);
      if Contiguous > Cardinal(High(Integer)) then
        Contiguous := Cardinal(High(Integer));
      RegionSize := Integer(Contiguous);
      RegionBase := 0;
      while RegionBase < RegionSize do
      begin
        if Terminated then
          Exit;
        SliceLen := RegionSize - RegionBase;
        if SliceLen > SCAN_SLICE_BYTES then
          SliceLen := SCAN_SLICE_BYTES;
        ScanBufferForLineFeeds(PByte(PAnsiChar(P) + RegionBase), SliceLen,
          AbsOffset + Int64(RegionBase), OnLf, TermByte);
        Inc(RegionBase, SliceLen);
        PublishProgress(Total, AbsOffset + Int64(RegionBase));
      end;
      AbsOffset := AbsOffset + Int64(Contiguous);
    end;
    if Terminated then
      Exit;
    EndsWithTerm := False;
    if AbsOffset > 0 then
    begin
      P := MMF.PtrAt(AbsOffset - 1, 1, Contiguous);
      if (P <> nil) and (Contiguous > 0) then
        EndsWithTerm := (P^ = TermByte) or (P^ = 10) or (P^ = 13);
    end;
    if (AbsOffset > 0) and (not EndsWithTerm) then
      Inc(FLineCount);
    Publish(Total, AbsOffset);
    ALineCount := FLineCount;
  finally
    MMF.Free;
  end;
end;

procedure TZeroScanExactCountThread.CountBytePath(const ATotal: Int64;
  out ALineCount: Int64);
var
  TermByte: Byte;
  Total: Int64;
  Workers: Integer;
  UsedParallel: Boolean;
  H: THandle;
  SizeHi, SizeLo: DWORD;
  RealSize: Int64;
  LastByte: Byte;
  N: DWORD;
  OnProgress: TIndexScanProgressEvent;
begin
  ALineCount := 0;
  TermByte := LineTermByteForFile(FPath);

  H := CreateFile(PChar(FPath), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN, 0);
  if H = INVALID_HANDLE_VALUE then
    raise Exception.Create('Cannot open file for exact line count');
  try
    SizeLo := GetFileSize(H, @SizeHi);
    if (SizeLo = $FFFFFFFF) and (GetLastError <> NO_ERROR) then
      raise Exception.Create('GetFileSize failed for exact line count');
    RealSize := (Int64(SizeHi) shl 32) or SizeLo;
  finally
    CloseHandle(H);
  end;

  Total := ATotal;
  if (Total <= 0) or (Total > RealSize) then
    Total := RealSize;
  Publish(Total, 0);
  if Total <= 0 then
    Exit;

  FLastPublishTick := 0;
  OnProgress := procedure(const Scanned: Int64)
  begin
    PublishProgress(Total, Scanned);
  end;

  { Mesmo pipeline do Automatic (direct-read / MMF workers) — so conta linhas. }
  UsedParallel := TryParallelExactLineCount(FPath, Total, ALineCount,
    function: Boolean
    begin
      Result := ShouldStop;
    end,
    OnProgress, Workers, TermByte);

  if Terminated then
  begin
    ALineCount := 0;
    Exit;
  end;

  if UsedParallel then
  begin
    { Ultima linha sem terminador (pipeline conta so o TermByte). }
    H := CreateFile(PChar(FPath), GENERIC_READ,
      FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
      OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN, 0);
    if H <> INVALID_HANDLE_VALUE then
    try
      if Total > 0 then
      begin
        { Delphi SetFilePointerEx DistanceToMove is Int64, not LARGE_INTEGER. }
        if SetFilePointerEx(H, Int64(-1), nil, FILE_END) then
        begin
          N := 0;
          if ReadFile(H, LastByte, 1, N, nil) and (N = 1) then
            if (LastByte <> TermByte) and (LastByte <> 10) and (LastByte <> 13) then
              Inc(ALineCount);
        end;
      end;
    finally
      CloseHandle(H);
    end;
    Publish(Total, Total);
    Exit;
  end;

  CountBytePathMmf(Total, ALineCount);
end;

procedure TZeroScanExactCountThread.CountWidePath(const ATotal: Int64;
  out ALineCount: Int64);
const
  READ_SIZE = 4 * 1024 * 1024;
var
  Source: TFileStream;
  Scanner: TProgressiveLineScanner;
  Buffer: TBytes;
  Total, Remaining: Int64;
  ToRead, N: Integer;
begin
  ALineCount := 0;
  Source := nil;
  Scanner := nil;
  try
    Source := TFileStream.Create(FPath, fmOpenRead or fmShareDenyNone);
    Total := ATotal;
    if (Total <= 0) or (Total > Source.Size) then
      Total := Source.Size;
    Scanner := TProgressiveLineScanner.Create(FKind, High(Integer), nil);
    SetLength(Buffer, READ_SIZE);
    Remaining := Total;
    FLastPublishTick := 0;
    Publish(Total, 0);
    while (Remaining > 0) and not Terminated do
    begin
      ToRead := READ_SIZE;
      if Remaining < ToRead then
        ToRead := Integer(Remaining);
      N := Source.Read(Buffer[0], ToRead);
      if N <= 0 then
        raise EReadError.Create('Unexpected end of source file');
      Scanner.Feed(@Buffer[0], N);
      Dec(Remaining, N);
      PublishProgress(Total, Scanner.BytesRead);
    end;
    if Terminated then
      Exit;
    Scanner.Finish;
    Publish(Total, Scanner.BytesRead);
    ALineCount := Scanner.CompletedLines;
  finally
    Scanner.Free;
    Source.Free;
  end;
end;

procedure TZeroScanExactCountThread.Execute;
var
  Total: Int64;
  LineCount: Int64;
begin
  LineCount := 0;
  try
    Total := FMaxBytes;
    Publish(Total, 0);
    if FKind = elskByte then
      CountBytePath(Total, LineCount)
    else
      CountWidePath(Total, LineCount);
    if Terminated then
      SetDone(zcsCancelled, 0, '')
    else
      SetDone(zcsComplete, LineCount, '');
  except
    on E: Exception do
      SetDone(zcsFailed, 0, E.ClassName + ': ' + E.Message);
  end;
end;

end.
