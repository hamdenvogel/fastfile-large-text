program BlockScanTest;

{ G6: the log and the privacy scans on the parallel block reader must find the same as the
  sequential ones. ref\uOldLogScan.pas and ref\uOldPrivacyScan.pas are copies of the code
  before G6; they are the reference for the results and for the timing (run without their
  time limit).

  BlockScanTest                  all the checks
  BlockScanTest edge | enc | stop   one group
  BlockScanTest bench MB [new]   times both on a generated log; new = without the old ones
  BlockScanTest many N           times both on N small files }

{$APPTYPE CONSOLE}

uses
  Windows, PsAPI, SysUtils, Classes, uTextEncoding, uFastFilePaths, uBlockLineScan,
  uBlockTotals, uAgentLogScan, uAgentPrivacyScan,
  uOldLogScan in '..\agent\ref\uOldLogScan.pas',
  uOldPrivacyScan in '..\agent\ref\uOldPrivacyScan.pas';

const
  ENCS: array[0..5] of string = ('ANSI', 'UTF-8', 'UTF-8', 'UTF-16LE', 'UTF-16BE', 'UTF-32LE');
  BOMS: array[0..5] of RawByteString = ('', '', #$EF#$BB#$BF, #$FF#$FE, #$FE#$FF, #$FF#$FE#0#0);
  EOLS: array[0..2] of string = (#10, #13#10, #13);

var
  Checks, Failures: Integer;
  Dir: string;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  if Failures <= 40 then
    Writeln('FAIL ', AName, '  ', AInfo);
end;

function OldLogText(R: uOldLogScan.TLogScanResult): string;

  function Lv(const S: uOldLogScan.TLogLevelStat): string;
  begin
    Result := Format('[%d %d-%d peak %d %d-%d "%s"]', [S.Count, S.FirstLine, S.LastLine,
      S.PeakCount, S.PeakFrom, S.PeakTo, S.PeakText]);
  end;

var
  I: Integer;
begin
  Result := Format('notread=%d e=%d w=%d', [R.NotRead, R.TotalErrors, R.TotalWarnings]);
  for I := 0 to R.Files.Count - 1 do
    Result := Result + Format('|%s lines=%d long=%d part=%d %s %s', [ExtractFileName(R.Files[I].Path),
      R.Files[I].Lines, Ord(R.Files[I].LongLine), Ord(R.Files[I].Partial),
      Lv(R.Files[I].Errors), Lv(R.Files[I].Warnings)]);
end;

function NewLogText(R: uAgentLogScan.TLogScanResult): string;

  function Lv(const S: uAgentLogScan.TLogLevelStat): string;
  begin
    Result := Format('[%d %d-%d peak %d %d-%d "%s"]', [S.Count, S.FirstLine, S.LastLine,
      S.PeakCount, S.PeakFrom, S.PeakTo, S.PeakText]);
  end;

var
  I: Integer;
begin
  Result := Format('notread=%d e=%d w=%d', [R.NotRead, R.TotalErrors, R.TotalWarnings]);
  for I := 0 to R.Files.Count - 1 do
    Result := Result + Format('|%s lines=%d long=%d part=%d %s %s', [ExtractFileName(R.Files[I].Path),
      R.Files[I].Lines, Ord(R.Files[I].LongLine), Ord(R.Files[I].Partial),
      Lv(R.Files[I].Errors), Lv(R.Files[I].Warnings)]);
end;

function OldPrivText(R: uOldPrivacyScan.TPrivacyScanResult): string;
var
  I: Integer;
  K: uOldPrivacyScan.TPrivacyKind;
begin
  Result := Format('notread=%d', [R.NotRead]);
  for I := 0 to R.Files.Count - 1 do
  begin
    Result := Result + Format('|%s lines=%d long=%d part=%d', [ExtractFileName(R.Files[I].Path),
      R.Files[I].Lines, Ord(R.Files[I].LongLine), Ord(R.Files[I].Partial)]);
    for K := Low(K) to High(K) do
      with R.Files[I].Kinds[K] do
        Result := Result + Format(' [%d %d-%d %s]', [Count, FirstLine, LastLine, string.Join(';', Samples)]);
  end;
end;

function NewPrivText(R: uAgentPrivacyScan.TPrivacyScanResult): string;
var
  I: Integer;
  K: uAgentPrivacyScan.TPrivacyKind;
begin
  Result := Format('notread=%d', [R.NotRead]);
  for I := 0 to R.Files.Count - 1 do
  begin
    Result := Result + Format('|%s lines=%d long=%d part=%d', [ExtractFileName(R.Files[I].Path),
      R.Files[I].Lines, Ord(R.Files[I].LongLine), Ord(R.Files[I].Partial)]);
    for K := Low(K) to High(K) do
      with R.Files[I].Kinds[K] do
        Result := Result + Format(' [%d %d-%d %s]', [Count, FirstLine, LastLine, string.Join(';', Samples)]);
  end;
end;

function OldLog(L: TStrings): string;
var
  R: uOldLogScan.TLogScanResult;
begin
  R := uOldLogScan.TLogScanResult.Create;
  try
    if not uOldLogScan.AgentLogScan(L, nil, R, nil, 0) then Exit('cancelled');
    Result := OldLogText(R);
  finally
    R.Free;
  end;
end;

function NewLog(L: TStrings): string;
var
  R: uAgentLogScan.TLogScanResult;
begin
  R := uAgentLogScan.TLogScanResult.Create;
  try
    if not uAgentLogScan.AgentLogScan(L, nil, R) then Exit('cancelled');
    Result := NewLogText(R);
  finally
    R.Free;
  end;
end;

function OldPriv(L: TStrings): string;
var
  R: uOldPrivacyScan.TPrivacyScanResult;
begin
  R := uOldPrivacyScan.TPrivacyScanResult.Create;
  try
    if not uOldPrivacyScan.AgentPrivacyScan(L, nil, R, nil, 0) then Exit('cancelled');
    Result := OldPrivText(R);
  finally
    R.Free;
  end;
end;

function NewPriv(L: TStrings): string;
var
  R: uAgentPrivacyScan.TPrivacyScanResult;
begin
  R := uAgentPrivacyScan.TPrivacyScanResult.Create;
  try
    if not uAgentPrivacyScan.AgentPrivacyScan(L, nil, R) then Exit('cancelled');
    Result := NewPrivText(R);
  finally
    R.Free;
  end;
end;

procedure Save(const APath: string; const S: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(APath, fmCreate);
  try
    if S <> '' then
      F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

procedure Compare(const AName: string; const AData: RawByteString; const ABlocks: array of Integer);
var
  L: TStringList;
  Lo, Pr, A: string;
  B: Integer;
begin
  L := TStringList.Create;
  try
    L.Add(Dir + 'case.log');
    Save(L[0], AData);
    Lo := OldLog(L);
    Pr := OldPriv(L);
    for B in ABlocks do
    begin
      BlockScanDefaultBytes := B;
      A := NewLog(L);
      Check(Format('%s log block=%d', [AName, B]), A = Lo, sLineBreak + ' new ' + A + sLineBreak + ' old ' + Lo);
      A := NewPriv(L);
      Check(Format('%s privacy block=%d', [AName, B]), A = Pr, sLineBreak + ' new ' + A + sLineBreak + ' old ' + Pr);
    end;
  finally
    BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
    L.Free;
  end;
end;

function Digits(N: Integer): string;
begin
  Result := '';
  while Length(Result) < N do
    Result := Result + Char(48 + Random(10));
end;

{ Valid check digits, so that numbers are counted. }
function Cpf(ADots: Boolean): string;
var
  I, J, Sum: Integer;
begin
  Result := Digits(9);
  for J := 0 to 1 do
  begin
    Sum := 0;
    for I := 1 to Length(Result) do
      Inc(Sum, (Ord(Result[I]) - 48) * (Length(Result) + 2 - I));
    Sum := 11 - Sum mod 11;
    if Sum > 9 then Sum := 0;
    Result := Result + Char(48 + Sum);
  end;
  if ADots then
    Result := Copy(Result, 1, 3) + '.' + Copy(Result, 4, 3) + '.' + Copy(Result, 7, 3) + '-' + Copy(Result, 10, 2);
end;

function Token: string;
const
  FIXED: array[0..37] of string = ('ERROR', 'error', 'Fatal', 'WARN', 'warning', 'Warn', 'terror',
    'errors', 'NO_ERROR', 'wwarn', 'eerror', 'erro', 'fata', 'INFO', 'the', 'request', ' ', '  ', '.', '-',
    '/', '(', ')', '+', '@', #9, #13, 'Jos'#$00E9, #$20AC, #$0A0D, '11.222.333/0001-81', '11222333000181',
    '4111 1111 1111 1111', '4111111111111111', '(11) 98765-4321', '+55 11 98765-4321', '999-999-9999', '_');
begin
  case Random(12) of
    0..6: Result := FIXED[Random(Length(FIXED))];
    7: Result := Cpf(True);
    8: Result := Cpf(False);
    9: Result := Char(97 + Random(26)) + Digits(2) + 'x@exemplo' + Char(97 + Random(26)) + '.com';
    10: Result := Digits(1 + Random(19));
  else
    Result := ' ';
  end;
end;

{ The density of levels changes along the file, so that peaks fall on and off the borders. }
function RandomText(ALines: Integer; const AEol: string; AFinal: Boolean): string;
var
  SB: TStringBuilder;
  I, J, Kind: Integer;
begin
  SB := TStringBuilder.Create;
  try
    Kind := 0;
    for I := 1 to ALines do
    begin
      if Random(60) = 0 then
        Kind := Random(5);
      case Kind of
        0: for J := 1 to Random(7) do SB.Append(Token);
        1: if Random(3) > 0 then SB.Append('x ERROR ').Append(I) else SB.Append('ok');
        2: if Random(2) > 0 then SB.Append('WARN ').Append(I);
        3: SB.Append('plain line ').Append(I);
        4: for J := 1 to 1 + Random(3) do SB.Append(' ').Append(Token);
      end;
      if (I < ALines) or AFinal then
        SB.Append(AEol);
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure Encodings;
var
  N, E, F: Integer;
  Nm: string;
begin
  RandSeed := 25122026;
  for N := 0 to High(ENCS) do
    for E := 0 to High(EOLS) do
      for F := 0 to 1 do
      begin
        Nm := Format('%s bom%d eol%d final%d', [ENCS[N], Ord(BOMS[N] <> ''), E, F]);
        Compare(Nm + ' small', BOMS[N] + UnicodeTextToFileBytes(RandomText(60, EOLS[E], F = 1), ENCS[N]),
          [7, 64, 1000]);
        Compare(Nm, BOMS[N] + UnicodeTextToFileBytes(RandomText(2500, EOLS[E], F = 1), ENCS[N]),
          [997, 8192, BLOCK_SCAN_BYTES]);
        { First value of the file right after the BOM }
        Compare(Nm + ' start', BOMS[N] + UnicodeTextToFileBytes('joana@exemplo.com' + EOLS[E] + 'b', ENCS[N]),
          [7, 64]);
      end;
end;

procedure RandomFiles;
var
  I, J: Integer;
  S: RawByteString;
begin
  RandSeed := 6;
  for I := 1 to 120 do
    Compare('random' + IntToStr(I), UnicodeTextToFileBytes(RandomText(1 + Random(900), EOLS[Random(3)],
      Random(2) = 0), 'ANSI'), [101, 4096]);
  { Any bytes, in the encodings with wide units: broken units must be read the same way. }
  for I := 1 to 60 do
  begin
    S := UnicodeTextToFileBytes(RandomText(80, #10, True), ENCS[3 + I mod 3]);
    for J := 1 to 12 do
      S[1 + Random(Length(S))] := AnsiChar(Random(256));
    if Odd(I) then
      Delete(S, 1 + Random(Length(S)), 1);
    Compare('broken' + IntToStr(I), BOMS[3 + I mod 3] + S, [53, 4096]);
  end;
end;

procedure Edges;
var
  I: Integer;
  S, Same: RawByteString;
begin
  Compare('empty', '', [7, 4096]);
  Compare('one break', #10, [7]);
  Compare('breaks', #10#10#13#10#10, [2, 7]);
  Compare('no break', 'ERROR', [2, 7]);
  Compare('value across lines', '123.456.'#10'789-09 a@b'#10'.com 4111 1111'#13#10'1111 1111', [5, 4096]);
  Compare('bare after break', '12345678909'#10'.1'#10'-52998224725'#10'52998224725'#13#10'@x.com', [5, 4096]);
  { The detector reads 4096 characters. }
  for I := 4085 to 4100 do
    Compare('4096 characters ' + IntToStr(I), RawByteString(StringOfChar('-', I)) + ' error x'#10'WARN'#10, [512, 65536]);
  for I := 16380 to 16392 do
    Compare('16388 bytes ' + IntToStr(I), RawByteString(StringOfChar('-', I)) + 'warning'#10'WARN'#10, [65536]);
  { Peaks: every window position against the borders }
  S := '';
  for I := 1 to 1000 do
    S := S + 'ERROR'#10;
  Compare('dense', S, [60, 594, 600, 606, 4096]);
  S := '';
  for I := 1 to 3000 do
    if (I div 150) mod 3 = 0 then S := S + 'x'#10
    else if I mod (2 + I div 700) = 0 then S := S + 'ERROR'#10 else S := S + 'WARN'#10;
  Compare('waves', S, [50, 300, 777, 4096]);
  { Samples come from the first 1000 occurrences only. }
  Same := '';
  for I := 1 to 998 do
    Same := Same + '(11) 98765-4321'#10;
  Compare('sample limit', Same + '(11) 98765-4322'#10'x'#10'(11) 98765-4323'#10'(11) 98765-4324'#10, [64, 5000, 1048576]);
  { Many values on one line }
  S := '';
  for I := 1 to 3000 do
    S := S + 'ab' + RawByteString(IntToStr(I)) + '@x.com ';
  Compare('one long line', S, [333, 4096, 1048576]);
end;

{ Line cap of 16 MB (G4): cut, warned, and the scan goes on. }
procedure Cap;
var
  I: Integer;
  S: RawByteString;
begin
  for I := 0 to 1 do
  begin
    S := 'first ERROR ana@exemplo.com'#10 +
      RawByteString(StringOfChar(AnsiChar('q'), FASTFILE_MAX_RAW_LINE_BYTES + I - 24)) +
      ' maria@exemplo.com ERROR'#10'last ERROR rui@exemplo.com'#10;
    Compare('cap ' + IntToStr(I), S, [BLOCK_SCAN_BYTES]);
  end;
end;

procedure WriteBig(const AFile: string; AMB: Integer);
var
  F: TFileStream;
  S, L: RawByteString;
  SB: TStringBuilder;
  I, N: Integer;
  Target, Done: Int64;
begin
  RandSeed := 77;
  Target := Int64(AMB) * 1048576;
  SB := TStringBuilder.Create;
  for N := 1 to 50000 do
  begin
    if N mod 20 = 0 then
      SB.AppendFormat('2026-12-25 10:%.2d:%.2d ERROR order %d failed: timeout waiting for the service', [N mod 60, N div 60 mod 60, N])
    else if N mod 33 = 0 then
      SB.AppendFormat('2026-12-25 10:%.2d:%.2d WARN client %s user%d@exemplo.com slow', [N mod 60, N div 60 mod 60, Cpf(True), N])
    else
      SB.AppendFormat('2026-12-25 10:%.2d:%.2d INFO request %d done, user=%d, bytes=%d', [N mod 60, N div 60 mod 60, N, N * 7 mod 9999, N * 31]);
    SB.Append(#13#10);
  end;
  S := RawByteString(SB.ToString);
  SB.Free;
  F := TFileStream.Create(AFile, fmCreate);
  try
    Done := 0;
    I := 0;
    while Done < Target do
    begin
      Inc(I);
      L := RawByteString(Format('chunk %d', [I])) + #13#10;
      F.WriteBuffer(L[1], Length(L));
      F.WriteBuffer(S[1], Length(S));
      Inc(Done, Length(S) + Length(L));
    end;
  finally
    F.Free;
  end;
end;

{ Cancel and the partial count, in the middle of a file large enough to be polled. }
procedure Stops;
var
  L: TStringList;
  R: uAgentLogScan.TLogScanResult;
  P: uAgentPrivacyScan.TPrivacyScanResult;
  Total, Full, Cut: Int64;
  Cancel, State, Ticks, Last, StopAt, Mode: Integer;
  Sorted, SameThread: Boolean;
  Main: Cardinal;
  Progress: uAgentLogScan.TAgentScanProgress;
begin
  Main := GetCurrentThreadId;
  L := TStringList.Create;
  R := uAgentLogScan.TLogScanResult.Create;
  P := uAgentPrivacyScan.TPrivacyScanResult.Create;
  try
    L.Add(Dir + 'big.log');
    L.Add(Dir + 'second.log');
    WriteBig(L[0], 400);
    Save(L[1], 'ERROR'#10);
    Progress :=
      procedure(const APath: string; AIndex, ATotal, APercent: Integer)
      begin
        if AIndex <> 1 then Exit;
        Inc(Ticks);
        Sorted := Sorted and (APercent >= Last) and (APercent <= 100);
        Last := APercent;
        SameThread := SameThread and (GetCurrentThreadId = Main);
        if APercent >= StopAt then
          if Mode = 1 then Cancel := 1
          else if Mode = 2 then State := SCAN_STATE_STOP;
      end;
    Total := 0;
    for Mode := 0 to 2 do
    begin
      Cancel := 0; State := SCAN_STATE_RUNNING; Ticks := 0; Last := 0; StopAt := 5;
      Sorted := True; SameThread := True;
      Check('log result ' + IntToStr(Mode), uAgentLogScan.AgentLogScan(L, @Cancel, R, Progress, @State) = (Mode <> 1));
      Check('log progress ' + IntToStr(Mode), (Ticks >= 2) and Sorted and SameThread, IntToStr(Ticks));
      if Mode = 0 then
      begin
        Check('log full', (R.Files.Count = 2) and not R.Files[0].Partial and (Last = 100));
        Total := R.Files[0].Lines;
      end;
      if Mode = 2 then
      begin
        Check('log partial', (R.Files.Count = 1) and R.Files[0].Partial and (R.NotRead = 1) and
          (R.Files[0].Lines > 0) and (R.Files[0].Lines < Total), NewLogText(R));
        Check('log brief', Pos('partial, stopped by the user', uAgentLogScan.LogScanBrief(R)) > 0);
        { The numbers must be the ones of exactly that many lines. }
        Cut := R.Files[0].Lines;
        Check('log partial numbers', R.Files[0].Errors.LastLine <= Cut);
        { Each chunk: one line and then 50000, an error on every 20th. }
        Full := (Cut div 50001) * 2500;
        if Cut mod 50001 > 1 then
          Inc(Full, (Cut mod 50001 - 1) div 20);
        Check('log partial count', R.Files[0].Errors.Count = Full,
          Format('%d in %d', [R.Files[0].Errors.Count, Cut]));
      end;
    end;
    for Mode := 0 to 2 do
    begin
      Cancel := 0; State := SCAN_STATE_RUNNING; Ticks := 0; Last := 0; StopAt := 5;
      Sorted := True; SameThread := True;
      Check('privacy result ' + IntToStr(Mode), uAgentPrivacyScan.AgentPrivacyScan(L, @Cancel, P, Progress, @State) = (Mode <> 1));
      Check('privacy progress ' + IntToStr(Mode), (Ticks >= 2) and Sorted and SameThread, IntToStr(Ticks));
      if Mode = 0 then
        Check('privacy full', (P.Files.Count = 2) and not P.Files[0].Partial and (P.Files[0].Lines = Total));
      if Mode = 2 then
      begin
        Check('privacy partial', (P.Files.Count = 1) and P.Files[0].Partial and (P.NotRead = 1) and
          (P.Files[0].Lines < Total), NewPrivText(P));
        Check('privacy brief', Pos('partial, stopped by the user', uAgentPrivacyScan.PrivacyScanBrief(P)) > 0);
      end;
    end;
    { Asked before the first line: nothing was read, so nothing is reported as read. }
    State := SCAN_STATE_STOP;
    Check('stop first', uAgentLogScan.AgentLogScan(L, nil, R, nil, @State) and (R.Files.Count = 0) and (R.NotRead = 2));
    { Asked when everything was read: the count is complete. }
    L.Delete(0);
    Mode := 2; StopAt := 100; State := SCAN_STATE_RUNNING;
    Check('stop at the end', uAgentLogScan.AgentLogScan(L, nil, R, Progress, @State) and
      (R.Files.Count = 1) and not R.Files[0].Partial);
  finally
    P.Free;
    R.Free;
    L.Free;
  end;
end;

procedure Many(ACount: Integer);
var
  L: TStringList;
  I: Integer;
  T: UInt64;
  A, B: string;
begin
  L := TStringList.Create;
  try
    for I := 1 to ACount do
    begin
      L.Add(Dir + Format('m%d.log', [I]));
      Save(L[I - 1], UnicodeTextToFileBytes(RandomText(50, #13#10, True), 'ANSI'));
    end;
    T := GetTickCount64; A := OldLog(L);
    Writeln('small files, log old ', GetTickCount64 - T, ' ms'); T := GetTickCount64;
    B := NewLog(L);
    Writeln('small files, log new ', GetTickCount64 - T, ' ms');
    Check('many log', A = B);
    T := GetTickCount64; A := OldPriv(L);
    Writeln('small files, privacy old ', GetTickCount64 - T, ' ms'); T := GetTickCount64;
    B := NewPriv(L);
    Writeln('small files, privacy new ', GetTickCount64 - T, ' ms');
    Check('many privacy', A = B);
  finally
    L.Free;
  end;
end;

procedure Bench(AMB: Integer; AOld: Boolean);
var
  L: TStringList;
  Nl, Np, S: string;
  T: UInt64;
  M: TProcessMemoryCounters;
begin
  L := TStringList.Create;
  try
    L.Add(Dir + 'bench.log');
    WriteBig(L[0], AMB);
    { New first: a warm cache can only help the old one. }
    T := GetTickCount64;
    Nl := NewLog(L);
    Writeln('log new ', GetTickCount64 - T, ' ms'); Flush(Output);
    T := GetTickCount64;
    Np := NewPriv(L);
    M.cb := SizeOf(M);
    GetProcessMemoryInfo(GetCurrentProcess, @M, SizeOf(M));
    Writeln('privacy new ', GetTickCount64 - T, ' ms, peak ', M.PeakWorkingSetSize div 1048576, ' MB'); Flush(Output);
    if AOld then
    begin
      T := GetTickCount64;
      S := OldLog(L);
      Writeln('log old ', GetTickCount64 - T, ' ms'); Flush(Output);
      Check('bench log', S = Nl, S + ' / ' + Nl);
      T := GetTickCount64;
      S := OldPriv(L);
      Writeln('privacy old ', GetTickCount64 - T, ' ms');
      Check('bench privacy', S = Np, S + ' / ' + Np);
    end;
    Writeln(Nl);
    Writeln(Np);
  finally
    L.Free;
  end;
end;

procedure Clean;
var
  R: TSearchRec;
begin
  if FindFirst(Dir + '*.log', faAnyFile, R) = 0 then
  begin
    repeat
      SysUtils.DeleteFile(Dir + R.Name);
    until FindNext(R) <> 0;
    SysUtils.FindClose(R);
  end;
  RemoveDir(Dir);
end;

begin
  { This test is about reading the file; the saved totals have BlockTotalsTest. }
  BlockTotalsMinBytes := High(Int64);
  Dir := ExtractFilePath(ParamStr(0)) + 'g6scan_' + IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(Dir);
  try
    try
      if ParamStr(1) = 'bench' then
        Bench(StrToIntDef(ParamStr(2), 256), ParamStr(3) <> 'new')
      else if ParamStr(1) = 'many' then
        Many(StrToIntDef(ParamStr(2), 1000))
      else
      begin
        if (ParamStr(1) = '') or (ParamStr(1) = 'edge') then
        begin
          Edges;
          RandomFiles;
          Many(200);
        end;
        if (ParamStr(1) = '') or (ParamStr(1) = 'enc') then
          Encodings;
        if (ParamStr(1) = '') or (ParamStr(1) = 'stop') then
        begin
          Cap;
          Stops;
        end;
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
  Writeln(Format('BlockScanTest: %d checks, %d failures', [Checks, Failures]));
  if Failures > 0 then Halt(1);
end.
