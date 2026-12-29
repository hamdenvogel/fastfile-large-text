unit UnitPopupMruList;

{ MRU dropdown: Mais ferramentas search frame + card-styled rows
  (gradient, icon, hover). Shared by recent files, Filter/Grep and Assistente. }

interface

uses
  UnConsts,
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls,
  Buttons, sSpeedButton, sPanel, sBevel, sLabel, sEdit, ExtCtrls,
  sSkinProvider, acAlphaImageList, System.ImageList, Vcl.ImgList, Vcl.Menus, uMruFileOps,
  uMruIconTip;

type
  TMruListPickEvent = procedure(Sender: TObject; const AValue: string;
    AIndex: Integer) of object;
  TMruListPathActionEvent = procedure(Sender: TObject; const APath: string) of object;
  TMruListFileActionEvent = procedure(Sender: TObject; AAction: TMruFileAction;
    const APath: string) of object;
  { Optional picture drawn instead of the default glyph. AItemIndex is the
    index in the original list (the same index OnPick receives). }
  TMruItemIconEvent = procedure(Sender: TObject; ACanvas: TCanvas;
    const ARect: TRect; AItemIndex: Integer) of object;

  { Size on disk of the listed files, filled by a thread: a slow network path must not
    hold the popup. Counted by reference, so it outlives whichever side ends first. }
  IMruFileFacts = interface
    { >= 0 size in bytes; MRU_SIZE_MISSING; MRU_SIZE_UNKNOWN = not checked yet. }
    function SizeOfPath(const APath: string): Int64;
  end;

  TFormPopupMruList = class(TForm)
    sPanel1: TsPanel;
    pnlAccent: TsPanel;
    pnlBody: TsPanel;
    pnlHeader: TsPanel;
    lblHeader: TsLabel;
    pnlSearchRow: TsPanel;
    btnSearchGlyph: TsSpeedButton;
    edtSearch: TsEdit;
    btnClearSearch: TsSpeedButton;
    btnBrowse: TsSpeedButton;
    sBevelHeader: TsBevel;
    lstItems: TListBox;
    sSkinProvider1: TsSkinProvider;
    imgSearchGlyphs: TsCharImageList;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtSearchChange(Sender: TObject);
    procedure edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnSearchGlyphClick(Sender: TObject);
    procedure btnClearSearchClick(Sender: TObject);
    procedure btnBrowseClick(Sender: TObject);
    procedure btnBrowseMouseEnter(Sender: TObject);
    procedure btnBrowseMouseLeave(Sender: TObject);
    procedure lstItemsMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure lstItemsMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure lstItemsMouseLeave(Sender: TObject);
    procedure lstItemsDrawItem(Control: TWinControl; Index: Integer;
      Rect: TRect; State: TOwnerDrawState);
    procedure lstItemsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure WMMruRepopulate(var Msg: TMessage); message WM_USER + 71;
    procedure WMMruClickOutside(var Msg: TMessage); message WM_USER + 72;
    procedure WMMruFactsReady(var Msg: TMessage); message WM_USER + 73;
    procedure WMActivateApp(var Msg: TWMActivateApp); message WM_ACTIVATEAPP;
  private
    FShownTick: Cardinal;
    FAll: TStringList;
    FSubs: TStringList;
    FItemTags: TList;
    FExpanded: Boolean;
    FFilling: Boolean;
    FIgnorePick: Boolean;
    FHotIndex: Integer;
    FHotAction: Integer;
    FOnPick: TMruListPickEvent;
    FOnProperties: TMruListPathActionEvent;
    FOnRemove: TMruListPathActionEvent;
    FOnClearAll: TNotifyEvent;
    FOnBrowse: TNotifyEvent;
    FOnOpenFolder: TMruListPathActionEvent;
    FOnTogglePin: TMruListPathActionEvent;
    FOnFileAction: TMruListFileActionEvent;
    FMenu: TPopupMenu;
    FMenuPath: string;
    FMenuOpen: Boolean;
    FPins: TStringList;
    FFacts: IMruFileFacts;
    FOnItemIcon: TMruItemIconEvent;
    FMoreCaption: string;
    FMoreHint: string;
    FHoldPhase: Integer;
    FHoldTicks: Integer;
    FHoldTimer: TTimer;
    FOpenHold: Boolean;
    FKeepOpenRect: TRect;
    FButtonsWereUp: Boolean;
    FArmedTick: Cardinal;
    FPinnedPos: TPoint;
    FPinnedW, FPinnedH: Integer;
    FGlyphPx: Integer;
    FGlyphLocked: Boolean;
    FOwnerWnd: HWND;
    { Card shown over an icon while the normal hints are off. }
    FIconTip: TMruIconTip;
    FIconTipTimer: TTimer;
    FIconTipFor: string;
    FIconTipGone: Cardinal;
    function IconUnderMouse(out AAction: Integer; out AText: string; out AAnchor: TRect): Boolean;
    procedure ArmIconTip;
    procedure CancelIconTip;
    procedure IconTipTimerTick(Sender: TObject);
    procedure lstItemsMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure InstallClickHook;
    procedure RemoveClickHook;
    procedure HookMouseDown(const APt: TPoint);
    function ScaledPx(ADesignPx: Integer): Integer;
    function UiFontName: string;
    function ItemTag(AIndex: Integer): NativeInt;
    procedure AddItemTagged(const ACaption: string; ATag: NativeInt);
    procedure StyleSearchBox;
    procedure ApplySearchCue;
    procedure UpdateClearSearchBtn;
    procedure ClearSearchText;
    procedure PopulateList;
    procedure PickIndex(AIndex: Integer);
    function LooksLikeFilePath(const S: string): Boolean;
    function MoreRowCaption: string;
    function MoreRowHint: string;
    procedure ApplyItemHint(AIndex: Integer; AAction: Integer = 0);
    procedure InvalidateListRow(AIndex: Integer);
    function FileRowActionsVisible: Boolean;
    function IconSize: Integer;
    procedure DrawMruGlyph(ACanvas: TCanvas; X, Y, AIndex: Integer);
    function ActionShown(AAction: Integer; const ACard: TRect; AIsPath: Boolean): Boolean;
    function ActionIconRect(AAction: Integer; const ACard: TRect; AIsPath: Boolean): TRect;
    function IsFileList: Boolean;
    function IsPinned(const APath: string): Boolean;
    function TypedPath: string;
    function FileFactsText(const APath, ALastOpened: string; AWithDate: Boolean): string;
    procedure LoadFileFacts;
    procedure TogglePin(AAllIndex: Integer);
    function RowActionAt(X, Y: Integer; out AIndex: Integer): Integer;
    procedure DropPathFromList(const APath: string; ANotifyRemove: Boolean);
    procedure ShowRowMenu(AIndex: Integer; const AScreenPos: TPoint);
    procedure RowMenuClick(Sender: TObject);
    procedure RunFileAction(AAction: TMruFileAction; const APath: string);
    function RunShortcut(AKey: Word; AShift: TShiftState): Boolean;
    procedure RunRowAction(AIndex, AAction: Integer);
    function ForegroundIsSelf: Boolean;
    function ForegroundIsApp: Boolean;
    procedure SetPopupCloseLocked(ALock: Boolean);
    procedure LockCloseUntilMouseIdle;
    procedure PlaceAndShowStandalone(const AScreenPos: TPoint);
    procedure PinToScreenPos;
    function ScreenPointInPopup(const APt: TPoint): Boolean;
    function MouseButtonsDown: Boolean;
    procedure HoldTimerTick(Sender: TObject);
    procedure CreateParams(var Params: TCreateParams); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure LoadList(const ATitle, AMoreCaption: string; AItems: TStrings;
      const AMoreHint: string = ''; ADescriptions: TStrings = nil);
    function SubtitleOf(AAllIndex: Integer): string;
    procedure PrepareLayout(AWidth: Integer);
    procedure FocusSearch;
    procedure ClosePopup(AnimationAllowed: Boolean = False);
    procedure HideOnAppDeactivate;
    { What the card says about one icon (MRU_ACT_*) of the row AText. }
    function IconTipInfo(AAction: Integer; const AText: string): TMruIconTipInfo;
    property OnPick: TMruListPickEvent read FOnPick write FOnPick;
    property OnProperties: TMruListPathActionEvent read FOnProperties write FOnProperties;
    property OnRemove: TMruListPathActionEvent read FOnRemove write FOnRemove;
    property OnClearAll: TNotifyEvent read FOnClearAll write FOnClearAll;
    property OnBrowse: TNotifyEvent read FOnBrowse write FOnBrowse;
    property OnOpenFolder: TMruListPathActionEvent read FOnOpenFolder write FOnOpenFolder;
    { Assigned = list of files: pin, size, last opening and typed path. }
    property OnTogglePin: TMruListPathActionEvent read FOnTogglePin write FOnTogglePin;
    { Assigned = menu of operations and "Talk to AI" in each file. }
    property OnFileAction: TMruListFileActionEvent read FOnFileAction write FOnFileAction;
  end;

procedure ShowMruListPopup(AOwner: TComponent; const ATitle, AMoreCaption: string;
  AItems: TStrings; AWidth: Integer; const AScreenPos: TPoint;
  AOnPick: TMruListPickEvent; const AMoreHint: string = '';
  AOnProperties: TMruListPathActionEvent = nil;
  AOnRemove: TMruListPathActionEvent = nil;
  AKeepOpen: TWinControl = nil;
  AOnClearAll: TNotifyEvent = nil;
  AOwnerWnd: HWND = 0;
  ADescriptions: TStrings = nil;
  AOnItemIcon: TMruItemIconEvent = nil;
  AOnBrowse: TNotifyEvent = nil;
  AOnOpenFolder: TMruListPathActionEvent = nil;
  AOnTogglePin: TMruListPathActionEvent = nil;
  APinned: TStrings = nil;
  AOnFileAction: TMruListFileActionEvent = nil);

{ Frees the shared popup when its window owner is AOwnerWnd.
  A modal dialog must call this before its own window is destroyed. }
procedure ReleaseMruListPopup(AOwnerWnd: HWND);

var
  FormPopupMruList: TFormPopupMruList;
  { False when the user turned all hints off in the menu. }
  MruIconTipsAllowed: Boolean = True;

implementation

{$R *.dfm}

uses
  Math, uI18n, uMruFind, sSkinManager, uFastFileMsgDlg, uBidiLayout, uDiskSpaceCheck;

const
  MRU_SIZE_UNKNOWN = -2;
  MRU_SIZE_MISSING = -1;
  MRU_TITLE_H = 26;
  MRU_SEARCH_H = 28;
  MRU_HEADER_PAD = 4;
  MRU_HEADER_H = MRU_TITLE_H + MRU_SEARCH_H + MRU_HEADER_PAD;
  MRU_HEADER_SEP_H = 10;
  MRU_BODY_PAD = 12;
  MRU_ACCENT_W = 5;
  MRU_VISIBLE = 10;
  MRU_MAX_ROWS = 10;
  MRU_ROW_H = 40;
  MRU_GRAD_TOP = $00FFF8F2;
  MRU_GRAD_BOT = $00F4E6D6;
  MRU_GRAD_SEL_TOP = $00FFEAD8;
  MRU_GRAD_SEL_BOT = $00F0D4BC;
  MRU_GRAD_BORDER = $00E2D0BC;
  MRU_GRAD_SEL_BORDER = $00D0B898;
  MRU_TEXT = $00201810;
  MRU_MUTED = $00665C52;
  MRU_SURFACE = $00F3F0EB;
  MRU_ACT_NONE = 0;
  MRU_ACT_PROPS = 1;
  MRU_ACT_REMOVE = 2;
  MRU_ACT_FOLDER = 3;
  MRU_ACT_PIN = 4;
  MRU_ACT_AI = 5;
  MRU_ACT_MORE = 6;
  { The folder button beside the search box, not a row icon. }
  MRU_ACT_BROWSE = 7;
  { From the outer edge of the row to the text. }
  MRU_ACT_ORDER: array[0..5] of Integer = (MRU_ACT_REMOVE, MRU_ACT_PROPS, MRU_ACT_FOLDER, MRU_ACT_PIN,
    MRU_ACT_AI, MRU_ACT_MORE);
  { Narrower than this, the folder and the AI are only in the menu. }
  MRU_FOLDER_MIN_W = 360;
  { Row menu entries that are not a TMruFileAction. }
  MRU_MENU_PIN = 100;
  MRU_MENU_PROPS = 101;
  MRU_MENU_REMOVE = 102;
  GLYPH_PROPS = 6;
  GLYPH_REMOVE = 7;
  GLYPH_BROWSE = 8;
  GLYPH_BROWSE_HOT = 9;
  GLYPH_PIN = 10;
  GLYPH_PINNED = 11;
  GLYPH_FOLDER = 12;
  GLYPH_MISSING = 13;
  GLYPH_ROW_MORE = 14;
  GLYPH_AI = 15;
  EM_SETCUEBANNER = $1501;
  { Pointer resting on an icon before its card opens. }
  ICON_TIP_DELAY = 2000;
  { Going from one card to the icon beside it. }
  ICON_TIP_NEXT_DELAY = 350;
  ICON_TIP_NEXT_WINDOW = 700;
  ICON_TIP_WATCH = 100;
  WM_MRU_CLICK_OUTSIDE = WM_USER + 72;
  WM_MRU_FACTS_READY = WM_USER + 73;

