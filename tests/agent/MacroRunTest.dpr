program MacroRunTest;

{ Python macro run without screen: preview sample, parameters and the result file. }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, System.IOUtils, uMacroRun, uTextEncoding;

var
  Checks, Fails: Integer;
  Root: string;

procedure Check(const Name: string; Value: Boolean);
begin
  Inc(Checks);
  if not Value then
  begin
    Inc(Fails);
    Writeln('FAIL: ', Name);
  end;
end;

procedure TestSample;
var
  T: Int64;
  R: TArray<Int64>;
  I: Integer;
  Ok: Boolean;
begin
  for T in TArray<Int64>.Create(1, 199, 200, 201, 202, 260, 1000, 2000000001, 9000000000000) do
  begin
    R := MacroSampleRows(T, 200);
    Check(Format('size for %d', [T]), Length(R) = Integer(T) * Ord(T < 200) + 200 * Ord(T >= 200));
    Ok := (R[0] = 0) and (R[High(R)] = T - 1);
    for I := 1 to High(R) do
      Ok := Ok and (R[I] > R[I - 1]);
    Check(Format('ordered from first to last for %d', [T]), Ok);
  end;
  R := MacroSampleRows(1000000, 200);
  Check('three parts', (R[79] = 79) and (R[80] > 490000) and (R[139] < 510000) and (R[140] = 999940));
  Check('nothing', (MacroSampleRows(0, 200) = nil) and (MacroSampleRows(-1, 200) = nil));
end;

const
  CODE =
    'import re'#13#10 +
    '"""'#13#10'FAKE = 1  # @param inside a text'#13#10'"""'#13#10 +
    'COL = 2  # @param Número da coluna'#13#10 +
    'SEP=";"#@param: Separador'#13#10 +
    'RATE = 1.5	# @param'#13#10 +
    'KEEP = True  # @param Manter'#13#10 +
    'PAT = r''a\d#"''  # @param Padrão'#13#10 +
    'ESC = ''x\t\\\''\u00e9''  # @param Escapes'#13#10 +
    'PLAIN = 9'#13#10 +
    'LIST = [1]  # @param no'#13#10 +
    'F = f"{COL}"  # @param no'#13#10 +
    'EXPR = 1 + 2  # @param no'#13#10 +
    'OCT = 007  # @param no'#13#10 +
    'COL == 3  # @param no'#13#10 +
    'NOTE = 1  # @parameter no'#13#10 +
    'COL = 7  # @param second time'#13#10 +
    'def transform(line, ctx):'#13#10 +
    '    IN = 1  # @param no'#13#10 +
    '    return line'#13#10;

function Names(const P: TArray<TMacroParam>): string;
var
  R: TMacroParam;
begin
  Result := '';
  for R in P do
    Result := Result + R.Name + ' ';
end;

procedure TestParams;
var
  P, Q: TArray<TMacroParam>;
  S, V: string;
  A, B: TStringList;
  I, Diff: Integer;
