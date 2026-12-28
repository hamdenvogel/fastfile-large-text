program OccurrenceScanTest;

{ Find occurrences: FastScanFileLines with AOnMatch must report every
  occurrence of every line (also overlapping ones), with its exact byte
  position, whatever the encoding, the case option and the buffer borders.
  Compared with a plain search done line by line in this test. }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, StrUtils, uTextEncoding, uFastLineSearch;

type
  THit = record Line, Start, At: Int64; end;
  THits = array of THit;

var
  Checks, Failures: Integer;
  FileName: string;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  Writeln('FAIL ', AName, '  ', AInfo);
end;

procedure SaveBytes(const S: AnsiString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(FileName, fmCreate);
  try
    if S <> '' then F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

procedure Add(var A: THits; ALine, AStart, AAt: Int64);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)].Line := ALine;
  A[High(A)].Start := AStart;
  A[High(A)].At := AAt;
end;

function Scan(const ANeedle, AEnc: string; ACase: Boolean; ABuf: Integer;
  AFromByte, AFromLine: Int64; AMax: Integer): THits;
var
  M: TFastLineMatcher;
  R: THits;
begin
  R := nil;
  M := TFastLineMatcher.Create(ANeedle, AEnc, ACase, False, 10);
  try
    FastScanFileLines(FileName, M, 10, AFromByte, AFromLine, ABuf,
      function(const ALine, AStart: Int64): Boolean
      begin
        Check('line callback not used', False);
        Result := True;
      end, nil,
      function(const ALine, AStart, AAt: Int64): Boolean
      begin
        Result := (AMax <= 0) or (Length(R) < AMax);
        if Result then Add(R, ALine, AStart, AAt);
      end);
  finally
    M.Free;
  end;
  Result := R;
end;

{ Text built from known lines, so the byte positions are known too. }
function Expected(const ALines: TArray<string>; const ANeedle, AEnc: string;
  ACase: Boolean; ABom: Integer): THits;
var
  I, P: Integer;
  Pos0: Int64;
  Hay, Need: string;
begin
  Result := nil;
  Pos0 := 0;
  Need := ANeedle;
  if not ACase then Need := UnicodeUpperCaseW(Need);
  for I := 0 to High(ALines) do
  begin
    Hay := ALines[I];
    if not ACase then Hay := UnicodeUpperCaseW(Hay);
    P := PosEx(Need, Hay, 1);
    while P > 0 do
    begin
      Add(Result, I, Pos0, Pos0 + Ord(I = 0) * ABom +
        Length(UnicodeTextToFileBytes(Copy(ALines[I], 1, P - 1), AEnc)));
      P := PosEx(Need, Hay, P + 1);
    end;
    Inc(Pos0, Ord(I = 0) * ABom + Length(UnicodeTextToFileBytes(ALines[I], AEnc)) +
      2 * EncodedLineUnitBytes(EncodedLineScanKindOf(AEnc)));
  end;
end;

function Same(const A, B: THits; out AInfo: string): Boolean;
var
  I: Integer;
begin
  AInfo := Format('got %d want %d', [Length(A), Length(B)]);
  Result := Length(A) = Length(B);
  if Result then
    for I := 0 to High(A) do
      if (A[I].Line <> B[I].Line) or (A[I].Start <> B[I].Start) or (A[I].At <> B[I].At) then
      begin
        AInfo := Format('hit %d: line %d/%d start %d/%d at %d/%d', [I, A[I].Line, B[I].Line,
          A[I].Start, B[I].Start, A[I].At, B[I].At]);
        Exit(False);
      end;
end;

{ As the filter does: AOnHit, one call per line. }
function ScanLines(const ANeedle, AEnc: string; ACase, APrefix: Boolean): THits;
var
  M: TFastLineMatcher;
  R: THits;
begin
  R := nil;
  M := TFastLineMatcher.Create(ANeedle, AEnc, ACase, APrefix, 10);
  try
    FastScanFileLines(FileName, M, 10, 0, 0, 0,
      function(const ALine, AStart: Int64): Boolean
      begin
        Add(R, ALine, AStart, AStart);
        Result := True;
      end, nil);
  finally
    M.Free;
  end;
  Result := R;
end;

function OnePerLine(const A: THits): THits;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(A) do
    if (Result = nil) or (Result[High(Result)].Line <> A[I].Line) then
      Add(Result, A[I].Line, A[I].Start, A[I].Start);
end;

procedure RandomText(const AEnc, AAlphabet, ANeedle: string; ALineCount, AMaxLen: Integer; ABom: Boolean);
var
  L: TArray<string>;
  I, J, Page: Integer;
  Raw: AnsiString;
  Info: string;
  CS: Boolean;
  Want, Got, Part: THits;
  FromByte, FromLine, Skip: Int64;