var
  GMruPendingOwnerWnd: HWND = 0;
  { Thread mouse hook: a quick click falls between two polls of the hold timer and was missed. }
  GMruClickHook: HHOOK = 0;
  GMruClickOwner: TFormPopupMruList = nil;

type
  TMruFileFacts = class(TInterfacedObject, IMruFileFacts)
  private
    FPaths: TArray<string>;
    FSizes: TArray<Int64>;
  public
    constructor Create(APaths: TStrings);
    function SizeOfPath(const APath: string): Int64;
    procedure Measure(AIndex: Integer);
    function Count: Integer;
  end;

constructor TMruFileFacts.Create(APaths: TStrings);
var
  I: Integer;
begin
  inherited Create;
  FPaths := APaths.ToStringArray;
  SetLength(FSizes, Length(FPaths));
  for I := 0 to High(FSizes) do
    FSizes[I] := MRU_SIZE_UNKNOWN;
end;

function TMruFileFacts.Count: Integer;
begin
  Result := Length(FPaths);
end;

function TMruFileFacts.SizeOfPath(const APath: string): Int64;
var
  I: Integer;
begin
  for I := 0 to High(FPaths) do
    if SameText(FPaths[I], APath) then
      Exit(FSizes[I]);
  Result := MRU_SIZE_UNKNOWN;
end;

procedure TMruFileFacts.Measure(AIndex: Integer);
var
  Data: TWin32FileAttributeData;
  Size: Int64;
begin
  if GetFileAttributesEx(PChar(FPaths[AIndex]), GetFileExInfoStandard, @Data) then
    Size := (Int64(Data.nFileSizeHigh) shl 32) or Int64(Data.nFileSizeLow)
  else
    case GetLastError of
      ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND: Size := MRU_SIZE_MISSING;
    else
      Size := MRU_SIZE_UNKNOWN; { no access or network down: nothing to state }
    end;
  FSizes[AIndex] := Size;
end;

procedure StartMeasuringFiles(AFacts: TMruFileFacts; const AKeep: IMruFileFacts; AWnd: HWND);
begin
  TThread.CreateAnonymousThread(
    procedure
    var
      I: Integer;
      Keep: IMruFileFacts;
    begin
      Keep := AKeep;
      for I := 0 to AFacts.Count - 1 do
      begin
        if not IsWindow(AWnd) then Exit;
        AFacts.Measure(I);
        PostMessage(AWnd, WM_MRU_FACTS_READY, 0, 0);
      end;
    end).Start;
end;

function MruClickHookProc(nCode: Integer; wParam: WPARAM; lParam: LPARAM): LRESULT; stdcall;
begin
  if (nCode = HC_ACTION) and Assigned(GMruClickOwner) then
    case wParam of
      WM_LBUTTONDOWN, WM_RBUTTONDOWN, WM_MBUTTONDOWN,
      WM_NCLBUTTONDOWN, WM_NCRBUTTONDOWN, WM_NCMBUTTONDOWN:
        GMruClickOwner.HookMouseDown(PMouseHookStruct(lParam)^.pt);
    end;
  Result := CallNextHookEx(GMruClickHook, nCode, wParam, lParam);
end;

procedure TFormPopupMruList.InstallClickHook;
begin
  GMruClickOwner := Self;
  if GMruClickHook = 0 then
    GMruClickHook := SetWindowsHookEx(WH_MOUSE, @MruClickHookProc, 0, GetCurrentThreadId);
end;

procedure TFormPopupMruList.RemoveClickHook;
begin
  if GMruClickOwner <> Self then Exit;
  GMruClickOwner := nil;
  if GMruClickHook <> 0 then
  begin
    UnhookWindowsHookEx(GMruClickHook);
    GMruClickHook := 0;
  end;
end;

procedure TFormPopupMruList.HookMouseDown(const APt: TPoint);
begin
  if (csDestroying in ComponentState) or not Visible or not HandleAllocated then Exit;
  if (FHoldPhase <> 0) or FMenuOpen or (GetTickCount - FShownTick < 300) then Exit;
  { A modal box opened from the popup (e.g. "Clear all" confirmation) disables the main form. }
  if Assigned(Application.MainForm) and Application.MainForm.HandleAllocated and
     not IsWindowEnabled(Application.MainForm.Handle) then Exit;
  if ScreenPointInPopup(APt) then Exit;
  PostMessage(Handle, WM_MRU_CLICK_OUTSIDE, 0, 0);
end;

procedure TFormPopupMruList.WMMruClickOutside(var Msg: TMessage);
begin
  if Visible and (FHoldPhase = 0) and not FMenuOpen then
    ClosePopup(False);
end;

procedure TFormPopupMruList.WMMruFactsReady(var Msg: TMessage);
begin
  if Visible and Assigned(lstItems) then
    lstItems.Invalidate;
end;

procedure TFormPopupMruList.LoadFileFacts;
var
  Facts: TMruFileFacts;
begin
  if not IsFileList then Exit;
  Facts := TMruFileFacts.Create(FAll);
  FFacts := Facts;
  StartMeasuringFiles(Facts, FFacts, Handle);
end;

function TFormPopupMruList.IsFileList: Boolean;
begin
  Result := Assigned(FOnTogglePin);
end;

function TFormPopupMruList.IsPinned(const APath: string): Boolean;
var
  I: Integer;
begin
  for I := 0 to FPins.Count - 1 do
    if SameText(FPins[I], APath) then
      Exit(True);
  Result := False;
end;

{ Full path typed or pasted in the search box that is not one of the rows. }
function TFormPopupMruList.TypedPath: string;
var
  I: Integer;
begin
  Result := '';
  if not IsFileList or not Assigned(edtSearch) then Exit;
  Result := Trim(StringReplace(edtSearch.Text, '"', '', [rfReplaceAll]));
  if (Length(Result) < 4) or not LooksLikeFilePath(Result) or
     (ExtractFileName(Result) = '') then
    Exit('');
  for I := 0 to FAll.Count - 1 do
    if SameText(FAll[I], Result) then
      Exit('');
end;

function TFormPopupMruList.FileFactsText(const APath, ALastOpened: string; AWithDate: Boolean): string;
var
  Size: Int64;
begin
  Result := '';
  if not Assigned(FFacts) then Exit;
  Size := FFacts.SizeOfPath(APath);
  if Size = MRU_SIZE_MISSING then
    Exit(TrText('File not found.'));
  if Size >= 0 then
  begin
    Result := FormatByteSize(Size);
    { "100 B" would be drawn as "B 100". }
    if BidiIsRtl then
      Result := #$200E + Result;
  end;
  if AWithDate and (Trim(ALastOpened) <> '') then
  begin
    if Result <> '' then
      Result := Result + '   ';
    { After Arabic or Hebrew text the digits of the date would be reordered. }
    if BidiIsRtl then
      Result := Result + #$200E;
    Result := Result + Trim(ALastOpened);
  end;
end;

{ The row moves right after the other pinned ones. }
procedure TFormPopupMruList.TogglePin(AAllIndex: Integer);
var
  Path, Sub: string;
  I, Dest: Integer;
begin
  Path := FAll[AAllIndex];
  Sub := SubtitleOf(AAllIndex);
  FOnTogglePin(Self, Path);
  if IsPinned(Path) then
  begin
    for I := FPins.Count - 1 downto 0 do
      if SameText(FPins[I], Path) then
        FPins.Delete(I);
  end
  else
    FPins.Add(Path);
  FAll.Delete(AAllIndex);
  if AAllIndex < FSubs.Count then
    FSubs.Delete(AAllIndex);
  Dest := 0;
  while (Dest < FAll.Count) and IsPinned(FAll[Dest]) do
    Inc(Dest);
  FAll.Insert(Dest, Path);
  if FSubs.Count >= Dest then
    FSubs.Insert(Dest, Sub);
  PopulateList;
end;

procedure PaintMruRowGradient(ACanvas: TCanvas; const R: TRect; ASelected: Boolean);
var
  V: array[0..1] of TTriVertex;
  GR: TGradientRect;
  C1, C2, Border: TColor;
  Rgn: HRGN;

  procedure FillVertex(var Vert: TTriVertex; AX, AY: Integer; AColor: TColor);
  var
    RGB: COLORREF;
  begin
    RGB := ColorToRGB(AColor);
    Vert.X := AX;
    Vert.Y := AY;
    Vert.Red := GetRValue(RGB) shl 8;
    Vert.Green := GetGValue(RGB) shl 8;
    Vert.Blue := GetBValue(RGB) shl 8;
    Vert.Alpha := 0;
  end;

begin
  if (R.Right <= R.Left) or (R.Bottom <= R.Top) then Exit;
  if ASelected then
  begin
    C1 := MRU_GRAD_SEL_TOP;
    C2 := MRU_GRAD_SEL_BOT;
    Border := MRU_GRAD_SEL_BORDER;
  end
  else
  begin
    C1 := MRU_GRAD_TOP;
    C2 := MRU_GRAD_BOT;
    Border := MRU_GRAD_BORDER;
  end;
  FillVertex(V[0], R.Left, R.Top, C1);
  FillVertex(V[1], R.Right, R.Bottom, C2);
  GR.UpperLeft := 0;
  GR.LowerRight := 1;
  Rgn := CreateRoundRectRgn(R.Left, R.Top, R.Right + 1, R.Bottom + 1, 8, 8);
  try
    SelectClipRgn(ACanvas.Handle, Rgn);
    GradientFill(ACanvas.Handle, @V[0], 2, @GR, 1, GRADIENT_FILL_RECT_V);
    SelectClipRgn(ACanvas.Handle, 0);
  finally
    DeleteObject(Rgn);
  end;
  ACanvas.Pen.Color := Border;
  ACanvas.Pen.Width := 1;
  ACanvas.Brush.Style := bsClear;
  ACanvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, 8, 8);
end;

constructor TFormPopupMruList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  { Sem borda estendida: a janela visivel fica no retangulo que ancoramos no campo. }
  if Assigned(sSkinProvider1) then
    sSkinProvider1.AllowExtBorders := False;
  FAll := TStringList.Create;
  FSubs := TStringList.Create;
  FPins := TStringList.Create;
  FItemTags := TList.Create;
  FMoreCaption := '...';
  FIgnorePick := False;
  FHotIndex := -1;
  FHotAction := MRU_ACT_NONE;
  FHoldPhase := 0;
  FHoldTicks := 0;
  FOpenHold := False;
  FButtonsWereUp := False;
  FArmedTick := 0;
  FKeepOpenRect := Rect(0, 0, 0, 0);
  FGlyphPx := 16;
  FGlyphLocked := False;
  FHoldTimer := TTimer.Create(Self);
  { Owner-draw already places the icon and the label. A right-to-left list box
    would also mirror the canvas and park the scrollbar on the left, which
    clips Arabic and Hebrew glyphs. }
  BidiKeepLtr(lstItems);
  FHoldTimer.Enabled := False;
  FHoldTimer.Interval := 100;
  FHoldTimer.OnTimer := HoldTimerTick;
  if Assigned(lstItems) then
  begin
    lstItems.OnMouseLeave := lstItemsMouseLeave;
    lstItems.OnMouseDown := lstItemsMouseDown;
  end;
  FIconTipTimer := TTimer.Create(Self);
  FIconTipTimer.Enabled := False;
  FIconTipTimer.OnTimer := IconTipTimerTick;
