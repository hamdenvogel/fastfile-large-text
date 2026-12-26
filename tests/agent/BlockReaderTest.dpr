program BlockReaderTest;

{ G5: the parallel block reader must give the same answer as the sequential reader.
  The code between the two marks below is a copy of the sequential count as it was before
  G5. It is the reference for the results and for the timing.

  BlockReaderTest               all the checks
  BlockReaderTest enc | edge | cap | cancel   one group
  BlockReaderTest bench MB      times both on a generated log, needle on every 20th line
  BlockReaderTest bench MB new  times only the new one
  BlockReaderTest bench MB one  times the old one only in the first case }

{$APPTYPE CONSOLE}

uses
  Windows, PsAPI, SysUtils, Classes, Types, Character, Math, uPosBMH, uEolPolicy, uTextEncoding,
  uFastFilePaths, uBlockLineScan, uBlockTotals, uAgentTools;

var
  Checks, Failures: Integer;
  OldCutNo: Int64;

{ ---- reference: sequential code before G5 ---- }

function AsciiSameTextP(P: PAnsiChar; const S: RawByteString; Len: Integer): Boolean;
var
  k: Integer;
  a, b: Byte;
begin
  Result := False;
  if (P = nil) or (Len <= 0) or (Length(S) < Len) then Exit;
  for k := 1 to Len do
  begin
    a := Byte(P[k - 1]);
    b := Byte(S[k]);
    if (a >= 65) and (a <= 90) then Inc(a, 32);
    if (b >= 65) and (b <= 90) then Inc(b, 32);
    if a <> b then Exit;
  end;
  Result := True;
end;

function AsciiContainsRaw(const Line, Needle: RawByteString): Boolean;
var
  i, nLen, lLen: Integer;
begin
  Result := False;
  nLen := Length(Needle);
  lLen := Length(Line);
  if (nLen = 0) or (lLen < nLen) then Exit;
  for i := 1 to lLen - nLen + 1 do
    if AsciiSameTextP(@Line[i], Needle, nLen) then
    begin
      Result := True;
      Exit;
    end;
end;

function OldContains(const APath: string;
  const ANeedles: array of string; out ACounts: TInt64DynArray;
  out ATotalLines: Int64; AOnProgress: TFastFileScanProgress): Boolean;
const
  BUF_SIZE = 256 * 1024;
var
  F: TFileStream;
  Buffer: PAnsiChar;
  NeedA: array of RawByteString;
  LineBuf: array of AnsiChar;
  LineLen, LineCap, BytesRead, i, n, LastPct: Integer;
  FileSize, Processed, LineNo: Int64;
  Enc: string;
  NeedUnicode: Boolean;
  LastWasLF, Cancel, Skipping: Boolean;
  TermB: Byte;

  procedure EnsureLineCap(ANeed: Integer);
  var
    Cap: Int64;
  begin
    if ANeed <= LineCap then Exit;
    if ANeed > FASTFILE_MAX_RAW_LINE_BYTES then
      ANeed := FASTFILE_MAX_RAW_LINE_BYTES;
    Cap := LineCap;
    if Cap < 8192 then
      Cap := 8192;
    while Cap < ANeed do
      Cap := Cap * 2;
    if Cap > FASTFILE_MAX_RAW_LINE_BYTES then
      Cap := FASTFILE_MAX_RAW_LINE_BYTES;
    LineCap := Integer(Cap);
    SetLength(LineBuf, LineCap);
  end;

  procedure FlushLine;
  var
    Line: RawByteString;
    k: Integer;
  begin
    Inc(ATotalLines);
    Inc(LineNo);
    if LineLen > 0 then
    begin
      SetString(Line, PAnsiChar(@LineBuf[0]), LineLen);
      for k := 0 to n - 1 do
        if NeedA[k] <> '' then
        begin
          if NeedUnicode then
          begin
            if UnicodeLineMatches(Line, ANeedles[k], Enc, False, False) then
              Inc(ACounts[k]);
          end
          else if AsciiContainsRaw(Line, NeedA[k]) then
            Inc(ACounts[k]);
        end;
    end;
    LineLen := 0;
  end;

