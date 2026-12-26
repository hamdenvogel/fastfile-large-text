unit uFastFileFloatHost;

{
  Tear-off host: drag a docked header to float, drag the window back over
  the original strip to dock. Edge grips resize height (docked or floating).
  Avoids VCL DragDock (unreliable with skins).
}

interface

uses
  Classes, Controls, Forms, ExtCtrls, Windows, Messages, uFastFileScale,
  uPosBMH;

type
  TFastFileGripKind = (fgTop, fgBottom);

  TFastFileEdgeGrip = class(TPanel)
  private
    FKind: TFastFileGripKind;
    FTarget: TControl;
    FMinSize: Integer;
    FMaxSize: Integer;
    FDown: Boolean;
    FStartPt: TPoint;
    FStartH: Integer;
    FStartTop: Integer;
    FOnResized: TNotifyEvent;
    procedure GripMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure GripMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure GripMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X: Integer; Y: Integer);
    function ResizeHost: TControl;
  protected
    procedure Paint; override;
  public
    constructor CreateGrip(AOwner: TComponent; AParent: TWinControl;
      AKind: TFastFileGripKind);
    procedure PlaceOn(AHost: TWinControl);
    property ResizeTarget: TControl read FTarget write FTarget;
    property MinSize: Integer read FMinSize write FMinSize;
    property MaxSize: Integer read FMaxSize write FMaxSize;
    property OnResized: TNotifyEvent read FOnResized write FOnResized;
  end;

  TFastFileFloatForm = class(TForm)
  private
    FOnRequestDock: TNotifyEvent;
    FOnUpdateDockZone: TNotifyEvent;
    FDockZone: TRect;
    FDockPreview: TRect;
    FDockedByDrop: Boolean;
    FMainMagnet: TRect;
    FHasMovedAway: Boolean;
    FSuppressDock: Boolean;
    FTearOffPt: TPoint;
    FFollowTimer: TObject;
    FPreview: TForm;
    FEnterBounds: TRect;
    procedure FormClose(Sender: TObject; var Action: TCloseAction);
    procedure WMEnterSizeMove(var Msg: TMessage); message WM_ENTERSIZEMOVE;
    procedure WMExitSizeMove(var Msg: TMessage); message WM_EXITSIZEMOVE;
    procedure WMMoving(var Msg: TMessage); message WM_MOVING;
    procedure WMNCLButtonDblClk(var Msg: TWMNCLButtonDblClk); message WM_NCLBUTTONDBLCLK;
    procedure FollowTimerTick(Sender: TObject);
    procedure DoCaptionFollow;
    procedure HideDockPreview;
    procedure SyncDockPreview;
    procedure NoteMoveAway;
    function WindowDidMove: Boolean;
    function ShouldDock: Boolean;
  public
    constructor CreateHost(AOwner: TComponent; const ATitle: string);
    destructor Destroy; override;
    procedure PlaceBesideMain(ADefaultW, ADefaultH: Integer);
    procedure ApplySavedBounds(ALeft, ATop, AWidth, AHeight: Integer);
    procedure PlaceUnderCursor(ADefaultW, ADefaultH: Integer);
    procedure SetDockZone(const AZone: TRect);
    { Where the drop preview is drawn; empty = the whole dock zone. }
    procedure SetDockPreview(const ARect: TRect);
    procedure SetMainMagnet(const ARect: TRect);
    procedure MarkJustTornOff;
    procedure BeginCaptionFollow;
    procedure BeginCaptionFollowNow;
    procedure RequestDock;
    property OnRequestDock: TNotifyEvent read FOnRequestDock write FOnRequestDock;
    property OnUpdateDockZone: TNotifyEvent read FOnUpdateDockZone write FOnUpdateDockZone;
    { True only while OnRequestDock runs for a window dropped on the dock zone. }
    property DockedByDrop: Boolean read FDockedByDrop;
  end;

  TFontHeightSnap = record
    Ctl: TControl;
    Height: Integer;
  end;
  TFontHeightSnapshot = TArray<TFontHeightSnap>;

{ The skin's custom PPI enlarges fonts on the float window and nothing shrinks
  them on dock; capture before floating, restore after docking. Only controls
  still under ARoot are restored, so freed controls are never touched. }
