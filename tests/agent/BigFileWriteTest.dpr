program BigFileWriteTest;

{ As rotinas que gravam, em um arquivo de mais de 4 GB. O arquivo e' esparso: grupos de linhas de
  texto no comeco, no fim e em volta de 2 GB e de 4 GB, com linhas de ate' 700 MB entre eles. Uma
  posicao guardada em 32 bits aparece como uma linha trocada ou fora do lugar. Depois de cada
  rotina o arquivo inteiro e' comparado com o modelo, byte a byte.
  Com um nome no comando, roda so' aquela parte. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Math,
  Vcl.Forms, uMMF, uSmoothLoading, uMergeApply, uFileFormatConvert, UnConsts, uLineEditor,
  uBigTestFile in 'uBigTestFile.pas';

procedure DoDelete;
var
  D: TArray<Int64>;
  N: TModel;
  I, K: Integer;
  Err: string;
  Cnt: Int64;
begin
  D := Spread(20);
  Check('excluir: ' + Err, BatchDeleteLinesByMMF(F, D, Err, Cnt));
  N := nil;
  K := 0;
  for I := 0 to High(M) do
    if (K <= High(D)) and (D[K] = I + 1) then Inc(K) else N := N + [M[I]];
  M := N;
  Check('excluir: linhas', Cnt = Length(M));
  Same('excluir', F, 0, High(M));
end;

procedure DoEdit;
var
  L: Int64;
begin
  for L in TArray<Int64>.Create((Length(M) div cGroups) * cAt4G + 700, 30) do
  begin
    Check('editar', TEditFileThread.RunEditWait(F, otEdit, L, 'linha editada, mais comprida do que era antes', False, True));
    M[L - 1].Text := 'linha editada, mais comprida do que era antes'#13#10;
  end;
  Same('editar', F, 0, High(M));
end;

procedure DoDelta;
var
  D: TStringList;
  L: Int64;
begin
  D := TStringList.Create;
  try
    for L in Spread(5) do
    begin
      D.Add(Format('%d: delta %d', [L, L]));
      M[L - 1].Text := RawByteString(Format('delta %d'#13#10, [L]));
    end;
    D.SaveToFile(Dir + 'd.txt', TEncoding.UTF8);
  finally
    D.Free;
  end;
  Wait('mesclar delta', TMergeDeltaThread.Create(F, Dir + 'd.txt', True, False));
  Same('mesclar delta', F, 0, High(M));
end;

procedure DoReplace;
var
  T: TReplaceAllThread;
  I, N: Integer;
begin
  N := 0;
  for I := 0 to High(M) do
    if Pos(RawByteString('alvo'), M[I].Text) > 0 then
    begin
      M[I].Text := RawByteString(StringReplace(string(M[I].Text), 'alvo', 'acertado', []));
      Inc(N);
    end;
  T := TReplaceAllThread.Create(F, 'alvo', 'acertado', True, False, False, False, True, False);
  while WaitForSingleObject(T.Handle, 5) = WAIT_TIMEOUT do CheckSynchronize;
  CheckSynchronize;
  Check('substituir ' + T.LastErrorMsg, T.OperationSucceeded and (T.ReplacedTotal = N));
  T.Free;
  Same('substituir', F, 0, High(M));
end;

procedure DoMergeApply;
var
  Ops: TArray<TMaOp>;
  O: TMaOp;
  N: TModel;
  T: TMergeApplyThread;
  D: TArray<Int64>;
  I, K: Integer;
  X: TLine;
begin
  TFile.WriteAllText(Dir + 'o.txt', 'origem 1'#13#10'origem 2'#13#10, TEncoding.ANSI);
  D := Spread(6);
  Ops := nil;
  N := nil;
  K := 0;
  for I := 0 to High(M) do
  begin
    if (K > High(D)) or (D[K] <> I + 1) then
    begin
      N := N + [M[I]];
      Continue;
    end;
    O := Default(TMaOp);
    O.Seq := K;
    O.TgtLine := I + 1;
    O.SrcLine := 1 + K mod 2;
    X.Zeros := 0;
    X.Text := RawByteString(Format('origem %d'#13#10, [O.SrcLine]));
    case K mod 3 of
      0: begin O.Kind := makEdit; N := N + [X]; end;
      1: O.Kind := makDelete;
      2: begin O.Kind := makInsert; N := N + [X, M[I]]; end;
    end;
    Ops := Ops + [O];
    Inc(K);
  end;
  M := N;
  T := TMergeApplyThread.Create(Dir + 'o.txt', F, Dir, 'ANSI', 'ANSI', 10, 10, #13#10, Ops, 0, 0);
  T.Start;
  while WaitForSingleObject(T.Handle, 5) = WAIT_TIMEOUT do CheckSynchronize;
  Check('aplicar mescla ' + T.ErrorMsg, T.Succeeded);
  T.Free;
  Same('aplicar mescla', F, 0, High(M));
end;

procedure DoMergeFiles;
var
  At, I: Integer;
  X: TModel;
begin
  At := (Length(M) div cGroups) * cAt4G + 850;
  SetLength(X, 2);
  X[0].Text := 'inserida 1'#13#10;
  X[1].Text := 'inserida 2'#13#10;
  TFile.WriteAllText(Dir + 'i.txt', 'inserida 1'#13#10'inserida 2'#13#10, TEncoding.ANSI);
  Wait('mesclar arquivos', TMergeFilesThread.Create(F, Dir + 'i.txt', -1, True, False, 0, 0, '', False, True, At));
  X := Copy(M, 0, At) + X;
  for I := At to High(M) do X := X + [M[I]];
  M := X;
  Same('mesclar arquivos', F, 0, High(M));
end;

procedure DoConvert;
var
  St: TConvertStats;
  Err: string;
  I: Integer;
  Old: TModel;
begin
  Check('converter', ConvertTextFile(F, Dir + 'c.txt', 'ANSI', '', lekUnix, St, Err));
  Old := Copy(M);
  for I := 0 to High(M) do M[I].Text := RawByteString(StringReplace(string(M[I].Text), #13#10, #10, []));
  Same('converter ' + Err, Dir + 'c.txt', 0, High(M));
  System.SysUtils.DeleteFile(Dir + 'c.txt');
  M := Old;
end;

procedure DoSplit;
var
  Ent: TSplitEntryArray;
  A, N, I: Integer;
  S: string;
begin
  { Duas partes que passam por 2 GB e por 4 GB. }
  N := Length(M) div cGroups;
  SetLength(Ent, 2);
  A := N * cAt2G;
  for I := 0 to 1 do
  begin
    Ent[I].ID := I;
    Ent[I].FileName := Format('p%d.txt', [I]);
    Ent[I].SourceLine := A + 100;
    Ent[I].TargetLine := A + 900;
    A := N * cAt4G;
  end;
  Wait('dividir', TSplitFileThread.Create(F, Dir, Ent, 2));
  for I := 0 to 1 do
    Same('dividir ' + Ent[I].FileName, Dir + Ent[I].FileName, Ent[I].SourceLine, Ent[I].TargetLine);
  { So' a ultima fracao, que comeca depois de 4 GB; sem o total, as linhas sao contadas. }
  Wait('fracao', TSplitFileFractionThread.Create(F, cGroups, cGroups, cGroups, 0, True, False, '', ''));
  S := Dir + 'grande' + FastFileSplitPartFileSuffix(cGroups, cGroups) + '.txt';
  Same('fracao', S, Length(M) - Length(M) div cGroups, High(M));
  System.SysUtils.DeleteFile(S);
  { Por padrao, sem gravar as linhas enormes. }
  Wait('filtrar', TSplitByPatternThread.Create(F, 'alvo', False, True, False, '', '', roFilter));
  A := 0;
  for I := 0 to High(M) do
    if Pos(RawByteString('alvo'), M[I].Text) > 0 then
    begin
      M[A] := M[I];
      Inc(A);
    end;
  Same('filtrar', Dir + 'grande.filtered.txt', 0, A - 1);
end;

{ Cada parte comeca com o arquivo original e pode rodar sozinha. }
procedure Fresh(const AName: string; AProc: TProc);
begin
  Build;
  Run(AName, AProc);
end;

begin
  StartTest('big_test', 11 * cGB);
  try
    if Part('excluir') then Fresh('excluir', DoDelete);
    if Part('editar') then Fresh('editar', DoEdit);
    if Part('delta') then Fresh('delta', DoDelta);
    if Part('substituir') then Fresh('substituir', DoReplace);
    if Part('aplicar') then Fresh('aplicar', DoMergeApply);
    if Part('arquivos') then Fresh('arquivos', DoMergeFiles);
    if Part('converter') then Fresh('converter', DoConvert);
    if Part('dividir') then Fresh('dividir', DoSplit);
  finally
    EndTest('BigFileWriteTest');
  end;
end.
