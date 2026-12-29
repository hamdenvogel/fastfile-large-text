program FastMergeToolsTest;

{ FastMerge tools: column rules, comparison by key, patch, merge by rule, three files, moved
  blocks and difference kinds. Results are checked against simple in-memory versions.

  FastMergeToolsTest [part]     the checks, or one part (rules, lines, key, keymodes, keyrnd, patch, patchrnd,
                                merge, moved, three)
  FastMergeToolsTest bench MB   times of the key comparison and of the patch }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, StrUtils, Classes, Math, Generics.Collections, uFastFilePaths, uHugeDiff,
  uDiffRules, uKeyDiff, uPatchApply;

var
  Dir: string;
  Checks, Failures: Integer;
  Cur: TKeyDiff;
  CurD: THugeDiff;

{ "part 0of4": only one case in four. }
function Mine(T: Integer): Boolean;
var
  P: TArray<string>;
begin
  P := ParamStr(2).Replace('of', '/').Split(['/']);
  Result := (Length(P) <> 2) or (T mod StrToInt(P[1]) = StrToInt(P[0]));
end;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  if Failures < 40 then Writeln('FAIL ', AName, '  ', AInfo);
  Flush(Output);
end;

procedure PutFile(const AName: string; const AData: RawByteString);
var
  F: TFileStream;
begin
  if Assigned(Cur) then Cur.CloseFiles;
  if Assigned(CurD) then CurD.CloseViews;
  F := TFileStream.Create(Dir + AName, fmCreate);
  try
    if AData <> '' then F.WriteBuffer(AData[1], Length(AData));
  finally
    F.Free;
  end;
end;

function GetFile(const AName: string): RawByteString;
var
  F: TFileStream;