function CaptureFontHeights(ARoot: TControl): TFontHeightSnapshot;
procedure RestoreFontHeights(ARoot: TControl; const ASnap: TFontHeightSnapshot);

function ControlIsOnFloatForm(ACtl: TControl): Boolean;
function HostFormOf(ACtl: TControl): TCustomForm;
function FloatHostOf(ACtl: TControl): TFastFileFloatForm;
procedure ReparentAligned(ACtl: TControl; ANewParent: TWinControl; AAlign: TAlign);
procedure StartCaptionFollow(AForm: TCustomForm);
function ControlBlocksPanelDrag(ACtl: TControl): Boolean;
procedure AttachPanelDrag(ARoot: TControl; ADown: TMouseEvent;
  AMove: TMouseMoveEvent; AUp: TMouseEvent; ADbl: TNotifyEvent;
  const AHint: string = '');

const
  FASTFILE_TEAR_THRESHOLD = 12;
  FASTFILE_GRIP_H = 4;
  FASTFILE_UNDOCK_SLACK = 64;

implementation

uses
  SysUtils, Types, Graphics, StdCtrls, uBidiLayout;

const
  SC_DRAGMOVE = $F012;

type
  TControlAccess = class(TControl)
  public
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnDblClick;
    property Font;
    property ParentFont;
  end;

procedure CollectFontHeights(ACtl: TControl; var ASnap: TFontHeightSnapshot);
var
  I, N: Integer;
begin
  if not TControlAccess(ACtl).ParentFont then
  begin
    N := Length(ASnap);
    SetLength(ASnap, N + 1);
    ASnap[N].Ctl := ACtl;
    ASnap[N].Height := TControlAccess(ACtl).Font.Height;
  end;
  if ACtl is TWinControl then
    for I := 0 to TWinControl(ACtl).ControlCount - 1 do
      CollectFontHeights(TWinControl(ACtl).Controls[I], ASnap);
end;

function CaptureFontHeights(ARoot: TControl): TFontHeightSnapshot;
begin
  Result := nil;
  if Assigned(ARoot) then
    CollectFontHeights(ARoot, Result);
end;

procedure ApplyFontHeights(ACtl: TControl; const ASnap: TFontHeightSnapshot);
var
  I: Integer;
begin
  for I := 0 to High(ASnap) do
    if ASnap[I].Ctl = ACtl then
    begin
      if not TControlAccess(ACtl).ParentFont and
         (TControlAccess(ACtl).Font.Height <> ASnap[I].Height) then
        TControlAccess(ACtl).Font.Height := ASnap[I].Height;
      Break;
    end;
  if ACtl is TWinControl then
    for I := 0 to TWinControl(ACtl).ControlCount - 1 do
      ApplyFontHeights(TWinControl(ACtl).Controls[I], ASnap);
end;

procedure RestoreFontHeights(ARoot: TControl; const ASnap: TFontHeightSnapshot);
begin
  if Assigned(ARoot) and (Length(ASnap) > 0) then
    ApplyFontHeights(ARoot, ASnap);
end;

type

  TFastFileDockPreview = class(TForm)
  public
    constructor CreatePreview;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  end;

constructor TFastFileDockPreview.CreatePreview;
begin
  inherited CreateNew(nil);
  BorderStyle := bsNone;
  BorderIcons := [];
  Color := $0039B54A;
  AlphaBlend := True;
  AlphaBlendValue := 70;
  Enabled := False;
  FormStyle := fsStayOnTop;
  Position := poDesigned;
end;

procedure TFastFileDockPreview.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.ExStyle := Params.ExStyle or WS_EX_TOOLWINDOW or WS_EX_TRANSPARENT or
    WS_EX_NOACTIVATE or WS_EX_LAYERED;
end;

{ TFastFileEdgeGrip }

constructor TFastFileEdgeGrip.CreateGrip(AOwner: TComponent; AParent: TWinControl;
  AKind: TFastFileGripKind);
