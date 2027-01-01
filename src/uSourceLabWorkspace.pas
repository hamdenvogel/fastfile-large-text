unit uSourceLabWorkspace;

{
  AI Developer (SrcLab) — wizard tab to generate, validate and fix source with AI.
  Languages: Python, JS/TS/React, Java, Go, C#, PHP, C/C++, JSON/HTML/SQL, etc.
  Validation reuses uSourceValidators + ScriptEngine/CodeCheck (never runs code).
  Works with or without edtFileName filled (open file / selected lines / extra files).
}

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs,
  ExtCtrls, StdCtrls, Menus, Math,
  sSkinProvider, sPanel, sLabel, sButton, sCheckBox, sEdit, sGroupBox, sMemo,
  sListBox, sSpeedButton, sScrollBox, sComboBox, sSplitter,
  uPosBMH;

type
  TSourceLabPathFunc = function: string of object;
  TSourceLabLinesFunc = function(out AText: string): Boolean of object;
  TSourceLabValidateFunc = function(const APath: string; out AReport: string): Boolean of object;

  TSourceLabLang = (
    sllPython, sllJavaScript, sllTypeScript, sllReact, sllJava, sllGo, sllCSharp,
    sllPhp, sllCpp, sllC, sllJson, sllHtml, sllSql, sllPascal, sllOther);

  TfrmSourceLabWorkspace = class(TForm)
  private
    FBusy: Boolean;
    FLeftLayoutBusy: Boolean;
    FLang: TSourceLabLang;
    FLastPath: string;
    FExtraFiles: TStringList;
    FSourceUserSized: Boolean;
    FLangUserSized: Boolean;
    FLogUserSized: Boolean;
    FChipTextW: Integer;
    FLogRatio: Double;

    scrRoot: TsScrollBox;
    pnlRoot: TsPanel;
    pnlGuide: TsPanel;
    pbGuide: TPaintBox;
    lblGuide: TsLabel;
    scrLeft: TsScrollBox;
    pnlLeft: TsPanel;
    splLeft: TsSplitter;
    splSourceLang: TsSplitter;
    splLangPrompt: TsSplitter;
    grpSource: TsGroupBox;
    pnlSourceHost: TsPanel;
    rbOpenFile: TsCheckBox;
    rbSelectedLines: TsCheckBox;
    rbExtraFiles: TsCheckBox;
    lstFiles: TsListBox;
    pnlFileBtns: TsPanel;
    btnAddFiles: TsButton;
    btnRemoveFiles: TsButton;
    btnClearFiles: TsButton;
    grpLang: TsGroupBox;
    pnlLangHost: TsPanel;
    pbLangs: TPaintBox;
    grpPrompt: TsGroupBox;
    pnlPromptHost: TsPanel;
    memPrompt: TsMemo;
    pnlPromptBtns: TsPanel;
    btnGenerate: TsButton;
    btnValidate: TsButton;
    btnFix: TsButton;
    btnHelp: TsButton;
    btnClearPrompt: TsButton;
    pnlRight: TsPanel;
    grpEditor: TsGroupBox;
    pnlEditorHost: TsPanel;
    memCode: TsMemo;
    pnlEditorBtns: TsPanel;
    btnSave: TsButton;
    btnExport: TsButton;
    btnOpenFolder: TsButton;
    btnCopy: TsButton;
    btnIndent: TsButton;
    splLog: TsSplitter;
    grpLog: TsGroupBox;
    pnlLogHost: TsPanel;
    memLog: TsMemo;
    lblStatus: TsLabel;
    dlgOpen: TOpenDialog;
    dlgSave: TSaveDialog;
    popPrompt: TPopupMenu;
    popCode: TPopupMenu;

    function Dpi(AValue: Integer): Integer;
    function TextPx(AFont: TFont; const S: string): Integer;
    function GroupChrome: Integer;
    function HostPadV: Integer;
    function LayoutButtonGrid(APanel: TsPanel; const ABtns: array of TsButton;
      ACols: Integer): Integer;
    function LangChipCols: Integer;
    function PromptActionCols: Integer;
    function EditorActionCols: Integer;
    procedure ApplyLeftColumnWidth;
    procedure SyncSourceExtrasVisible;
    function UsingExtraFiles: Boolean;
    procedure BuildUi;
    procedure BuildEditPopupMenus;
    procedure ApplyEditPopupCaptions;
    function MemoFromMenuSender(Sender: TObject): TCustomMemo;
    function MemoByHandle(AHwnd: HWND): TCustomMemo;
    procedure MemoEditKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure MemoPopupPopup(Sender: TObject);
    procedure MemoPopupSelectAll(Sender: TObject);
    procedure MemoPopupCopy(Sender: TObject);
    procedure MemoPopupCut(Sender: TObject);
    procedure MemoPopupPaste(Sender: TObject);
    procedure MemoPopupUndo(Sender: TObject);
    procedure LayoutGuide;
    procedure LayoutLeftColumn;
    procedure LayoutRightColumn;
    procedure RootResize(Sender: TObject);
    procedure LeftColumnResize(Sender: TObject);
    procedure SourceLangSplitterMoved(Sender: TObject);
    procedure LangPromptSplitterMoved(Sender: TObject);
    procedure LogSplitterMoved(Sender: TObject);
    procedure GuidePaint(Sender: TObject);
    procedure LangsPaint(Sender: TObject);
    procedure LangsMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure SourceModeClick(Sender: TObject);
    procedure AddFilesClick(Sender: TObject);
    procedure RemoveFilesClick(Sender: TObject);
    procedure ClearFilesClick(Sender: TObject);
    procedure GenerateClick(Sender: TObject);
    procedure ValidateClick(Sender: TObject);
    procedure FixClick(Sender: TObject);
    procedure HelpClick(Sender: TObject);
    procedure ClearPromptClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure OpenFolderClick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure IndentClick(Sender: TObject);
    procedure SetBusy(AValue: Boolean);
    procedure AppendLog(const ALine: string);
    procedure UpdateEditorCaption;
    function LangExt(ALang: TSourceLabLang): string;
    function LangTitle(ALang: TSourceLabLang): string;
    function LangColor(ALang: TSourceLabLang): TColor;
    function LangChipRect(AIndex: Integer): TRect;
    function LangChipRows: Integer;
    function LangCount: Integer;
    function ComposeFolder: string;
    function SuggestFileName: string;
    function BuildGeneratePrompt: WideString;
    function BuildFixPrompt(const AErrors: string): WideString;
    function StripCodeFences(const S: string): string;
    function IndentWidthFor(ALang: TSourceLabLang): Integer;
    function UsesBraceIndent(ALang: TSourceLabLang): Boolean;
    function UsesPythonIndent(ALang: TSourceLabLang): Boolean;
    function AdjustLightIndent(const S: string; ALang: TSourceLabLang): string;
    function FormatLabSourceOutput(const S: string): string;
    procedure SetCodeEditorText(const ABody: string);
    function GatherContextSample: string;
    function WriteCodeToPath(const APath, ABody: string; out AErr: string): Boolean;
    function CurrentCodePath(out APath: string): Boolean;
    procedure WMLabDone(var Msg: TMessage); message WM_APP + 91;
  public
    OnGetOpenFile: TSourceLabPathFunc;
    OnGetSelectedLines: TSourceLabLinesFunc;
    OnValidatePath: TSourceLabValidateFunc;
    destructor Destroy; override;
    procedure ApplyLanguage;
    procedure FitTexts;
    { Wheel over a memo / list / left column scrolls it, even without focus. }
    function TryScrollWheelAt(const AScreenPt: TPoint; AWheelDelta: Integer): Boolean;
    { Ctrl+A/C/V/X/Z for Ask the AI / Generated source (main menu steals these). }
    function TryEditShortcut(AHwnd: HWND; AKey: WPARAM): Boolean;
    class function ExecuteEmbedded(AOwner: TComponent; AHost: TWinControl): TfrmSourceLabWorkspace;
  end;

implementation

uses uAppErrors,
  UnConsts, Types, ShellAPI, Clipbrd, IOUtils,
  uI18n, uFastFileAIClient, uFastFileAIScreenHelp, uSourceCodeHelpDlg,
  uFastFileMsgDlg, uFastFileAssistantHost, uBidiLayout, uFastFileScale;

type
  TLabJob = (ljGenerate, ljFix);

  TLabWorker = class(TThread)
  private
    FWnd: HWND;
    FJob: TLabJob;
    FPrompt: WideString;
    FAnswer: WideString;
    FErr: string;
    FOk: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(AWnd: HWND; AJob: TLabJob; const APrompt: WideString);
  end;

  TLabNote = class
  public
    Job: TLabJob;
    Text: string;
    Ok: Boolean;
    Err: string;
  end;

constructor TLabWorker.Create(AWnd: HWND; AJob: TLabJob; const APrompt: WideString);
begin
  inherited Create(False);
  FreeOnTerminate := True;
  FWnd := AWnd;
  FJob := AJob;
  FPrompt := APrompt;
end;

procedure TLabWorker.Execute;
var
  Note: TLabNote;
begin
  Note := TLabNote.Create;
  Note.Job := FJob;
  try
    FOk := FastFileAIInvokePrompt(FPrompt, FAnswer, FErr, nil);
    Note.Ok := FOk;
    Note.Err := FErr;
    if FOk then
      Note.Text := string(FAnswer)
    else
      Note.Text := '';
  except
    on E: Exception do
    begin
      Note.Ok := False;
      Note.Err := UserErrorText(E, 'SourceLab');
    end;
  end;
  if not PostMessage(FWnd, WM_APP + 91, 0, LPARAM(Note)) then
    Note.Free;
end;

{ ---- TfrmSourceLabWorkspace ---- }

destructor TfrmSourceLabWorkspace.Destroy;
begin
  FreeAndNil(FExtraFiles);
  inherited;
end;

function TfrmSourceLabWorkspace.Dpi(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, Screen.PixelsPerInch, 96);
end;

function TfrmSourceLabWorkspace.LangCount: Integer;
begin
  Result := Ord(High(TSourceLabLang)) - Ord(Low(TSourceLabLang)) + 1;
end;

function TfrmSourceLabWorkspace.LangExt(ALang: TSourceLabLang): string;
begin
  case ALang of
    sllPython: Result := '.py';
    sllJavaScript: Result := '.js';
    sllTypeScript: Result := '.ts';
    sllReact: Result := '.tsx';
    sllJava: Result := '.java';
    sllGo: Result := '.go';
    sllCSharp: Result := '.cs';
    sllPhp: Result := '.php';
    sllCpp: Result := '.cpp';
    sllC: Result := '.c';
    sllJson: Result := '.json';
    sllHtml: Result := '.html';
    sllSql: Result := '.sql';
    sllPascal: Result := '.pas';
  else
    Result := '.txt';
  end;