begin
  F := TFileStream.Create(Dir + AName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Result <> '' then F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

function Canon(const R: TDiffRules; const S: string; ADelim: Char = #0; const ACols: string = ''): string;
var
  X: TDiffRuleSet;
  U: UTF8String;
  N: NativeInt;
  T: UTF8String;
begin
  X := TDiffRuleSet.Create(R, ADelim, DiffParseCols(ACols, nil), True);
  try
    U := UTF8Encode(S);
    N := X.Canon(PByte(PAnsiChar(U)), Length(U));
    SetString(T, PAnsiChar(X.Buffer), N);
    Result := string(T);
  finally
    X.Free;
  end;
end;

procedure RuleChecks;
var
  V, D, C: TDiffRules;
  L: TArray<string>;
  Ok: Boolean;

  procedure Same(const R: TDiffRules; const A, B: string; AEqual: Boolean = True);
  begin
    Check('"' + A + '" / "' + B + '"', (Canon(R, A) = Canon(R, B)) = AEqual, Canon(R, A) + ' / ' + Canon(R, B));
  end;

begin
  V := TDiffRules.Default;
  V.ByValue := True;
  Same(V, '10,00', '10.0');
  Same(V, 'x = 10,50;', 'x = 10.5;');
  Same(V, '1.234,50', '1,234.5');
  Same(V, '1.234.567', '1234567');
  Same(V, '-0,0', '0');
  Same(V, '+5', '5');
  Same(V, '0.500', '0,5');
  Same(V, '10', '11', False);
  Same(V, '-5', '5', False);
  Same(V, '007', '7', False);
  Same(V, '1.000', '1', False);
  Same(V, '1.000', '1000', False);
  Same(V, '1.2.3', '1.23', False);
  Same(V, '1.2.3', '123', False);
  Same(V, 'a10,0', 'a10', False);
  Same(V, '10.0.0.1', '10.0.0.10', False);
  Same(V, 'é 3,10 ç', 'é 3.1 ç');
  D := TDiffRules.Default;
  D.IgnoreDates := True;
  Same(D, '2026-12-29 10:20:30 ok', '2025-01-02 00:00:01 ok');
  Same(D, '2026-12-29T10:20:30.123Z ok', '2025-01-02T00:00:01+03:00 ok');
  Same(D, '29/12/2026;x', '01/01/1999;x');
  Same(D, '[10:20] a', '[23:59:59,123] a');
  Same(D, '2026-12-29 ok', '2026-12-29 no', False);
  Same(D, '10.20.30.40', '10.20.30.41', False);
  Same(D, '123456', '123457', False);
  Same(D, 'v12-10-2026x', 'v12-10-2027x', False);
  C := TDiffRules.Default;
  Check('ignored column', Canon(C, 'a;b;c', ';', '2') = Canon(C, 'a;zzz;c', ';', '2'));
  Check('other column', Canon(C, 'a;b;c', ';', '2') <> Canon(C, 'a;b;d', ';', '2'));
  Check('quoted delimiter', Canon(C, 'a;"b;1";c', ';', '2') = Canon(C, 'a;"x;2;3";c', ';', '2'));
  Check('field count', Canon(C, 'a;b', ';', '2') <> Canon(C, 'a;b;', ';', '2'));
  C.Fixed := True;
  Check('fixed range', Canon(C, 'abcXYdef', #0, '4-5') = Canon(C, 'abc12def', #0, '4-5'));
  Check('fixed utf-8', Canon(C, 'éãçXYdef', #0, '4-5') = Canon(C, 'éãç12def', #0, '4-5'));
  Check('fixed rest', Canon(C, 'abcXYdef', #0, '4-5') <> Canon(C, 'abcXYdeg', #0, '4-5'));
  L := DiffSplitText('a;"b;c";"d ""e""";;f', ';');
  Check('split', (Length(L) = 5) and (L[1] = 'b;c') and (L[2] = 'd "e"') and (L[3] = '') and (L[4] = 'f'),
    string.Join('|', L));
  Check('guess ;', DiffGuessDelim(['a;b;1,5', 'c;d;2,5']) = ';');
  Check('guess tab', DiffGuessDelim(['a'#9'b', 'c'#9'd']) = #9);
  Check('decimal .', DiffGuessDecimal(['a 1.255', 'b 2.5'], ';') = '.');
  Check('decimal ,', DiffGuessDecimal(['a;1.255;2,55'], ';') = ',');
  Check('decimal ?', DiffGuessDecimal(['a;1.255'], ';') = #0);
  Check('guess none', DiffGuessDelim(['one line', 'other text']) = #0);
  Ok := False;
  try
    DiffParseCols('id,nope', ['id', 'name']);
  except
    on E: EDiffRule do Ok := E.Message = 'nope';
  end;
  Check('unknown column', Ok);
  Check('by name', DiffInCols(DiffParseCols('NAME', ['id', 'name']), 2));
end;

function Diff(D: THugeDiff; const AOpt: THdOptions; const L: string = 'l.txt';
  const R: string = 'r.txt'): Int64;
begin
  D.Start(Dir + L, Dir + R, AOpt);
  D.WaitDone;
  Check('state', D.State = hsDone, D.Error);
  Result := D.DiffTotal;
end;

procedure LineRules;
var
  D: THugeDiff;
  O: THdOptions;
  L, R: RawByteString;
  I, Real1: Integer;
  T: Int64;
  Tick: Cardinal;
begin
  D := THugeDiff.Create;
  try
    O := THdOptions.Default;
    PutFile('l.txt', 'id;when;v'#10'1;2026-01-01 10:00;10,50'#10'2;x;3'#10);
    PutFile('r.txt', 'id;when;v'#10'1;2025-07-09 23:10;10,50'#10'2;x;3,0'#10);
    Check('no rules', Diff(D, O) = 1);
    O.Rules.IgnoreDates := True;
    O.Rules.ByValue := True;
    Check('dates and value', Diff(D, O) = 0);
    O.Rules := TDiffRules.Default;
    O.Rules.Header := True;
    O.Rules.Ignore := 'when,v';
    Check('columns by name', Diff(D, O) = 0);
    O.Rules.Ignore := 'when';
    Check('one column', (Diff(D, O) = 1) and (D.DiffLines = 1));
    { Every line changes a little; some change for real; lines are inserted in between. }
    O.Rules := TDiffRules.Default;
    O.Rules.Tolerance := 0.01;
    L := '';
    R := '';
    Real1 := 0;
    RandSeed := 5;
    for I := 1 to 30000 do
    begin
      L := L + RawByteString(Format('%d;%d.25'#10, [I, I mod 977]));
      if I mod 997 = 0 then
      begin
        R := R + RawByteString(Format('%d;%d.75'#10, [I, I mod 977]));
        Inc(Real1);
      end
      else
        R := R + RawByteString(Format('%d;%d.255'#10, [I, I mod 977]));
    end;
    PutFile('l.txt', L);
    PutFile('r.txt', R);
    Tick := GetTickCount;
    T := Diff(D, O);
    Check('tolerance', (T = Real1) and (D.DiffLines = Real1), Format('%d of %d', [T, Real1]));
    Check('tolerance time', GetTickCount - Tick < 5000, IntToStr(GetTickCount - Tick));
    PutFile('l.txt', '9999999;new.a'#10'9999998;new.b'#10 + L);
    T := Diff(D, O);
    Check('tolerance shifted', T = Real1 + 1, Format('%d of %d', [T, Real1 + 1]));
    PutFile('l.txt', 'a 1.00'#10'b 1.00'#10);
    PutFile('r.txt', 'a 1.01'#10'b 1.02'#10);
    Check('tolerance edge', (Diff(D, O) = 1) and (D.DiffLines = 1), IntToStr(D.DiffLines));
  finally
    D.Free;
  end;
end;

{ One difference of the simple version: key, left and right lines. }
{ Files of several pieces: every mode gives the same answer, and it can be stopped at any time. }
procedure KeyModes;
var
  K: TKeyDiff;
  O: TKeyOptions;
  F: array[THdSide] of TStringBuilder;
  I, N, M, Ch, OL, OR_: Integer;
  T: string;
  C: Cardinal;
begin
  F[hdLeft] := TStringBuilder.Create;
  F[hdRight] := TStringBuilder.Create;
  N := 900000;
  Ch := 0;
  OL := 0;
  OR_ := 0;
  for I := 1 to N do
  begin
    { Quotes with the separator inside, on one side only. }
    T := Format('%d;name %d;%d'#10, [I, I * 7, I mod 977]);
    if I mod 10007 = 0 then
    begin
      F[hdLeft].Append(Format('"k;%d";a'#10, [I]));
      F[hdRight].Append(Format('"k;%d";a'#10, [I]));
    end;
    if I mod 5003 = 0 then begin F[hdLeft].Append(T); Inc(OL); end
    else if I mod 7001 = 0 then begin F[hdRight].Append(T); Inc(OR_); end
    else if I mod 3001 = 0 then
    begin
      F[hdLeft].Append(T);
      F[hdRight].Append(Format('"%d";name %d;x'#10, [I, I * 7]));
      Inc(Ch);
    end
    else
    begin
      F[hdLeft].Append(T);
      if I mod 2 = 0 then F[hdRight].Append(T)
      else F[hdRight].Append(Format('"%d";name %d;%d'#10, [I, I * 7, I mod 977]));
    end;
  end;
  { The right one starts elsewhere. }
  PutFile('l.txt', RawByteString(F[hdLeft].ToString));
  PutFile('r.txt', RawByteString('0;first;0'#10 + F[hdRight].ToString));
  Inc(OR_);
  F[hdLeft].Free;
  F[hdRight].Free;
  O := Default(TKeyOptions);
  O.Key := '1';
  O.Rules.Delim := ';';
  K := TKeyDiff.Create;
  try
    for M := 0 to 4 do
    begin
      K.Mode := kmOnePass;
      K.Threads := 0;
      K.MaxMemory := 0;
      case M of
        1: K.Mode := kmSieve;
        2: K.MaxMemory := 1 shl 20;
        3: K.Threads := 1;
        4: K.Mode := kmAuto;
      end;
      K.Start(Dir + 'l.txt', Dir + 'r.txt', O);
      K.WaitDone;
      Check('mode ' + IntToStr(M), (K.State = hsDone) and (K.Total(kkChanged) = Ch) and
        (K.Total(kkOnlyLeft) = OL) and (K.Total(kkOnlyRight) = OR_) and
        (K.TwoPass = (M = 1)) and ((K.TempBytes > 0) = (M = 2)),
        Format('%s %d/%d %d/%d %d/%d temp %d', [K.Error, K.Total(kkChanged), Ch, K.Total(kkOnlyLeft), OL,
        K.Total(kkOnlyRight), OR_, K.TempBytes]));
    end;
    for M := 0 to 11 do
    begin
      if Odd(M) then K.Mode := kmSieve else K.Mode := kmOnePass;
      K.MaxMemory := IfThen(M mod 3 = 0, 1 shl 20, 0);
      K.Start(Dir + 'l.txt', Dir + 'r.txt', O);
      Sleep(M * 7);
      C := GetTickCount;
      K.Stop;
      K.WaitDone;
      Check('stopped ' + IntToStr(M), (K.State in [hsStopped, hsDone]) and (GetTickCount - C < 1000));
    end;
  finally
    K.Free;
  end;
end;

procedure KeyRandom;
var
  K: TKeyDiff;
  O: TKeyOptions;
  T, I, J, N: Integer;
  A, B: TStringList;
  Left: TDictionary<string, string>;
  S, Key: string;
  Ch, OL, OR_: Integer;
  C: Char;
  F: TArray<string>;
begin
  K := TKeyDiff.Create;
  Cur := K;
  A := TStringList.Create;
  B := TStringList.Create;
  Left := TDictionary<string, string>.Create;
  try
    for T := 1 to 150 do
    begin
      if not Mine(T) then Continue;
      RandSeed := T;
      if Odd(T) then C := ';' else C := #9;
      A.Clear;
      B.Clear;
      Left.Clear;
      N := Random(400);
      Ch := 0;
      OL := 0;
      OR_ := 0;
      for I := 1 to N do
      begin
        S := Format('k%d%sv%d%s%d', [I, C, Random(5), C, Random(100)]);
        case Random(10) of
          0: begin A.Add(S); Inc(OL); end;
          1: begin B.Add(S); Inc(OR_); end;
          2: begin A.Add(S); B.Add(S + 'x'); Inc(Ch); end;
        else
          A.Add(S);
          B.Add(S);
        end;
      end;
      for I := B.Count - 1 downto 1 do B.Exchange(I, Random(I + 1));
      A.LineBreak := #10;
      B.LineBreak := #13#10;
      A.Insert(0, 'id' + C + 'v' + C + 'n');
      B.Insert(0, 'id' + C + 'v' + C + 'n');
      PutFile('l.txt', RawByteString(A.Text));
      PutFile('r.txt', RawByteString(B.Text));
      O := Default(TKeyOptions);
      O.Key := 'id';
      O.Rules.Header := True;
      O.Rules.Delim := C;
      K.Parts := 1 + T mod 7;
      { One pass, two passes, very little memory (temporary file), one core. }
      case T mod 4 of
        1: K.Mode := kmSieve;
        2: K.Mode := kmOnePass;
      else
        K.Mode := kmAuto;
      end;
      K.MaxMemory := IfThen(T mod 3 = 0, 1, 0);
      K.Threads := IfThen(T mod 5 = 0, 1, 0);
      K.Start(Dir + 'l.txt', Dir + 'r.txt', O);
      K.WaitDone;
      Check('key state', K.State = hsDone, K.Error);
      Check('key counts ' + IntToStr(T), (K.Total(kkChanged) = Ch) and (K.Total(kkOnlyLeft) = OL) and
        (K.Total(kkOnlyRight) = OR_) and (K.Same = N - Ch - OL - OR_) and (K.Count = Ch + OL + OR_),
        Format('%d/%d %d/%d %d/%d', [K.Total(kkChanged), Ch, K.Total(kkOnlyLeft), OL,
        K.Total(kkOnlyRight), OR_]));
      for I := 0 to Min(K.Count, 20) - 1 do
      begin
        Key := K.KeyText(I);
        if K.Items[I].Line[hdLeft] > 0 then
        begin
          F := DiffSplitText(A[K.Items[I].Line[hdLeft] - 1], C);
          Check('left line', F[0] = Key, Key);
        end;
        if K.Items[I].Line[hdRight] > 0 then
        begin
          F := DiffSplitText(B[K.Items[I].Line[hdRight] - 1], C);
          Check('right line', F[0] = Key, Key);
        end;
        if K.Items[I].Kind = kkChanged then
        begin
          Check('changed column', (Length(K.ChangedCols(I)) = 1) and (K.ColName(K.ChangedCols(I)[0]) = 'n'));
          J := K.Items[I].Line[hdLeft];
          Check('changed value', K.Fields(I, hdLeft)[2] + 'x' = K.Fields(I, hdRight)[2], IntToStr(J));
        end;
      end;
    end;
  finally
    Cur := nil;
    K.Free;
    A.Free;
    B.Free;
    Left.Free;
  end;
end;

procedure KeyChecks;
var
  K: TKeyDiff;
  O: TKeyOptions;
  Ok: Boolean;
  L, R: RawByteString;
  I: Integer;

  procedure Go(const AName: string; AChanged, ALeft, ARight, ASame: Int64);
  begin
    K.Start(Dir + 'l.txt', Dir + 'r.txt', O);
    K.WaitDone;
    Check(AName, (K.State = hsDone) and (K.Total(kkChanged) = AChanged) and (K.Total(kkOnlyLeft) = ALeft) and
      (K.Total(kkOnlyRight) = ARight) and (K.Same = ASame), Format('%s %d %d %d %d', [K.Error,
      K.Total(kkChanged), K.Total(kkOnlyLeft), K.Total(kkOnlyRight), K.Same]));
  end;

begin
  K := TKeyDiff.Create;
  Cur := K;
  try
    O := Default(TKeyOptions);
    O.Key := '1';
    { Repeated keys: equal lines first, the rest in order. }
    PutFile('l.txt', '1;a'#10'1;b'#10'1;c'#10'2;x'#10);
    PutFile('r.txt', '1;c'#10'2;x'#10'1;a'#10);
    Go('repeated', 0, 1, 0, 3);
    Check('repeated left', K.Fields(0, hdLeft)[1] = 'b');
    PutFile('r.txt', '1;c'#10'2;x'#10'1;q'#10'1;a'#10'1;z'#10);
    Go('repeated right', 1, 0, 1, 3);
    Check('repeated pair', (K.Items[0].Kind = kkChanged) and (K.Fields(0, hdRight)[1] = 'q'));
    { Tolerance, value and quotes. }
    PutFile('l.txt', '"1";"a";10,00'#10'2;b;5,00'#10);
    PutFile('r.txt', '2;b;5,02'#10'1;a;10.0'#10);
    Go('quotes', 2, 0, 0, 0);
    O.Rules.Delim := ';';
    O.Rules.ByValue := True;
    Go('by value', 1, 0, 0, 1);
    O.Rules.Tolerance := 0.05;
    Go('tolerance', 0, 0, 0, 2);
    O.Rules.Tolerance := 0.01;
    Go('small tolerance', 1, 0, 0, 1);
    Check('tolerance column', (Length(K.ChangedCols(0)) = 1) and (K.ChangedCols(0)[0] = 3));
    { Case and spaces. }
    O := Default(TKeyOptions);
    O.Key := '1';
    PutFile('l.txt', UTF8Encode('ÁGUA ;x'#10'b;y'#10));
    PutFile('r.txt', UTF8Encode('água;X'#10'B;y'#10));
    Go('case', 0, 2, 2, 0);
    O.IgnoreCase := True;
    O.IgnoreSpace := True;
    Go('ignore case', 0, 0, 0, 2);
    { Two encodings. }
    O := Default(TKeyOptions);
    O.Key := '1';
    PutFile('l.txt', UTF8Encode(#$FEFF'ação;1'#10'é;2'#10));
    PutFile('r.txt', RawByteString(#$FF#$FE) + RawByteString(AnsiString('')));
    begin
      var W: string := 'é;2'#13#10'ação;1'#13#10;
      SetLength(R, 2 + Length(W) * 2);
      R[1] := #$FF;
      R[2] := #$FE;
      Move(W[1], R[3], Length(W) * 2);
      PutFile('r.txt', R);
    end;
    Go('utf-16', 0, 0, 0, 2);
    { Fixed width. }
    O := Default(TKeyOptions);
    O.Rules.Fixed := True;
    O.Key := '1-4';
    O.Rules.Ignore := '9-10';
    PutFile('l.txt', '0001AAAA11BB'#10'0002AAAA11BB'#10'0003AAAA11BB'#10);
    PutFile('r.txt', '0003AAAA99BB'#10'0002AAAX11BB'#10'0009AAAA11BB'#10);
    Go('fixed', 1, 1, 1, 1);
    Check('fixed key', K.KeyText(1) = '0002', K.KeyText(1));
    Check('fixed column', (Length(K.ChangedCols(1)) = 1) and (K.ChangedCols(1)[0] = 2));
    { Mistakes. }
    Ok := False;
    O := Default(TKeyOptions);
    O.Key := 'nope';
    O.Rules.Header := True;
    PutFile('l.txt', 'a;b'#10'1;2'#10);
    try
      K.Start(Dir + 'l.txt', Dir + 'r.txt', O);
    except
      on E: EDiffRule do Ok := E.Message = 'nope';
    end;
    Check('unknown key', Ok);
    { Enough entries to use the disk: 2 parts of more than 2048 each. }
    L := '';
    R := '';
    for I := 1 to 60000 do
    begin
      L := L + RawByteString(IntToStr(I) + ';' + IntToStr(I * 7) + #10);
      R := R + RawByteString(IntToStr(60001 - I) + ';' + IntToStr((60001 - I) * 7) + #10);
    end;
    PutFile('l.txt', L);
    PutFile('r.txt', R + '70000;1'#10);
    O := Default(TKeyOptions);
    O.Key := '1';
    K.Parts := 2;
    Go('reversed', 0, 0, 1, 60000);
    K.MaxItems := 10;
    O.Key := '2';
    PutFile('r.txt', 'x;y'#10);
    Go('limit', 0, 60000, 1, 0);
    Check('limit list', (K.Count = 10) and (K.Differences = 60001));
    K.MaxItems := 1000;
    K.ExportCsv(Dir + 'out.csv', nil, nil, ['C', 'L', 'R'], ['a', 'b', 'c', 'd', 'e', 'f', 'g']);
    Check('csv', Length(string(GetFile('out.csv')).Split([#13#10'"L";"'])) = 10 + Ord(Pos(RawByteString('"R";"y"'), GetFile('out.csv')) = 0));
  finally
    Cur := nil;
    K.Free;
  end;
end;

procedure MakeText(ALines, AVar: Integer; A: TStringList);
var
  I: Integer;
begin
  A.Clear;
  for I := 1 to ALines do A.Add('v' + IntToStr(Random(AVar)) + StringOfChar('x', Random(5)));
end;

procedure Mutate(B: TStringList; AEdits, AVar: Integer);
var
  I, K: Integer;
begin
  for I := 1 to AEdits do
  begin
    K := Random(B.Count + 1);
    case Random(3) of
      0: if K < B.Count then B[K] := 'v' + IntToStr(Random(AVar));
      1: B.Insert(K, 'n' + IntToStr(Random(AVar)));
      2: if K < B.Count then B.Delete(K);
    end;
  end;
end;

function TextOf(A: TStringList; const AEol: string; ANoLast: Boolean): RawByteString;
var
  S: string;
begin
  A.LineBreak := AEol;
  S := A.Text;
  if ANoLast and (S <> '') then SetLength(S, Length(S) - Length(AEol));
  Result := RawByteString(S);
end;

{ What FastMerge exports, applied to the left file, gives the right one. }
procedure PatchRandom;
var
  D: THugeDiff;
  O: THdOptions;
  T: Integer;
  A, B: TStringList;
  Eol: string;
  R: TPatchResult;
begin
  D := THugeDiff.Create;
  A := TStringList.Create;
  B := TStringList.Create;
  try
    O := THdOptions.Default;
    O.IgnoreEol := False;
    for T := 1 to 250 do
    begin
      if not Mine(T) then Continue;
      RandSeed := T;
      MakeText(1 + Random(300), 3 + Random(300), A);
      B.Assign(A);
      Mutate(B, 1 + Random(12), 500);
      if Odd(T) then Eol := #10 else Eol := #13#10;
      PutFile('l.txt', TextOf(A, Eol, T mod 5 = 0));
      PutFile('r.txt', TextOf(B, Eol, T mod 7 = 0));
      if Diff(D, O) = 0 then Continue;
      D.ExportDiff(Dir + 'p.patch', False, nil, nil);
      D.CloseViews;
      try
        R := ApplyPatchFile(Dir + 'l.txt', Dir + 'p.patch', Dir + 'o.txt', nil, nil);
        Check('patch ' + IntToStr(T), GetFile('o.txt') = GetFile('r.txt'), Format('%d hunks', [R.Hunks]));
        Check('patch place ' + IntToStr(T), R.Moved = 0);
      except
        on E: Exception do Check('patch ' + IntToStr(T), False, E.ClassName + ' ' + E.Message);
      end;
    end;
  finally
    D.Free;
    A.Free;
    B.Free;
  end;
end;

procedure PatchChecks;
var
  R: TPatchResult;
  Bad: Integer;
  S, X: RawByteString;
  I: Integer;
  D: THugeDiff;
begin
  S := '';
  for I := 1 to 50 do S := S + RawByteString('line ' + IntToStr(I) + #10);
  PutFile('a.txt', S);
  { git style, no context, and a hunk that moved. }
  PutFile('p.patch', 'diff --git a/a.txt b/a.txt'#10'--- a/a.txt'#10'+++ b/a.txt'#10 +
    '@@ -3 +3 @@ x'#10'-line 3'#10'+LINE 3'#10'@@ -50,0 +51,2 @@'#10'+new 1'#10'+new 2'#10);
  R := ApplyPatchFile(Dir + 'a.txt', Dir + 'p.patch', Dir + 'o.txt', nil, nil);
  X := StringReplace(string(S), 'line 3'#10, 'LINE 3'#10, []) + 'new 1'#10'new 2'#10;
  Check('git -U0', GetFile('o.txt') = X);
  Check('git counts', (R.Hunks = 2) and (R.Added = 3) and (R.Removed = 1));
  PutFile('a.txt', 'top 1'#10'top 2'#10 + S);
  R := ApplyPatchFile(Dir + 'a.txt', Dir + 'p.patch', Dir + 'o.txt', nil, nil);
  Check('moved hunk', (R.Moved = 1) and (GetFile('o.txt') = 'top 1'#10'top 2'#10 + X));
  { Nothing is written when a hunk does not match. }
  SysUtils.DeleteFile(Dir + 'o.txt');
  PutFile('a.txt', StringReplace(string(S), 'line 3'#10, 'other'#10, []));
  Bad := 0;
  try
    ApplyPatchFile(Dir + 'a.txt', Dir + 'p.patch', Dir + 'o.txt', nil, nil);
  except
    on E: EPatchMismatch do if (E.Hunk = 1) and (E.Line = 3) then Bad := 1;
  end;
  Check('mismatch', (Bad = 1) and not FileExists(Dir + 'o.txt'));
  { Patch with several files. }
  PutFile('a.txt', S);
  PutFile('p.patch', '--- a/z.txt'#10'+++ b/z.txt'#10'@@ -1 +1 @@'#10'-zzz'#10'+yyy'#10 +
    '--- a/d/a.txt'#10'+++ b/d/a.txt'#10'@@ -1,2 +1,1 @@'#10'-line 1'#10' line 2'#10);
  R := ApplyPatchFile(Dir + 'a.txt', Dir + 'p.patch', Dir + 'o.txt', nil, nil);
  Check('several files', (R.Hunks = 1) and (GetFile('o.txt') = Copy(S, 8, MaxInt)));
  Bad := 0;
  PutFile('p.patch', 'hello'#10);
  try
    ApplyPatchFile(Dir + 'a.txt', Dir + 'p.patch', Dir + 'o2.txt', nil, nil);
  except
    on E: EPatchFormat do Bad := 1;
  end;
  Check('not a patch', (Bad = 1) and not FileExists(Dir + 'o2.txt'));
  { No break at the end of the file, before new lines. }
  PutFile('a.txt', 'one'#13#10'two');
  PutFile('p.patch', '--- a'#10'+++ b'#10'@@ -2 +2,2 @@'#10' two'#10'+three'#10);
  ApplyPatchFile(Dir + 'a.txt', Dir + 'p.patch', Dir + 'o.txt', nil, nil);
  Check('last line', GetFile('o.txt') = 'one'#13#10'two'#13#10'three'#13#10);
  { A UTF-8 patch on an ANSI file. }
  PutFile('l.txt', 'caf'#$E9' 1'#10'b'#10);
  PutFile('r.txt', 'caf'#$E9' 2'#10'b'#10);
  D := THugeDiff.Create;
  try
    Diff(D, THdOptions.Default);
    D.ExportDiff(Dir + 'p.patch', False, nil, nil);
  finally
    D.Free;
  end;
  ApplyPatchFile(Dir + 'l.txt', Dir + 'p.patch', Dir + 'o.txt', nil, nil);
  Check('ansi', GetFile('o.txt') = GetFile('r.txt'));
end;

{ Merge by rule: rows chosen one by one and saved give the same file as by hand. }
procedure RuleMerges;
var
  D: THugeDiff;
  T, I, J: Integer;
  A, B: TStringList;
  Rule: THdMergeRule;
  M: THdMarks;
  Rows, Exp: Int64;
  Before: Integer;
  Txt: string;
  K: THdKind;
  C: THdKindCounts;
  Sum: Int64;
begin
  D := THugeDiff.Create;
  CurD := D;
  A := TStringList.Create;
  B := TStringList.Create;
  try
    for T := 1 to 200 do
    begin
      if not Mine(T) then Continue;
      RandSeed := T;
      MakeText(1 + Random(200), 3 + Random(300), A);
      B.Assign(A);
      Mutate(B, 1 + Random(30), 100);
      PutFile('l.txt', TextOf(A, #10, False));
      PutFile('r.txt', TextOf(B, #10, False));
      Diff(D, THdOptions.Default);
      C := D.KindCounts;
      Sum := 0;
      for K := Low(THdKind) to High(THdKind) do Inc(Sum, C[K]);
      Check('kinds add up', Sum = D.Count);
      Rule := Default(THdMergeRule);
      Rule.Kinds := [hkChanged, hkOnlyLeft, hkOnlyRight, hkMoved];
      Rule.Text := 'V1';
      Rule.Where := T mod 3;
      Rule.CaseSensitive := T mod 11 = 0;
      Rule.Regex := T mod 4 = 0;
      M := D.FindMarks(Rule, nil, nil, Rows);
      Exp := 0;
      for I := 0 to D.Count - 1 do
        for J := 0 to D.Blocks[I].Rows - 1 do
        begin
          Txt := '';
          if (Rule.Where in [0, 1]) and (J < D.Blocks[I].Count[hdLeft]) then
            Txt := A[D.Blocks[I].Line[hdLeft] - 1 + J];
          if (Rule.Where in [0, 2]) and (J < D.Blocks[I].Count[hdRight]) then
            Txt := Txt + '|' + B[D.Blocks[I].Line[hdRight] - 1 + J];
          if not Rule.CaseSensitive and (Pos('v1', Txt) > 0) then Inc(Exp);
        end;
      Check('rule rows ' + IntToStr(T), Rows = Exp, Format('%d, expected %d', [Rows, Exp]));
      Before := D.Count;
      D.TakeMarks(M, htLeft);
      { Every marked row, and only those, takes the left side. }
      Exp := 0;
      for I := 0 to D.Count - 1 do
        if D.Blocks[I].Take <> htNone then Inc(Exp, D.Blocks[I].Rows);
      Check('rule taken ' + IntToStr(T), Exp = Rows);
      Check('rule none left ' + IntToStr(T), D.FindMarks(Rule, nil, nil, Rows) = nil);
      if M <> nil then D.Undo;
      Check('rule undo ' + IntToStr(T), (D.Count = Before) and (D.PendingCount(hdRight) = 0));
      if M <> nil then D.Redo;
      D.Save(hdRight, '', False, nil, nil, nil);
      if not D.NeedRecompare then
      begin
        Check('rule saved ' + IntToStr(T), D.FindMarks(Rule, nil, nil, Rows) = nil);
        Sum := D.DiffLines;
        { The rows left over are really the only differences. }
        Diff(D, THdOptions.Default);
        Check('rule result ' + IntToStr(T), (Sum = 0) = (D.DiffLines = 0));
      end;
    end;
    { Empty text: whole kinds. }
    PutFile('l.txt', 'a'#10'b'#10'c'#10'd'#10);
    PutFile('r.txt', 'a'#10'B'#10'c'#10'd'#10'e'#10);
    Diff(D, THdOptions.Default);
    Rule := Default(THdMergeRule);
    Rule.Kinds := [hkOnlyRight];
    M := D.FindMarks(Rule, nil, nil, Rows);
    Check('by kind', (Length(M) = 1) and (Rows = 1) and (D.Blocks[M[0].Block].Line[hdRight] = 5));
  finally
    CurD := nil;
    D.Free;
    A.Free;
    B.Free;
  end;
end;

procedure MovedChecks;
var
  D: THugeDiff;
  I, N: Integer;
  C: THdKindCounts;
  L: RawByteString;
begin
  D := THugeDiff.Create;
  CurD := D;
  try
    L := '';
    for I := 1 to 40 do L := L + RawByteString('row ' + IntToStr(I) + #10);
    PutFile('l.txt', 'moved one'#10'moved two'#10 + L);
    PutFile('r.txt', L + 'moved one'#10'moved two'#10);
    Diff(D, THdOptions.Default);
    C := D.KindCounts;
    Check('moved', (C[hkMoved] = 2) and (D.Count = 2) and (D.Blocks[0].Moved = 41) and
      (D.Blocks[1].Moved = 1));
    D.TakeRows(0, 1, 0, 1, htRight);
    N := 0;
    for I := 0 to D.Count - 1 do
      if (D.Blocks[I].Line[hdLeft] = 2) and (D.Blocks[I].Moved = 42) then Inc(N);
    Check('moved split', N = 1);
    PutFile('l.txt', '}'#10 + L);
    PutFile('r.txt', L + '}'#10);
    Diff(D, THdOptions.Default);
    Check('braces do not move', D.KindCounts[hkMoved] = 0);
    PutFile('l.txt', 'same text'#10 + L + 'x1'#10'same text'#10'x2'#10);
    PutFile('r.txt', L + 'x1'#10'x2'#10'same text'#10);
    Diff(D, THdOptions.Default);
    Check('ambiguous', D.KindCounts[hkMoved] = 0);
  finally
    CurD := nil;
    D.Free;
  end;
end;

{ Edits in places apart: three files merge with no conflict and give both changes. }
procedure ThreeFiles;
var
  D: THugeDiff;
  T, I, N, Conf: Integer;
  A, L, R, M: TStringList;
  C: THdKindCounts;
  S: string;
begin
  D := THugeDiff.Create;
  CurD := D;
  A := TStringList.Create;
  L := TStringList.Create;
  R := TStringList.Create;
  M := TStringList.Create;
  try
    for T := 1 to 200 do
    begin
      if not Mine(T) then Continue;
      RandSeed := T;
      A.Clear;
      for I := 1 to 200 do A.Add('line ' + IntToStr(I));
      L.Clear;
      R.Clear;
      M.Clear;
      Conf := 0;
      { Every 10 lines at most one change, by one side or by both. }
      for I := 0 to 199 do
      begin
        S := A[I];
        if I mod 10 <> 5 then
        begin
          L.Add(S);
          R.Add(S);
          M.Add(S);
          Continue;
        end;
        case Random(8) of
          0: begin L.Add(S + ' L'); R.Add(S); M.Add(S + ' L'); end;
          1: begin L.Add(S); R.Add(S + ' R'); M.Add(S + ' R'); end;
          2: begin R.Add(S); end;                         { left removed }
          3: begin L.Add(S); end;                         { right removed }
          4: begin L.Add(S); L.Add('ins L'); R.Add(S); M.Add(S); M.Add('ins L'); end;
          5: begin L.Add(S); R.Add('ins R'); R.Add(S); M.Add('ins R'); M.Add(S); end;
          6: begin L.Add(S + ' L'); R.Add(S + ' R'); M.Add(S + ' R'); Inc(Conf); end;
        else
          L.Add(S + ' B');
          R.Add(S + ' B');
          M.Add(S + ' B');
        end;
      end;
      PutFile('base.txt', TextOf(A, #10, False));
      PutFile('l.txt', TextOf(L, #10, False));
      PutFile('r.txt', TextOf(R, #10, False));
      Diff(D, THdOptions.Default);
      N := D.Merge3(Dir + 'base.txt', nil, nil);
      C := D.KindCounts;
      Check('conflicts ' + IntToStr(T), C[hkConflict] = Conf, Format('%d, expected %d', [C[hkConflict], Conf]));
      Check('resolved ' + IntToStr(T), N = C[hkPending]);
      for I := 0 to D.Count - 1 do
        if D.Blocks[I].Conflict then
          Check('base text', (D.Blocks[I].BaseCount = 1) and
            (Pos(D.BaseText(D.Blocks[I].Base, 1000), L[D.Blocks[I].Line[hdLeft] - 1]) = 1));
      D.Save(hdRight, '', False, nil, nil, nil);
      Check('merged ' + IntToStr(T), GetFile('r.txt') = TextOf(M, #10, False));
    end;
    { Random edits: whatever is resolved without a conflict is what only one side changed. }
    for T := 1 to 200 do
    begin
      if not Mine(T) then Continue;
      RandSeed := T;
      MakeText(50 + Random(100), 40, A);
      L.Assign(A);
      Mutate(L, Random(6), 1000);
      PutFile('base.txt', TextOf(A, #10, False));
      PutFile('l.txt', TextOf(L, #10, False));
      PutFile('r.txt', TextOf(A, #10, False));
      Diff(D, THdOptions.Default);
      D.Merge3(Dir + 'base.txt', nil, nil);
      for I := 0 to D.Count - 1 do
        Check('only left changed', D.Blocks[I].Take <> htRight);
      if D.KindCounts[hkConflict] = 0 then
      begin
        D.Save(hdRight, '', False, nil, nil, nil);
        Check('left wins ' + IntToStr(T), GetFile('r.txt') = GetFile('l.txt'));
      end;
    end;
  finally
    CurD := nil;
    D.Free;
    A.Free;
    L.Free;
    R.Free;
    M.Free;
  end;
end;

procedure Bench(AMb: Integer);
var
  F, G: TBufferedFileStream;
  I, N: Integer;
  S: RawByteString;
  K: TKeyDiff;
  O: TKeyOptions;
  T: Cardinal;
  D: THugeDiff;
begin
  F := TBufferedFileStream.Create(Dir + 'l.txt', fmCreate, 1 shl 20);
  G := TBufferedFileStream.Create(Dir + 'r.txt', fmCreate, 1 shl 20);
  N := AMb * 1024 * 16;
  for I := 1 to N do
  begin
    S := RawByteString(Format('%.10d;name %d;%d.25;some more text to fill the line'#10, [I, I * 7, I mod 977]));
    F.WriteBuffer(S[1], Length(S));
    if I mod 5000 = 0 then S[13] := 'N';
    G.WriteBuffer(S[1], Length(S));
  end;
  F.Free;
  G.Free;
  O := Default(TKeyOptions);
  O.Key := '1';
  K := TKeyDiff.Create;
  try
    T := GetTickCount;
    K.Start(Dir + 'l.txt', Dir + 'r.txt', O);
    K.WaitDone;
    T := Max(1, GetTickCount - T);
    Writeln(Format('key: %d rows a side, %d changed, %d ms, %.0f MB/s', [N, K.Total(kkChanged), T,
      (K.Info(hdLeft).Size + K.Info(hdRight).Size) / 1048576 / T * 1000]));
  finally
    K.Free;
  end;
  D := THugeDiff.Create;
  try
    T := GetTickCount;
    D.Start(Dir + 'l.txt', Dir + 'r.txt', THdOptions.Default);
    D.WaitDone;
    Writeln(Format('lines: %d differences, %d ms', [D.DiffTotal, GetTickCount - T]));
    D.ExportDiff(Dir + 'p.patch', False, nil, nil);
  finally
    D.Free;
  end;
  T := GetTickCount;
  ApplyPatchFile(Dir + 'l.txt', Dir + 'p.patch', Dir + 'o.txt', nil, nil);
  Writeln(Format('patch: %d ms', [GetTickCount - T]));
end;

{ No parameter: all of them. Each part has its own folder, so parts can run at the same time. }
function Part(const AName: string): Boolean;
begin
  Result := (ParamCount = 0) or SameText(ParamStr(1), AName);
end;

var
  Name: string;
begin
  Dir := IncludeTrailingPathDelimiter(EnsureFastFileTempSubDir('fmtools_test' + ParamStr(1) + ParamStr(2)));
  try
    if ParamStr(1) = 'bench' then
      Bench(StrToInt(ParamStr(2)))
    else
    begin
      if Part('rules') then RuleChecks;
      if Part('lines') then LineRules;
      if Part('key') then KeyChecks;
      if Part('keymodes') then KeyModes;
      if Part('keyrnd') then KeyRandom;
      if Part('patch') then PatchChecks;
      if Part('patchrnd') then PatchRandom;
      if Part('merge') then RuleMerges;
      if Part('moved') then MovedChecks;
      if Part('three') then ThreeFiles;
    end;
  except
    on E: Exception do
    begin
      Inc(Failures);
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
    end;
  end;
  for Name in TArray<string>.Create('l.txt', 'r.txt', 'a.txt', 'o.txt', 'o2.txt', 'base.txt', 'p.patch', 'out.csv') do
    SysUtils.DeleteFile(Dir + Name);
  Writeln('FastMergeToolsTest: ', Checks, ' checks, ', Failures, ' failures');
  if Failures > 0 then Halt(1);
end.
