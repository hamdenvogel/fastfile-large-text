program RewriteTest;

{ As rotinas que gravam um arquivo novo a partir de outro: substituir tudo, dividir (por lista,
  por padrao, em fracoes), operacoes com regex, aplicar a mescla e descaracterizar. O resultado e'
  comparado byte a byte com um calculado aqui da forma mais simples. As janelas de leitura sao de
  64 KB, para linhas e textos procurados cairem no meio delas; ha' linhas maiores que a janela. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Math, System.StrUtils,
  Vcl.Forms, uMMF, uSmoothLoading, uMergeApply, uAnonymize, uTextEncoding,
  System.Generics.Collections, uLineStats, uProgressiveLineScan, uAppLog;

type
  TLines = TArray<RawByteString>;

var
  Checks, Fails: Integer;
  Dir, F: string;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  if Fails <= 60 then Writeln('FAIL ', AName);
end;

procedure Put(const APath: string; const S: RawByteString);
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

function Get(const APath: string): RawByteString;
var
  T: TFileStream;
begin
  Result := '';
  if not FileExists(APath) then Exit('<missing>');
  T := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, T.Size);
    if Result <> '' then T.ReadBuffer(Result[1], Length(Result));
  finally
    T.Free;
  end;
end;

procedure Same(const AName: string; const AGot, AWant: RawByteString);
var
  I: Integer;
begin
  if AGot = AWant then
  begin
    Check(AName, True);
    Exit;
  end;
  I := 1;
  while (I <= Length(AGot)) and (I <= Length(AWant)) and (AGot[I] = AWant[I]) do Inc(I);
  Check(Format('%s: %d bytes, esperado %d; diferem no byte %d', [AName, Length(AGot), Length(AWant), I - 1]), False);
end;

{ Espera uma thread que se libera sozinha; o fim dela passa pela thread principal (Synchronize). }
procedure Wait(const AName: string; T: TThread);
var
  H: THandle;
  T0: UInt64;
begin
  H := 0;
  DuplicateHandle(GetCurrentProcess, T.Handle, GetCurrentProcess, @H, SYNCHRONIZE, False, 0);
  T0 := GetTickCount64;
  while (WaitForSingleObject(H, 1) = WAIT_TIMEOUT) and (GetTickCount64 - T0 < 60000) do CheckSynchronize;
  CheckSynchronize;
  Check(AName + ' terminou', GetTickCount64 - T0 < 60000);
  CloseHandle(H);
end;

const
  cEncs: array[0..3] of string = ('ANSI', 'UTF-8', 'UTF-16 LE', 'UTF-16 BE');

function Enc(const S: string; E: Integer): RawByteString;
var
  B: TBytes;
begin
  case E of
    0: B := TEncoding.GetEncoding(1252).GetBytes(S);
    1: B := TEncoding.UTF8.GetBytes(S);
    2: B := TEncoding.Unicode.GetBytes(S);
  else B := TEncoding.BigEndianUnicode.GetBytes(S);
  end;
  SetLength(Result, Length(B));
  if B <> nil then Move(B[0], Result[1], Length(B));
end;

function Bom(E: Integer): RawByteString;
begin
  Result := '';
  if E = 2 then Result := #$FF#$FE;
  if E = 3 then Result := #$FE#$FF;
  SetCodePage(Result, 0, False);
end;

function Text(E: Integer): string;
begin
  if E = 0 then Result := 'A'#$E7#$E3'o caf'#$E9' na esta'#$E7#$E3'o '
  else Result := 'A'#$E7#$E3'o '#$65E5#$672C#$8A9E' caf'#$E9' '#$4100#$4E0A#$0A0D' ';
end;

{ Linhas de tamanhos variados; algumas passam da janela de 64 KB. }
function Lines(ACount, E: Integer; const AWord: string): TArray<string>;
var
  I, N: Integer;
begin
  SetLength(Result, ACount);
  for I := 0 to ACount - 1 do
  begin
    N := Random(900);
    if I mod 61 = 60 then N := 40000 + Random(90000);
    if Random(20) = 0 then N := 0;
    Result[I] := IntToStr(I + 1) + ' ' + Text(E) + StringOfChar(Char(97 + I mod 26), N);
    if Random(4) = 0 then Result[I] := Result[I] + AWord + ' fim';
    if Random(30) = 0 then Result[I] := '';
  end;
end;

function Join(const L: TArray<string>; const AEol: string; AFrom, ATo: Integer; ALast: Boolean): string;
var
  B: TStringBuilder;
  I: Integer;