end;

function TfrmSourceLabWorkspace.LangTitle(ALang: TSourceLabLang): string;
begin
  case ALang of
    sllPython: Result := 'Python';
    sllJavaScript: Result := 'JavaScript';
    sllTypeScript: Result := 'TypeScript';
    sllReact: Result := 'React';
    sllJava: Result := 'Java';
    sllGo: Result := 'Go';
    sllCSharp: Result := 'C#';
    sllPhp: Result := 'PHP';
    sllCpp: Result := 'C++';
    sllC: Result := 'C';
    sllJson: Result := 'JSON';
    sllHtml: Result := 'HTML';
    sllSql: Result := 'SQL';
    sllPascal: Result := 'Pascal';
  else
    Result := 'Other';
  end;
end;

function TfrmSourceLabWorkspace.LangColor(ALang: TSourceLabLang): TColor;
begin
  case ALang of
    sllPython: Result := $003C7A30;       { green }
    sllJavaScript: Result := $0000C4F0;   { yellow-ish BGR }
    sllTypeScript: Result := $00B47430;
    sllReact: Result := $00D8C861;
    sllJava: Result := $002A6AE8;
    sllGo: Result := $00B8A000;
    sllCSharp: Result := $009B3C68;
    sllPhp: Result := $008B5A77;
    sllCpp: Result := $00C06020;
    sllC: Result := $006060A0;
    sllJson: Result := $00404040;
    sllHtml: Result := $002A5AE8;
    sllSql: Result := $00608020;
    sllPascal: Result := $00804080;
  else
    Result := $00707070;
  end;
end;

function TfrmSourceLabWorkspace.LangChipCols: Integer;
var
  W, I: Integer;
  Bmp: TBitmap;
begin
  W := Dpi(320);
  if Assigned(pbLangs) and (pbLangs.ClientWidth > Dpi(80)) then
    W := pbLangs.ClientWidth;
  { Wider left column → fewer chip rows (15 langs). }
  if W >= Dpi(500) then
    Result := 8
  else if W >= Dpi(380) then
    Result := 6
  else
    Result := 5;
  { The longest name (TypeScript, JavaScript) must fit its chip. }
  if FChipTextW = 0 then
  begin
    Bmp := TBitmap.Create;
    try
      Bmp.Canvas.Font.Assign(Font);
      Bmp.Canvas.Font.Style := [fsBold];
      for I := 0 to LangCount - 1 do
        FChipTextW := Max(FChipTextW, Bmp.Canvas.TextWidth(LangTitle(TSourceLabLang(I))));
    finally
      Bmp.Free;
    end;
  end;
  while (Result > 2) and ((W - Dpi(5)) div Result - Dpi(6) < FChipTextW + Dpi(8)) do
    Dec(Result);
end;

function TfrmSourceLabWorkspace.LangChipRows: Integer;
begin
  Result := (LangCount + LangChipCols - 1) div LangChipCols;
end;

function TfrmSourceLabWorkspace.LangChipRect(AIndex: Integer): TRect;
var
  CellW, CellH, Col, Row, Pad, Gap, Cols: Integer;
  W: Integer;
