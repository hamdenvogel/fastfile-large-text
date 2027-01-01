unit uMruIconTip;

{ Small card that explains one icon or control: picture, name, what it does and the file it
  applies to. The recent list and the line preview show it directly; uHintCard shows it for the
  other controls. It never takes the focus and the mouse goes through it. }

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Types;

const
  TIP_TILE_BACK = $00FFEEDF;
  TIP_TILE = 34;

type
  TMruIconTipInfo = record
    Title: string;
    Body: string;
    { Last line, in one line with an ellipsis. May be empty. }
    Subject: string;
    Glyph: WideChar;
    GlyphFont: string;
    GlyphColor: TColor;
    { Drawn in place of Glyph when set; not owned. Its background is TIP_TILE_BACK. }
    Picture: TBitmap;
    { Text width before wrapping, at 96 ppi; 0 = the usual card. }
    MaxTextWidth: Integer;
  end;

  TMruIconTip = class(THintWindow)
  private
    FInfo: TMruIconTipInfo;
    FPpi: Integer;
    FUiFont: string;
    FTileR, FTitleR, FBodyR, FSubjectR: TRect;
    function Px(AValue: Integer): Integer;
    procedure SetTextFont(ASize: Integer; ABold: Boolean; AColor: TColor);
    function TextFlags: UINT;
    procedure Arrange(AMaxWidth: Integer; out AWidth, AHeight: Integer);
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure NCPaint(DC: HDC); override;
    procedure Paint; override;
  public
    { Fade in when Windows animates its own hints. }
    Animate: Boolean;
    constructor Create(AOwner: TComponent); override;
    { AAnchor = the icon, in screen coordinates. }
    procedure ShowFor(const AInfo: TMruIconTipInfo; const AAnchor: TRect;
      const AUiFont: string; APpi: Integer);
    procedure HideTip;
    function Showing: Boolean;
  end;

implementation

uses
  Math, uBidiLayout;

const
  TIP_PAD = 12;
  TIP_ACCENT_W = 4;
  TIP_GAP = 12;
  TIP_TEXT_MIN = 150;
  TIP_TEXT_MAX = 270;
  { Same colors as the recent list. }
  TIP_BACK = $00FFFCFA;
  TIP_BORDER = $00D0B898;
  TIP_LINE = $00EBDDCE;
  TIP_TEXT = $00201810;
  TIP_MUTED = $00665C52;

constructor TMruIconTip.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  { The card mirrors itself. }
  ParentBiDiMode := False;
  BiDiMode := bdLeftToRight;
  FPpi := 96;
  Animate := True;
end;

procedure TMruIconTip.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.Style := WS_POPUP;
  Params.ExStyle := Params.ExStyle or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE or WS_EX_TOPMOST;
  Params.WindowClass.Style := Params.WindowClass.Style or CS_DROPSHADOW;
end;

procedure TMruIconTip.NCPaint(DC: HDC);
begin
  { No frame of its own: Paint draws the border. }
end;

procedure TMruIconTip.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

function TMruIconTip.Px(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FPpi, 96);
end;

procedure TMruIconTip.SetTextFont(ASize: Integer; ABold: Boolean; AColor: TColor);
begin
  Canvas.Font.Name := FUiFont;
  Canvas.Font.Charset := DEFAULT_CHARSET;
  Canvas.Font.Height := -Px(ASize);
  if ABold then
    Canvas.Font.Style := [fsBold]
  else
    Canvas.Font.Style := [];
  Canvas.Font.Color := AColor;
end;

function TMruIconTip.TextFlags: UINT;
begin
  Result := DT_NOPREFIX;
  if BidiIsRtl then
    Result := Result or DT_RIGHT or DT_RTLREADING;
end;