begin
  B := TStringBuilder.Create;
  try
    for I := AFrom to ATo do
    begin
      B.Append(L[I]);
      if (I < High(L)) or ALast then B.Append(AEol);
    end;
    Result := B.ToString;
  finally
    B.Free;
  end;
end;

procedure Replace(const AName, AFind, ANew: string; ACase, AWhole: Boolean; const AWant: RawByteString);
var
  T: TReplaceAllThread;
begin
  T := TReplaceAllThread.Create(F, AFind, ANew, ACase, AWhole, False, False, True, False);
  while WaitForSingleObject(T.Handle, 1) = WAIT_TIMEOUT do CheckSynchronize;
  CheckSynchronize;
  Check(AName + ': sucesso', T.OperationSucceeded);
  T.Free;
  Same(AName, Get(F), AWant);
end;

procedure TestReplace;
const
  cMB = 1024 * 1024;
var
  E, I, K: Integer;
  S, P, Nm: string;
  L: TArray<string>;
  B, X, Full: RawByteString;
  T: TReplaceAllThread;
  T0: Int64;
  Ok: Boolean;
begin
  { O texto procurado em volta da divisa entre os blocos de 1 MB, em cada posicao possivel. }
  for K := 0 to 6 do
    for P in TArray<string>.Create('--', 'abcab', 'aa', ';') do
    begin
      B := Enc(StringOfChar('x', cMB - K), 0);
      X := B + Enc(DupeString(P, 4) + 'y' + DupeString(P, 3) + StringOfChar('z', 50), 0);
      Put(F, X);
      Replace(Format('divisa %d "%s"', [K, P]), P, '<novo>', True, False,
        B + Enc(DupeString('<novo>', 4) + 'y' + DupeString('<novo>', 3) + StringOfChar('z', 50), 0));
    end;
  Put(F, Enc(StringOfChar('a', 2 * cMB + 1), 0));
  Replace('so o texto', 'aa', 'b', True, False, Enc(StringOfChar('b', cMB) + 'a', 0));

  for E := 0 to 3 do
  begin
    L := Lines(700, E, 'Palavra');
    for I := 0 to 1 do
    begin
      S := Join(L, IfThen(I = 0, #13#10, #10), 0, High(L), I = 0);
      Nm := Format('%s eol %d', [cEncs[E], I]);
      Put(F, Bom(E) + Enc(S, E));
      Replace(Nm + ' igual', 'Palavra', 'coisa nova '#$E9, True, False,
        Bom(E) + Enc(StringReplace(S, 'Palavra', 'coisa nova '#$E9, [rfReplaceAll]), E));
      Put(F, Bom(E) + Enc(S, E));
      Replace(Nm + ' sem diferenciar', 'pALAVRA', '', False, False,
        Bom(E) + Enc(StringReplace(S, 'Palavra', '', [rfReplaceAll]), E));
      Put(F, Bom(E) + Enc(S, E));
      Replace(Nm + ' inteira', 'caf'#$E9, 'cha', True, True,
        Bom(E) + Enc(StringReplace(S, 'caf'#$E9, 'cha', [rfReplaceAll]), E));
      Put(F, Bom(E) + Enc(S, E));
      Replace(Nm + ' ausente', 'nao existe', 'x', True, False, Bom(E) + Enc(S, E));
    end;
  end;
  { Bytes de um caractere que parecem outro texto. }
  for E := 2 to 3 do
  begin
    S := 'a'#$4100#$0041#$4100#$6100'A fim';
    Put(F, Bom(E) + Enc(S, E));
    Replace('UTF-16 alinhado ' + cEncs[E], 'A', 'Z', True, False, Bom(E) + Enc(StringReplace(S, 'A', 'Z', [rfReplaceAll]), E));
    Put(F, Bom(E) + Enc(S, E));
    Replace('UTF-16 caixa ' + cEncs[E], #$4100, 'Z', False, False, Bom(E) + Enc(StringReplace(S, #$4100, 'Z', [rfReplaceAll]), E));
  end;
  S := 'caf'#$E9' '#$3A40#$3A69' fim '#$65E5;
  Put(F, Enc(S, 1));
  Replace('UTF-8 caixa', #$E9, 'e', False, False, Enc(StringReplace(S, #$E9, 'e', []), 1));

  { Cancelar: o arquivo fica como estava, ou ja' tinha terminado. Nunca pela metade. }
  B := Enc(DupeString('linha com o texto alvo e mais nada'#13#10, 1200000), 0);
  Full := Enc(DupeString('linha com o texto NOVO e mais nada'#13#10, 1200000), 0);
  for I := 0 to 3 do
  begin
    Put(F, B);
    T := TReplaceAllThread.Create(F, 'alvo', 'NOVO', True, False, False, False, True, False);
    T0 := GetTickCount64;
    while (GetTickCount64 - T0 < 20 + I * 25) and (WaitForSingleObject(T.Handle, 1) = WAIT_TIMEOUT) do CheckSynchronize;
    TfrmSmoothLoading.RequestCancel;
    while WaitForSingleObject(T.Handle, 1) = WAIT_TIMEOUT do CheckSynchronize;
    CheckSynchronize;
    TfrmSmoothLoading.ResetCancel;
    Ok := T.OperationSucceeded;
    T.Free;
    X := Get(F);
    if Ok then Check('cancelar: inteiro', X = Full) else Check('cancelar: intacto', X = B);
    Check('cancelar: sem temporario', Length(TDirectory.GetFiles(Dir)) <= 2);
  end;
end;

procedure TestSplit;
var
  E, N, I, K, A, B: Integer;
  L: TArray<string>;
  S, Eol, H, R: string;
  Ent: TSplitEntryArray;
  Last: Boolean;
  Got: RawByteString;
begin
  for E := 0 to 3 do
    for K := 0 to 3 do
    begin
      if K mod 2 = 0 then Eol := #13#10 else Eol := #10;
      Last := K < 2;
      L := Lines(200 + Random(100), E, 'x');
      if not Last then L[High(L)] := 'ultima';
      S := Join(L, Eol, 0, High(L), Last);
      Put(F, Bom(E) + Enc(S, E));
      { Cabecalho e rodape, na codificacao do arquivo. }
      H := IfThen(Odd(K), 'cabe'#$E7'alho');
      R := IfThen(Odd(K), 'rodap'#$E9);
      SetLength(Ent, 4);
      A := 0;
      for I := 0 to 3 do
      begin
        B := Min(High(L), A + 10 + Random(70));
        if I = 3 then B := High(L);
        Ent[I].ID := I;
        Ent[I].FileName := 'parte' + IntToStr(I) + '.txt';
        Ent[I].SourceLine := A;
        Ent[I].TargetLine := B;
        A := B + 1;
      end;
      Wait('dividir', TSplitFileThread.Create(F, Dir, Ent, 4, H, R));
      for I := 0 to 3 do
      begin
        S := Join(L, Eol, Ent[I].SourceLine, Ent[I].TargetLine, Last);
        if H <> '' then S := H + Eol + S + IfThen((I = 3) and not Last, Eol) + R + Eol;
        Got := Enc(S, E);
        if I = 0 then Got := Bom(E) + Got;
        Same(Format('dividir %s %d parte %d', [cEncs[E], K, I]), Get(Dir + Ent[I].FileName), Got);
        System.SysUtils.DeleteFile(Dir + Ent[I].FileName);
      end;
      { Fracoes: as partes, juntas, sao o original. }
      N := 3 + Random(5);
      Wait('fracao', TSplitFileFractionThread.Create(F, N, 1, N, Length(L), True, False, '', ''));
      Got := '';
      for I := 1 to N do
      begin
        S := Dir + 'dados' + FastFileSplitPartFileSuffix(I, N) + '.txt';
        Got := Got + Get(S);
        System.SysUtils.DeleteFile(S);
      end;
      Same(Format('fracoes %s %d', [cEncs[E], K]), Got, Get(F));
      Wait('fracao', TSplitFileFractionThread.Create(F, 2, 1, 2, Length(L), True, False, 'cabe'#$E7'alho', 'rodap'#$E9));
      N := (Length(L) + 1) div 2;
      for I := 1 to 2 do
      begin
        S := Join(L, Eol, IfThen(I = 1, 0, N), IfThen(I = 1, N - 1, High(L)), Last);
        S := 'cabe'#$E7'alho' + Eol + S + IfThen((I = 2) and not Last, Eol) + 'rodap'#$E9 + Eol;
        Got := Enc(S, E);
        if I = 1 then Got := Bom(E) + Got;
        S := Dir + 'dados' + FastFileSplitPartFileSuffix(I, 2) + '.txt';
        Same(Format('fracao com cabecalho %s %d parte %d', [cEncs[E], K, I]), Get(S), Got);
        System.SysUtils.DeleteFile(S);
      end;
    end;
end;

procedure TestPattern;
var
  E, K, I, N: Integer;
  L: TArray<string>;
  S, Eol, Cur, H: string;
  Want: TArray<RawByteString>;
  Rx, Last: Boolean;

  procedure Part(const AText: string);
  begin
    if H = '' then Want := Want + [Enc(AText, E)]
    else Want := Want + [Enc(H + Eol + AText + IfThen((AText <> '') and not AText.EndsWith(Eol), Eol) + 'rodap'#$E9 + Eol, E)];
  end;

begin
  for E := 0 to 3 do
    for K := 0 to 3 do
    begin
      Rx := K mod 2 = 1;
      if K < 2 then Eol := #13#10 else Eol := #10;
      Last := K <> 2;
      L := Lines(150, E, 'Cap'#$ED'tulo 7');
      if K = 1 then L[40] := StringOfChar('g', 5 * 1024 * 1024);
      if not Last then L[High(L)] := 'ultima';
      S := Join(L, Eol, 0, High(L), Last);
      Put(F, Bom(E) + Enc(S, E));
      Want := nil;
      H := IfThen(K >= 2, 'cabe'#$E7'alho');
      Cur := '';
      for I := 0 to High(L) do
      begin
        if Pos('Cap'#$ED'tulo 7', L[I]) > 0 then
        begin
          Part(Cur);
          Cur := '';
        end;
        Cur := Cur + L[I];
        if (I < High(L)) or Last then Cur := Cur + Eol;
      end;
      Part(Cur);
      Want[0] := Bom(E) + Want[0];
      Wait('padrao', TSplitByPatternThread.Create(F, IfThen(Rx, 'Cap'#$ED'tulo \d', 'Cap'#$ED'tulo 7'), Rx, True, False,
        H, IfThen(H <> '', 'rodap'#$E9)));
      for I := 0 to High(Want) do
      begin
        Same(Format('padrao %s %d parte %d', [cEncs[E], K, I + 1]), Get(Dir + Format('dados.part%.3d.txt', [I + 1])), Want[I]);
        System.SysUtils.DeleteFile(Dir + Format('dados.part%.3d.txt', [I + 1]));
      end;
      Check('padrao sem partes a mais', not FileExists(Dir + Format('dados.part%.3d.txt', [Length(Want) + 1])));

      Wait('filtrar', TSplitByPatternThread.Create(F, 'Cap'#$ED'tulo 7', Rx, True, False, '', '', roFilter));
      Cur := '';
      for I := 0 to High(L) do
        if Pos('Cap'#$ED'tulo 7', L[I]) > 0 then
        begin
          Cur := Cur + L[I];
          if (I < High(L)) or Last then Cur := Cur + Eol;
        end;
      Same(Format('filtrar %s %d', [cEncs[E], K]), Get(Dir + 'dados.filtered.txt'), Bom(E) + Enc(Cur, E));

      Wait('trocar', TSplitByPatternThread.Create(F, 'Cap'#$ED'tulo 7', Rx, True, False, '', '', roReplace, 'Se'#$E7#$E3'o'));
      Same(Format('trocar %s %d', [cEncs[E], K]), Get(Dir + 'dados.replaced.txt'),
        Bom(E) + Enc(StringReplace(S, 'Cap'#$ED'tulo 7', 'Se'#$E7#$E3'o', [rfReplaceAll]), E));

      Wait('testar', TSplitByPatternThread.Create(F, 'Cap'#$ED'tulo 7', Rx, True, False, '', '', roTest));
      Cur := '';
      for I := 0 to High(L) do Cur := Cur + IfThen(Pos('Cap'#$ED'tulo 7', L[I]) > 0, 'true', 'false') + Eol;
      Same(Format('testar %s %d', [cEncs[E], K]), Get(Dir + 'dados.test.txt'), Bom(E) + Enc(Cur, E));

      if Rx then
      begin
        Wait('extrair', TSplitByPatternThread.Create(F, 'Cap'#$ED'tulo \d', True, True, False, '', '', roMatch));
        Cur := '';
        N := 0;
        for I := 0 to High(L) do
          if Pos('Cap'#$ED'tulo 7', L[I]) > 0 then Inc(N);
        for I := 1 to N do Cur := Cur + 'Cap'#$ED'tulo 7' + Eol;
        Same(Format('extrair %s %d', [cEncs[E], K]), Get(Dir + 'dados.match.txt'), Bom(E) + Enc(Cur, E));
      end;
      for S in TDirectory.GetFiles(Dir, 'dados.*.txt') do System.SysUtils.DeleteFile(S);
    end;
end;

{ Uma operacao por linha do destino, em ordem, aplicada em memoria. }
procedure TestMergeApply;
var
  R, I, N, Ls: Integer;
  Src, Tgt: TArray<string>;
  Ops: TArray<TMaOp>;
  O: TMaOp;
  W, S: string;
  T: TMergeApplyThread;
  Last: Boolean;
  E: Integer;
begin
  for R := 0 to 59 do
  begin
    E := R mod 2;
    Src := Lines(300, E, 'origem');
    Tgt := Lines(300, E, 'destino');
    Last := R mod 3 <> 0;
    if not Last then Tgt[High(Tgt)] := 'ultima';
    Put(Dir + 'origem.txt', Enc(Join(Src, #13#10, 0, High(Src), True), E));
    Put(F, Enc(Join(Tgt, #13#10, 0, High(Tgt), Last), E));
    Ops := nil;
    W := '';
    N := 0;
    I := 0;
    while I <= High(Tgt) do
    begin
      O := Default(TMaOp);
      O.TgtLine := I + 1;
      O.Seq := N;
      Ls := 1;
      S := Tgt[I];
      if (I < High(Tgt)) or Last then S := S + #13#10;
      case Random(12) of
        0:
        begin
          O.Kind := makEdit;
          O.SrcLine := 1 + Random(300);
          S := Src[O.SrcLine - 1];
          if (I < High(Tgt)) or Last then S := S + #13#10;
        end;
        1:
        begin
          O.Kind := makDelete;
          Ls := Min(1 + Random(9), Length(Tgt) - I);
          if (I + Ls > High(Tgt)) and not Last then Ls := 0;
          if Ls > 1 then O.TgtEnd := I + Ls;
          if Ls > 0 then S := '' else begin Ls := 1; O.SrcLine := -1; end;
        end;
        2:
        begin
          O.Kind := makInsert;
          O.SrcLine := 1 + Random(300);
          S := Src[O.SrcLine - 1] + #13#10 + S;
        end;
      else
        O.SrcLine := -1;
      end;
      if O.SrcLine >= 0 then
      begin
        Ops := Ops + [O];
        Inc(N);
      end;
      W := W + S;
      Inc(I, Ls);
    end;
    T := TMergeApplyThread.Create(Dir + 'origem.txt', F, Dir, cEncs[E], cEncs[E], 10, 10, #13#10, Ops, 0, 0);
    T.Start;
    T.WaitFor;
    Check(Format('mescla %d: sucesso %s', [R, T.ErrorMsg]), T.Succeeded);
    T.Free;
    Same(Format('mescla %d', [R]), Get(F), Enc(W, E));
  end;
end;

procedure TestAnon;
const
  cOut: array[0..3] of string = ('ANSI', 'UTF-8 (no BOM)', 'UTF-16 LE BOM', 'UTF-16 BE BOM');
var
  E, I, Cut: Integer;
  L: TArray<string>;
  O: TAnonOptions;
  A, B, X, Y: RawByteString;
  R: TAnonJobResult;
  S: string;

  function Run(const AData: RawByteString): RawByteString;
  begin
    Put(F, AData);
    R := AnonApplyToFile(F, Dir + 'j.bin', O, cOut[E], nil, nil, nil);
    Check('descaracterizar: ' + R.ErrorMsg, R.Success);
    Result := Get(F);
  end;

begin
  O := AnonDefaultOptions;
  O.Key := 12345;
  O.Consistent := True;
  O.SkipHeader := False;
  for E := 0 to 3 do
  begin
    L := Lines(9000, E, 'Maria Silva 123.456.789-09 maria@empresa.com.br 31/12/1999');
    for I := 0 to High(L) do
      if Random(3) = 0 then L[I] := L[I] + ' ' + IntToStr(Random(MaxInt)) + ' 10.20.30.40';
    S := Join(L, #13#10, 0, High(L), True);
    A := Bom(E) + Enc(S, E);
    X := Run(A);
    Check('mesmo tamanho ' + cEncs[E], Length(X) = Length(A));
    Check('mudou ' + cEncs[E], X <> A);
    Check('sem o e-mail ' + cEncs[E], Pos(Enc('maria@empresa', E), X) = 0);
    Check('sem o CPF ' + cEncs[E], Pos(Enc('123.456.789-09', E), X) = 0);
    { Com janelas pequenas, divididas entre as threads. }
    for I := 1 to 6 do
    begin
      AnonWindow := 300000 + Random(400000);
      try
        Same(Format('janela de %d %s', [AnonWindow, cEncs[E]]), Run(A), X);
      finally
        AnonWindow := 16 * 1024 * 1024;
      end;
    end;
    R := AnonSwapFile(ajkUndo, F, Dir + 'j.bin', nil);
    Same('desfazer ' + cEncs[E], Get(F), A);
    R := AnonSwapFile(ajkRedo, F, Dir + 'j.bin', nil);
    Same('refazer ' + cEncs[E], Get(F), X);
    { O mesmo resultado em pedacos cortados em qualquer linha: nada depende da janela. }
    Cut := 3000 + Random(3000);
    B := Bom(E) + Enc(Join(L, #13#10, 0, Cut, True), E);
    Y := Run(B);
    B := Bom(E) + Enc(Join(L, #13#10, Cut + 1, High(L), True), E);
    Y := Y + Copy(Run(B), Length(Bom(E)) + 1, MaxInt);
    Same('em pedacos ' + cEncs[E], Y, X);
  end;
end;

{ Outro programa segura o arquivo por um instante, como um antivirus: a troca espera. }
procedure TestBusy;
var
  R: TAnonJobResult;
  A: RawByteString;
  K: Integer;
  J: string;
  T: TThread;
  H, Map: THandle;
  View: Pointer;
begin
  A := 'Maria 123.456.789-09'#13#10;
  { 0 e 1: aberto sem compartilhar; 2: mapeado na memoria. }
  for K := 0 to 2 do
  begin
    if K = 0 then J := F else J := Dir + 'j.bin';
    Put(F, A);
    Put(Dir + 'j.bin', 'x');
    if K = 2 then
      H := CreateFile(PChar(J), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0)
    else
      H := CreateFile(PChar(J), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);
    Map := 0;
    View := nil;
    if K = 2 then
    begin
      Map := CreateFileMapping(H, nil, PAGE_READONLY, 0, 0, nil);
      View := MapViewOfFile(Map, FILE_MAP_READ, 0, 0, 0);
      CloseHandle(H);
      H := Map;
      Check('mapear o arquivo', View <> nil);
    end;
    Check('segurar o arquivo', H <> INVALID_HANDLE_VALUE);
    T := TThread.CreateAnonymousThread(
      procedure
      begin
        Sleep(300);
        if View <> nil then UnmapViewOfFile(View);
        CloseHandle(H);
      end);
    T.FreeOnTerminate := False;
    T.Start;
    R := AnonApplyToFile(F, Dir + 'j.bin', AnonDefaultOptions, 'ANSI', nil, nil, nil);
    T.WaitFor;
    T.Free;
    Check('arquivo em uso por um instante: ' + R.ErrorMsg, R.Success and (Get(F) <> A));
  end;
end;

{ A contagem em blocos contra uma leitura caractere a caractere, com quebras cortadas pelos blocos e
  caracteres que tem um byte 10 ou 13 sem serem quebra. }
procedure TestScanner;
const
  cKinds: array[0..4] of TEncodedLineScanKind = (elskByte, elskUtf16LE, elskUtf16BE, elskUtf32LE, elskUtf32BE);
  cUnits: array[0..6] of Cardinal = (10, 13, $0A0A, $0D00, $0A00, $0D41, 65);
var
  K: TEncodedLineScanKind;
  U, R, N, I, J, At, Size: Integer;
  V: Cardinal;
  D: TBytes;
  Want, Got: TList<Int64>;
  C: TProgressiveLineScanner;
  Ok: Boolean;
begin
  Want := TList<Int64>.Create;
  Got := TList<Int64>.Create;
  try
    for K in cKinds do
      for R := 1 to 400 do
      begin
        U := EncodedLineUnitBytes(K);
        N := Random(200);
        SetLength(D, N * U);
        Want.Clear;
        Want.Add(0);
        At := 0;
        for I := 0 to N - 1 do
        begin
          if Random(4) = 0 then V := cUnits[Random(Length(cUnits))] else V := 97 + Cardinal(Random(20));
          if U = 1 then V := V and $FF;
          for J := 0 to U - 1 do
            if K in [elskUtf16BE, elskUtf32BE] then
              D[I * U + U - 1 - J] := Byte(V shr (8 * J))
            else
              D[I * U + J] := Byte(V shr (8 * J));
          { CR seguido de LF: uma quebra so'. }
          if (V = 10) and (At = 1) then
            Want[Want.Count - 1] := (I + 1) * U
          else if (V = 10) or (V = 13) then
            Want.Add((I + 1) * U);
          At := Ord(V = 13);
        end;
        { Depois da ultima quebra so' ha' linha se houver texto. }
        if Want.Last = N * U then Want.Delete(Want.Count - 1);
        Got.Clear;
        C := TProgressiveLineScanner.Create(K, 1,
          procedure(const ALine0, AOffset0: Int64)
          begin
            Got.Add(AOffset0);
          end);
        try
          At := 0;
          while At < Length(D) do
          begin
            Size := Min(1 + Random(40), Length(D) - At);
            C.Feed(@D[At], Size);
            Inc(At, Size);
          end;
          C.Finish;
          Ok := (C.CompletedLines = Want.Count) and (Got.Count = Want.Count);
          for I := 0 to Min(Got.Count, Want.Count) - 1 do Ok := Ok and (Got[I] = Want[I]);
          Check(Format('contagem tipo %d rodada %d: %d linhas, %d posicoes, esperado %d',
            [Ord(K), R, C.CompletedLines, Got.Count, Want.Count]), Ok);
        finally
          C.Free;
        end;
      end;
  finally
    Want.Free;
    Got.Free;
  end;
end;

{ Linhas repetidas e textos frequentes: na memoria e, com o limite minimo, em disco. }
procedure TestRepeated;
var
  E, K, I: Integer;
  L, Keep: TArray<string>;
  Seen: TDictionary<string, Integer>;
  S, Eol, Key: string;
  Last, Csv: Boolean;
  N: Int64;
  X: TPair<string, Integer>;
  Want, Got: TStringList;
begin
  Seen := TDictionary<string, Integer>.Create;
  Want := TStringList.Create;
  Got := TStringList.Create;
  Want.CaseSensitive := True;
  Got.CaseSensitive := True;
  Want.UseLocale := False;
  Got.UseLocale := False;
  try
    for E := 0 to 3 do
      for K := 0 to 7 do
      begin
        LineStatsMemory := IfThen(K and 4 = 0, 64 * 1024 * 1024, 1);
        if Odd(K) then Eol := #10 else Eol := #13#10;
        Last := K and 2 = 0;
        Csv := K and 2 <> 0;
        L := Lines(400, E, 'x');
        for I := 0 to High(L) do
          case Random(4) of
            0: L[I] := L[Random(I + 1)];
            1: L[I] := 'Abc' + IntToStr(Random(30));
            2: L[I] := 'abc' + IntToStr(Random(30)) + ';"a;""b"";' + #$E9 + IntToStr(Random(9)) + '";fim ' + IntToStr(I);
          end;
        { Maior que 2 MB, e outra que so' difere no ultimo caractere. }
        if K = 0 then
        begin
          L[50] := StringOfChar('q', 2200000);
          L[70] := L[50] + '1';
          L[90] := L[50];
        end;
        if not Last then L[High(L)] := 'ultima';
        S := Join(L, Eol, 0, High(L), Last);
        Put(F, Bom(E) + Enc(S, E));
        Seen.Clear;
        Keep := nil;
        S := '';
        for I := 0 to High(L) do
        begin
          Key := L[I];
          if Csv then
          begin
            { A segunda coluna, sem as aspas; vazia quando nao ha'. }
            Key := '';
            if Pos(';"a;""b"";', L[I]) > 0 then
            begin
              Key := Copy(L[I], Pos(';"a;', L[I]) + 2, MaxInt);
              Key := StringReplace(Copy(Key, 1, Pos('";fim', Key) - 1), '""', '"', [rfReplaceAll]);
            end;
          end;
          if Seen.ContainsKey(Key) then Continue;
          Seen.Add(Key, 1);
          S := S + Join(L, Eol, I, I, Last);
          Keep := Keep + [L[I]];
        end;
        if Csv then N := DeleteDuplicateLines(F, Dir + 'r.txt', dkmCsvColumn, ';', 2, nil, nil)
        else N := DeleteDuplicateLines(F, Dir + 'r.txt', dkmWholeLine, ';', 1, nil, nil);
        Check(Format('repetidas %s %d: %d, esperado %d', [cEncs[E], K, N, Length(Keep)]), N = Length(Keep));
        Same(Format('repetidas %s %d', [cEncs[E], K]), Get(Dir + 'r.txt'), Bom(E) + Enc(S, E));

        { Linhas que aparecem mais de uma vez. }
        Seen.Clear;
        for S in L do
          if S <> '' then
            if Seen.ContainsKey(S) then Seen[S] := Seen[S] + 1 else Seen.Add(S, 1);
        Want.Clear;
        for X in Seen do
          if X.Value >= 2 then
          begin
            S := X.Key;
            if S.IndexOfAny(['"', ',']) >= 0 then S := '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
            Want.Add(S + ',' + IntToStr(X.Value));
          end;
        Want.Sort;
        N := ExtractFrequentStrings(F, Dir + 'r.csv', 'T'#$ED'tulo', fsmLines, ';', 2, nil, nil);
        Got.LineBreak := #13#10;
        Got.LoadFromFile(Dir + 'r.csv', TEncoding.UTF8);
        Check('frequentes: titulo', (Got.Count > 0) and (Got[0] = 'T'#$ED'tulo'));
        if Got.Count > 0 then Got.Delete(0);
        Check('frequentes: quantos', N = Want.Count);
        Got.Sort;
        Check(Format('frequentes %s %d', [cEncs[E], K]), Got.Text.Replace(#13#10, #10) = Want.Text.Replace(#13#10, #10));
      end;
    { Texto seguido de zeros, como um log pre-alocado: continua ANSI, UTF-8 ou UTF-16. }
    for E := 0 to 3 do
      for K := 1 to 3 do
      begin
        S := DupeString('linha '#$E9' de log'#13#10, 200);
        Put(F, Enc(S + StringOfChar(#0, 4000 * K * K), E));
        Check(Format('zeros no fim %s %d: %s', [cEncs[E], K, DetectTextFileEncoding(F)]),
          StartsText(cEncs[E], DetectTextFileEncoding(F)));
        Put(F, Enc(StringOfChar(#0, 4000 * K * K) + S, E));
        Check(Format('zeros no comeco %s %d: %s', [cEncs[E], K, DetectTextFileEncoding(F)]),
          StartsText(cEncs[E], DetectTextFileEncoding(F)));
      end;
    { Cancelado: nada de resultado. }
    Check('repetidas: cancelar', DeleteDuplicateLines(F, Dir + 'r.txt', dkmWholeLine, ';', 1, nil,
      function: Boolean begin Result := True; end) = -1);
    Put(F, '');
    Check('repetidas: vazio', DeleteDuplicateLines(F, Dir + 'r.txt', dkmWholeLine, ';', 1, nil, nil) = 0);
    Same('repetidas: vazio', Get(Dir + 'r.txt'), '');
  finally
    Seen.Free;
    Want.Free;
    Got.Free;
  end;
  Check('repetidas: sem temporarios', Length(TDirectory.GetFiles(ExtractFilePath(ParamStr(0)), '*lstat*', TSearchOption.soAllDirectories)) = 0);
end;

{ Uso: RewriteTest medir MB - velocidade de descaracterizar. }
procedure Measure;
var
  B: RawByteString;
  T: TFileStream;
  I: Integer;
  T0: UInt64;
  O: TAnonOptions;
  R: TAnonJobResult;
  Z: TBytes;
begin
  SetLength(Z, 1024 * 1024);
  for I := 0 to 1 do
  begin
    B := Enc(DupeString('Maria Silva;123.456.789-09;maria@empresa.com.br;31/12/1999;rua 15'#13#10, 16000), 0);
    SetLength(B, 1024 * 1024);
    T := TFileStream.Create(F, fmCreate);
    try
      while T.Size < 100 * 1024 * 1024 do
        if I = 0 then T.WriteBuffer(B[1], Length(B)) else T.WriteBuffer(Z[0], Length(Z));
      FlushFileBuffers(T.Handle);
    finally
      T.Free;
    end;
    MMFTestViewChunk := 0;
    O := AnonDefaultOptions;
    O.Key := 5;
    T0 := GetTickCount64;
    R := AnonApplyToFile(F, Dir + 'j.bin', O, 'ANSI', nil, nil, nil);
    Writeln(Format('  medir %d: 100 MB em %d ms %s', [I, GetTickCount64 - T0, R.ErrorMsg]));
  end;
end;

procedure Run(const AName: string; AProc: TProc);
var
  T: UInt64;
  N: Integer;
begin
  if (ParamCount > 0) and (ParamStr(1) <> AName) then Exit;
  T := GetTickCount64;
  N := Fails;
  try
    AProc();
  except
    on E: Exception do Check(AName + ': ' + E.ClassName + ' ' + E.Message, False);
  end;
  Writeln(Format('  %s: %d ms, %d falhas', [AName, GetTickCount64 - T, Fails - N]));
end;

var
  S: string;

begin
  RandSeed := 20270101;
  Dir := ExtractFilePath(ParamStr(0)) + 'rewrite_test\';
  if TDirectory.Exists(Dir) then TDirectory.Delete(Dir, True);
  ForceDirectories(Dir);
  F := Dir + 'dados.txt';
  MMFTestViewChunk := 65536;
  Run('substituir', TestReplace);
  Run('dividir', TestSplit);
  Run('padrao', TestPattern);
  Run('mescla', TestMergeApply);
  Run('descaracterizar', TestAnon);
  Run('ocupado', TestBusy);
  Run('contagem', TestScanner);
  Run('repetidas', TestRepeated);
  if ParamStr(1) = 'medir' then Run('medir', Measure);
  S := TAppLog.Text('', True);
  if S <> '' then Writeln(S);
  TDirectory.Delete(Dir, True);
  Writeln(Format('RewriteTest: %d checks, %d failures', [Checks, Fails]));
  ExitCode := Ord(Fails > 0);
end.