end;

destructor TFormPopupMruList.Destroy;
begin
  { The owner (a modal dialog) may free this form without going through FreeAndNil. }
  if FormPopupMruList = Self then
    FormPopupMruList := nil;
  RemoveClickHook;
  CancelIconTip;
  if Assigned(FHoldTimer) then
    FHoldTimer.Enabled := False;
  FHoldPhase := 0;
  FOpenHold := False;
  FreeAndNil(FItemTags);
  FreeAndNil(FSubs);
  FreeAndNil(FPins);
  FreeAndNil(FAll);
  inherited;
end;

function TFormPopupMruList.UiFontName: string;
begin
  if Screen.Fonts.IndexOf(FONT_SEGOE_UI) >= 0 then
    Result := FONT_SEGOE_UI
  else if Assigned(Application.MainForm) and (Trim(Application.MainForm.Font.Name) <> '') then
    Result := Application.MainForm.Font.Name
  else
    Result := FONT_TAHOMA;
end;

function TFormPopupMruList.ScaledPx(ADesignPx: Integer): Integer;
var
  PPI: Integer;
begin
  PPI := 96;
  if Assigned(sSkinProvider1) and (sSkinProvider1.SkinData.CurrentPPI > 0) then
    PPI := sSkinProvider1.SkinData.CurrentPPI;
  if PPI = 96 then
    Result := ADesignPx
  else
    Result := MulDiv(ADesignPx, PPI, 96);
end;

function TFormPopupMruList.ForegroundIsSelf: Boolean;
var
  Fg: HWND;
begin
  Result := False;
  if not HandleAllocated then Exit;
  Fg := GetForegroundWindow;
  Result := (Fg <> 0) and ((Fg = Handle) or IsChild(Handle, Fg));
end;

function TFormPopupMruList.ForegroundIsApp: Boolean;
var
  Fg, Main: HWND;
begin
  if ForegroundIsSelf then
  begin
    Result := True;
    Exit;
  end;
  Result := False;
  Fg := GetForegroundWindow;
  if Fg = 0 then Exit;
  if Assigned(Application.MainForm) and Application.MainForm.HandleAllocated then
  begin
    Main := Application.MainForm.Handle;
    Result := (Fg = Main) or IsChild(Main, Fg);
  end;
end;

procedure TFormPopupMruList.SetPopupCloseLocked(ALock: Boolean);
begin
  { Properties dialog: ignore click-outside until that window is done.
    Do not disable the timer — it also owns click-outside after open. }
  if ALock then
  begin
    FHoldPhase := 1;
    FHoldTicks := 0;
  end
  else
  begin
    FHoldPhase := 0;
    FHoldTicks := 0;
  end;
  if Assigned(FHoldTimer) and Visible then
    FHoldTimer.Enabled := True;
end;

procedure TFormPopupMruList.LockCloseUntilMouseIdle;
begin
  FOpenHold := True;
  FHoldTicks := 0;
  if Assigned(FHoldTimer) then
    FHoldTimer.Enabled := True;
end;

function TFormPopupMruList.MouseButtonsDown: Boolean;
begin
  Result := (GetAsyncKeyState(VK_LBUTTON) < 0) or (GetAsyncKeyState(VK_RBUTTON) < 0);
end;

function TFormPopupMruList.ScreenPointInPopup(const APt: TPoint): Boolean;
var
  Wnd: HWND;
begin
  Result := (not IsRectEmpty(FKeepOpenRect)) and PtInRect(FKeepOpenRect, APt);
  if Result then Exit;
  Result := PtInRect(BoundsRect, APt);
  if Result then Exit;
  Wnd := WindowFromPoint(APt);
  Result := (Wnd <> 0) and HandleAllocated and
    ((Wnd = Handle) or IsChild(Handle, Wnd));
end;

procedure TFormPopupMruList.CreateParams(var Params: TCreateParams);
begin
  inherited CreateParams(Params);
  Params.ExStyle := Params.ExStyle or WS_EX_TOOLWINDOW;
  Params.Style := Params.Style and not WS_CHILD;
  if FOwnerWnd = 0 then
    FOwnerWnd := GMruPendingOwnerWnd;
  { Dialogo modal: o popup tem de pertencer ao dialogo, senao ativa-lo traz o form
    principal para a frente e o dialogo fica escondido atras dele. }
  if (FOwnerWnd <> 0) and IsWindow(FOwnerWnd) then
    Params.WndParent := FOwnerWnd
  else if Assigned(Application.MainForm) and Application.MainForm.HandleAllocated then
    Params.WndParent := Application.MainForm.Handle
  else if Application.Handle <> 0 then
    Params.WndParent := Application.Handle;
end;

procedure TFormPopupMruList.PinToScreenPos;
var
  R, Visual: TRect;
  dx, dy: Integer;
begin
  if not HandleAllocated then Exit;
  SetWindowPos(Handle, HWND_TOPMOST, FPinnedPos.X, FPinnedPos.Y, FPinnedW, FPinnedH,
    SWP_NOACTIVATE or SWP_SHOWWINDOW);
  GetWindowRect(Handle, R);
  Visual := R;
  if Assigned(sSkinProvider1) and Assigned(sSkinProvider1.BorderForm) and
     Assigned(sSkinProvider1.BorderForm.AForm) and
     sSkinProvider1.BorderForm.AForm.HandleAllocated then
  begin
    GetWindowRect(sSkinProvider1.BorderForm.AForm.Handle, Visual);
    Inc(Visual.Left, sSkinProvider1.BorderForm.OffsetX);
    Inc(Visual.Top, sSkinProvider1.BorderForm.OffsetY);
  end;
  dx := FPinnedPos.X - Visual.Left;
  dy := FPinnedPos.Y - Visual.Top;
  if (dx <> 0) or (dy <> 0) then
    SetWindowPos(Handle, HWND_TOPMOST, R.Left + dx, R.Top + dy, FPinnedW, FPinnedH,
      SWP_NOACTIVATE or SWP_SHOWWINDOW);
end;

procedure TFormPopupMruList.PlaceAndShowStandalone(const AScreenPos: TPoint);
var
  R: TRect;
  X, Y, W, H: Integer;
  Mon: TMonitor;
begin
  { Own Show — not AlphaControls ShowPopupForm. Do not set PopupParent after
    SetBounds: VCL RecreateWnd resets the form to DFM Left=0,Top=0. }
  W := Width;
  H := Height;
  Mon := Screen.MonitorFromPoint(AScreenPos);
  if Assigned(Mon) then
    R := Mon.WorkareaRect
  else
    R := Screen.WorkAreaRect;
  X := AScreenPos.X;
  Y := AScreenPos.Y;
  if (X = 0) and (Y = 0) then
  begin
    X := R.Left + 8;
    Y := R.Top + 8;
  end;
  if Y + H > R.Bottom then
    Y := AScreenPos.Y - H;
  if Y < R.Top then
    Y := R.Top;
  if X + W > R.Right then
    X := R.Right - W;
  if X < R.Left then
    X := R.Left;
  FPinnedPos := Point(X, Y);
  FPinnedW := W;
  FPinnedH := H;
  FormStyle := fsStayOnTop;
  HandleNeeded;
  SetBounds(X, Y, W, H);
  FButtonsWereUp := False;
  FArmedTick := GetTickCount + 700;
  FShownTick := GetTickCount;
  Show;
  PinToScreenPos;
  LockCloseUntilMouseIdle;
  InstallClickHook;
end;

procedure TFormPopupMruList.HoldTimerTick(Sender: TObject);
var
  Pt: TPoint;
begin
  if csDestroying in ComponentState then
  begin
    FOpenHold := False;
    if Assigned(FHoldTimer) then
      FHoldTimer.Enabled := False;
    Exit;
  end;
  if not Visible then
  begin
    FOpenHold := False;
    if Assigned(FHoldTimer) then
      FHoldTimer.Enabled := False;
    Exit;
  end;
  if FOpenHold then
  begin
    if MouseButtonsDown then
      Exit;
    Inc(FHoldTicks);
    if FHoldTicks >= 5 then
    begin
      FOpenHold := False;
      FButtonsWereUp := True;
      FArmedTick := GetTickCount + 400;
      PinToScreenPos;
      FocusSearch;
    end;
    Exit;
  end;
  if FHoldPhase = 1 then
  begin
    Inc(FHoldTicks);
    { Wait until Properties (or another external window) takes focus. }
    if (not Application.Active) or (not ForegroundIsApp) then
    begin
      FHoldPhase := 2;
      FHoldTicks := 0;
    end
    else if FHoldTicks >= 25 then
      SetPopupCloseLocked(False);
  end
  else if FHoldPhase = 2 then
  begin
    if Application.Active and ForegroundIsApp then
    begin
      SetPopupCloseLocked(False);
      if Visible and Assigned(edtSearch) and edtSearch.CanFocus then
      begin
        SetForegroundWindow(Handle);
        FocusSearch;
      end;
    end;
  end
  else
  begin
    if FMenuOpen or (GetTickCount < FArmedTick) then
      Exit;
    if not MouseButtonsDown then
    begin
      FButtonsWereUp := True;
      Exit;
    end;
    if not FButtonsWereUp then
      Exit;
    GetCursorPos(Pt);
    if ScreenPointInPopup(Pt) then
      Exit;
    FButtonsWereUp := False;
    ClosePopup(False);
  end;
end;

procedure TFormPopupMruList.WMActivateApp(var Msg: TWMActivateApp);
begin
  inherited;
  if not Msg.Active then
    HideOnAppDeactivate;
end;