begin
  { Extra pad leaves room for the selected chip's outer accent ring. }
  Pad := Dpi(5);
  Gap := Dpi(6);
  Cols := LangChipCols;
  W := Dpi(320);
  if Assigned(pbLangs) and (pbLangs.ClientWidth > Dpi(80)) then
    W := pbLangs.ClientWidth;
  CellW := Max(Dpi(52), (W - Pad) div Cols);
  CellH := Dpi(34);
  Col := AIndex mod Cols;
  Row := AIndex div Cols;
  Result := Rect(Pad + Col * CellW, Pad + Row * CellH,
    Pad + (Col + 1) * CellW - Gap, Pad + (Row + 1) * CellH - Gap);
end;

function TfrmSourceLabWorkspace.PromptActionCols: Integer;
var
  W: Integer;
begin
  W := Dpi(300);
  if Assigned(pnlPromptBtns) and (pnlPromptBtns.ClientWidth > Dpi(40)) then
    W := pnlPromptBtns.ClientWidth
  else if Assigned(scrLeft) and (scrLeft.ClientWidth > Dpi(40)) then
    W := scrLeft.ClientWidth - Dpi(24);
  { Generate / Learn more / Clear — prefer a single row. }
  if W >= Dpi(280) then
    Result := 3
  else
    Result := 2;
end;

function TfrmSourceLabWorkspace.EditorActionCols: Integer;
var
  W: Integer;
begin
  W := Dpi(400);
  if Assigned(pnlEditorBtns) and (pnlEditorBtns.ClientWidth > Dpi(40)) then
    W := pnlEditorBtns.ClientWidth
  else if Assigned(pnlRight) and (pnlRight.ClientWidth > Dpi(40)) then
    W := pnlRight.ClientWidth - Dpi(24);
  { Save Export Open Copy Validate Fix Indent — scale with the editor width. }
  if W >= Dpi(640) then
    Result := 7
  else if W >= Dpi(420) then
    Result := 4
  else if W >= Dpi(320) then
    Result := 3
  else
    Result := 2;
end;

function TfrmSourceLabWorkspace.UsingExtraFiles: Boolean;
begin
  Result := Assigned(rbExtraFiles) and rbExtraFiles.Checked;
end;

procedure TfrmSourceLabWorkspace.SyncSourceExtrasVisible;
var
  ShowFiles: Boolean;
begin
  ShowFiles := UsingExtraFiles;
  if Assigned(pnlFileBtns) then
  begin
    pnlFileBtns.Visible := ShowFiles;
    if ShowFiles then
      pnlFileBtns.Align := alTop
    else
    begin
      pnlFileBtns.Align := alNone;
      pnlFileBtns.Height := 0;
    end;
  end;
  if Assigned(lstFiles) then
  begin
    lstFiles.Visible := ShowFiles;
    if ShowFiles then
      lstFiles.Align := alClient
    else
    begin
      lstFiles.Align := alNone;
      lstFiles.Height := 0;
    end;
  end;
end;

procedure TfrmSourceLabWorkspace.ApplyLeftColumnWidth;
var
  RootW, Target, MinW, MaxW, EditorMin: Integer;
begin
  if (scrLeft = nil) or (pnlRoot = nil) then Exit;
  RootW := pnlRoot.ClientWidth;
  if RootW < Dpi(200) then Exit;
  MinW := Dpi(300);
  MaxW := Dpi(520);
  EditorMin := Dpi(280);
  { ~40% of the tab for the wizard column; editor keeps the rest. }
  Target := (RootW * 2) div 5;
  if Target < MinW then
    Target := MinW;
  if Target > MaxW then
    Target := MaxW;
  if RootW - Target < EditorMin then
    Target := Max(MinW, RootW - EditorMin);
  if scrLeft.Width <> Target then
    scrLeft.Width := Target;
end;

function TfrmSourceLabWorkspace.TextPx(AFont: TFont; const S: string): Integer;
var
  Bmp: TBitmap;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(AFont);
    Result := Bmp.Canvas.TextWidth(S);
  finally
    Bmp.Free;
  end;
end;

function TfrmSourceLabWorkspace.GroupChrome: Integer;
begin
  { TsGroupBox caption + border; AlphaControls skins vary slightly. }
  Result := Dpi(26);
end;

function TfrmSourceLabWorkspace.HostPadV: Integer;
begin
  Result := Dpi(14) + Dpi(6);
end;

function TfrmSourceLabWorkspace.LayoutButtonGrid(APanel: TsPanel;
  const ABtns: array of TsButton; ACols: Integer): Integer;
var
  I, N, Cols, Rows, Col, Row, Pad, Gap, CellW, CellH, H, W: Integer;
begin
  Result := Dpi(34);
  if (APanel = nil) or (Length(ABtns) = 0) then Exit;
  N := Length(ABtns);
  Cols := Max(1, ACols);
  if APanel.ClientWidth < Dpi(40) then
  begin
    { Parent not sized yet — reserve rows; place on next layout pass. }
    Rows := (N + Cols - 1) div Cols;
    Result := Dpi(4) + Rows * (Dpi(28) + Dpi(4)) + Dpi(4);
    if APanel.Height <> Result then
      APanel.Height := Result;
    Exit;
  end;
  Pad := Dpi(4);
  Gap := Dpi(4);
  CellH := Dpi(28);
  { Fewer columns when a translated caption does not fit in its cell. }
  W := 0;
  for I := 0 to N - 1 do
    if ABtns[I] <> nil then
      W := Max(W, TextPx(ABtns[I].Font, ABtns[I].Caption) + Dpi(14));
  while (Cols > 1) and ((APanel.ClientWidth - Pad * 2 - Gap * (Cols - 1)) div Cols < W) do
    Dec(Cols);
  Rows := (N + Cols - 1) div Cols;
  H := Pad + Rows * (CellH + Gap) - Gap + Pad;
  if H < Dpi(34) then
    H := Dpi(34);
  if APanel.Height <> H then
    APanel.Height := H;
  { Force WinControl to update ClientWidth after Height change. }
  APanel.Realign;
  CellW := Max(Dpi(56), (APanel.ClientWidth - Pad * 2 - Gap * (Cols - 1)) div Cols);
  for I := 0 to N - 1 do
  begin
    if ABtns[I] = nil then Continue;
    Col := I mod Cols;
    Row := I div Cols;
    ABtns[I].Align := alNone;
    ABtns[I].Anchors := [akLeft, akTop];
    ABtns[I].SetBounds(Pad + Col * (CellW + Gap), Pad + Row * (CellH + Gap),
      CellW, CellH);
  end;
  Result := H;
end;

procedure TfrmSourceLabWorkspace.BuildUi;
  procedure Stack(AControl: TControl; AAlign: TAlign);
  begin
    if AAlign = alTop then
      AControl.Top := 100000
    else if AAlign = alBottom then
      AControl.Top := -100000;
    AControl.Align := AAlign;
  end;

  function MakePanel(AParent: TWinControl; AAlign: TAlign; ASize: Integer): TsPanel;
  begin
    Result := TsPanel.Create(Self);
    Result.Parent := AParent;
    Result.BevelOuter := bvNone;
    Result.ParentBackground := True;
    if AAlign in [alTop, alBottom] then
      Result.Height := ASize
    else if AAlign in [alLeft, alRight] then
      Result.Width := ASize;
    Stack(Result, AAlign);
  end;

  function MakeGroup(AParent: TWinControl; AAlign: TAlign; ASize: Integer): TsGroupBox;
  begin
    Result := TsGroupBox.Create(Self);
    Result.Parent := AParent;
    Result.AlignWithMargins := True;
    Result.Margins.SetBounds(Dpi(8), Dpi(4), Dpi(6), Dpi(4));
    Result.Font.Style := [fsBold];
    if AAlign in [alTop, alBottom] then
      Result.Height := ASize;
    Stack(Result, AAlign);
  end;

  function GroupHost(AGroup: TsGroupBox): TsPanel;
  begin
    Result := TsPanel.Create(Self);
    Result.Parent := AGroup;
    Result.BevelOuter := bvNone;
    Result.ParentBackground := True;
    Result.ParentFont := False;
    Result.Font.Name := FONT_SEGOE_UI;
    Result.Font.Size := 9;
    Result.Font.Style := [];
    Result.AlignWithMargins := True;
    Result.Margins.SetBounds(Dpi(8), Dpi(14), Dpi(8), Dpi(6));
    Result.Align := alClient;
  end;

  function MakeBtn(AParent: TWinControl; AClick: TNotifyEvent): TsButton;
  begin
    Result := TsButton.Create(Self);
    Result.Parent := AParent;
    Result.Height := Dpi(28);
    Result.Align := alNone;
    Result.Anchors := [akLeft, akTop];
    Result.OnClick := AClick;
  end;

begin
  FExtraFiles := TStringList.Create;
  FExtraFiles.Sorted := False;
  FLeftLayoutBusy := False;
  FSourceUserSized := False;
  FLangUserSized := False;
  FLogUserSized := False;
  FLogRatio := 1 / 3;
  FLang := sllPython;
  Color := clBtnFace;
  Font.Name := FONT_SEGOE_UI;
  Font.Size := 9;
  DoubleBuffered := True;
  OnResize := RootResize;

  { Low window: the tab scrolls. pnlRoot is alNone so its minimum heights never
    push the main window beyond the monitor. }
  scrRoot := TsScrollBox.Create(Self);
  scrRoot.Parent := Self;
  scrRoot.Align := alClient;
  scrRoot.BorderStyle := bsNone;
  scrRoot.AutoMouseWheel := True;
  scrRoot.HorzScrollBar.Visible := False;
  scrRoot.VertScrollBar.Tracking := True;
  scrRoot.OnResize := RootResize;
  pnlRoot := MakePanel(scrRoot, alNone, 0);
  pnlRoot.OnResize := RootResize;

  pnlGuide := MakePanel(pnlRoot, alTop, Dpi(48));
  pbGuide := TPaintBox.Create(Self);
  pbGuide.Parent := pnlGuide;
  pbGuide.Align := alClient;
  pbGuide.OnPaint := GuidePaint;
  lblGuide := TsLabel.Create(Self);
  lblGuide.Parent := pnlGuide;
  lblGuide.AlignWithMargins := True;
  lblGuide.Margins.SetBounds(Dpi(12), Dpi(8), Dpi(12), Dpi(6));
  lblGuide.Align := alClient;
  lblGuide.WordWrap := True;
  lblGuide.Transparent := True;
  lblGuide.Font.Size := 10;
  lblGuide.Font.Style := [fsBold];

  { Scrollable left column — groups sized to content; scroll instead of clip. }
  scrLeft := TsScrollBox.Create(Self);
  scrLeft.Parent := pnlRoot;
  scrLeft.Align := alLeft;
  scrLeft.Width := Dpi(400);
  scrLeft.Constraints.MinWidth := Dpi(300);
  scrLeft.BorderStyle := bsNone;
  scrLeft.AutoMouseWheel := True;
  scrLeft.HorzScrollBar.Visible := False;
  scrLeft.VertScrollBar.Visible := True;
  scrLeft.VertScrollBar.Tracking := True;
  scrLeft.OnResize := LeftColumnResize;

  { Fill the left viewport so vertical splitters resize panels in place. }
  pnlLeft := MakePanel(scrLeft, alClient, 0);
  pnlLeft.AlignWithMargins := False;

  { Source: checkboxes always; file list only when "external files" is on. }
  grpSource := MakeGroup(pnlLeft, alTop, Dpi(110));
  grpSource.Constraints.MinHeight := Dpi(96);
  pnlSourceHost := GroupHost(grpSource);
  rbOpenFile := TsCheckBox.Create(Self);
  rbOpenFile.Parent := pnlSourceHost;
  rbOpenFile.Align := alTop;
  rbOpenFile.Height := Dpi(22);
  rbOpenFile.Checked := True;
  rbOpenFile.OnClick := SourceModeClick;
  rbSelectedLines := TsCheckBox.Create(Self);
  rbSelectedLines.Parent := pnlSourceHost;
  rbSelectedLines.Align := alTop;
  rbSelectedLines.Height := Dpi(22);
  rbSelectedLines.OnClick := SourceModeClick;
  rbExtraFiles := TsCheckBox.Create(Self);
  rbExtraFiles.Parent := pnlSourceHost;
  rbExtraFiles.Align := alTop;
  rbExtraFiles.Height := Dpi(22);
  rbExtraFiles.OnClick := SourceModeClick;
  pnlFileBtns := MakePanel(pnlSourceHost, alTop, Dpi(36));
  pnlFileBtns.Constraints.MinHeight := Dpi(34);
  btnAddFiles := MakeBtn(pnlFileBtns, AddFilesClick);
  btnRemoveFiles := MakeBtn(pnlFileBtns, RemoveFilesClick);
  btnClearFiles := MakeBtn(pnlFileBtns, ClearFilesClick);
  lstFiles := TsListBox.Create(Self);
  lstFiles.Parent := pnlSourceHost;
  lstFiles.Align := alClient;
  lstFiles.Constraints.MinHeight := Dpi(48);

  splSourceLang := TsSplitter.Create(Self);
  splSourceLang.Parent := pnlLeft;
  splSourceLang.Height := Dpi(5);
  splSourceLang.Top := 100000; { after Source in the alTop stack }
  splSourceLang.Align := alTop;
  splSourceLang.Cursor := crVSplit;
  splSourceLang.MinSize := Dpi(96);
  splSourceLang.OnMoved := SourceLangSplitterMoved;

  grpLang := MakeGroup(pnlLeft, alTop, Dpi(110));
  grpLang.Constraints.MinHeight := Dpi(96);
  pnlLangHost := GroupHost(grpLang);
  pbLangs := TPaintBox.Create(Self);
  pbLangs.Parent := pnlLangHost;
  pbLangs.Align := alClient;
  pbLangs.OnPaint := LangsPaint;
  pbLangs.OnMouseDown := LangsMouseDown;

  splLangPrompt := TsSplitter.Create(Self);
  splLangPrompt.Parent := pnlLeft;
  splLangPrompt.Height := Dpi(5);
  splLangPrompt.Top := 100000; { after Language in the alTop stack }
  splLangPrompt.Align := alTop;
  splLangPrompt.Cursor := crVSplit;
  splLangPrompt.MinSize := Dpi(96);
  splLangPrompt.OnMoved := LangPromptSplitterMoved;

  { Prompt fills the remaining left column (resizable via splitters above). }
  grpPrompt := MakeGroup(pnlLeft, alClient, 0);
  grpPrompt.Constraints.MinHeight := Dpi(140);
  pnlPromptHost := GroupHost(grpPrompt);
  pnlPromptBtns := MakePanel(pnlPromptHost, alBottom, Dpi(36));
  pnlPromptBtns.Constraints.MinHeight := Dpi(34);
  btnGenerate := MakeBtn(pnlPromptBtns, GenerateClick);
  btnHelp := MakeBtn(pnlPromptBtns, HelpClick);
  btnClearPrompt := MakeBtn(pnlPromptBtns, ClearPromptClick);
  memPrompt := TsMemo.Create(Self);
  memPrompt.Parent := pnlPromptHost;
  memPrompt.Align := alClient;
  memPrompt.ScrollBars := ssVertical;
  memPrompt.WantReturns := True;
  memPrompt.Constraints.MinHeight := Dpi(56);

  splLeft := TsSplitter.Create(Self);
  splLeft.Parent := pnlRoot;
  splLeft.Left := scrLeft.Width;
  splLeft.Align := alLeft;
  splLeft.Width := Dpi(5);
  splLeft.MinSize := Dpi(280);

  pnlRight := MakePanel(pnlRoot, alClient, 0);

  grpLog := MakeGroup(pnlRight, alBottom, Dpi(150));
  grpLog.Constraints.MinHeight := Dpi(110);
  pnlLogHost := GroupHost(grpLog);
  lblStatus := TsLabel.Create(Self);
  lblStatus.Parent := pnlLogHost;
  lblStatus.Align := alTop;
  lblStatus.Height := Dpi(20);
  memLog := TsMemo.Create(Self);
  memLog.Parent := pnlLogHost;
  memLog.Align := alClient;
  memLog.ScrollBars := ssVertical;
  memLog.ReadOnly := True;
  memLog.Color := $00F7FAFC;

  splLog := TsSplitter.Create(Self);
  splLog.Parent := pnlRight;
  splLog.Align := alBottom;
  splLog.Height := Dpi(5);
  splLog.Cursor := crVSplit;
  splLog.MinSize := Dpi(100);
  splLog.OnMoved := LogSplitterMoved;

  grpEditor := MakeGroup(pnlRight, alClient, 0);
  grpEditor.Constraints.MinHeight := Dpi(100);
  pnlEditorHost := GroupHost(grpEditor);
  pnlEditorBtns := MakePanel(pnlEditorHost, alBottom, Dpi(36));
  pnlEditorBtns.Constraints.MinHeight := Dpi(34);
  btnSave := MakeBtn(pnlEditorBtns, SaveClick);
  btnExport := MakeBtn(pnlEditorBtns, ExportClick);
  btnOpenFolder := MakeBtn(pnlEditorBtns, OpenFolderClick);
  btnCopy := MakeBtn(pnlEditorBtns, CopyClick);
  btnValidate := MakeBtn(pnlEditorBtns, ValidateClick);
  btnFix := MakeBtn(pnlEditorBtns, FixClick);
  btnIndent := MakeBtn(pnlEditorBtns, IndentClick);
  memCode := TsMemo.Create(Self);
  memCode.Parent := pnlEditorHost;
  memCode.Align := alClient;
  memCode.ScrollBars := ssBoth;
  memCode.WordWrap := False;
  memCode.WantReturns := True;
  memCode.WantTabs := True;
  memCode.Font.Name := FONT_CONSOLAS;
  memCode.Font.Charset := DEFAULT_CHARSET;
  memCode.Font.Size := 10;
  memCode.Constraints.MinHeight := Dpi(80);

  dlgOpen := TOpenDialog.Create(Self);
  dlgOpen.Options := [ofFileMustExist, ofAllowMultiSelect, ofPathMustExist];
  dlgOpen.Filter := ValidatableSourceOpenDialogFilter;
  dlgSave := TSaveDialog.Create(Self);
  dlgSave.Options := [ofOverwritePrompt, ofPathMustExist];

  BuildEditPopupMenus;
  SyncSourceExtrasVisible;
  ApplyLanguage;
  ApplyLeftColumnWidth;
  LayoutLeftColumn;
  LayoutRightColumn;
end;

procedure TfrmSourceLabWorkspace.BuildEditPopupMenus;
  function AddItem(APop: TPopupMenu; const ACaption: string;
    AClick: TNotifyEvent; AMemo: TCustomMemo): TMenuItem;
  begin
    Result := TMenuItem.Create(APop);
    Result.Caption := ACaption;
    Result.OnClick := AClick;
    Result.Tag := NativeInt(AMemo);
    APop.Items.Add(Result);
  end;
  procedure AddSep(APop: TPopupMenu);
  var
    Sep: TMenuItem;
  begin
    Sep := TMenuItem.Create(APop);
    Sep.Caption := '-';
    APop.Items.Add(Sep);
  end;
  procedure BuildOne(AMemo: TsMemo; var APop: TPopupMenu);
  begin
    if AMemo = nil then Exit;
    if Assigned(APop) then
    begin
      APop.Free;
      APop := nil;
    end;
    APop := TPopupMenu.Create(Self);
    APop.OnPopup := MemoPopupPopup;
    { Captions filled in ApplyEditPopupCaptions; shortcuts shown in text
      (not ShortCut) so the main form menu does not double-bind them. }
    AddItem(APop, '', MemoPopupUndo, AMemo);
    AddSep(APop);
    AddItem(APop, '', MemoPopupCut, AMemo);
    AddItem(APop, '', MemoPopupCopy, AMemo);
    AddItem(APop, '', MemoPopupPaste, AMemo);
    AddSep(APop);
    AddItem(APop, '', MemoPopupSelectAll, AMemo);
    AMemo.PopupMenu := APop;
    AMemo.OnKeyDown := MemoEditKeyDown;
  end;
begin
  BuildOne(memPrompt, popPrompt);
  BuildOne(memCode, popCode);
end;

procedure TfrmSourceLabWorkspace.ApplyEditPopupCaptions;
  procedure Fill(APop: TPopupMenu);
  begin
    if (APop = nil) or (APop.Items.Count < 7) then Exit;
    { 0 Undo | 1 sep | 2 Cut | 3 Copy | 4 Paste | 5 sep | 6 Select all }
    APop.Items[0].Caption := TrText('Undo') + ' (Ctrl+Z)';
    APop.Items[2].Caption := TrText('Cut') + ' (Ctrl+X)';
    APop.Items[3].Caption := TrText('Copy') + ' (Ctrl+C)';
    APop.Items[4].Caption := TrText('Paste') + ' (Ctrl+V)';
    APop.Items[6].Caption := TrText('Select all') + ' (Ctrl+A)';
  end;
begin
  Fill(popPrompt);
  Fill(popCode);
end;

function TfrmSourceLabWorkspace.MemoFromMenuSender(Sender: TObject): TCustomMemo;
begin
  Result := nil;
  if Sender is TMenuItem then
    Result := TCustomMemo(TMenuItem(Sender).Tag);
end;

function TfrmSourceLabWorkspace.MemoByHandle(AHwnd: HWND): TCustomMemo;
begin
  Result := nil;
  if (AHwnd = 0) then Exit;
  if Assigned(memPrompt) and memPrompt.HandleAllocated and
     (AHwnd = memPrompt.Handle) then
    Result := memPrompt
  else if Assigned(memCode) and memCode.HandleAllocated and
          (AHwnd = memCode.Handle) then
    Result := memCode;
end;

procedure TfrmSourceLabWorkspace.MemoEditKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  M: TCustomMemo;
  K: Word;
begin
  if not (Sender is TCustomMemo) then Exit;
  M := TCustomMemo(Sender);
  if not ((ssCtrl in Shift) and not (ssAlt in Shift) and not (ssShift in Shift)) then
    Exit;
  K := Key;
  if (K >= Ord('a')) and (K <= Ord('z')) then
    Dec(K, 32);
  case K of
    Ord('A'):
      begin
        M.SelectAll;
        Key := 0;
      end;
    Ord('C'):
      begin
        if M.SelLength > 0 then
          M.CopyToClipboard;
        Key := 0;
      end;
    Ord('X'):
      begin
        if (not M.ReadOnly) and (M.SelLength > 0) then
          M.CutToClipboard;
        Key := 0;
      end;
    Ord('V'):
      begin
        if not M.ReadOnly then
          M.PasteFromClipboard;
        Key := 0;
      end;
    Ord('Z'):
      begin
        if not M.ReadOnly then
          M.Undo;
        Key := 0;
      end;
  end;
end;

procedure TfrmSourceLabWorkspace.MemoPopupPopup(Sender: TObject);
var
  Pop: TPopupMenu;
  M: TCustomMemo;
  I: Integer;
begin
  if not (Sender is TPopupMenu) then Exit;
  Pop := TPopupMenu(Sender);
  M := nil;
  for I := 0 to Pop.Items.Count - 1 do
    if Pop.Items[I].Tag <> 0 then
    begin
      M := TCustomMemo(Pop.Items[I].Tag);
      Break;
    end;
  if M = nil then Exit;
  { 0 Undo | 2 Cut | 3 Copy | 4 Paste | 6 Select all }
  if Pop.Items.Count > 0 then
    Pop.Items[0].Enabled := (not M.ReadOnly) and (M.Perform(EM_CANUNDO, 0, 0) <> 0);
  if Pop.Items.Count > 2 then
    Pop.Items[2].Enabled := (not M.ReadOnly) and (M.SelLength > 0);
  if Pop.Items.Count > 3 then
    Pop.Items[3].Enabled := M.SelLength > 0;
  if Pop.Items.Count > 4 then
    Pop.Items[4].Enabled := not M.ReadOnly;
  if Pop.Items.Count > 6 then
    Pop.Items[6].Enabled := Length(M.Text) > 0;
end;

procedure TfrmSourceLabWorkspace.MemoPopupSelectAll(Sender: TObject);
var
  M: TCustomMemo;
begin
  M := MemoFromMenuSender(Sender);
  if M = nil then Exit;
  M.SelectAll;
  if M.CanFocus then
    M.SetFocus;
end;

procedure TfrmSourceLabWorkspace.MemoPopupCopy(Sender: TObject);
var
  M: TCustomMemo;
begin
  M := MemoFromMenuSender(Sender);
  if Assigned(M) and (M.SelLength > 0) then
    M.CopyToClipboard;
end;

procedure TfrmSourceLabWorkspace.MemoPopupCut(Sender: TObject);
var
  M: TCustomMemo;
begin
  M := MemoFromMenuSender(Sender);
  if Assigned(M) and (not M.ReadOnly) and (M.SelLength > 0) then
    M.CutToClipboard;
end;

procedure TfrmSourceLabWorkspace.MemoPopupPaste(Sender: TObject);
var
  M: TCustomMemo;
begin
  M := MemoFromMenuSender(Sender);
  if Assigned(M) and (not M.ReadOnly) then
    M.PasteFromClipboard;
end;

procedure TfrmSourceLabWorkspace.MemoPopupUndo(Sender: TObject);
var
  M: TCustomMemo;
begin
  M := MemoFromMenuSender(Sender);
  if Assigned(M) and (not M.ReadOnly) then
    M.Undo;
end;

procedure TfrmSourceLabWorkspace.LayoutGuide;
var
  Need: Integer;
begin
  if not Assigned(pnlGuide) then Exit;
  Need := Dpi(48);
  if Assigned(lblGuide) then
    Need := Max(Need, Dpi(16) + ((TextPx(lblGuide.Font, lblGuide.Caption) div
      Max(Dpi(200), pnlGuide.ClientWidth - Dpi(24))) + 1) * Dpi(18));
  if pnlGuide.Height <> Need then
    pnlGuide.Height := Need;
end;

procedure TfrmSourceLabWorkspace.LayoutRightColumn;
var
  EditBtnH, LogH, Cap, EditorMin: Integer;
begin
  if pnlRight = nil then Exit;
  EditBtnH := LayoutButtonGrid(pnlEditorBtns,
    [btnSave, btnExport, btnOpenFolder, btnCopy, btnValidate, btnFix, btnIndent],
    EditorActionCols);
  if (pnlEditorBtns <> nil) and (pnlEditorBtns.Height <> EditBtnH) then
    pnlEditorBtns.Height := EditBtnH;
  if grpLog = nil then Exit;
  EditorMin := Dpi(160);
  LogH := Max(grpLog.Constraints.MinHeight, Dpi(140));
  if pnlRight.ClientHeight > 0 then
  begin
    if FLogUserSized and (FLogRatio > 0.05) and (FLogRatio < 0.85) then
      LogH := Round(pnlRight.ClientHeight * FLogRatio)
    else
    begin
      Cap := Max(grpLog.Constraints.MinHeight, pnlRight.ClientHeight div 3);
      LogH := Cap;
    end;
    if LogH > pnlRight.ClientHeight - EditorMin then
      LogH := Max(grpLog.Constraints.MinHeight, pnlRight.ClientHeight - EditorMin);
    if LogH < grpLog.Constraints.MinHeight then
      LogH := grpLog.Constraints.MinHeight;
  end;
  if grpLog.Height <> LogH then
    grpLog.Height := LogH;
end;

procedure TfrmSourceLabWorkspace.LayoutLeftColumn;
var
  ChkH, SelH, ListMin, FileBtnH, PromptBtnH: Integer;
  ChipH, SrcH, LangH: Integer;
  ShowFiles: Boolean;
begin
  if (pnlLeft = nil) or (scrLeft = nil) or (grpSource = nil) or (grpLang = nil) or
     (grpPrompt = nil) then
    Exit;
  if FLeftLayoutBusy then Exit;
  if scrLeft.ClientHeight < Dpi(40) then
    FfFitScrolled(scrRoot, pnlRoot, Dpi(480));
  if scrLeft.ClientHeight < Dpi(40) then Exit;
  FLeftLayoutBusy := True;
  try
    ApplyLeftColumnWidth;
    LayoutGuide;
    SyncSourceExtrasVisible;
    ShowFiles := UsingExtraFiles;

    ChkH := Dpi(22);
    SelH := ChkH;
    { A long caption takes a second line instead of being cut. }
    rbSelectedLines.WordWrap := True;
    if (pnlSourceHost.ClientWidth > Dpi(80)) and
       (TextPx(rbSelectedLines.Font, rbSelectedLines.Caption) + Dpi(28) > pnlSourceHost.ClientWidth) then
      SelH := Dpi(36);
    if rbSelectedLines.Height <> SelH then
      rbSelectedLines.Height := SelH;
    ListMin := Dpi(48);
    FileBtnH := 0;
    if ShowFiles then
      FileBtnH := LayoutButtonGrid(pnlFileBtns,
        [btnAddFiles, btnRemoveFiles, btnClearFiles], 3);
    PromptBtnH := LayoutButtonGrid(pnlPromptBtns,
      [btnGenerate, btnHelp, btnClearPrompt], PromptActionCols);

    ChipH := Dpi(10) + LangChipRows * Dpi(34) + Dpi(10);

    if ShowFiles then
      SrcH := GroupChrome + HostPadV + ChkH * 2 + SelH + FileBtnH + ListMin + Dpi(4)
    else
      SrcH := GroupChrome + HostPadV + ChkH * 2 + SelH + Dpi(4);
    SrcH := Max(SrcH, grpSource.Constraints.MinHeight);
    LangH := GroupChrome + HostPadV + ChipH;
    LangH := Max(LangH, grpLang.Constraints.MinHeight);

    { Source / Language keep content height unless the user dragged a splitter. }
    if (not FSourceUserSized) and (grpSource.Height <> SrcH) then
      grpSource.Height := SrcH;
    if (not FLangUserSized) and (grpLang.Height <> LangH) then
      grpLang.Height := LangH;
    { Ask the AI is alClient — splitters give it the remaining space. }
    FfFitScrolled(scrRoot, pnlRoot, pnlGuide.Height + grpSource.Height + grpLang.Height +
      Max(grpPrompt.Constraints.MinHeight + Dpi(70), Dpi(156) + PromptBtnH));

    if ShowFiles then
    begin
      FileBtnH := LayoutButtonGrid(pnlFileBtns,
        [btnAddFiles, btnRemoveFiles, btnClearFiles], 3);
      if pnlFileBtns.Height <> FileBtnH then
        pnlFileBtns.Height := FileBtnH;
      if (pnlSourceHost <> nil) and pnlSourceHost.HandleAllocated and
         (lstFiles <> nil) and (lstFiles.Height < ListMin) and
         (not FSourceUserSized) then
      begin
        Inc(SrcH, ListMin - lstFiles.Height);
        if grpSource.Height <> SrcH then
          grpSource.Height := SrcH;
      end;
    end;
    PromptBtnH := LayoutButtonGrid(pnlPromptBtns,
      [btnGenerate, btnHelp, btnClearPrompt], PromptActionCols);
    if pnlPromptBtns.Height <> PromptBtnH then
      pnlPromptBtns.Height := PromptBtnH;

    LayoutRightColumn;

    if Assigned(pbLangs) then
      pbLangs.Invalidate;
  finally
    FLeftLayoutBusy := False;
  end;
end;

procedure TfrmSourceLabWorkspace.SourceLangSplitterMoved(Sender: TObject);
begin
  FSourceUserSized := True;
  if Assigned(pbLangs) then
    pbLangs.Invalidate;
end;

procedure TfrmSourceLabWorkspace.LangPromptSplitterMoved(Sender: TObject);
begin
  FLangUserSized := True;
  if Assigned(pbLangs) then
    pbLangs.Invalidate;
end;

procedure TfrmSourceLabWorkspace.LogSplitterMoved(Sender: TObject);
begin
  if (pnlRight = nil) or (grpLog = nil) or (pnlRight.ClientHeight <= 0) then
    Exit;
  FLogUserSized := True;
  FLogRatio := grpLog.Height / pnlRight.ClientHeight;
  if FLogRatio < 0.05 then
    FLogRatio := 0.05;
  if FLogRatio > 0.85 then
    FLogRatio := 0.85;
end;

procedure TfrmSourceLabWorkspace.LeftColumnResize(Sender: TObject);
begin
  LayoutLeftColumn;
end;

procedure TfrmSourceLabWorkspace.RootResize(Sender: TObject);
begin
  ApplyLeftColumnWidth;
  LayoutLeftColumn;
end;

procedure TfrmSourceLabWorkspace.GuidePaint(Sender: TObject);
var
  R: TRect;
begin
  if pbGuide = nil then Exit;
  R := pbGuide.ClientRect;
  pbGuide.Canvas.Brush.Color := $00F8F0E8;
  pbGuide.Canvas.FillRect(R);
  pbGuide.Canvas.Pen.Color := $00D77800;
  pbGuide.Canvas.MoveTo(0, R.Bottom - 1);
  pbGuide.Canvas.LineTo(R.Right, R.Bottom - 1);
end;

procedure TfrmSourceLabWorkspace.LangsPaint(Sender: TObject);
var
  I: Integer;
  R, Ring: TRect;
  Lang: TSourceLabLang;
  Title: string;
  TS: TSize;
  Rad: Integer;
begin
  if pbLangs = nil then Exit;
  pbLangs.Canvas.Brush.Color := clWindow;
  pbLangs.Canvas.FillRect(pbLangs.ClientRect);
  Rad := Dpi(10);
  for I := 0 to LangCount - 1 do
  begin
    Lang := TSourceLabLang(I);
    R := LangChipRect(I);
    if Lang = FLang then
    begin
      { Outer accent ring so the selected language stands out from the grid. }
      Ring := R;
      InflateRect(Ring, Dpi(2), Dpi(2));
      pbLangs.Canvas.Brush.Style := bsClear;
      pbLangs.Canvas.Pen.Width := Max(2, Dpi(2));
      pbLangs.Canvas.Pen.Color := $00D77800; { same accent as the guide strip }
      pbLangs.Canvas.RoundRect(Ring.Left, Ring.Top, Ring.Right, Ring.Bottom,
        Rad + Dpi(2), Rad + Dpi(2));
      { Filled chip + light inner edge for contrast on dark language colors. }
      pbLangs.Canvas.Brush.Style := bsSolid;
      pbLangs.Canvas.Brush.Color := LangColor(Lang);
      pbLangs.Canvas.Pen.Width := Max(2, Dpi(2));
      pbLangs.Canvas.Pen.Color := clWhite;
      pbLangs.Canvas.Font.Color := clWhite;
      pbLangs.Canvas.Font.Style := [fsBold];
      pbLangs.Canvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, Rad, Rad);
    end
    else
    begin
      pbLangs.Canvas.Brush.Style := bsSolid;
      pbLangs.Canvas.Brush.Color := $00F2F2F2;
      pbLangs.Canvas.Pen.Width := 1;
      pbLangs.Canvas.Pen.Color := LangColor(Lang);
      pbLangs.Canvas.Font.Color := LangColor(Lang);
      pbLangs.Canvas.Font.Style := [fsBold];
      pbLangs.Canvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, Rad, Rad);
    end;
    Title := LangTitle(Lang);
    pbLangs.Canvas.Brush.Style := bsClear;
    TS := pbLangs.Canvas.TextExtent(Title);
    pbLangs.Canvas.TextOut(R.Left + (R.Width - TS.cx) div 2,
      R.Top + (R.Height - TS.cy) div 2, Title);
    pbLangs.Canvas.Brush.Style := bsSolid;
    pbLangs.Canvas.Pen.Width := 1;
  end;