begin
  Result := False;
  ATotalLines := 0;
  n := Length(ANeedles);
  SetLength(ACounts, n);
  SetLength(NeedA, n);
  Enc := DetectTextFileEncoding(APath);
  NeedUnicode := False;
  for i := 0 to n - 1 do
  begin
    ACounts[i] := 0;
    NeedA[i] := UnicodeTextToFileBytes(ANeedles[i], Enc);
    if EncodingNeedsWideCompare(Enc, ANeedles[i]) then
      NeedUnicode := True;
  end;
  if (APath = '') or (not FileExists(APath)) or (n = 0) then Exit;

  F := nil;
  Buffer := nil;
  Cancel := False;
  Skipping := False;
  LineCap := 0;
  LineLen := 0;
  LineNo := 0;
  OldCutNo := 0;
  EnsureLineCap(8192);
  try
    GetMem(Buffer, BUF_SIZE);
    F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    FileSize := F.Size;
    Processed := 0;
    LastPct := -1;
    LastWasLF := False;
    TermB := LineTermByteForFile(APath);
    while True do
    begin
      BytesRead := F.Read(Buffer^, BUF_SIZE);
      if BytesRead <= 0 then Break;
      for i := 0 to BytesRead - 1 do
      begin
        if Byte(Buffer[i]) = TermB then
        begin
          FlushLine;
          LastWasLF := True;
          Skipping := False;
        end
        else
        begin
          LastWasLF := False;
          if Skipping then
            Continue;
          if LineLen >= FASTFILE_MAX_RAW_LINE_BYTES then
          begin
            Skipping := True;
            if OldCutNo = 0 then OldCutNo := LineNo + 1;
            Continue;
          end;
          EnsureLineCap(LineLen + 1);
          LineBuf[LineLen] := Buffer[i];
          Inc(LineLen);
        end;
      end;
      Inc(Processed, BytesRead);
      if Assigned(AOnProgress) and (FileSize > 0) then
      begin
        i := Integer((Processed * 100) div FileSize);
        if i > 100 then i := 100;
        if i > LastPct then
        begin
          LastPct := i;
          AOnProgress(i, Cancel);
          if Cancel then
          begin
            Result := False;
            Exit;
          end;
        end;
      end;
    end;
    if (FileSize > 0) and (not LastWasLF) and (LineLen > 0) then
      FlushLine;
    if Assigned(AOnProgress) then
      AOnProgress(100, Cancel);
    Result := not Cancel;
  except
    Result := False;
  end;
  if Assigned(F) then
    F.Free;
  if Buffer <> nil then
    FreeMem(Buffer);
end;

function IsWordChar(C: Char): Boolean;
begin
  Result := C.IsLetterOrDigit or (C = '_');
end;

function WordMatches(const AText, ANeedle: string; ACaseSensitive: Boolean): Boolean;
var
  T, N: string;
  P, E: Integer;
begin
  Result := False;
  if ACaseSensitive then
  begin
    T := AText;
    N := ANeedle;
  end
  else
  begin
    T := AnsiLowerCase(AText);
    N := AnsiLowerCase(ANeedle);
  end;
  if N = '' then Exit;
  P := PosBMH(N, T);
  while P > 0 do
  begin
    E := P + Length(N);
    if ((P = 1) or not IsWordChar(T[P - 1])) and ((E > Length(T)) or not IsWordChar(T[E])) then
      Exit(True);
    P := PosBMHFrom(N, T, P + 1);
  end;
end;

{ Raw is already aligned (AlignWideLine). The byte-level substring test runs first; the word test only on its hits. }
function LineHits(const Raw: AnsiString; const ANeedle, AEnc: string; ACaseSensitive, AWholeWord: Boolean): Boolean;
begin
  Result := UnicodeLineMatches(Raw, ANeedle, AEnc, ACaseSensitive, False);
  if Result and AWholeWord then
    Result := WordMatches(FileBytesToUnicodeText(Raw, AEnc), ANeedle, ACaseSensitive);
end;

