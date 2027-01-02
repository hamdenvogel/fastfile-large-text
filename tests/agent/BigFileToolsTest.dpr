program BigFileToolsTest;

{ As outras rotinas, em um arquivo de mais de 4 GB (ver uBigTestFile): descaracterizar e desfazer,
  aplicar patch, comparar e gravar pelo FastMerge, linhas repetidas, textos frequentes, indice e
  contagem de linhas, em ANSI e UTF-16. Tudo e' comparado com o modelo, byte a byte.
  Com um nome no comando, roda so' aquela parte. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Math,
  System.Generics.Collections, Vcl.Forms, uMMF, uSmoothLoading, uAnonymize, uPatchApply, uHugeDiff,
  uLineStats, uZeroScanExactCount, uTextEncoding, uFastFilePaths, UnConsts,
  uBigTestFile in 'uBigTestFile.pas';

function Part(const AName: string): Boolean;
begin
  Result := (ParamCount = 0) or (ParamStr(1) = AName);
end;

procedure Save(const APath: string; const S: RawByteString);
var
  T: TFileStream;
begin
  T := TFileStream.Create(APath, fmCreate);
  try
    if S <> '' then T.WriteBuffer(S[1], Length(S));
  finally
    T.Free;
  end;
end;

{ O que a troca faz com cada linha nao depende da posicao dela: o esperado vem de um arquivo
  pequeno com as mesmas linhas, sem os zeros. }
procedure DoAnon;
var
  O: TAnonOptions;
  R: TAnonJobResult;
  B: TStringBuilder;
  Old, New: TModel;
  L: TArray<string>;
  I: Integer;
begin
  TextOf := function(G, I: Integer): string
    begin
      Result := Format('grupo %d linha %d;maria%d@empresa.com;%.3d.456.789-09;31/12/1999', [G, I, I, I mod 1000]);
    end;
  Build;
  O := AnonDefaultOptions;
  O.Key := 77;
  O.Consistent := True;
  O.SkipHeader := False;
  Old := Copy(M);
  B := TStringBuilder.Create;
  try
    for I := 0 to High(M) do B.Append(string(M[I].Text));
    Save(Dir + 'p.txt', RawByteString(B.ToString));
  finally
    B.Free;
  end;
  R := AnonApplyToFile(Dir + 'p.txt', Dir + 'p.bin', O, 'ANSI', nil, nil, nil);
  Check('descaracterizar o pequeno ' + R.ErrorMsg, R.Success);
  L := TFile.ReadAllText(Dir + 'p.txt', TEncoding.ANSI).Split([#13#10]);
  Check('mesmas linhas', Length(L) = Length(M));
  New := Copy(M);
  for I := 0 to High(M) do
  begin
    New[I].Text := RawByteString(L[I]);
    if I < High(M) then New[I].Text := New[I].Text + #13#10;
  end;
  Check('mudou', New[High(New)].Text <> Old[High(Old)].Text);
  R := AnonApplyToFile(F, Dir + 'j.bin', O, 'ANSI', nil, nil, nil);
  Check('descaracterizar ' + R.ErrorMsg, R.Success);
  M := New;
  Same('descaracterizar', F, 0, High(M));
  R := AnonSwapFile(ajkUndo, F, Dir + 'j.bin', nil);
  Check('desfazer ' + R.ErrorMsg, R.Success);
  M := Old;
  Same('desfazer', F, 0, High(M));
end;

procedure DoPatch;
var
  P: TStringBuilder;
  L: Int64;
  D, K, I: Integer;
  N: TModel;
  X: TLine;
  R: TPatchResult;
begin
  TextOf := nil;
  Build;
  P := TStringBuilder.Create;
  try
    P.Append('--- a/grande.txt'#10'+++ b/grande.txt'#10);
    D := 0;
    K := 0;
    N := nil;
    I := 0;
    for L in Spread(4) do
    begin
      { Troca a linha L e, em metade dos trechos, acrescenta outra. }
      while I < L - 1 do begin N := N + [M[I]]; Inc(I); end;
      X.Zeros := 0;
      P.AppendFormat('@@ -%d,2 +%d,%d @@'#10' %s'#10'-%s'#10'+nova %d'#10, [L - 1, L - 1 + D, 2 + K mod 2,
        string(M[L - 2].Text).TrimRight, string(M[L - 1].Text).TrimRight, L]);
      X.Text := RawByteString(Format('nova %d'#13#10, [L]));
      N := N + [X];
      if K mod 2 = 1 then
      begin
        P.AppendFormat('+mais %d'#10, [L]);
        X.Text := RawByteString(Format('mais %d'#13#10, [L]));
        N := N + [X];
        Inc(D);
      end;
      Inc(I);
      Inc(K);
    end;
    while I <= High(M) do begin N := N + [M[I]]; Inc(I); end;
    Save(Dir + 'p.patch', RawByteString(P.ToString));
  finally
    P.Free;
  end;
  R := ApplyPatchFile(F, Dir + 'p.patch', Dir + 's.txt', nil, nil);
  Check('patch: trechos', (R.Hunks = K) and (R.Moved = 0));
  M := N;
  Same('patch', Dir + 's.txt', 0, High(M));
  System.SysUtils.DeleteFile(Dir + 's.txt');
end;

{ As linhas diferentes da direita passam para a esquerda, e a gravacao e' desfeita. }
procedure DoMerge;
var
  D: THugeDiff;
  Left, Right: string;
  A: TModel;
  Alt: TList<Int64>;
  L: Int64;
begin
  TextOf := nil;
  Build;
  A := Copy(M);
  Alt := TList<Int64>.Create;
  D := THugeDiff.Create;
  try
    for L in Spread(3) do Alt.Add(L);
    TextOf := function(G, I: Integer): string
      begin
        Result := Format('grupo %d linha %d', [G, I]);
        if I mod 9 = 0 then Result := Result + ' alvo';
        if I mod 7 = 0 then Result := Result + StringOfChar('x', I);
        if Alt.Contains(Int64(G) * cPerGroup + I) then Result := Format('direita %d %d', [G, I]);
      end;
    Left := F;
    Right := Dir + 'direita.txt';
    F := Right;
    Build;
    F := Left;
    D.KeepUndo := True;
    D.Start(F, Right, THdOptions.Default);
    D.WaitDone;
    Check('comparar: ' + D.Error, D.State = hsDone);
    { Mais as linhas de zeros, que tem outro tamanho para cada grupo comecar no mesmo lugar. }
    Check(Format('comparar: %d diferencas', [D.DiffTotal]), D.DiffTotal = Alt.Count + cGroups - 1);
    D.TakeBlocks(0, D.Count - 1, htRight);
    D.Save(hdLeft, '', False, nil, nil, nil);
    Same('gravar', F, 0, High(M));
    Check('pode desfazer', D.CanUndoSave);
    D.UndoSave(nil, nil, nil);
    M := A;
    Same('desfazer a gravacao', F, 0, High(M));
    D.Clear;
    System.SysUtils.DeleteFile(Right);
  finally
    D.Free;
    Alt.Free;
  end;
end;

procedure DoRepeated;
var
  Seen: TDictionary<RawByteString, Boolean>;
  N, Old: TModel;
  K: RawByteString;
  I: Integer;
  Rows, Hits: Int64;
  Lines: TArray<string>;
begin
  { Metade das linhas de cada grupo aparece tambem nos outros. }
  TextOf := function(G, I: Integer): string
    begin
      if Odd(I) then Result := Format('comum %d', [I]) else Result := Format('grupo %d linha %d', [G, I]);
    end;
  Build;
  Old := Copy(M);
  Seen := TDictionary<RawByteString, Boolean>.Create;
  try
    N := nil;
    for I := 0 to High(M) do
    begin
      K := RawByteString(IntToStr(M[I].Zeros) + ':' + TrimRight(string(M[I].Text)));
      if Seen.ContainsKey(K) then Continue;
      Seen.Add(K, True);
      N := N + [M[I]];
    end;
  finally
    Seen.Free;
  end;
  Rows := DeleteDuplicateLines(F, Dir + 's.txt', dkmWholeLine, ',', 1, nil, nil);
  Check(Format('repetidas: %d, esperado %d', [Rows, Length(N)]), Rows = Length(N));
  M := N;
  Same('repetidas', Dir + 's.txt', 0, High(M));
  System.SysUtils.DeleteFile(Dir + 's.txt');
  M := Old;
  { Os zeros sao espacos: as palavras sao so' as do texto. }
  Rows := ExtractFrequentStrings(F, Dir + 'f.csv', 'Texto,Vezes', fsmWords, ',', 8, nil, nil);
  Lines := TFile.ReadAllLines(Dir + 'f.csv', TEncoding.UTF8);
  Check('frequentes: linhas', Length(Lines) = Rows + 1);
  Hits := 0;
  for I := 1 to High(Lines) do
    if (Lines[I] = 'comum,6000') or (Lines[I] = 'grupo,6000') or (Lines[I] = 'linha,6000') then Inc(Hits);
  Check(Format('frequentes: contagens (%d)', [Hits]), Hits = 3);
end;

{ Uma linha a cada CKPT_INTERVAL no indice, e o total. }
procedure IndexOf(AWide: Boolean; const ANm: string);
var
  T: TZeroScanExactCountThread;
  Want: TArray<Int64>;
  Got: TArray<string>;
  Pos: Int64;
  I: Integer;
  S: TZeroScanExactCountSnapshot;
  T0: UInt64;

  procedure Lap(const AStep: string);
  begin
    Writeln(Format('    %s %s: %d ms', [AStep, ANm, GetTickCount64 - T0]));
    T0 := GetTickCount64;
  end;

begin
  TextOf := nil;
  Wide := AWide;
  Build;
  T0 := GetTickCount64;
  T := TZeroScanExactCountThread.Create(F, EncodedLineScanKindOf(DetectTextFileEncoding(F)), 0);
  try
    T.WaitFor;
    S := T.Snapshot;
    Check(Format('contar %s: %d %s', [ANm, S.LineCount, S.ErrorText]), (S.Status = zcsComplete) and
      (S.LineCount = Length(M)));
  finally
    T.Free;
  end;
  Lap('contar');
  Check('contar para dividir ' + ANm, FastFileCountLinesLf(F, False) = Length(M));

  Lap('contar para dividir');
  Wait('indice ' + ANm, TReadFileThread.Create(False, F, True, False));
  Lap('indice');
  Want := [1];
  Pos := 1;
  for I := 0 to High(M) - 1 do
  begin
    Inc(Pos, M[I].Zeros + Length(M[I].Text));
    if (I + 1) mod CKPT_INTERVAL = 0 then Want := Want + [Pos];
  end;
  Got := TFile.ReadAllLines(FastFileExeDirPath(TEMP_CKPT_FILE));
  Check(Format('indice %s: %d posicoes, esperado %d', [ANm, Length(Got), Length(Want)]), Length(Got) = Length(Want));
  for I := 0 to Min(High(Got), High(Want)) do
    if StrToInt64Def(Trim(Got[I]), -1) <> Want[I] then
    begin
      Check(Format('indice %s: posicao %d = %s, esperado %d', [ANm, I, Got[I], Want[I]]), False);
      Break;
    end;
end;

procedure DoIndex;
begin
  IndexOf(False, 'ANSI');
end;

procedure DoIndexWide;
begin
  IndexOf(True, 'UTF-16');
end;

{ UTF-16: excluir e dividir. }
procedure DoWide;
var
  D: TArray<Int64>;
  N: TModel;
  I, K: Integer;
  Err: string;
  Cnt: Int64;
  Ent: TSplitEntryArray;
begin
  Wide := True;
  TextOf := nil;
  Build;
  D := Spread(20);
  Check('excluir em UTF-16 ' + Err, BatchDeleteLinesByMMF(F, D, Err, Cnt));
  N := nil;
  K := 0;
  for I := 0 to High(M) do
    if (K <= High(D)) and (D[K] = I + 1) then Inc(K) else N := N + [M[I]];
  M := N;
  Same('excluir em UTF-16', F, 0, High(M));
  SetLength(Ent, 1);
  Ent[0].ID := 0;
  Ent[0].FileName := 'parte.txt';
  Ent[0].SourceLine := (Length(M) div cGroups) * cAt4G + 20;
  Ent[0].TargetLine := (Length(M) div cGroups) * cAt4G + 900;
  Wait('dividir em UTF-16', TSplitFileThread.Create(F, Dir, Ent, 1));
  Same('dividir em UTF-16', Dir + 'parte.txt', Ent[0].SourceLine, Ent[0].TargetLine);
end;

begin
  StartTest('big_tools', 11 * cGB);
  try
    if Part('indice') then Run('indice', DoIndex);
    if Part('indice16') then Run('indice16', DoIndexWide);
    Wide := False;
    if Part('repetidas') then Run('repetidas', DoRepeated);
    if Part('patch') then Run('patch', DoPatch);
    if Part('anon') then Run('anon', DoAnon);
    if Part('mescla') then Run('mescla', DoMerge);
    if Part('utf16') then Run('utf16', DoWide);
  finally
    EndTest('BigFileToolsTest');
  end;
end.
