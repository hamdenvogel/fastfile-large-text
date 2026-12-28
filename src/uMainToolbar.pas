unit uMainToolbar;

{ Botoes da barra principal: arrastar para mudar de lugar, ocultar, travar e restaurar o padrao.
  A ordem fica em uToolbarOrder; o tamanho e a posicao de cada botao continuam em
  TfrmMain.FitMainRibbons, que percorre Order. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.Math,
  Vcl.Controls, Vcl.Graphics, Vcl.Menus, Vcl.ExtCtrls,
  sPanel, sSpeedButton, acPageScroller, uToolbarOrder;

const
  MAIN_TB_IDS: array[0..14] of string = (
    'recent', 'read', 'mergefiles', 'equalparts', 'splitfiles', 'mergelines', 'history',
    'fastmerge', 'moretools', 'python', 'sourcelab', 'agent', 'hub', 'about', 'close');

type
  TMainToolbar = class(TComponent)
  private
    FOrder: TToolbarOrder;
    FButtons: array[0..High(MAIN_TB_IDS)] of TsSpeedButton;
    FScroller: TsPageScroller;
    FPanel: TsPanel;
    FIniPath: string;
    FLocked: Boolean;
    FPopup: TPopupMenu;
    FMenuId: string;
    FOnChanged: TNotifyEvent;
    { arraste }
    FDownBtn: TsSpeedButton;
    FDownPt: TPoint;
    FDragId: string;
    FDropIndex: Integer;
    FMarkBtn: TsSpeedButton;
    FMarkRight: Boolean;
    FScrollTimer: TTimer;
    function IdOf(AControl: TObject): string;
    function LabelOf(const AId: string): string;
    procedure HookControl(AControl: TControl);
    procedure ButtonMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer);
    procedure ButtonMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure BarDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState;
      var Accept: Boolean);
    procedure ButtonEndDrag(Sender, Target: TObject; X, Y: Integer);
    procedure ScrollTick(Sender: TObject);
    procedure UpdateDrop(const AScreen: TPoint);
    procedure SetMark(ABtn: TsSpeedButton; ARight: Boolean);
    procedure BarContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    function AddItem(AParent: TMenuItem; const ACaption: string; AOnClick: TNotifyEvent;
      ATag: Integer = 0; AEnabled: Boolean = True): TMenuItem;
    procedure AddButtonItems(AParent: TMenuItem);
    procedure AddBarItems(AParent: TMenuItem);
    procedure MainMenuOpen(Sender: TObject);
    procedure ToggleClick(Sender: TObject);
    procedure MoveClick(Sender: TObject);
    procedure HideClick(Sender: TObject);
    procedure LockClick(Sender: TObject);
    procedure RestoreClick(Sender: TObject);
    procedure Changed;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Attach(AScroller: TsPageScroller; APanel: TsPanel);
    { Pode ser chamado de novo: os botoes sao criados aos poucos na abertura. }
    procedure Bind(const AId: string; AButton: TsSpeedButton);
    function ButtonOf(const AId: string): TsSpeedButton;
    procedure ApplyVisibility;
    procedure LoadFromIni(const APath: string);
    { Submenu com os botoes, a trava e o padrao, para o menu do programa. }
    procedure AddToMenu(AItem: TMenuItem);
    { Chamado no OnPaint de cada botao: traco azul onde o botao arrastado vai entrar. }
    procedure PaintDropMark(ASender: TObject; ABmp: TBitmap);
    { Usados pelo arraste; publicos para o teste. }
    function DropIndexAt(AX: Integer): Integer;
    function MoveButton(const AId: string; AIndex: Integer): Boolean;
    function HideButton(const AId: string; AHide: Boolean): Boolean;
    procedure RestoreDefaults;
    procedure BuildContextMenu(const AId: string);
    property ContextMenu: TPopupMenu read FPopup;
    property Order: TToolbarOrder read FOrder;
    property Locked: Boolean read FLocked;
    { A ordem ou a visibilidade mudou: refazer o layout. }
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
  end;

implementation

uses
  System.IniFiles, System.UITypes, Vcl.Dialogs, uI18n, uBidiLayout, uFastFileScale, uFastFileMsgDlg;

const
  INI_SECTION = 'MainToolbar';
  { Maior que o limite do Windows: um clique tremido nao vira arraste. }
  DRAG_START_PX = 8;
  SCROLL_EDGE_PX = 28;
  SCROLL_STEP_PX = 14;
  MARK_COLOR = $00D77800;

  TAG_LOCK = 1000;
  TAG_RESTORE = 1001;
  MOVE_FIRST = 0;
  MOVE_LEFT = 1;
  MOVE_RIGHT = 2;
  MOVE_LAST = 3;