end;

procedure TfrmSourceLabWorkspace.LangsMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
  R: TRect;
begin
  if Button <> mbLeft then Exit;
  for I := 0 to LangCount - 1 do
  begin
    R := LangChipRect(I);
    if PtInRect(R, Point(X, Y)) then
    begin
      FLang := TSourceLabLang(I);
      pbLangs.Invalidate;
      UpdateEditorCaption;
      AppendLog(Format(TrText('SrcLab.Log.Lang'), [LangTitle(FLang)]));
      Exit;
    end;
  end;
end;

procedure TfrmSourceLabWorkspace.SourceModeClick(Sender: TObject);
begin
  if FBusy then Exit;
  if Sender = rbOpenFile then
  begin
    if rbOpenFile.Checked then
    begin
      rbSelectedLines.Checked := False;
      rbExtraFiles.Checked := False;
    end;
  end
  else if Sender = rbSelectedLines then
  begin
    if rbSelectedLines.Checked then
    begin
      rbOpenFile.Checked := False;
      rbExtraFiles.Checked := False;
    end;
  end
  else if Sender = rbExtraFiles then
  begin
    if rbExtraFiles.Checked then
    begin
      rbOpenFile.Checked := False;
      rbSelectedLines.Checked := False;
    end;
  end;
  if not (rbOpenFile.Checked or rbSelectedLines.Checked or rbExtraFiles.Checked) then
    rbOpenFile.Checked := True;
  { Source height depends on Extra Files — recompute instead of keeping a drag size. }
  FSourceUserSized := False;
  SyncSourceExtrasVisible;
  LayoutLeftColumn;
