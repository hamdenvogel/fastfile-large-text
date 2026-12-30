program ConvertBatchTest;

{ Conversao em lote: pasta e mascara, codificacao e fim de linha na mesma passada, perda, binario,
  copia .bak, outra pasta, cancelar, arquivo so' leitura, linhas com problema e quebras misturadas. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.StrUtils,
  uFileFormatConvert, uConvertBatch, uEolPolicy, uTextEncoding;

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

procedure Put(const AName: string; const AData: TBytes);
begin
  ForceDirectories(ExtractFilePath(Dir + AName));
  TFile.WriteAllBytes(Dir + AName, AData);
end;

function Utf8(const S: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(S);
end;

function IsBytes(const AName: string; const AData: TBytes): Boolean;
var
  B: TBytes;
begin
  if not FileExists(Dir + AName) then Exit(False);
  B := TFile.ReadAllBytes(Dir + AName);
  Result := (Length(B) = Length(AData)) and ((B = nil) or CompareMem(@B[0], @AData[0], Length(B)));
end;

function Load(const AMasks: string; ASub: Boolean = True): TConvertItems;
var
  I: Integer;
begin
  Result := FindFilesToConvert(Dir + 'a', AMasks, ASub, nil);
  for I := 0 to High(Result) do InspectConvertItem(Result[I]);
end;

function Find(const AItems: TConvertItems; const AName: string): TConvertItem;
var
  I: Integer;
begin
  Result := Default(TConvertItem);
  for I := 0 to High(AItems) do
    if SameText(ExtractFileName(AItems[I].Path), AName) then Exit(AItems[I]);
  Check(False, 'nao achou ' + AName);
end;

function Temps: Integer;
begin
  Result := Length(TDirectory.GetFiles(Dir, 'ff_convert*', TSearchOption.soAllDirectories));
end;

procedure MakeFiles;
begin
  if TDirectory.Exists(Dir + 'a') then
  begin
    TFile.SetAttributes(Dir + 'a\ro.txt', []);
    TDirectory.Delete(Dir + 'a', True);
  end;
  Put('a\um.txt', Utf8('ação'#10'dois'#10));
  Put('a\euro.txt', Utf8('ok'#10'日本 e 語'#10'fim'#10'ж'));
  Put('a\ascii.txt', Utf8('abc'#13#10'def'#13#10));
  Put('a\sub\misto.txt', Utf8('a'#13#10'b'#10'c'#13'd é'));
  Put('a\sub\fora.csv', Utf8('x;y'#10));
  Put('a\bin.txt', TBytes.Create(1, 0, 2, 0, 0, 0, 3, 200, 0, 0, 7, 0));
  Put('a\vazio.txt', nil);
  Put('a\ro.txt', Utf8('é'#10));
  Put('a\.git\cfg.txt', Utf8('é'#10));
  Put('a\um.txt.bak', Utf8('antigo'));
  TFile.SetAttributes(Dir + 'a\ro.txt', [TFileAttribute.faReadOnly]);
end;

procedure Finding;
var
  L: TConvertItems;
begin
  MakeFiles;
  L := Load('*.txt');
  Check(Length(L) = 7, Format('mascara e subpastas: %d', [Length(L)]));
  Check(Length(Load('*.txt;*.csv')) = 8, 'duas mascaras');
  Check(Length(Load('*.txt', False)) = 6, 'sem subpastas');
  Check(Length(Load('*.*')) = 8, 'tudo, sem .bak e sem .git');
  Check(Find(L, 'bin.txt').State = csBinary, 'binario');
  Check(Find(L, 'misto.txt').Eol = lekMixed, 'misto');
  Check(Find(L, 'misto.txt').Rel = 'sub\misto.txt', 'caminho relativo');
  Check(IsUtf8Encoding(Find(L, 'um.txt').Enc), 'detecta UTF-8');
end;

procedure Replace;
var
  L: TConvertItems;
  O: TConvertBatchOptions;
begin
  MakeFiles;
  L := Load('*.txt');
  O := Default(TConvertBatchOptions);
  O.DstEnc := 'CP1252';
  O.Eol := lekWindows;
  O.KeepBackup := True;
  RunConvertBatch(L, O, nil, nil);
  Check(Find(L, 'um.txt').State = csDone, 'um: ' + Find(L, 'um.txt').Error);
  Check(IsBytes('a\um.txt', TBytes.Create($61, $E7, $E3, $6F, 13, 10, $64, $6F, $69, $73, 13, 10)), 'codificacao e quebra juntas');
  Check(IsBytes('a\um.txt.bak', Utf8('antigo')), 'copia antiga intacta');
  Check(IsBytes('a\um.txt.bak2', Utf8('ação'#10'dois'#10)), 'copia nova');
  Check(Find(L, 'um.txt').BackupPath = Dir + 'a\um.txt.bak2', 'nome da copia');
  Check((Find(L, 'euro.txt').State = csLoss) and (Find(L, 'euro.txt').Lost = 4) and
    (Find(L, 'euro.txt').FirstLine = 2), Format('perda: %d linha %d', [Find(L, 'euro.txt').Lost, Find(L, 'euro.txt').FirstLine]));
  Check(IsBytes('a\euro.txt', Utf8('ok'#10'日本 e 語'#10'fim'#10'ж')), 'com perda: intacto');
  Check(not FileExists(Dir + 'a\euro.txt.bak'), 'com perda: sem copia');
  Check((Find(L, 'ascii.txt').State = csSame) and not FileExists(Dir + 'a\ascii.txt.bak'), 'ja estava certo');
  Check(Find(L, 'vazio.txt').State = csSame, 'vazio');
  Check(Find(L, 'bin.txt').State = csBinary, 'binario intocado');
  Check(IsBytes('a\sub\misto.txt', TBytes.Create($61, 13, 10, $62, 13, 10, $63, 13, 10, $64, 32, $E9)), 'misto corrigido');
  Check((Find(L, 'ro.txt').State = csError) and (Find(L, 'ro.txt').Error <> ''), 'so leitura: erro');
  Check(IsBytes('a\ro.txt', Utf8('é'#10)), 'so leitura: intacto');
  Check(Temps = 0, 'temporarios');
  { De novo: nada muda. }
  RunConvertBatch(L, O, nil, nil);
  Check((Find(L, 'um.txt').State = csSame) and not FileExists(Dir + 'a\um.txt.bak3'), 'segunda vez');

  O.AllowLoss := True;
  O.KeepBackup := False;
  RunConvertBatch(L, O, nil, nil);
  Check((Find(L, 'euro.txt').State = csDone) and (Find(L, 'euro.txt').Lost = 4), 'perda aceita');
  Check(IsBytes('a\euro.txt', TEncoding.ASCII.GetBytes('ok'#13#10'?? e ?'#13#10'fim'#13#10'?')), 'perda: resultado');
end;

procedure OtherFolder;
var
  L: TConvertItems;
  O: TConvertBatchOptions;
begin
  MakeFiles;
  L := Load('*.txt');
  O := Default(TConvertBatchOptions);
  O.DstEnc := 'UTF-8 (BOM)';
  O.OutDir := Dir + 'b';
  RunConvertBatch(L, O, nil, nil);
  Check(IsBytes('b\sub\misto.txt', TBytes.Create($EF, $BB, $BF) + Utf8('a'#13#10'b'#10'c'#13'd é')), 'arvore na outra pasta: ' + Find(L, 'misto.txt').Error);
  Check(IsBytes('a\sub\misto.txt', Utf8('a'#13#10'b'#10'c'#13'd é')), 'original intacto');
  Check(FileExists(Dir + 'b\vazio.txt') and not FileExists(Dir + 'b\bin.txt'), 'vazio vai, binario nao');
  Check(FileExists(Dir + 'b\ro.txt'), 'origem so leitura pode ser lida');
  Check(Temps = 0, 'temporarios da outra pasta');
end;

procedure SourceChoice;
var
  L: TConvertItems;
  O: TConvertBatchOptions;
begin
  Put('a\dos.txt', TBytes.Create($61, $87, $C6, $6F, 10));  { "ação" em CP850 }
  SetLength(L, 1);
  L[0] := ConvertItemOf(Dir + 'a\dos.txt');
  InspectConvertItem(L[0]);
  O := Default(TConvertBatchOptions);
  O.SrcEnc := 'CP850';
  O.DstEnc := 'UTF-8 (no BOM)';
  RunConvertBatch(L, O, nil, nil);
  Check(IsBytes('a\dos.txt', Utf8('ação'#10)), 'codificacao atual escolhida');
  { O arquivo muda de ANSI para UTF-8 depois de entrar na lista. }
  Put('a\mudou.txt', TBytes.Create($61, $E7, $E3, $6F, 13, 10));
  L[0] := ConvertItemOf(Dir + 'a\mudou.txt');
  InspectConvertItem(L[0]);
  Put('a\mudou.txt', Utf8('ação ção'#13#10));
  O := Default(TConvertBatchOptions);
  O.DstEnc := 'UTF-8 (no BOM)';
  O.Eol := lekUnix;
  RunConvertBatch(L, O, nil, nil);
  Check((L[0].State = csDone) and IsBytes('a\mudou.txt', Utf8('ação ção'#10)), 'mudou depois de entrar na lista');
  Check(not RefreshConvertItem(L[0]), 'convertido nao e'' examinado de novo');
end;

procedure CancelAndSwap;
var
  L: TConvertItems;
  O: TConvertBatchOptions;
  B: TBytes;
  I, Calls, Swaps: Integer;
  Last: Int64;
begin
  SetLength(B, 60 * 1024 * 1024);
  for I := 0 to High(B) do B[I] := Ord('a');
  for I := 1 to Length(B) div 100 - 1 do B[I * 100] := 10;
  B[10] := $C3;
  B[11] := $A9;
  Put('a\g.txt', B);
  SetLength(L, 1);
  L[0] := ConvertItemOf(Dir + 'a\g.txt');
  InspectConvertItem(L[0]);
  O := Default(TConvertBatchOptions);
  O.DstEnc := 'CP1252';
  Calls := 0;
  RunConvertBatch(L, O, nil,
    function: Boolean
    begin
      Inc(Calls);
      Result := Calls > 2;
    end);
  Check(L[0].State = csCancelled, 'cancelado');
  Check(IsBytes('a\g.txt', B) and (Temps = 0), 'cancelar nao muda nada');
  Swaps := 0;
  Last := 0;
  RunConvertBatch(L, O,
    procedure(const ADone, ATotal: Int64)
    begin
      Check((ADone >= Last) and (ADone <= ATotal), 'porcentagem volta');
      Last := ADone;
    end, nil, Dir + 'a\g.txt',
    function(AIndex: Integer; const ATemp, ATarget, ABackup: string; out AError: string): Boolean
    begin
      Inc(Swaps);
      Result := ReplaceByConverted(ATemp, ATarget, ABackup, AError);
    end);
  Check((L[0].State = csDone) and (Swaps = 1) and (Last = Length(B)), 'arquivo aberto: troca por quem o mostra');
end;

procedure Many;
var
  L: TConvertItems;
  O: TConvertBatchOptions;
  I, Bad: Integer;
  T: UInt64;
begin
  for I := 1 to 400 do Put(Format('m\%d\f%d.txt', [I mod 7, I]), Utf8('linha é ' + IntToStr(I) + #10));
  L := FindFilesToConvert(Dir + 'm', '', True, nil);
  for I := 0 to High(L) do InspectConvertItem(L[I]);
  Check(Length(L) = 400, 'muitos: lista');
  O := Default(TConvertBatchOptions);
  O.DstEnc := 'UTF-16 LE';
  O.Eol := lekWindows;
  T := GetTickCount64;
  RunConvertBatch(L, O, nil, nil);
  Writeln('400 arquivos: ', GetTickCount64 - T, ' ms');
  Bad := 0;
  for I := 1 to 400 do
    if not IsBytes(Format('m\%d\f%d.txt', [I mod 7, I]), TBytes.Create($FF, $FE) +
      TEncoding.Unicode.GetBytes('linha é ' + IntToStr(I) + #13#10)) then Inc(Bad);
  Check(Bad = 0, Format('muitos em paralelo: %d errados', [Bad]));
end;

procedure Issues;
var
  St: TConvertStats;
  Err: string;
  B: TStringBuilder;
  I: Integer;
begin
  B := TStringBuilder.Create;
  try
    { Passa das fronteiras dos blocos de 2 MB. }
    for I := 1 to 300000 do
      if I mod 1000 = 0 then
        B.Append('linha ').Append(I).Append(' com 語 e ж'#13#10)
      else
        B.Append('linha ').Append(I).Append(' comum é'#13#10);
    Put('i.txt', Utf8(B.ToString));
  finally
    B.Free;
  end;
  Check(ConvertTextFile(Dir + 'i.txt', '', 'UTF-8 (no BOM)', 'CP1252', lekUnknown, St, Err), 'so ler: ' + Err);
  Check((St.Lost = 600) and (Length(St.Issues) = cMaxConvertIssues), Format('conta: %d, %d', [St.Lost, Length(St.Issues)]));
  for I := 0 to High(St.Issues) do
    Check((St.Issues[I].Line = (I + 1) * 1000) and (St.Issues[I].Chars = '語ж') and
      (St.Issues[I].Text = Format('linha %d com 語 e ж', [(I + 1) * 1000])),
      Format('linha com problema %d: %d %s', [I, St.Issues[I].Line, St.Issues[I].Text]));
  Check((St.Crlf = 300000) and (St.Lf = 0) and (St.Cr = 0) and (St.LineEnding = lekWindows), 'quebras contadas');
  Check(Length(TDirectory.GetFiles(Dir, '*.*')) = 1, 'so ler nao grava');

  Put('j.txt', Utf8('um'#10'dois ') + TBytes.Create($FF) + Utf8(' x'#10'fim'));
  Check(ConvertTextFile(Dir + 'j.txt', '', 'UTF-8 (no BOM)', 'UTF-16 LE', lekUnknown, St, Err), Err);
  Check((St.Bad = 1) and (Length(St.Issues) = 1) and St.Issues[0].Bad and (St.Issues[0].Line = 2) and
    StartsStr('dois ', St.Issues[0].Text), 'trecho invalido');
  Put('j.txt', Utf8('abc'#10));
  ConvertTextFile(Dir + 'j.txt', '', 'UTF-8 (no BOM)', 'CP1252', lekUnix, St, Err);
  Check(not St.Changed, 'nada muda');
  ConvertTextFile(Dir + 'j.txt', '', 'UTF-8 (no BOM)', 'CP1252', lekMac, St, Err);
  Check(St.Changed, 'so a quebra muda, com o mesmo tamanho');
end;

procedure MixedAndNew;
var
  B: TBytes;
  I: Integer;
begin
  { Comeca com CRLF e so' depois do primeiro megabyte passa a LF. }
  SetLength(B, 20 * 1024 * 1024);
  for I := 0 to High(B) do B[I] := Ord('x');
  for I := 1 to Length(B) div 80 - 1 do
  begin
    B[I * 80] := 10;
    if I * 80 < 1024 * 1024 then B[I * 80 - 1] := 13;
  end;
  Put('k.txt', B);
  Check(DetectLineEndingFromFile(Dir + 'k.txt') = lekWindows, 'comeco');
  Check(SampleLineEnding(Dir + 'k.txt', 'ANSI') = lekMixed, 'mistura longe do comeco');
  Put('k.txt', TEncoding.Unicode.GetBytes('a'#13#10'b'#13#10));
  Check(SampleLineEnding(Dir + 'k.txt', 'UTF-16 LE') = lekWindows, 'UTF-16');
  Put('k.txt', Utf8('sem quebra'));
  Check(SampleLineEnding(Dir + 'k.txt', 'ANSI') = lekUnknown, 'sem quebra');

  Put('n.txt', nil);
  SetDefaultOutputEolKind(lekWindows);
  DeclareFileEol(Dir + 'n.txt', lekUnix);
  Check(OutputEolForFile(Dir + 'n.txt') = #10, 'novo: fim de linha escolhido');
  Put('n.txt', Utf8('a'#13'b'#13));
  Check(OutputEolForFile(Dir + 'n.txt') = #13, 'o do arquivo vale mais');
  DeclareFileEol(Dir + 'n.txt', lekUnknown);
  Put('n.txt', nil);
  Check(OutputEolForFile(Dir + 'n.txt') = #13#10, 'esquecida: padrao');
end;

begin
  Dir := TPath.Combine(TPath.GetTempPath, 'ff_cvbatch_' + IntToStr(GetCurrentProcessId)) + '\';
  ForceDirectories(Dir);
  try
    try
      Finding;
      Replace;
      OtherFolder;
      SourceChoice;
      CancelAndSwap;
      Many;
      Issues;
      MixedAndNew;
      Put('misto_mac.txt', TEncoding.UTF8.GetBytes('a'#13#10'b'#10'c'#13#10));
      SetDefaultOutputEolKind(lekMac);
      Check(OutputEolForFile(Dir + 'misto_mac.txt') = #13#10, 'misto com padrao CR');
      SetDefaultOutputEolKind(lekWindows);
    except
      on E: Exception do
      begin
        Inc(Fails);
        Writeln(E.ClassName, ': ', E.Message);
      end;
    end;
  finally
    if FileExists(Dir + 'a\ro.txt') then TFile.SetAttributes(Dir + 'a\ro.txt', []);
    TDirectory.Delete(Dir, True);
  end;
  Writeln(Format('%d verificacoes, %d falhas', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
