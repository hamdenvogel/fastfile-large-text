unit uBlockTotals;

{
  Totals of the block scans (log, privacy, text count), kept in fastfile_temp\block_totals so
  that the next query on the same file does not read it again.

  One small file for each source file and kind of count. It holds the counters of each stretch
  of about 64 MB and the rest of the result at the last line break. A query on the same file
  reads only the last line, when it has no line break. When the file only grew, it reads from
  the last line break on.

  When the totals are used:
  - same size and same date: yes, after checking the start and the end of what was counted;
  - larger: only if the start, the end and samples of every stretch are the same as before;
  - anything else, or any doubt: no, and the whole file is scanned.
  A program that changes bytes in the middle, keeps their number, and then appends to the file
  can only be noticed if it touched a sample. FastFile itself calls BlockTotalsDrop when it
  edits a file.

  Personal data: only numbers and file positions are written. The searched text goes neither to
  the file nor to its name: the name and the samples are keyed hashes, and the key is
  protected by Windows for the current user.

  Nothing here may stop a query: every failure ends in a full scan.
}

interface

uses
  Windows, SysUtils, Classes, uBlockLineScan;

type
  { How the last scan of this thread started. For tests. }
  TBlockTotalsUse = (btuNone, btuSame, btuGrown);

  TBlockFileStamp = record
    Size, Time, FileId: Int64;
    Volume: Cardinal;
  end;

  TBlockTotals = record
    Active: Boolean;
    FileName: string;
    Stamp: TBlockFileStamp;
    StartedAt: Int64;
    Use: TBlockTotalsUse;
    { Samples of the whole file before the scan, and the drops made until then. }
    Before: UInt64;
    Drops: Integer;
  end;

{ Before Execute: gives AScanner the saved totals when they fit. }
procedure BlockTotalsBegin(const APath: string; ATerm: Byte; AScanner: TBlockLineScanner;
  out ATotals: TBlockTotals);
{ After an Execute that read everything. }
procedure BlockTotalsEnd(const APath: string; AScanner: TBlockLineScanner;
  const ATotals: TBlockTotals);
{ Forgets every total of the file. }
procedure BlockTotalsDrop(const APath: string);

function BlockTotalsDir: string;
function BlockTotalsLastUse: TBlockTotalsUse;

var
  { Smaller files are read faster than it is worth keeping. High(Int64) turns the totals off. }
  BlockTotalsMinBytes: Int64 = 16 * 1024 * 1024;
  { Limits of the folder; the oldest files go first. }
  BlockTotalsMaxFiles: Integer = 300;
  BlockTotalsMaxBytes: Int64 = 32 * 1024 * 1024;

implementation

uses
  Math, SyncObjs, System.Hash, Generics.Collections, Generics.Defaults, uFastFilePaths;

{$Q-}{$R-}

const
  TOTALS_DIR = 'block_totals';
  TOTALS_EXT = '.fftot';
  KEY_FILE = 'totals.key';
  MAGIC = Int64($31544F5446464646);
  MAX_FILE = 8 * 1024 * 1024;
  MAX_ROWS = 100000;
  MAX_COUNTERS = 1000;
  EDGE_BYTES = 64 * 1024;
  SAMPLE_BYTES = 4096;
  SAMPLES_PER_ROW = 4;
  FNV_START = UInt64($CBF29CE484222325);
  FNV_PRIME = UInt64($100000001B3);

type
  TDataBlob = record
    Size: DWORD;
    Data: PByte;
  end;

function CryptProtectData(const AIn: TDataBlob; ADescr: PWideChar; AEntropy, AReserved,
  APrompt: Pointer; AFlags: DWORD; out AOut: TDataBlob): BOOL; stdcall; external 'crypt32.dll';
function CryptUnprotectData(const AIn: TDataBlob; ADescr: PPWideChar; AEntropy, AReserved,
  APrompt: Pointer; AFlags: DWORD; out AOut: TDataBlob): BOOL; stdcall; external 'crypt32.dll';