begin
  inherited Create(AOwner);
  FKind := AKind;
  FMinSize := 72;
  FMaxSize := 0;
  Parent := AParent;
  Align := alNone;
  Height := FASTFILE_GRIP_H;
  BevelOuter := bvNone;
  Caption := '';
  ParentBackground := False;
  ParentColor := False;
  Color := $00E6E0DA;
  Cursor := crVSplit;
  ShowHint := True;
  ControlStyle := ControlStyle + [csDoubleClicks];
  OnMouseDown := GripMouseDown;
  OnMouseMove := GripMouseMove;
  OnMouseUp := GripMouseUp;
end;

procedure TFastFileEdgeGrip.PlaceOn(AHost: TWinControl);
begin
  if not Assigned(AHost) then
    Exit;
  if FKind = fgTop then
    SetBounds(0, 0, AHost.ClientWidth, FASTFILE_GRIP_H)
  else
    SetBounds(0, AHost.ClientHeight - FASTFILE_GRIP_H, AHost.ClientWidth, FASTFILE_GRIP_H);
  BringToFront;
end;

function TFastFileEdgeGrip.ResizeHost: TControl;
var
  F: TCustomForm;
begin
  Result := FTarget;
  if not Assigned(Result) then
    Result := Parent;
  if not Assigned(Result) then
    Exit;
  F := GetParentForm(Result);
  if (F is TFastFileFloatForm) and (Result.Align = alClient) then
    Result := F;
end;

procedure TFastFileEdgeGrip.GripMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Host: TControl;
begin
  if Button <> mbLeft then
    Exit;
  Host := ResizeHost;
  if not Assigned(Host) then
    Exit;
  FDown := True;
  GetCursorPos(FStartPt);
  FStartH := Host.Height;
  FStartTop := Host.Top;
  SetCaptureControl(Self);
end;

procedure TFastFileEdgeGrip.GripMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  P: TPoint;
  Host: TControl;
  NewH, Dy: Integer;
begin
  if not FDown then
    Exit;
  Host := ResizeHost;
  if not Assigned(Host) then
    Exit;
  GetCursorPos(P);
  Dy := P.Y - FStartPt.Y;
  if FKind = fgBottom then
    NewH := FStartH + Dy
  else
    NewH := FStartH - Dy;
  if NewH < FMinSize then
    NewH := FMinSize;
  if (FMaxSize > 0) and (NewH > FMaxSize) then
    NewH := FMaxSize;
  if Host is TCustomForm then
  begin
    if FKind = fgTop then
      TCustomForm(Host).SetBounds(Host.Left, FStartTop + (FStartH - NewH),
        Host.Width, NewH)
    else
      Host.Height := NewH;
  end
  else
    Host.Height := NewH;
end;

procedure TFastFileEdgeGrip.GripMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if not FDown then
    Exit;
  FDown := False;
  SetCaptureControl(nil);
  if Assigned(FOnResized) then
    FOnResized(Self);
end;

procedure TFastFileEdgeGrip.Paint;
var
  MidY, CX, I: Integer;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  if ClientHeight < 10 then
  begin
    Canvas.Pen.Color := TColor($00B7AEA4);
    Canvas.MoveTo(0, ClientHeight div 2);
    Canvas.LineTo(ClientWidth, ClientHeight div 2);
    Exit;
  end;
  Canvas.Pen.Color := TColor($00A89E93);
  Canvas.Pen.Width := 1;
  Canvas.MoveTo(8, 1);
  Canvas.LineTo(ClientWidth - 8, 1);
  Canvas.MoveTo(8, ClientHeight - 2);
  Canvas.LineTo(ClientWidth - 8, ClientHeight - 2);
  MidY := ClientHeight div 2;
  CX := ClientWidth div 2;
  Canvas.Brush.Color := TColor($005C554E);
  Canvas.Pen.Color := TColor($005C554E);
  for I := -3 to 3 do
    Canvas.Ellipse(CX + I * 8 - 2, MidY - 2, CX + I * 8 + 3, MidY + 3);
end;

{ TFastFileFloatForm }

constructor TFastFileFloatForm.CreateHost(AOwner: TComponent; const ATitle: string);
var
  OwnerForm: TCustomForm;
  TargetPPI: Integer;