procedure TFormPopupMruList.HideOnAppDeactivate;
begin
  if (csDestroying in ComponentState) or (not Visible) then Exit;
  { Propriedades do arquivo abre outra janela de proposito; a lista fica. }
  if FHoldPhase <> 0 then Exit;
  if HandleAllocated then
    SetWindowPos(Handle, HWND_NOTOPMOST, 0, 0, 0, 0,
      SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
  ClosePopup(False);
end;

procedure TFormPopupMruList.ClosePopup(AnimationAllowed: Boolean = False);
begin
  RemoveClickHook;
  CancelIconTip;
  FOpenHold := False;
  FHoldPhase := 0;
  if Assigned(FHoldTimer) then
    FHoldTimer.Enabled := False;
  if not AnimationAllowed then
  begin
    sSkinProvider1.AllowAnimation := False;
    Close;
    sSkinProvider1.AllowAnimation := True;
  end
  else
    Close;
end;

procedure TFormPopupMruList.FocusSearch;
begin
  if Assigned(edtSearch) and edtSearch.CanFocus then
    edtSearch.SetFocus;
end;

procedure TFormPopupMruList.ApplySearchCue;
var
  Cue: WideString;
begin
  if not Assigned(edtSearch) or (not edtSearch.HandleAllocated) then Exit;
  Cue := WideString(TrText('MRU.FindHint'));
  SendMessageW(edtSearch.Handle, EM_SETCUEBANNER, 1, LPARAM(PWideChar(Cue)));
end;

procedure TFormPopupMruList.UpdateClearSearchBtn;
begin
  if not Assigned(btnClearSearch) then Exit;
  btnClearSearch.Visible := Assigned(edtSearch) and (Trim(edtSearch.Text) <> '');
end;

procedure TFormPopupMruList.ClearSearchText;
begin
  if not Assigned(edtSearch) then Exit;
  edtSearch.Text := '';
  FExpanded := False;
  UpdateClearSearchBtn;
  PopulateList;
  ApplySearchCue;
  FocusSearch;
end;

procedure TFormPopupMruList.StyleSearchBox;
begin
  if Assigned(pnlSearchRow) then
  begin
    pnlSearchRow.Align := alTop;
    pnlSearchRow.Height := ScaledPx(MRU_SEARCH_H);
    pnlSearchRow.BorderWidth := ScaledPx(3);
    pnlSearchRow.ParentBackground := False;
    pnlSearchRow.ParentColor := False;
    pnlSearchRow.Color := clWindow;
    try
      pnlSearchRow.SkinData.SkinSection := 'TRANSPARENT';
      pnlSearchRow.SkinData.CustomColor := True;
    except
    end;
  end;

  if Assigned(btnSearchGlyph) then
  begin
    btnSearchGlyph.Width := ScaledPx(22);
    btnSearchGlyph.Height := ScaledPx(MRU_SEARCH_H) - ScaledPx(6);
    btnSearchGlyph.Flat := True;
    btnSearchGlyph.Caption := '';
    btnSearchGlyph.Margin := 0;
    btnSearchGlyph.Spacing := 0;
    btnSearchGlyph.ShowHint := True;
    btnSearchGlyph.Hint := TrText('MRU.FindHint');
    if Assigned(imgSearchGlyphs) then
    begin
      btnSearchGlyph.Images := imgSearchGlyphs;
      btnSearchGlyph.ImageIndex := 0;
    end;
    try
      btnSearchGlyph.SkinData.SkinSection := 'TRANSPARENT';
      btnSearchGlyph.Blend := 0;
      btnSearchGlyph.Reflected := False;
    except
    end;
  end;

  if Assigned(btnClearSearch) then
  begin
    btnClearSearch.Width := ScaledPx(22);
    btnClearSearch.Height := ScaledPx(MRU_SEARCH_H) - ScaledPx(6);
    btnClearSearch.Flat := True;
    btnClearSearch.Caption := '';
    btnClearSearch.Margin := 0;
    btnClearSearch.Spacing := 0;
    btnClearSearch.ShowHint := True;
    btnClearSearch.Hint := TrText('MRU.ClearFind');
    if Assigned(imgSearchGlyphs) then
    begin
      btnClearSearch.Images := imgSearchGlyphs;
      btnClearSearch.ImageIndex := 1;
    end;
    try
      btnClearSearch.SkinData.SkinSection := 'TRANSPARENT';
      btnClearSearch.Blend := 0;
      btnClearSearch.Reflected := False;
    except
    end;
  end;

  if Assigned(btnBrowse) then
  begin
    btnBrowse.Width := ScaledPx(34);
    btnBrowse.Height := ScaledPx(MRU_SEARCH_H) - ScaledPx(4);
    btnBrowse.Flat := True;
    btnBrowse.Caption := '';
    btnBrowse.Margin := 0;
    btnBrowse.Spacing := 0;
    btnBrowse.ShowHint := True;
    btnBrowse.ParentShowHint := False;
    btnBrowse.Hint := TrText('MRU.OpenNewFile');
    btnBrowse.Cursor := crHandPoint;
    btnBrowse.Visible := Assigned(FOnBrowse);
    btnBrowse.OnMouseEnter := btnBrowseMouseEnter;
    btnBrowse.OnMouseLeave := btnBrowseMouseLeave;
    if Assigned(imgSearchGlyphs) then
    begin
      btnBrowse.Images := imgSearchGlyphs;
      btnBrowse.ImageIndex := GLYPH_BROWSE;
    end;
    try
      btnBrowse.SkinData.SkinSection := 'TOOLBUTTON';
      btnBrowse.Blend := 0;
      btnBrowse.Reflected := False;
    except
    end;
  end;

  if Assigned(edtSearch) then
  begin
    edtSearch.ParentFont := False;
    edtSearch.Font.Name := UiFontName;
    edtSearch.Font.Height := ScaledPx(-12);
    edtSearch.Font.Color := clWindowText;
    edtSearch.Visible := True;
    try
      edtSearch.SkinData.SkinSection := 'TRANSPARENT';
      edtSearch.BoundLabel.Active := False;
    except
    end;
  end;

  UpdateClearSearchBtn;
  ApplySearchCue;
end;

function TFormPopupMruList.SubtitleOf(AAllIndex: Integer): string;
begin
  Result := '';
  if (AAllIndex >= 0) and Assigned(FSubs) and (AAllIndex < FSubs.Count) then
    Result := FSubs[AAllIndex];
end;

procedure TFormPopupMruList.LoadList(const ATitle, AMoreCaption: string; AItems: TStrings;
  const AMoreHint: string; ADescriptions: TStrings);
var
  I: Integer;
begin
  if Assigned(lblHeader) then
    lblHeader.Caption := ATitle;
  FMoreCaption := Trim(AMoreCaption);
  if FMoreCaption = '' then
    FMoreCaption := '...';
  FMoreHint := Trim(AMoreHint);
  FAll.Clear;
  FSubs.Clear;
  if Assigned(AItems) then
    FAll.Assign(AItems);
  if Assigned(ADescriptions) then
    for I := 0 to FAll.Count - 1 do
      if I < ADescriptions.Count then
        FSubs.Add(ADescriptions[I])
      else
        FSubs.Add('');
  FExpanded := False;
  if Assigned(edtSearch) then
    edtSearch.Text := '';
  PopulateList;
end;

procedure TFormPopupMruList.AddItemTagged(const ACaption: string; ATag: NativeInt);
begin
  { Do not use TListBox.Items.Objects: LB_SETITEMDATA(-1) is LB_ERR, and
    reading Objects[10] on the "..." row raises EStringListError (10). }
  lstItems.Items.Add(ACaption);
  FItemTags.Add(Pointer(ATag));
end;

function TFormPopupMruList.ItemTag(AIndex: Integer): NativeInt;
begin
  if (AIndex < 0) or (AIndex >= FItemTags.Count) then
  begin
    Result := MRU_OBJ_NONE;
    Exit;
  end;
  Result := NativeInt(FItemTags[AIndex]);
end;

procedure TFormPopupMruList.PopulateList;
var
  I, VisibleN: Integer;
  Needle: string;
  AnyMatch: Boolean;
begin
  if not Assigned(lstItems) then Exit;
  Needle := '';
  if Assigned(edtSearch) then
    Needle := Trim(edtSearch.Text);
  FFilling := True;
  FHotIndex := -1;
  FHotAction := MRU_ACT_NONE;
  try
    lstItems.ItemIndex := -1;
    if lstItems.HandleAllocated then
      SendMessage(lstItems.Handle, LB_SETCURSEL, WPARAM(NativeInt(-1)), 0);
    FItemTags.Clear;
    lstItems.Items.BeginUpdate;
    try
      lstItems.Items.Clear;
      if Needle <> '' then
      begin
        AnyMatch := TypedPath <> '';
        if AnyMatch then
          AddItemTagged(TypedPath, MRU_OBJ_TYPED);
        for I := 0 to FAll.Count - 1 do
          if MruTextMatches(FAll[I], Needle) or
             MruTextMatches(ExtractFileName(FAll[I]), Needle) or
             MruTextMatches(SubtitleOf(I), Needle) then
          begin
            AddItemTagged(FAll[I], I);
            AnyMatch := True;
          end;
        if not AnyMatch then
          AddItemTagged(MruFindNoMatchCaption, MRU_OBJ_NONE);
      end
      else if FExpanded and (FAll.Count > MRU_VISIBLE) then
      begin
        AddItemTagged(MoreRowCaption, MRU_OBJ_MORE);
        for I := MRU_VISIBLE to FAll.Count - 1 do
          AddItemTagged(FAll[I], I);
      end
      else
      begin
        VisibleN := FAll.Count;
        if VisibleN > MRU_VISIBLE then
          VisibleN := MRU_VISIBLE;
        for I := 0 to VisibleN - 1 do
          AddItemTagged(FAll[I], I);
        if FAll.Count > MRU_VISIBLE then
          AddItemTagged(MoreRowCaption, MRU_OBJ_MORE);
      end;
      if Assigned(FOnClearAll) and (FAll.Count > 0) then
        AddItemTagged(MruClearAllCaption, MRU_OBJ_CLEAR_ALL);
    finally
      lstItems.Items.EndUpdate;
    end;
    lstItems.ItemIndex := -1;
    if lstItems.HandleAllocated then
      SendMessage(lstItems.Handle, LB_SETCURSEL, WPARAM(NativeInt(-1)), 0);
    { Searching: the first match is selected, so Enter opens it. }
    if (Needle <> '') and (ItemTag(0) <> MRU_OBJ_NONE) then
      lstItems.ItemIndex := 0;
  finally
    FFilling := False;
  end;
  UpdateClearSearchBtn;
end;

procedure TFormPopupMruList.PrepareLayout(AWidth: Integer);
var
  W, N, RowH, ListH, BodyPad, NeedH, I, TW, Need, FlagW, FlagH: Integer;
  Bmp: TBitmap;
begin
  Constraints.MinHeight := 0;
  Constraints.MaxHeight := 0;
  Constraints.MinWidth := 0;
  Constraints.MaxWidth := 0;

  W := AWidth;
  if W < 280 then
    W := 280;

  if Assigned(pnlAccent) then
  begin
    pnlAccent.Width := ScaledPx(MRU_ACCENT_W);
    try
      pnlAccent.SkinData.CustomColor := True;
    except
    end;
    pnlAccent.Color := $00E8A060;
    pnlAccent.ParentBackground := False;
  end;

  BodyPad := ScaledPx(MRU_BODY_PAD);
  if Assigned(pnlBody) then
    pnlBody.BorderWidth := BodyPad;

  if Assigned(pnlHeader) then
  begin
    pnlHeader.Align := alNone;
    pnlHeader.Top := 0;
    pnlHeader.Height := ScaledPx(MRU_HEADER_H);
    pnlHeader.Align := alTop;
    try
      pnlHeader.SkinData.SkinSection := 'TRANSPARENT';
    except
    end;
  end;

  if Assigned(lblHeader) then
  begin
    lblHeader.Align := alTop;
    lblHeader.Height := ScaledPx(MRU_TITLE_H);
    lblHeader.AutoSize := False;
    lblHeader.ParentFont := False;
    lblHeader.Font.Name := UiFontName;
    lblHeader.Font.Height := ScaledPx(-15);
    lblHeader.Font.Style := [fsBold];
    lblHeader.Font.Color := clWindowText;
  end;

  StyleSearchBox;

  if Assigned(sBevelHeader) then
  begin
    sBevelHeader.Align := alNone;
    sBevelHeader.Top := ScaledPx(MRU_HEADER_H);
    sBevelHeader.Height := ScaledPx(MRU_HEADER_SEP_H);
    sBevelHeader.Align := alTop;
  end;

  if not FGlyphLocked then
  begin
    FGlyphPx := ScaledPx(16);
    if FGlyphPx < 16 then
      FGlyphPx := 16;
  end;

  if Assigned(lstItems) then
  begin
    lstItems.Align := alClient;
    lstItems.Style := lbOwnerDrawFixed;
    lstItems.ItemHeight := ScaledPx(MRU_ROW_H);
    lstItems.Color := MRU_SURFACE;
    lstItems.ParentColor := False;
    lstItems.ParentFont := False;
    lstItems.Font.Name := UiFontName;
    lstItems.Font.Charset := DEFAULT_CHARSET;
    lstItems.Font.Height := ScaledPx(-12);
    lstItems.Font.Color := MRU_TEXT;
    lstItems.DoubleBuffered := True;
    lstItems.ParentShowHint := False;
    lstItems.ShowHint := True;
    RowH := lstItems.ItemHeight;
    if RowH < ScaledPx(28) then
      RowH := ScaledPx(MRU_ROW_H);
    N := lstItems.Items.Count;
    if N < 1 then
      N := 1;
    if N > MRU_MAX_ROWS then
      N := MRU_MAX_ROWS;
    ListH := N * RowH + ScaledPx(6);
    if Screen.WorkAreaHeight > 0 then
    begin
      NeedH := Screen.WorkAreaHeight - ScaledPx(160);
      if (NeedH > ScaledPx(160)) and (ListH > NeedH) then
        ListH := NeedH;
    end;
  end
  else
    ListH := ScaledPx(80);

  NeedH := ScaledPx(MRU_HEADER_H) + ScaledPx(MRU_HEADER_SEP_H) + ListH + (BodyPad * 2);
  { Language rows carry a flag plus a translated name. The anchor (the status
    combo) is narrower than those names, and the ellipsis then slices them. }
  if Assigned(FOnItemIcon) and Assigned(lstItems) and (lstItems.Items.Count > 0) then
  begin
    Bmp := TBitmap.Create;
    try
      Bmp.Canvas.Font.Name := UiFontName;
      Bmp.Canvas.Font.Charset := DEFAULT_CHARSET;
      Bmp.Canvas.Font.Height := ScaledPx(-12);
      TW := 0;
      for I := 0 to lstItems.Items.Count - 1 do
      begin
        Need := Bmp.Canvas.TextWidth(lstItems.Items[I]);
        if Need > TW then
          TW := Need;
      end;
    finally
      Bmp.Free;
    end;
    FlagH := IconSize;
    if FlagH < 10 then
      FlagH := 10;
    FlagW := (FlagH * 3) div 2;
    Need := TW + FlagW + ScaledPx(10) * 3 + ScaledPx(MRU_ACCENT_W) +
      (BodyPad * 2) + GetSystemMetrics(SM_CXVSCROLL) + ScaledPx(20);
    if Need > W then
      W := Need;
    if (Screen.WorkAreaWidth > ScaledPx(80)) and
       (W > Screen.WorkAreaWidth - ScaledPx(40)) then
      W := Screen.WorkAreaWidth - ScaledPx(40);
  end;
  { Largura externa = largura do edtFileName, para as bordas verticais coincidirem. }
  Width := W;
  Height := NeedH;
  if Assigned(sPanel1) then
  begin
    sPanel1.BevelOuter := bvNone;
    sPanel1.SetBounds(0, 0, ClientWidth, ClientHeight);
  end;
  if Assigned(pnlAccent) then
    pnlAccent.Height := ClientHeight;
end;

procedure TFormPopupMruList.WMMruRepopulate(var Msg: TMessage);
begin
  PopulateList;
  PrepareLayout(ClientWidth);
  FIgnorePick := False;
end;

procedure TFormPopupMruList.PickIndex(AIndex: Integer);
var
  Tag: NativeInt;
  Val: string;
begin
  if FFilling or FIgnorePick then Exit;
  if not Assigned(lstItems) then Exit;
  if (AIndex < 0) or (AIndex >= lstItems.Items.Count) then Exit;
  Tag := ItemTag(AIndex);
  if Tag = MRU_OBJ_MORE then
  begin
    { Rebuild after MouseUp/Click finishes — VCL keeps ItemIndex=10 and
      crashes with EStringListError if we Clear the list mid-click. }
    FIgnorePick := True;
    FExpanded := not FExpanded;
    PostMessage(Handle, WM_USER + 71, 0, 0);
    Exit;
  end;
  if Tag = MRU_OBJ_CLEAR_ALL then
  begin
    if FastFileMessageBox(
      PChar(TrText('MRU.ClearAllConfirm')),
      PChar(TrText('MRU.ClearAll')),
      MB_YESNO or MB_ICONQUESTION or MB_DEFBUTTON2) <> IDYES then
      Exit;
    ClosePopup(False);
    if Assigned(FOnClearAll) then
      FOnClearAll(Self);
    Exit;
  end;
  if Tag = MRU_OBJ_TYPED then
    Val := lstItems.Items[AIndex]
  else
  begin
    if Tag < 0 then Exit;
    if Tag >= FAll.Count then Exit;
    Val := FAll[Tag];
  end;
  ClosePopup(False);
  if Assigned(FOnPick) then
    FOnPick(Self, Val, Integer(Tag));
end;

procedure TFormPopupMruList.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  CancelIconTip;
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    if Assigned(edtSearch) and edtSearch.Focused and (Trim(edtSearch.Text) <> '') then
      ClearSearchText
    else
      ClosePopup(False);
  end;
end;

procedure TFormPopupMruList.edtSearchChange(Sender: TObject);
begin
  FExpanded := False;
  UpdateClearSearchBtn;
  PopulateList;
end;

procedure TFormPopupMruList.edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DOWN) and (Shift = []) then
  begin
    Key := 0;
    if Assigned(lstItems) and lstItems.CanFocus then
    begin
      lstItems.SetFocus;
      if (lstItems.Items.Count > 0) and (lstItems.ItemIndex < 0) then
        lstItems.ItemIndex := 0;
    end;
  end
  else if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    if Assigned(lstItems) then
      PickIndex(lstItems.ItemIndex);
  end
  else if ((Key = VK_F2) or (Key = Ord('D'))) and RunShortcut(Key, Shift) then
    Key := 0
  else if (Key = VK_ESCAPE) and (Shift = []) then
    Key := 0;
