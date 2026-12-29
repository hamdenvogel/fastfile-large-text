program OpenFileFlowTest;

{ Escolha de arquivo: pergunta com "sempre abrir", lista de recentes (fixar, caminho digitado,
  Enter, tamanho, arquivo que sumiu) e a opcao em Preferencias, nos 30 idiomas.
  "OpenFileFlowTest shots <pasta>" grava fotos em alguns idiomas. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, System.IOUtils,
  System.Math, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics,
  Vcl.Imaging.pngimage, Vcl.Menus,
  uI18n, uBidiLayout, uFastFileMsgDlg, uUserPrefs, uPrefsDialog, uMruFind, UnitPopupMruList;

function PrintWindow(Wnd: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external user32;

type
  TLbHack = class(TListBox);

  TProbe = class
    Timer: TTimer;
    Shot: string;
    Seen: Boolean;
    Answer: TModalResult;
    Picked, Removed, Folder: string;
    Pins: TStringList;
    procedure DialogTick(Sender: TObject);
    procedure PrefsTick(Sender: TObject);
    procedure Pick(Sender: TObject; const AValue: string; AIndex: Integer);
    procedure Props(Sender: TObject; const APath: string);
    procedure Remove(Sender: TObject; const APath: string);
    procedure OpenFolder(Sender: TObject; const APath: string);
    procedure Pin(Sender: TObject; const APath: string);
    procedure Browse(Sender: TObject);
  end;

var
  Checks, Fails: Integer;
  Where, ShotDir, Dir: string;
  Probe: TProbe;
  Host: TForm;

procedure Check(AOk: Boolean; const AWhat: string);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  if Fails <= 60 then Writeln('FALHA: ', Where, ': ', AWhat);
end;

procedure Pump(AMs: Cardinal);
var
  T: Cardinal;
begin
  T := GetTickCount;
  repeat
    Application.ProcessMessages;
    Sleep(5);
  until GetTickCount - T >= AMs;
end;

procedure SaveShot(F: TCustomForm; const AName: string);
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

{ Nothing outside the parent, no overlap, text of buttons and check boxes not cut. }
procedure CheckRow(P: TWinControl);
var
  I, J: Integer;
  A: TControl;
  R: TRect;
  B: TBitmap;
begin
  B := TBitmap.Create;
  try
    for I := 0 to P.ControlCount - 1 do
    begin
      A := P.Controls[I];
      if not A.Visible or not ((A is TButton) or (A is TCheckBox)) then Continue;
      Check((A.Left >= 0) and (A.Top >= 0) and (A.BoundsRect.Right <= P.ClientWidth) and
        (A.BoundsRect.Bottom <= P.ClientHeight), 'fora da area: ' + A.ClassName);
      for J := I + 1 to P.ControlCount - 1 do
        if P.Controls[J].Visible and (P.Controls[J].Align = alNone) then
          Check(not IntersectRect(R, A.BoundsRect, P.Controls[J].BoundsRect), 'sobreposto');
      if A is TButton then
      begin
        B.Canvas.Font.Assign(TButton(A).Font);
        Check(B.Canvas.TextWidth(StripHotkey(TButton(A).Caption)) + 8 <= A.Width, 'botao cortado');
      end
      else
      begin
        B.Canvas.Font.Assign(TCheckBox(A).Font);
        Check(B.Canvas.TextWidth(TCheckBox(A).Caption) + 20 <= A.Width,
          'opcao cortada: ' + TCheckBox(A).Caption);
        Check(TCheckBox(A).Caption <> '', 'opcao sem texto');
      end;
    end;
  finally
    B.Free;
  end;
end;

function FindForm(const AClass: string): TCustomForm;
var
  I: Integer;
begin
  for I := 0 to Screen.CustomFormCount - 1 do
    if SameText(Screen.CustomForms[I].ClassName, AClass) and Screen.CustomForms[I].Visible then
      Exit(Screen.CustomForms[I]);
  Result := nil;
end;

procedure TProbe.DialogTick(Sender: TObject);
var
  F: TCustomForm;
  I: Integer;
  Chk: TCheckBox;
begin
  F := FindForm('TFfMsgForm');
  if F = nil then Exit;
  Timer.Enabled := False;
  Seen := True;
  Chk := nil;
  for I := 0 to F.ComponentCount - 1 do
    if F.Components[I] is TCheckBox then
      Chk := TCheckBox(F.Components[I]);
  Check(Chk <> nil, 'pergunta sem a opcao');
  if Chk <> nil then
  begin
    CheckRow(Chk.Parent);
    Check(F.ActiveControl is TButton, 'foco fora do botao padrao');
    Chk.Checked := True;
  end;
  if Shot <> '' then SaveShot(F, Shot);
  F.ModalResult := Answer;
end;

procedure TProbe.PrefsTick(Sender: TObject);
var
  F: TCustomForm;
  I: Integer;
  G: TWinControl;
begin
  F := FindForm('TfrmUserPrefs');
  if F = nil then Exit;
  Timer.Enabled := False;
  Seen := True;
  G := nil;
  for I := 0 to F.ComponentCount - 1 do
    if (F.Components[I] is TCheckBox) and
       (TCheckBox(F.Components[I]).Caption = TrText('Prefs.AskBeforeOpen')) then
      G := TCheckBox(F.Components[I]).Parent;
  Check(G <> nil, 'Preferencias sem a opcao');
  if G <> nil then
  begin
    CheckRow(G);
    if (Shot <> '') and (G.Parent is TScrollBox) then
    begin
      TScrollBox(G.Parent).VertScrollBar.Position := G.Top;
      SaveShot(F, Shot);
    end;
  end;
  F.ModalResult := mrCancel;
end;

procedure TProbe.Pick(Sender: TObject; const AValue: string; AIndex: Integer);
begin
  Picked := AValue;
end;

procedure TProbe.Props(Sender: TObject; const APath: string);
begin
end;

procedure TProbe.Remove(Sender: TObject; const APath: string);
begin
  Removed := APath;
end;

procedure TProbe.OpenFolder(Sender: TObject; const APath: string);
begin
  Folder := APath;
end;

procedure TProbe.Pin(Sender: TObject; const APath: string);
var
  I: Integer;
begin
  I := Pins.IndexOf(APath);
  if I >= 0 then Pins.Delete(I) else Pins.Add(APath);
end;

procedure TProbe.Browse(Sender: TObject);
begin
end;

procedure ShowList(AFiles, AOpened: TStrings; AWidth: Integer);
begin
  Probe.Picked := '';
  Probe.Folder := '';
  Probe.Removed := '';
  ShowMruListPopup(Host, 'Recent files', '...', AFiles, AWidth, Point(60, 60), Probe.Pick, '',
    Probe.Props, Probe.Remove, nil, nil, 0, AOpened, nil, Probe.Browse, Probe.OpenFolder,
    Probe.Pin, Probe.Pins);
  Pump(60);
end;

{ Position of the Nth icon counted from the outer edge of the row. }
procedure ClickIcon(ARow, AIcon: Integer);
var
  L: TListBox;
  R: TRect;
  X: Integer;
begin
  L := FormPopupMruList.lstItems;
  R := L.ItemRect(ARow);
  X := 3 + 8 + AIcon * 20 + 8;
  if not BidiIsRtl then X := R.Right - X;
  L.OnMouseUp(L, mbLeft, [], X, (R.Top + R.Bottom) div 2);
  Pump(20);
end;

procedure TestList(const ALang: string; AFull: Boolean);
var
  Files, Opened: TStringList;
  A, B, C, Gone, New: string;
  L: TListBox;
  K: Word;
begin
  A := TPath.Combine(Dir, 'alfa.txt');
  B := TPath.Combine(Dir, 'beta.csv');
  C := TPath.Combine(Dir, 'um_nome_de_arquivo_bem_comprido_para_caber_na_linha_da_lista.log');
  New := TPath.Combine(Dir, 'fora_da_lista.txt');
  Gone := TPath.Combine(Dir, 'sumiu.txt');
  Files := TStringList.Create;
  Opened := TStringList.Create;
  try
    Files.AddStrings([A, B, C, Gone]);
    Opened.AddStrings(['2026-12-29  08:47', '2026-12-28  10:00', '2026-12-27  11:00', '2026-12-01  09:00']);
    Probe.Pins.Clear;
    ShowList(Files, Opened, 602);
    L := FormPopupMruList.lstItems;
    Check(L.Items.Count = 4, 'linhas na lista');
    ClickIcon(1, 3);
    Check(Probe.Pins.IndexOf(B) = 0, 'fixar nao chamou o programa');
    Check(L.Items[0] = B, 'fixado fora do topo');
    ClickIcon(1, 2);
    Check(Probe.Folder = A, 'abrir pasta');
    SaveShot(FormPopupMruList, 'lista_' + ALang);
    if AFull then
    begin
      ClickIcon(0, 3);
      Check((Probe.Pins.Count = 0) and (L.Items[0] = B), 'desafixar');
      { Icons do not open the file. }
      Check(Probe.Picked = '', 'icone abriu o arquivo');
      { Enter on a search opens the first match. }
      FormPopupMruList.edtSearch.Text := 'comprido';
      Check((L.Items.Count = 1) and (L.ItemIndex = 0), 'busca sem a primeira linha selecionada');
      K := VK_RETURN;
      FormPopupMruList.edtSearch.OnKeyDown(nil, K, []);
      Check(Probe.Picked = C, 'Enter na busca');
      { Path that is not in the list, with the quotes of "Copy as path". }
      ShowList(Files, Opened, 602);
      L := FormPopupMruList.lstItems;
      FormPopupMruList.edtSearch.Text := '"' + New + '"';
      Check((L.Items.Count = 1) and (L.Items[0] = New), 'caminho digitado');
      Pump(30);
      SaveShot(FormPopupMruList, 'digitado_' + ALang);
      K := VK_RETURN;
      FormPopupMruList.edtSearch.OnKeyDown(nil, K, []);
      Check(Probe.Picked = New, 'Enter no caminho digitado');
      ShowList(Files, Opened, 602);
      L := FormPopupMruList.lstItems;
      FormPopupMruList.edtSearch.Text := A;
      Check((L.Items.Count = 1) and (L.Items[0] = A), 'caminho que ja esta na lista');
      FormPopupMruList.edtSearch.Text := 'nada disso existe';
      K := VK_RETURN;
      FormPopupMruList.edtSearch.OnKeyDown(nil, K, []);
      Check(Probe.Picked = '', 'Enter sem resultado');
      FormPopupMruList.edtSearch.Text := '';
      ClickIcon(0, 0);
      Check(Probe.Removed = A, 'remover');
      { Closing while the thread still runs. }
      FormPopupMruList.ClosePopup(False);
      ShowList(Files, Opened, 602);
      FormPopupMruList.ClosePopup(False);
      { Narrow window: the folder icon gives its room to the name. }
      ShowList(Files, Opened, 280);
      ClickIcon(0, 2);
      Check((Probe.Folder = '') and (Probe.Pins.Count = 1), 'lista estreita');
      SaveShot(FormPopupMruList, 'estreita_' + ALang);
    end;
    if Assigned(FormPopupMruList) then
      FormPopupMruList.ClosePopup(False);
  finally
    Opened.Free;
    Files.Free;
  end;
end;

procedure TestLanguage(ALang: TAppLanguage);
var
  Code: string;
  Always, ShowNow, Snap: Boolean;
  V: TUserPrefValues;
begin
  Code := AppLanguageCode(ALang);
  Where := Code;
  SetCurrentLanguage(ALang);
  BidiSetManual(IsRtlLanguage(ALang));
  Snap := (ShotDir <> '') and ((Code = 'pt-BR') or (Code = 'de') or (Code = 'ar') or (Code = 'ja'));

  Probe.Shot := '';
  if Snap then Probe.Shot := 'pergunta_' + Code;
  Probe.Seen := False;
  Probe.Answer := mrYes;
  Probe.Timer.OnTimer := Probe.DialogTick;
  Probe.Timer.Enabled := True;
  Always := False;
  Check(FastFileMsgYesNoCheck(Format(TrText('Open.AskReadAfterBrowse'),
    [#13#10 + 'PUB_MZ_BBA2_M032DATI_D200110_SI_NT0412954053 (50,00 GB)' + #13#10 + 'C:\Hamden\Files']),
    TrText('Open file'), TrText('Open.AlwaysOpen'), Always), 'Sim');
  Check(Probe.Seen and Always, 'opcao marcada nao voltou');

  if Snap then Probe.Shot := 'prefs_' + Code;
  Probe.Seen := False;
  Probe.Timer.OnTimer := Probe.PrefsTick;
  Probe.Timer.Enabled := True;
  TfrmUserPrefs.Execute(ShowNow);
  Check(Probe.Seen, 'Preferencias nao abriram');

  TestList(Code, Snap or (Code = 'en') or IsRtlLanguage(ALang));
  if ALang = Low(TAppLanguage) then
  begin
    V := GetUserPrefValues;
    Check(V.AskBeforeOpen, 'padrao deve perguntar');
    V.AskBeforeOpen := False;
    SetUserPrefValues(V);
    SaveUserPrefs(TPath.Combine(Dir, 'p.ini'));
    ResetUserPrefsToDefaults;
    Check(PrefAskBeforeOpen, 'restaurar padrao');
    LoadUserPrefs(TPath.Combine(Dir, 'p.ini'));
    Check(not PrefAskBeforeOpen, 'preferencia nao foi gravada');
    ResetUserPrefsToDefaults;
  end;
end;

var
  Lang: TAppLanguage;
  N: string;
begin
  Application.Initialize;
  if SameText(ParamStr(1), 'shots') then ShotDir := ParamStr(2);
  Dir := TPath.Combine(TPath.GetTempPath, 'ff_open_' + IntToStr(GetCurrentProcessId));
  ForceDirectories(Dir);
  for N in ['alfa.txt', 'beta.csv', 'fora_da_lista.txt',
    'um_nome_de_arquivo_bem_comprido_para_caber_na_linha_da_lista.log'] do
    TFile.WriteAllText(TPath.Combine(Dir, N), StringOfChar('x', 5000));
  Application.CreateForm(TForm, Host);
  Host.SetBounds(20, 20, 700, 500);
  Host.Show;
  Probe := TProbe.Create;
  Probe.Pins := TStringList.Create;
  Probe.Timer := TTimer.Create(nil);
  Probe.Timer.Enabled := False;
  Probe.Timer.Interval := 30;
  try
    for Lang := Low(TAppLanguage) to High(TAppLanguage) do
      TestLanguage(Lang);
  except
    on E: Exception do
      Check(False, E.ClassName + ': ' + E.Message);
  end;
  TDirectory.Delete(Dir, True);
  Writeln(Format('OpenFileFlowTest: %d verificacoes, %d falhas', [Checks, Fails]));
  if Fails > 0 then ExitCode := 1;
end.