begin
  inherited CreateNew(AOwner);
  BorderStyle := bsSizeToolWin;
  BorderIcons := [biSystemMenu];
  Caption := ATitle;
  Position := poDesigned;
  KeyPreview := True;
  DoubleBuffered := True;
  PopupMode := pmExplicit;
  if AOwner is TCustomForm then
  begin
    OwnerForm := TCustomForm(AOwner);
    PopupParent := OwnerForm;
    { Match owner PPI before any child is reparented — avoids VCL ScaleForPPI
      blowing up ListView/Filter fonts on undock/dock. }
    TargetPPI := OwnerForm.CurrentPPI;
    if TargetPPI <= 0 then
      TargetPPI := FfCurrentPPI;
    if TargetPPI > 0 then
      ScaleForPPI(TargetPPI);
  end;
  OnClose := FormClose;
  Constraints.MinWidth := 280;
  Constraints.MinHeight := 120;
  FHasMovedAway := True;
  FSuppressDock := False;
  FDockZone := Rect(0, 0, 0, 0);
  FDockPreview := Rect(0, 0, 0, 0);
  FDockedByDrop := False;
  FMainMagnet := Rect(0, 0, 0, 0);
  FFollowTimer := nil;
  FPreview := nil;
end;

destructor TFastFileFloatForm.Destroy;
begin
  HideDockPreview;
  FreeAndNil(FPreview);
  inherited Destroy;
end;

procedure TFastFileFloatForm.FormClose(Sender: TObject; var Action: TCloseAction);
begin
  HideDockPreview;
  Action := caHide;
  { Hide after a successful dock reparents children first — do not dock twice. }
  if ControlCount > 0 then
    RequestDock;
end;

procedure TFastFileFloatForm.RequestDock;
begin
  if Assigned(FOnRequestDock) then
    FOnRequestDock(Self);
end;

procedure TFastFileFloatForm.HideDockPreview;
begin
  if Assigned(FPreview) then
    FPreview.Hide;
end;

procedure TFastFileFloatForm.NoteMoveAway;
var
  P: TPoint;
begin
  if FHasMovedAway then
    Exit;
  GetCursorPos(P);
  if (Abs(P.X - FTearOffPt.X) >= FASTFILE_UNDOCK_SLACK) or
     (Abs(P.Y - FTearOffPt.Y) >= FASTFILE_UNDOCK_SLACK) then
    FHasMovedAway := True;
end;

procedure TFastFileFloatForm.SyncDockPreview;
var
  R: TRect;