end;

procedure TFormPopupMruList.btnSearchGlyphClick(Sender: TObject);
begin
  FocusSearch;
end;

procedure TFormPopupMruList.btnClearSearchClick(Sender: TObject);
begin
  ClearSearchText;
end;

procedure TFormPopupMruList.btnBrowseClick(Sender: TObject);
begin
  ClosePopup(False);
  if Assigned(FOnBrowse) then
    FOnBrowse(Self);
end;

procedure TFormPopupMruList.btnBrowseMouseEnter(Sender: TObject);
begin
  if not Assigned(btnBrowse) then Exit;
  btnBrowse.Hint := TrText('MRU.OpenNewFile');
  btnBrowse.ShowHint := True;
  btnBrowse.ImageIndex := GLYPH_BROWSE_HOT;
  btnBrowse.SkinData.SkinSection := 'BUTTON';
  btnBrowse.Invalidate;
  Application.CancelHint;
  Application.ActivateHint(Mouse.CursorPos);
  ArmIconTip;
end;

procedure TFormPopupMruList.btnBrowseMouseLeave(Sender: TObject);
begin
  if not Assigned(btnBrowse) then Exit;
  CancelIconTip;
  Application.CancelHint;
  btnBrowse.ImageIndex := GLYPH_BROWSE;
  btnBrowse.SkinData.SkinSection := 'TOOLBUTTON';
  btnBrowse.Invalidate;
end;

function TFormPopupMruList.LooksLikeFilePath(const S: string): Boolean;
var
  T: string;
