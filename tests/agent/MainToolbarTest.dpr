program MainToolbarTest;

{ Barra principal: ordem, botoes ocultos, arraste, menus e gravacao (uToolbarOrder,
  uMainToolbar), sem o programa principal. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types,
  Vcl.Forms, Vcl.Controls, Vcl.Menus, sPanel, sSpeedButton, acPageScroller,
  uI18n, uBidiLayout, uToolbarOrder, uMainToolbar;

const
  SIDE = 80;

type
  THost = class
    Clicks, Layouts: Integer;
    procedure DoClick(Sender: TObject);
    procedure Layout(Sender: TObject);
  end;

var
  Checks, Fails: Integer;
  F: TForm;
  Scr: TsPageScroller;
  Pnl: TsPanel;
  TB: TMainToolbar;
  Host: THost;
  Ini: string;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

procedure THost.DoClick(Sender: TObject);
begin
  Inc(Clicks);
end;

procedure THost.Layout(Sender: TObject);
var
  I, X: Integer;
begin
  Inc(Layouts);
  TB.ApplyVisibility;
  for I := 0 to TB.Order.VisibleCount - 1 do
  begin
    X := I * SIDE;
    if BidiIsRtl then X := Pnl.Width - X - SIDE;
    TB.ButtonOf(TB.Order.VisibleId(I)).SetBounds(X, 0, SIDE, SIDE);
  end;
end;

function Visible: string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to TB.Order.VisibleCount - 1 do
    Result := Result + TB.Order.VisibleId(I) + ' ';
end;

procedure TestOrder;
var
  O: TToolbarOrder;
begin
  O := TToolbarOrder.Create(['a', 'b', 'c', 'd']);
  try
    Check('default', O.IsDefault and (O.OrderText = '') and (O.HiddenText = ''));
    Check('same place before', not O.MoveTo('b', 1));
    Check('same place after', not O.MoveTo('b', 2));
    Check('out of range', not O.MoveTo('b', 5) and not O.MoveTo('b', -1) and not O.MoveTo('x', 0));
    Check('to end', O.MoveTo('a', 4) and (O.OrderText = 'b;c;d;a'));
    Check('to start', O.MoveTo('a', 0) and O.IsDefault);
    Check('forward', O.MoveTo('a', 2) and (O.OrderText = 'b;a;c;d'));
    { oculto entre dois visiveis }
    O.Reset;
    Check('hide', O.SetHidden('b', True) and not O.SetHidden('b', True) and (O.VisibleCount = 3));
    Check('index skips hidden', (O.VisibleIndexOf('c') = 1) and (O.VisibleIndexOf('b') = -1));
    Check('move over hidden', O.MoveTo('a', 2) and (O.VisibleId(0) = 'c') and (O.VisibleId(1) = 'a'));
    Check('hidden cannot move', not O.MoveTo('b', 0));
    Check('last stays', O.SetHidden('a', True) and O.SetHidden('c', True) and
      not O.SetHidden('d', True) and (O.VisibleCount = 1));
    { leitura }
    O.Load('d;b;a;c', 'b');
    Check('load', (O.OrderText = 'd;b;a;c') and (O.HiddenText = 'b'));
    O.Load('D; zzz;b;;b;a;c', 'zzz;c;c');
    Check('load dirty', (O.OrderText = 'd;b;a;c') and (O.HiddenText = 'c'));
    O.Load('d;b;a', '');
    Check('new button next to its neighbour', O.OrderText = 'd;b;c;a');
    O.Load('c;b', '');
    Check('new first button', (O.Count = 4) and (O[0] = 'a'));
    O.Load('', 'a;b;c;d');
    Check('all hidden is refused', O.VisibleCount = 4);
  finally
    O.Free;
  end;
end;

procedure Down(B: TsSpeedButton);
begin
  B.Perform(WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(40, 40));
end;

{ Arrasta com as mesmas mensagens do mouse; ADrop False = Esc. }
procedure Drag(const AId: string; ATargetX: Integer; ADrop: Boolean = True);
var
  B: TsSpeedButton;
  P: TPoint;
  L: LPARAM;
  H: HWND;
begin
  B := TB.ButtonOf(AId);
  Down(B);
  B.Perform(WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(43, 40));
  Check(AId + ': small move does not drag', not B.Dragging);
  B.Perform(WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(75, 40));
  Check(AId + ': drag started', B.Dragging);
  if not B.Dragging then Exit;
  H := GetCapture;
  P := Pnl.ClientToScreen(Point(ATargetX, 40));
  Winapi.Windows.ScreenToClient(H, P);
  L := MakeLParam(Word(P.X), Word(P.Y));
  SendMessage(H, WM_MOUSEMOVE, MK_LBUTTON, L);
  if ADrop then
    SendMessage(H, WM_LBUTTONUP, 0, L)
  else
    SendMessage(H, CN_KEYDOWN, VK_ESCAPE, 0);
  Check(AId + ': drag ended', not B.Dragging);
end;

procedure TestDrag;
var
  B: TsSpeedButton;
  S: string;
begin
  TB.RestoreDefaults;
  Host.Clicks := 0;
  B := TB.ButtonOf('read');
  Down(B);
  B.Perform(WM_LBUTTONUP, 0, MakeLParam(40, 40));
  Check('plain click', Host.Clicks = 1);
  Drag('recent', 3 * SIDE + 10);
  Check('dropped before equalparts', Copy(Visible, 1, 34) = 'read mergefiles recent equalparts ');
  Check('drag is not a click', Host.Clicks = 1);
  Check('click handler kept', Assigned(TB.ButtonOf('recent').OnClick));
  S := Visible;
  Drag('hub', 10, False);
  Check('Esc cancels', Visible = S);
  Drag('hub', 12 * SIDE + 20);
  Check('dropped on itself', Visible = S);
  Drag('read', Pnl.Width - 5);
  Check('dropped after the last', TB.Order.VisibleId(14) = 'read');
  Check('no click in any drag', Host.Clicks = 1);
  SetCurrentLanguage(alArabic);
  TB.RestoreDefaults;
  Drag('recent', Pnl.Width - (3 * SIDE + 10));
  Check('RTL drop', Copy(Visible, 1, 34) = 'read mergefiles recent equalparts ');
  SetCurrentLanguage(alPortuguese);
  TB.RestoreDefaults;
end;

function FindItem(AParent: TMenuItem; const ACaption: string): TMenuItem;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to AParent.Count - 1 do
    if AParent.Items[I].Caption = ACaption then Exit(AParent.Items[I]);
end;

procedure TestMenus;
var
  L: TAppLanguage;
  M, It: TMenuItem;
  Ok: Boolean;
  I: Integer;
begin
  TB.RestoreDefaults;
  for L := Low(TAppLanguage) to High(TAppLanguage) do
  begin
    SetCurrentLanguage(L);
    TB.BuildContextMenu('read');
    Ok := FindItem(TB.ContextMenu.Items, Format(TrText('MainTb.Hide'), ['read'])) <> nil;
    for I := 0 to TB.ContextMenu.Items.Count - 1 do
      Ok := Ok and (Pos('MainTb.', TB.ContextMenu.Items[I].Caption) = 0);
    Ok := Ok and (Pos('MainTb.', TrText('MainTb.Help') + TrText('MainTb.RestoreAsk') +
      TrText('MainTb.Menu')) = 0);
    Check('menu texts, language ' + IntToStr(Ord(L)), Ok);
    FindItem(TB.ContextMenu.Items, TrText('MainTb.MoveLeft')).Click;
    if BidiIsRtl then
      Check('move left in RTL', TB.Order.VisibleIndexOf('read') = 2)
    else
      Check('move left', TB.Order.VisibleIndexOf('read') = 0);
    TB.RestoreDefaults;
  end;
  SetCurrentLanguage(alPortuguese);
  TB.BuildContextMenu('read');
  FindItem(TB.ContextMenu.Items, TrText('MainTb.MoveLast')).Click;
  Check('move to end', TB.Order.VisibleId(14) = 'read');
  TB.BuildContextMenu('read');
  Check('at the end', not FindItem(TB.ContextMenu.Items, TrText('MainTb.MoveRight')).Enabled);
  FindItem(TB.ContextMenu.Items, Format(TrText('MainTb.Hide'), ['read'])).Click;
  Check('hidden', not TB.ButtonOf('read').Visible);
  TB.BuildContextMenu('');
  Check('empty area has no move', FindItem(TB.ContextMenu.Items, TrText('MainTb.MoveLeft')) = nil);
  M := TMenuItem.Create(F);
  TB.AddToMenu(M);
  M.Click;
  It := FindItem(M, 'read');
  Check('unchecked when hidden', Assigned(It) and not It.Checked);
  It.Click;
  Check('shown again', TB.ButtonOf('read').Visible);
  FindItem(M, TrText('MainTb.Lock')).Click;
  Down(TB.ButtonOf('hub'));
  TB.ButtonOf('hub').Perform(WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(75, 40));
  Check('locked does not drag', TB.Locked and not TB.ButtonOf('hub').Dragging);
  TB.ButtonOf('hub').Perform(WM_LBUTTONUP, 0, MakeLParam(40, 40));
  TB.RestoreDefaults;
  M.Click;
  Check('restore disabled at default', not TB.Locked and
    not FindItem(M, TrText('MainTb.Restore')).Enabled);
  for I := 0 to High(MAIN_TB_IDS) - 1 do
    TB.HideButton(MAIN_TB_IDS[I], True);
  M.Click;
  Check('last button cannot be hidden', not TB.HideButton('close', True) and
    not FindItem(M, 'close').Enabled);
  M.Free;
  TB.RestoreDefaults;
end;

procedure TestIni;
var
  T2: TMainToolbar;
begin
  TB.MoveButton('hub', 0);
  TB.HideButton('python', True);
  T2 := TMainToolbar.Create(nil);
  try
    T2.LoadFromIni(Ini);
    Check('restart keeps order', T2.Order.VisibleId(0) = 'hub');
    Check('restart keeps hidden', T2.Order.IsHidden('python') and not T2.Locked);
    TB.RestoreDefaults;
    T2.LoadFromIni(Ini);
    Check('restart after restore', T2.Order.IsDefault);
  finally
    T2.Free;
  end;
end;

var
  I: Integer;
  B: TsSpeedButton;
begin
  Application.Initialize;
  SetCurrentLanguage(alPortuguese);
  Ini := ExtractFilePath(ParamStr(0)) + 'maintb_test.ini';
  System.SysUtils.DeleteFile(Ini);
  Host := THost.Create;
  F := TForm.CreateNew(nil);
  F.Position := poDesigned;
  { Fora da tela: nao atrapalha quem estiver usando o computador. }
  F.SetBounds(-4000, 0, 1300, 200);
  Scr := TsPageScroller.Create(F);
  Scr.Parent := F;
  Scr.SetBounds(0, 0, 15 * SIDE, SIDE);
  Pnl := TsPanel.Create(F);
  Pnl.Parent := Scr;
  Pnl.SetBounds(0, 0, 15 * SIDE, SIDE);
  TB := TMainToolbar.Create(F);
  TB.Attach(Scr, Pnl);
  TB.OnChanged := Host.Layout;
  for I := 0 to High(MAIN_TB_IDS) do
  begin
    B := TsSpeedButton.Create(F);
    B.Parent := Pnl;
    B.Caption := MAIN_TB_IDS[I] + #13#10 + 'Ctrl+1';
    B.OnClick := Host.DoClick;
    TB.Bind(MAIN_TB_IDS[I], B);
  end;
  TB.LoadFromIni(Ini);
  Host.Layout(nil);
  ShowWindow(F.Handle, SW_SHOWNOACTIVATE);
  F.Visible := True;
  Application.ProcessMessages;
  try
    TestOrder;
    TestDrag;
    TestMenus;
    TestIni;
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION ', E.ClassName, ' ', E.Message);
      Inc(Fails);
    end;
  end;
  F.Free;
  Host.Free;
  System.SysUtils.DeleteFile(Ini);
  Writeln(Format('MainToolbarTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
