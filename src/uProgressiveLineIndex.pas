unit uProgressiveLineIndex;

interface

uses
  Windows, Classes, SysUtils, SyncObjs, uTextEncoding;

type
  TProgressiveIndexStatus = (pisRunning, pisComplete, pisCancelled, pisFailed);
  TProgressiveLineState = (plsPending, plsPartial, plsComplete, plsBeyondEnd);

  TProgressiveIndexSnapshot = record
    Status: TProgressiveIndexStatus;
    BytesRead: Int64;
    CompletedLines: Int64;
    CompletedBytes: Int64;
    ErrorText: string;
  end;

function ProgressiveLineStateFromSnapshot(const ASnapshot: TProgressiveIndexSnapshot;
  const ALine0: Int64): TProgressiveLineState;

type
  { Owns a shared read handle and a temporary dense index. Published lines
    always have both byte bounds available without scanning source data on
    the caller's thread. Destroy before modifying the source. }
  TProgressiveLineIndex = class(TThread)
  private
    FSource: THandleStream;
    FSourcePath: string;
    FFileSize: Int64;
    FKind: TEncodedLineScanKind;
    FIndexPath: string;
    FWriteHandle: THandle;
    FReadHandle: THandle;
    FWriter: THandleStream;
    FReader: THandleStream;
    { Shared published offsets (UI may read under FLock). }
    FOffsets: array of Int64;
    FOffsetCount: Integer;
    FFlushedLines: Int64;
    { Indexer-only pending starts: filled during Feed without FLock so the UI
      thread is not blocked on every line. Merged in Publish. }
    FPending: array of Int64;
    FPendingCount: Integer;
    { Large indexer-only Int64 write buffer (SmoothLoading-scale); no FLock. }
    FWriteBuf: array of Int64;
    FWriteBufCount: Integer;
    FUseWriteBuf: Boolean;
    FOffsetTotal: Int64;
    FLock: TCriticalSection;
    FSnapshot: TProgressiveIndexSnapshot;
    FReady: Boolean;
    FCancelRequested: Integer;
    procedure WriteOffset(const ALine0, AOffset0: Int64);
    procedure DrainPending;
    procedure FlushWriteBufDirect;
    procedure FlushSharedToDisk;
    procedure Publish(const ABytes, ALines, AEnd: Int64; AForceFlush: Boolean = False);
    procedure SetStatus(AStatus: TProgressiveIndexStatus; const AError: string);
    function LineStartOf(const ALine0: Int64): Int64;
    procedure ReadCompletedBounds(const ALine0: Int64; out AStart0, AEnd0: Int64);
    procedure ExecuteSequential;
    procedure ExecuteSequentialByteFast;
    function ShouldStop: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(const ASourcePath, ANewIndexPath: string;
      AKind: TEncodedLineScanKind);
    destructor Destroy; override;
    procedure Cancel;
    function Snapshot: TProgressiveIndexSnapshot;
    function MatchesSourceHandle(AHandle: THandle): Boolean;
    function SourceIdentity: TByHandleFileInformation;
    function TryGetLineBounds(const ALine0: Int64;
      out AStart0, AEnd0: Int64): Boolean;
    { Content-only range and source identity for an edit. Requires a complete
      index and the actual source encoding; byte-oriented encodings cannot be
      distinguished by FKind. The BOM and terminator remain outside the range. }
    function TryGetEditableLineBounds(const ALine0: Int64; const AEncoding: string;
      out AStart0, AEnd0: Int64; out AIdentity: TByHandleFileInformation): Boolean;
    { Sparse index as in temp_ckpt.txt: one record every AInterval lines. Requires a
      complete index. AFinalStart >= 0: start of the empty line after the last break. }
    procedure SaveCheckpoints(const AFileName: string; AInterval: Integer;
      const AFinalStart: Int64 = -1);
    { Leaves on disk the index that F5 would have made for the bytes already read, for who
      needs it to grow (Tail). Returns the lines counted as F5 does: breaks + 1. AWrite: date
      of the file when it was read. }
    function SaveAsWorkingIndex(const AWrite: TFileTime): Int64;
    property FileSize: Int64 read FFileSize;
    { Returns a line only when the requested byte has already been scanned. }
    function TryGetLineForByte(const AByte0: Int64; out ALine0: Int64): Boolean;
    { A partial line exposes only its scanned prefix; later lines are pending. }
    function GetLineState(const ALine0: Int64; out AStart0, AEnd0: Int64):
      TProgressiveLineState;
  end;

implementation

uses
  uProgressiveLineScan, uLineIndexScan, uEolPolicy, uMMF, UnConsts, uFastFilePaths,
  uLineLocator;

const
  PROG_OFFSET_BUF_CAP = 65536;
  PROG_PENDING_CAP = 65536;
  { Same scale as SmoothLoading dense buffer: bulk WriteBuffer, no per-line merge. }
  PROG_WRITE_BUF_CAP = (16 * 1024 * 1024) div SizeOf(Int64);
  PROG_FIRST_READ_SIZE = 64 * 1024;
  PROG_READ_SIZE = 16 * 1024 * 1024;
  PROG_SCAN_SLICE_BYTES = 64 * 1024 * 1024;
  PROG_PUBLISH_EVERY_SLICES = 2;

type
  { CreateFile + FILE_FLAG_SEQUENTIAL_SCAN; closes the handle in Destroy. }
  TProgSeqStream = class(THandleStream)
  public
    constructor CreateRead(const APath: string);
    destructor Destroy; override;
  end;

function ProgressiveLineStateFromSnapshot(const ASnapshot: TProgressiveIndexSnapshot;
  const ALine0: Int64): TProgressiveLineState;
begin
  if ALine0 < 0 then
    raise EArgumentOutOfRangeException.Create('Invalid progressive line number');
  if ASnapshot.Status = pisFailed then
    raise EReadError.Create(ASnapshot.ErrorText);
  if ASnapshot.Status = pisCancelled then
    raise EAbort.Create('Progressive indexing was cancelled');
  if ALine0 < ASnapshot.CompletedLines then
    Result := plsComplete
  else if ASnapshot.Status = pisComplete then
    Result := plsBeyondEnd
  else if (ALine0 = ASnapshot.CompletedLines) and
    (ASnapshot.CompletedBytes < ASnapshot.BytesRead) then
    Result := plsPartial
  else
    Result := plsPending;
end;

constructor TProgSeqStream.CreateRead(const APath: string);
var
  H: THandle;
  LongPath: string;
begin
  if (Length(APath) >= 2) and (APath[2] = ':') then
    LongPath := '\\?\' + APath
  else
    LongPath := APath;
  H := CreateFileW(PWideChar(LongPath), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN, 0);
  if H = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  inherited Create(H);
end;

destructor TProgSeqStream.Destroy;
var
  H: THandle;
begin
  H := Handle;
  inherited Destroy;
  if (H <> 0) and (H <> INVALID_HANDLE_VALUE) then
    CloseHandle(H);
end;

constructor TProgressiveLineIndex.Create(const ASourcePath, ANewIndexPath: string;
  AKind: TEncodedLineScanKind);
begin
  inherited Create(False);
  FreeOnTerminate := False;
  FWriteHandle := INVALID_HANDLE_VALUE;
  FReadHandle := INVALID_HANDLE_VALUE;
  FLock := TCriticalSection.Create;
  SetLength(FOffsets, PROG_OFFSET_BUF_CAP);
  SetLength(FPending, PROG_PENDING_CAP);
  SetLength(FWriteBuf, PROG_WRITE_BUF_CAP);
  FOffsetCount := 0;
  FPendingCount := 0;
  FWriteBufCount := 0;
  FUseWriteBuf := False;
  FOffsetTotal := 0;
  FFlushedLines := 0;
  FSourcePath := ASourcePath;
  { DenyNone + SEQUENTIAL_SCAN: coexist with MainUnit and help OS prefetch. }
  FSource := TProgSeqStream.CreateRead(ASourcePath);
  FFileSize := FSource.Size;
  FKind := AKind;
  FWriteHandle := CreateFile(PChar(ANewIndexPath), GENERIC_READ or GENERIC_WRITE,
    FILE_SHARE_READ, nil, CREATE_NEW,
    FILE_ATTRIBUTE_TEMPORARY or FILE_FLAG_SEQUENTIAL_SCAN, 0);
  if FWriteHandle = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  FIndexPath := ANewIndexPath;
  FWriter := THandleStream.Create(FWriteHandle);
  FReadHandle := CreateFile(PChar(FIndexPath), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING,
    FILE_ATTRIBUTE_TEMPORARY or FILE_FLAG_RANDOM_ACCESS, 0);
  if FReadHandle = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  FReader := THandleStream.Create(FReadHandle);
  FSnapshot.Status := pisRunning;
  FReady := True;
end;

destructor TProgressiveLineIndex.Destroy;
begin
  Terminate;
  inherited Destroy;
  FreeAndNil(FWriter);
  FreeAndNil(FReader);
  if FWriteHandle <> INVALID_HANDLE_VALUE then CloseHandle(FWriteHandle);
  if FReadHandle <> INVALID_HANDLE_VALUE then CloseHandle(FReadHandle);
  FreeAndNil(FSource);
  FreeAndNil(FLock);
  if (FIndexPath <> '') and not Windows.DeleteFile(PChar(FIndexPath)) then
    RaiseLastOSError;
end;

function TProgressiveLineIndex.ShouldStop: Boolean;
begin
  Result := Terminated or (InterlockedCompareExchange(FCancelRequested, 0, 0) <> 0);
end;

procedure TProgressiveLineIndex.WriteOffset(const ALine0, AOffset0: Int64);
begin
  { Indexer thread only. Byte-fast path: append to FWriteBuf (no lock), bulk
    WriteBuffer when full — same idea as TBufferedTextWriter.WriteOffsetDirect. }
  if (ALine0 <> FOffsetTotal) or (AOffset0 < 0) or (AOffset0 > FFileSize) then
    raise EStreamError.Create('Invalid progressive line offset');
  if FUseWriteBuf then
  begin
    if FWriteBufCount >= Length(FWriteBuf) then
      FlushWriteBufDirect;
    FWriteBuf[FWriteBufCount] := AOffset0;
    Inc(FWriteBufCount);
    Inc(FOffsetTotal);
    Exit;
  end;
  if FPendingCount >= Length(FPending) then
    DrainPending;
  if FPendingCount >= Length(FPending) then
    raise EStreamError.Create('Progressive pending offset buffer full');
  FPending[FPendingCount] := AOffset0;
  Inc(FPendingCount);
  Inc(FOffsetTotal);
end;

procedure TProgressiveLineIndex.FlushWriteBufDirect;
var
  N: Integer;
begin
  { One WriteBuffer for the whole staging buf. Never merge Int64-by-Int64 under
    FLock (that path caused the ~25s regression). }
  if FWriteBufCount = 0 then Exit;
  N := FWriteBufCount;
  FWriter.WriteBuffer(FWriteBuf[0], N * SizeOf(Int64));
  FLock.Acquire;
  try
    Inc(FFlushedLines, N);
  finally
    FLock.Release;
  end;
  FWriteBufCount := 0;
end;

procedure TProgressiveLineIndex.FlushSharedToDisk;
begin
  FLock.Acquire;
  try
    if FOffsetCount = 0 then Exit;
    FWriter.WriteBuffer(FOffsets[0], FOffsetCount * SizeOf(Int64));
    Inc(FFlushedLines, FOffsetCount);
    FOffsetCount := 0;
  finally
    FLock.Release;
  end;
end;

procedure TProgressiveLineIndex.DrainPending;
var
  I: Integer;
begin
  if FPendingCount = 0 then Exit;
  I := 0;
  FLock.Acquire;
  try
    while I < FPendingCount do
    begin
      if FOffsetCount >= Length(FOffsets) then
      begin
        FWriter.WriteBuffer(FOffsets[0], FOffsetCount * SizeOf(Int64));
        Inc(FFlushedLines, FOffsetCount);
        FOffsetCount := 0;
      end;
      FOffsets[FOffsetCount] := FPending[I];
      Inc(FOffsetCount);
      Inc(I);
    end;
  finally
    FLock.Release;
  end;
  FPendingCount := 0;
end;

procedure TProgressiveLineIndex.Publish(const ABytes, ALines, AEnd: Int64;
  AForceFlush: Boolean);
begin
  if FUseWriteBuf then
  begin
    { Only flush when counts advance or forced — quiet mid-scan updates bytes
      alone so the UI timer does not thrash LineStartOf/ListView I/O. }
    if AForceFlush or (ALines <> FSnapshot.CompletedLines) then
      FlushWriteBufDirect;
  end
  else
  begin
    DrainPending;
    if AForceFlush then
      FlushSharedToDisk;
  end;
  FLock.Acquire;
  try
    FSnapshot.BytesRead := ABytes;
    FSnapshot.CompletedLines := ALines;
    FSnapshot.CompletedBytes := AEnd;
  finally
    FLock.Release;
  end;
end;

procedure TProgressiveLineIndex.SetStatus(AStatus: TProgressiveIndexStatus;
  const AError: string);
begin
  FLock.Acquire;
  try
    FSnapshot.Status := AStatus;
    FSnapshot.ErrorText := AError;
  finally
    FLock.Release;
  end;
end;

function TProgressiveLineIndex.LineStartOf(const ALine0: Int64): Int64;
var
  BufIdx: Integer;
begin
  { Caller holds FLock. Byte-fast path publishes only after FlushWriteBufDirect,
    so completed lines are always on disk (FFlushedLines). }
  if FUseWriteBuf or (ALine0 < FFlushedLines) then
  begin
    if ALine0 >= FFlushedLines then
      raise EStreamError.Create('Progressive line start not flushed');
    FReader.Position := ALine0 * SizeOf(Int64);
    FReader.ReadBuffer(Result, SizeOf(Int64));
  end
  else
  begin
    BufIdx := Integer(ALine0 - FFlushedLines);
    if (BufIdx < 0) or (BufIdx >= FOffsetCount) then
      raise EStreamError.Create('Progressive line start not in buffer');
    Result := FOffsets[BufIdx];
  end;
end;

procedure TProgressiveLineIndex.ExecuteSequentialByteFast;
var
  MMF: TMMFReader;
  P: PByte;
  AbsOffset: Int64;
  ContiguousCard: Cardinal;
  Contiguous: Int64;
  RegionBase, RegionSize, SliceLen: Integer;
  BytesDone, Completed, NextStart, LastPublishBytes: Int64;
  TermByte: Byte;
  OpenLine, FirstPaintDone: Boolean;
begin
  { SmoothLoading-like throughput: MMF + AVX2 + bulk Int64 writes.
    Publish first page, then every ~64MB. UI timer skips ListView I/O on
    bytes-only updates; ItemCount is extrapolated so Page Down works. }
  FUseWriteBuf := True;
  FWriteBufCount := 0;
  TermByte := LineTermByteForFile(FSourcePath);
  Completed := 0;
  NextStart := 0;
  OpenLine := False;
  BytesDone := 0;
  LastPublishBytes := 0;
  FirstPaintDone := False;
  if FFileSize <= 0 then
  begin
    Publish(0, 0, 0, True);
    SetStatus(pisComplete, '');
    Exit;
  end;
  MMF := TMMFReader.Create(FSourcePath);
  try
    AbsOffset := 0;
    while (AbsOffset < FFileSize) and not ShouldStop do
    begin
      P := MMF.PtrAt(AbsOffset, 1, ContiguousCard);
      Contiguous := ContiguousCard;
      if (P = nil) or (Contiguous <= 0) then
        raise EReadError.Create('Unexpected end of source file');
      if Contiguous > FFileSize - AbsOffset then
        Contiguous := FFileSize - AbsOffset;
      RegionSize := Integer(Contiguous);
      RegionBase := 0;
      while (RegionBase < RegionSize) and not ShouldStop do
      begin
        SliceLen := RegionSize - RegionBase;
        if not FirstPaintDone then
        begin
          if SliceLen > PROG_FIRST_READ_SIZE then
            SliceLen := PROG_FIRST_READ_SIZE;
        end
        else if SliceLen > PROG_SCAN_SLICE_BYTES then
          SliceLen := PROG_SCAN_SLICE_BYTES;
        ScanBufferForLineFeeds(P + RegionBase, SliceLen, AbsOffset + RegionBase,
          procedure(const ALfPos0: Int64)
          begin
            if not OpenLine then
            begin
              WriteOffset(Completed, NextStart);
              OpenLine := True;
            end;
            Inc(Completed);
            OpenLine := False;
            NextStart := ALfPos0 + 1;
          end, TermByte);
        Inc(RegionBase, SliceLen);
        BytesDone := AbsOffset + RegionBase;
        if (NextStart < BytesDone) and (not OpenLine) then
        begin
          WriteOffset(Completed, NextStart);
          OpenLine := True;
        end;
        if not FirstPaintDone then
        begin
          Publish(BytesDone, Completed, NextStart, True);
          LastPublishBytes := BytesDone;
          FirstPaintDone := True;
        end
        else if BytesDone - LastPublishBytes >= PROG_SCAN_SLICE_BYTES then
        begin
          Publish(BytesDone, Completed, NextStart, True);
          LastPublishBytes := BytesDone;
        end;
      end;
      Inc(AbsOffset, Contiguous);
    end;
  finally
    MMF.Free;
  end;
  if ShouldStop then
  begin
    SetStatus(pisCancelled, '');
    Exit;
  end;
  if OpenLine or (NextStart < FFileSize) then
  begin
    if not OpenLine then
      WriteOffset(Completed, NextStart);
    Inc(Completed);
  end;
  Publish(FFileSize, Completed, FFileSize, True);
  SetStatus(pisComplete, '');
end;

procedure TProgressiveLineIndex.ExecuteSequential;
var
  Scanner: TProgressiveLineScanner;
  Buffer: TBytes;
  Remaining: Int64;
  N, ToRead: Integer;
  PublishTick: Integer;
begin
  if FKind = elskByte then
  begin
    ExecuteSequentialByteFast;
    Exit;
  end;
  Scanner := nil;
  PublishTick := 0;
  SetLength(Buffer, PROG_READ_SIZE);
  Scanner := TProgressiveLineScanner.Create(FKind, 1,
    procedure(const ALine0, AOffset0: Int64)
    begin
      WriteOffset(ALine0, AOffset0);
    end);
  try
    Remaining := FFileSize;
    FSource.Position := 0;
    while (Remaining > 0) and not ShouldStop do
    begin
      if Scanner.BytesRead = 0 then
        ToRead := PROG_FIRST_READ_SIZE
      else
        ToRead := PROG_READ_SIZE;
      if Remaining < ToRead then ToRead := Integer(Remaining);
      N := FSource.Read(Buffer[0], ToRead);
      if N <= 0 then
        raise EReadError.Create('Unexpected end of source file');
      Scanner.Feed(@Buffer[0], N);
      Dec(Remaining, N);
      Inc(PublishTick);
      Publish(Scanner.BytesRead, Scanner.CompletedLines, Scanner.CompletedBytes,
        PublishTick >= 4);
      if PublishTick >= 4 then
        PublishTick := 0;
    end;
    if ShouldStop then
      SetStatus(pisCancelled, '')
    else
    begin
      Scanner.Finish;
      Publish(Scanner.BytesRead, Scanner.CompletedLines, Scanner.CompletedBytes, True);
      SetStatus(pisComplete, '');
    end;
  finally
    Scanner.Free;
  end;
end;

procedure TProgressiveLineIndex.Execute;
begin
  if not FReady then Exit;
  if ShouldStop then
  begin
    SetStatus(pisCancelled, '');
    Exit;
  end;
  try
    Priority := tpHigher;
    { Sequential scan (AVX2 for byte encodings). Parallel multi-read was removed
      after it contended with ListView source reads and froze the UI. }
    ExecuteSequential;
  except
    on E: Exception do
      SetStatus(pisFailed, E.ClassName + ': ' + E.Message);
  end;
end;

procedure TProgressiveLineIndex.Cancel;
begin
  InterlockedExchange(FCancelRequested, 1);
end;

function TProgressiveLineIndex.Snapshot: TProgressiveIndexSnapshot;
begin
  FLock.Acquire;
  try
    Result := FSnapshot;
    if (Result.Status = pisRunning) and Terminated and Finished then
      Result.Status := pisCancelled;
  finally
    FLock.Release;
  end;
end;

function TProgressiveLineIndex.MatchesSourceHandle(AHandle: THandle): Boolean;
var
  Indexed, Other: TByHandleFileInformation;
begin
  FLock.Acquire;
  try
    if not GetFileInformationByHandle(FSource.Handle, Indexed) then RaiseLastOSError;
    if not GetFileInformationByHandle(AHandle, Other) then RaiseLastOSError;
    Result := (Indexed.dwVolumeSerialNumber = Other.dwVolumeSerialNumber) and
      (Indexed.nFileIndexHigh = Other.nFileIndexHigh) and
      (Indexed.nFileIndexLow = Other.nFileIndexLow);
  finally
    FLock.Release;
  end;
end;

function TProgressiveLineIndex.SourceIdentity: TByHandleFileInformation;
begin
  FLock.Acquire;
  try
    if FSnapshot.Status <> pisComplete then
      raise EInvalidOpException.Create('Progressive index is not complete');
    if not GetFileInformationByHandle(FSource.Handle, Result) then
      RaiseLastOSError;
  finally
    FLock.Release;
  end;
end;

function TProgressiveLineIndex.TryGetLineBounds(const ALine0: Int64;
  out AStart0, AEnd0: Int64): Boolean;
begin
  AStart0 := 0;
  AEnd0 := 0;
  FLock.Acquire;
  try
    Result := (ALine0 >= 0) and (ALine0 < FSnapshot.CompletedLines);
    if Result then
      ReadCompletedBounds(ALine0, AStart0, AEnd0);
  finally
    FLock.Release;
  end;
end;

function TProgressiveLineIndex.TryGetEditableLineBounds(const ALine0: Int64;
  const AEncoding: string; out AStart0, AEnd0: Int64;
  out AIdentity: TByHandleFileInformation): Boolean;
var
  Bom, CR, LF: AnsiString;
  UnitBytes: Integer;

  function BytesMatch(const APosition: Int64; const ABytes: AnsiString): Boolean;
  var
    Buffer: array[0..3] of Byte;
    N: Integer;
  begin
    N := Length(ABytes);
    if (N = 0) or (N > SizeOf(Buffer)) or (APosition < AStart0) or
       (APosition > AEnd0 - N) then Exit(False);
    FSource.Position := APosition;
    FSource.ReadBuffer(Buffer[0], N);
    Result := CompareMem(@Buffer[0], @ABytes[1], N);
  end;

begin
  AStart0 := 0;
  AEnd0 := 0;
  FillChar(AIdentity, SizeOf(AIdentity), 0);
  FLock.Acquire;
  try
    if FSnapshot.Status <> pisComplete then
      raise EInvalidOpException.Create('Progressive index is not complete');
    if Trim(AEncoding) = '' then
      raise EArgumentException.Create('Edit encoding is required');
    if EncodedLineScanKindOf(AEncoding) <> FKind then
      raise EArgumentException.Create('Edit encoding does not match the line index');
    Result := (ALine0 >= 0) and (ALine0 < FSnapshot.CompletedLines);
    if not Result then Exit;
    ReadCompletedBounds(ALine0, AStart0, AEnd0);
    UnitBytes := EncodedLineUnitBytes(FKind);
    if (ALine0 = 0) and IsUnicodeFileEncoding(AEncoding) then
    begin
      Bom := UnicodeTextToFileBytes(#$FEFF, AEncoding);
      if BytesMatch(AStart0, Bom) then
        Inc(AStart0, Length(Bom));
    end;
    CR := UnicodeTextToFileBytes(#13, AEncoding);
    LF := UnicodeTextToFileBytes(#10, AEncoding);
    if ((AEnd0 - UnitBytes) mod UnitBytes = 0) and
       BytesMatch(AEnd0 - UnitBytes, LF) then
    begin
      Dec(AEnd0, UnitBytes);
      if BytesMatch(AEnd0 - UnitBytes, CR) then
        Dec(AEnd0, UnitBytes);
    end
    else if ((AEnd0 - UnitBytes) mod UnitBytes = 0) and
            BytesMatch(AEnd0 - UnitBytes, CR) then
      Dec(AEnd0, UnitBytes);
    if not GetFileInformationByHandle(FSource.Handle, AIdentity) then
      RaiseLastOSError;
  finally
    FLock.Release;
  end;
end;

procedure TProgressiveLineIndex.SaveCheckpoints(const AFileName: string;
  AInterval: Integer; const AFinalStart: Int64);
const
  BLOCK_LINES = 65536;
var
  F: TFileStream;
  M: TMemoryStream;
  Starts: array of Int64;
  Line, Count: Int64;
  I, N: Integer;

  procedure Add(AOfs1: Int64);
  var
    R: array[0..19] of AnsiChar;
    K: Integer;
  begin
    FillChar(R, 18, ' ');
    R[18] := #13;
    R[19] := #10;
    K := 17;
    repeat
      R[K] := AnsiChar(Ord('0') + AOfs1 mod 10);
      AOfs1 := AOfs1 div 10;
      Dec(K);
    until AOfs1 = 0;
    M.WriteBuffer(R, SizeOf(R));
    if M.Size < 1024 * 1024 then Exit;
    F.WriteBuffer(M.Memory^, M.Size);
    M.Clear;
  end;

begin
  if Snapshot.Status <> pisComplete then
    raise EInvalidOpException.Create('Progressive index is not complete');
  Count := Snapshot.CompletedLines;
  M := nil;
  F := TFileStream.Create(AFileName, fmCreate);
  try
    M := TMemoryStream.Create;
    Line := 0;
    { Far apart: one read for each record. Close together: whole blocks. }
    N := 1;
    if AInterval < 64 then N := BLOCK_LINES - BLOCK_LINES mod AInterval;
    SetLength(Starts, N);
    while Line < Count do
    begin
      if N > Count - Line then N := Integer(Count - Line);
      FLock.Acquire;
      try
        { Complete: every start is on disk. }
        FReader.Position := Line * SizeOf(Int64);
        FReader.ReadBuffer(Starts[0], N * SizeOf(Int64));
      finally
        FLock.Release;
      end;
      I := 0;
      while I < N do
      begin
        Add(Starts[I] + 1);
        Inc(I, AInterval);
      end;
      Inc(Line, I);
    end;
    if (AFinalStart >= 0) and (Count mod AInterval = 0) then Add(AFinalStart + 1);
    if M.Size > 0 then F.WriteBuffer(M.Memory^, M.Size);
  finally
    M.Free;
    F.Free;
  end;
end;

function TProgressiveLineIndex.SaveAsWorkingIndex(const AWrite: TFileTime): Int64;
var
  Final: Int64;
  Dense: string;
begin
  Final := -1;
  if FileEndsWithLineBreak(FSourcePath, FFileSize) then Final := FFileSize;
  Result := Snapshot.CompletedLines + Ord(Final >= 0);
  Dense := FastFileExeDirPath(TEMPFILE);
  { Without the meta, half-written indexes are never used. }
  SysUtils.DeleteFile(LineIndexCachePath);
  if FileExists(Dense) and not SysUtils.DeleteFile(Dense) then RaiseLastOSError;
  SaveCheckpoints(FastFileExeDirPath(TEMP_CKPT_FILE), CKPT_INTERVAL, Final);
  { The viewer follows the sparse index byte by byte: wide encodings need every line. }
  if FKind <> elskByte then SaveCheckpoints(Dense, 1, Final);
  SaveWorkingLineIndexMeta(FSourcePath, FFileSize, Result, AWrite);
end;

function TProgressiveLineIndex.TryGetLineForByte(const AByte0: Int64;
  out ALine0: Int64): Boolean;
var
  Lo, Hi, Mid, Start0, End0: Int64;
begin
  Result := False;
  ALine0 := -1;
  FLock.Acquire;
  try
    ProgressiveLineStateFromSnapshot(FSnapshot, 0);
    if (AByte0 < 0) or (AByte0 >= FFileSize) or
       (AByte0 >= FSnapshot.BytesRead) then Exit;
    if AByte0 >= FSnapshot.CompletedBytes then
    begin
      ALine0 := FSnapshot.CompletedLines;
      Exit(True);
    end;
    Lo := 0;
    Hi := FSnapshot.CompletedLines - 1;
    while Lo <= Hi do
    begin
      Mid := Lo + (Hi - Lo) div 2;
      ReadCompletedBounds(Mid, Start0, End0);
      if AByte0 < Start0 then
        Hi := Mid - 1
      else if AByte0 >= End0 then
        Lo := Mid + 1
      else
      begin
        ALine0 := Mid;
        Exit(True);
      end;
    end;
    raise EStreamError.Create('Progressive index does not contain scanned byte');
  finally
    FLock.Release;
  end;
end;

procedure TProgressiveLineIndex.ReadCompletedBounds(const ALine0: Int64;
  out AStart0, AEnd0: Int64);
begin
  if ALine0 > High(Int64) div SizeOf(Int64) then
    raise ERangeError.Create('Line index offset overflow');
  AStart0 := LineStartOf(ALine0);
  if ALine0 + 1 < FSnapshot.CompletedLines then
    AEnd0 := LineStartOf(ALine0 + 1)
  else
    AEnd0 := FSnapshot.CompletedBytes;
  if (AStart0 < 0) or (AEnd0 < AStart0) or
     (AEnd0 > FSnapshot.CompletedBytes) then
    raise EStreamError.Create('Invalid progressive line bounds');
end;

function TProgressiveLineIndex.GetLineState(const ALine0: Int64;
  out AStart0, AEnd0: Int64): TProgressiveLineState;
var
  State: TProgressiveIndexSnapshot;
begin
  AStart0 := 0;
  AEnd0 := 0;
  FLock.Acquire;
  try
    State := FSnapshot;
    if (State.Status = pisRunning) and Terminated and Finished then
      State.Status := pisCancelled;
    Result := ProgressiveLineStateFromSnapshot(State, ALine0);
    case Result of
      plsComplete: ReadCompletedBounds(ALine0, AStart0, AEnd0);
      plsPartial:
        begin
          AStart0 := State.CompletedBytes;
          AEnd0 := State.BytesRead;
        end;
    end;
  finally
    FLock.Release;
  end;
end;

end.