begin
  { Only a real path — not a chat sentence with "pdf/docx", "01/02" or "C:\..." inside. }
  T := Trim(S);
  Result := False;
  if Length(T) < 3 then Exit;
  if (T[2] = ':') and CharInSet(T[1], ['A'..'Z', 'a'..'z']) and
     ((T[3] = '\') or (T[3] = '/')) then
  begin
    Result := True;
    Exit;
  end;
  Result := (T[1] = '\') and (T[2] = '\');
end;

function TFormPopupMruList.MoreRowCaption: string;
var
  Rest: Integer;
begin
  if FExpanded then
  begin
    Result := Trim(TrText('MRU.ShowFirst'));
    if Result = '' then
      Result := 'Show first 10';
  end
  else
  begin
    Result := Trim(TrText('MRU.ShowMore'));
    if Result = '' then
      Result := 'Show more';
    Rest := FAll.Count - MRU_VISIBLE;
    if Rest > 0 then
      Result := Result + '  (' + IntToStr(Rest) + ')';
  end;
end;

function TFormPopupMruList.MoreRowHint: string;
begin
  if FExpanded then
  begin
    Result := Trim(TrText('MRU.ShowFirstHint'));
    if Result = '' then
      Result := MoreRowCaption;
  end
  else
  begin
    Result := Trim(FMoreHint);
    if Result = '' then
      Result := Trim(TrText('MRU.ShowMoreHint'));
    if Result = '' then
      Result := MoreRowCaption;
  end;
end;

procedure TFormPopupMruList.ApplyItemHint(AIndex: Integer; AAction: Integer);
var
  NewHint: string;
begin
  if not Assigned(lstItems) then Exit;
  NewHint := '';
  if (AIndex >= 0) and (AIndex < lstItems.Items.Count) then
  begin
    if ItemTag(AIndex) = MRU_OBJ_MORE then
      NewHint := MoreRowHint
    else if ItemTag(AIndex) = MRU_OBJ_CLEAR_ALL then
    begin
      NewHint := Trim(TrText('MRU.ClearAllHint'));
      if NewHint = '' then
        NewHint := MruClearAllCaption;
    end
    else if AAction = MRU_ACT_PROPS then
    begin
      NewHint := Trim(TrText('MRU.FilePropertiesHint'));
      if NewHint = '' then
        NewHint := Trim(TrText('MRU.FileProperties'));
    end
    else if AAction = MRU_ACT_FOLDER then
      NewHint := TrText('ExportDone.OpenFolder')
    else if AAction = MRU_ACT_PIN then
    begin
      if IsPinned(lstItems.Items[AIndex]) then
        NewHint := TrText('MRU.Unpin')
      else
        NewHint := TrText('MRU.Pin');
    end
    else if AAction = MRU_ACT_AI then
      NewHint := StripHotkey(TrText('MergeFiles.TalkToAI'))
    else if AAction = MRU_ACT_MORE then
      NewHint := TrText('MRU.MoreActions')
    else if AAction = MRU_ACT_REMOVE then
    begin
      if LooksLikeFilePath(lstItems.Items[AIndex]) then
        NewHint := Trim(TrText('MRU.RemoveFromListHint'))
      else
        NewHint := Trim(TrText('MRU.RemoveItemHint'));
      if NewHint = '' then
        NewHint := Trim(TrText('MRU.RemoveFromList'));
    end
    else if (AAction = MRU_ACT_NONE) and (ItemTag(AIndex) >= 0) and IsFileList then
      { The row may cut a long path. }
      NewHint := Trim(lstItems.Items[AIndex] + sLineBreak +
        FileFactsText(lstItems.Items[AIndex], SubtitleOf(ItemTag(AIndex)), True))
    else if (AAction = MRU_ACT_NONE) and (ItemTag(AIndex) >= 0) then
      NewHint := Trim(SubtitleOf(ItemTag(AIndex)));
  end;
  { The same text on another row has to move with the mouse. }
  if (NewHint = '') and (lstItems.Hint = '') then Exit;
  lstItems.Hint := NewHint;
  Application.CancelHint;
  if NewHint <> '' then
    Application.ActivateHint(Mouse.CursorPos);
end;

{ Also false when another window covers the icon. }
function TFormPopupMruList.IconUnderMouse(out AAction: Integer; out AText: string;
  out AAnchor: TRect): Boolean;
var
  Pt, P: TPoint;
  Wnd: HWND;
  Idx: Integer;
  Card: TRect;
begin
  Result := False;
  AAction := MRU_ACT_NONE;
  AText := '';
  AAnchor := Rect(0, 0, 0, 0);
  if not Visible or FMenuOpen or FFilling or not GetCursorPos(Pt) then Exit;
  Wnd := WindowFromPoint(Pt);
  if (Wnd = 0) or ((Wnd <> Handle) and not IsChild(Handle, Wnd)) then Exit;
  if btnBrowse.Visible then
  begin
    AAnchor := btnBrowse.ClientRect;
    AAnchor.Offset(btnBrowse.ClientToScreen(Point(0, 0)));
    if PtInRect(AAnchor, Pt) then
    begin
      AAction := MRU_ACT_BROWSE;
      Exit(True);
    end;
  end;
  if Wnd <> lstItems.Handle then Exit;
  P := lstItems.ScreenToClient(Pt);
  AAction := RowActionAt(P.X, P.Y, Idx);
  if AAction = MRU_ACT_NONE then Exit;
  AText := lstItems.Items[Idx];
  Card := lstItems.ItemRect(Idx);
  InflateRect(Card, -ScaledPx(3), -ScaledPx(3));
  AAnchor := ActionIconRect(AAction, Card, LooksLikeFilePath(AText));
  AAnchor.Offset(lstItems.ClientToScreen(Point(0, 0)));
  Result := True;
end;

function TFormPopupMruList.IconTipInfo(AAction: Integer; const AText: string): TMruIconTipInfo;
var
  Glyph: Integer;
begin
  Result.Title := '';
  Result.Body := '';
  Result.Subject := AText;
  if LooksLikeFilePath(AText) and (ExtractFileName(AText) <> '') then
    Result.Subject := ExtractFileName(AText);
  Glyph := GLYPH_ROW_MORE;
  case AAction of
    MRU_ACT_MORE:
      begin
        Result.Title := TrText('MRU.MoreActions');
        Result.Body := TrText('MRU.TipMore');
      end;
    MRU_ACT_AI:
      begin
        Glyph := GLYPH_AI;
        Result.Title := StripHotkey(TrText('MergeFiles.TalkToAI'));
        Result.Body := TrText('MRU.TipAI');
      end;
    MRU_ACT_PIN:
      if IsPinned(AText) then
      begin
        Glyph := GLYPH_PINNED;
        Result.Title := TrText('MRU.Unpin');
        Result.Body := TrText('MRU.TipUnpin');
      end
      else
      begin
        Glyph := GLYPH_PIN;
        Result.Title := TrText('MRU.Pin');
        Result.Body := TrText('MRU.TipPin');
      end;
    MRU_ACT_FOLDER:
      begin
        Glyph := GLYPH_FOLDER;
        Result.Title := TrText('ExportDone.OpenFolder');
        Result.Body := TrText('MRU.TipFolder');
      end;
    MRU_ACT_PROPS:
      begin
        Glyph := GLYPH_PROPS;
        Result.Title := TrText('MRU.FileProperties');
        Result.Body := TrText('MRU.FilePropertiesHint');
      end;
    MRU_ACT_REMOVE:
      begin
        Glyph := GLYPH_REMOVE;
        Result.Title := TrText('MRU.RemoveFromList');
        if LooksLikeFilePath(AText) then
          Result.Body := TrText('MRU.RemoveFromListHint')
        else
          Result.Body := TrText('MRU.RemoveItemHint');
      end;
    MRU_ACT_BROWSE:
      begin
        Glyph := GLYPH_BROWSE;
        Result.Title := StripHotkey(TrText('Open file'));
        Result.Body := TrText('MRU.OpenNewFile');
      end;
  end;
  Result.Glyph := WideChar(imgSearchGlyphs.Items[Glyph].Char);
  Result.GlyphFont := imgSearchGlyphs.Items[Glyph].FontName;
  if Result.GlyphFont = '' then
    Result.GlyphFont := 'FontAwesome';
  Result.GlyphColor := imgSearchGlyphs.Items[Glyph].Color;
end;

{ The pointer reached another icon, or left them. With the normal hints on
  (Application.ShowHint) those do the job and the card stays out. }
procedure TFormPopupMruList.ArmIconTip;
var
  Act: Integer;
  S: string;
  R: TRect;
begin
  CancelIconTip;
  if Application.ShowHint or not MruIconTipsAllowed then Exit;
  if not IconUnderMouse(Act, S, R) then Exit;
  FIconTipFor := IntToStr(Act) + '|' + S;
  if (FIconTipGone <> 0) and (GetTickCount - FIconTipGone < ICON_TIP_NEXT_WINDOW) then
    FIconTipTimer.Interval := ICON_TIP_NEXT_DELAY
  else
    FIconTipTimer.Interval := ICON_TIP_DELAY;
  FIconTipTimer.Enabled := True;
end;

procedure TFormPopupMruList.CancelIconTip;
begin
  if Assigned(FIconTipTimer) then
    FIconTipTimer.Enabled := False;
  if Assigned(FIconTip) and FIconTip.Showing then
  begin
    FIconTip.HideTip;
    FIconTipGone := GetTickCount;
  end;
end;

{ First tick opens the card; the next ones close it when the list moved under the pointer. }
procedure TFormPopupMruList.IconTipTimerTick(Sender: TObject);
var
  Act: Integer;
  S: string;
  R: TRect;
begin
  if Application.ShowHint or not MruIconTipsAllowed or not IconUnderMouse(Act, S, R) or
     (FIconTipFor <> IntToStr(Act) + '|' + S) then
  begin
    CancelIconTip;
    Exit;
  end;
  if Assigned(FIconTip) and FIconTip.Showing then Exit;
  if not Assigned(FIconTip) then
    FIconTip := TMruIconTip.Create(Self);
  FIconTipTimer.Interval := ICON_TIP_WATCH;
  FIconTip.ShowFor(IconTipInfo(Act, S), R, UiFontName, ScaledPx(96));
end;

procedure TFormPopupMruList.lstItemsMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  CancelIconTip;
  { A click is not a move between cards. }
  FIconTipGone := 0;
end;

procedure TFormPopupMruList.InvalidateListRow(AIndex: Integer);
var
  R: TRect;
begin
  if not Assigned(lstItems) or (not lstItems.HandleAllocated) then Exit;
  if (AIndex < 0) or (AIndex >= lstItems.Items.Count) then Exit;
  if lstItems.Perform(LB_GETITEMRECT, AIndex, LPARAM(@R)) <> LB_ERR then
    InvalidateRect(lstItems.Handle, @R, False);
end;

function TFormPopupMruList.FileRowActionsVisible: Boolean;
begin
  Result := Assigned(FOnProperties) or Assigned(FOnRemove) or Assigned(FOnOpenFolder) or
    Assigned(FOnTogglePin) or Assigned(FOnFileAction);
end;

function TFormPopupMruList.IconSize: Integer;
begin
  Result := FGlyphPx;
  if Result <= 0 then
    Result := 16;
end;

procedure TFormPopupMruList.DrawMruGlyph(ACanvas: TCanvas; X, Y, AIndex: Integer);
var
  Sz, SavedDC: Integer;
  Ch: WideString;
  R: TRect;
  SavedName: TFontName;
  SavedHeight: Integer;
  SavedColor: TColor;
  SavedStyle: TFontStyles;
  SavedCharset: TFontCharset;
  Col: TColor;
  FontName: string;
begin
  { Paint FontAwesome into a fixed Sz×Sz clip. Do not use TsCharImageList.Draw:
    GetImage/DoDraw blit the cached bitmap at its own size, which is larger on
    the first paint and shrinks after the first hover invalidate. }
  Sz := IconSize;
  FGlyphLocked := True;
  if (ACanvas = nil) or (Sz <= 0) then Exit;
  if not Assigned(imgSearchGlyphs) then Exit;
  if (AIndex < 0) or (AIndex >= imgSearchGlyphs.Count) then Exit;

  FontName := imgSearchGlyphs.Items[AIndex].FontName;
  if FontName = '' then
    FontName := 'FontAwesome';
  Col := imgSearchGlyphs.Items[AIndex].Color;
  if (Col = clNone) or (Col = clDefault) then
    Col := MRU_TEXT;
  Ch := WideChar(imgSearchGlyphs.Items[AIndex].Char);

  SavedName := ACanvas.Font.Name;
  SavedHeight := ACanvas.Font.Height;
  SavedColor := ACanvas.Font.Color;
  SavedStyle := ACanvas.Font.Style;
  SavedCharset := ACanvas.Font.Charset;
  SavedDC := SaveDC(ACanvas.Handle);
  try
    IntersectClipRect(ACanvas.Handle, X, Y, X + Sz, Y + Sz);
    ACanvas.Brush.Style := bsClear;
    ACanvas.Font.Name := FontName;
    ACanvas.Font.Charset := DEFAULT_CHARSET;
    ACanvas.Font.Style := [];
    ACanvas.Font.Height := -Sz;
    ACanvas.Font.Color := Col;
    R := Classes.Rect(X, Y, X + Sz, Y + Sz);
    DrawTextW(ACanvas.Handle, PWideChar(Ch), Length(Ch), R,
      DT_SINGLELINE or DT_CENTER or DT_VCENTER or DT_NOPREFIX);
  finally
    RestoreDC(ACanvas.Handle, SavedDC);
    ACanvas.Font.Name := SavedName;
    ACanvas.Font.Height := SavedHeight;
    ACanvas.Font.Color := SavedColor;
    ACanvas.Font.Style := SavedStyle;
    ACanvas.Font.Charset := SavedCharset;
  end;
end;

function TFormPopupMruList.ActionShown(AAction: Integer; const ACard: TRect;
  AIsPath: Boolean): Boolean;
begin
  case AAction of
    MRU_ACT_REMOVE: Result := Assigned(FOnRemove);
    MRU_ACT_PROPS: Result := AIsPath and Assigned(FOnProperties);
    MRU_ACT_PIN: Result := AIsPath and Assigned(FOnTogglePin);
    { A narrow list keeps the room for the file name. }
    MRU_ACT_FOLDER: Result := AIsPath and Assigned(FOnOpenFolder) and
      (ACard.Right - ACard.Left >= ScaledPx(MRU_FOLDER_MIN_W));
    MRU_ACT_AI: Result := AIsPath and Assigned(FOnFileAction) and
      (ACard.Right - ACard.Left >= ScaledPx(MRU_FOLDER_MIN_W));
    MRU_ACT_MORE: Result := AIsPath and Assigned(FOnFileAction);
  else
    Result := False;
  end;
end;

function TFormPopupMruList.ActionIconRect(AAction: Integer; const ACard: TRect;
  AIsPath: Boolean): TRect;
var
  Sz, Mid, Offset, Act: Integer;
begin
  Sz := IconSize;
  Mid := ACard.Top + (ACard.Bottom - ACard.Top - Sz) div 2;
  Offset := ScaledPx(8);
  for Act in MRU_ACT_ORDER do
  begin
    if Act = AAction then Break;
    if ActionShown(Act, ACard, AIsPath) then
      Inc(Offset, Sz + ScaledPx(4));
  end;
  { Right-to-left: the action icons sit at the left end of the card. }
  if BidiIsRtl then
    Result := Classes.Rect(ACard.Left + Offset, Mid, ACard.Left + Offset + Sz, Mid + Sz)
  else
    Result := Classes.Rect(ACard.Right - Offset - Sz, Mid, ACard.Right - Offset, Mid + Sz);
end;

function TFormPopupMruList.RowActionAt(X, Y: Integer; out AIndex: Integer): Integer;
var
  R, Card: TRect;
  Tag: NativeInt;
  Act: Integer;
  IsPath: Boolean;
begin
  Result := MRU_ACT_NONE;
  AIndex := -1;
  if not Assigned(lstItems) then Exit;
  AIndex := lstItems.ItemAtPos(Point(X, Y), True);
  if AIndex < 0 then Exit;
  if not FileRowActionsVisible then Exit;
  Tag := ItemTag(AIndex);
  if Tag < 0 then Exit;
  if lstItems.Perform(LB_GETITEMRECT, AIndex, LPARAM(@R)) = LB_ERR then Exit;
  Card := R;
  InflateRect(Card, -ScaledPx(3), -ScaledPx(3));
  IsPath := LooksLikeFilePath(lstItems.Items[AIndex]);
  for Act in MRU_ACT_ORDER do
    if ActionShown(Act, Card, IsPath) and
       PtInRect(ActionIconRect(Act, Card, IsPath), Point(X, Y)) then
      Exit(Act);
end;

procedure TFormPopupMruList.DropPathFromList(const APath: string; ANotifyRemove: Boolean);
var
  I: Integer;
begin
  if Trim(APath) = '' then Exit;
  if ANotifyRemove and Assigned(FOnRemove) then
    FOnRemove(Self, APath);
  I := 0;
  while I < FAll.Count do
  begin
    if SameText(FAll[I], APath) then
    begin
      FAll.Delete(I);
      if I < FSubs.Count then
        FSubs.Delete(I);
    end
    else
      Inc(I);
  end;
  if FAll.Count = 0 then
  begin
    ClosePopup(False);
    Exit;
  end;
  if FExpanded and (FAll.Count <= MRU_VISIBLE) then
    FExpanded := False;
  PopulateList;
  PrepareLayout(ClientWidth);
end;

procedure TFormPopupMruList.RunRowAction(AIndex, AAction: Integer);
var
  Tag: NativeInt;
  Path: string;
begin
  if FFilling or FIgnorePick then Exit;
  if (AIndex < 0) or (AIndex >= lstItems.Items.Count) then Exit;
  Tag := ItemTag(AIndex);
  if Tag < 0 then Exit;
  if Tag >= FAll.Count then Exit;
  Path := FAll[Tag];
  if AAction = MRU_ACT_PROPS then
  begin
    if Assigned(FOnProperties) then
    begin
      SetPopupCloseLocked(True);
      FOnProperties(Self, Path);
    end;
    if not FileExists(Path) and not DirectoryExists(Path) then
    begin
      SetPopupCloseLocked(False);
      DropPathFromList(Path, False);
    end;
    Exit;
  end;
  if AAction = MRU_ACT_FOLDER then
  begin
    FOnOpenFolder(Self, Path);
    Exit;
  end;
  if AAction = MRU_ACT_PIN then
  begin
    TogglePin(Tag);
    Exit;
  end;
  if AAction = MRU_ACT_AI then
  begin
    RunFileAction(mfaAskAI, Path);
    Exit;
  end;
  if AAction <> MRU_ACT_REMOVE then Exit;
  DropPathFromList(Path, True);
end;

procedure TFormPopupMruList.RunFileAction(AAction: TMruFileAction; const APath: string);
begin
  { These two leave the list where it is. }
  if not (AAction in [mfaOpenFolder, mfaCopyPath]) then
    ClosePopup(False);
  if AAction = mfaOpen then
  begin
    if Assigned(FOnPick) then
      FOnPick(Self, APath, FAll.IndexOf(APath));
  end
  else if AAction = mfaOpenFolder then
  begin
    if Assigned(FOnOpenFolder) then
      FOnOpenFolder(Self, APath);
  end
  else if Assigned(FOnFileAction) then
    FOnFileAction(Self, AAction, APath);
end;

{ F2, Ctrl+D and the menu keys act on the selected row. }
function TFormPopupMruList.RunShortcut(AKey: Word; AShift: TShiftState): Boolean;
var
  Idx: Integer;
  Path: string;
  R: TRect;
begin
  Result := False;
  if not Assigned(FOnFileAction) or FFilling or FIgnorePick then Exit;
  Idx := lstItems.ItemIndex;
  if (ItemTag(Idx) < 0) or not LooksLikeFilePath(lstItems.Items[Idx]) then Exit;
  Path := lstItems.Items[Idx];
  if (AKey = VK_APPS) or ((AKey = VK_F10) and (AShift = [ssShift])) then
  begin
    R := lstItems.ItemRect(Idx);
    ShowRowMenu(Idx, lstItems.ClientToScreen(Point((R.Left + R.Right) div 2, R.Bottom)));
    Exit(True);
  end;
  if Assigned(FFacts) and (FFacts.SizeOfPath(Path) = MRU_SIZE_MISSING) then Exit;
  Result := True;
  if (AKey = VK_F2) and (AShift = []) then
    RunFileAction(mfaRename, Path)
  else if (AKey = Ord('D')) and (AShift = [ssCtrl]) then
    RunFileAction(mfaDuplicate, Path)
  else
    Result := False;
end;

procedure TFormPopupMruList.ShowRowMenu(AIndex: Integer; const AScreenPos: TPoint);
var
  Gone: Boolean;

  procedure Add(const ACaption: string; ATag: Integer; AEnabled: Boolean; AKey: TShortCut = 0;
    ADefault: Boolean = False);
  var
    M: TMenuItem;
  begin
    M := TMenuItem.Create(FMenu);
    if ACaption = '-' then
      M.Caption := '-'
    else
      M.Caption := StringReplace(StripHotkey(ACaption), '&', '&&', [rfReplaceAll]);
    M.Tag := ATag;
    M.Enabled := AEnabled;
    M.ShortCut := AKey;
    M.Default := ADefault;
    M.OnClick := RowMenuClick;
    FMenu.Items.Add(M);
  end;

begin
  if not Assigned(FOnFileAction) or (ItemTag(AIndex) < 0) or
     not LooksLikeFilePath(lstItems.Items[AIndex]) then Exit;
  FMenuPath := lstItems.Items[AIndex];
  Gone := Assigned(FFacts) and (FFacts.SizeOfPath(FMenuPath) = MRU_SIZE_MISSING);
  lstItems.ItemIndex := AIndex;
  CancelIconTip;
  Application.CancelHint;
  if not Assigned(FMenu) then
  begin
    FMenu := TPopupMenu.Create(Self);
    FMenu.AutoHotkeys := maManual;
  end;
  FMenu.Items.Clear;
  Add(TrText('Open file'), Ord(mfaOpen), not Gone, 0, True);
  Add(TrText('MergeFiles.TalkToAI'), Ord(mfaAskAI), not Gone);
  Add('-', 0, True);
  Add(TrText('MRU.Duplicate'), Ord(mfaDuplicate), not Gone, ShortCut(Ord('D'), [ssCtrl]));
  Add(TrText('MRU.Rename'), Ord(mfaRename), not Gone, ShortCut(VK_F2, []));
  Add('-', 0, True);
  Add(TrText('MRU.Compare'), Ord(mfaCompare), not Gone);
  Add(TrText('Session history'), Ord(mfaHistory), not Gone);
  Add(TrText('Split file into equal parts'), Ord(mfaSplit), not Gone);
  Add(TrText('Merge files'), Ord(mfaMerge), not Gone);
  Add(TrText('MRU.Analyze'), Ord(mfaAnalyze), not Gone);
  Add('-', 0, True);
  if IsPinned(FMenuPath) then
    Add(TrText('MRU.Unpin'), MRU_MENU_PIN, True)
  else
    Add(TrText('MRU.Pin'), MRU_MENU_PIN, Assigned(FOnTogglePin));
  Add(TrText('ExportDone.OpenFolder'), Ord(mfaOpenFolder), Assigned(FOnOpenFolder));
  Add(TrText('ExportDone.CopyPath'), Ord(mfaCopyPath), True);
  Add(TrText('MRU.FileProperties'), MRU_MENU_PROPS, not Gone and Assigned(FOnProperties));
  Add('-', 0, True);
  Add(TrText('MRU.RemoveFromList'), MRU_MENU_REMOVE, Assigned(FOnRemove), ShortCut(VK_DELETE, []));
  Add(TrText('MRU.Trash'), Ord(mfaTrash), not Gone);
  FMenuOpen := True;
  try
    FMenu.Popup(AScreenPos.X, AScreenPos.Y);
  finally
    FMenuOpen := False;
    { The click that closed the menu is not a click outside the list. }
    FButtonsWereUp := False;
    FArmedTick := GetTickCount + 300;
  end;
end;

procedure TFormPopupMruList.RowMenuClick(Sender: TObject);
var
  I, Act: Integer;
begin
  Act := (Sender as TMenuItem).Tag;
  if Act < MRU_MENU_PIN then
  begin
    RunFileAction(TMruFileAction(Act), FMenuPath);
    Exit;
  end;
  { The list may have changed while the menu was open. }
  for I := 0 to lstItems.Items.Count - 1 do
    if (ItemTag(I) >= 0) and SameText(lstItems.Items[I], FMenuPath) then
    begin
      case Act of
        MRU_MENU_PIN: RunRowAction(I, MRU_ACT_PIN);
        MRU_MENU_PROPS: RunRowAction(I, MRU_ACT_PROPS);
        MRU_MENU_REMOVE: RunRowAction(I, MRU_ACT_REMOVE);
      end;
      Exit;
    end;
end;

procedure TFormPopupMruList.lstItemsMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Idx, Act: Integer;
begin
  if FFilling or FIgnorePick then Exit;
  if not Assigned(lstItems) then Exit;
  Act := RowActionAt(X, Y, Idx);
  if (Idx >= 0) and ((Button = mbRight) or ((Button = mbLeft) and (Act = MRU_ACT_MORE))) then
  begin
    ShowRowMenu(Idx, lstItems.ClientToScreen(Point(X, Y)));
    Exit;
  end;
  if Button <> mbLeft then Exit;
  if (Idx >= 0) and (Act <> MRU_ACT_NONE) then
  begin
    RunRowAction(Idx, Act);
    Exit;
  end;
  if Idx >= 0 then
    PickIndex(Idx);
end;

procedure TFormPopupMruList.lstItemsMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  Idx, Prev, Act: Integer;
begin
  if not Assigned(lstItems) then Exit;
  Act := RowActionAt(X, Y, Idx);
  if (Idx = FHotIndex) and (Act = FHotAction) then Exit;
  Prev := FHotIndex;
  FHotIndex := Idx;
  FHotAction := Act;
  InvalidateListRow(Prev);
  InvalidateListRow(FHotIndex);
  if Act <> MRU_ACT_NONE then
    lstItems.Cursor := crHandPoint
  else
    lstItems.Cursor := crDefault;
  ApplyItemHint(Idx, Act);
  ArmIconTip;
end;

procedure TFormPopupMruList.lstItemsMouseLeave(Sender: TObject);
var
  Prev: Integer;
begin
  if (FHotIndex < 0) and (FHotAction = MRU_ACT_NONE) then Exit;
  Prev := FHotIndex;
  FHotIndex := -1;
  FHotAction := MRU_ACT_NONE;
  if Assigned(lstItems) then
    lstItems.Cursor := crDefault;
  InvalidateListRow(Prev);
  ApplyItemHint(-1);
  CancelIconTip;
end;

procedure TFormPopupMruList.lstItemsDrawItem(Control: TWinControl; Index: Integer;
  Rect: TRect; State: TOwnerDrawState);
const
  GLYPH_CLOCK = 2;
  GLYPH_FILE = 3;
  GLYPH_MORE_DOWN = 4;
  GLYPH_MORE_UP = 5;
  GLYPH_SEARCH = 0;
  MRU_MORE_TEXT = $00B06828;
  MRU_CLEAR_ALL_TEXT = $00C04040;
var
  LB: TListBox;
  C: TCanvas;
  Card, IconR, TextR, TitleR, SubR, FactsR, ActR: TRect;
  Tag: NativeInt;
  Raw, Title, Sub, Facts: string;
  Selected, Hot, IsMore, IsNone, IsClearAll, IsTyped, IsPath, IsMissing, ShowActs: Boolean;
  Act, FactsW, IconIdx, Pad, IconSz, Gap, Mid, FlagW, FlagH: Integer;
  Flags: UINT;
  UseFlag: Boolean;

  procedure DrawActionGlyph(const R: TRect; AGlyph: Integer);
  begin
    if (R.Right <= R.Left) then Exit;
    DrawMruGlyph(C, R.Left, R.Top, AGlyph);
  end;

  procedure DrawLine(const S: string; var R: TRect; AExtra: UINT);
  var
    Need: TRect;
    Use: UINT;
  begin
    Use := Flags or AExtra;
    if S <> '' then
    begin
      Need := Classes.Rect(0, 0, 0, 0);
      DrawText(C.Handle, PChar(S), Length(S), Need, Use or DT_CALCRECT);
      if (Need.Right - Need.Left) > (R.Right - R.Left) then
        Use := Use or DT_END_ELLIPSIS;
    end;
    DrawText(C.Handle, PChar(S), Length(S), R, Use);
  end;

begin
  LB := Control as TListBox;
  C := LB.Canvas;
  C.Brush.Color := MRU_SURFACE;
  C.Brush.Style := bsSolid;
  C.Pen.Style := psSolid;
  { The item rect can stop short of the client when a scrollbar is present.
    Paint the whole row so the left side is not left as a cut strip. }
  if Rect.Left > 0 then
    Rect.Left := 0;
  if (LB.ClientWidth > 0) and (Rect.Right < LB.ClientWidth) then
    Rect.Right := LB.ClientWidth;
  C.FillRect(Rect);
  if (Index < 0) or (Index >= LB.Items.Count) then Exit;

  Tag := ItemTag(Index);
  Raw := LB.Items[Index];
  IsMore := Tag = MRU_OBJ_MORE;
  IsNone := Tag = MRU_OBJ_NONE;
  IsClearAll := Tag = MRU_OBJ_CLEAR_ALL;
  IsTyped := Tag = MRU_OBJ_TYPED;
  IsPath := (not IsMore) and (not IsNone) and (not IsClearAll) and (not IsTyped) and
    LooksLikeFilePath(Raw);
  IsMissing := IsPath and Assigned(FFacts) and (FFacts.SizeOfPath(Raw) = MRU_SIZE_MISSING);
  Selected := (odSelected in State) or (LB.ItemIndex = Index);
  Hot := (Index = FHotIndex) and not Selected;

  Card := Rect;
  InflateRect(Card, -ScaledPx(3), -ScaledPx(3));
  if Card.Right <= Card.Left + 8 then Exit;
  PaintMruRowGradient(C, Card, Selected or Hot);

  Pad := ScaledPx(10);
  IconSz := IconSize;
  Gap := ScaledPx(10);
  { A custom icon (language flags) is a 3:2 picture; the glyph stays square. }
  UseFlag := Assigned(FOnItemIcon) and (Tag >= 0);
  if UseFlag then
  begin
    FlagH := IconSz;
    if FlagH > (Card.Bottom - Card.Top) - ScaledPx(8) then
      FlagH := (Card.Bottom - Card.Top) - ScaledPx(8);
    if FlagH < 10 then
      FlagH := 10;
    FlagW := (FlagH * 3) div 2;
  end
  else
  begin
    FlagW := IconSz;
    FlagH := IconSz;
  end;
  Mid := Card.Top + (Card.Bottom - Card.Top - FlagH) div 2;
  IconR := Classes.Rect(Card.Left + Pad, Mid, Card.Left + Pad + FlagW, Mid + FlagH);
  if BidiIsRtl then
    IconR := BidiRect(IconR, Card.Left + Card.Right); { mirror inside the card }

  if IsMore then
  begin
    if FExpanded then
      IconIdx := GLYPH_MORE_UP
    else
      IconIdx := GLYPH_MORE_DOWN;
  end
  else if IsClearAll then
    IconIdx := GLYPH_REMOVE
  else if IsNone then
    IconIdx := GLYPH_SEARCH
  else if IsTyped then
    IconIdx := GLYPH_BROWSE
  else if IsMissing then
    IconIdx := GLYPH_MISSING
  else if IsPath then
    IconIdx := GLYPH_FILE
  else
    IconIdx := GLYPH_CLOCK;

  if UseFlag then
    FOnItemIcon(Self, C, IconR, Tag)
  else
    DrawMruGlyph(C, IconR.Left, IconR.Top, IconIdx);

  TextR := Card;
  if BidiIsRtl then
  begin
    TextR.Left := Card.Left + Pad;
    TextR.Right := IconR.Left - Gap;
  end
  else
  begin
    TextR.Left := IconR.Right + Gap;
    TextR.Right := Card.Right - Pad;
  end;
  ShowActs := (not IsMore) and (not IsNone) and (not IsClearAll) and (not IsTyped) and
    FileRowActionsVisible;
  if ShowActs then
    for Act in MRU_ACT_ORDER do
      if ActionShown(Act, Card, IsPath) then
      begin
        ActR := ActionIconRect(Act, Card, IsPath);
        if BidiIsRtl then
          TextR.Left := Max(TextR.Left, ActR.Right + ScaledPx(6))
        else
          TextR.Right := Min(TextR.Right, ActR.Left - ScaledPx(6));
      end;
  if TextR.Right <= TextR.Left then Exit;

  C.Font.Name := UiFontName;
  C.Font.Charset := DEFAULT_CHARSET;
  C.Brush.Style := bsClear;
  { DT_END_ELLIPSIS is added only when the string does not fit. On a
    right-to-left line it otherwise clips glyphs that would have fitted. }
  Flags := BidiDrawFlags(DT_SINGLELINE or DT_NOPREFIX or DT_LEFT);
  if IsPath then
    Flags := Flags and not UINT(DT_RTLREADING); { paths keep left-to-right reading order }

  if IsMore or IsClearAll then
  begin
    C.Font.Height := ScaledPx(-12);
    C.Font.Style := [fsBold];
    if Selected or Hot then
      C.Font.Color := clHighlight
    else if IsClearAll then
      C.Font.Color := MRU_CLEAR_ALL_TEXT
    else
      C.Font.Color := MRU_MORE_TEXT;
    DrawLine(Raw, TextR, DT_VCENTER);
  end
  else
  begin
    Title := Raw;
    Sub := '';
    if IsTyped then
    begin
      Title := TrText('MRU.OpenTyped');
      Sub := Raw;
    end
    else if IsPath then
    begin
      Title := ExtractFileName(Raw);
      if Title = '' then
        Title := Raw;
      Sub := ExcludeTrailingPathDelimiter(ExtractFilePath(Raw));
    end
    else if not IsNone then
      Sub := SubtitleOf(Tag);
    if Sub <> '' then
    begin
      TitleR := TextR;
      TitleR.Bottom := TitleR.Top + ((TextR.Bottom - TextR.Top) div 2) + ScaledPx(1);
      SubR := TextR;
      SubR.Top := TitleR.Bottom - ScaledPx(1);
      C.Font.Height := ScaledPx(-12);
      C.Font.Style := [fsBold];
      if Selected then
        C.Font.Color := clHighlight
      else if IsMissing then
        C.Font.Color := MRU_MUTED
      else
        C.Font.Color := MRU_TEXT;
      DrawLine(Title, TitleR, DT_BOTTOM);
      C.Font.Height := ScaledPx(-11);
      C.Font.Style := [];
      C.Font.Color := MRU_MUTED;
      if IsPath and IsFileList then
      begin
        { Size and last opening at the far end; the folder keeps at least half the line. }
        Facts := FileFactsText(Raw, SubtitleOf(Tag), True);
        FactsW := C.TextWidth(Facts);
        if FactsW > (SubR.Right - SubR.Left) div 2 then
        begin
          Facts := FileFactsText(Raw, '', False);
          FactsW := C.TextWidth(Facts);
        end;
        if (Facts <> '') and (FactsW <= (SubR.Right - SubR.Left) div 2) then
        begin
          FactsR := SubR;
          if BidiIsRtl then
          begin
            FactsR.Right := FactsR.Left + FactsW;
            SubR.Left := FactsR.Right + ScaledPx(8);
          end
          else
          begin
            FactsR.Left := FactsR.Right - FactsW;
            SubR.Right := FactsR.Left - ScaledPx(8);
          end;
          if BidiIsRtl then
            DrawLine(Facts, FactsR, DT_TOP or DT_RTLREADING)
          else
            DrawLine(Facts, FactsR, DT_TOP);
        end;
      end;
      DrawLine(Sub, SubR, DT_TOP);
    end
    else
    begin
      C.Font.Height := ScaledPx(-12);
      C.Font.Style := [];
      if IsNone then
        C.Font.Color := MRU_MUTED
      else if Selected then
        C.Font.Color := clHighlight
      else
        C.Font.Color := MRU_TEXT;
      DrawLine(Raw, TextR, DT_VCENTER);
    end;
  end;

  if ShowActs then
  begin
    for Act in MRU_ACT_ORDER do
      if ActionShown(Act, Card, IsPath) then
      begin
        ActR := ActionIconRect(Act, Card, IsPath);
        case Act of
          MRU_ACT_REMOVE: DrawActionGlyph(ActR, GLYPH_REMOVE);
          MRU_ACT_PROPS: DrawActionGlyph(ActR, GLYPH_PROPS);
          MRU_ACT_FOLDER: DrawActionGlyph(ActR, GLYPH_FOLDER);
          MRU_ACT_PIN:
            if IsPinned(Raw) then
              DrawActionGlyph(ActR, GLYPH_PINNED)
            else
              DrawActionGlyph(ActR, GLYPH_PIN);
          MRU_ACT_AI: DrawActionGlyph(ActR, GLYPH_AI);
          MRU_ACT_MORE: DrawActionGlyph(ActR, GLYPH_ROW_MORE);
        end;
      end;
  end;
end;

procedure TFormPopupMruList.lstItemsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and (Shift = []) then
  begin
    Key := 0;
    PickIndex(lstItems.ItemIndex);
  end
  else if (Key = VK_DELETE) and (Shift = []) and Assigned(FOnRemove) then
  begin
    Key := 0;
    RunRowAction(lstItems.ItemIndex, MRU_ACT_REMOVE);
  end
  else if RunShortcut(Key, Shift) then
    Key := 0
  else if (Key = VK_ESCAPE) and (Shift = []) then
    Key := 0;
end;

procedure ReleaseMruListPopup(AOwnerWnd: HWND);
begin
  if not Assigned(FormPopupMruList) then Exit;
  if (AOwnerWnd = 0) or (FormPopupMruList.FOwnerWnd <> AOwnerWnd) then Exit;
  FormPopupMruList.OnPick := nil;
  FormPopupMruList.OnProperties := nil;
  FormPopupMruList.OnRemove := nil;
  FormPopupMruList.OnClearAll := nil;
  FormPopupMruList.OnBrowse := nil;
  FormPopupMruList.OnOpenFolder := nil;
  FormPopupMruList.OnTogglePin := nil;
  FormPopupMruList.OnFileAction := nil;
  FreeAndNil(FormPopupMruList);
end;

procedure ShowMruListPopup(AOwner: TComponent; const ATitle, AMoreCaption: string;
  AItems: TStrings; AWidth: Integer; const AScreenPos: TPoint;
  AOnPick: TMruListPickEvent; const AMoreHint: string;
  AOnProperties: TMruListPathActionEvent;
  AOnRemove: TMruListPathActionEvent;
  AKeepOpen: TWinControl;
  AOnClearAll: TNotifyEvent;
  AOwnerWnd: HWND;
  ADescriptions: TStrings;
  AOnItemIcon: TMruItemIconEvent;
  AOnBrowse: TNotifyEvent;
  AOnOpenFolder: TMruListPathActionEvent;
  AOnTogglePin: TMruListPathActionEvent;
  APinned: TStrings;
  AOnFileAction: TMruListFileActionEvent);
var
  KeepR: TRect;
  PopPos: TPoint;
begin
  if not Assigned(AItems) or (AItems.Count = 0) then Exit;
  Application.CancelHint;
  if Assigned(FormPopupMruList) and FormPopupMruList.Visible then
    Exit;
  if Assigned(FormPopupMruList) then
  begin
    FormPopupMruList.OnPick := nil;
    FormPopupMruList.OnProperties := nil;
    FormPopupMruList.OnRemove := nil;
    FormPopupMruList.OnClearAll := nil;
    FormPopupMruList.OnBrowse := nil;
    FormPopupMruList.OnOpenFolder := nil;
    FormPopupMruList.OnTogglePin := nil;
    FormPopupMruList.OnFileAction := nil;
    FreeAndNil(FormPopupMruList);
  end;
  GMruPendingOwnerWnd := AOwnerWnd;
  try
    FormPopupMruList := TFormPopupMruList.Create(AOwner);
  finally
    GMruPendingOwnerWnd := 0;
  end;
  FormPopupMruList.FOwnerWnd := AOwnerWnd;
  FormPopupMruList.ShowHint := True;
  FormPopupMruList.OnPick := AOnPick;
  FormPopupMruList.OnProperties := AOnProperties;
  FormPopupMruList.OnRemove := AOnRemove;
  FormPopupMruList.OnClearAll := AOnClearAll;
  FormPopupMruList.OnBrowse := AOnBrowse;
  FormPopupMruList.OnOpenFolder := AOnOpenFolder;
  FormPopupMruList.OnTogglePin := AOnTogglePin;
  FormPopupMruList.OnFileAction := AOnFileAction;
  if Assigned(APinned) then
    FormPopupMruList.FPins.Assign(APinned);
  FormPopupMruList.FOnItemIcon := AOnItemIcon;
  if Assigned(AKeepOpen) and AKeepOpen.HandleAllocated then
  begin
    GetWindowRect(AKeepOpen.Handle, KeepR);
    InflateRect(KeepR, 4, 4);
    FormPopupMruList.FKeepOpenRect := KeepR;
  end
  else
    FormPopupMruList.FKeepOpenRect := Rect(0, 0, 0, 0);
  FormPopupMruList.LoadList(ATitle, AMoreCaption, AItems, AMoreHint, ADescriptions);
  FormPopupMruList.PrepareLayout(AWidth);
  FormPopupMruList.HandleNeeded;
  if DefaultManager <> nil then
    DefaultManager.UpdateScale(FormPopupMruList);
  FormPopupMruList.PrepareLayout(AWidth);
  PopPos := AScreenPos;
  { Right-to-left: align the popup's right edge with the anchor's right edge. }
  if BidiIsRtl and ((AScreenPos.X <> 0) or (AScreenPos.Y <> 0)) then
    PopPos.X := AScreenPos.X + AWidth - FormPopupMruList.Width;
  FormPopupMruList.PlaceAndShowStandalone(PopPos);
  FormPopupMruList.LoadFileFacts;
  if Assigned(FormPopupMruList.lstItems) and FormPopupMruList.lstItems.HandleAllocated then
    FormPopupMruList.lstItems.Invalidate;
end;

end.
