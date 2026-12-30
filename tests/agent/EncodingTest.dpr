program EncodingTest;

{ Codificacoes e fim de linha: conversao (todas as do menu, nos dois sentidos, com caracteres
  cortados nas fronteiras dos blocos), avisos de perda, cancelar, arquivo novo, BOM na linha 1 e
  deteccao. A referencia e a RTL (TEncoding), nao o codigo testado. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Character,
  uFileFormatConvert, uEolPolicy, uTextEncoding, uLineEditor, uSmoothLoading;

type
  { uLineEditor tem outro TEncoding. }
  TRtlEnc = System.SysUtils.TEncoding;

var
  Dir: string;
  Fails, Checks: Integer;

procedure Check(AOk: Boolean; const AName: string);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FALHOU: ', AName);
end;

function Same(const A, B: TBytes): Boolean;
begin
  Result := (Length(A) = Length(B)) and ((Length(A) = 0) or CompareMem(@A[0], @B[0], Length(A)));
end;

function Hex(const B: TBytes): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    if I < 40 then Result := Result + IntToHex(B[I], 2) + ' ';
end;

{ Bytes de S em AEnc, sem BOM, pela RTL. }
function Ref(const S, AEnc: string): TBytes;
var
  CP: UINT;
  E: TRtlEnc;
  I, N: Integer;
  C: UCS4Char;
begin
  if IsUtf8Encoding(AEnc) then Exit(TRtlEnc.UTF8.GetBytes(S));
  if IsUtf16LEEncoding(AEnc) then Exit(TRtlEnc.Unicode.GetBytes(S));
  if IsUtf16BEEncoding(AEnc) then Exit(TRtlEnc.BigEndianUnicode.GetBytes(S));
  if IsUtf32LEEncoding(AEnc) or IsUtf32BEEncoding(AEnc) then
  begin
    SetLength(Result, Length(S) * 4);
    N := 0;
    I := 1;
    while I <= Length(S) do
    begin
      C := System.Character.TCharacter.ConvertToUtf32(S, I);
      if C > $FFFF then Inc(I);
      Inc(I);
      if IsUtf32LEEncoding(AEnc) then
        PCardinal(@Result[N])^ := C
      else
      begin
        Result[N] := 0;
        Result[N + 1] := Byte(C shr 16);
        Result[N + 2] := Byte(C shr 8);
        Result[N + 3] := Byte(C);
      end;
      Inc(N, 4);
    end;
    SetLength(Result, N);
    Exit;
  end;
  if not TryGetCodePageFromEncoding(AEnc, CP) then CP := GetACP;
  if CP = CP_ACP then CP := GetACP;
  E := TRtlEnc.GetEncoding(CP);
  try
    Result := E.GetBytes(S);
  finally
    E.Free;
  end;
end;

function Back(const B: TBytes; ACP: Integer): string;
var
  E: TRtlEnc;
begin
  E := TRtlEnc.GetEncoding(ACP);
  try
    Result := E.GetString(B);
  finally
    E.Free;
  end;
end;

function BomOf(const AEnc: string): TBytes;
begin
  Result := nil;
  if IsUtf16LEEncoding(AEnc) then Result := TBytes.Create($FF, $FE)
  else if IsUtf16BEEncoding(AEnc) then Result := TBytes.Create($FE, $FF)
  else if IsUtf32LEEncoding(AEnc) then Result := TBytes.Create($FF, $FE, 0, 0)
  else if IsUtf32BEEncoding(AEnc) then Result := TBytes.Create(0, 0, $FE, $FF)
  else if AEnc = 'UTF-8 (BOM)' then Result := TBytes.Create($EF, $BB, $BF);
end;

procedure Put(const AName: string; const B: TBytes);
begin
  TFile.WriteAllBytes(Dir + AName, B);
end;

function Get(const AName: string): TBytes;
begin
  if FileExists(Dir + AName) then Result := TFile.ReadAllBytes(Dir + AName) else Result := nil;
end;

function AllEncodings: TArray<string>;
var
  G, I: Integer;
begin
  Result := ['UTF-8 (no BOM)', 'UTF-8 (BOM)', 'UTF-16 LE', 'UTF-16 BE', 'UTF-32 LE', 'UTF-32 BE',
    'ANSI'];
  for G := 0 to FileFormatCharsetGroupCount - 1 do
    for I := 0 to FileFormatCharsetCount(G) - 1 do
      Result := Result + [FileFormatCharsetId(G, I)];
end;

{ So os caracteres que a codificacao guarda, segundo a RTL. }
function SampleFor(const AEnc: string): string;
const
  cAll: array[0..25] of Word = ($E7, $E3, $F1, $DF, $10D, $142, $151, $15F, $44F, $416, $3B1, $3A9,
    $5E9, $639, $E01, $E44, $105, $20AC, $3042, $8868, $30BD, $4E2D, $6587, $D55C, $2014, $1A1);
var
  I: Integer;
  CP: UINT;
  C: string;
begin
  Result := '';
  for I := 0 to High(cAll) do
  begin
    C := Char(cAll[I]);
    if not IsUnicodeFileEncoding(AEnc) then
    begin
      if (not TryGetCodePageFromEncoding(AEnc, CP)) or (CP = CP_ACP) then CP := GetACP;
      if Back(Ref(C, AEnc), CP) <> C then Continue;
    end;
    Result := Result + C;
  end;
  if IsUnicodeFileEncoding(AEnc) or SameText(AEnc, 'GB18030') then
    Result := Result + #$D83D#$DE00;
end;

procedure TestAllEncodings;
var
  Enc, Unit1, S, Err: string;
  Pad: Integer;
  B, U: TBytes;
  SB: TStringBuilder;
  Stats: TConvertStats;
begin
  for Enc in AllEncodings do
  begin
    Unit1 := SampleFor(Enc);
    Check(Unit1 <> '', Enc + ': nenhum caractere proprio');
    for Pad := 0 to 1 do
    begin
      SB := TStringBuilder.Create;
      try
        SB.Append(StringOfChar('x', Pad));
        while SB.Length < 1500000 do SB.Append(Unit1).Append(Unit1).Append('a'#13#10);
        S := SB.ToString;
      finally
        SB.Free;
      end;
      B := BomOf(Enc) + Ref(S, Enc);
      U := Ref(S, 'UTF-8');
      Put('a', B);
      Check(ConvertTextFile(Dir + 'a', Dir + 'b', Enc, 'UTF-8 (no BOM)', lekUnknown, Stats, Err), Enc + ' -> UTF-8: ' + Err);
      Check(Same(Get('b'), U), Format('%s -> UTF-8 (%d): bytes', [Enc, Pad]));
      Check((Stats.Lost = 0) and (Stats.Bad = 0), Format('%s -> UTF-8: perda %d erro %d', [Enc, Stats.Lost, Stats.Bad]));
      Put('a', U);
      Check(ConvertTextFile(Dir + 'a', Dir + 'b', 'UTF-8', Enc, lekUnknown, Stats, Err), 'UTF-8 -> ' + Enc + ': ' + Err);
      Check(Same(Get('b'), B), Format('UTF-8 -> %s (%d): bytes', [Enc, Pad]));
      Check((Stats.Lost = 0) and (Stats.Bad = 0), Format('UTF-8 -> %s: perda %d erro %d', [Enc, Stats.Lost, Stats.Bad]));
      Check(FirstCharNotInEncoding(Unit1, Enc) = '', Enc + ': FirstCharNotInEncoding');
    end;
  end;
end;

procedure TestEol;
const
  cName: array[lekWindows..lekMac] of string = (#13#10, #10, #13);
var
  Enc, S, W, Err: string;
  K: TLineEndingKind;
  SB: TStringBuilder;
  Stats: TConvertStats;
begin
  for Enc in ['ANSI', 'UTF-8 (BOM)', 'UTF-16 LE', 'UTF-16 BE', 'UTF-32 BE', 'CP932'] do
  begin
    SB := TStringBuilder.Create;
    try
      while SB.Length < 1300000 do SB.Append('ab'#13#10'c'#10#10'd'#13#13#13#10'e');
      S := SB.ToString + #13;
    finally
      SB.Free;
    end;
    Put('a', BomOf(Enc) + Ref(S, Enc));
    for K := lekWindows to lekMac do
    begin
      W := StringReplace(StringReplace(S, #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]);
      if K <> lekUnix then W := StringReplace(W, #10, cName[K], [rfReplaceAll]);
      Check(ConvertTextFile(Dir + 'a', Dir + 'b', Enc, '', K, Stats, Err), 'EOL ' + Enc + ': ' + Err);
      Check(Same(Get('b'), BomOf(Enc) + Ref(W, Enc)), Format('EOL %s %d: bytes', [Enc, Ord(K)]));
      Check(ConvertTextFile(Dir + 'a', Dir + 'b', Enc, 'UTF-16 LE', K, Stats, Err), 'EOL+enc ' + Enc + ': ' + Err);
      Check(Same(Get('b'), BomOf('UTF-16 LE') + Ref(W, 'UTF-16 LE')), Format('EOL+enc %s %d: bytes', [Enc, Ord(K)]));
    end;
  end;
end;

procedure TestWarnings;
var
  Err: string;
  Stats: TConvertStats;
  B: TBytes;
begin
  Put('a', Ref('um'#13#10'dois'#10'a'#$E7#$E3'o '#$65E5#$672C#13'x '#$65E5, 'UTF-8'));
  Check(ConvertTextFile(Dir + 'a', Dir + 'b', 'UTF-8', 'CP1252', lekUnknown, Stats, Err), Err);
  Check((Stats.Lost = 3) and (Stats.FirstLostLine = 3), Format('perda %d linha %d', [Stats.Lost, Stats.FirstLostLine]));
  B := Ref('l1'#10'l2'#10, 'UTF-8') + TBytes.Create($41, $FF, $42, 10, $E7, 10);
  Put('a', B);
  Check(ConvertTextFile(Dir + 'a', Dir + 'b', 'UTF-8', 'UTF-16 LE', lekUnknown, Stats, Err), Err);
  Check((Stats.Bad = 2) and (Stats.FirstBadLine = 3), Format('invalidos %d linha %d', [Stats.Bad, Stats.FirstBadLine]));
  { Grande: a linha do primeiro aviso conta os blocos anteriores. }
  B := TRtlEnc.UTF8.GetBytes(StringOfChar('a', 99) + #10);
  SetLength(B, 100 * 90000);
  for var I := 1 to 89999 do Move(B[0], B[I * 100], 100);
  Put('a', B + Ref(#$4E2D, 'UTF-8'));
  Check(ConvertTextFile(Dir + 'a', Dir + 'b', 'UTF-8', 'ANSI', lekUnknown, Stats, Err), Err);
  if GetACP = 1252 then
    Check((Stats.Lost = 1) and (Stats.FirstLostLine = 90001), Format('perda longe %d linha %d', [Stats.Lost, Stats.FirstLostLine]));
  Check(FirstCharNotInEncoding('a'#$E7#$65E5, 'CP1252') = #$65E5, 'primeiro caractere que nao cabe');
  { Cancelar: nada fica para tras. }
  Check(not ConvertTextFile(Dir + 'a', Dir + 'b', 'UTF-8', 'UTF-16 LE', lekUnknown, Stats, Err, nil,
    function: Boolean begin Result := True; end), 'cancelar');
  Check(Stats.Cancelled and not FileExists(Dir + 'b'), 'cancelar: destino apagado');
  { Vazio: so o BOM. }
  Put('a', nil);
  Check(ConvertTextFile(Dir + 'a', Dir + 'b', 'ANSI', 'UTF-16 BE', lekUnknown, Stats, Err), Err);
  Check(Same(Get('b'), BomOf('UTF-16 BE')), 'vazio -> UTF-16 BE');
  Check(Pos(Format('%d', [GetACP]), AnsiDisplayCaption) > 0, 'nome do ANSI');
  Check(SameEncodingChoice('UTF-8', 'UTF-8 (no BOM)') and not SameEncodingChoice('UTF-8 (BOM)', 'UTF-8 (no BOM)'), 'UTF-8 com e sem BOM sao opcoes diferentes');
end;

function Edit(const AText: string; AOp: TOperationType; ALine: Integer): string;
var
  T: TEditFileThread;
begin
  Result := '';
  T := TEditFileThread.Create(Dir + 'n.txt', AOp, ALine, AText, True, False, False, True, False, nil, 1);
  try
    T.WaitFor;
    if not T.EditSucceeded then Result := T.EditErrorMsg + ' (erro)';
  finally
    T.Free;
  end;
end;

procedure TestNewFiles;
const
  cEol: array[lekWindows..lekMac] of string = (#13#10, #10, #13);
var
  Enc, Txt, E, Nm: string;
  K: TLineEndingKind;
  Op: TOperationType;
  G: TBytes;
begin
  for Enc in AllEncodings do
    for K := lekWindows to lekMac do
      for Op in [otEdit, otInsert] do
      begin
        SetDefaultOutputEolKind(K);
        Put('n.txt', BomOf(Enc));
        Check(Same(BomOf(Enc), TBytes(BytesOf(EncodingBomBytes(Enc + Copy(' BOM', 1, 4 * Ord(Pos('UTF-', Enc) = 1) * Ord(Pos('BOM', Enc) = 0)))))), Enc + ': BOM do arquivo novo');
        DeclareFileEncoding(Dir + 'n.txt', Enc);
        Txt := SampleFor(Enc);
        Nm := Format('novo %s eol=%d op=%d ', [Enc, Ord(K), Ord(Op)]);
        E := Edit(Txt, Op, 1);
        Check(E = '', Nm + E);
        G := Get('n.txt');
        Check(Same(G, BomOf(Enc) + Ref(Txt + cEol[K], Enc)) or Same(G, BomOf(Enc) + Ref(Txt, Enc)), Nm + Hex(G));
        { A segunda linha usa o fim de linha escolhido. }
        E := Edit('b', otInsert, 1);
        Check(E = '', Nm + 'linha 2 ' + E);
        G := Get('n.txt');
        Check(Same(G, BomOf(Enc) + Ref('b' + cEol[K] + Txt + cEol[K], Enc)) or
          Same(G, BomOf(Enc) + Ref('b' + cEol[K] + Txt, Enc)), Nm + 'linha 2 ' + Hex(G));
      end;
  SetDefaultOutputEolKind(lekWindows);
end;

procedure TestBomLine1;
var
  Enc, E: string;
begin
  for Enc in ['UTF-8 (BOM)', 'UTF-16 LE', 'UTF-16 BE', 'UTF-32 LE'] do
  begin
    Put('n.txt', BomOf(Enc) + Ref('one'#13#10'two'#13#10, Enc));
    E := Edit('new', otEdit, 1);
    Check((E = '') and Same(Get('n.txt'), BomOf(Enc) + Ref('new'#13#10'two'#13#10, Enc)), Enc + ' editar linha 1 ' + E + Hex(Get('n.txt')));
    E := Edit('longer line', otEdit, 1);
    Check((E = '') and Same(Get('n.txt'), BomOf(Enc) + Ref('longer line'#13#10'two'#13#10, Enc)), Enc + ' aumentar linha 1 ' + E + Hex(Get('n.txt')));
    E := Edit('ins', otInsert, 1);
    Check((E = '') and Same(Get('n.txt'), BomOf(Enc) + Ref('ins'#13#10'longer line'#13#10'two'#13#10, Enc)), Enc + ' inserir na linha 1 ' + E + Hex(Get('n.txt')));
    E := Edit('', otDelete, 1);
    Check((E = '') and Same(Get('n.txt'), BomOf(Enc) + Ref('longer line'#13#10'two'#13#10, Enc)), Enc + ' excluir linha 1 ' + E + Hex(Get('n.txt')));
  end;
end;

procedure TestDetect;
var
  B: TBytes;
  P: string;
  I: Integer;
begin
  P := Dir + 'd.txt';
  Put('d.txt', Ref(StringOfChar('a', 20000) + #$E7#$E3'o', 'UTF-8'));
  Check(IsUtf8Encoding(DetectTextFileEncoding(P)), 'acento depois de 16 KB');
  for I := 65533 to 65536 do
  begin
    Put('d.txt', Ref(StringOfChar('a', I) + #$4E2D#$6587 + StringOfChar('b', 50), 'UTF-8'));
    Check(IsUtf8Encoding(DetectTextFileEncoding(P)), 'caractere cortado em ' + IntToStr(I));
  end;
  Put('d.txt', TBytes.Create($61, $E7, $E3, $6F, 13, 10));
  Check(not IsUnicodeFileEncoding(DetectTextFileEncoding(P)), 'ANSI com acento');
  for P in ['UTF-16 LE', 'UTF-16 BE', 'UTF-32 LE', 'UTF-32 BE'] do
  begin
    Put('d.txt', BomOf(P) + Ref('abc'#13#10, P));
    Check(SameTextEncodingFamily(DetectTextFileEncoding(Dir + 'd.txt'), P), 'deteccao ' + P);
  end;
  { So ASCII: ANSI, ou o padrao de arquivos novos quando pedido. }
  B := Ref('abc'#13#10, 'UTF-8');
  Put('e.txt', B);
  Check(not IsUnicodeFileEncoding(DetectTextFileEncoding(Dir + 'e.txt')), 'ASCII = ANSI');
  SetAsciiFilesEncoding('UTF-8 (no BOM)');
  Check(IsUtf8Encoding(DetectTextFileEncoding(Dir + 'e.txt')), 'ASCII = UTF-8 pela opcao');
  SetAsciiFilesEncoding('');
  DeclareFileEncoding(Dir + 'e.txt', 'CP1251');
  Check(SameEncodingChoice(DetectTextFileEncoding(Dir + 'e.txt'), 'CP1251'), 'escolha do usuario');
  Put('e.txt', Ref('a'#$E7#$E3'o', 'UTF-8'));
  Check(IsUtf8Encoding(DetectTextFileEncoding(Dir + 'e.txt')), 'os bytes vencem a escolha');
end;

procedure Step(const AName: string; AProc: TProc);
var
  T: UInt64;
  F, C: Integer;
begin
  T := GetTickCount64;
  F := Fails;
  C := Checks;
  try
    AProc();
  except
    on E: Exception do Check(False, AName + ': ' + E.ClassName + ' ' + E.Message);
  end;
  Writeln(Format('%s: %d verificacoes, %d falhas, %d ms', [AName, Checks - C, Fails - F, GetTickCount64 - T]));
end;

begin
  Dir := IncludeTrailingPathDelimiter(TPath.GetTempPath) + 'ff_encoding_test_' + IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(Dir);
  try
    Step('deteccao', TestDetect);
    Step('avisos', TestWarnings);
    Step('fim de linha', TestEol);
    Step('BOM na linha 1', TestBomLine1);
    Step('arquivo novo', TestNewFiles);
    Step('todas as codificacoes', TestAllEncodings);
  finally
    TDirectory.Delete(Dir, True);
  end;
  Writeln(Format('EncodingTest: %d verificacoes, %d falhas', [Checks, Fails]));
  if Fails > 0 then ExitCode := 1;
end.
