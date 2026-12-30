program MruFileTest;

{ Operacoes da lista de recentes: nomes, copia, Lixeira, pedidos escritos nos 30 idiomas, o que
  vai para a IA, historico e pares do FastMerge, menu da lista e a janela "Fale com a IA".
  "MruFileTest shots <pasta>" grava fotos em alguns idiomas.
  "MruFileTest mouse" move o ponteiro de verdade e testa so' o tempo do cartao dos icones. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, System.IOUtils,
  System.Math, System.StrUtils, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics,
  Vcl.Imaging.pngimage, Vcl.Menus,
  uI18n, uBidiLayout, uFastFileScale, uFileSessionHistory, uDiffVersions, uMruFileOps, uMruFileChat,
  uMruFind, uMruIconTip, UnitPopupMruList;

function PrintWindow(Wnd: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external user32;

type
  TStep = reference to procedure(F: TCustomForm);

  TProbe = class
    Timer: TTimer;
    Step: TStep;
    Ran: Boolean;
    Action: TMruFileAction;
    Path: string;
    Menu: TStringList;
    { Chat }
    Ops, FailWith: string;
    Reload: Boolean;
    procedure Tick(Sender: TObject);
    procedure MenuTick(Sender: TObject);
    procedure Pick(Sender: TObject; const AValue: string; AIndex: Integer);
    procedure Str(Sender: TObject; const APath: string);
    procedure Act(Sender: TObject; AAction: TMruFileAction; const APath: string);
    function Run(AAction: TMruFileAction; const APath, ANewName: string;
      out ANewPath, AError: string; out AReload: Boolean): Boolean;
  end;

var
  Checks, Fails: Integer;
  Where, ShotDir, Dir: string;
  Probe: TProbe;
  Host: TForm;
  AiAnswer, AiError, AiPrompt: string;
  AiCalls: Integer;

procedure Check(AOk: Boolean; const AWhat: string);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  if Fails <= 80 then Writeln('FALHA: ', Where, ': ', AWhat);
end;

procedure Pump(AMs: Cardinal);
var
  T: Cardinal;
begin
  T := GetTickCount;
  repeat
    Application.ProcessMessages;
    Sleep(2);
  until GetTickCount - T >= AMs;
end;

procedure SaveShot(F: TWinControl; const AName: string);
var
  B: TBitmap;
  P: TPngImage;
begin
  if ShotDir = '' then Exit;
  B := TBitmap.Create;
  P := TPngImage.Create;
  try
    RedrawWindow(F.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN or RDW_UPDATENOW);
    B.SetSize(F.Width, F.Height);
    B.Canvas.Lock;
    PrintWindow(F.Handle, B.Canvas.Handle, 0);
    B.Canvas.Unlock;
    P.Assign(B);
    P.SaveToFile(TPath.Combine(ShotDir, AName + '.png'));
  finally
    P.Free;
    B.Free;
  end;
end;

function InDir(const AName: string): string;
begin
  Result := TPath.Combine(Dir, AName);
end;

procedure Put(const AName: string; ASize: Integer = 100);
begin
  TFile.WriteAllText(InDir(AName), StringOfChar('x', ASize));
end;

function Parse(const AText, AFile: string; out P: TMruPlan): Boolean;
begin
  Result := MruParseRequest(AText, InDir(AFile), P);
end;

{ ---------------------------------------------------------------------------- }

procedure TestNames;
var
  P: string;
begin
  Where := 'nomes';
  Put('dados.csv');
  Check(ExtractFileName(MruNextCopyPath(InDir('dados.csv'))) = 'dados-001.csv', '-001');
  Put('dados-001.csv');
  Check(ExtractFileName(MruNextCopyPath(InDir('dados.csv'))) = 'dados-002.csv', '-002');
  Check(ExtractFileName(MruNextCopyPath(InDir('dados-001.csv'))) = 'dados-002.csv', 'copia da copia');
  Put('erro-404.txt');
  Check(ExtractFileName(MruNextCopyPath(InDir('erro-404.txt'))) = 'erro-404-001.txt', 'numero que nao e'' copia');
  Check(ExtractFileName(MruNextCopyPath(InDir('.env'))) = '.env-001', 'so'' extensao');
  Check(ExtractFileName(MruNextCopyPath(InDir('semext'))) = 'semext-001', 'sem extensao');
  Check(MruCheckNewName(InDir('dados.csv'), 'novo.csv', P) = mneOk, 'nome livre');
  Check(P = InDir('novo.csv'), 'mesma pasta');
  Check(MruCheckNewName(InDir('dados.csv'), 'DADOS-001.CSV', P) = mneExists, 'ja'' existe');
  Check(MruCheckNewName(InDir('dados.csv'), 'DADOS.csv', P) = mneOk, 'so'' a caixa');
  Check(MruCheckNewName(InDir('dados.csv'), 'dados.csv', P) = mneExists, 'nome igual');
  for P in ['', ' ', 'a\b.txt', '..\x.txt', 'C:\x.txt', 'a:b', 'a*', 'a?', 'a"', 'a<', 'a>', 'a|b',
    'fim.', 'con', 'NUL.txt', 'com1.log', 'a'#9'b', '..', ' x.txt'] do
  begin
    var Q: string;
    Check(MruCheckNewName(InDir('dados.csv'), P, Q) = mneInvalid, 'aceitou "' + P + '"');
  end;
  Check(MruCompleteName('c:\a.csv', 'novo') = 'novo.csv', 'herda extensao');
  Check(MruCompleteName('c:\a.csv', 'novo.txt') = 'novo.txt', 'extensao pedida');
end;

procedure TestCopyTrash;
var
  Err, S: string;
  Calls: Integer;
  F: TFileStream;
  A, B: TBytes;
begin
  Where := 'copia';
  SetLength(A, 9 * 1024 * 1024);
  for Calls := 0 to High(A) do A[Calls] := Byte(Calls * 7 + Calls shr 11);
  TFile.WriteAllBytes(InDir('g.bin'), A);
  Calls := 0;
  { O arquivo aberto para leitura e gravacao no programa tambem pode ser copiado. }
  F := TFileStream.Create(InDir('g.bin'), fmOpenRead or fmShareDenyNone);
  try
    Check(MruCopyFile(InDir('g.bin'), InDir('g-001.bin'),
      procedure(APermille: Integer; ADone, ATotal: Int64; var ACancel: Boolean)
      begin
        Inc(Calls);
        if (APermille < 0) or (APermille > 1000) or (ADone > ATotal) then Calls := -1000;
      end, Err), 'copiar: ' + Err);
  finally
    F.Free;
  end;
  Check(Calls > 0, 'progresso');
  B := TFile.ReadAllBytes(InDir('g-001.bin'));
  Check((Length(A) = Length(B)) and CompareMem(@A[0], @B[0], Length(A)), 'conteudo da copia');
  Check(not MruCopyFile(InDir('dados.csv'), InDir('g-001.bin'), nil, Err) and (Err <> ''), 'nao sobrescreve');
  Check(Length(TFile.ReadAllBytes(InDir('g-001.bin'))) = Length(A), 'destino intacto');
  Check(not MruCopyFile(InDir('g.bin'), InDir('g-002.bin'),
    procedure(APermille: Integer; ADone, ATotal: Int64; var ACancel: Boolean)
    begin
      ACancel := True;
    end, Err) and (Err = ''), 'cancelar');
  Check(not FileExists(InDir('g-002.bin')), 'copia incompleta ficou');
  Check(MruCopyFile(InDir('dados.csv'), InDir('nil.csv'), nil, Err), 'sem progresso');
  Where := 'lixeira';
  S := InDir('lixo_teste_fastfile.txt');
  TFile.WriteAllText(S, 'x');
  F := TFileStream.Create(S, fmOpenRead or fmShareDenyWrite);
  try
    Check(not MruTrashFile(S, 0, Err) and FileExists(S), 'arquivo em uso foi apagado');
  finally
    F.Free;
  end;
  Check(MruTrashFile(S, 0, Err) and not FileExists(S), 'mover: ' + Err);
end;

procedure TestHistory;
var
  A, B, C, S: string;
  L: TStringList;
begin
  Where := 'historico';
  A := InDir('h.txt');
  B := InDir('h-001.txt');
  C := InDir('h_novo.txt');
  Put('h.txt');
  Put('h-001.txt');
  FFHistoryAppendCopy(A, B);
  S := TFile.ReadAllText(FFHistoryJournalPath(A), TEncoding.UTF8);
  Check(ContainsText(S, 'COPY|to|' + B), 'original sem a copia');
  S := TFile.ReadAllText(FFHistoryJournalPath(B), TEncoding.UTF8);
  Check(ContainsText(S, 'COPY|from|' + A), 'copia sem a origem');
  L := TStringList.Create;
  try
    DiffPairAdd(A, B);
    DiffPairsOf(A, L);
    Check(L.IndexOf(B) >= 0, 'par do FastMerge');
    RenameFile(A, C);
    FFHistoryRenameData(A, C);
    DiffPairsRename(A, C);
    Check(not FileExists(FFHistoryJournalPath(A)), 'diario antigo ficou');
    S := TFile.ReadAllText(FFHistoryJournalPath(C), TEncoding.UTF8);
    Check(ContainsText(S, 'COPY|to|' + B), 'historico perdido');
    Check(ContainsText(S, 'RENAME|h.txt'), 'sem o nome antigo');
    Check(StartsText('#FFHISTv1 src=' + C, S.TrimLeft([#$FEFF])), 'cabecalho');
    L.Clear;
    DiffPairsOf(C, L);
    Check(L.IndexOf(B) >= 0, 'par nao acompanhou o nome');
  finally
    L.Free;
    System.SysUtils.DeleteFile(FFHistoryJournalPath(A));
    System.SysUtils.DeleteFile(FFHistoryJournalPath(B));
    System.SysUtils.DeleteFile(FFHistoryJournalPath(C));
  end;
end;

procedure TestRequests;
var
  P: TMruPlan;
  S, Hello: string;
  Lang: TAppLanguage;

  procedure Want(const AText: string; AAct: TMruFileAction; const AName: string = '';
    AOpen: Boolean = False);
  begin
    Check(Parse(AText, 'dados.csv', P) and (P.Action = AAct) and (P.NewName = AName) and
      (P.ThenOpen = AOpen), Format('"%s" -> %d "%s"', [AText, Ord(P.Action), P.NewName]));
  end;

  procedure ToAI(const AText: string);
  begin
    Check(not Parse(AText, 'dados.csv', P), 'devia ir para a IA: ' + AText);
  end;

begin
  Where := 'pedidos';
  Want('Eu quero renomear este arquivo para ''xxxxxx.txt''', mfaRename, 'xxxxxx.txt');
  Want('renomear dados.csv para vendas 2026.csv', mfaRename, '2026.csv');
  Want('renomeie para "vendas 2026"', mfaRename, 'vendas 2026.csv');
  Want('renomeia pra novo.txt e abre', mfaRename, 'novo.txt', True);
  Want('rename dados.csv to clients.csv', mfaRename, 'clients.csv');
  Want('duplicar', mfaDuplicate);
  Want('faz uma cópia desse arquivo', mfaDuplicate);
  Want('duplique com o nome “backup.csv” e abra', mfaDuplicate, 'backup.csv', True);
  Want('excluir este arquivo', mfaTrash);
  Want('comparar', mfaCompare);
  Want('abrir a pasta', mfaOpenFolder);
  Want('mostra o histórico', mfaHistory);
  Want('abre ele', mfaOpen);
  Want('renommer en l''été.txt', mfaRename, 'l''été.txt');
  ToAI('não apague este arquivo');
  ToAI('don''t delete it');
  ToAI('apague a linha 10');
  ToAI('copiar o caminho');
  ToAI('quantas linhas tem?');
  ToAI('comparar com outro.csv');
  ToAI('renomear e excluir');
  ToAI('renomear para algo melhor');
  Want('mudar o nome', mfaRename);
  Want('mude o nome para "x.csv"', mfaRename, 'x.csv');
  Want('manda pra lixeira', mfaTrash);
  ToAI('no borres este archivo');
  ToAI('');
  for Lang := Low(TAppLanguage) to High(TAppLanguage) do
  begin
    Where := 'pedidos ' + AppLanguageCode(Lang);
    SetCurrentLanguage(Lang);
    { O exemplo da propria janela tem de funcionar sem rede. }
    Hello := Format(TrText('MruChat.Hello'), ['novo-001.csv']);
    { Em turco "ne" (o que) parece a negacao de outros idiomas: so' o exemplo. }
    if Lang = TAppLanguage.alTurkish then Hello := Copy(Hello, Pos(':', Hello) + 1, MaxInt);
    Want(Hello, mfaRename, 'novo-001.csv');
    S := StringReplace(StripHotkey(TrText('MRU.Rename')), '...', '', []);
    Want(S + ' "novo.txt"', mfaRename, 'novo.txt');
    Want(S, mfaRename);
    Want(TrText('MRU.Duplicate'), mfaDuplicate);
    Want(TrText('MRU.Compare'), mfaCompare);
    Want(StripHotkey(TrText('Session history')), mfaHistory);
    Want(TrText('ExportDone.OpenFolder'), mfaOpenFolder);
    Want(StripHotkey(TrText('Open file')), mfaOpen);
    Want(TrText('MRU.Trash'), mfaTrash);
  end;
end;

procedure TestAI;
var
  P: TMruPlan;
  S: string;
begin
  Where := 'IA';
  S := MruBuildPrompt('sugira um "nome"', 'C:\Clientes Secretos\Joana\dados.csv', 1234, 'pt-BR');
  Check(Pos('Secretos', S) + Pos('Joana', S) = 0, 'a pasta foi para a IA');
  Check((Pos('dados.csv', S) > 0) and (Pos('1234', S) > 0) and (Pos('pt-BR', S) > 0), 'contexto');
  Check(Pos('sugira um \"nome\"', S) > 0, 'pedido escapado');
  Check(MruParseAnswer('```json'#10'{"action":"rename","new_name":"vendas","then_open":true,"reply":"ok"}'#10'```',
    'c:\dados.csv', P) and (P.Action = mfaRename) and (P.NewName = 'vendas.csv') and P.ThenOpen, 'renomear');
  Check(MruParseAnswer('{"resposta":"{\"action\":\"trash\"}"}', 'c:\a.csv', P) and (P.Action = mfaTrash), 'embrulhada');
  Check(MruParseAnswer('{"action":"open","new_name":"x"}', 'c:\a.csv', P) and (P.NewName = ''), 'nome sem uso');
  for S in ['', 'oi', '{', '{}', '{"action":"format_disk"}', '[1]', '{"action":5}', '{"action":'] do
    Check(not MruParseAnswer(S, 'c:\a.csv', P), 'aceitou ' + S);
  Check(MruNameInRequest('chame de Vendas', 'vendas.csv'), 'nome escrito');
  Check(not MruNameInRequest('sugira um nome', 'vendas.csv'), 'nome inventado');
end;

{ ---------------------------------------------------------------------------- }

procedure TProbe.Tick(Sender: TObject);
var
  I: Integer;
  S: TStep;
begin
  for I := 0 to Screen.CustomFormCount - 1 do
    if (Screen.CustomForms[I].ClassName = 'TMruChatForm') and Screen.CustomForms[I].Visible and
       Assigned(Step) then
    begin
      Timer.Enabled := False;
      S := Step;
      Step := nil;
      Ran := True;
      try
        S(Screen.CustomForms[I]);
      except
        on E: Exception do Check(False, E.ClassName + ': ' + E.Message);
      end;
      if Screen.CustomForms[I].ModalResult = mrNone then
        Screen.CustomForms[I].ModalResult := mrCancel;
      Exit;
    end;
end;

{ O menu esta' aberto: le os itens e fecha. }
procedure TProbe.MenuTick(Sender: TObject);
var
  I: Integer;
  M: TPopupMenu;
begin
  if not Assigned(FormPopupMruList) then Exit;
  M := nil;
  for I := 0 to FormPopupMruList.ComponentCount - 1 do
    if FormPopupMruList.Components[I] is TPopupMenu then
      M := TPopupMenu(FormPopupMruList.Components[I]);
  if (M = nil) or (M.Items.Count = 0) then Exit;
  Timer.Enabled := False;
  Menu.Clear;
  for I := 0 to M.Items.Count - 1 do
    Menu.AddObject(M.Items[I].Caption, TObject(NativeInt(Ord(M.Items[I].Enabled))));
  Check(FormPopupMruList.Visible, 'a lista fechou com o menu aberto');
  EndMenu;
end;

procedure TProbe.Pick(Sender: TObject; const AValue: string; AIndex: Integer);
begin
  Action := mfaOpen;
  Path := AValue;
end;

procedure TProbe.Str(Sender: TObject; const APath: string);
begin
end;

procedure TProbe.Act(Sender: TObject; AAction: TMruFileAction; const APath: string);
begin
  Action := AAction;
  Path := APath;
end;

function TProbe.Run(AAction: TMruFileAction; const APath, ANewName: string;
  out ANewPath, AError: string; out AReload: Boolean): Boolean;
begin
  Ops := Ops + Format('%d:%s;', [Ord(AAction), ANewName]);
  AReload := Reload;
  AError := FailWith;
  FailWith := '';
  ANewPath := APath;
  if ANewName <> '' then ANewPath := ExtractFilePath(APath) + ANewName
  else if AAction = mfaDuplicate then ANewPath := MruNextCopyPath(APath);
  Result := AError = '';
end;

procedure ShowList(AWidth: Integer; AFiles: TStrings);
begin
  Probe.Action := mfaNone;
  Probe.Path := '';
  ShowMruListPopup(Host, 'Recent files', '...', AFiles, AWidth, Point(60, 60), Probe.Pick, '',
    Probe.Str, Probe.Str, nil, nil, 0, nil, nil, nil, Probe.Str, Probe.Str, nil, Probe.Act);
  Pump(60);
end;

procedure IconPoint(ARow, AIcon: Integer; out X, Y: Integer);
var
  R: TRect;
begin
  R := FormPopupMruList.lstItems.ItemRect(ARow);
  X := 3 + 8 + AIcon * 20 + 8;
  if not BidiIsRtl then X := R.Right - X;
  Y := (R.Top + R.Bottom) div 2;
end;

{ O cartao de cada icone: textos do idioma, dentro da tela em qualquer canto, sem tomar o foco. }
procedure TestIconTip(const ACode: string; ASnap: Boolean);
var
  Tip: TMruIconTip;
  Info: TMruIconTipInfo;
  Act, C, Ppi: Integer;
  W, R, A: TRect;
  Fg, NowFg: HWND;
  Pid: DWORD;
begin
  Tip := TMruIconTip.Create(nil);
  Tip.Animate := False;
  try
    W := Screen.MonitorFromPoint(Point(5, 5)).WorkareaRect;
    Fg := GetForegroundWindow;
    for Act := 1 to 7 do
    begin
      Info := FormPopupMruList.IconTipInfo(Act, IfThen(Act < 7, InDir('dados.csv')));
      Check((Info.Title <> '') and (Info.Body <> '') and (Pos('MRU.', Info.Title + Info.Body) = 0) and
        (Pos('ExportDone.', Info.Title) = 0), Format('cartao %d sem texto', [Act]));
      Check((Act = 7) or (Info.Subject = 'dados.csv'), 'cartao sem o nome do arquivo');
      for Ppi in [96, 144, 192] do
        for C := 0 to 4 do
        begin
          if (C < 4) and (Act <> 6) then Continue;
          A := Rect(0, 0, 16, 16);
          case C of
            0: A.Offset(W.Left, W.Top);
            1: A.Offset(W.Right - 16, W.Top);
            2: A.Offset(W.Left, W.Bottom - 16);
            3: A.Offset(W.Right - 16, W.Bottom - 16);
          else
            A.Offset(500, 300);
          end;
          Tip.ShowFor(Info, A, 'Segoe UI', Ppi);
          GetWindowRect(Tip.Handle, R);
          Check(Tip.Showing and (R.Left >= W.Left) and (R.Top >= W.Top) and (R.Right <= W.Right) and
            (R.Bottom <= W.Bottom), Format('cartao %d fora da tela (canto %d)', [Act, C]));
          Check((R.Top >= A.Bottom) or (R.Bottom <= A.Top), 'cartao em cima do icone');
          { 800x600 }
          Check((Ppi > 96) or ((R.Width <= 360) and (R.Height <= 240)),
            Format('cartao %d grande: %dx%d', [Act, R.Width, R.Height]));
        end;
      Tip.ShowFor(Info, A, 'Segoe UI', 96);
      if ASnap then SaveShot(Tip, Format('cartao_%s_%d', [ACode, Act]));
    end;
    { Outro programa pode vir para a frente durante o teste; so conta janela deste processo. }
    NowFg := GetForegroundWindow;
    Pid := 0;
    if NowFg <> 0 then GetWindowThreadProcessId(NowFg, @Pid);
    Check((NowFg = Fg) or (Pid <> GetCurrentProcessId), 'o cartao tomou o foco');
    Check(GetActiveWindow <> Tip.Handle, 'o cartao ficou ativo');
    Tip.HideTip;
    Check(not Tip.Showing, 'o cartao nao some');
  finally
    Tip.Free;
  end;
end;

procedure TestPopup(const ACode: string);
const
  KEYS: array[0..15] of string = ('Open file', 'MergeFiles.TalkToAI', 'MRU.Duplicate', 'MRU.Rename',
    'MRU.Compare', 'Session history', 'Split file into equal parts', 'Merge files', 'MRU.Analyze',
    'MRU.Pin', 'ExportDone.OpenFolder', 'ExportDone.CopyPath', 'MRU.FileProperties',
    'MRU.RemoveFromList', 'MRU.Trash', '-');
var
  Files: TStringList;
  X, Y, I: Integer;
  K: Word;
  S: string;

  procedure OpenMenu(AButton: TMouseButton; AIcon, ARow: Integer);
  begin
    Probe.Menu.Clear;
    Probe.Timer.OnTimer := Probe.MenuTick;
    Probe.Timer.Enabled := True;
    IconPoint(ARow, AIcon, X, Y);
    FormPopupMruList.lstItems.OnMouseUp(FormPopupMruList.lstItems, AButton, [], X, Y);
    Probe.Timer.Enabled := False;
  end;

  procedure Shortcut(AKey: Word; AShift: TShiftState; AWant: TMruFileAction);
  begin
    ShowList(602, Files);
    FormPopupMruList.lstItems.ItemIndex := 1;
    K := AKey;
    FormPopupMruList.lstItems.OnKeyDown(FormPopupMruList.lstItems, K, AShift);
    Check((Probe.Action = AWant) and (Probe.Path = Files[1]), Format('atalho %d', [AKey]));
    Pump(20);
  end;

begin
  Files := TStringList.Create;
  try
    Files.AddStrings([InDir('dados.csv'), InDir('dados-001.csv'), InDir('sumiu_daqui.txt')]);
    ShowList(602, Files);
    Pump(120);
    SaveShot(FormPopupMruList, 'lista_' + ACode);
    TestIconTip(ACode, MatchStr(ACode, ['pt-BR', 'de', 'ar', 'ja', 'th']));
    OpenMenu(mbLeft, 5, 0);
    Check(Probe.Menu.Count = 19, 'itens do menu: ' + IntToStr(Probe.Menu.Count));
    for S in KEYS do
      if S <> '-' then
      begin
        I := Probe.Menu.IndexOf(StringReplace(StripHotkey(TrText(S)), '&', '&&', [rfReplaceAll]));
        Check((I >= 0) and (Integer(Probe.Menu.Objects[I]) = 1), 'menu sem ' + S);
      end;
    for I := 0 to Probe.Menu.Count - 1 do
      Check(Pos('MRU.', Probe.Menu[I]) = 0, 'sem traducao ' + Probe.Menu[I]);
    Pump(30);
    Check(Assigned(FormPopupMruList) and FormPopupMruList.Visible, 'a lista fechou com o menu');
    { Botao direito em qualquer ponto da linha; arquivo que sumiu so' sai da lista. }
    OpenMenu(mbRight, 20, 2);
    I := Probe.Menu.IndexOf(StripHotkey(TrText('MRU.Duplicate')));
    Check((I >= 0) and (Integer(Probe.Menu.Objects[I]) = 0), 'duplicar arquivo que sumiu');
    I := Probe.Menu.IndexOf(StripHotkey(TrText('MRU.RemoveFromList')));
    Check((I >= 0) and (Integer(Probe.Menu.Objects[I]) = 1), 'remover arquivo que sumiu');
    IconPoint(0, 4, X, Y);
    FormPopupMruList.lstItems.OnMouseUp(FormPopupMruList.lstItems, mbLeft, [], X, Y);
    Check((Probe.Action = mfaAskAI) and (Probe.Path = Files[0]), 'icone da IA');
    Pump(20);
    Shortcut(VK_F2, [], mfaRename);
    Shortcut(Ord('D'), [ssCtrl], mfaDuplicate);
    ShowList(280, Files);
    SaveShot(FormPopupMruList, 'estreita_' + ACode);
    IconPoint(0, 3, X, Y);
    Probe.Menu.Clear;
    OpenMenu(mbLeft, 3, 0);
    Check(Probe.Menu.Count = 19, 'menu na lista estreita');
    FormPopupMruList.ClosePopup(False);
    Pump(20);
  finally
    Files.Free;
  end;
end;

{ ---------------------------------------------------------------------------- }

function FakeAI(const APrompt: WideString; out AAnswer: WideString; out AError: string): Boolean;
begin
  AtomicIncrement(AiCalls);
  AiPrompt := APrompt;
  AAnswer := AiAnswer;
  AError := AiError;
  Result := AiError = '';
end;

function Btn(F: TCustomForm; const AKey: string): TButton;
var
  I: Integer;
  S: string;
begin
  S := StringReplace(StripHotkey(TrText(AKey)), '...', '', []);
  for I := 0 to F.ComponentCount - 1 do
    if (F.Components[I] is TButton) and
       (StringReplace(TButton(F.Components[I]).Caption, '&&', '&', []) = S) then
      Exit(TButton(F.Components[I]));
  raise Exception.Create('sem o botao ' + AKey);
end;

function Log(F: TCustomForm): string;
var
  I: Integer;
begin
  for I := 0 to F.ComponentCount - 1 do
    if F.Components[I] is TMemo then
      Exit(TMemo(F.Components[I]).Text);
end;

procedure Send(F: TCustomForm; const AText: string);
var
  I: Integer;
begin
  for I := 0 to F.ComponentCount - 1 do
    if F.Components[I] is TEdit then
      TEdit(F.Components[I]).Text := AText;
  Btn(F, 'Send').Click;
  for I := 1 to 100 do
  begin
    Pump(5);
    if Btn(F, 'Send').Enabled then Break;
  end;
end;

procedure CheckChatLayout(F: TCustomForm; const AWhen: string);
var
  I, J: Integer;
  A, C: TControl;
  R: TRect;
  B: TBitmap;
  Memo: TMemo;
begin
  B := TBitmap.Create;
  try
    Memo := nil;
    for I := 0 to F.ComponentCount - 1 do
    begin
      if F.Components[I] is TMemo then Memo := TMemo(F.Components[I]);
      if not (F.Components[I] is TControl) then Continue;
      A := TControl(F.Components[I]);
      if not A.Visible or (A.Align <> alNone) then Continue;
      Check((A.Left >= 0) and (A.Top >= 0) and (A.BoundsRect.Right <= A.Parent.ClientWidth) and
        (A.BoundsRect.Bottom <= A.Parent.ClientHeight), AWhen + ': fora da area: ' + A.ClassName);
      if A is TButton then
      begin
        B.Canvas.Font.Assign(TButton(A).Font);
        Check(B.Canvas.TextWidth(StripHotkey(TButton(A).Caption)) + 8 <= A.Width,
          AWhen + ': cortado ' + TButton(A).Caption);
      end;
      for J := I + 1 to F.ComponentCount - 1 do
        if F.Components[J] is TControl then
        begin
          C := TControl(F.Components[J]);
          if C.Visible and (C.Align = alNone) and (C.Parent = A.Parent) then
            Check(not IntersectRect(R, A.BoundsRect, C.BoundsRect), AWhen + ': sobreposto');
        end;
    end;
    Check((Memo <> nil) and (Memo.Height >= FfPx(60)), Format('%s: conversa com %d px', [AWhen, Memo.Height]));
  finally
    B.Free;
  end;
end;

function Chat(const AStep: TStep; out ATopic: string; out APath: string): TMruFileAction;
begin
  Probe.Ops := '';
  Probe.Reload := False;
  Probe.FailWith := '';
  AiError := '';
  AiCalls := 0;
  Probe.Ran := False;
  Probe.Step := AStep;
  Probe.Timer.OnTimer := Probe.Tick;
  Probe.Timer.Enabled := True;
  APath := InDir('dados.csv');
  Result := ShowMruFileChat(Host, APath, Probe.Run, ATopic, FakeAI);
  Check(Probe.Ran, 'a janela nao abriu');
end;

procedure TestChat(const ACode: string; ASnap: Boolean);
var
  T, P: string;
  R: TMruFileAction;
begin
  { O pedido do exemplo: renomeia, responde, pergunta se abre. }
  R := Chat(procedure(F: TCustomForm)
    begin
      CheckChatLayout(F, 'inicio');
      Send(F, 'Eu quero renomear este arquivo para ''xxxxxx.txt''');
      Check(Probe.Ops = Format('%d:xxxxxx.txt;', [Ord(mfaRename)]), 'renomear: ' + Probe.Ops);
      Check(AiCalls = 0, 'usou a rede sem precisar');
      Check(ContainsText(Log(F), Format(TrText('MruChat.Renaming'), ['xxxxxx.txt'])), 'resposta');
      Check(ContainsText(Log(F), TrText('MRU.OpenNow')), 'pergunta de abrir');
      Check(Btn(F, 'Yes').Visible and Btn(F, 'Yes').Default, 'botao Sim');
      CheckChatLayout(F, 'pergunta');
      if ASnap then SaveShot(F, 'chat_' + ACode);
      F.SetBounds(0, 0, FfPx(360), FfPx(360));
      Pump(10);
      CheckChatLayout(F, 'pequena');
      if ASnap then SaveShot(F, 'chat_pequena_' + ACode);
      F.SetBounds(0, 0, 1100, 700);
      Pump(10);
      CheckChatLayout(F, 'grande');
      Send(F, StripHotkey(TrText('Yes')));
    end, T, P);
  Check((R = mfaOpen) and (P = InDir('xxxxxx.txt')), 'abrir com o nome novo');
end;

procedure TestChatFlow;
var
  T, P: string;
  R: TMruFileAction;
begin
  Where := 'conversa';
  R := Chat(procedure(F: TCustomForm)
    begin
      Btn(F, 'MRU.Rename').Click;
      Check(ContainsText(Log(F), TrText('MruChat.AskName')), 'pede o nome');
      Probe.FailWith := 'nome ruim';
      Send(F, 'a:b');
      Check(ContainsText(Log(F), 'nome ruim'), 'mostra o erro');
      Send(F, '"outro nome"');
      Check(EndsText(Format('%d:outro nome.csv;', [Ord(mfaRename)]), Probe.Ops), 'so'' o nome: ' + Probe.Ops);
      Btn(F, 'No').Click;
      Check(not Btn(F, 'Yes').Visible, 'Nao some com os botoes');
      Send(F, 'excluir');
      Check(Btn(F, 'Yes').Visible and not Btn(F, 'Yes').Default, 'Lixeira no Enter');
      Check(Pos(IntToStr(Ord(mfaTrash)) + ':', Probe.Ops) = 0, 'apagou sem perguntar');
      { Outro pedido no lugar do sim. }
      Send(F, 'duplicar');
      Check(EndsText(Format(';%d:;', [Ord(mfaDuplicate)]), Probe.Ops), 'duplicar: ' + Probe.Ops);
    end, T, P);
  Check(R = mfaNone, 'fechar nao faz nada');

  Chat(procedure(F: TCustomForm)
    begin
      AiAnswer := '{"action":"rename","new_name":"vendas.csv","reply":"ok"}';
      Send(F, 'pense em um nome melhor');
      Check((AiCalls = 1) and (Probe.Ops = ''), 'nome inventado sem o sim');
      Check(Pos(ExtractFileName(Dir), AiPrompt) = 0, 'a pasta foi para a IA');
      Btn(F, 'Yes').Click;
      Check(Probe.Ops = Format('%d:vendas.csv;', [Ord(mfaRename)]), 'sim: ' + Probe.Ops);
      AiAnswer := '{"action":"trash"}';
      Send(F, 'some com isso daqui');
      Check(Pos(IntToStr(Ord(mfaTrash)) + ':', Probe.Ops) = 0, 'IA apagou sem o sim');
      AiAnswer := 'lixo';
      Send(F, 'blablabla');
      Check(ContainsText(Log(F), TrText('MruChat.NotUnderstood')), 'resposta ruim');
      AiError := 'sem rede';
      Send(F, 'renomear para um nome bem melhor');
      Check(EndsText(TrText('MruChat.AskName'), Trim(Log(F))), 'sem rede pede o nome');
    end, T, P);

  R := Chat(procedure(F: TCustomForm)
    begin
      AiAnswer := '{"action":"analyze"}';
      Send(F, 'quantas linhas têm erro?');
    end, T, P);
  Check((R = mfaAnalyze) and (T = 'quantas linhas têm erro?'), 'pergunta para o agente');

  R := Chat(procedure(F: TCustomForm)
    begin
      Probe.Reload := True;
      Send(F, 'renomear para novo.txt');
    end, T, P);
  Check((R = mfaOpen) and (P = InDir('novo.txt')), 'arquivo aberto e'' lido de novo');

  { Fechar com a IA ainda pensando. }
  Chat(procedure(F: TCustomForm)
    begin
      Btn(F, 'Send');
      AiAnswer := '{"action":"open"}';
      Send(F, 'hmm');
    end, T, P);
end;

function TipShown: Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to FormPopupMruList.ComponentCount - 1 do
    if FormPopupMruList.Components[I] is TMruIconTip then
      Result := TMruIconTip(FormPopupMruList.Components[I]).Showing;
end;

procedure TestIconTipMouse;
var
  Files: TStringList;
  Old: TPoint;
  X, Y, I: Integer;

  procedure MoveTo(ARow, AIcon: Integer);
  var
    P: TPoint;
  begin
    IconPoint(ARow, AIcon, X, Y);
    P := FormPopupMruList.lstItems.ClientToScreen(Point(X, Y));
    SetCursorPos(P.X, P.Y);
  end;

begin
  Where := 'mouse';
  GetCursorPos(Old);
  Files := TStringList.Create;
  try
    Files.AddStrings([InDir('a.csv'), InDir('b.csv'), InDir('c.csv')]);
    Application.ShowHint := False;
    ShowList(602, Files);
    Pump(900);
    for I := 0 to 5 do
    begin
      MoveTo(2, 9);
      Pump(900);
      MoveTo(0, I);
      Pump(1700);
      Check(not TipShown, Format('cartao %d cedo demais', [I]));
      Pump(700);
      Check(TipShown, Format('cartao %d nao abriu', [I]));
      Check(Assigned(FormPopupMruList) and FormPopupMruList.Visible, 'a lista fechou');
    end;
    MoveTo(1, 5);
    Pump(80);
    Check(not TipShown, 'o cartao ficou no icone anterior');
    Pump(700);
    Check(TipShown, 'o vizinho abre logo');
    FormPopupMruList.lstItems.OnMouseDown(FormPopupMruList.lstItems, mbLeft, [], X, Y);
    Check(not TipShown, 'o clique nao fechou o cartao');
    Pump(2500);
    Check(not TipShown, 'voltou depois do clique');
    MoveTo(0, 1);
    Pump(2500);
    Check(TipShown, 'de novo');
    MoveTo(0, 12);
    Pump(200);
    Check(not TipShown, 'saiu do icone');
    { Dicas ligadas, e todas desligadas no menu. }
    Application.ShowHint := True;
    MoveTo(0, 2);
    Pump(2600);
    Check(not TipShown, 'cartao com as dicas ligadas');
    Application.ShowHint := False;
    MruIconTipsAllowed := False;
    MoveTo(0, 3);
    Pump(2600);
    Check(not TipShown, 'cartao com as dicas desativadas no menu');
    MruIconTipsAllowed := True;
    MoveTo(1, 0);
    Pump(2500);
    Check(TipShown, 'antes de fechar');
    FormPopupMruList.ClosePopup(False);
    Check(not TipShown, 'sobrou depois de fechar a lista');
  finally
    Files.Free;
    SetCursorPos(Old.X, Old.Y);
  end;
end;

var
  Lang: TAppLanguage;
  Code: string;
  Snap: Boolean;
begin
  Application.Initialize;
  SetConsoleOutputCP(CP_UTF8);
  SetTextCodePage(Output, CP_UTF8);
  if SameText(ParamStr(1), 'shots') then ShotDir := ParamStr(2);
  Dir := TPath.Combine(TPath.GetTempPath, 'ff_mru_' + IntToStr(GetCurrentProcessId));
  ForceDirectories(Dir);
  Application.CreateForm(TForm, Host);
  Host.SetBounds(20, 20, 700, 500);
  Host.Show;
  Probe := TProbe.Create;
  Probe.Menu := TStringList.Create;
  Probe.Timer := TTimer.Create(nil);
  Probe.Timer.Enabled := False;
  Probe.Timer.Interval := 20;
  try
    if SameText(ParamStr(1), 'mouse') then
    begin
      TestIconTipMouse;
      Writeln(Format('mouse: %d verificacoes, %d falhas', [Checks, Fails]));
      ExitCode := Ord(Fails > 0);
      Exit;
    end;
    TestNames;
    TestCopyTrash;
    TestHistory;
    TestAI;
    TestRequests;
    SetCurrentLanguage(Low(TAppLanguage));
    TestChatFlow;
    for Lang := Low(TAppLanguage) to High(TAppLanguage) do
    begin
      Code := AppLanguageCode(Lang);
      Where := Code;
      SetCurrentLanguage(Lang);
      BidiSetManual(IsRtlLanguage(Lang));
      Snap := MatchStr(Code, ['pt-BR', 'de', 'ar', 'ja', 'ru']);
      TestPopup(Code);
      TestChat(Code, Snap);
    end;
  except
    on E: Exception do
      Check(False, E.ClassName + ': ' + E.Message);
  end;
  TDirectory.Delete(Dir, True);
  Writeln(Format('MruFileTest: %d verificacoes, %d falhas', [Checks, Fails]));
  if Fails > 0 then ExitCode := 1;
end.
