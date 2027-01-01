program HintCardTest;

{ Cartao das dicas (uHintCard): o que vira titulo, texto e atalho, quando nao abre, tamanho nos
  30 idiomas; e as preferencias de exibicao (uUserPrefs).
  "shots <pasta>" grava o cartao de cada idioma. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.IniFiles, System.IOUtils,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Graphics, Vcl.Imaging.pngimage,
  uI18n, uBidiLayout, uUserPrefs, uMruIconTip, uHintCard;

const
  KEYS: array[0..25] of string = ('Prefs.ShowLineHints', 'Prefs.ShowControlHints', 'Prefs.WordWrap',
    'Prefs.ShowAssistant', 'Tip.RecentFiles', 'Tip.Read', 'Tip.EqualParts', 'Tip.MergeFiles',
    'Tip.SplitFiles', 'Tip.MergeLines', 'Tip.SessionHistory', 'Tip.AIAgent', 'Tip.AIDiagnosis',
    'Tip.Pattern', 'Tip.ExtractParts', 'Tip.FindFiles', 'Tip.Skin', 'Tip.Scale', 'Tip.CloseApp',
    'Tip.LabGenerate', 'Tip.LabValidate', 'Tip.LabFix', 'Tip.LabSave', 'Tip.LabExport',
    'Tip.LabIndent', 'Tip.LoadLine');

function PrintWindow(H: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external 'user32.dll';

var
  Checks, Fails: Integer;
  ShotDir: string;

procedure Check(AOk: Boolean; const AName: string);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

procedure Split(const ACap, AHint: string; AFits, AOpen: Boolean; const ATitle, ABody, AKey: string);
var
  T: THintCardText;
  Ok: Boolean;
begin
  Ok := SplitHintText(ACap, AHint, AFits, T);
  Check(Ok = AOpen, 'abre: ' + ACap + '|' + AHint);
  if Ok and AOpen then
    Check((T.Title = ATitle) and (T.Body = ABody) and (T.Shortcut = AKey),
      Format('%s|%s -> [%s] [%s] [%s]', [ACap, AHint, T.Title, T.Body, T.Shortcut]));
end;

procedure TestSplit;
begin
  Split('&Read'#13#10'Ctrl+1', 'Opens the tab. (Ctrl+1)', True, True, 'Read', 'Opens the tab.', 'Ctrl+1');
  Split('Save...', 'Save', True, False, '', '', '');
  Split('Save...', 'Save', False, True, 'Save', '', '');
  Split('Find'#13#10'Ctrl+F', 'Shortcut: Ctrl+F', True, False, '', '', '');
  Split('Find', 'Find (Ctrl+F)', True, True, 'Find', '', 'Ctrl+F');
  Split('', 'Find text (F3)', True, True, 'Find text', '', 'F3');
  Split('', 'Refresh'#13#10'Reads the file again.', True, True, 'Refresh', 'Reads the file again.', '');
  Split('', 'C:\data\log.txt', True, True, 'log.txt', 'C:\data\log.txt', '');
  { Um parentese que nao e atalho continua no texto. }
  Split('Word wrap', 'Breaks long lines (no change to the file)', True, True,
    'Word wrap', 'Breaks long lines (no change to the file)', '');
  { Parenteses largos do japones e do chines. }
  Split('', #$691C#$7D22#$FF08'Ctrl+F'#$FF09, True, True, #$691C#$7D22, '', 'Ctrl+F');
  Split('Word Wrap (ON)', 'Word wrap (Ctrl+W)', True, True, 'Word Wrap (ON)', '', 'Ctrl+W');
  Split('', 'Zoom in (Ctrl+Plus)'#13#10'Zoom out (Ctrl+Minus)', True, True, 'Zoom in (Ctrl+Plus)', 'Zoom out (Ctrl+Minus)', '');
  Split('', '', True, False, '', '', '');
end;

procedure TestPrefs;
var
  Path: string;
  P: TUserPrefValues;
  Ini: TIniFile;
begin
  Path := TPath.Combine(TPath.GetTempPath, 'ff_hint_' + IntToStr(GetCurrentProcessId) + '.ini');
  LoadUserPrefs(Path);
  Check(PrefShowControlHints and PrefShowAssistant and not PrefShowLineHints and not PrefWordWrap, 'padroes');
  SetPrefWordWrap(Path, True);
  LoadUserPrefs(Path);
  Check(PrefWordWrap, 'quebra de linha gravada na hora');
  P := GetUserPrefValues;
  P.ShowLineHints := True;
  P.ShowControlHints := False;
  P.ShowAssistant := False;
  P.WordWrap := False;
  SetUserPrefValues(P);
  SaveUserPrefs(Path);
  LoadUserPrefs(Path);
  Check(PrefShowLineHints and not PrefShowControlHints and not PrefShowAssistant and not PrefWordWrap, 'gravadas');
  DeleteFile(Path);
  { Arquivo de uma versao antiga. }
  Ini := TIniFile.Create(Path);
  try
    Ini.WriteInteger('FastFile', 'AssistantShowOnStartup', 0);
    Ini.WriteBool('UIPrefs', 'ShowLineHoverHints', True);
  finally
    Ini.Free;
  end;
  LoadUserPrefs(Path);
  Check(PrefShowLineHints and not PrefShowAssistant and PrefShowControlHints, 'ini antigo');
  DeleteFile(Path);
end;

procedure Shot(ATip: TMruIconTip; const AName: string);
var
  B: TBitmap;
  P: TPngImage;
begin
  if ShotDir = '' then Exit;
  B := TBitmap.Create;
  P := TPngImage.Create;
  try
    RedrawWindow(ATip.Handle, nil, 0, RDW_INVALIDATE or RDW_UPDATENOW);
    B.SetSize(ATip.Width, ATip.Height);
    B.Canvas.Lock;
    PrintWindow(ATip.Handle, B.Canvas.Handle, 0);
    B.Canvas.Unlock;
    P.Assign(B);
    P.SaveToFile(TPath.Combine(ShotDir, AName + '.png'));
  finally
    P.Free;
    B.Free;
  end;
end;

procedure TestCards;
var
  Lang: TAppLanguage;
  K, Code, En: string;
  Tip: TMruIconTip;
  Info: TMruIconTipInfo;
  T: THintCardText;
  Area, R: TRect;
  Ppi: Integer;
begin
  Tip := TMruIconTip.Create(nil);
  try
    Area := Screen.PrimaryMonitor.WorkareaRect;
    for Lang := Low(TAppLanguage) to High(TAppLanguage) do
    begin
      Code := AppLanguageCode(Lang);
      for K in KEYS do
      begin
        SetCurrentLanguage(alEnglish);
        En := TrText(K);
        SetCurrentLanguage(Lang);
        Check((TrText(K) <> K) and ((Lang = alEnglish) or (TrText(K) <> En)), Code + ' sem texto: ' + K);
        Check(Pos('?', TrText(K)) = 0, Code + ' codificacao: ' + K);
      end;
      BidiSetManual(IsRtlLanguage(Lang));
      Check(SplitHintText(TrText('Merge lines'), TrText('Tip.MergeLines') + ' (Ctrl+Shift+M)', True, T) and
        (T.Shortcut = 'Ctrl+Shift+M') and (T.Body = TrText('Tip.MergeLines')), Code + ' dica');
      Info := Default(TMruIconTipInfo);
      Info.Title := T.Title;
      Info.Body := T.Body;
      Info.Subject := T.Shortcut;
      Info.Glyph := 'i';
      Info.GlyphFont := 'Georgia';
      Info.GlyphColor := clBlue;
      for Ppi in [96, 144, 192] do
      begin
        { No canto de baixo, o cartao tem de voltar para dentro da tela. }
        Tip.ShowFor(Info, Rect(Area.Right - 20, Area.Bottom - 20, Area.Right, Area.Bottom), HintCardFont, Ppi);
        R := Tip.BoundsRect;
        Check((R.Left >= Area.Left) and (R.Top >= Area.Top) and (R.Right <= Area.Right) and
          (R.Bottom <= Area.Bottom), Code + ' fora da tela');
        Check((R.Width <= MulDiv(400, Ppi, 96)) and (R.Height <= MulDiv(220, Ppi, 96)),
          Format('%s tamanho %dx%d', [Code, R.Width, R.Height]));
        if Ppi = 96 then
        begin
          Application.ProcessMessages;
          Shot(Tip, Code);
        end;
      end;
      Tip.HideTip;
    end;
  finally
    Tip.Free;
  end;
end;

{ A janela de dica da VCL, por dentro de Application.OnShowHint. }
procedure TestControl;
var
  F: TForm;
  B: TButton;
  S: string;
  Can: Boolean;
  HI: Vcl.Controls.THintInfo;
begin
  SetCurrentLanguage(alEnglish);
  BidiSetManual(False);
  F := TForm.CreateNew(nil);
  try
    B := TButton.Create(F);
    B.Parent := F;
    B.SetBounds(10, 10, 120, 25);
    B.Caption := 'Export';
    F.Show;
    FillChar(HI, SizeOf(HI), 0);
    HI.HintControl := B;
    Can := True;
    S := 'Saves the code.';
    ShowHintAsCard(S, Can, HI);
    Check(Can and (HI.HintWindowClass = THintCard) and (HI.HintData <> nil), 'botao com dica');
    Can := True;
    S := 'Export';
    ShowHintAsCard(S, Can, HI);
    Check(not Can, 'dica igual ao botao');
    Can := True;
    S := '';
    ShowHintAsCard(S, Can, HI);
    Check(not Can, 'sem dica');
  finally
    F.Free;
  end;
end;

begin
  Application.Initialize;
  SetConsoleOutputCP(CP_UTF8);
  SetTextCodePage(Output, CP_UTF8);
  if SameText(ParamStr(1), 'shots') then ShotDir := ParamStr(2);
  try
    SetCurrentLanguage(alEnglish);
    TestSplit;
    TestPrefs;
    TestCards;
    TestControl;
  except
    on E: Exception do Check(False, E.ClassName + ': ' + E.Message);
  end;
  Writeln(Format('HintCardTest: %d verificacoes, %d falhas', [Checks, Fails]));
  if Fails > 0 then ExitCode := 1;
end.