procedure TMruIconTip.Arrange(AMaxWidth: Integer; out AWidth, AHeight: Integer);
var
  Fixed, TextW, MaxW, X, Y: Integer;

  function Measure(const S: string; AWidthLimit: Integer): TSize;
  var
    R: TRect;
  begin
    R := Rect(0, 0, AWidthLimit, 0);
    { DT_EDITCONTROL also breaks a long path or line without spaces. }
    DrawText(Canvas.Handle, PChar(S), Length(S), R,
      TextFlags or DT_CALCRECT or DT_WORDBREAK or DT_EDITCONTROL);
    Result.cx := R.Right - R.Left;
    Result.cy := R.Bottom - R.Top;
  end;

  function Place(const S: string): TRect;
  begin
    Result := Rect(X, Y, X + TextW, Y + Measure(S, TextW).cy);
    Y := Result.Bottom;
  end;

begin
  Fixed := Px(TIP_ACCENT_W) + Px(TIP_PAD) * 2 + Px(TIP_TILE) + Px(TIP_GAP);
  SetTextFont(13, True, TIP_TEXT);
  TextW := Measure(FInfo.Title, MaxInt div 4).cx;
  SetTextFont(12, False, TIP_MUTED);
  TextW := Max(TextW, Measure(FInfo.Body, MaxInt div 4).cx);
  MaxW := TIP_TEXT_MAX;
  if FInfo.MaxTextWidth > 0 then MaxW := Max(FInfo.MaxTextWidth, TIP_TEXT_MIN);
  TextW := EnsureRange(TextW + Px(2), Px(TIP_TEXT_MIN), Px(MaxW));
  TextW := Max(Px(60), Min(TextW, AMaxWidth - Fixed));
  AWidth := Fixed + TextW;

  X := Px(TIP_ACCENT_W) + Px(TIP_PAD);
  FTileR := Rect(X, Px(TIP_PAD), X + Px(TIP_TILE), Px(TIP_PAD) + Px(TIP_TILE));
  X := FTileR.Right + Px(TIP_GAP);
  Y := Px(TIP_PAD) - Px(2);
  SetTextFont(13, True, TIP_TEXT);
  FTitleR := Rect(X, Y, X, Y);
  if FInfo.Title <> '' then
    FTitleR := Place(FInfo.Title);
  FBodyR := Rect(X, Y, X, Y);
  if FInfo.Body <> '' then
  begin
    if FInfo.Title <> '' then
      Inc(Y, Px(3));
    SetTextFont(12, False, TIP_MUTED);
    FBodyR := Place(FInfo.Body);
  end;
  Y := Max(Y, FTileR.Bottom);
  FSubjectR := Rect(X, Y, X, Y);
  if FInfo.Subject <> '' then
  begin
    { The line above it takes the middle of this space. }
    Inc(Y, Px(15));
    SetTextFont(11, True, TIP_MUTED);
    FSubjectR := Rect(Px(TIP_ACCENT_W) + Px(TIP_PAD), Y, AWidth - Px(TIP_PAD),
      Y + Canvas.TextHeight('Wg'));
    Y := FSubjectR.Bottom;
  end;
  AHeight := Y + Px(TIP_PAD) - Px(2);
  if BidiIsRtl then
  begin
    FTileR := BidiRect(FTileR, AWidth);
    FTitleR := BidiRect(FTitleR, AWidth);
    FBodyR := BidiRect(FBodyR, AWidth);
    FSubjectR := BidiRect(FSubjectR, AWidth);
  end;
end;

procedure TMruIconTip.ShowFor(const AInfo: TMruIconTipInfo; const AAnchor: TRect;
  const AUiFont: string; APpi: Integer);
var
  Mon: TMonitor;
  Work: TRect;
  W, H, X, Y, Below: Integer;
  Cur: TPoint;
  Fade: BOOL;