type
  TCaseCountState = record
    Needle: string;
    Enc: string;
    Cancel: PInteger;
    Hits: Int64;
    Lines: Int64;
    CaseSens: Boolean;
    WholeWord: Boolean;
    LineNos: TStringBuilder;
  end;
  PCaseCountState = ^TCaseCountState;

procedure CaseCountVisit(ALine: PAnsiChar; ALen: Integer; ALineNo: Int64;
  var AStop: Boolean; AUser: Pointer);
var
  St: PCaseCountState;
  Raw: AnsiString;
begin
  St := PCaseCountState(AUser);
  if False then
  begin
    AStop := True;
    Exit;
  end;
  if ALineNo > St.Lines then
    St.Lines := ALineNo;
  if (ALine = nil) or (ALen <= 0) then Exit;
  SetString(Raw, ALine, ALen);
  if LineHits(AlignWideLine(Raw, St.Enc), St.Needle, St.Enc, St.CaseSens, St.WholeWord) then
  begin
    Inc(St.Hits);
    if (St.LineNos <> nil) and (St.Hits <= 1500) then
    begin
      if St.LineNos.Length > 0 then
        St.LineNos.Append(',');
      St.LineNos.Append(ALineNo);
    end;
  end;
end;

type
  TSampleState = record
    Needle: string;
    Enc: string;
    MaxN: Integer;
    Cancel: PInteger;
    Out: TStringList;
    CaseSens: Boolean;
    WholeWord: Boolean;
  end;
  PSampleState = ^TSampleState;

procedure SampleVisit(ALine: PAnsiChar; ALen: Integer; ALineNo: Int64;
  var AStop: Boolean; AUser: Pointer);
var
  St: PSampleState;
  Raw: AnsiString;
  Txt: string;