end;

procedure TfrmSourceLabWorkspace.AddFilesClick(Sender: TObject);
var
  I: Integer;
  P: string;
begin
  if not dlgOpen.Execute then Exit;
  for I := 0 to dlgOpen.Files.Count - 1 do
  begin
    P := ExpandFileName(dlgOpen.Files[I]);
    if (P <> '') and (FExtraFiles.IndexOf(P) < 0) then
    begin
      FExtraFiles.Add(P);
      lstFiles.Items.Add(P);
    end;
  end;
  rbExtraFiles.Checked := True;
  SourceModeClick(rbExtraFiles);
end;

procedure TfrmSourceLabWorkspace.RemoveFilesClick(Sender: TObject);
var
  I: Integer;
  P: string;
begin
  I := lstFiles.ItemIndex;
  if I < 0 then Exit;
  P := lstFiles.Items[I];
  lstFiles.Items.Delete(I);
  I := FExtraFiles.IndexOf(P);
  if I >= 0 then
    FExtraFiles.Delete(I);
end;

procedure TfrmSourceLabWorkspace.ClearFilesClick(Sender: TObject);
begin
  FExtraFiles.Clear;
  lstFiles.Clear;
end;

procedure TfrmSourceLabWorkspace.SetBusy(AValue: Boolean);
begin
  FBusy := AValue;
  btnGenerate.Enabled := not AValue;
  btnValidate.Enabled := not AValue;
  btnFix.Enabled := not AValue;
  btnSave.Enabled := not AValue;
  if Assigned(btnIndent) then
    btnIndent.Enabled := not AValue;
  if AValue then
    lblStatus.Caption := TrText('SrcLab.Status.Working')
  else
    lblStatus.Caption := TrText('SrcLab.Status.Ready');
