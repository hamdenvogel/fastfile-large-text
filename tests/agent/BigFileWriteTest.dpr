program BigFileWriteTest;

{ As rotinas que gravam, em um arquivo de mais de 4 GB. O arquivo e' esparso: grupos de linhas de
  texto no comeco, no fim e em volta de 2 GB e de 4 GB, com linhas de ate' 700 MB entre eles. Uma
  posicao guardada em 32 bits aparece como uma linha trocada ou fora do lugar. Depois de cada
  rotina o arquivo inteiro e' comparado com o modelo, byte a byte. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Math,
  Vcl.Forms, uMMF, uSmoothLoading, uMergeApply, uFileFormatConvert, UnConsts, uLineEditor;

const
  cMB = Int64(1024) * 1024;
  cGB = 1024 * cMB;
  cPerGroup = 1500;

type
  { Uma linha: zeros e depois o texto, com a quebra. }
  TLine = record
    Zeros: Int64;
    Text: RawByteString;
  end;
  TModel = TArray<TLine>;

var
  Checks, Fails: Integer;
  Dir, F: string;
  M: TModel;
  ZeroBuf: TBytes;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
  Flush(Output);
end;

procedure Wait(const AName: string; T: TThread);
var
  H: THandle;
  R: DWORD;
  T0: UInt64;
begin
  H := 0;
  DuplicateHandle(GetCurrentProcess, T.Handle, GetCurrentProcess, @H, SYNCHRONIZE, False, 0);
  T0 := GetTickCount64;
  repeat
    R := WaitForSingleObject(H, 5);
    CheckSynchronize;
  until (R <> WAIT_TIMEOUT) or (GetTickCount64 - T0 > 300000);
  Check(AName + ' terminou', R = WAIT_OBJECT_0);
  CloseHandle(H);
end;

{ O modelo e o arquivo esparso com o mesmo conteudo. }
procedure Build;
const
  cStarts: array[0..7] of Int64 = (0, 700 * 1024 * 1024, Int64(1400) * 1024 * 1024,
    Int64(2048) * 1024 * 1024 - 40000, Int64(2700) * 1024 * 1024, Int64(3400) * 1024 * 1024,
    Int64(4096) * 1024 * 1024 - 40000, Int64(4200) * 1024 * 1024);
var
  S: TFileStream;
  G, I: Integer;
  L: TLine;
  N: DWORD;
  Block: RawByteString;
begin
  M := nil;
  S := TFileStream.Create(F, fmCreate);
  try
    DeviceIoControl(S.Handle, $900C4, nil, 0, nil, 0, N, nil);
    for G := 0 to High(cStarts) do
    begin
      L.Zeros := cStarts[G] - S.Position;
      Block := '';
      for I := 1 to cPerGroup do
      begin
        L.Text := RawByteString(Format('grupo %d linha %d', [G, I]));
        if I mod 9 = 0 then L.Text := L.Text + ' alvo';
        if I mod 7 = 0 then L.Text := L.Text + RawByteString(StringOfChar('x', I));
        if (G < High(cStarts)) or (I < cPerGroup) then L.Text := L.Text + #13#10;
        M := M + [L];
        Block := Block + L.Text;
        if I = 1 then S.Position := S.Position + L.Zeros;
        L.Zeros := 0;
      end;
      S.WriteBuffer(Block[1], Length(Block));
    end;
  finally
    S.Free;
  end;
end;

{ O arquivo, a partir de APos, e' exatamente as linhas AFrom..ATo do modelo? }
procedure Same(const AName, APath: string; AFrom, ATo: Integer);
const
  cBuf = 4 * 1024 * 1024;
var
  S: TFileStream;
  Buf: TBytes;
  Have, At, N, I: Integer;
  Z: Int64;
  T: RawByteString;

  function Fill: Boolean;
  begin
    if At < Have then Exit(True);
    Have := S.Read(Buf[0], cBuf);
    At := 0;
    Result := Have > 0;
  end;

begin
  SetLength(Buf, cBuf);
  Have := 0;
  At := 0;
  S := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    for I := AFrom to ATo do
    begin
      Z := M[I].Zeros;
      while Z > 0 do
      begin
        if not Fill then begin Check(Format('%s: acaba na linha %d', [AName, I + 1]), False); Exit; end;
        N := Integer(Min(Z, Int64(Have - At)));
        if not CompareMem(@Buf[At], @ZeroBuf[0], N) then
        begin
          Check(Format('%s: linha %d, perto de %d', [AName, I + 1, S.Position]), False);
          Exit;
        end;
        Inc(At, N);
        Dec(Z, N);
      end;
      T := M[I].Text;
      while T <> '' do
      begin
        if not Fill then begin Check(Format('%s: acaba na linha %d', [AName, I + 1]), False); Exit; end;
        N := Min(Length(T), Have - At);
        if not CompareMem(@Buf[At], @T[1], N) then
        begin
          Check(Format('%s: linha %d, perto de %d', [AName, I + 1, S.Position]), False);
          Exit;
        end;
        Inc(At, N);
        Delete(T, 1, N);
      end;
    end;
    Check(AName + ': sobra conteudo no fim', not Fill);
  finally
    S.Free;
  end;
end;

{ Linhas espalhadas pelos grupos: antes e depois de cada posicao critica. }
function Spread(APerGroup: Integer): TArray<Int64>;
var
  G, I: Integer;
begin
  Result := nil;
  for G := 0 to 7 do
    for I := 1 to APerGroup do
      Result := Result + [Int64(G) * (Length(M) div 8) + I * ((Length(M) div 8) div (APerGroup + 1))];
end;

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
  for L in TArray<Int64>.Create((Length(M) div 8) * 6 + 700, 30) do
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
  At := (Length(M) div 8) * 6 + 900;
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
  N := Length(M) div 8;
  SetLength(Ent, 2);
  A := N * 3;
  for I := 0 to 1 do
  begin
    Ent[I].ID := I;
    Ent[I].FileName := Format('p%d.txt', [I]);
    Ent[I].SourceLine := A + 100;
    Ent[I].TargetLine := A + 1300;
    A := N * 6;
  end;
  Wait('dividir', TSplitFileThread.Create(F, Dir, Ent, 2));
  for I := 0 to 1 do
    Same('dividir ' + Ent[I].FileName, Dir + Ent[I].FileName, Ent[I].SourceLine, Ent[I].TargetLine);
  { So' a ultima fracao, que comeca depois de 4 GB; sem o total, as linhas sao contadas. }
  Wait('fracao', TSplitFileFractionThread.Create(F, 8, 8, 8, 0, True, False, '', ''));
  S := Dir + 'grande' + FastFileSplitPartFileSuffix(8, 8) + '.txt';
  Same('fracao', S, Length(M) - Length(M) div 8, High(M));
  System.SysUtils.DeleteFile(S);
  { Por padrao, sem gravar as linhas enormes. }
  Wait('filtrar', TSplitByPatternThread.Create(F, 'acertado', False, True, False, '', '', roFilter));
  A := 0;
  for I := 0 to High(M) do
    if Pos(RawByteString('acertado'), M[I].Text) > 0 then
    begin
      M[A] := M[I];
      Inc(A);
    end;
  Same('filtrar', Dir + 'grande.filtered.txt', 0, A - 1);
end;

procedure Run(const AName: string; AProc: TProc);
var
  T: UInt64;
begin
  T := GetTickCount64;
  try
    AProc();
  except
    on E: Exception do Check(AName + ': ' + E.ClassName + ' ' + E.Message, False);
  end;
  Writeln(Format('  %s: %d ms', [AName, GetTickCount64 - T]));
  Flush(Output);
end;

var
  Free: Int64;
begin
  Dir := ExtractFilePath(ParamStr(0)) + 'big_test\';
  if TDirectory.Exists(Dir) then TDirectory.Delete(Dir, True);
  ForceDirectories(Dir);
  F := Dir + 'grande.txt';
  SetLength(ZeroBuf, 4 * 1024 * 1024);
  Free := DiskFree(Ord(UpCase(Dir[1])) - 64);
  if Free < 11 * cGB then
  begin
    Writeln('FAIL faltam 11 GB livres no disco; livres: ', Free div cMB, ' MB');
    Halt(1);
  end;
  try
    Run('criar', Build);
    Run('excluir', DoDelete);
    Run('editar', DoEdit);
    Run('mesclar delta', DoDelta);
    Run('substituir', DoReplace);
    Run('aplicar mescla', DoMergeApply);
    Run('mesclar arquivos', DoMergeFiles);
    Run('converter', DoConvert);
    Run('dividir', DoSplit);
  finally
    TDirectory.Delete(Dir, True);
  end;
  Writeln(Format('BigFileWriteTest: %d checks, %d failures', [Checks, Fails]));
  ExitCode := Ord(Fails > 0);
end.