type
  TControlAccess = class(TControl);

constructor TMainToolbar.Create(AOwner: TComponent);
begin
  inherited;
  FOrder := TToolbarOrder.Create(MAIN_TB_IDS);
  FDropIndex := -1;
  FScrollTimer := TTimer.Create(Self);
  FScrollTimer.Enabled := False;
  FScrollTimer.Interval := 40;
  FScrollTimer.OnTimer := ScrollTick;
end;

destructor TMainToolbar.Destroy;
begin
  FOrder.Free;
  inherited;
end;

procedure TMainToolbar.HookControl(AControl: TControl);
begin
  TControlAccess(AControl).OnDragOver := BarDragOver;
  TControlAccess(AControl).OnContextPopup := BarContextPopup;
end;

procedure TMainToolbar.Attach(AScroller: TsPageScroller; APanel: TsPanel);
begin
  FScroller := AScroller;
  FPanel := APanel;
  if Assigned(FScroller) then HookControl(FScroller);
  if Assigned(FPanel) then HookControl(FPanel);
end;

procedure TMainToolbar.Bind(const AId: string; AButton: TsSpeedButton);
var
  I: Integer;
begin
  if AButton = nil then Exit;
  for I := 0 to High(MAIN_TB_IDS) do
    if MAIN_TB_IDS[I] = AId then
    begin
      if FButtons[I] = AButton then Exit;
      FButtons[I] := AButton;
      HookControl(AButton);
      TControlAccess(AButton).OnMouseDown := ButtonMouseDown;
      TControlAccess(AButton).OnMouseMove := ButtonMouseMove;
      TControlAccess(AButton).OnEndDrag := ButtonEndDrag;
      Exit;
    end;
end;

function TMainToolbar.ButtonOf(const AId: string): TsSpeedButton;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(MAIN_TB_IDS) do
    if MAIN_TB_IDS[I] = AId then Exit(FButtons[I]);
end;

function TMainToolbar.IdOf(AControl: TObject): string;
var
  I: Integer;
begin
  Result := '';
  if AControl = nil then Exit;
  for I := 0 to High(MAIN_TB_IDS) do
    if FButtons[I] = AControl then Exit(MAIN_TB_IDS[I]);
end;

{ Titulo do botao, sem a linha do atalho. }
function TMainToolbar.LabelOf(const AId: string): string;
var
  Btn: TsSpeedButton;
  P: Integer;