end;

procedure TfrmSourceLabWorkspace.AppendLog(const ALine: string);
begin
  if memLog = nil then Exit;
  memLog.Lines.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + ALine);
  memLog.SelStart := Length(memLog.Text);
end;

function TfrmSourceLabWorkspace.ComposeFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'fastfile_assistant';
  ForceDirectories(Result);
end;

function TfrmSourceLabWorkspace.SuggestFileName: string;
begin
  Result := TPath.Combine(ComposeFolder,
    Format('source_lab_%s%s', [FormatDateTime('yyyymmdd_hhnnss', Now), LangExt(FLang)]));
end;

{ Cap head-read like ReadComposeSourceSample: never LoadFromFile whole path
  (TStrings.LoadFromStream assigns Stream.Size to Integer under $R+ → ERangeError on GB+). }
function ReadLabFileHeadSample(const APath: string; AMaxLines, AMaxBytes: Integer): string;
var
  FS: TFileStream;
  Bytes: TBytes;
  Sz: Int64;
  n, i, Lines, LastLf, CapBytes: Integer;
  S: string;
  Truncated: Boolean;
begin
  Result := '';
  if (APath = '') or (not FileExists(APath)) then Exit;
  CapBytes := AMaxBytes;
  if CapBytes <= 0 then
    CapBytes := 12000;
  if AMaxLines <= 0 then
    AMaxLines := 80;
  try
    FS := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      Sz := FS.Size;
      if Sz <= 0 then
        n := 0
      else if Sz > CapBytes then
        n := CapBytes
      else
        n := Integer(Sz);
      SetLength(Bytes, n);
      if n > 0 then
        FS.ReadBuffer(Pointer(Bytes)^, n);
      Truncated := Sz > n;
    finally
      FS.Free;
    end;
    try
      S := TEncoding.UTF8.GetString(Bytes);
    except
      S := TEncoding.Default.GetString(Bytes);
    end;
    Lines := 0;
    LastLf := 0;
    for i := 1 to Length(S) do
      if S[i] = #10 then
      begin
        Inc(Lines);
        LastLf := i;
        if Lines >= AMaxLines then
        begin
          Result := Copy(S, 1, i);
          Exit;
        end;
      end;
    if Truncated and (LastLf > 0) and (LastLf < Length(S)) then
      Result := Copy(S, 1, LastLf)
    else
      Result := S;
  except
    Result := '';
  end;
end;

function TfrmSourceLabWorkspace.GatherContextSample: string;
var
  OpenPath, Lines: string;
  I: Integer;
begin
  Result := '';
  if rbSelectedLines.Checked and Assigned(OnGetSelectedLines) then
  begin
    if OnGetSelectedLines(Lines) and (Trim(Lines) <> '') then
      Exit(Copy(Lines, 1, 12000));
  end;
  if rbOpenFile.Checked and Assigned(OnGetOpenFile) then
  begin
    OpenPath := Trim(OnGetOpenFile);
    if (OpenPath <> '') and FileExists(OpenPath) then
      Exit(Copy(ReadLabFileHeadSample(OpenPath, 80, 12000), 1, 12000));
  end;
  if rbExtraFiles.Checked and (FExtraFiles.Count > 0) then
  begin
    for I := 0 to Min(2, FExtraFiles.Count - 1) do
    begin
      if not FileExists(FExtraFiles[I]) then Continue;
      Result := Result + '--- ' + ExtractFileName(FExtraFiles[I]) + ' ---' + sLineBreak +
        ReadLabFileHeadSample(FExtraFiles[I], 40, 12000) + sLineBreak;
    end;
    Result := Copy(Result, 1, 12000);
  end;
end;

function TfrmSourceLabWorkspace.StripCodeFences(const S: string): string;
var
  T, OpenFence, CloseFence: string;
  P, Q, R: Integer;