begin
  P := MacroParams(CODE);
  Check('found: ' + Names(P), Names(P) = 'COL SEP RATE KEEP PAT ESC ');
  if Length(P) <> 6 then Exit;
  Check('captions', (P[0].Caption = 'Número da coluna') and (P[1].Caption = 'Separador') and (P[2].Caption = 'RATE'));
  Check('kinds', (P[0].Kind = mpkInteger) and (P[1].Kind = mpkText) and (P[2].Kind = mpkNumber) and
    (P[3].Kind = mpkBoolean) and (P[4].Kind = mpkText));
  Check('values', (P[0].Value = '2') and (P[1].Value = ';') and (P[2].Value = '1.5') and (P[3].Value = 'True') and
    (P[4].Value = 'a\d#"') and (P[5].Value = 'x'#9'\''é'));
  Check('same values, same code', MacroSetParams(CODE, P) = CODE);

  P[0].Value := '-15';
  { Text that would be code if it were pasted as is. }
  P[1].Value := '"; import os #'#13#10'\"""日本';
  P[2].Value := '0,25';
  P[3].Value := 'False';
  P[4].Value := 'C:\x\new';
  S := MacroSetParams(CODE, P);
  Q := MacroParams(S);
  Check('same parameters', Names(Q) = Names(P));
  if Length(Q) = 6 then
  begin
    Check('integer', Q[0].Value = '-15');
    Check('text comes back the same', Q[1].Value = P[1].Value);
    Check('decimal comma', Q[2].Value = '0.25');
    Check('boolean', Q[3].Value = 'False');
    Check('backslash', Q[4].Value = P[4].Value);
    Check('captions stay', Q[0].Caption = P[0].Caption);
  end;
  A := TStringList.Create;
  B := TStringList.Create;
  try
    A.Text := CODE;
    B.Text := S;
    Diff := 0;
    Check('same number of lines', A.Count = B.Count);
    for I := 0 to A.Count - 1 do
      Inc(Diff, Ord(A[I] <> B[I]));
    Check('only the changed lines', Diff = 5);
  finally
    A.Free;
    B.Free;
  end;
  { For the engine test: Python has to read these values the same way. }
  if ParamStr(1) <> '' then
    TFile.WriteAllText(ParamStr(1), S, TEncoding.UTF8);

  P[0].Value := '1; import os';
  Check('bad value changes nothing', Pos('COL = 2 ', MacroSetParams(CODE, P)) > 0);
  for V in TArray<string>.Create('', ' ', '-', '1.2', '1a', '007', '1e3', '１') do
    Check('not an integer: ' + V, not MacroParamValue(mpkInteger, V, S));
  for V in TArray<string>.Create('', '.', '1.', '.5', '1.234,5', '1,2,3', 'nan') do
    Check('not a number: ' + V, not MacroParamValue(mpkNumber, V, S));
  Check('integer', MacroParamValue(mpkInteger, ' 10 ', S) and (S = '10'));
  Check('zero', MacroParamValue(mpkInteger, '0', S));
  Check('no parameters', (MacroParams('') = nil) and (MacroParams('def transform(line, ctx):'#10'  return line') = nil));
end;

procedure TestResult;
var
  P, F, L: string;
  H: TFileStream;
begin
  P := Root + 'r.txt.part';
  F := Root + 'r.txt';
  TFile.WriteAllText(P, 'new');
  TFile.WriteAllText(F, 'old');
  Check('commit', MacroCommitResult(P, F));
  Check('replaced', (TFile.ReadAllText(F) = 'new') and not FileExists(P));
  Check('commit nothing', not MacroCommitResult(P, F));
  Check('previous result stays', TFile.ReadAllText(F) = 'new');
  Check('drop nothing', MacroDropResult(P));
  H := TFileStream.Create(P, fmCreate);
  try
    Check('drop while in use', not MacroDropResult(P));
  finally
    H.Free;
  end;
  Check('drop', MacroDropResult(P) and not FileExists(P));

  Check('same path', MacroSameFile(F, UpperCase(F)));
  Check('dots', MacroSameFile(F, Root + 'x\..\r.txt'));
  L := Root + 'link.txt';
  if CreateHardLink(PChar(L), PChar(F), nil) then
    Check('hard link', MacroSameFile(F, L));
  TFile.WriteAllText(Root + 'other.txt', 'new');
  Check('other file', not MacroSameFile(F, Root + 'other.txt'));
  Check('new file', not MacroSameFile(F, Root + 'none.txt'));
  Check('empty', not MacroSameFile('', ''));
end;

{ The result of the panel saved to a file: only the lines, as in the source. }
procedure TestSaveLines;
var
  L: TStringList;
  Src, Dst: string;

  function Saved(const ASrc: TBytes; const AEnc: string; AWant: TBytes; ALossy: Integer = 0): Boolean;
  var
    Got: TBytes;
  begin
    TFile.WriteAllBytes(Src, ASrc);
    TFile.WriteAllText(Dst, 'old and longer content, to be replaced');
    Result := MacroSaveLines(Dst, Src, AEnc, L) = ALossy;
    Got := TFile.ReadAllBytes(Dst);
    Result := Result and (Length(Got) = Length(AWant)) and
      ((AWant = nil) or CompareMem(@Got[0], @AWant[0], Length(AWant)));
    Result := Result and not FileExists(Dst + MACRO_PART_EXT);
  end;

begin
  Src := Root + 'src.txt';
  Dst := Root + 'saved.txt';
  L := TStringList.Create;
  try
    L.Add('linha: 1 a'#$00E7#$00E3'o');
    L.Add('');
    L.Add('[INFO] text of the user');
    Check('UTF-8 LF', Saved(BytesOf('x'#10'y'#10), 'UTF-8',
      TEncoding.UTF8.GetBytes(L[0] + #10#10 + L[2] + #10)));
    Check('UTF-8 CRLF', Saved(BytesOf('x'#13#10'y'#13#10), 'UTF-8',
      TEncoding.UTF8.GetBytes(L[0] + #13#10#13#10 + L[2] + #13#10)));
    Check('UTF-8 with mark', Saved(TEncoding.UTF8.GetPreamble + BytesOf('x'#10), 'UTF-8',
      TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(L[0] + #10#10 + L[2] + #10)));
    Check('Windows-1252', Saved(BytesOf('x'#13#10), 'Windows-1252',
      TEncoding.GetEncoding(1252).GetBytes(L[0] + #13#10#13#10 + L[2] + #13#10)));
    Check('UTF-16 LE', Saved(TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes('x'#13#10), 'UTF-16 LE',
      TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(L[0] + #13#10#13#10 + L[2] + #13#10)));
    Check('UTF-16 BE', Saved(TEncoding.BigEndianUnicode.GetPreamble +
      TEncoding.BigEndianUnicode.GetBytes('x'#13#10), 'UTF-16 BE', TEncoding.BigEndianUnicode.GetPreamble +
      TEncoding.BigEndianUnicode.GetBytes(L[0] + #13#10#13#10 + L[2] + #13#10)));
    L.Text := #$65E5#$672C;
    Check('does not fit', Saved(BytesOf('x'#13#10), 'Windows-1252', BytesOf('??'#13#10), 1));
  finally
    L.Free;
  end;
end;

begin
  Root := IncludeTrailingPathDelimiter(TPath.GetTempPath) + 'ff_macrorun_' + IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(Root);
  try
    try
      TestSample;
      TestParams;
      TestResult;
      TestSaveLines;
    except
      on E: Exception do
        Check('exception ' + E.ClassName + ': ' + E.Message, False);
    end;
  finally
    TDirectory.Delete(ExcludeTrailingPathDelimiter(Root), True);
  end;
  Writeln(Format('MacroRunTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then
    Halt(1);
end.