begin
  Result := AId;
  Btn := ButtonOf(AId);
  if Btn = nil then Exit;
  Result := Btn.Caption;
  P := Pos(#13, Result);
  if P > 0 then SetLength(Result, P - 1);
end;

procedure TMainToolbar.ApplyVisibility;
var
  I: Integer;
begin
  for I := 0 to High(MAIN_TB_IDS) do
    if Assigned(FButtons[I]) then
      FButtons[I].Visible := not FOrder.IsHidden(MAIN_TB_IDS[I]);
end;

procedure TMainToolbar.LoadFromIni(const APath: string);
var
  Ini: TIniFile;
begin
  FIniPath := APath;
  if APath = '' then Exit;
  Ini := TIniFile.Create(APath);
  try
    FOrder.Load(Ini.ReadString(INI_SECTION, 'Order', ''),
      Ini.ReadString(INI_SECTION, 'Hidden', ''));
    FLocked := Ini.ReadString(INI_SECTION, 'Locked', '0') = '1';
  finally
    Ini.Free;
  end;
end;

{ Grava na hora: a mudanca nao se perde se o programa fechar mal. }
procedure TMainToolbar.Changed;
var
  Ini: TIniFile;
begin
  if FIniPath <> '' then
    try
      Ini := TIniFile.Create(FIniPath);
      try
        Ini.WriteString(INI_SECTION, 'Order', FOrder.OrderText);
        Ini.WriteString(INI_SECTION, 'Hidden', FOrder.HiddenText);
        Ini.WriteString(INI_SECTION, 'Locked', IntToStr(Ord(FLocked)));
      finally
        Ini.Free;
      end;
    except
      { Pasta sem permissao de escrita: a mudanca vale ate' fechar o programa. }
      on EIniFileException do ;
    end;
  if Assigned(FOnChanged) then FOnChanged(Self);
end;

function TMainToolbar.MoveButton(const AId: string; AIndex: Integer): Boolean;
begin
  Result := FOrder.MoveTo(AId, AIndex);
  if Result then Changed;
end;

function TMainToolbar.HideButton(const AId: string; AHide: Boolean): Boolean;
begin
  Result := FOrder.SetHidden(AId, AHide);
  if Result then Changed;
end;

procedure TMainToolbar.RestoreDefaults;
begin
  FOrder.Reset;
  FLocked := False;
  Changed;
end;

{ --- arraste ------------------------------------------------------------------- }

procedure TMainToolbar.ButtonMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  FDownBtn := nil;
  if FLocked or (Button <> mbLeft) then Exit;
  FDownBtn := Sender as TsSpeedButton;
  FDownPt := Point(X, Y);
end;

procedure TMainToolbar.ButtonMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  Btn: TsSpeedButton;
  SavedClick: TNotifyEvent;
begin
  if (FDownBtn = nil) or (FDownBtn <> Sender) then Exit;
  if not (ssLeft in Shift) then
  begin
    FDownBtn := nil;
    Exit;
  end;
  if Max(Abs(X - FDownPt.X), Abs(Y - FDownPt.Y)) < FfPx(DRAG_START_PX) then Exit;
  Btn := FDownBtn;
  FDownBtn := nil;
  FDragId := IdOf(Btn);
  FDropIndex := -1;
  { BeginDrag solta o botao do mouse por mensagem, o que contaria como clique. }
  SavedClick := Btn.OnClick;
  Btn.OnClick := nil;
  try
    Btn.BeginDrag(True);
  finally
    Btn.OnClick := SavedClick;
  end;
  FScrollTimer.Enabled := True;
end;

{ Posicao de insercao (na ordem logica) para uma coordenada X do painel. Da direita para a
  esquerda, o primeiro botao e' o mais 'a direita. }
function TMainToolbar.DropIndexAt(AX: Integer): Integer;
var
  I, Mid: Integer;
  Btn: TsSpeedButton;
begin
  Result := 0;
  for I := 0 to FOrder.VisibleCount - 1 do
  begin
    Btn := ButtonOf(FOrder.VisibleId(I));
    if Btn = nil then Continue;
    Mid := Btn.Left + Btn.Width div 2;
    if (AX >= Mid) xor BidiIsRtl then
      Result := I + 1;
  end;
end;

procedure TMainToolbar.UpdateDrop(const AScreen: TPoint);
var
  N: Integer;
begin
  FDropIndex := DropIndexAt(FPanel.ScreenToClient(AScreen).X);
  if not FOrder.WouldMove(FDragId, FDropIndex) then
  begin
    SetMark(nil, False);
    Exit;
  end;
  N := FOrder.VisibleCount;
  if FDropIndex < N then
    SetMark(ButtonOf(FOrder.VisibleId(FDropIndex)), BidiIsRtl)
  else
    SetMark(ButtonOf(FOrder.VisibleId(N - 1)), not BidiIsRtl);
end;

procedure TMainToolbar.SetMark(ABtn: TsSpeedButton; ARight: Boolean);

  procedure Redraw(B: TsSpeedButton);
  begin
    if B = nil then Exit;
    B.SkinData.BGChanged := True;
    B.Invalidate;
  end;

var
  Old: TsSpeedButton;
begin
  if (FMarkBtn = ABtn) and (FMarkRight = ARight) then Exit;
  Old := FMarkBtn;
  FMarkBtn := ABtn;
  FMarkRight := ARight;
  if Old <> ABtn then Redraw(Old);
  Redraw(ABtn);
end;

procedure TMainToolbar.PaintDropMark(ASender: TObject; ABmp: TBitmap);
var
  W, T: Integer;
begin
  if (FMarkBtn = nil) or (ASender <> FMarkBtn) or (ABmp = nil) then Exit;
  W := Min(ABmp.Width, FMarkBtn.Width);
  T := FfPx(4);
  ABmp.Canvas.Brush.Style := bsSolid;
  ABmp.Canvas.Brush.Color := MARK_COLOR;
  if FMarkRight then
    ABmp.Canvas.FillRect(Rect(W - T, 0, W, FMarkBtn.Height))
  else
    ABmp.Canvas.FillRect(Rect(0, 0, T, FMarkBtn.Height));
end;

procedure TMainToolbar.BarDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState;
  var Accept: Boolean);
begin
  Accept := (FDragId <> '') and (IdOf(Source) = FDragId);
  if not Accept then Exit;
  if State = dsDragLeave then
    SetMark(nil, False)
  else
    UpdateDrop((Sender as TControl).ClientToScreen(Point(X, Y)));
end;

{ Barra maior que a janela: perto da borda, rola enquanto o mouse estiver ali. }
procedure TMainToolbar.ScrollTick(Sender: TObject);
var
  Pt, Cur: TPoint;
  Range, Dir, NewPos: Integer;
begin
  if (FDragId = '') or (FScroller = nil) or (FPanel = nil) then
  begin
    FScrollTimer.Enabled := False;
    Exit;
  end;
  Range := FPanel.Width - FScroller.ClientWidth;
  if Range <= 0 then Exit;
  GetCursorPos(Cur);
  Pt := FScroller.ScreenToClient(Cur);
  if (Pt.Y < 0) or (Pt.Y >= FScroller.Height) then Exit;
  if Pt.X < FfPx(SCROLL_EDGE_PX) then Dir := -1
  else if Pt.X >= FScroller.ClientWidth - FfPx(SCROLL_EDGE_PX) then Dir := 1
  else Exit;
  { Na barra espelhada, Position conta a partir da direita. }
  if FScroller.BiDiMode = bdRightToLeft then Dir := -Dir;
  NewPos := EnsureRange(FScroller.Position + Dir * FfPx(SCROLL_STEP_PX), 0, Range);
  if NewPos = FScroller.Position then Exit;
  FScroller.Position := NewPos;
  UpdateDrop(Cur);
end;

procedure TMainToolbar.ButtonEndDrag(Sender, Target: TObject; X, Y: Integer);
var
  Id: string;
  Idx: Integer;
begin
  FScrollTimer.Enabled := False;
  Id := FDragId;
  Idx := FDropIndex;
  FDragId := '';
  FDropIndex := -1;
  SetMark(nil, False);
  { O botao fica com o realce de "mouse em cima" se o ponteiro saiu durante o arraste. }
  (Sender as TControl).Perform(CM_MOUSELEAVE, 0, 0);
  if (Target <> nil) and (Id <> '') then
    MoveButton(Id, Idx);
end;

{ --- menus --------------------------------------------------------------------- }

function TMainToolbar.AddItem(AParent: TMenuItem; const ACaption: string;
  AOnClick: TNotifyEvent; ATag: Integer; AEnabled: Boolean): TMenuItem;
begin
  Result := TMenuItem.Create(AParent);
  Result.Caption := ACaption;
  Result.Tag := ATag;
  Result.OnClick := AOnClick;
  Result.Enabled := AEnabled;
  AParent.Add(Result);
end;

procedure TMainToolbar.AddButtonItems(AParent: TMenuItem);
var
  I: Integer;
begin
  for I := 0 to High(MAIN_TB_IDS) do
    AddItem(AParent, LabelOf(MAIN_TB_IDS[I]), ToggleClick, I);
end;

procedure TMainToolbar.AddBarItems(AParent: TMenuItem);
begin
  AddItem(AParent, TrText('MainTb.Lock'), LockClick, TAG_LOCK);
  AddItem(AParent, TrText('MainTb.Restore'), RestoreClick, TAG_RESTORE);
end;

procedure TMainToolbar.AddToMenu(AItem: TMenuItem);
begin
  AItem.AutoHotkeys := maManual;
  AddButtonItems(AItem);
  AddItem(AItem, '-', nil, -1);
  AddBarItems(AItem);
  AItem.OnClick := MainMenuOpen;
end;

{ Acerta marcas e textos ao abrir o submenu (Sender = item pai). }
procedure TMainToolbar.MainMenuOpen(Sender: TObject);
var
  I: Integer;
  It: TMenuItem;
begin
  for I := 0 to TMenuItem(Sender).Count - 1 do
  begin
    It := TMenuItem(Sender).Items[I];
    case It.Tag of
      0..High(MAIN_TB_IDS):
        if It.Count = 0 then
        begin
          It.Caption := LabelOf(MAIN_TB_IDS[It.Tag]);
          It.Checked := not FOrder.IsHidden(MAIN_TB_IDS[It.Tag]);
          It.Enabled := (not It.Checked) or (FOrder.VisibleCount > 1);
        end;
      TAG_LOCK: It.Checked := FLocked;
      TAG_RESTORE: It.Enabled := FLocked or not FOrder.IsDefault;
    end;
  end;
end;

procedure TMainToolbar.BuildContextMenu(const AId: string);
var
  Sub: TMenuItem;
  Cur, N, Left, Right: Integer;
begin
  if FPopup = nil then
  begin
    FPopup := TPopupMenu.Create(Self);
    FPopup.AutoHotkeys := maManual;
  end;
  FPopup.Items.Clear;
  FMenuId := AId;
  if AId <> '' then
  begin
    Cur := FOrder.VisibleIndexOf(AId);
    N := FOrder.VisibleCount;
    { Esquerda e direita sao as da tela. }
    Left := Cur;
    Right := N - 1 - Cur;
    if BidiIsRtl then
    begin
      Left := N - 1 - Cur;
      Right := Cur;
    end;
    AddItem(FPopup.Items, TrText('MainTb.MoveLeft'), MoveClick, MOVE_LEFT,
      (Left > 0) and not FLocked);
    AddItem(FPopup.Items, TrText('MainTb.MoveRight'), MoveClick, MOVE_RIGHT,
      (Right > 0) and not FLocked);
    AddItem(FPopup.Items, TrText('MainTb.MoveFirst'), MoveClick, MOVE_FIRST,
      (Cur > 0) and not FLocked);
    AddItem(FPopup.Items, TrText('MainTb.MoveLast'), MoveClick, MOVE_LAST,
      (Cur < N - 1) and not FLocked);
    AddItem(FPopup.Items, '-', nil, -1);
    AddItem(FPopup.Items, Format(TrText('MainTb.Hide'), [LabelOf(AId)]), HideClick, -1, N > 1);
  end;
  Sub := AddItem(FPopup.Items, TrText('MainTb.Buttons'), nil, -1);
  AddButtonItems(Sub);
  MainMenuOpen(Sub);
  AddItem(FPopup.Items, '-', nil, -1);
  Cur := FPopup.Items.Count;
  AddBarItems(FPopup.Items);
  FPopup.Items[Cur].Checked := FLocked;
  FPopup.Items[Cur + 1].Enabled := FLocked or not FOrder.IsDefault;
end;

procedure TMainToolbar.BarContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  Scr, Pt: TPoint;
  I: Integer;
  Id: string;
begin
  Handled := True;
  if (MousePos.X = -1) and (MousePos.Y = -1) then
    GetCursorPos(Scr)
  else
    Scr := (Sender as TControl).ClientToScreen(MousePos);
  Pt := FPanel.ScreenToClient(Scr);
  Id := '';
  for I := 0 to High(MAIN_TB_IDS) do
    if Assigned(FButtons[I]) and FButtons[I].Visible and
       PtInRect(FButtons[I].BoundsRect, Pt) then
      Id := MAIN_TB_IDS[I];
  BuildContextMenu(Id);
  FPopup.Popup(Scr.X, Scr.Y);
end;

procedure TMainToolbar.ToggleClick(Sender: TObject);
var
  Id: string;
begin
  Id := MAIN_TB_IDS[TMenuItem(Sender).Tag];
  HideButton(Id, not FOrder.IsHidden(Id));
end;

procedure TMainToolbar.HideClick(Sender: TObject);
begin
  HideButton(FMenuId, True);
end;

procedure TMainToolbar.MoveClick(Sender: TObject);
var
  Cur, Kind: Integer;
begin
  Cur := FOrder.VisibleIndexOf(FMenuId);
  if Cur < 0 then Exit;
  Kind := TMenuItem(Sender).Tag;
  if BidiIsRtl then
    case Kind of
      MOVE_LEFT: Kind := MOVE_RIGHT;
      MOVE_RIGHT: Kind := MOVE_LEFT;
    end;
  case Kind of
    MOVE_FIRST: MoveButton(FMenuId, 0);
    MOVE_LEFT: MoveButton(FMenuId, Cur - 1);
    MOVE_RIGHT: MoveButton(FMenuId, Cur + 2);
    MOVE_LAST: MoveButton(FMenuId, FOrder.VisibleCount);
  end;
end;

procedure TMainToolbar.LockClick(Sender: TObject);
begin
  FLocked := not FLocked;
  Changed;
end;

procedure TMainToolbar.RestoreClick(Sender: TObject);
begin
  if FastFileMessageDlg(TrText('MainTb.RestoreAsk'), mtConfirmation, [mbYes, mbNo], 0) = mrYes then
    RestoreDefaults;
end;

end.