begin
  NoteMoveAway;
  if FSuppressDock or not FHasMovedAway or not ShouldDock then
  begin
    HideDockPreview;
    Exit;
  end;
  if not Assigned(FPreview) then
    FPreview := TFastFileDockPreview.CreatePreview;
  if FDockPreview.Right > FDockPreview.Left then
    R := FDockPreview
  else
    R := FDockZone;
  FPreview.SetBounds(R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
  if not FPreview.Visible then
    ShowWindow(FPreview.Handle, SW_SHOWNOACTIVATE);
end;

function TFastFileFloatForm.WindowDidMove: Boolean;
begin
  Result := (Abs(Left - FEnterBounds.Left) >= 8) or
    (Abs(Top - FEnterBounds.Top) >= 8);
end;

function TFastFileFloatForm.ShouldDock: Boolean;
var
  P: TPoint;
  Hit: TRect;
begin
  Result := False;
  if FDockZone.Right <= FDockZone.Left then
    Exit;
  GetCursorPos(P);
  Hit := FDockZone;
  InflateRect(Hit, 28, 28);
  Result := PtInRect(Hit, P);
end;

procedure TFastFileFloatForm.WMEnterSizeMove(var Msg: TMessage);
begin
  inherited;
  FEnterBounds := BoundsRect;
end;

procedure TFastFileFloatForm.WMMoving(var Msg: TMessage);
begin
  inherited;
  if Assigned(FOnUpdateDockZone) then
    FOnUpdateDockZone(Self);
  NoteMoveAway;
  SyncDockPreview;
end;

procedure TFastFileFloatForm.WMExitSizeMove(var Msg: TMessage);
var
  Skip: Boolean;
begin
  inherited;
  if Assigned(FOnUpdateDockZone) then
    FOnUpdateDockZone(Self);
  NoteMoveAway;
  Skip := FSuppressDock;
  if FSuppressDock then
    FSuppressDock := False;
  try
    { First drop after tear-off stays floating. Later drops dock only when
      the cursor is on the home slot and the window actually moved. }
    if (not Skip) and FHasMovedAway and WindowDidMove and ShouldDock then
    begin
      FDockedByDrop := True;
      try
        RequestDock;
      finally
        FDockedByDrop := False;
      end;
    end;
  finally
    HideDockPreview;
  end;
end;

procedure TFastFileFloatForm.WMNCLButtonDblClk(var Msg: TWMNCLButtonDblClk);
begin
  if Msg.HitTest = HTCAPTION then
    RequestDock
  else
    inherited;
end;

procedure TFastFileFloatForm.PlaceBesideMain(ADefaultW, ADefaultH: Integer);
var
  R: TRect;
  Main: TCustomForm;
  X, Y, W, H: Integer;
begin
  W := ADefaultW;
  H := ADefaultH;
  if W < Constraints.MinWidth then
    W := Constraints.MinWidth;
  if H < Constraints.MinHeight then
    H := Constraints.MinHeight;
  Main := Application.MainForm;
  if Assigned(Main) then
  begin
    X := Main.Left + Main.Width;
    if BidiIsRtl then
      X := Main.Left - W; { right-to-left: float beside the main window's left edge }
    Y := Main.Top;
    if Assigned(Screen.MonitorFromWindow(Main.Handle, mdNearest)) then
    begin
      R := Screen.MonitorFromWindow(Main.Handle, mdNearest).WorkareaRect;
      if X + W > R.Right then
        X := R.Right - W;
      if X < R.Left then
        X := R.Left;
      if Y + H > R.Bottom then
        H := R.Bottom - Y;
      if Y < R.Top then
        Y := R.Top;
    end;
    SetBounds(X, Y, W, H);
  end
  else
    SetBounds(100, 100, W, H);
end;

procedure TFastFileFloatForm.ApplySavedBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  if AWidth < Constraints.MinWidth then
    AWidth := Constraints.MinWidth;
  if AHeight < Constraints.MinHeight then
    AHeight := Constraints.MinHeight;
  FfClampSizeToWorkArea(ALeft, ATop, AWidth, AHeight);
  SetBounds(ALeft, ATop, AWidth, AHeight);
end;

procedure TFastFileFloatForm.PlaceUnderCursor(ADefaultW, ADefaultH: Integer);
var
  P: TPoint;
  W, H: Integer;
begin
  W := ADefaultW;
  H := ADefaultH;
  if W < Constraints.MinWidth then
    W := Constraints.MinWidth;
  if H < Constraints.MinHeight then
    H := Constraints.MinHeight;
  GetCursorPos(P);
  SetBounds(P.X - 56, P.Y - 16, W, H);
end;

procedure TFastFileFloatForm.SetDockZone(const AZone: TRect);
begin
  FDockZone := AZone;
end;

procedure TFastFileFloatForm.SetDockPreview(const ARect: TRect);
begin
  FDockPreview := ARect;
  if Assigned(FPreview) and FPreview.Visible then
    SyncDockPreview;
end;

procedure TFastFileFloatForm.SetMainMagnet(const ARect: TRect);
begin
  FMainMagnet := ARect;
end;

procedure TFastFileFloatForm.MarkJustTornOff;
begin
  GetCursorPos(FTearOffPt);
  FHasMovedAway := False;
  FSuppressDock := True;
  HideDockPreview;
end;

procedure TFastFileFloatForm.DoCaptionFollow;
begin
  if not HandleAllocated or not Visible then
    Exit;
  if (GetAsyncKeyState(VK_LBUTTON) and $8000) = 0 then
    Exit;
  StartCaptionFollow(Self);
end;

procedure TFastFileFloatForm.FollowTimerTick(Sender: TObject);
begin
  if FFollowTimer is TTimer then
    TTimer(FFollowTimer).Enabled := False;
  DoCaptionFollow;
end;

procedure TFastFileFloatForm.BeginCaptionFollow;
var
  Tm: TTimer;
begin
  if not Assigned(FFollowTimer) then
  begin
    Tm := TTimer.Create(Self);
    Tm.Enabled := False;
    Tm.Interval := 15;
    Tm.OnTimer := FollowTimerTick;
    FFollowTimer := Tm;
  end;
  Tm := TTimer(FFollowTimer);
  Tm.Enabled := False;
  Tm.Enabled := True;
end;

procedure TFastFileFloatForm.BeginCaptionFollowNow;
begin
  DoCaptionFollow;
end;

procedure StartCaptionFollow(AForm: TCustomForm);
begin
  if not Assigned(AForm) or not AForm.HandleAllocated then
    Exit;
  ReleaseCapture;
  SendMessage(AForm.Handle, WM_SYSCOMMAND, SC_DRAGMOVE, 0);
end;

function HostFormOf(ACtl: TControl): TCustomForm;
begin
  Result := nil;
  if Assigned(ACtl) then
    Result := GetParentForm(ACtl);
end;

function ControlIsOnFloatForm(ACtl: TControl): Boolean;
begin
  Result := HostFormOf(ACtl) is TFastFileFloatForm;
end;

function FloatHostOf(ACtl: TControl): TFastFileFloatForm;
var
  F: TCustomForm;
begin
  F := HostFormOf(ACtl);
  if F is TFastFileFloatForm then
    Result := TFastFileFloatForm(F)
  else
    Result := nil;
end;

procedure ReparentAligned(ACtl: TControl; ANewParent: TWinControl; AAlign: TAlign);
begin
  if not Assigned(ACtl) or not Assigned(ANewParent) then
    Exit;
  ACtl.Align := alNone;
  ACtl.Parent := ANewParent;
  ACtl.Align := AAlign;
  ACtl.Visible := True;
end;

function ControlBlocksPanelDrag(ACtl: TControl): Boolean;
var
  C: string;
begin
  Result := False;
  if not Assigned(ACtl) then
    Exit;
  if (ACtl is TCustomEdit) or (ACtl is TCustomComboBox) or
     (ACtl is TCustomButton) or (ACtl is TButtonControl) or
     (ACtl is TCustomListBox) or (ACtl is TFastFileEdgeGrip) or
     (ACtl is TSplitter) then
  begin
    Result := True;
    Exit;
  end;
  C := UpperCase(ACtl.ClassName);
  Result := (PosBMH('EDIT', C) > 0) or (PosBMH('MEMO', C) > 0) or
    (PosBMH('COMBO', C) > 0) or (PosBMH('BUTTON', C) > 0) or
    (PosBMH('CHECK', C) > 0) or (PosBMH('RADIO', C) > 0) or
    (PosBMH('SCROLL', C) > 0) or (PosBMH('SPLIT', C) > 0) or
    (PosBMH('GRIP', C) > 0) or (PosBMH('TRACK', C) > 0);
end;

procedure AttachPanelDrag(ARoot: TControl; ADown: TMouseEvent;
  AMove: TMouseMoveEvent; AUp: TMouseEvent; ADbl: TNotifyEvent;
  const AHint: string);

  procedure Walk(ACtl: TControl);
  var
    I: Integer;
    W: TWinControl;
  begin
    if not Assigned(ACtl) then
      Exit;
    if ControlBlocksPanelDrag(ACtl) then
      Exit;
    if not Assigned(TControlAccess(ACtl).OnMouseDown) or
       (TMethod(TControlAccess(ACtl).OnMouseDown).Code = TMethod(ADown).Code) then
    begin
      TControlAccess(ACtl).OnMouseDown := ADown;
      TControlAccess(ACtl).OnMouseMove := AMove;
      TControlAccess(ACtl).OnMouseUp := AUp;
      if Assigned(ADbl) then
        TControlAccess(ACtl).OnDblClick := ADbl;
      ACtl.Cursor := crSizeAll;
      if AHint <> '' then
      begin
        ACtl.ShowHint := True;
        ACtl.Hint := AHint;
      end;
    end;
    if ACtl is TWinControl then
    begin
      W := TWinControl(ACtl);
      for I := 0 to W.ControlCount - 1 do
        Walk(W.Controls[I]);
    end;
  end;

begin
  Walk(ARoot);
end;

end.