function RtlGenRandom(ABuffer: Pointer; ALen: ULONG): Boolean; stdcall;
  external 'advapi32.dll' name 'SystemFunction036';

threadvar
  GLastUse: TBlockTotalsUse;

var
  GLock: TCriticalSection;
  GKey: TBytes;
  GDrops: Integer;

function BlockTotalsLastUse: TBlockTotalsUse;
begin
  Result := GLastUse;
end;

function BlockTotalsDir: string;
begin
  Result := FastFileTempDir + TOTALS_DIR + PathDelim;
end;

function Fnv(AHash: UInt64; P: PByte; ALen: Int64): UInt64;
begin
  Result := AHash;
  while ALen > 0 do
  begin
    Result := (Result xor P^) * FNV_PRIME;
    Inc(P);
    Dec(ALen);
  end;
end;

{ From the open file: the folder entry may be late while another program is writing. }
function ReadStamp(const APath: string; out AStamp: TBlockFileStamp): Boolean;
var
  H: THandle;
  Info: TByHandleFileInformation;
begin
  AStamp := Default(TBlockFileStamp);
  H := CreateFile(PChar(APath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or
    FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then Exit(False);
  try
    Result := GetFileInformationByHandle(H, Info);
  finally
    CloseHandle(H);
  end;
  if not Result then Exit;
  AStamp.Size := (Int64(Info.nFileSizeHigh) shl 32) or Info.nFileSizeLow;
  AStamp.Time := (Int64(Info.ftLastWriteTime.dwHighDateTime) shl 32) or
    Info.ftLastWriteTime.dwLowDateTime;
  AStamp.FileId := (Int64(Info.nFileIndexHigh) shl 32) or Info.nFileIndexLow;
  AStamp.Volume := Info.dwVolumeSerialNumber;
end;

{ --- names ------------------------------------------------------------------------ }

function BytesOfFile(const AFile: string; AMax: Integer): TBytes;
var
  F: TFileStream;
begin
  Result := nil;
  if not FileExists(AFile) then Exit;
  F := TFileStream.Create(AFile, fmOpenRead or fmShareDenyNone);
  try
    if F.Size > AMax then Exit;
    SetLength(Result, F.Size);
    if Result <> nil then
      F.ReadBuffer(Result[0], Length(Result));
  finally
    F.Free;
  end;
end;

{ Written aside and then renamed: nobody sees half a file. }
procedure WriteWhole(const AFile: string; const AData: TBytes);
var
  F: TFileStream;
  Tmp: string;
  Ok: Boolean;
begin
  EnsureFastFileTempSubDir(TOTALS_DIR);
  Tmp := FastFileScratchTempPath('totals');
  Ok := False;
  try
    F := TFileStream.Create(Tmp, fmCreate);
    try
      F.WriteBuffer(AData[0], Length(AData));
    finally
      F.Free;
    end;
    Ok := MoveFileEx(PChar(Tmp), PChar(AFile), MOVEFILE_REPLACE_EXISTING);
  finally
    if not Ok then
      SysUtils.DeleteFile(Tmp);
  end;
end;

function Unblob(var ABlob: TDataBlob): TBytes;
begin
  SetLength(Result, ABlob.Size);
  if ABlob.Size > 0 then
    Move(ABlob.Data^, Result[0], ABlob.Size);
  LocalFree(HLOCAL(ABlob.Data));
end;

{ A CPF has so few values that a plain hash of it could be undone by trying them all. }
function SecretKey: TBytes;
var
  Src, Dst: TDataBlob;
  Data, Key: TBytes;
  Path: string;
begin
  GLock.Enter;
  try
    if GKey <> nil then Exit(GKey);
    Result := nil;
    Path := BlockTotalsDir + KEY_FILE;
    Data := BytesOfFile(Path, 4096);
    if Data <> nil then
    begin
      Src.Size := Length(Data);
      Src.Data := @Data[0];
      { 1: never shows a window. }
      if CryptUnprotectData(Src, nil, nil, nil, nil, 1, Dst) then
        Key := Unblob(Dst);
    end;
    if Length(Key) <> 32 then
    begin
      SetLength(Key, 32);
      if not RtlGenRandom(@Key[0], 32) then Exit;
      Src.Size := 32;
      Src.Data := @Key[0];
      if not CryptProtectData(Src, nil, nil, nil, nil, 1, Dst) then Exit;
      WriteWhole(Path, Unblob(Dst));
    end;
    GKey := Key;
    Result := Key;
  finally
    GLock.Leave;
  end;
end;

function PathPart(const APath: string): string;
begin
  Result := Copy(THashSHA2.GetHashString(AnsiLowerCase(ExpandFileName(APath))), 1, 32);
end;

function TotalsFileName(const APath, AKey: string; ATerm: Byte): string;
var
  Secret, Mac: TBytes;
  Text, Part: string;
  I: Integer;
begin
  Secret := SecretKey;
  if Secret = nil then Exit('');
  { The ANSI code page decides what is a letter and which one is its capital. }
  Text := Format('%d|%d|%s|%s', [ATerm, GetACP, PathPart(APath), AKey]);
  Mac := THashSHA2.GetHMACAsBytes(TEncoding.Unicode.GetBytes(Text), Secret);
  Part := '';
  for I := 0 to 15 do
    Part := Part + IntToHex(Mac[I], 2);
  Result := BlockTotalsDir + PathPart(APath) + '_' + LowerCase(Part) + TOTALS_EXT;
end;

{ --- samples of the source file --------------------------------------------------- }

{ Keyed too: a sample may be as short as one line with a CPF. }
function HashAt(AFile: TStream; AHash: UInt64; const AOfs: Int64; ALen: Integer): UInt64;
var
  Data: TBytes;
begin
  SetLength(Data, SizeOf(AHash) + ALen);
  Move(AHash, Data[0], SizeOf(AHash));
  AFile.Position := AOfs;
  if ALen > 0 then
    AFile.ReadBuffer(Data[SizeOf(AHash)], ALen);
  Data := THashSHA2.GetHMACAsBytes(Data, SecretKey);
  Move(Data[0], Result, SizeOf(Result));
end;

function RowHash(AFile: TStream; const AFrom, AStop: Int64): UInt64;
var
  At, Step: Int64;
begin
  Result := 0;
  Step := Max(Int64(1), BlockTotalsRowBytes div SAMPLES_PER_ROW);
  At := AFrom;
  while At < AStop do
  begin
    Result := HashAt(AFile, Result, At, Integer(Min(Int64(SAMPLE_BYTES), AStop - At)));
    Inc(At, Step);
  end;
end;

{ The start of the file and what comes just before AStop. }
function EdgeHash(AFile: TStream; const AStop: Int64): UInt64;
var
  N: Integer;
begin
  N := Integer(Min(Int64(EDGE_BYTES), AStop));
  Result := HashAt(AFile, 0, 0, N);
  Result := HashAt(AFile, Result, AStop - N, N);
end;

function WholeHash(const APath: string; const ASize: Int64): UInt64;
var
  F: TFileStream;
begin
  F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    Result := RowHash(F, 0, ASize) xor EdgeHash(F, ASize);
  finally
    F.Free;
  end;
end;

{ --- load and save ---------------------------------------------------------------- }

function LoadTotals(const APath: string; AScanner: TBlockLineScanner;
  const ATotals: TBlockTotals): TBlockTotalsUse;
var
  Data: TBytes;
  Mem: TBytesStream;
  Src: TFileStream;
  Rows: TArray<TBlockTotalsRow>;
  Sums: TArray<Int64>;
  Size, Time, Lines, From: Int64;
  Edge, Sum: UInt64;
  I, K, N, C: Integer;
  Use: TBlockTotalsUse;
begin
  Result := btuNone;
  Data := BytesOfFile(ATotals.FileName, MAX_FILE);
  N := Length(Data) - SizeOf(Sum);
  if N <= 0 then Exit;
  Move(Data[N], Sum, SizeOf(Sum));
  if Fnv(FNV_START, @Data[0], N) <> Sum then Exit;
  Src := nil;
  Mem := TBytesStream.Create(Data);
  try
    Mem.Size := N;
    TotalsGet(Mem, MAGIC, MAGIC);
    { A renamed file is not the totals of something else. }
    C := TotalsGet(Mem, 0, 1000);
    if C <> Length(ExtractFileName(ATotals.FileName)) then Exit;
    for I := 1 to C do
      TotalsGet(Mem, Ord(ExtractFileName(ATotals.FileName)[I]), Ord(ExtractFileName(ATotals.FileName)[I]));
    TotalsGet(Mem, BlockTotalsRowBytes, BlockTotalsRowBytes);
    Size := TotalsGet(Mem, 1, High(Int64));
    Time := TotalsGet(Mem, 0, High(Int64));
    if (Size = ATotals.Stamp.Size) and (Time = ATotals.Stamp.Time) then
      Use := btuSame
    else if Size < ATotals.Stamp.Size then
      Use := btuGrown
    else
      Exit;
    Lines := TotalsGet(Mem, 1, High(Int64));
    TotalsGet(Mem, Low(Int64), High(Int64));
    Mem.Position := Mem.Position - SizeOf(Edge);
    Mem.ReadBuffer(Edge, SizeOf(Edge));
    C := TotalsGet(Mem, 0, MAX_COUNTERS);
    N := TotalsGet(Mem, 1, MAX_ROWS);
    SetLength(Rows, N);
    SetLength(Sums, C);
    From := 0;
    for I := 0 to N - 1 do
    begin
      Rows[I].Stop := TotalsGet(Mem, From + 1, Size);
      From := Rows[I].Stop;
      Rows[I].Lines := TotalsGet(Mem, 0, Lines);
      Dec(Lines, Rows[I].Lines);
      SetLength(Rows[I].Counters, C);
      for K := 0 to C - 1 do
      begin
        Rows[I].Counters[K] := TotalsGet(Mem, 0, High(Int64));
        Inc(Sums[K], Rows[I].Counters[K]);
      end;
      Mem.ReadBuffer(Rows[I].Hash, SizeOf(Rows[I].Hash));
    end;
    if Lines <> 0 then Exit;
    for I := 0 to N - 1 do
      Inc(Lines, Rows[I].Lines);

    Src := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    if EdgeHash(Src, From) <> Edge then Exit;
    if Use = btuGrown then
      for I := 0 to N - 1 do
        if RowHash(Src, IfThen(I = 0, Int64(0), Rows[Max(0, I - 1)].Stop), Rows[I].Stop) <>
           Rows[I].Hash then Exit;
    if not AScanner.LoadState(Mem, Src, Sums, Lines, From) then Exit;
    AScanner.Resume(Rows);
    Result := Use;
  finally
    Src.Free;
    Mem.Free;
  end;
end;

{ A write may come right after the last one was seen, with the same date: such a date does not
  tell the file from the one that was read. FAT keeps the date in steps of 2 seconds. }
function DateIsFresh(const ATime, AStartedAt: Int64): Boolean;
var
  Margin: Int64;
begin
  Margin := 1000000;
  if ATime mod 20000000 = 0 then
    Margin := 21000000;
  Result := ATime > AStartedAt - Margin;
end;

procedure Prune;
var
  R: TSearchRec;
  List: TList<TPair<Int64, string>>;
  Sizes: TDictionary<string, Int64>;
  Total: Int64;
  I: Integer;
begin
  List := TList<TPair<Int64, string>>.Create;
  Sizes := TDictionary<string, Int64>.Create;
  try
    Total := 0;
    if FindFirst(BlockTotalsDir + '*' + TOTALS_EXT, faAnyFile, R) = 0 then
    try
      repeat
        List.Add(TPair<Int64, string>.Create((Int64(R.FindData.ftLastWriteTime.dwHighDateTime) shl 32) or
          R.FindData.ftLastWriteTime.dwLowDateTime, R.Name));
        Sizes.AddOrSetValue(R.Name, R.Size);
        Inc(Total, R.Size);
      until FindNext(R) <> 0;
    finally
      SysUtils.FindClose(R);
    end;
    if (List.Count <= BlockTotalsMaxFiles) and (Total <= BlockTotalsMaxBytes) then Exit;
    List.Sort(TComparer<TPair<Int64, string>>.Construct(
      function(const A, B: TPair<Int64, string>): Integer
      begin
        Result := CompareValue(A.Key, B.Key);
      end));
    I := 0;
    while (I < List.Count) and
      ((List.Count - I > BlockTotalsMaxFiles) or (Total > BlockTotalsMaxBytes)) do
    begin
      SysUtils.DeleteFile(BlockTotalsDir + List[I].Value);
      Dec(Total, Sizes[List[I].Value]);
      Inc(I);
    end;
  finally
    Sizes.Free;
    List.Free;
  end;
end;

procedure SaveTotals(const APath: string; AScanner: TBlockLineScanner;
  const ATotals: TBlockTotals);
var
  Rows: TArray<TBlockTotalsRow>;
  Mem: TBytesStream;
  Src: TFileStream;
  After: TBlockFileStamp;
  From, Time: Int64;
  Edge, Sum: UInt64;
  I, K: Integer;
  Name: string;
  Data: TBytes;
begin
  if (AScanner.StateOfs <= 0) or (AScanner.CutCount > 0) then Exit;
  if (ATotals.Use = btuSame) and (AScanner.StateOfs = AScanner.StartOfs) then Exit;
  Rows := Copy(AScanner.Rows);
  if (Rows = nil) or (Length(Rows) > MAX_ROWS) or (Length(Rows[0].Counters) > MAX_COUNTERS) then Exit;
  Src := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    From := 0;
    for I := 0 to High(Rows) do
    begin
      if I >= AScanner.FirstNewRow then
        Rows[I].Hash := RowHash(Src, From, Rows[I].Stop);
      From := Rows[I].Stop;
    end;
    Edge := EdgeHash(Src, From);
  finally
    Src.Free;
  end;

  { Only after the samples were read: they and the counters must be of the same file. }
  if not ReadStamp(APath, After) or (After.FileId <> ATotals.Stamp.FileId) or
     (After.Volume <> ATotals.Stamp.Volume) or (After.Size < AScanner.ScannedSize) then Exit;
  Time := After.Time;
  if After.Size = AScanner.ScannedSize then
  begin
    if (After.Size <> ATotals.Stamp.Size) or (After.Time <> ATotals.Stamp.Time) then Exit;
    if DateIsFresh(Time, ATotals.StartedAt) then
      Time := 0;
  end
  else
  begin
    { It grew meanwhile: good only as the start of a larger file, and only if it was not edited.
      The samples above would be of the edited text and the counters of the old one. After
      btuSame the totals on disk already are that start. }
    if (ATotals.Use = btuSame) or
       (WholeHash(APath, ATotals.Stamp.Size) <> ATotals.Before) then Exit;
    Time := 0;
  end;

  Mem := TBytesStream.Create;
  try
    TotalsPut(Mem, MAGIC);
    Name := ExtractFileName(ATotals.FileName);
    TotalsPut(Mem, Length(Name));
    for I := 1 to Length(Name) do
      TotalsPut(Mem, Ord(Name[I]));
    TotalsPut(Mem, BlockTotalsRowBytes);
    TotalsPut(Mem, AScanner.ScannedSize);
    TotalsPut(Mem, Time);
    TotalsPut(Mem, AScanner.StateLines);
    Mem.WriteBuffer(Edge, SizeOf(Edge));
    TotalsPut(Mem, Length(Rows[0].Counters));
    TotalsPut(Mem, Length(Rows));
    for I := 0 to High(Rows) do
    begin
      TotalsPut(Mem, Rows[I].Stop);
      TotalsPut(Mem, Rows[I].Lines);
      for K := 0 to High(Rows[I].Counters) do
        TotalsPut(Mem, Rows[I].Counters[K]);
      Mem.WriteBuffer(Rows[I].Hash, SizeOf(Rows[I].Hash));
    end;
    if AScanner.State <> nil then
      Mem.WriteBuffer(AScanner.State[0], Length(AScanner.State));
    Sum := Fnv(FNV_START, PByte(Mem.Memory), Mem.Size);
    Mem.WriteBuffer(Sum, SizeOf(Sum));
    if Mem.Size > MAX_FILE then Exit;
    Data := Copy(Mem.Bytes, 0, Mem.Size);
  finally
    Mem.Free;
  end;
  GLock.Enter;
  try
    if GDrops <> ATotals.Drops then Exit;
    WriteWhole(ATotals.FileName, Data);
    Prune;
  finally
    GLock.Leave;
  end;
end;

procedure BlockTotalsBegin(const APath: string; ATerm: Byte; AScanner: TBlockLineScanner;
  out ATotals: TBlockTotals);
var
  Key: string;
  Ft: TFileTime;
begin
  ATotals := Default(TBlockTotals);
  GLastUse := btuNone;
  try
    Key := AScanner.TotalsKey;
    if (Key = '') or not ReadStamp(APath, ATotals.Stamp) or
       (ATotals.Stamp.Size < BlockTotalsMinBytes) then Exit;
    GetSystemTimeAsFileTime(Ft);
    ATotals.StartedAt := (Int64(Ft.dwHighDateTime) shl 32) or Ft.dwLowDateTime;
    ATotals.FileName := TotalsFileName(APath, Key, ATerm);
    if ATotals.FileName = '' then Exit;
    ATotals.Drops := GDrops;
    ATotals.Active := True;
    AScanner.KeepState := True;
    try
      ATotals.Use := LoadTotals(APath, AScanner, ATotals);
    except
      { Damaged totals: the whole file is scanned. }
      on E: Exception do ATotals.Use := btuNone;
    end;
    GLastUse := ATotals.Use;
    if ATotals.Use <> btuSame then
      ATotals.Before := WholeHash(APath, ATotals.Stamp.Size);
  except
    { Folder without access, file that cannot be read...: nothing is kept. }
    on E: Exception do ATotals.Active := False;
  end;
end;

procedure BlockTotalsEnd(const APath: string; AScanner: TBlockLineScanner;
  const ATotals: TBlockTotals);
begin
  if not ATotals.Active then Exit;
  try
    SaveTotals(APath, AScanner, ATotals);
  except
    { Not saved: the next query scans the file. }
    on E: Exception do ;
  end;
end;

procedure BlockTotalsDrop(const APath: string);
var
  R: TSearchRec;
begin
  if Trim(APath) = '' then Exit;
  GLock.Enter;
  try try
    { A scan that is running must not save what it counted before the change. }
    Inc(GDrops);
    if not DirectoryExists(BlockTotalsDir) then Exit;
    if FindFirst(BlockTotalsDir + PathPart(APath) + '_*' + TOTALS_EXT, faAnyFile, R) <> 0 then Exit;
    try
      repeat
        SysUtils.DeleteFile(BlockTotalsDir + R.Name);
      until FindNext(R) <> 0;
    finally
      SysUtils.FindClose(R);
    end;
  except
    { It must not stop the edit that called it. }
    on E: Exception do ;
  end;
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock := TCriticalSection.Create;

finalization
  FreeAndNil(GLock);

end.