begin
  FInfo := AInfo;
  FUiFont := AUiFont;
  FPpi := Max(APpi, 96);
  Mon := Screen.MonitorFromPoint(AAnchor.CenterPoint);
  if Assigned(Mon) then
    Work := Mon.WorkareaRect
  else
    Work := Screen.WorkAreaRect;
  HandleNeeded;
  Arrange(Work.Right - Work.Left - Px(8), W, H);
  H := Min(H, Work.Bottom - Work.Top);

  { Under the icon and clear of the pointer; above it when there is no room. }
  Below := AAnchor.Bottom + Px(6);
  if GetCursorPos(Cur) and PtInRect(AAnchor, Cur) then
    Below := Max(Below, Cur.Y + MulDiv(GetSystemMetrics(SM_CYCURSOR), 2, 3));
  Y := Below;
  if Y + H > Work.Bottom then
    Y := AAnchor.Top - Px(6) - H;
  Y := Max(Work.Top, Min(Y, Work.Bottom - H));
  if BidiIsRtl then
    X := AAnchor.Right + Px(TIP_PAD) - W
  else
    X := AAnchor.Left - Px(TIP_PAD);
  X := Max(Work.Left + Px(4), Min(X, Work.Right - W - Px(4)));

  HideTip;
  SetWindowPos(Handle, HWND_TOPMOST, X, Y, W, H, SWP_NOACTIVATE);
  UpdateBoundsRect(Rect(X, Y, X + W, Y + H));
  if Animate and SystemParametersInfo(SPI_GETTOOLTIPANIMATION, 0, @Fade, 0) and Fade then
    AnimateWindow(Handle, 120, AW_BLEND);
  ShowWindow(Handle, SW_SHOWNOACTIVATE);
  Invalidate;
end;

procedure TMruIconTip.HideTip;
begin
  if HandleAllocated then
    ShowWindow(Handle, SW_HIDE);
end;

function TMruIconTip.Showing: Boolean;
begin
  Result := HandleAllocated and IsWindowVisible(Handle);
end;

procedure TMruIconTip.Paint;
var
  R, Bar: TRect;
  Y: Integer;
  S: string;
begin
  R := ClientRect;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := TIP_BACK;
  Canvas.Pen.Color := TIP_BORDER;
  Canvas.Pen.Width := 1;
  Canvas.Rectangle(R);
  Bar := Rect(0, 0, Px(TIP_ACCENT_W), R.Bottom);
  if BidiIsRtl then
    Bar := BidiRect(Bar, R.Right);
  Canvas.Brush.Color := clHighlight;
  Canvas.FillRect(Bar);

  Canvas.Brush.Color := TIP_TILE_BACK;
  Canvas.Pen.Color := TIP_LINE;
  Canvas.RoundRect(FTileR.Left, FTileR.Top, FTileR.Right, FTileR.Bottom, Px(10), Px(10));
  if Assigned(FInfo.Picture) then
    Canvas.Draw(FTileR.Left + (FTileR.Width - FInfo.Picture.Width) div 2,
      FTileR.Top + (FTileR.Height - FInfo.Picture.Height) div 2, FInfo.Picture);
  Canvas.Brush.Style := bsClear;
  if not Assigned(FInfo.Picture) then
  begin
    Canvas.Font.Name := FInfo.GlyphFont;
    Canvas.Font.Charset := DEFAULT_CHARSET;
    Canvas.Font.Style := [];
    Canvas.Font.Height := -Px(18);
    Canvas.Font.Color := FInfo.GlyphColor;
    S := FInfo.Glyph;
    R := FTileR;
    DrawText(Canvas.Handle, PChar(S), 1, R, DT_SINGLELINE or DT_CENTER or DT_VCENTER or DT_NOPREFIX);
  end;

  SetTextFont(13, True, TIP_TEXT);
  R := FTitleR;
  DrawText(Canvas.Handle, PChar(FInfo.Title), Length(FInfo.Title), R,
    TextFlags or DT_WORDBREAK or DT_EDITCONTROL);
  SetTextFont(12, False, TIP_MUTED);
  R := FBodyR;
  DrawText(Canvas.Handle, PChar(FInfo.Body), Length(FInfo.Body), R,
    TextFlags or DT_WORDBREAK or DT_EDITCONTROL);
  if FInfo.Subject <> '' then
  begin
    Y := FSubjectR.Top - Px(7);
    Canvas.Pen.Color := TIP_LINE;
    Canvas.MoveTo(FSubjectR.Left, Y);
    Canvas.LineTo(FSubjectR.Right, Y);
    SetTextFont(11, True, TIP_MUTED);
    R := FSubjectR;
    { A file name keeps its own reading order. }
    DrawText(Canvas.Handle, PChar(FInfo.Subject), Length(FInfo.Subject), R,
      (TextFlags and not DT_RTLREADING) or DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS);
  end;
end;

end.