begin
  T := Trim(S);
  { Prefer fenced block anywhere in the reply (```lang ... ```). }
  OpenFence := '```';
  P := PosBMH(OpenFence, T);
  if P > 0 then
  begin
    Delete(T, 1, P + Length(OpenFence) - 1);
    { Drop optional language tag on the opening fence line. }
    Q := PosBMH(#10, T);
    R := PosBMH(#13, T);
    if (R > 0) and ((Q = 0) or (R < Q)) then
      Q := R;
    if (Q > 0) and (Q <= 24) then
      Delete(T, 1, Q);
    while (Length(T) > 0) and CharInSet(T[1], [#10, #13]) do
      Delete(T, 1, 1);
    CloseFence := '```';
    Q := PosBMH(CloseFence, T);
    if Q > 0 then
      SetLength(T, Q - 1);
    T := Trim(T);
  end;
  Result := T;
end;

function TfrmSourceLabWorkspace.IndentWidthFor(ALang: TSourceLabLang): Integer;
begin
  case ALang of
    sllPython, sllPascal: Result := 4;
    sllHtml, sllJson: Result := 2;
  else
    Result := 4;
  end;
end;

function TfrmSourceLabWorkspace.UsesBraceIndent(ALang: TSourceLabLang): Boolean;
begin
  Result := ALang in [sllJavaScript, sllTypeScript, sllReact, sllJava, sllGo,
    sllCSharp, sllPhp, sllCpp, sllC, sllJson];
end;

function TfrmSourceLabWorkspace.UsesPythonIndent(ALang: TSourceLabLang): Boolean;
begin
  Result := ALang = sllPython;
end;

function TfrmSourceLabWorkspace.AdjustLightIndent(const S: string;
  ALang: TSourceLabLang): string;
var
  SL: TStringList;
  I, J, W, Level, OpenC, CloseC, Lead, MinLead, IndentLvl: Integer;
  Line, Trimmed, OutLine, Low: string;
  Spaces: string;
  Changed: Boolean;

  function LeadingSpaces(const ALine: string): Integer;
  var
    K: Integer;
  begin
    Result := 0;
    K := 1;
    while K <= Length(ALine) do
    begin
      if ALine[K] = ' ' then
        Inc(Result)
      else if ALine[K] = #9 then
        Inc(Result, W)
      else
        Break;
      Inc(K);
    end;
  end;

  function CountChar(const ALine: string; Ch: Char): Integer;
  var
    K: Integer;
  begin
    Result := 0;
    for K := 1 to Length(ALine) do
      if ALine[K] = Ch then
        Inc(Result);
  end;

  function StartsWithWord(const ALow, AWord: string): Boolean;
  var
    N: Integer;
  begin
    N := Length(AWord);
    Result := (Length(ALow) >= N) and (Copy(ALow, 1, N) = AWord) and
      ((Length(ALow) = N) or not CharInSet(ALow[N + 1], ['a'..'z', '0'..'9', '_']));
  end;

  function IsPythonDedentWord(const ALow: string): Boolean;
  begin
    Result := StartsWithWord(ALow, 'else') or StartsWithWord(ALow, 'elif') or
      StartsWithWord(ALow, 'except') or StartsWithWord(ALow, 'finally');
  end;

begin
  Result := S;
  if Trim(S) = '' then Exit;
  W := IndentWidthFor(ALang);
  Spaces := StringOfChar(' ', W);
  SL := TStringList.Create;
  try
    SL.Text := S;
    { 1) Expand tabs to spaces. }
    Changed := False;
    for I := 0 to SL.Count - 1 do
    begin
      Line := SL[I];
      if PosBMH(#9, Line) > 0 then
      begin
        OutLine := '';
        for J := 1 to Length(Line) do
          if Line[J] = #9 then
            OutLine := OutLine + Spaces
          else
            OutLine := OutLine + Line[J];
        SL[I] := OutLine;
        Changed := True;
      end;
    end;

    { 2) Dedent common leading spaces on non-blank lines. }
    MinLead := MaxInt;
    for I := 0 to SL.Count - 1 do
    begin
      if Trim(SL[I]) = '' then Continue;
      Lead := LeadingSpaces(SL[I]);
      if Lead < MinLead then
        MinLead := Lead;
    end;
    if (MinLead > 0) and (MinLead < MaxInt) then
    begin
      for I := 0 to SL.Count - 1 do
      begin
        if Trim(SL[I]) = '' then Continue;
        Lead := LeadingSpaces(SL[I]);
        if Lead >= MinLead then
          SL[I] := Copy(SL[I], MinLead + 1, MaxInt)
        else
          SL[I] := TrimLeft(SL[I]);
      end;
      Changed := True;
    end;

    { 3) Brace-aware reindent (C-like / JS / JSON…). }
    if UsesBraceIndent(ALang) then
    begin
      Level := 0;
      for I := 0 to SL.Count - 1 do
      begin
        Trimmed := Trim(SL[I]);
        if Trimmed = '' then
        begin
          SL[I] := '';
          Continue;
        end;
        OpenC := CountChar(Trimmed, '{') + CountChar(Trimmed, '[');
        CloseC := CountChar(Trimmed, '}') + CountChar(Trimmed, ']');
        IndentLvl := Level;
        if (Trimmed[1] = '}') or (Trimmed[1] = ']') then
          IndentLvl := Max(0, Level - Max(1, CloseC - OpenC));
        if IndentLvl < 0 then
          IndentLvl := 0;
        SL[I] := StringOfChar(' ', IndentLvl * W) + Trimmed;
        Level := Level + OpenC - CloseC;
        if Level < 0 then
          Level := 0;
      end;
      Changed := True;
    end
    { 4) Light Python fix: after a ":" line, ensure the next body is indented. }
    else if UsesPythonIndent(ALang) then
    begin
      Level := 0;
      for I := 0 to SL.Count - 1 do
      begin
        Trimmed := Trim(SL[I]);
        if Trimmed = '' then
        begin
          SL[I] := '';
          Continue;
        end;
        Low := LowerCase(Trimmed);
        IndentLvl := Level;
        if IsPythonDedentWord(Low) then
          IndentLvl := Max(0, Level - 1);
        { Top-level def/class/import/decorator reset. }
        if StartsWithWord(Low, 'def') or StartsWithWord(Low, 'class') or
           StartsWithWord(Low, 'import') or StartsWithWord(Low, 'from') or
           ((Length(Low) > 0) and (Low[1] = '@')) then
        begin
          SL[I] := Trimmed;
          if (Length(Trimmed) > 0) and (Trimmed[Length(Trimmed)] = ':') then
            Level := 1
          else
            Level := 0;
          Continue;
        end;
        SL[I] := StringOfChar(' ', IndentLvl * W) + Trimmed;
        if (Length(Trimmed) > 0) and (Trimmed[Length(Trimmed)] = ':') and
           not StartsWithWord(Low, 'lambda') then
          Level := IndentLvl + 1
        else if IsPythonDedentWord(Low) then
          Level := IndentLvl + 1
        else
          Level := IndentLvl;
      end;
      Changed := True;
    end;

    if Changed then
      Result := SL.Text
    else
      Result := S;
  finally
    SL.Free;
  end;
end;

function TfrmSourceLabWorkspace.FormatLabSourceOutput(const S: string): string;
var
  T: string;
  Newlines, I: Integer;
begin
  { 1) Drop markdown fences  2) Normalize for TMemo (CRLF + literal \n). }
  T := StripCodeFences(S);
  T := PrepareAiMemoText(WideString(T));
  Newlines := 0;
  for I := 1 to Length(T) do
    if T[I] = #10 then
      Inc(Newlines);
  { Double-escaped or plain-text dumps: still no real breaks → force \n / \t. }
  if (Newlines < 2) and (Length(T) > 80) then
  begin
    if PosBMH('\' + 'n', T) > 0 then
    begin
      T := StringReplace(T, '\' + 'r' + '\' + 'n', #13#10, [rfReplaceAll]);
      T := StringReplace(T, '\' + 'n', #13#10, [rfReplaceAll]);
      T := StringReplace(T, '\' + 't', #9, [rfReplaceAll]);
    end;
  end;
  { 3) Light indent pass (tabs→spaces, dedent, brace/Python heuristics). }
  Result := AdjustLightIndent(T, FLang);
end;

procedure TfrmSourceLabWorkspace.SetCodeEditorText(const ABody: string);
begin
  if memCode = nil then Exit;
  memCode.Lines.BeginUpdate;
  try
    memCode.WordWrap := False;
    memCode.Lines.Clear;
    { Lines.Text expects CRLF-separated lines and preserves blank lines. }
    memCode.Lines.Text := ABody;
  finally
    memCode.Lines.EndUpdate;
  end;
  memCode.SelStart := 0;
  memCode.SelLength := 0;
end;

function TfrmSourceLabWorkspace.BuildGeneratePrompt: WideString;
var
  Ctx, User: string;
begin
  User := Trim(memPrompt.Text);
  Ctx := GatherContextSample;
  Result := WideString(
    'You are a senior software engineer. Write a complete, ready-to-save source file ' +
    'in ' + LangTitle(FLang) + ' (extension ' + LangExt(FLang) + '). ' +
    'Return ONLY the source code — no markdown fences, no explanations.' + #13#10#13#10 +
    'REQUEST:' + #13#10 + User);
  if Ctx <> '' then
    Result := Result + WideString(#13#10#13#10 + 'CONTEXT FROM SELECTED FILE(S) / LINES (sample):' +
      #13#10 + Ctx);
end;

function TfrmSourceLabWorkspace.BuildFixPrompt(const AErrors: string): WideString;
begin
  Result := WideString(
    'You are a senior software engineer. Fix the following ' + LangTitle(FLang) +
    ' source so it passes syntax validation. Return ONLY the corrected source code — ' +
    'no markdown fences, no explanations.' + #13#10#13#10 +
    'VALIDATION ERRORS:' + #13#10 + AErrors + #13#10#13#10 +
    'CURRENT SOURCE:' + #13#10 + memCode.Text);
end;

function TfrmSourceLabWorkspace.WriteCodeToPath(const APath, ABody: string; out AErr: string): Boolean;
var
  Bytes: TBytes;
begin
  Result := False;
  AErr := '';
  try
    ForceDirectories(ExtractFilePath(APath));
    Bytes := TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(ABody);
    TFile.WriteAllBytes(APath, Bytes);
    Result := True;
  except
    on E: Exception do
      AErr := UserErrorText(E, 'SourceLab');
  end;
end;

function TfrmSourceLabWorkspace.CurrentCodePath(out APath: string): Boolean;
begin
  APath := Trim(FLastPath);
  Result := (APath <> '') and FileExists(APath);
end;

procedure TfrmSourceLabWorkspace.GenerateClick(Sender: TObject);
var
  Prompt: WideString;
begin
  if FBusy then Exit;
  if Trim(memPrompt.Text) = '' then
  begin
    FastFileMsgWarn(TrText('SrcLab.Err.EmptyPrompt'));
    Exit;
  end;
  SetBusy(True);
  AppendLog(TrText('SrcLab.Log.Generating'));
  try
    Prompt := BuildGeneratePrompt;
  except
    on E: Exception do
    begin
      SetBusy(False);
      AppendLog(TrText('SrcLab.Log.AIFailed') + ' ' + UserErrorText(E, 'SourceLab'));
      Exit;
    end;
  end;
  TLabWorker.Create(Handle, ljGenerate, Prompt);
end;

procedure TfrmSourceLabWorkspace.ValidateClick(Sender: TObject);
var
  Path, Report, Err: string;
  Ok: Boolean;
begin
  if FBusy then Exit;
  if Trim(memCode.Text) = '' then
  begin
    FastFileMsgWarn(TrText('SrcLab.Err.EmptyCode'));
    Exit;
  end;
  if not CurrentCodePath(Path) then
  begin
    Path := SuggestFileName;
    if not WriteCodeToPath(Path, memCode.Text, Err) then
    begin
      AppendLog(Err);
      Exit;
    end;
    FLastPath := Path;
  end
  else if not WriteCodeToPath(Path, memCode.Text, Err) then
  begin
    AppendLog(Err);
    Exit;
  end;

  AppendLog(Format(TrText('SrcLab.Log.Validating'), [Path]));
  if Assigned(OnValidatePath) then
    Ok := OnValidatePath(Path, Report)
  else
    Ok := False;
  if Ok then
  begin
    AppendLog(TrText('SrcLab.Log.ValidateOk'));
    lblStatus.Caption := TrText('SrcLab.Status.Valid');
  end
  else
  begin
    AppendLog(TrText('SrcLab.Log.ValidateFail'));
    AppendLog(Report);
    lblStatus.Caption := TrText('SrcLab.Status.Invalid');
  end;
  memLog.Lines.Add(Report);
end;

procedure TfrmSourceLabWorkspace.FixClick(Sender: TObject);
var
  Path, Report, Err: string;
  Ok: Boolean;
  Prompt: WideString;
begin
  if FBusy then Exit;
  if Trim(memCode.Text) = '' then
  begin
    FastFileMsgWarn(TrText('SrcLab.Err.EmptyCode'));
    Exit;
  end;
  if not CurrentCodePath(Path) then
  begin
    Path := SuggestFileName;
    if not WriteCodeToPath(Path, memCode.Text, Err) then
    begin
      AppendLog(Err);
      Exit;
    end;
    FLastPath := Path;
  end
  else
    WriteCodeToPath(Path, memCode.Text, Err);

  if Assigned(OnValidatePath) then
    Ok := OnValidatePath(Path, Report)
  else
  begin
    Ok := False;
    Report := TrText('SrcLab.Err.NoValidator');
  end;
  if Ok then
  begin
    AppendLog(TrText('SrcLab.Log.AlreadyValid'));
    Exit;
  end;
  SetBusy(True);
  AppendLog(TrText('SrcLab.Log.Fixing'));
  try
    Prompt := BuildFixPrompt(Report);
  except
    on E: Exception do
    begin
      SetBusy(False);
      AppendLog(TrText('SrcLab.Log.AIFailed') + ' ' + UserErrorText(E, 'SourceLab'));
      Exit;
    end;
  end;
  TLabWorker.Create(Handle, ljFix, Prompt);
end;

procedure TfrmSourceLabWorkspace.HelpClick(Sender: TObject);
var
  Ex: string;
begin
  if ShowSourceCodeHelp(Ex) and (Ex <> '') then
    memPrompt.Text := Ex;
end;

procedure TfrmSourceLabWorkspace.ClearPromptClick(Sender: TObject);
begin
  memPrompt.Clear;
end;

procedure TfrmSourceLabWorkspace.SaveClick(Sender: TObject);
var
  Path, Err: string;
begin
  if Trim(memCode.Text) = '' then Exit;
  Path := SuggestFileName;
  if not WriteCodeToPath(Path, memCode.Text, Err) then
  begin
    FastFileMsgError(Err);
    Exit;
  end;
  FLastPath := Path;
  AppendLog(Format(TrText('SrcLab.Log.Saved'), [Path]));
  lblStatus.Caption := TrText('SrcLab.Status.Saved');
end;

procedure TfrmSourceLabWorkspace.ExportClick(Sender: TObject);
var
  Err: string;
begin
  if Trim(memCode.Text) = '' then Exit;
  dlgSave.FileName := 'source' + LangExt(FLang);
  dlgSave.Filter := '*' + LangExt(FLang) + '|*' + LangExt(FLang) + '|*.*|*.*';
  if not dlgSave.Execute then Exit;
  if not WriteCodeToPath(dlgSave.FileName, memCode.Text, Err) then
  begin
    FastFileMsgError(Err);
    Exit;
  end;
  FLastPath := dlgSave.FileName;
  AppendLog(Format(TrText('SrcLab.Log.Exported'), [dlgSave.FileName]));
end;

procedure TfrmSourceLabWorkspace.OpenFolderClick(Sender: TObject);
var
  Dir: string;
begin
  if FLastPath <> '' then
    Dir := ExtractFilePath(FLastPath)
  else
    Dir := ComposeFolder;
  if DirectoryExists(Dir) then
    ShellExecute(0, 'open', PChar(Dir), nil, nil, SW_SHOWNORMAL);
end;

procedure TfrmSourceLabWorkspace.CopyClick(Sender: TObject);
begin
  if Trim(memCode.Text) <> '' then
    Clipboard.AsText := memCode.Text;
end;

procedure TfrmSourceLabWorkspace.IndentClick(Sender: TObject);
var
  Before, After: string;
begin
  if FBusy or (memCode = nil) then Exit;
  Before := memCode.Text;
  if Trim(Before) = '' then
  begin
    FastFileMsgWarn(TrText('SrcLab.Err.EmptyCode'));
    Exit;
  end;
  After := AdjustLightIndent(Before, FLang);
  if After = Before then
  begin
    AppendLog(TrText('SrcLab.Log.IndentUnchanged'));
    Exit;
  end;
  SetCodeEditorText(After);
  AppendLog(TrText('SrcLab.Log.IndentAdjusted'));
end;

procedure TfrmSourceLabWorkspace.WMLabDone(var Msg: TMessage);
var
  Note: TLabNote;
  Path, Err, Body: string;
begin
  Note := TLabNote(Msg.LParam);
  try
    SetBusy(False);
    if Note = nil then Exit;
    if not Note.Ok then
    begin
      AppendLog(TrText('SrcLab.Log.AIFailed') + ' ' + Note.Err);
      Exit;
    end;
    Body := FormatLabSourceOutput(Note.Text);
    if Trim(Body) = '' then
    begin
      AppendLog(TrText('SrcLab.Log.EmptyAI'));
      Exit;
    end;
    SetCodeEditorText(Body);
    Path := SuggestFileName;
    if WriteCodeToPath(Path, Body, Err) then
    begin
      FLastPath := Path;
      AppendLog(Format(TrText('SrcLab.Log.Saved'), [Path]));
    end
    else
      AppendLog(Err);
    if Note.Job = ljGenerate then
      AppendLog(TrText('SrcLab.Log.Generated'))
    else
      AppendLog(TrText('SrcLab.Log.Fixed'));
  finally
    Note.Free;
  end;
end;

procedure TfrmSourceLabWorkspace.UpdateEditorCaption;
begin
  if not Assigned(grpEditor) then Exit;
  grpEditor.Caption := Format(TrText('SrcLab.Sec.EditorLang'), [LangTitle(FLang)]);
end;

procedure TfrmSourceLabWorkspace.ApplyLanguage;
begin
  if Assigned(lblGuide) then
    lblGuide.Caption := TrText('SrcLab.Guide');
  if Assigned(grpSource) then
    grpSource.Caption := TrText('SrcLab.Sec.Source');
  if Assigned(rbOpenFile) then
    rbOpenFile.Caption := TrText('SrcLab.Source.OpenFile');
  if Assigned(rbSelectedLines) then
    rbSelectedLines.Caption := TrText('SrcLab.Source.SelectedLines');
  if Assigned(rbExtraFiles) then
    rbExtraFiles.Caption := TrText('SrcLab.Source.ExtraFiles');
  if Assigned(btnAddFiles) then
    btnAddFiles.Caption := TrText('SrcLab.Btn.AddFiles');
  if Assigned(btnRemoveFiles) then
    btnRemoveFiles.Caption := TrText('SrcLab.Btn.Remove');
  if Assigned(btnClearFiles) then
    btnClearFiles.Caption := TrText('SrcLab.Btn.Clear');
  if Assigned(grpLang) then
    grpLang.Caption := TrText('SrcLab.Sec.Language');
  if Assigned(grpPrompt) then
    grpPrompt.Caption := TrText('SrcLab.Sec.Prompt');
  if Assigned(btnGenerate) then
    btnGenerate.Caption := TrText('SrcLab.Btn.Generate');
  if Assigned(btnGenerate) then
    btnGenerate.Hint := TrText('Tip.LabGenerate');
  if Assigned(btnValidate) then
    btnValidate.Caption := TrText('SrcLab.Btn.Validate');
  if Assigned(btnValidate) then
    btnValidate.Hint := TrText('Tip.LabValidate');
  if Assigned(btnFix) then
    btnFix.Caption := TrText('SrcLab.Btn.Fix');
  if Assigned(btnFix) then
    btnFix.Hint := TrText('Tip.LabFix');
  if Assigned(btnHelp) then
    btnHelp.Caption := TrText('SrcLab.Btn.Help');
  if Assigned(btnClearPrompt) then
    btnClearPrompt.Caption := TrText('SrcLab.Btn.ClearPrompt');
  UpdateEditorCaption;
  if Assigned(btnSave) then
    btnSave.Caption := TrText('SrcLab.Btn.Save');
  if Assigned(btnSave) then
    btnSave.Hint := TrText('Tip.LabSave');
  if Assigned(btnExport) then
    btnExport.Caption := TrText('SrcLab.Btn.Export');
  if Assigned(btnExport) then
    btnExport.Hint := TrText('Tip.LabExport');
  if Assigned(btnOpenFolder) then
    btnOpenFolder.Caption := TrText('SrcLab.Btn.OpenFolder');
  if Assigned(btnCopy) then
    btnCopy.Caption := TrText('SrcLab.Btn.Copy');
  if Assigned(btnIndent) then
    btnIndent.Caption := TrText('SrcLab.Btn.Indent');
  if Assigned(btnIndent) then
    btnIndent.Hint := TrText('Tip.LabIndent');
  if Assigned(grpLog) then
    grpLog.Caption := TrText('SrcLab.Sec.Log');
  if Assigned(lblStatus) and not FBusy then
    lblStatus.Caption := TrText('SrcLab.Status.Ready');
  if Assigned(pbLangs) then
    pbLangs.Invalidate;
  ApplyEditPopupCaptions;
  LayoutLeftColumn;
end;

procedure TfrmSourceLabWorkspace.FitTexts;
begin
  ApplyLanguage;
  LayoutLeftColumn;
end;

function TfrmSourceLabWorkspace.TryEditShortcut(AHwnd: HWND; AKey: WPARAM): Boolean;
var
  M: TCustomMemo;
  K: Word;
  IsCtrl, IsAlt, IsShift: Boolean;
begin
  Result := False;
  M := MemoByHandle(AHwnd);
  if M = nil then Exit;
  IsCtrl := (GetKeyState(VK_CONTROL) and $8000) <> 0;
  IsAlt := (GetKeyState(VK_MENU) and $8000) <> 0;
  IsShift := (GetKeyState(VK_SHIFT) and $8000) <> 0;
  if not (IsCtrl and not IsAlt and not IsShift) then Exit;
  K := Word(AKey);
  if (K >= Ord('a')) and (K <= Ord('z')) then
    Dec(K, 32);
  case K of
    Ord('A'):
      begin
        M.SelectAll;
        Result := True;
      end;
    Ord('C'):
      begin
        if M.SelLength > 0 then
          M.CopyToClipboard;
        Result := True;
      end;
    Ord('X'):
      begin
        if (not M.ReadOnly) and (M.SelLength > 0) then
          M.CutToClipboard;
        Result := True;
      end;
    Ord('V'):
      begin
        if not M.ReadOnly then
          M.PasteFromClipboard;
        Result := True;
      end;
    Ord('Z'):
      begin
        if not M.ReadOnly then
          M.Undo;
        Result := True;
      end;
  end;
end;

function TfrmSourceLabWorkspace.TryScrollWheelAt(const AScreenPt: TPoint;
  AWheelDelta: Integer): Boolean;
var
  C: TWinControl;
  Steps, I, Lines, StepPx: Integer;
  Pt: TPoint;
begin
  Result := False;
  if (AWheelDelta = 0) or not HandleAllocated or not IsWindowVisible(Handle) then
    Exit;
  { Ctrl+wheel zooms the main UI; plain wheel scrolls. }
  if (GetKeyState(VK_CONTROL) and $8000) <> 0 then Exit;

  C := FindVCLWindow(AScreenPt);
  if (C = nil) or not ContainsControl(C) then Exit;

  { Prefer the memo / list under the cursor when it already has a vertical bar. }
  while Assigned(C) and (C <> Self) do
  begin
    if C.HandleAllocated and
       ((GetWindowLong(C.Handle, GWL_STYLE) and WS_VSCROLL) <> 0) then
    begin
      Steps := Abs(AWheelDelta) div WHEEL_DELTA;
      if Steps < 1 then
        Steps := 1;
      if C is TCustomMemo then
      begin
        if AWheelDelta > 0 then
          SendMessage(C.Handle, EM_LINESCROLL, 0, -Steps * 3)
        else
          SendMessage(C.Handle, EM_LINESCROLL, 0, Steps * 3);
        Result := True;
        Exit;
      end;
      for I := 1 to Steps * 3 do
        if AWheelDelta > 0 then
          C.Perform(WM_VSCROLL, SB_LINEUP, 0)
        else
          C.Perform(WM_VSCROLL, SB_LINEDOWN, 0);
      Result := True;
      Exit;
    end;
    { TsScrollBox often uses a skin scrollbar without WS_VSCROLL on the HWND. }
    if (C = scrLeft) or (C is TScrollingWinControl) then
    begin
      if (C is TScrollingWinControl) and
         (TScrollingWinControl(C).VertScrollBar.Range >
          TScrollingWinControl(C).ClientHeight) then
      begin
        Lines := Mouse.WheelScrollLines;
        if (Lines < 1) or (DWORD(Lines) = WHEEL_PAGESCROLL) then
          Lines := 3;
        StepPx := AWheelDelta * Lines * Dpi(24) div WHEEL_DELTA;
        if StepPx <> 0 then
        begin
          with TScrollingWinControl(C).VertScrollBar do
            Position := Position - StepPx;
          Result := True;
        end;
      end;
      Exit;
    end;
    C := C.Parent;
  end;

  { Fallback: pointer over the left column scrolls the column box. }
  if Assigned(scrLeft) and scrLeft.HandleAllocated then
  begin
    Pt := scrLeft.ScreenToClient(AScreenPt);
    if PtInRect(scrLeft.ClientRect, Pt) and
       (scrLeft.VertScrollBar.Range > scrLeft.ClientHeight) then
    begin
      Lines := Mouse.WheelScrollLines;
      if (Lines < 1) or (DWORD(Lines) = WHEEL_PAGESCROLL) then
        Lines := 3;
      StepPx := AWheelDelta * Lines * Dpi(24) div WHEEL_DELTA;
      if StepPx <> 0 then
      begin
        scrLeft.VertScrollBar.Position :=
          scrLeft.VertScrollBar.Position - StepPx;
        Result := True;
      end;
    end;
  end;
end;

class function TfrmSourceLabWorkspace.ExecuteEmbedded(AOwner: TComponent;
  AHost: TWinControl): TfrmSourceLabWorkspace;
begin
  Result := TfrmSourceLabWorkspace.CreateNew(AOwner);
  { CreateNew defaults Visible=True. Hide BEFORE BorderStyle/Parent so the first
    HWND is never a top-level window (same pattern as Agent Hub). }
  Result.Visible := False;
  Result.Position := poDesigned;
  Result.BorderStyle := bsNone;
  Result.AutoScroll := False;
  if AHost <> nil then
  begin
    Result.Parent := AHost;
    Result.Align := alClient;
  end;
  Result.BuildUi;
  Result.FitTexts;
end;

end.
