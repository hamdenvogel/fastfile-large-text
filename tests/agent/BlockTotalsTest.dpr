program BlockTotalsTest;

{ G8: totals kept between scans (uBlockTotals). Every answer is compared with a full scan of the
  same file, made with the totals turned off.

  BlockTotalsTest                  all the checks
  BlockTotalsTest enc | grow | bad | stop | rules   one group; enc N: one encoding, from 0
  BlockTotalsTest bench MB [log | privacy | text]   first query without and with totals, second
                                   query, and the file after growing 10 MB }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, Types, uTextEncoding, uFastFilePaths, uBlockLineScan, uBlockTotals,
  uAgentTools, uAgentLogScan, uAgentPrivacyScan, uFastLineEdit;

const
  ENCS: array[0..5] of string = ('ANSI', 'UTF-8', 'UTF-8', 'UTF-16LE', 'UTF-16 BE', 'UTF-32LE');
  BOMS: array[0..5] of RawByteString = ('', '', #$EF#$BB#$BF, #$FF#$FE, #$FE#$FF, #$FF#$FE#0#0);
  EOLS: array[0..2] of string = (#10, #13#10, #13);
  NEVER = High(Int64);
  QUERIES = 8;

var
  Checks, Failures: Integer;
  Dir, F: string;
  Clock: Int64;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  if Failures <= 30 then
    Writeln('FAIL ', AName, '  ', AInfo);
end;

{ --- files ------------------------------------------------------------------------ }

{ A date in the past, different each time: two writes in the same instant are a separate case. }
procedure Touch(const APath: string);
var
  H: THandle;
  Ft: TFileTime;
begin
  Inc(Clock, 30012345);
  Ft.dwLowDateTime := DWORD(Clock and $FFFFFFFF);
  Ft.dwHighDateTime := DWORD(Clock shr 32);
  H := FileOpen(APath, fmOpenReadWrite or fmShareDenyNone);
  SetFileTime(H, nil, nil, @Ft);
  FileClose(H);
end;

procedure Save(const APath: string; const S: RawByteString);
var
  St: TFileStream;
begin
  St := TFileStream.Create(APath, fmCreate);
  try
    if S <> '' then
      St.WriteBuffer(S[1], Length(S));
  finally
    St.Free;
  end;
  Touch(APath);
end;

procedure Append(const APath: string; const S: RawByteString);
var
  St: TFileStream;
begin
  St := TFileStream.Create(APath, fmOpenReadWrite or fmShareDenyNone);
  try
    St.Seek(Int64(0), soEnd);
    if S <> '' then
      St.WriteBuffer(S[1], Length(S));
  finally
    St.Free;
  end;
  Touch(APath);
end;

function Cpf: string;
var
  D: array[1..11] of Integer;
  I, J, S: Integer;
begin
  for I := 1 to 9 do
    D[I] := Random(10);
  for J := 10 to 11 do
  begin
    S := 0;
    for I := 1 to J - 1 do
      Inc(S, D[I] * (J + 1 - I));
    S := 11 - S mod 11;
    if S > 9 then S := 0;
    D[J] := S;
  end;
  Result := '';
  for I := 1 to 11 do
    Result := Result + IntToStr(D[I]);
  if Random(2) = 0 then
    Result := Copy(Result, 1, 3) + '.' + Copy(Result, 4, 3) + '.' + Copy(Result, 7, 3) + '-' + Copy(Result, 10, 2);
end;

function Token: string;
begin
  case Random(16) of
    0, 1: Result := 'ERROR';
    2: Result := 'error';
    3: Result := 'fatal';
    4: Result := 'Warning';
    5: Result := 'warn';
    6: Result := 'errors';
    7: Result := Cpf;
    8: Result := 'maria' + IntToStr(Random(50)) + '@exemplo.com.br';
    9: Result := '(11) 98765-' + IntToStr(1000 + Random(9000));
    10: Result := '4111 1111 1111 1111';
    11: Result := 'a'#$E7#$E3'o';
    12: Result := 'A'#$C7#$C3'O';
    13: Result := '';
  else
    Result := 'info ' + IntToStr(Random(100000));
  end;
end;

function RandomText(ALines: Integer; const AEol: string; AFinal: Boolean): string;
var
  I, K: Integer;
begin
  Result := '';
  for I := 1 to ALines do
  begin
    for K := 1 to Random(4) do
      Result := Result + Token + ' ';
    if (I < ALines) or AFinal then
      Result := Result + AEol
    else
      Result := Result + 'ERR';
  end;
end;

{ --- queries ---------------------------------------------------------------------- }

function LogText(const APath: string; ACancel: PInteger = nil; AState: PInteger = nil;
  AProgress: TAgentScanProgress = nil): string;
var
  L: TStringList;
  R: TLogScanResult;

  function Lv(const S: TLogLevelStat): string;
  begin
    Result := Format(' [%d %d-%d peak %d %d-%d "%s"]', [S.Count, S.FirstLine, S.LastLine,
      S.PeakCount, S.PeakFrom, S.PeakTo, S.PeakText]);
  end;

begin
  L := TStringList.Create;
  R := TLogScanResult.Create;
  try
    L.Add(APath);
    if not AgentLogScan(L, ACancel, R, AProgress, AState) then Exit('cancelled');
    if R.Files.Count = 0 then Exit('not read');
    Result := Format('lines=%d long=%d part=%d', [R.Files[0].Lines, Ord(R.Files[0].LongLine),
      Ord(R.Files[0].Partial)]) + Lv(R.Files[0].Errors) + Lv(R.Files[0].Warnings);
  finally
    R.Free;
    L.Free;
  end;
end;

function PrivText(const APath: string; ACancel: PInteger = nil; AState: PInteger = nil;
  AProgress: TAgentScanProgress = nil): string;
var
  L: TStringList;
  R: TPrivacyScanResult;
  K: TPrivacyKind;
begin
  L := TStringList.Create;
  R := TPrivacyScanResult.Create;
  try
    L.Add(APath);
    if not AgentPrivacyScan(L, ACancel, R, AProgress, AState) then Exit('cancelled');
    if R.Files.Count = 0 then Exit('not read');
    Result := Format('lines=%d long=%d part=%d', [R.Files[0].Lines, Ord(R.Files[0].LongLine),
      Ord(R.Files[0].Partial)]);
    for K := Low(K) to High(K) do
      with R.Files[0].Kinds[K] do
        Result := Result + Format(' [%d %d-%d %s]', [Count, FirstLine, LastLine, string.Join(';', Samples)]);
  finally
    R.Free;
    L.Free;
  end;
end;

function ManyText(const APath: string; const ANeedles: array of string): string;
var
  C: TInt64DynArray;
  L, V: Int64;
begin
  Result := BoolToStr(FastFileCountLineContains(APath, ANeedles, C, L), True) + ' ' + IntToStr(L);
  for V in C do
    Result := Result + ' ' + IntToStr(V);
end;

function Query(AIdx: Integer; const APath: string): string;
var
  L: TStringList;
begin
  case AIdx of
    0: Result := LogText(APath);
    1: Result := PrivText(APath);
    2: Result := AgentToolSearch(APath, 'error', 8, nil);
    3: Result := AgentToolSearch(APath, 'ERROR', 50, nil, True);
    4: Result := AgentToolSearch(APath, 'warn', 3, nil, False, True);
    5: Result := AgentToolSearch(APath, 'A'#$C7#$C3'O', 5, nil);
    6: Result := ManyText(APath, ['warn', 'maria1', '@exemplo']);
  else
    L := TStringList.Create;
    try
      L.Add(APath);
      Result := AgentToolCount(L, 'fatal', 8, nil);
    finally
      L.Free;
    end;
  end;
end;

const
  USE_NAMES: array[TBlockTotalsUse] of string = ('none', 'same', 'grown');

{ All the queries with the totals on; each one against the full scan. }
procedure Ask(const AName: string; AWant: TBlockTotalsUse);
var
  I, Small: Integer;
  Full, Got: string;
  Use: TBlockTotalsUse;
begin
  Small := BlockScanDefaultBytes;
  for I := 0 to QUERIES - 1 do
  begin
    { In one block: quicker, and nothing in common with how the other one is divided. }
    BlockTotalsMinBytes := NEVER;
    BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
    Full := Query(I, F);
    BlockScanDefaultBytes := Small;
    BlockTotalsMinBytes := 0;
    Got := Query(I, F);
    Use := BlockTotalsLastUse;
    Check(Format('%s q%d answer', [AName, I]), Got = Full, sLineBreak + ' got  ' + Got + sLineBreak + ' full ' + Full);
    Check(Format('%s q%d use', [AName, I]), Use = AWant, USE_NAMES[Use] + ' instead of ' + USE_NAMES[AWant]);
  end;
end;

function TotalsFiles: TArray<string>;
var
  R: TSearchRec;
begin
  Result := nil;
  if FindFirst(BlockTotalsDir + '*.fftot', faAnyFile, R) <> 0 then Exit;
  repeat
    Result := Result + [BlockTotalsDir + R.Name];
  until FindNext(R) <> 0;
  SysUtils.FindClose(R);
end;

procedure ClearTotals;
var
  S: string;
begin
  for S in TotalsFiles do
    SysUtils.DeleteFile(S);
end;

function ReadAll(const APath: string): RawByteString;
var
  St: TFileStream;
begin
  St := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, St.Size);
    if Result <> '' then
      St.ReadBuffer(Result[1], Length(Result));
  finally
    St.Free;
  end;
end;

{ --- groups ----------------------------------------------------------------------- }

procedure Encodings;
var
  E, L, Fin, At: Integer;
  Data, More: RawByteString;
  Tag: string;
begin
  for E := 0 to High(ENCS) do
    if (ParamStr(2) = '') or (ParamStr(2) = IntToStr(E)) then
    for L := 0 to High(EOLS) do
      for Fin := 0 to 1 do
      begin
        Tag := Format('%s bom=%d eol=%d final=%d', [ENCS[E], Length(BOMS[E]), L, Fin]);
        RandSeed := 1000 + E * 10 + L * 3 + Fin;
        BlockScanDefaultBytes := 200 + Random(3000);
        BlockTotalsRowBytes := 500 + Random(9000);
        ClearTotals;
        Data := BOMS[E] + UnicodeTextToFileBytes(RandomText(400, EOLS[L], Fin = 1), ENCS[E]);
        Save(F, Data);
        Ask(Tag + ' first', btuNone);
        Ask(Tag + ' second', btuSame);
        { The last line goes on. }
        More := UnicodeTextToFileBytes('OR maria1@exemplo.com' + EOLS[L] +
          RandomText(130, EOLS[L], Fin = 0), ENCS[E]);
        Append(F, More);
        Ask(Tag + ' grown', btuGrown);
        Ask(Tag + ' grown, second', btuSame);
        Data := ReadAll(F);
        { Shorter. }
        Save(F, Copy(Data, 1, Length(Data) div 8 * 4));
        Ask(Tag + ' shrunk', btuNone);
        Save(F, Data);
        { What was counted in the shorter file is the start of this one. }
        Ask(Tag + ' whole again', btuGrown);
        { Same size, one digit or letter changed in the middle. }
        At := Length(Data) div 2;
        while not (Data[At] in ['0'..'9', 'a'..'y']) do
          Inc(At);
        if Data[At] in ['0'..'8'] then
          Data[At] := '9'
        else
          Data[At] := 'z';
        Save(F, Data);
        Ask(Tag + ' changed', btuNone);
        Ask(Tag + ' changed, second', btuSame);
        { Changed and grown: every byte of this small file is in a sample. }
        Data[At] := 'x';
        Save(F, Data + More);
        Ask(Tag + ' changed and grown', btuNone);
        { Another log took its place and is already larger. }
        Save(F, BOMS[E] + UnicodeTextToFileBytes(RandomText(700, EOLS[L], True), ENCS[E]));
        Ask(Tag + ' replaced', btuNone);
      end;
end;

{ Many small steps: the peak of 100 lines crosses the point where the reading goes on. }
procedure Growing;
var
  R, S, I: Integer;
  T: string;
  St: TFileStream;
begin
  for R := 1 to 12 do
  begin
    RandSeed := R;
    ClearTotals;
    BlockScanDefaultBytes := 50 + Random(4000);
    BlockTotalsRowBytes := 300 + Random(6000);
    Save(F, UnicodeTextToFileBytes(RandomText(1 + Random(80), #13#10, True), 'ANSI'));
    Ask(Format('grow %d start', [R]), btuNone);
    for S := 1 to 12 do
    begin
      T := '';
      for I := 1 to Random(60) do
        if Random(3) > 0 then
          T := T + 'x ERROR ' + IntToStr(I) + #13#10
        else
          T := T + 'fine'#13#10;
      { Pieces of a line, a lone CR at the end, and only part of a line. }
      case Random(4) of
        0: T := T + 'half ERR';
        1: T := T + 'WARN'#13;
        2: T := T + '.';
      end;
      if T = '' then
        T := 'y';
      Append(F, UnicodeTextToFileBytes(T, 'ANSI'));
      Ask(Format('grow %d step %d', [R, S]), btuGrown);
    end;
  end;

  { Another program keeps the log open and writes to it. }
  ClearTotals;
  Save(F, UnicodeTextToFileBytes(RandomText(300, #10, True), 'ANSI'));
  Ask('open log start', btuNone);
  St := TFileStream.Create(F, fmOpenReadWrite or fmShareDenyNone);
  try
    St.Seek(Int64(0), soEnd);
    T := 'ERROR while open'#10;
    for I := 1 to 3 do
    begin
      St.WriteBuffer(AnsiString(T)[1], Length(T));
      Ask('open log', btuGrown);
    end;
  finally
    St.Free;
  end;
end;

procedure Damaged;
var
  Good: TArray<string>;
  Datas: TArray<RawByteString>;
  D: RawByteString;
  I, K, N: Integer;
  H: TextFile;
begin
  RandSeed := 5;
  ClearTotals;
  BlockScanDefaultBytes := 1000;
  BlockTotalsRowBytes := 3000;
  Save(F, UnicodeTextToFileBytes(RandomText(300, #10, False), 'ANSI'));
  Ask('damage start', btuNone);
  Good := TotalsFiles;
  Check('one file for each count', Length(Good) = QUERIES, IntToStr(Length(Good)));
  for I := 0 to High(Good) do
    Datas := Datas + [ReadAll(Good[I])];
  for K := 0 to 14 do
  begin
    for I := 0 to High(Good) do
    begin
      D := Copy(Datas[I], 1, MaxInt);
      N := 1 + Random(Length(D));
      case K of
        0: D := '';
        1: D := 'x';
        2: SetLength(D, Length(D) - 1);
        3: SetLength(D, Length(D) div 2);
        4: D := D + #0;
        5: D := StringOfChar(AnsiChar(#255), 5000);
        6: D := Datas[(I + 1) mod Length(Datas)];  { good, but of another count }
      else
        D[N] := AnsiChar(Ord(D[N]) xor (1 shl Random(8)));
      end;
      Save(Good[I], D);
    end;
    Ask('damage ' + IntToStr(K), btuNone);
    Ask('repaired ' + IntToStr(K), btuSame);
  end;

  { Not even the folder can be used. }
  ClearTotals;
  SysUtils.DeleteFile(BlockTotalsDir + 'totals.key');
  if RemoveDir(BlockTotalsDir) then
  begin
    AssignFile(H, ExcludeTrailingPathDelimiter(BlockTotalsDir));
    Rewrite(H);
    CloseFile(H);
    try
      Ask('no folder', btuNone);
      Ask('no folder, second', btuNone);
    finally
      SysUtils.DeleteFile(ExcludeTrailingPathDelimiter(BlockTotalsDir));
    end;
  end
  else
    Check('folder removed', False);
  Ask('folder back', btuNone);
  Ask('folder back, second', btuSame);
end;

{ The block of WriteBig in BlockScanTest. }
function LogChunk: RawByteString;
var
  SB: TStringBuilder;
  N: Integer;
begin
  RandSeed := 77;
  SB := TStringBuilder.Create;
  try
    for N := 1 to 50000 do
    begin
      if N mod 20 = 0 then
        SB.AppendFormat('2026-12-25 10:%.2d:%.2d ERROR order %d failed: timeout waiting for the service', [N mod 60, N div 60 mod 60, N])
      else if N mod 33 = 0 then
        SB.AppendFormat('2026-12-25 10:%.2d:%.2d WARN client %s user%d@exemplo.com slow', [N mod 60, N div 60 mod 60, Cpf, N])
      else
        SB.AppendFormat('2026-12-25 10:%.2d:%.2d INFO request %d done, user=%d, bytes=%d', [N mod 60, N div 60 mod 60, N, N * 7 mod 9999, N * 31]);
      SB.Append(#13#10);
    end;
    Result := RawByteString(SB.ToString);
  finally
    SB.Free;
  end;
end;

procedure WriteBig(const APath: string; AMB: Integer; AAppend: Boolean = False);
var
  St: TFileStream;
  S, L: RawByteString;
  I: Integer;
  Target, Done: Int64;
begin
  S := LogChunk;
  Target := Int64(AMB) * 1048576;
  if AAppend then
    St := TFileStream.Create(APath, fmOpenReadWrite or fmShareDenyNone)
  else
    St := TFileStream.Create(APath, fmCreate);
  try
    St.Seek(Int64(0), soEnd);
    Done := 0;
    I := 0;
    while Done < Target do
    begin
      Inc(I);
      L := RawByteString(Format('chunk %d', [I])) + #13#10;
      St.WriteBuffer(L[1], Length(L));
      St.WriteBuffer(S[1], Length(S));
      Inc(Done, Length(S) + Length(L));
    end;
  finally
    St.Free;
  end;
  Touch(APath);
end;

{ Called from the progress of a scan. AMode: see Stops. }
procedure ChangeFile(AMode: Integer);
const
  TEXT: RawByteString = 'ERROR new'#13#10;
var
  H: THandle;
  Info: TByHandleFileInformation;
  Res: TFastEditResult;
  St: TFileStream;
begin
  if AMode = 4 then
  begin
    H := FileOpen(F, fmOpenRead or fmShareDenyNone);
    GetFileInformationByHandle(H, Info);
    FileClose(H);
    { Same size, where no sample reaches: only BlockTotalsDrop can tell. }
    FastEditByteRange(F, 5000000, 5000014, ' ERROR edited ', Info, Res, nil, nil);
  end;
  St := TFileStream.Create(F, fmOpenReadWrite or fmShareDenyNone);
  try
    if AMode = 3 then
    begin
      St.Position := 4 * 1024 * 1024;
      St.WriteBuffer(#1#1#1#1#1, 5);
    end;
    St.Seek(Int64(0), soEnd);
    St.WriteBuffer(TEXT[1], Length(TEXT));
  finally
    St.Free;
  end;
end;

procedure Stops;
var
  Cancel, State, K, Mode: Integer;
  Got, Wanted: string;
  Progress: TAgentScanProgress;
  Before: RawByteString;
  Done: Boolean;

  function Run: string;
  begin
    if K = 0 then
      Result := LogText(F, @Cancel, @State, Progress)
    else
      Result := PrivText(F, @Cancel, @State, Progress);
  end;

begin
  BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
  BlockTotalsRowBytes := 8 * 1024 * 1024;
  Progress :=
    procedure(const APath: string; AIndex, ATotal, APercent: Integer)
    begin
      if APercent < 1 then Exit;
      if Mode = 1 then Cancel := 1
      else if Mode = 2 then State := SCAN_STATE_STOP
      else if (Mode >= 3) and not Done then
      begin
        Done := True;
        ChangeFile(Mode);
      end;
    end;
  WriteBig(F, 200);
  for K := 0 to 1 do
  begin
    ClearTotals;
    Mode := 0;
    Cancel := 0;
    State := SCAN_STATE_RUNNING;
    BlockTotalsMinBytes := NEVER;
    Wanted := Run;
    BlockTotalsMinBytes := 0;
    for Mode := 1 to 2 do
    begin
      Cancel := 0;
      State := SCAN_STATE_RUNNING;
      Got := Run;
      if Mode = 1 then
        Check('cancelled', Got = 'cancelled', Got)
      else
        Check('partial', Pos('part=1', Got) > 0, Got);
      Check('nothing kept', Length(TotalsFiles) = 0);
    end;
    Mode := 0;
    Cancel := 0;
    State := SCAN_STATE_RUNNING;
    Got := Run;
    Check('full after a stop', Got = Wanted, Got);
    Check('kept', Length(TotalsFiles) = 1);
  end;

  { Stopped while reading only what is new: the old totals stay as they were. }
  ClearTotals;
  LogText(F);
  Before := ReadAll(TotalsFiles[0]);
  WriteBig(F, 150, True);
  K := 0;
  Mode := 1;
  Cancel := 0;
  State := SCAN_STATE_RUNNING;
  Check('cancelled in the new part', Run = 'cancelled');
  Check('totals untouched', ReadAll(TotalsFiles[0]) = Before);
  Mode := 0;
  Cancel := 0;
  Got := Run;
  Check('then grown', BlockTotalsLastUse = btuGrown);
  BlockTotalsMinBytes := NEVER;
  Check('then right', Got = Run);

  { Changed while it is being read. What that scan answers does not matter; the next one does.
    3: another program changes a sampled byte and appends. 4: FastFile edits a line
    and another program appends.
    5: another program only appends, which keeps the totals good. }
  for Mode := 3 to 5 do
  begin
    ClearTotals;
    Done := False;
    BlockTotalsMinBytes := 0;
    Run;
    Check('changed during the scan', Done);
    Got := Run;
    Check(Format('mode %d use', [Mode]), (BlockTotalsLastUse = btuGrown) = (Mode = 5),
      USE_NAMES[BlockTotalsLastUse]);
    BlockTotalsMinBytes := NEVER;
    Check(Format('mode %d answer', [Mode]), Got = Run, Got);
  end;
end;

procedure Rules;
var
  Data, All: RawByteString;
  S, T: string;
  Info: TByHandleFileInformation;
  H: THandle;
  Res: TFastEditResult;
  I, At: Integer;
  Ft: TFileTime;

  procedure NotThere(const AText: string);
  begin
    Check('not on disk: ' + AText, (Pos(RawByteString(AText), All) = 0) and
      (Pos(UnicodeTextToFileBytes(AText, 'UTF-16LE'), All) = 0));
  end;

begin
  ClearTotals;
  BlockScanDefaultBytes := 1000;
  BlockTotalsRowBytes := 4000;
  RandSeed := 9;

  { Nothing readable about the file or the search is written. }
  Save(F, 'ERROR joana.prado@exemplo.com 529.982.247-25 secretword'#10'WARN 52998224725'#10'x'#10);
  Ask('private', btuNone);
  T := AgentToolSearch(F, '529.982.247-25', 5, nil);
  T := AgentToolSearch(F, 'joana.prado', 5, nil, True);
  T := AgentToolSearch(F, 'secretword', 5, nil, False, True);
  All := '';
  for S in TotalsFiles do
    All := All + RawByteString(ExtractFileName(S)) + ReadAll(S);
  Check('kept something', Length(TotalsFiles) = QUERIES + 3, IntToStr(Length(TotalsFiles)));
  for S in TArray<string>.Create('joana', 'prado', 'exemplo', '529.982', '52998224725',
    '247-25', 'secret', 'ERROR', 'WARN', '***', 'case.log') do
    NotThere(S);

  { Fewer samples kept than asked now, and the other way round. }
  ClearTotals;
  Save(F, UnicodeTextToFileBytes(RandomText(900, #10, True), 'ANSI'));
  BlockTotalsMinBytes := 0;
  ManyText(F, ['error']);
  S := AgentToolSearch(F, 'error', 50, nil);
  Check('count without samples does not serve', BlockTotalsLastUse = btuNone);
  T := AgentToolSearch(F, 'error', 2, nil);
  Check('fewer samples', BlockTotalsLastUse = btuSame);
  BlockTotalsMinBytes := NEVER;
  Check('fewer samples answer', T = AgentToolSearch(F, 'error', 2, nil));
  Check('50 samples answer', S = AgentToolSearch(F, 'error', 50, nil));
  BlockTotalsMinBytes := 0;
  ManyText(F, ['error']);
  Check('count from the kept samples', BlockTotalsLastUse = btuSame);

  { A line cut at 16 MB: not a complete count. }
  ClearTotals;
  BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
  Data := 'ERROR first'#10 + StringOfChar(AnsiChar('a'), FASTFILE_MAX_RAW_LINE_BYTES + 5);
  Save(F, Data + #10'WARN last'#10);
  Ask('cut line', btuNone);
  Ask('cut line, second', btuNone);
  Save(F, Data);
  Ask('cut last line', btuNone);
  Check('cut line not kept', Length(TotalsFiles) = 0);
  { No line break at all, and an empty file. }
  Save(F, 'ERROR alone');
  Ask('no line break', btuNone);
  Append(F, ' more'#10);
  Ask('first line break', btuNone);
  Save(F, '');
  Ask('empty', btuNone);

  { Changed right after it was read, with the date it already had. }
  BlockScanDefaultBytes := 1000;
  ClearTotals;
  Data := UnicodeTextToFileBytes(RandomText(200, #10, True) + 'ERROR'#10, 'ANSI');
  Save(F, Data);
  GetSystemTimeAsFileTime(Ft);
  H := FileOpen(F, fmOpenReadWrite or fmShareDenyNone);
  SetFileTime(H, nil, nil, @Ft);
  Ask('fresh date', btuNone);
  Data[Length(Data) - 1] := 'x';
  FileSeek(H, 0, 0);
  FileWrite(H, Data[1], Length(Data));
  SetFileTime(H, nil, nil, @Ft);
  FileClose(H);
  Ask('same fresh date', btuNone);

  { Edited by FastFile where no sample reaches, then grown by another program. }
  ClearTotals;
  BlockTotalsRowBytes := 400000;
  SetLength(Data, 0);
  for I := 1 to 60000 do
    Data := Data + 'line fine'#10;
  Save(F, Data);
  Ask('edit start', btuNone);
  At := 50000;
  H := FileOpen(F, fmOpenRead or fmShareDenyNone);
  GetFileInformationByHandle(H, Info);
  FileClose(H);
  FastEditByteRange(F, At, At + 10, 'an ERROR.'#10, Info, Res, nil, nil);
  Check('edited', Copy(ReadAll(F), At + 1, 9) = 'an ERROR.');
  Append(F, 'ERROR new'#10);
  Ask('edited and grown', btuNone);

  { Changed by another program far from both ends, in a sample, and grown. }
  Ask('sample start', btuSame);
  H := FileOpen(F, fmOpenReadWrite or fmShareDenyNone);
  FileSeek(H, Int64(200010), 0);
  FileWrite(H, AnsiString('an ERROR.')[1], 9);
  FileClose(H);
  Append(F, 'ERROR new'#10);
  Ask('sample changed and grown', btuNone);

  { The folder does not grow without limit. }
  ClearTotals;
  BlockTotalsMaxFiles := 5;
  for I := 1 to 20 do
    ManyText(F, ['needle' + IntToStr(I)]);
  Check('limit of files', Length(TotalsFiles) = 5, IntToStr(Length(TotalsFiles)));
  ManyText(F, ['needle20']);
  Check('the last one stays', BlockTotalsLastUse = btuSame);
  BlockTotalsMaxFiles := 300;
  BlockTotalsMaxBytes := 2000;
  ManyText(F, ['needle21']);
  At := 0;
  for S in TotalsFiles do
    Inc(At, Length(ReadAll(S)));
  Check('limit of bytes', (At > 0) and (At <= 2000), IntToStr(At));
  BlockTotalsMaxBytes := 32 * 1024 * 1024;

  { Small files are not kept. }
  ClearTotals;
  BlockTotalsMinBytes := Length(Data) * 2;
  ManyText(F, ['line']);
  Check('small file', Length(TotalsFiles) = 0);
end;

procedure Bench(AMB: Integer; const AWhat: string);
const
  NAMES: array[0..2] of string = ('log', 'privacy', 'text');
var
  K: Integer;
  T, Freq: Int64;
  Off, On_, Second, Grown, GrownFull: string;

  function Run: string;
  begin
    QueryPerformanceCounter(T);
    case K of
      0: Result := LogText(F);
      1: Result := PrivText(F);
    else
      Result := AgentToolSearch(F, 'ERROR', 8, nil);
    end;
  end;

  procedure Say(const AText: string);
  var
    Now_: Int64;
  begin
    QueryPerformanceCounter(Now_);
    Writeln(Format('%-8s %-34s %9.1f ms  %s', [NAMES[K], AText, (Now_ - T) * 1000 / Freq,
      USE_NAMES[BlockTotalsLastUse]]));
    Flush(Output);
  end;

begin
  QueryPerformanceFrequency(Freq);
  BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
  BlockTotalsRowBytes := 64 * 1024 * 1024;
  WriteBig(F, AMB);
  for K := 0 to 2 do
  begin
    if (AWhat <> '') and (AWhat <> NAMES[K]) then Continue;
    ClearTotals;
    BlockTotalsMinBytes := NEVER;
    Off := Run;
    Say('first, totals off');
    BlockTotalsMinBytes := 16 * 1024 * 1024;
    On_ := Run;
    Say('first, totals on');
    Second := Run;
    Say('second');
    WriteBig(F, 10, True);
    Grown := Run;
    Say('grown by 10 MB');
    BlockTotalsMinBytes := NEVER;
    GrownFull := Run;
    Say('grown, full scan');
    Check('bench first', On_ = Off);
    Check('bench second', Second = Off);
    Check('bench grown', Grown = GrownFull, Grown + ' / ' + GrownFull);
    Writeln('  totals on disk: ', Length(ReadAll(TotalsFiles[0])), ' bytes');
  end;
end;

procedure Clean;
begin
  SysUtils.DeleteFile(F);
  RemoveDir(Dir);
  ClearTotals;
  SysUtils.DeleteFile(BlockTotalsDir + 'totals.key');
  RemoveDir(BlockTotalsDir);
end;

function Wants(const AName: string): Boolean;
begin
  Result := (ParamStr(1) = '') or (ParamStr(1) = AName);
end;

begin
  Dir := ExtractFilePath(ParamStr(0)) + 'g8totals_' + IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(Dir);
  F := Dir + 'case.log';
  Clock := 133800000000000000;
  try
    try
      if ParamStr(1) = 'bench' then
        Bench(StrToIntDef(ParamStr(2), 256), ParamStr(3))
      else
      begin
        if Wants('enc') then Encodings;
        if Wants('grow') then Growing;
        if Wants('bad') then Damaged;
        if Wants('stop') then Stops;
        if Wants('rules') then Rules;
      end;
    except
      on E: Exception do
      begin
        Inc(Failures);
        Writeln('EXC ', E.ClassName, ' ', E.Message);
      end;
    end;
  finally
    Clean;
  end;
  Writeln(Format('BlockTotalsTest: %d checks, %d failures', [Checks, Failures]));
  if Failures > 0 then Halt(1);
end.