begin
  St := PSampleState(AUser);
  if (St.Out.Count >= St.MaxN) or False then
  begin
    AStop := True;
    Exit;
  end;
  if (ALine = nil) or (ALen <= 0) then Exit;
  SetString(Raw, ALine, ALen);
  Raw := AlignWideLine(Raw, St.Enc);
  if not LineHits(Raw, St.Needle, St.Enc, St.CaseSens, St.WholeWord) then Exit;
  Txt := FileBytesToUnicodeText(Raw, St.Enc);
  while (Txt <> '') and CharInSet(Txt[Length(Txt)], [#10, #13]) do
    SetLength(Txt, Length(Txt) - 1);
  if Length(Txt) > 400 then
    Txt := Copy(Txt, 1, 400) + ' ...[line cut]';
  St.Out.Add(IntToStr(ALineNo) + '|' + Txt);
  if St.Out.Count >= St.MaxN then
    AStop := True;
end;

{ First AMax matching lines, as line|text with the real 1-based line number. }
function CollectSamples(const APath, ANeedle: string; AMax: Integer; ACancelFlag: PInteger;
  ACaseSensitive: Boolean = False; AWholeWord: Boolean = False): string;
var
  St: TSampleState;
begin
  Result := '';
  if AMax < 1 then Exit;
  St.Needle := ANeedle;
  St.CaseSens := ACaseSensitive;
  St.WholeWord := AWholeWord;
  St.Enc := DetectTextFileEncoding(APath);
  St.MaxN := AMax;
  St.Cancel := ACancelFlag;
  St.Out := TStringList.Create;
  try
    FastFileForEachRawLine(APath, SampleVisit, @St);
    Result := St.Out.Text;
  finally
    St.Out.Free;
  end;
end;


{ ---- end of the reference ---- }

type
  TProbe = class
    Calls, StopAt: Integer;
    Flag: Integer;
    ThreadId: Cardinal;
    WrongThread: Boolean;
    procedure Tick(APercent: Integer; var ACancel: Boolean);
  end;

procedure TProbe.Tick(APercent: Integer; var ACancel: Boolean);
begin
  Inc(Calls);
  if GetCurrentThreadId <> ThreadId then
    WrongThread := True;
  if (StopAt > 0) and (Calls >= StopAt) then
    ACancel := True;
end;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  if Failures > 30 then Exit;
  Writeln('FAIL ', AName, '  ', AInfo);
  Flush(Output);
end;

procedure Save(const AFile: string; const S: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AFile, fmCreate);
  try
    if S <> '' then
      F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

function OldAgent(const APath, ANeedle: string; ACase, AWord: Boolean; ALimit: Integer): string;
var
  St: TCaseCountState;
  Counts: TInt64DynArray;
  Hits, Lines: Int64;
  Nos: TStringBuilder;
  Txt: string;
begin
  Nos := TStringBuilder.Create;
  try
    if ACase or AWord then
    begin
      St.Needle := ANeedle;
      St.Enc := DetectTextFileEncoding(APath);
      St.Cancel := nil;
      St.Hits := 0;
      St.Lines := 0;
      St.CaseSens := ACase;
      St.WholeWord := AWord;
      St.LineNos := Nos;
      FastFileForEachRawLine(APath, CaseCountVisit, @St);
      Hits := St.Hits;
      Lines := St.Lines;
    end
    else
    begin
      OldContains(APath, [ANeedle], Counts, Lines, nil);
      Hits := Counts[0];
    end;
    Result := 'hits=' + IntToStr(Hits) + #13#10'total_lines=' + IntToStr(Lines);
    if AWord and (Hits > 0) then
      Result := Result + #13#10'line_numbers=' + Nos.ToString;
    Txt := '';
    if Hits > 0 then
      Txt := CollectSamples(APath, ANeedle, ALimit, nil, ACase, AWord);
    if Txt <> '' then
      Result := Result + #13#10'samples (line|text):'#13#10 + Txt;
  finally
    Nos.Free;
  end;
end;

{ Same fields out of the tool answer. }
function NewAgent(const APath, ANeedle: string; ACase, AWord: Boolean; ALimit: Integer): string;
var
  Rest: string;
  I: Integer;
begin
  Result := AgentToolSearch(APath, ANeedle, ALimit, nil, ACase, AWord);
  Result := Copy(Result, Pos('hits=', Result), MaxInt);
  I := Pos('truncated=', Result);
  Rest := Copy(Result, I, MaxInt);
  Result := Copy(Result, 1, I - 3);
  I := Pos('line_numbers=', Rest);
  if I > 0 then
    Result := Result + #13#10 + Copy(Rest, I, Pos(#13, Rest, I) - I);
  I := Pos('samples (line|text):', Rest);
  if I > 0 then
    Result := Result + #13#10 + Copy(Rest, I, MaxInt);
end;

procedure CompareFile(const AName, APath: string; const ANeedles: array of string);
const
  BLOCKS: array[0..3] of Integer = (7, 61, 1000, BLOCK_SCAN_BYTES);
  THREADS: array[0..1] of Integer = (1, 8);
var
  B, T, K: Integer;
  OldC: TInt64DynArray;
  OldLines, OldCut: Int64;
  Scan: TNeedleScanner;
  OldTxt: array of string;
  NewTxt, Tag: string;
  Mode: Integer;
begin
  OldContains(APath, ANeedles, OldC, OldLines, nil);
  OldCut := OldCutNo;
  SetLength(OldTxt, Length(ANeedles) * 4);
  for K := 0 to High(ANeedles) do
    for Mode := 0 to 3 do
      OldTxt[K * 4 + Mode] := OldAgent(APath, ANeedles[K], Odd(Mode), Mode >= 2, 5);
  for B := 0 to High(BLOCKS) do
  begin
    for T := 0 to High(THREADS) do
    begin
      Tag := Format('%s block=%d threads=%d', [AName, BLOCKS[B], THREADS[T]]);
      Scan := TNeedleScanner.Create(DetectTextFileEncoding(APath));
      try
        Scan.BlockBytes := BLOCKS[B];
        Scan.ThreadCount := THREADS[T];
        Scan.AddContains(ANeedles);
        Check(Tag + ' ok', FastFileRunBlockScan(APath, Scan));
        Check(Tag + ' lines', Scan.Lines = OldLines, Format('%d old %d', [Scan.Lines, OldLines]));
        Check(Tag + ' cut', FastFileScanCutLineNo = OldCut);
        for K := 0 to High(ANeedles) do
          Check(Tag + ' ' + ANeedles[K], Scan.HitCount(K) = OldC[K],
            Format('%d old %d', [Scan.HitCount(K), OldC[K]]));
      finally
        Scan.Free;
      end;
    end;
    if B in [0, 2] then Continue;
    BlockScanDefaultBytes := BLOCKS[B];
    for K := 0 to High(ANeedles) do
      for Mode := 0 to 3 do
      begin
        NewTxt := NewAgent(APath, ANeedles[K], Odd(Mode), Mode >= 2, 5);
        Check(Format('%s agent block=%d mode=%d %s', [AName, BLOCKS[B], Mode, ANeedles[K]]),
          TrimRight(NewTxt) = TrimRight(OldTxt[K * 4 + Mode]),
          #13#10'new ' + NewTxt + #13#10'old ' + OldTxt[K * 4 + Mode]);
      end;
    BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
  end;
end;

function Text(AEol: string; AFinal: Boolean): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to 60 do
  begin
    case I mod 6 of
      0: Result := Result + 'alpha ERROR one ' + IntToStr(I);
      1: Result := Result + 'beta errors Jos'#$00E9' ma'#$00E7#$00E3' ' + IntToStr(I);
      2: ;
      3: Result := Result + 'JOS'#$00C9' Task mas'#$212A' r'#$0131'sk ' + StringOfChar('x', I * 3);
      4: Result := Result + 'error';
      5: Result := Result + 'task_error xERROR error. '#$0A41#$4100#$0A0A' fim';
    end;
    if (I < 60) or AFinal then
      Result := Result + AEol;
  end;
end;

procedure Encodings;
const
  EOLS: array[0..2] of string = (#10, #13#10, #13);
  ENCS: array[0..5] of string = ('ANSI', 'UTF-8 (no BOM)', 'UTF-8 (BOM)', 'UTF-16 LE', 'UTF-16 BE', 'UTF-32 LE');
var
  Dir, P, Nm: string;
  E, N, F: Integer;
  S: RawByteString;
begin
  Dir := ExtractFilePath(ParamStr(0)) + 'g5block\';
  ForceDirectories(Dir);
  for N := 0 to High(ENCS) do
    for E := 0 to High(EOLS) do
      for F := 0 to 1 do
      begin
        S := UnicodeTextToFileBytes(Text(EOLS[E], F = 1), ENCS[N]);
        case N of
          2: S := #$EF#$BB#$BF + S;
          3: S := #$FF#$FE + S;
          4: S := #$FE#$FF + S;
          5: S := #$FF#$FE#0#0 + S;
        end;
        Nm := Format('%s eol%d final%d', [ENCS[N], E, F]);
        P := Dir + Format('f%d%d%d.txt', [N, E, F]);
        Save(P, S);
        CompareFile(Nm, P, ['error', 'TASK', 'e', 'risk', 'ne 1']);
        CompareFile(Nm + ' wide', P, ['Jos'#$00E9, 'error']);
        SysUtils.DeleteFile(P);
      end;
  RemoveDir(Dir);
end;

procedure EdgesAndRandom;
var
  P: string;
  E, I, L: Integer;
  S: RawByteString;
begin
  P := ExtractFilePath(ParamStr(0)) + 'g5edge.txt';
  for I := 0 to 7 do
  begin
    case I of
      0: S := '';
      1: S := #10;
      2: S := #10#10#10#10;
      3: S := 'a';
      4: S := 'error';
      5: S := #13#10#13#10'error'#13;
      6: S := StringOfChar(AnsiChar('q'), 70000) + 'error'#10'error' + StringOfChar(AnsiChar('q'), 9000);
      7: S := 'err'#10'or'#10'error'#10;
    end;
    Save(P, S);
    CompareFile('edge' + IntToStr(I), P, ['error', 'a', 'r'#10'o']);
  end;
  { Random bytes from a small alphabet: many near matches and borders }
  RandSeed := 20261225;
  for I := 1 to 30 do
  begin
    L := Random(3000);
    SetLength(S, L);
    for E := 1 to L do
      case Random(9) of
        0: S[E] := #10;
        1: S[E] := #13;
        2, 3: S[E] := 'a';
        4: S[E] := 'A';
        5, 6: S[E] := 'b';
        7: S[E] := 'B';
        8: S[E] := ' ';
      end;
    Save(P, S);
    CompareFile('random' + IntToStr(I), P, ['ab', 'aba', 'abab', 'b']);
  end;
  SysUtils.DeleteFile(P);
end;

{ Line cap: exactly at the cap, one byte above it, and well above it. }
procedure Cap;
var
  P: string;
  S: RawByteString;
  OldC, NewC: TInt64DynArray;
  OldL, NewL: Int64;
  I, Extra: Integer;
begin
  P := ExtractFilePath(ParamStr(0)) + 'g5cap.txt';
  for I := 0 to 3 do
  begin
    case I of
      0: Extra := 0;
      1: Extra := 1;
      2: Extra := 5000000;
    else
      Extra := 1;
    end;
    { "error" at the end is past the cap when the line is long enough. }
    S := 'first error'#10 + RawByteString(StringOfChar(AnsiChar('q'), FASTFILE_MAX_RAW_LINE_BYTES + Extra - 5)) + 'error';
    if I < 3 then
      S := S + #10'last error'#10;
    Save(P, S);
    OldContains(P, ['error', 'q'], OldC, OldL, nil);
    Check('cap ok', FastFileCountLineContains(P, ['error', 'q'], NewC, NewL));
    Check('cap lines ' + IntToStr(I), OldL = NewL);
    Check('cap hits ' + IntToStr(I), (OldC[0] = NewC[0]) and (OldC[1] = NewC[1]),
      Format('%d old %d', [NewC[0], OldC[0]]));
    Check('cap cut ' + IntToStr(I), (FastFileScanCutLineNo = OldCutNo) and
      (FastFileScanLineWasCut = (Extra > 0)));
    Check('cap warning ' + IntToStr(I),
      (Pos('warning=line 2 longer', AgentToolSearch(P, 'error', 5, nil)) > 0) = (Extra > 0));
  end;
  SysUtils.DeleteFile(P);
end;

{ Letters outside ASCII that fold to an ASCII letter. The probe leaves I, K and S out. }
procedure Folding;
var
  C: Integer;
  A, B: string;
begin
  for C := 128 to $FFFF do
  begin
    if (C >= $D800) and (C <= $DFFF) then Continue;
    A := UnicodeUpperCaseW(Char(C));
    B := AnsiLowerCase(Char(C));
    if (A <> '') and (Ord(A[1]) < 128) then
      Check('fold up', CharInSet(A[1], ['I', 'K', 'S']), IntToHex(C, 4) + ' ' + A);
    if (B <> '') and (Ord(B[1]) < 128) then
      Check('fold low', CharInSet(B[1], ['i', 'k', 's']), IntToHex(C, 4) + ' ' + B);
  end;
end;

procedure WriteLog(const AFile: string; AMB: Integer);
var
  F: TFileStream;
  S, L: RawByteString;
  SB: TStringBuilder;
  I, N: Integer;
  Target, Done: Int64;
begin
  Target := Int64(AMB) * 1048576;
  SB := TStringBuilder.Create;
  for N := 1 to 50000 do
  begin
    if N mod 20 = 0 then
      SB.AppendFormat('2026-12-25 10:%.2d:%.2d ERROR order %d failed: timeout waiting for the service', [N mod 60, N div 60 mod 60, N])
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
    L := 'needle_at_the_end'#13#10;
    F.WriteBuffer(L[1], Length(L));
  finally
    F.Free;
  end;
end;

procedure Cancel(AMB: Integer);
var
  P: string;
  Pr: TProbe;
  C: TInt64DynArray;
  L: Int64;
  Ok: Boolean;
  Flag: Integer;
  F: TFileStream;
begin
  P := ExtractFilePath(ParamStr(0)) + 'g5cancel.log';
  WriteLog(P, AMB);
  Pr := TProbe.Create;
  try
    Pr.ThreadId := GetCurrentThreadId;
    Check('full run', FastFileCountLineContains(P, ['ERROR'], C, L, Pr.Tick));
    Check('progress seen', Pr.Calls >= 2);
    Pr.Calls := 0;
    Pr.StopAt := 1;
    Ok := FastFileCountLineContains(P, ['ERROR'], C, L, Pr.Tick);
    Check('cancel at once', (not Ok) and (L = 0));
    Pr.Calls := 0;
    Pr.StopAt := 2;
    Ok := FastFileCountLineContains(P, ['r', 'ERROR'], C, L, Pr.Tick);
    Check('cancel on the way', not Ok);
    Check('progress on the caller thread', not Pr.WrongThread);
    Flag := 1;
    Check('agent cancel', Pos('stopped=yes', AgentToolSearch(P, 'ERROR', 5, @Flag)) > 0);
    { Another program may have the file open for writing }
    F := TFileStream.Create(P, fmOpenReadWrite or fmShareDenyNone);
    try
      Check('shared file', FastFileCountLineContains(P, ['ERROR'], C, L));
    finally
      F.Free;
    end;
    Check('missing file', not FastFileCountLineContains(P + '.none', ['ERROR'], C, L));
  finally
    Pr.Free;
    SysUtils.DeleteFile(P);
  end;
end;

procedure Bench(AMB: Integer; const AWhat: string);
const
  NEEDLES: array[0..1] of string = ('ERROR', 'needle_at_the_end');
var
  P, A, B: string;
  K, Mode: Integer;
  T: UInt64;
  TOld, TNew: Int64;
  M: TProcessMemoryCounters;
begin
  P := ExtractFilePath(ParamStr(0)) + 'g5bench.log';
  T := GetTickCount64;
  WriteLog(P, AMB);
  Writeln(Format('written %d MB in %d ms', [AMB, GetTickCount64 - T]));
  try
    { New first: a warm cache can only help the old one. }
    for K := 0 to 1 do
      for Mode := 0 to 2 do
      begin
        if (K = 1) and (Mode > 0) then Continue;
        T := GetTickCount64;
        A := NewAgent(P, NEEDLES[K], Mode = 1, Mode = 2, 8);
        TNew := GetTickCount64 - T;
        M.cb := SizeOf(M);
        GetProcessMemoryInfo(GetCurrentProcess, @M, SizeOf(M));
        TOld := -1;
        if (AWhat = '') or ((AWhat = 'one') and (K + Mode = 0)) then
        begin
          T := GetTickCount64;
          B := OldAgent(P, NEEDLES[K], Mode = 1, Mode = 2, 8);
          TOld := GetTickCount64 - T;
          Check('bench same answer', TrimRight(A) = TrimRight(B), A + ' / ' + B);
        end;
        Writeln(Format('%s mode=%d new=%d ms old=%d ms peak=%d MB  %s', [NEEDLES[K], Mode, TNew, TOld,
          M.PeakWorkingSetSize div 1048576,
          StringReplace(Copy(A, 1, 50), #13#10, ' ', [rfReplaceAll])]));
        Flush(Output);
      end;
  finally
    SysUtils.DeleteFile(P);
  end;
end;

begin
  { This test is about reading the file; the saved totals have BlockTotalsTest. }
  BlockTotalsMinBytes := High(Int64);
  try
    if ParamStr(1) = 'bench' then
      Bench(StrToIntDef(ParamStr(2), 256), ParamStr(3))
    else
    begin
      if (ParamStr(1) = '') or (ParamStr(1) = 'enc') then
        Encodings;
      if (ParamStr(1) = '') or (ParamStr(1) = 'edge') then
        EdgesAndRandom;
      if (ParamStr(1) = '') or (ParamStr(1) = 'cap') then
      begin
        Cap;
        Folding;
      end;
      if (ParamStr(1) = '') or (ParamStr(1) = 'cancel') then
        Cancel(300);
    end;
  except
    on E: Exception do
    begin
      Inc(Failures);
      Writeln('EXC ', E.ClassName, ' ', E.Message);
    end;
  end;
  Writeln(Format('BlockReaderTest: %d checks, %d failures', [Checks, Failures]));
  if Failures > 0 then Halt(1);
end.