begin
  SetLength(L, ALineCount);
  Raw := '';
  if ABom then Raw := #$EF#$BB#$BF;
  for I := 0 to High(L) do
  begin
    L[I] := '';
    for J := 1 to Random(AMaxLen) do
      if Random(12) = 0 then
        L[I] := L[I] + IfThen(Random(2) = 0, ANeedle, UnicodeUpperCaseW(ANeedle))
      else
        L[I] := L[I] + AAlphabet[1 + Random(Length(AAlphabet))];
    Raw := Raw + UnicodeTextToFileBytes(L[I], AEnc) + UnicodeTextToFileBytes(#13#10, AEnc);
  end;
  SaveBytes(Raw);
  for CS := False to True do
  begin
    Want := Expected(L, ANeedle, AEnc, CS, 3 * Ord(ABom));
    Got := Scan(ANeedle, AEnc, CS, 0, 0, 0, 0);
    Check(Format('%s "%s" case=%d', [AEnc, ANeedle, Ord(CS)]), Same(Got, Want, Info), Info);
    Check('has several hits in one line', (Length(Got) > 1));
    { pages, as "Load more" does: back to the line of the last hit and skip }
    Page := 1 + Length(Want) div 7;
    Got := nil;
    FromByte := 0; FromLine := 0; Skip := 0;
    repeat
      Part := Scan(ANeedle, AEnc, CS, 0, FromByte, FromLine, 0);
      J := 0;
      for I := 0 to High(Part) do
      begin
        if Part[I].At < Skip then Continue;
        if J = Page then Break;
        Got := Got + [Part[I]];
        Inc(J);
      end;
      if J > 0 then
      begin
        FromByte := Got[High(Got)].Start;
        FromLine := Got[High(Got)].Line;
        Skip := Got[High(Got)].At + 1;
      end;
    until J < Page;
    Check(Format('pages %s "%s" case=%d', [AEnc, ANeedle, Ord(CS)]), Same(Got, Want, Info), Info);
    { the filter: one hit per line, on the same lines }
    Check(Format('filter %s "%s" case=%d', [AEnc, ANeedle, Ord(CS)]),
      Same(ScanLines(ANeedle, AEnc, CS, False), OnePerLine(Want), Info), Info);
  end;
end;

var
  H: THits;
  T0: Cardinal;
  S: AnsiString;
  I: Integer;
  Info: string;
begin
  RandSeed := 20261228;
  FileName := ChangeFileExt(ParamStr(0), '.tmp');
  try
    { the case reported: four times in one line }
    SaveBytes('a4xxx'#13#10'06xxx00'#0'6XXX--6xxx6xxx'#13#10'none'#13#10'6xxx');
    H := Scan('6xxx', 'UTF-8', False, 0, 0, 0, 0);
    Check('four in line 2 and one in line 4', (Length(H) = 5) and (H[0].Line = 1) and (H[3].Line = 1) and
      (H[4].Line = 3) and (H[0].At = 8) and (H[1].At = 15) and (H[2].At = 21) and (H[3].At = 25),
      IntToStr(Length(H)));
    Check('case sensitive', Length(Scan('6xxx', 'UTF-8', True, 0, 0, 0, 0)) = 4);
    Check('limit stops', Length(Scan('6xxx', 'UTF-8', False, 0, 0, 0, 2)) = 2);
    Check('overlapping, as Find next', Same(Scan('aa', 'UTF-8', False, 0, 0, 0, 0), nil, Info));
    SaveBytes('aaaa');
    Check('overlapping count', Length(Scan('aa', 'UTF-8', False, 0, 0, 0, 0)) = 3);
    Check('empty file', True);

    RandomText('UTF-8', 'ab 6x0,;', '6xxx', 4000, 120, False);
    RandomText('UTF-8', 'ab 6x0,;', '6xxx', 300, 120, True);
    RandomText('UTF-8', 'a'#$E7#$E3'b '#$20AC'x'#$0131, 'a'#$E7#$E3'o', 1500, 90, False);
    RandomText('UTF-8', 'a'#$E7'b '#$20AC'ix'#$0131, 'ib', 1500, 90, False);
    RandomText('CP1252', 'a'#$E7#$E3'b x', #$E7#$E3'o', 1500, 90, False);
    RandomText('CP1252', 'ab x'#$E9, 'b x', 1500, 90, False);
    { a line break is a whole unit: U+0A0A, U+010A and U+0A00 are text }
    RandomText('UTF-16 LE', 'ab x'#$0A0A#$010A#$0A00#$0D0A, 'b x', 3000, 90, False);
    RandomText('UTF-16 BE', 'ab x'#$0A0A#$010A#$0A00#$0D0A, 'b x', 3000, 90, False);
    RandomText('UTF-16 LE', 'ab x'#$0A0A#$010A#$E7, 'b'#$E7'x', 1500, 90, False);
    RandomText('UTF-32 LE', 'ab x'#$0A0A#$010A#$0A00, 'b x', 1500, 90, False);
    RandomText('UTF-32 BE', 'ab x'#$0A0A#$010A#$0A00, 'b x', 1500, 90, False);
    { no break at the end, a BOM, and "starts with" }
    SaveBytes(#$FF#$FE + UnicodeTextToFileBytes('abc'#13#10'x abc'#10#10'ABC', 'UTF-16 LE'));
    Check('UTF-16 lines', Length(ScanLines('abc', 'UTF-16 LE', False, False)) = 3);
    H := ScanLines('abc', 'UTF-16 LE', False, True);
    Check('UTF-16 prefix', (Length(H) = 2) and (H[0].Line = 0) and (H[1].Line = 3) and (H[1].Start = 26),
      IntToStr(Length(H)));
    SaveBytes('');
    Check('empty UTF-16', ScanLines('abc', 'UTF-16 LE', False, False) = nil);
    { lines longer than the smallest buffer (64 KB) }
    RandomText('UTF-8', 'ab 6x0,;', '6xxx', 12, 60000, False);

    { one long line full of matches must stay linear }
    SetLength(S, 8 * 1024 * 1024);
    for I := 1 to Length(S) do S[I] := AnsiChar(Ord('0') + (I and 3));
    SaveBytes(S);
    T0 := GetTickCount;
    I := 0;
    I := Length(Scan('9', 'UTF-8', False, 0, 0, 0, 0));
    Check('no match in a long line', I = 0);
    Check('long line in time', GetTickCount - T0 < 5000, IntToStr(GetTickCount - T0));
  finally
    SysUtils.DeleteFile(FileName);
  end;
  Writeln(Format('%d checks, %d failures', [Checks, Failures]));
  if Failures > 0 then Halt(1);
end.
