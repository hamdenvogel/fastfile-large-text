unit uLineEditor;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls, Clipbrd, CheckLst, Generics.Collections, Menus,
  uPosBMH;

type
  TOperationType = (otInsert, otReplace, otEdit, otDelete, otDuplicate);

  TLineEditorGetLineEvent = function(ALine1Based: Int64): string of object;
  TLineEditorGetCountEvent = function: Int64 of object;

  TLineEditorState = record
    Text: string;
    SelStart, SelLen: Integer;
  end;

  TfrmLineEditor = class(TForm)
    Label1: TLabel;
    cbOperation: TComboBox;
    Label2: TLabel;
    edtLineNumber: TEdit;
    Label3: TLabel;
    pnlMemoTools: TPanel;
    btnSelectAll: TButton;
    btnCopy: TButton;
    btnPaste: TButton;
    btnClear: TButton;
    btnAskAI: TButton;
    mmContent: TMemo;
    pnlFooter: TPanel;
    btnConfirm: TButton;
    btnCancel: TButton;
    Bevel1: TBevel;
    chkMergeLines: TCheckBox;
    pnlMerge: TPanel;
    lblMergeHint: TLabel;
    clbMerge: TCheckListBox;
    procedure cbOperationChange(Sender: TObject);
    procedure btnConfirmClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure FormResize(Sender: TObject);
    procedure mmContentKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure btnSelectAllClick(Sender: TObject);
    procedure btnCopyClick(Sender: TObject);
    procedure btnPasteClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure btnAskAIClick(Sender: TObject);
    procedure btnRegexAIClick(Sender: TObject);
    procedure chkMergeLinesClick(Sender: TObject);
    procedure clbMergeClickCheck(Sender: TObject);
  private
    FGetLine: TLineEditorGetLineEvent;
    FGetCount: TLineEditorGetCountEvent;
    FMergeDeleteLines: TList;
    FUpdatingMergePreview: Boolean;
    FpnlFind: TPanel;
    FlblFind: TLabel;
    FedtFind: TEdit;
    FbtnFindPrev: TButton;
    FbtnFindNext: TButton;
    FlblFindCount: TLabel;
    FchkFindCase: TCheckBox;
    FchkFindWord: TCheckBox;
    FchkFindAccents: TCheckBox;
    FchkFindRegex: TCheckBox;
    FlblRegexEx: TLabel;
    FbtnRegexAI: TButton;
    FRegexAsk: Boolean;
    FRegexAskCaption: string;
    FFindBarReady: Boolean;
    FFindTimer: TTimer;
    FFindHits: TArray<TPoint>;
    FFindText: string;
    FFindCur: Integer;
    FFindAnchor: Integer;
    FFindError: string;
    FOldMemoWndProc: TWndMethod;
    FOldFindEditWndProc: TWndMethod;
    FlblRepl: TLabel;
    FedtRepl: TEdit;
    FbtnReplOne: TButton;
    FbtnReplAll: TButton;
    FOldReplEditWndProc: TWndMethod;
    FSuppressCtrlChar: Boolean;
    { Evita colar duas vezes (KeyDown + WM_PASTE nativo do TMemo). }
    FPasteGuard: Boolean;
    FEmptyReplOk: Boolean;
    FbtnUndo: TButton;
    FbtnRedo: TButton;
    FUndoList: TList<TLineEditorState>;
    FRedoList: TList<TLineEditorState>;
    FLastState: TLineEditorState;
    FPendingState: TLineEditorState;
    FTypingGroup: Boolean;
    FUndoTimer: TTimer;
    FUndoDepth: Integer;
    FEditContextMenu: TPopupMenu;
    FContextUndo: TMenuItem;
    FContextUndoSeparator: TMenuItem;
    FContextCut: TMenuItem;
    FContextCopy: TMenuItem;
    FContextPaste: TMenuItem;
    FContextDelete: TMenuItem;
    FContextSeparator: TMenuItem;
    FContextSelectAll: TMenuItem;
    FAIThread: TThread;
    FAskAIInProgress: Boolean;
    FAskAICaption: string;
    FAskAIOldConfirmEnabled: Boolean;
    FAskAIOldCancelEnabled: Boolean;
    FAskAIOldMemoEnabled: Boolean;
    FAskAIOldAskEnabled: Boolean;
    FbtnAnon: TButton;
    FbtnExtract: TButton;
    procedure btnAnonClick(Sender: TObject);
    procedure AnonymizeContent;
    procedure btnExtractClick(Sender: TObject);
    procedure ExtractContent;
    procedure ReplaceMemoSource(AHasSel: Boolean; const ANew: string);
    procedure CreateUndo;
    function CurState: TLineEditorState;
    procedure PushUndo(const AState: TLineEditorState);
    procedure UndoBegin;
    procedure UndoEnd;
    procedure UndoReset;
    procedure ApplyInitialSelection;
    procedure FormShow(Sender: TObject);
    procedure ApplyState(const AState: TLineEditorState);
    procedure DoUndo;
    procedure DoRedo;
    procedure UpdateUndoButtons;
    procedure UndoTimerTick(Sender: TObject);
    procedure btnUndoClick(Sender: TObject);
    procedure btnRedoClick(Sender: TObject);
    procedure EnsureEditContextMenu;
    procedure EditContextMenuPopup(Sender: TObject);
    procedure EditContextUndo(Sender: TObject);
    procedure EditContextCut(Sender: TObject);
    procedure EditContextCopy(Sender: TObject);
    procedure EditContextPaste(Sender: TObject);
    procedure EditContextDelete(Sender: TObject);
    procedure EditContextSelectAll(Sender: TObject);
    function EditContextTarget: TCustomEdit;
    procedure LayoutMemoTools;
    function MemoToolsWantedWidth: Integer;
    function FindTextMissing: Boolean;
    function FindFailed(const AErr: string; AHits: Integer): Boolean;
    function ConfirmEmptyReplace(ACount: Integer; AOnce: Boolean): Boolean;
    procedure edtReplChange(Sender: TObject);
  private
    FbtnPrevLine: TButton;
    FbtnNextLine: TButton;
    FOrigText: string;
    FOrigLineNo: Int64;
    FPendingSelStart: Integer;
    FPendingSelLen: Integer;
    FLineCount: Int64;
    FMultiMode: Boolean;
    FAskLineBreaks: Boolean;
    FMultiLines: TArray<Int64>;
    FMultiOld: TStrings;
    FMultiResult: TStringList;
    { Numero da linha do arquivo ao lado de cada linha do memo (so' com varias linhas). }
    FGutter: TPaintBox;
    FGutterFirst, FGutterRow, FGutterRows: Integer;
    FLabelColor: TColor;
    procedure CreateLineGutter;
    function GutterWidth: Integer;
    function MultiRowCount: Integer;
    procedure GutterPaint(Sender: TObject);
    procedure SyncGutter;
    procedure SetMemoColor(AColor: TColor);
    procedure ConfirmMulti;
    function ResolveLineBreaks: Boolean;
    function MultiLineSummary(AMaxShown: Integer): string;
    procedure CreateAdjacentButtons;
    procedure LayoutAdjacentButtons;
    procedure UpdateAdjacentButtons;
    function AdjacentLineNo(ADir: Integer): Int64;
    function AdjacentLineText(ALine: Int64; out AText: string): Boolean;
    procedure btnPrevLineClick(Sender: TObject);
    procedure btnNextLineClick(Sender: TObject);
    procedure edtLineNumberChange(Sender: TObject);
    function IsInsertOp: Boolean;
    procedure CreateFindBar;
    procedure LayoutFindBar;
    procedure ApplyFindCaptions;
    function ScanMatches(const AText: string; out AHits: TArray<TPoint>;
      AReps: TStringList; out AErr: string): Integer;
    procedure RecomputeFind(ASelect: Boolean);
    procedure ReplaceCurrent;
    procedure ReplaceAll;
    procedure FocusReplace;
    procedure ReplEditWndProc(var Msg: TMessage);
    procedure edtReplKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtReplKeyPress(Sender: TObject; var Key: Char);
    procedure btnReplOneClick(Sender: TObject);
    procedure btnReplAllClick(Sender: TObject);
    procedure FormKeyPressFind(Sender: TObject; var Key: Char);
    procedure SelectFindHit(AIndex: Integer);
    procedure FindStep(ADir: Integer);
    procedure UpdateFindCount;
    procedure FocusFind;
    procedure MemoWndProc(var Msg: TMessage);
    procedure FindEditWndProc(var Msg: TMessage);
    procedure PaintFindHits;
    procedure edtFindChange(Sender: TObject);
    procedure edtFindEnter(Sender: TObject);
    procedure edtFindKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure edtFindKeyPress(Sender: TObject; var Key: Char);
    procedure btnFindPrevClick(Sender: TObject);
    procedure btnFindNextClick(Sender: TObject);
    procedure chkFindOptionClick(Sender: TObject);
    procedure mmContentChange(Sender: TObject);
    procedure FindTimerTick(Sender: TObject);
    procedure MemoSelectAll;
    procedure MemoCopy;
    procedure MemoPaste;
    procedure UpdateMemoToolButtons;
    procedure ApplyUiLanguage;
    procedure LayoutMergePanel(AShow: Boolean; AAdjustHeight: Boolean = True);
    procedure PopulateMergeList;
    procedure RefreshMergePreview;
    function CollectMergeSelection(out ATargetLine: Int64;
      ADeleteLines: TList; out AJoined: string;
      const ASilent: Boolean = False): Boolean;
    function PromptAskAiGoal(out AGoal: string): Boolean;
    procedure AskAIResult(AOk: Boolean; const AAnswer: WideString; const AError: string);
  public
    destructor Destroy; override;
    { AMergeDeleteLines: optional list of Int64 line numbers to delete after editing
      the kept (lowest) line with the joined TextContent.
      AInsertAfter: when Op=otInsert, insert after LineNum (target becomes LineNum+1).
      AAskLineBreaks: with line breaks in the edited text, Confirm asks whether to save
      several lines, join them or keep editing. }
    class function Execute(var Op: TOperationType; var LineNum: Int64;
      var TextContent: String; const ALockOperation: Boolean = False;
      AGetLine: TLineEditorGetLineEvent = nil;
      AGetCount: TLineEditorGetCountEvent = nil;
      AMergeDeleteLines: TList = nil;
      const AInsertAfter: Boolean = False;
      const ASelStart: Integer = -1; const ASelLen: Integer = 0;
      const AAskLineBreaks: Boolean = False): Boolean;
    { Edicao de varias linhas: o memo traz uma linha do arquivo por linha; ao confirmar
      mostra a pre-visualizacao e devolve em ANew o novo texto de cada linha (mesma ordem). }
    class function ExecuteMulti(const ALineNos: array of Int64; AOld, ANew: TStrings): Boolean;
  end;

var
  frmLineEditor: TfrmLineEditor;

implementation

uses uAppErrors,
  UnConsts,
  Math, StrUtils, Character, RegularExpressions,
  uTextEncoding, uI18n, uFastFileMsgDlg, uFastFileAIClient, uFastFileScale,
  uAnonymize, uAnonymizeDialog, uLineExtract, uLinesChangePreview, uBidiLayout;

{$R *.dfm}

type
  TLineEditorControlAccess = class(TControl);

const
  cFindMaxHits = 200000;
  cFindHitColor = $0066E6FF;
  cFindCurColor = $003399FF;

  cKeySelectAll = 'Ctrl+A';
  cKeyCopy = 'Ctrl+C';
  cKeyPaste = 'Ctrl+V';
  cKeyClear = 'Ctrl+Shift+Del';
  cKeyAskAI = 'Ctrl+Shift+A';
  cKeyAnon = 'Ctrl+Shift+D';
  cKeyExtract = 'Ctrl+Shift+E';
  cKeyPrevLine = 'Alt+' + #$2191;
  cKeyNextLine = 'Alt+' + #$2193;
  cKeyReplOne = 'F4';
  cKeyReplAll = 'Shift+F4';
  cKeyUndo = 'Ctrl+Z';
  cKeyRedo = 'Ctrl+Y';
  cKeyConfirm = 'Ctrl+Enter';
  cKeyCancel = 'Esc';

type
  TLineEditorAIThread = class(TThread)
  private
    FOwner: TfrmLineEditor;
    FPrompt: WideString;
    FAnswer: WideString;
    FError: string;
    FOk: Boolean;
    procedure ApplyResult;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwner: TfrmLineEditor; const APrompt: WideString);
  end;

constructor TLineEditorAIThread.Create(AOwner: TfrmLineEditor;
  const APrompt: WideString);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FOwner := AOwner;
  FPrompt := APrompt;
end;

procedure TLineEditorAIThread.Execute;
begin
  try
    FOk := FastFileAIInvokePrompt(FPrompt, FAnswer, FError);
  except
    on E: Exception do
    begin
      FOk := False;
      FError := UserErrorText(E, 'LineEditorAI');
    end;
  end;
  Synchronize(ApplyResult);
end;

procedure TLineEditorAIThread.ApplyResult;
begin
  if Assigned(FOwner) then
    FOwner.AskAIResult(FOk, FAnswer, FError);
end;

function KeyText(const AKeys: string): string;
var
  Parts: TStringList;
  i: Integer;
  P: string;
begin
  Result := '';
  Parts := TStringList.Create;
  try
    Parts.Delimiter := '+';
    Parts.StrictDelimiter := True;
    Parts.DelimitedText := AKeys;
    for i := 0 to Parts.Count - 1 do
    begin
      P := Parts[i];
      if P = 'Ctrl' then P := TrText('LineEditor.KeyCtrl')
      else if P = 'Shift' then P := TrText('LineEditor.KeyShift')
      else if P = 'Alt' then P := TrText('LineEditor.KeyAlt')
      else if P = 'Del' then P := TrText('LineEditor.KeyDel')
      else if P = 'Enter' then P := TrText('LineEditor.KeyEnter')
      else if P = 'Esc' then P := TrText('LineEditor.KeyEsc');
      if i > 0 then
        Result := Result + '+';
      Result := Result + P;
    end;
  finally
    Parts.Free;
  end;
end;

function WithKey(const ACaption, AKeys: string): string;
begin
  Result := ACaption + ' (' + KeyText(AKeys) + ')';
end;

function FitButtonWidth(ABtn: TButton; AMin: Integer = 0): Integer;
var
  Bmp: TBitmap;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(ABtn.Font);
    Result := Bmp.Canvas.TextWidth(StripHotkey(ABtn.Caption)) + FfPx(32);
  finally
    Bmp.Free;
  end;
  if Result < AMin then
    Result := AMin;
end;

var
  GFindCase: Boolean = False;
  GFindWord: Boolean = False;
  GFindAccents: Boolean = True;
  GFindRegex: Boolean = False;

{ Remove acentos mantendo o comprimento (indices do resultado = indices do memo). }
function FindFoldAccents(const S: string): string;
const
  cExtA = 'AaAaAa' + 'CcCcCcCc' + 'DdDd' + 'EeEeEeEeEe' + 'GgGgGgGg' + 'HhHh' +
    'IiIiIiIiIiIi' + 'Jj' + 'Kkk' + 'LlLlLlLlLl' + 'NnNnNnn' + 'Nn' + 'OoOoOoOo' +
    'RrRrRr' + 'SsSsSsSs' + 'TtTtTt' + 'UuUuUuUuUuUu' + 'Ww' + 'YyY' + 'ZzZzZz' + 's';
var
  i, o: Integer;
  c: Char;
begin
  Result := S;
  UniqueString(Result);
  for i := 1 to Length(Result) do
  begin
    o := Ord(Result[i]);
    if o < $C0 then Continue;
    case o of
      $C0..$C5: c := 'A';
      $C7: c := 'C';
      $C8..$CB: c := 'E';
      $CC..$CF: c := 'I';
      $D1: c := 'N';
      $D2..$D6, $D8: c := 'O';
      $D9..$DC: c := 'U';
      $DD: c := 'Y';
      $E0..$E5: c := 'a';
      $E7: c := 'c';
      $E8..$EB: c := 'e';
      $EC..$EF: c := 'i';
      $F1: c := 'n';
      $F2..$F6, $F8: c := 'o';
      $F9..$FC: c := 'u';
      $FD, $FF: c := 'y';
      $100..$17F: c := cExtA[o - $100 + 1];
      $218: c := 'S';
      $219: c := 's';
      $21A: c := 'T';
      $21B: c := 't';
    else
      Continue;
    end;
    Result[i] := c;
  end;
end;

function FindIsWordChar(C: Char): Boolean;
begin
  Result := C.IsLetterOrDigit or (C = '_');
end;

procedure ShowAppMessage(const Msg: string);
begin
  FastFileMsgInfo(TrText(Msg));
end;

procedure TfrmLineEditor.CreateFindBar;
var
  BL: IInterface;

  function NewChk(AChecked: Boolean): TCheckBox;
  begin
    Result := TCheckBox.Create(Self);
    Result.Parent := FpnlFind;
    Result.Checked := AChecked;
    Result.OnClick := chkFindOptionClick;
    Result.ShowHint := True;
  end;

begin
  if Assigned(FpnlFind) then Exit;
  BL := BidiLayoutScope([Self]);
  FpnlFind := TPanel.Create(Self);
  FpnlFind.Parent := Self;
  FpnlFind.BevelOuter := bvNone;
  FpnlFind.ParentBackground := False;
  FpnlFind.Color := clBtnFace;
  FpnlFind.Caption := '';
  FpnlFind.TabOrder := pnlMemoTools.TabOrder + 1;

  FlblFind := TLabel.Create(Self);
  FlblFind.Parent := FpnlFind;
  FlblFind.Font.Style := [fsBold];

  FedtFind := TEdit.Create(Self);
  FedtFind.Parent := FpnlFind;
  FedtFind.OnChange := edtFindChange;
  FedtFind.OnEnter := edtFindEnter;
  FedtFind.OnKeyDown := edtFindKeyDown;
  FedtFind.OnKeyPress := edtFindKeyPress;
  FedtFind.ShowHint := True;
  FOldFindEditWndProc := FedtFind.WindowProc;
  FedtFind.WindowProc := FindEditWndProc;

  FbtnFindPrev := TButton.Create(Self);
  FbtnFindPrev.Parent := FpnlFind;
  FbtnFindPrev.Caption := #$25B2;
  FbtnFindPrev.OnClick := btnFindPrevClick;
  FbtnFindPrev.ShowHint := True;

  FbtnFindNext := TButton.Create(Self);
  FbtnFindNext.Parent := FpnlFind;
  FbtnFindNext.Caption := #$25BC;
  FbtnFindNext.OnClick := btnFindNextClick;
  FbtnFindNext.ShowHint := True;

  FlblFindCount := TLabel.Create(Self);
  FlblFindCount.Parent := FpnlFind;
  FlblFindCount.AutoSize := False;
  FlblFindCount.Layout := tlCenter;
  FlblFindCount.EllipsisPosition := epEndEllipsis;
  FlblFindCount.ShowHint := True;

  FlblRepl := TLabel.Create(Self);
  FlblRepl.Parent := FpnlFind;
  FlblRepl.Font.Style := [fsBold];

  FedtRepl := TEdit.Create(Self);
  FedtRepl.Parent := FpnlFind;
  FedtRepl.OnKeyDown := edtReplKeyDown;
  FedtRepl.OnChange := edtReplChange;
  FedtRepl.OnKeyPress := edtReplKeyPress;
  FedtRepl.ShowHint := True;
  FOldReplEditWndProc := FedtRepl.WindowProc;
  FedtRepl.WindowProc := ReplEditWndProc;

  FbtnReplOne := TButton.Create(Self);
  FbtnReplOne.Parent := FpnlFind;
  FbtnReplOne.OnClick := btnReplOneClick;
  FbtnReplOne.ShowHint := True;

  FbtnReplAll := TButton.Create(Self);
  FbtnReplAll.Parent := FpnlFind;
  FbtnReplAll.OnClick := btnReplAllClick;
  FbtnReplAll.ShowHint := True;

  FchkFindCase := NewChk(GFindCase);
  FchkFindWord := NewChk(GFindWord);
  FchkFindAccents := NewChk(GFindAccents);

  FlblRegexEx := TLabel.Create(Self);
  FlblRegexEx.Parent := FpnlFind;
  FlblRegexEx.AutoSize := False;
  FlblRegexEx.WordWrap := True;
  FlblRegexEx.Layout := tlCenter;
  FlblRegexEx.EllipsisPosition := epEndEllipsis;
  FlblRegexEx.ShowHint := True;
  FlblRegexEx.Font.Color := clGrayText;
  FlblRegexEx.Visible := False;

  FbtnRegexAI := TButton.Create(Self);
  FbtnRegexAI.Parent := FpnlFind;
  FbtnRegexAI.OnClick := btnRegexAIClick;
  FbtnRegexAI.ShowHint := True;
  FbtnRegexAI.Visible := False;

  FchkFindRegex := NewChk(GFindRegex);

  FFindTimer := TTimer.Create(Self);
  FFindTimer.Enabled := False;
  FFindTimer.Interval := 250;
  FFindTimer.OnTimer := FindTimerTick;

  OnKeyPress := FormKeyPressFind;
  FFindCur := -1;
  FFindAnchor := 0;
  mmContent.HideSelection := False;
  mmContent.OnChange := mmContentChange;
  FOldMemoWndProc := mmContent.WindowProc;
  mmContent.WindowProc := MemoWndProc;
  { Raw file text, search patterns and replacements stay left-to-right. }
  BidiKeepLtr(mmContent);
  BidiKeepLtr(FedtFind);
  BidiKeepLtr(FedtRepl);

  { Barra de procura entre as ferramentas do memo e o memo. }
  FpnlFind.SetBounds(mmContent.Left, pnlMemoTools.Top + pnlMemoTools.Height + FfPx(2),
    mmContent.Width, FfPx(76));
  mmContent.Top := FpnlFind.Top + FpnlFind.Height + FfPx(2);
  FFindBarReady := True;
  ApplyFindCaptions;
  EnsureEditContextMenu;
end;

procedure TfrmLineEditor.ApplyFindCaptions;
begin
  if not Assigned(FpnlFind) then Exit;
  FlblFind.Caption := TrText('LineEditor.Find');
  FedtFind.TextHint := TrText('LineEditor.FindCue');
  FedtFind.Hint := TrText('LineEditor.FindHint');
  FbtnFindPrev.Hint := TrText('LineEditor.FindPrevHint');
  FbtnFindNext.Hint := TrText('LineEditor.FindNextHint');
  FchkFindCase.Caption := TrText('LineEditor.FindCase');
  FchkFindWord.Caption := TrText('LineEditor.FindWord');
  FchkFindAccents.Caption := TrText('LineEditor.FindAccents');
  FchkFindRegex.Caption := TrText('LineEditor.FindRegex');
  FchkFindRegex.Hint := TrText('LineEditor.FindRegexHint');
  FlblRegexEx.Caption := TrText('Regex.Examples');
  FlblRegexEx.Hint := TrText('Regex.ExamplesHint');
  FbtnRegexAI.Caption := TrText('Assistant.Offer.AskAI');
  FbtnRegexAI.Hint := TrText('Regex.ExamplesHint');
  FlblRepl.Caption := TrText('LineEditor.Replace');
  FedtRepl.TextHint := TrText('LineEditor.ReplaceCue');
  FedtRepl.Hint := TrText('LineEditor.ReplaceHint');
  FbtnReplOne.Caption := WithKey(TrText('LineEditor.ReplaceOne'), cKeyReplOne);
  FbtnReplOne.Hint := TrText('LineEditor.ReplaceHint');
  FbtnReplAll.Caption := WithKey(TrText('LineEditor.ReplaceAll'), cKeyReplAll);
  FbtnReplAll.Hint := TrText('LineEditor.ReplaceHint');
  LayoutFindBar;
  UpdateFindCount;
end;

procedure TfrmLineEditor.LayoutFindBar;
var
  W, x, y, bw, cntW, rowH: Integer;

  function TextW(const S: string): Integer;
  begin
    Canvas.Font := Font;
    Result := Canvas.TextWidth(S);
  end;

  procedure PlaceChk(AChk: TCheckBox);
  var
    cw: Integer;
    Bmp: TBitmap;
  begin
    Bmp := TBitmap.Create;
    try
      Bmp.Canvas.Font.Assign(AChk.Font);
      cw := Bmp.Canvas.TextWidth(AChk.Caption);
    finally
      Bmp.Free;
    end;
    cw := Max(cw, TextW(AChk.Caption));
    Inc(cw, Max(GetSystemMetrics(SM_CXMENUCHECK), FfPx(13)) + FfPx(16));
    AChk.SetBounds(x, y, cw, FfPx(17));
    Inc(x, cw + FfPx(10));
  end;

var
  lblW, y2, rw1, rw2, aiW: Integer;
  BL: IInterface;
begin
  if not Assigned(FpnlFind) then Exit;
  BL := BidiLayoutScope([Self, FpnlFind]);
  FpnlFind.SetBounds(pnlMemoTools.Left, pnlMemoTools.Top + pnlMemoTools.Height + FfPx(2),
    pnlMemoTools.Width, FpnlFind.Height);
  W := FpnlFind.ClientWidth;
  rowH := FedtFind.Height;
  Canvas.Font := FlblFind.Font;
  lblW := Max(Canvas.TextWidth(FlblFind.Caption), Canvas.TextWidth(FlblRepl.Caption));
  FlblFind.SetBounds(0, (rowH - FlblFind.Height) div 2 + 1, lblW, FlblFind.Height);
  bw := FfPx(26);
  cntW := TextW(Format(TrText('LineEditor.FindCount: %d %d'), [99999, 99999]));
  cntW := Max(FfPx(60), Min(cntW + FfPx(8), W div 3));
  x := lblW + FfPx(6);
  FedtFind.SetBounds(x, 0, Max(FfPx(80), W - x - 2 * (bw + FfPx(3)) - cntW - FfPx(6)), rowH);
  x := FedtFind.Left + FedtFind.Width + FfPx(3);
  FbtnFindPrev.SetBounds(x, 0, bw, rowH);
  Inc(x, bw + FfPx(3));
  FbtnFindNext.SetBounds(x, 0, bw, rowH);
  Inc(x, bw + FfPx(6));
  FlblFindCount.SetBounds(x, 0, Max(FfPx(40), W - x), rowH);

  y2 := rowH + FfPx(4);
  FlblRepl.SetBounds(0, y2 + (rowH - FlblRepl.Height) div 2 + 1, lblW, FlblRepl.Height);
  rw1 := FitButtonWidth(FbtnReplOne);
  rw2 := FitButtonWidth(FbtnReplAll);
  x := lblW + FfPx(6);
  FedtRepl.SetBounds(x, y2, Max(FfPx(80), W - x - rw1 - rw2 - FfPx(9)), rowH);
  x := FedtRepl.Left + FedtRepl.Width + FfPx(3);
  FbtnReplOne.SetBounds(x, y2 - 1, rw1, rowH + 2);
  Inc(x, rw1 + FfPx(6));
  FbtnReplAll.SetBounds(x, y2 - 1, rw2, rowH + 2);

  x := 0;
  y := y2 + rowH + FfPx(6);
  PlaceChk(FchkFindCase);
  PlaceChk(FchkFindWord);
  PlaceChk(FchkFindAccents);
  PlaceChk(FchkFindRegex);
  if Assigned(FlblRegexEx) and Assigned(FbtnRegexAI) then
  begin
    FlblRegexEx.Visible := FchkFindRegex.Checked;
    FbtnRegexAI.Visible := FchkFindRegex.Checked;
    if FchkFindRegex.Checked then
    begin
      y := y + FfPx(22);
      aiW := FitButtonWidth(FbtnRegexAI);
      FbtnRegexAI.SetBounds(Max(0, W - aiW), y, aiW, FfPx(22));
      FlblRegexEx.SetBounds(0, y, Max(FfPx(40), FbtnRegexAI.Left - FfPx(6)), FfPx(32));
      FpnlFind.Height := y + FfPx(34);
    end
    else
      FpnlFind.Height := y + FfPx(19);
  end
  else
    FpnlFind.Height := y + FfPx(19);
  mmContent.Top := FpnlFind.Top + FpnlFind.Height + FfPx(2);
end;

// Expande $0..$9, ${n}, $$, \n, \t e \\ usando o texto original (sem dobrar acentos).
function FindExpandReplacement(const M: TMatch; const AOrig, ARepl: string): string;
var
  i, g, j: Integer;
  c: Char;

  procedure AddGroup(AIdx: Integer);
  begin
    if (AIdx >= 0) and (AIdx < M.Groups.Count) and M.Groups[AIdx].Success then
      Result := Result + Copy(AOrig, M.Groups[AIdx].Index, M.Groups[AIdx].Length);
  end;

begin
  Result := '';
  i := 1;
  while i <= Length(ARepl) do
  begin
    c := ARepl[i];
    if (c = '$') and (i < Length(ARepl)) then
    begin
      if ARepl[i + 1] = '$' then
      begin
        Result := Result + '$';
        Inc(i, 2);
        Continue;
      end;
      if CharInSet(ARepl[i + 1], ['0'..'9']) then
      begin
        AddGroup(Ord(ARepl[i + 1]) - Ord('0'));
        Inc(i, 2);
        Continue;
      end;
      if ARepl[i + 1] = '{' then
      begin
        j := i + 2;
        g := 0;
        while (j <= Length(ARepl)) and CharInSet(ARepl[j], ['0'..'9']) do
        begin
          g := g * 10 + Ord(ARepl[j]) - Ord('0');
          Inc(j);
        end;
        if (j > i + 2) and (j <= Length(ARepl)) and (ARepl[j] = '}') then
        begin
          AddGroup(g);
          i := j + 1;
          Continue;
        end;
      end;
    end
    else if (c = '\') and (i < Length(ARepl)) then
    begin
      case ARepl[i + 1] of
        'n': begin Result := Result + #13#10; Inc(i, 2); Continue; end;
        't': begin Result := Result + #9; Inc(i, 2); Continue; end;
        '\': begin Result := Result + '\'; Inc(i, 2); Continue; end;
      end;
    end;
    Result := Result + c;
    Inc(i);
  end;
end;

function TfrmLineEditor.ScanMatches(const AText: string; out AHits: TArray<TPoint>;
  AReps: TStringList; out AErr: string): Integer;
var
  Pat, T, P, Repl: string;
  i, n, L: Integer;
  Opts: TRegExOptions;
  M: TMatch;

  procedure AddHit(AStart0, ALen: Integer);
  begin
    if n >= Length(AHits) then
      SetLength(AHits, Max(64, n * 2));
    AHits[n] := Point(AStart0, ALen);
    Inc(n);
  end;

begin
  n := 0;
  AHits := nil;
  AErr := '';
  if Assigned(AReps) then
    AReps.Clear;
  Repl := '';
  if Assigned(FedtRepl) then
    Repl := FedtRepl.Text;
  Pat := FedtFind.Text;
  if Pat <> '' then
  begin
    T := AText;
    P := Pat;
    if FchkFindAccents.Checked then
    begin
      T := FindFoldAccents(T);
      P := FindFoldAccents(P);
    end;
    if FchkFindRegex.Checked then
    begin
      Opts := [roMultiLine];
      if not FchkFindCase.Checked then
        Include(Opts, roIgnoreCase);
      if FchkFindWord.Checked then
        P := '\b(?:' + P + ')\b';
      try
        M := TRegEx.Match(T, P, Opts);
        while M.Success and (n < cFindMaxHits) do
        begin
          if M.Length > 0 then
          begin
            AddHit(M.Index - 1, M.Length);
            if Assigned(AReps) then
              AReps.Add(FindExpandReplacement(M, AText, Repl));
          end;
          M := M.NextMatch;
        end;
      except
        on E: Exception do
        begin
          n := 0;
          if Assigned(AReps) then
            AReps.Clear;
          AErr := TrText('LineEditor.FindBadRegex');
        end;
      end;
    end
    else
    begin
      if not FchkFindCase.Checked then
      begin
        T := AnsiLowerCase(T);
        P := AnsiLowerCase(P);
      end;
      L := Length(P);
      i := PosEx(P, T, 1);
      while (i > 0) and (n < cFindMaxHits) do
      begin
        if FchkFindWord.Checked and
           (((i > 1) and FindIsWordChar(T[i - 1])) or
            ((i + L <= Length(T)) and FindIsWordChar(T[i + L]))) then
        begin
          i := PosEx(P, T, i + 1);
          Continue;
        end;
        AddHit(i - 1, L);
        if Assigned(AReps) then
          AReps.Add(Repl);
        i := PosEx(P, T, i + L);
      end;
    end;
  end;
  SetLength(AHits, n);
  Result := n;
end;

procedure TfrmLineEditor.RecomputeFind(ASelect: Boolean);
var
  i, n, SelS: Integer;
begin
  if not Assigned(FedtFind) then Exit;
  FFindText := mmContent.Text;
  n := ScanMatches(FFindText, FFindHits, nil, FFindError);

  FFindCur := -1;
  if n > 0 then
  begin
    if ASelect then
    begin
      FFindCur := 0;
      for i := 0 to n - 1 do
        if FFindHits[i].X >= FFindAnchor then
        begin
          FFindCur := i;
          Break;
        end;
      SelectFindHit(FFindCur);
    end
    else
    begin
      SelS := mmContent.SelStart;
      for i := 0 to n - 1 do
        if FFindHits[i].X >= SelS then
        begin
          FFindCur := i;
          Break;
        end;
    end;
  end;
  UpdateFindCount;
  if mmContent.HandleAllocated then
    mmContent.Invalidate;
end;

procedure TfrmLineEditor.SelectFindHit(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FFindHits)) then Exit;
  FFindCur := AIndex;
  mmContent.SelStart := FFindHits[AIndex].X;
  mmContent.SelLength := FFindHits[AIndex].Y;
  if mmContent.HandleAllocated then
  begin
    SendMessage(mmContent.Handle, EM_SCROLLCARET, 0, 0);
    mmContent.Invalidate;
  end;
  UpdateFindCount;
end;

procedure TfrmLineEditor.FindStep(ADir: Integer);
var
  i, S, SL, Target: Integer;
begin
  if not Assigned(FedtFind) then Exit;
  if FindTextMissing then Exit;
  if FFindTimer.Enabled or (FFindText <> mmContent.Text) then
  begin
    FFindTimer.Enabled := False;
    RecomputeFind(False);
  end;
  if FindFailed(FFindError, Length(FFindHits)) then Exit;
  S := mmContent.SelStart;
  SL := mmContent.SelLength;
  Target := -1;
  if ADir > 0 then
  begin
    for i := 0 to High(FFindHits) do
      if (FFindHits[i].X > S) or ((FFindHits[i].X = S) and (SL = 0)) then
      begin
        Target := i;
        Break;
      end;
    if Target < 0 then
      Target := 0;
  end
  else
  begin
    for i := High(FFindHits) downto 0 do
      if FFindHits[i].X < S then
      begin
        Target := i;
        Break;
      end;
    if Target < 0 then
      Target := High(FFindHits);
  end;
  SelectFindHit(Target);
end;

procedure TfrmLineEditor.UpdateFindCount;
begin
  if not Assigned(FlblFindCount) then Exit;
  FlblFindCount.Font.Color := clWindowText;
  if (FFindError <> '') or (FedtFind.Text = '') or (Length(FFindHits) = 0) then
    FlblFindCount.Caption := ''
  else
    FlblFindCount.Caption := Format(TrText('LineEditor.FindCount: %d %d'),
      [FFindCur + 1, Length(FFindHits)]);
  FlblFindCount.Hint := FlblFindCount.Caption;
  if FFindError <> '' then
    FedtFind.Color := $00DDDDFF
  else if (FedtFind.Text <> '') and (Length(FFindHits) = 0) then
    FedtFind.Color := $00E6E6FF
  else
    FedtFind.Color := clWindow;
end;

procedure TfrmLineEditor.FocusFind;
var
  S: string;
begin
  if not Assigned(FedtFind) then Exit;
  if mmContent.SelLength > 0 then
  begin
    S := mmContent.SelText;
    if (PosBMH(#13, S) = 0) and (PosBMH(#10, S) = 0) and (Length(S) <= 500) then
      FedtFind.Text := S;
  end;
  if FedtFind.CanFocus then
    FedtFind.SetFocus;
  FedtFind.SelectAll;
end;

procedure TfrmLineEditor.MemoWndProc(var Msg: TMessage);
begin
  if Msg.Msg = WM_PASTE then
  begin
    if FPasteGuard then
    begin
      Msg.Result := 0;
      Exit;
    end;
    if (not mmContent.Enabled) or mmContent.ReadOnly then
    begin
      Msg.Result := 0;
      Exit;
    end;
    FPasteGuard := True;
    try
      UndoBegin;
      try
        FOldMemoWndProc(Msg);
      finally
        UndoEnd;
      end;
    finally
      FPasteGuard := False;
    end;
    Exit;
  end;
  FOldMemoWndProc(Msg);
  if (Msg.Msg = WM_PAINT) and (Length(FFindHits) > 0) then
    PaintFindHits;
  if Assigned(FGutter) then
    case Msg.Msg of
      WM_PAINT, WM_VSCROLL, WM_MOUSEWHEEL, WM_KEYDOWN, WM_KEYUP, WM_CHAR,
      WM_LBUTTONDOWN, WM_LBUTTONUP, WM_SETTEXT, WM_CUT, WM_PASTE, WM_CLEAR, WM_UNDO,
      EM_REPLACESEL, EM_UNDO, EM_SETSEL, EM_LINESCROLL, EM_SCROLLCARET:
        SyncGutter;
    end;
end;

{ O tema escuro troca a cor da letra: so' com o fundo branco ela ficaria ilegivel. }
procedure TfrmLineEditor.SetMemoColor(AColor: TColor);
begin
  mmContent.Color := AColor;
  mmContent.Font.Color := clWindowText;
end;

procedure TfrmLineEditor.CreateLineGutter;
begin
  FGutterFirst := -1;
  FGutter := TPaintBox.Create(Self);
  FGutter.Parent := Self;
  FGutter.OnPaint := GutterPaint;
end;

function TfrmLineEditor.GutterWidth: Integer;
begin
  Result := 0;
  if not Assigned(FGutter) or (Length(FMultiLines) = 0) then Exit;
  Canvas.Font.Assign(mmContent.Font);
  { A lista vem ordenada: o ultimo numero e' o mais largo. }
  Result := Canvas.TextWidth(IntToStr(FMultiLines[High(FMultiLines)])) + FfPx(12);
end;

{ Mesma regra de ConfirmMulti: uma linha vazia sobrando no fim nao conta. }
function TfrmLineEditor.MultiRowCount: Integer;
var
  P: Integer;
begin
  if not mmContent.HandleAllocated then Exit(Length(FMultiLines));
  Result := SendMessage(mmContent.Handle, EM_GETLINECOUNT, 0, 0);
  if Result <> Length(FMultiLines) + 1 then Exit;
  P := SendMessage(mmContent.Handle, EM_LINEINDEX, Result - 1, 0);
  if (P >= 0) and (SendMessage(mmContent.Handle, EM_LINELENGTH, P, 0) = 0) then
    Dec(Result);
end;

procedure TfrmLineEditor.SyncGutter;
var
  First, Row, Rows: Integer;
begin
  if not mmContent.HandleAllocated then Exit;
  First := SendMessage(mmContent.Handle, EM_GETFIRSTVISIBLELINE, 0, 0);
  Row := SendMessage(mmContent.Handle, EM_LINEFROMCHAR, WPARAM(-1), 0);
  Rows := MultiRowCount;
  if (First = FGutterFirst) and (Row = FGutterRow) and (Rows = FGutterRows) then Exit;
  if Rows <> FGutterRows then
  begin
    { Linhas a mais ou a menos aparecem enquanto se digita, e nao so' ao confirmar. }
    Label3.Caption := Format('%d / %d  -  %s', [Rows, Length(FMultiLines),
      TrText('LineEditor.MultiContent')]);
    Label3.Hint := Label3.Caption;
    { A cor normal e' a do tema em uso. }
    if (Rows <> Length(FMultiLines)) and (Label3.Font.Color <> clRed) then
    begin
      FLabelColor := Label3.Font.Color;
      Label3.Font.Color := clRed;
    end
    else if (Rows = Length(FMultiLines)) and (Label3.Font.Color = clRed) then
      Label3.Font.Color := FLabelColor;
  end;
  FGutterFirst := First;
  FGutterRow := Row;
  FGutterRows := Rows;
  FGutter.Invalidate;
end;

procedure TfrmLineEditor.GutterPaint(Sender: TObject);
var
  C: TCanvas;
  LineH, Y, Row: Integer;
  S: string;
  R: TRect;
begin
  C := FGutter.Canvas;
  C.Brush.Color := clBtnFace;
  C.FillRect(FGutter.ClientRect);
  if not mmContent.HandleAllocated then Exit;
  C.Font.Assign(mmContent.Font);
  LineH := C.TextHeight('Wg');
  if LineH < 1 then Exit;
  SendMessage(mmContent.Handle, EM_GETRECT, 0, LPARAM(@R));
  Y := mmContent.ClientOrigin.Y - FGutter.ClientOrigin.Y + R.Top;
  Row := Max(0, FGutterFirst);
  while (Row < FGutterRows) and (Y < FGutter.Height) do
  begin
    if Row <= High(FMultiLines) then
    begin
      S := IntToStr(FMultiLines[Row]);
      C.Font.Color := clGrayText;
    end
    else
    begin
      S := '+';
      C.Font.Color := clRed;
    end;
    C.Font.Style := [];
    if Row = FGutterRow then
    begin
      C.Font.Style := [fsBold];
      if Row <= High(FMultiLines) then C.Font.Color := clWindowText;
    end;
    R := Rect(0, Y, FGutter.Width - FfPx(5), Y + LineH);
    DrawText(C.Handle, PChar(S), Length(S), R,
      DT_RIGHT or DT_SINGLELINE or DT_NOPREFIX or DT_NOCLIP);
    Inc(Y, LineH);
    Inc(Row);
  end;
end;

procedure TfrmLineEditor.FindEditWndProc(var Msg: TMessage);
begin
  FOldFindEditWndProc(Msg);
  { Enter/Esc chegam ao OnKeyDown do edit em vez do botao Default / Cancel. }
  if Msg.Msg = WM_GETDLGCODE then
    Msg.Result := Msg.Result or DLGC_WANTALLKEYS;
end;

procedure TfrmLineEditor.PaintFindHits;
var
  H: HWND;
  C: TControlCanvas;
  lh, firstLn, nVis, cStart, cEnd, lo, hi, mid, k, j, jEnd, x, y, x2, w, p, p2: Integer;
  SelS, SelL: Integer;
  R: TRect;
  ch: Char;
  Col: TColor;
begin
  if not mmContent.HandleAllocated then Exit;
  H := mmContent.Handle;
  C := TControlCanvas.Create;
  try
    C.Control := mmContent;
    C.Font.Assign(mmContent.Font);
    C.Font.Color := clBlack;
    lh := C.TextHeight('Wg');
    if lh < 1 then Exit;
    firstLn := SendMessage(H, EM_GETFIRSTVISIBLELINE, 0, 0);
    nVis := mmContent.ClientHeight div lh + 2;
    cStart := SendMessage(H, EM_LINEINDEX, firstLn, 0);
    if cStart < 0 then cStart := 0;
    cEnd := SendMessage(H, EM_LINEINDEX, firstLn + nVis, 0);
    if cEnd < 0 then
      cEnd := Length(FFindText);
    lo := 0;
    hi := High(FFindHits);
    while lo < hi do
    begin
      mid := (lo + hi) div 2;
      if FFindHits[mid].X + FFindHits[mid].Y <= cStart then
        lo := mid + 1
      else
        hi := mid;
    end;
    SelS := mmContent.SelStart;
    SelL := mmContent.SelLength;
    HideCaret(H);
    try
      for k := lo to High(FFindHits) do
      begin
        if FFindHits[k].X >= cEnd then Break;
        if (FFindHits[k].X = SelS) and (FFindHits[k].Y = SelL) then Continue;
        if k = FFindCur then
          Col := cFindCurColor
        else
          Col := cFindHitColor;
        C.Brush.Color := Col;
        C.Brush.Style := bsSolid;
        j := Max(FFindHits[k].X, cStart);
        jEnd := Min(FFindHits[k].X + FFindHits[k].Y, Min(cEnd, Length(FFindText)));
        if j >= jEnd then Continue;
        p := SendMessage(H, EM_POSFROMCHAR, j, 0);
        while j < jEnd do
        begin
          p2 := SendMessage(H, EM_POSFROMCHAR, j + 1, 0);
          ch := FFindText[j + 1];
          if (p <> -1) and (ch <> #13) and (ch <> #10) then
          begin
            x := SmallInt(LoWord(p));
            y := SmallInt(HiWord(p));
            if (p2 <> -1) and (SmallInt(HiWord(p2)) = y) and (SmallInt(LoWord(p2)) > x) then
              x2 := SmallInt(LoWord(p2))
            else
            begin
              if ch = #9 then
                w := C.TextWidth(' ')
              else
                w := C.TextWidth(ch);
              x2 := x + w;
            end;
            R := Rect(x, y, x2, y + lh);
            if (R.Bottom > 0) and (R.Top < mmContent.ClientHeight) then
            begin
              if ch = #9 then
                C.FillRect(R)
              else
                C.TextRect(R, x, y, ch);
            end;
          end;
          p := p2;
          Inc(j);
        end;
      end;
    finally
      ShowCaret(H);
    end;
  finally
    C.Free;
  end;
end;

procedure TfrmLineEditor.edtFindChange(Sender: TObject);
begin
  FEmptyReplOk := False;
  FFindTimer.Enabled := False;
  RecomputeFind(True);
end;

procedure TfrmLineEditor.edtFindEnter(Sender: TObject);
begin
  FFindAnchor := mmContent.SelStart;
end;

procedure TfrmLineEditor.edtFindKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  case Key of
    VK_RETURN:
      begin
        if ssShift in Shift then FindStep(-1) else FindStep(1);
        Key := 0;
      end;
    VK_DOWN:
      begin
        FindStep(1);
        Key := 0;
      end;
    VK_UP:
      begin
        FindStep(-1);
        Key := 0;
      end;
  end;
end;

procedure TfrmLineEditor.edtFindKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = #13) or (Key = #27) then
    Key := #0;
end;

procedure TfrmLineEditor.btnFindPrevClick(Sender: TObject);
begin
  FindStep(-1);
end;

procedure TfrmLineEditor.btnFindNextClick(Sender: TObject);
begin
  FindStep(1);
end;

procedure TfrmLineEditor.chkFindOptionClick(Sender: TObject);
begin
  GFindCase := FchkFindCase.Checked;
  GFindWord := FchkFindWord.Checked;
  GFindAccents := FchkFindAccents.Checked;
  GFindRegex := FchkFindRegex.Checked;
  FFindAnchor := mmContent.SelStart;
  RecomputeFind(FedtFind.Text <> '');
  if (Sender = FchkFindRegex) and FFindBarReady then
    LayoutMergePanel(pnlMerge.Visible, False);
end;

procedure TfrmLineEditor.mmContentChange(Sender: TObject);
begin
  { Digitação: um passo de desfazer por rajada (pausa de 1 s encerra o grupo). }
  if Assigned(FUndoList) and (FUndoDepth = 0) then
  begin
    if not FTypingGroup then
    begin
      PushUndo(FLastState);
      FTypingGroup := True;
    end;
    FUndoTimer.Enabled := False;
    FUndoTimer.Enabled := True;
    FLastState := CurState;
    UpdateUndoButtons;
  end;
  if not Assigned(FedtFind) or (FedtFind.Text = '') then Exit;
  FFindTimer.Enabled := False;
  FFindTimer.Enabled := True;
end;

procedure TfrmLineEditor.FindTimerTick(Sender: TObject);
begin
  FFindTimer.Enabled := False;
  RecomputeFind(False);
end;

procedure TfrmLineEditor.ReplaceCurrent;
var
  Hits: TArray<TPoint>;
  Reps: TStringList;
  Err: string;
  i, k, S: Integer;
begin
  if not Assigned(FedtFind) or not mmContent.Enabled then Exit;
  if FindTextMissing then Exit;
  Reps := TStringList.Create;
  try
    ScanMatches(mmContent.Text, Hits, Reps, Err);
    if Err <> '' then
    begin
      RecomputeFind(False);
      FindFailed(Err, 0);
      Exit;
    end;
    k := -1;
    for i := 0 to High(Hits) do
      if (Hits[i].X = mmContent.SelStart) and (Hits[i].Y = mmContent.SelLength) then
      begin
        k := i;
        Break;
      end;
    if k < 0 then
    begin
      { Seleção não é uma ocorrência: apenas posiciona na próxima. }
      FindStep(1);
      Exit;
    end;
    if not ConfirmEmptyReplace(1, True) then Exit;
    UndoBegin;
    try
      mmContent.SelText := Reps[k];
    finally
      UndoEnd;
    end;
    S := Hits[k].X + Length(Reps[k]);
  finally
    Reps.Free;
  end;
  FFindTimer.Enabled := False;
  mmContent.SelStart := S;
  mmContent.SelLength := 0;
  FFindAnchor := S;
  RecomputeFind(True);
  if Length(FFindHits) = 0 then
    mmContent.SelStart := S;
end;

procedure TfrmLineEditor.ReplaceAll;
var
  Hits: TArray<TPoint>;
  Reps: TStringList;
  Err, Src: string;
  SB: TStringBuilder;
  i, Last: Integer;
begin
  if not Assigned(FedtFind) or not mmContent.Enabled then Exit;
  if FindTextMissing then Exit;
  Src := mmContent.Text;
  Reps := TStringList.Create;
  try
    ScanMatches(Src, Hits, Reps, Err);
    if (Err <> '') or (Length(Hits) = 0) then
    begin
      RecomputeFind(False);
      FindFailed(Err, Length(Hits));
      Exit;
    end;
    if not ConfirmEmptyReplace(Length(Hits), False) then Exit;
    SB := TStringBuilder.Create(Length(Src));
    try
      Last := 1;
      for i := 0 to High(Hits) do
      begin
        SB.Append(Copy(Src, Last, Hits[i].X + 1 - Last));
        SB.Append(Reps[i]);
        Last := Hits[i].X + Hits[i].Y + 1;
      end;
      SB.Append(Copy(Src, Last, MaxInt));
      UndoBegin;
      try
        mmContent.Text := SB.ToString;
      finally
        UndoEnd;
      end;
    finally
      SB.Free;
    end;
  finally
    Reps.Free;
  end;
  FFindTimer.Enabled := False;
  mmContent.SelStart := 0;
  mmContent.SelLength := 0;
  RecomputeFind(False);
  FedtFind.Color := clWindow;
  FastFileMsgSuccess(Format(TrText('LineEditor.ReplacedMsg: %d'), [Length(Hits)]));
end;

procedure TfrmLineEditor.FocusReplace;
begin
  if not Assigned(FedtRepl) then Exit;
  if (FedtFind.Text = '') and (mmContent.SelLength > 0) then
    FocusFind;
  if FedtRepl.CanFocus then
    FedtRepl.SetFocus;
  FedtRepl.SelectAll;
end;

procedure TfrmLineEditor.ReplEditWndProc(var Msg: TMessage);
begin
  FOldReplEditWndProc(Msg);
  if Msg.Msg = WM_GETDLGCODE then
    Msg.Result := Msg.Result or DLGC_WANTALLKEYS;
end;

procedure TfrmLineEditor.edtReplKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    if ssShift in Shift then ReplaceAll else ReplaceCurrent;
    Key := 0;
  end;
end;

procedure TfrmLineEditor.edtReplKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = #13) or (Key = #10) or (Key = #27) then
    Key := #0;
end;

procedure TfrmLineEditor.btnReplOneClick(Sender: TObject);
begin
  ReplaceCurrent;
end;

procedure TfrmLineEditor.btnReplAllClick(Sender: TObject);
begin
  ReplaceAll;
end;

procedure TfrmLineEditor.FormKeyPressFind(Sender: TObject; var Key: Char);
begin
  { Atalhos Ctrl+tecla geram um caractere de controle (ex.: Ctrl+H = backspace). }
  if FSuppressCtrlChar then
  begin
    FSuppressCtrlChar := False;
    if Key < #32 then
      Key := #0;
  end;
end;

procedure TfrmLineEditor.MemoSelectAll;
begin
  if not mmContent.Enabled then Exit;
  mmContent.SelectAll;
  mmContent.SetFocus;
end;

procedure TfrmLineEditor.MemoCopy;
begin
  if not mmContent.Enabled then Exit;
  if mmContent.SelLength > 0 then
    mmContent.CopyToClipboard
  else
  begin
    mmContent.SelectAll;
    mmContent.CopyToClipboard;
  end;
end;

procedure TfrmLineEditor.MemoPaste;
begin
  if not mmContent.Enabled or mmContent.ReadOnly then Exit;
  if not (Clipboard.HasFormat(CF_TEXT) or Clipboard.HasFormat(CF_UNICODETEXT)) then
    Exit;
  { Um unico WM_PASTE (MemoWndProc faz o UndoBegin e bloqueia reentrada). }
  mmContent.Perform(WM_PASTE, 0, 0);
end;

procedure TfrmLineEditor.UpdateMemoToolButtons;
var
  En: Boolean;
begin
  En := mmContent.Enabled;
  btnSelectAll.Enabled := En;
  btnCopy.Enabled := En;
  btnPaste.Enabled := En and
    (Clipboard.HasFormat(CF_TEXT) or Clipboard.HasFormat(CF_UNICODETEXT));
  btnClear.Enabled := En;
  btnAskAI.Enabled := not FAskAIInProgress;
  if Assigned(FbtnAnon) then
    FbtnAnon.Enabled := En;
  if Assigned(FbtnExtract) then
    FbtnExtract.Enabled := En;
  if Assigned(FedtRepl) then
  begin
    FedtRepl.Enabled := En;
    FbtnReplOne.Enabled := En;
    FbtnReplAll.Enabled := En;
  end;
  UpdateUndoButtons;
end;

procedure TfrmLineEditor.btnClearClick(Sender: TObject);
begin
  if not mmContent.Enabled then Exit;
  UndoBegin;
  try
    mmContent.Clear;
  finally
    UndoEnd;
  end;
  mmContent.SetFocus;
end;

destructor TfrmLineEditor.Destroy;
begin
  if Assigned(FAIThread) then
  begin
    FAIThread.WaitFor;
    FreeAndNil(FAIThread);
  end;
  FreeAndNil(FUndoList);
  FreeAndNil(FRedoList);
  FreeAndNil(FMultiResult);
  inherited;
end;

procedure TfrmLineEditor.CreateUndo;

  function NewBtn(AClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := pnlMemoTools;
    Result.OnClick := AClick;
    Result.ShowHint := True;
    Result.Height := btnSelectAll.Height;
  end;

begin
  if Assigned(FUndoList) then Exit;
  FUndoList := TList<TLineEditorState>.Create;
  FRedoList := TList<TLineEditorState>.Create;
  FUndoTimer := TTimer.Create(Self);
  FUndoTimer.Enabled := False;
  FUndoTimer.Interval := 1000;
  FUndoTimer.OnTimer := UndoTimerTick;
  FbtnUndo := NewBtn(btnUndoClick);
  FbtnRedo := NewBtn(btnRedoClick);
  FbtnUndo.TabOrder := btnClear.TabOrder + 1;
  FbtnRedo.TabOrder := FbtnUndo.TabOrder + 1;
  FbtnAnon := NewBtn(btnAnonClick);
  FbtnAnon.TabOrder := btnAskAI.TabOrder + 1;
  FbtnExtract := NewBtn(btnExtractClick);
  FbtnExtract.TabOrder := FbtnAnon.TabOrder + 1;
end;

procedure TfrmLineEditor.btnAnonClick(Sender: TObject);
begin
  AnonymizeContent;
end;

procedure TfrmLineEditor.btnExtractClick(Sender: TObject);
begin
  ExtractContent;
end;

{ Substitui a seleção (que continua selecionada) ou todo o conteúdo, num passo de desfazer. }
procedure TfrmLineEditor.ReplaceMemoSource(AHasSel: Boolean; const ANew: string);
var
  SelPos: Integer;
begin
  UndoBegin;
  try
    if AHasSel then
    begin
      SelPos := mmContent.SelStart;
      mmContent.SelText := ANew;
      mmContent.SelStart := SelPos;
      mmContent.SelLength := Length(ANew);
    end
    else
      mmContent.Text := ANew;
  finally
    UndoEnd;
  end;
  if mmContent.CanFocus then
    mmContent.SetFocus;
end;

procedure TfrmLineEditor.ExtractContent;
var
  HasSel: Boolean;
  Src, Res: string;
begin
  if not mmContent.Enabled then Exit;
  HasSel := mmContent.SelLength > 0;
  if HasSel then
    Src := mmContent.SelText
  else
    Src := mmContent.Text;
  if Src = '' then
  begin
    MessageBeep(MB_OK);
    Exit;
  end;
  if ShowLineExtractDialog(Self, Src, HasSel, Res) then
    ReplaceMemoSource(HasSel, Res)
  else if mmContent.CanFocus then
    mmContent.SetFocus;
end;

{ Descaracteriza o texto selecionado (ou todo o conteúdo) com as opções e a chave
  da última descaracterização, para a linha ficar coerente com o resto do arquivo. }
procedure TfrmLineEditor.AnonymizeContent;
var
  HasSel, Changed: Boolean;
  Src, Res: string;
  B: TBytes;
  Raw, Outp: AnsiString;
  Engine: TAnonEngine;
begin
  if not mmContent.Enabled then Exit;
  HasSel := mmContent.SelLength > 0;
  if HasSel then
    Src := mmContent.SelText
  else
    Src := mmContent.Text;
  if Src = '' then
  begin
    MessageBeep(MB_OK);
    Exit;
  end;
  B := TEncoding.UTF8.GetBytes(Src);
  SetString(Raw, PAnsiChar(@B[0]), Length(B));
  Engine := TAnonEngine.Create(AnonLastOptions, 'UTF-8');
  try
    Outp := AnonPreviewBytes(Engine, Raw, 0, Changed);
  finally
    Engine.Free;
  end;
  if not Changed then
  begin
    FastFileMsgInfo(TrText('LineEditor.AnonNoChange'));
    Exit;
  end;
  SetLength(B, Length(Outp));
  Move(PAnsiChar(Outp)^, B[0], Length(Outp));
  Res := TEncoding.UTF8.GetString(B);
  ReplaceMemoSource(HasSel, Res);
end;

function TfrmLineEditor.CurState: TLineEditorState;
begin
  Result.Text := mmContent.Text;
  Result.SelStart := mmContent.SelStart;
  Result.SelLen := mmContent.SelLength;
end;

procedure TfrmLineEditor.PushUndo(const AState: TLineEditorState);
const
  cMaxUndo = 200;
begin
  FUndoList.Add(AState);
  while FUndoList.Count > cMaxUndo do
    FUndoList.Delete(0);
  FRedoList.Clear;
end;

{ Alterações feitas por código (colar, limpar, substituir...) viram um passo de desfazer. }
procedure TfrmLineEditor.UndoBegin;
begin
  if not Assigned(FUndoList) then Exit;
  if FUndoDepth = 0 then
  begin
    FTypingGroup := False;
    FUndoTimer.Enabled := False;
    FPendingState := CurState;
  end;
  Inc(FUndoDepth);
end;

procedure TfrmLineEditor.UndoEnd;
begin
  if not Assigned(FUndoList) then Exit;
  Dec(FUndoDepth);
  if FUndoDepth > 0 then Exit;
  if mmContent.Text <> FPendingState.Text then
    PushUndo(FPendingState);
  FLastState := CurState;
  UpdateUndoButtons;
end;

procedure TfrmLineEditor.ApplyInitialSelection;
var
  N, L: Integer;
begin
  if FPendingSelLen <= 0 then Exit;
  N := Length(mmContent.Text);
  if (FPendingSelStart < 0) or (FPendingSelStart >= N) then Exit;
  L := FPendingSelLen;
  if FPendingSelStart + L > N then
    L := N - FPendingSelStart;
  if L <= 0 then Exit;
  mmContent.HideSelection := False;
  mmContent.SelStart := FPendingSelStart;
  mmContent.SelLength := L;
  if mmContent.HandleAllocated then
    SendMessage(mmContent.Handle, EM_SCROLLCARET, 0, 0);
  if mmContent.CanFocus then
    ActiveControl := mmContent;
end;

procedure TfrmLineEditor.FormShow(Sender: TObject);
begin
  ApplyInitialSelection;
end;

procedure TfrmLineEditor.UndoReset;
begin
  if not Assigned(FUndoList) then Exit;
  FUndoList.Clear;
  FRedoList.Clear;
  FTypingGroup := False;
  FUndoTimer.Enabled := False;
  FLastState := CurState;
  UpdateUndoButtons;
end;

procedure TfrmLineEditor.ApplyState(const AState: TLineEditorState);
begin
  Inc(FUndoDepth);
  try
    mmContent.Text := AState.Text;
    mmContent.SelStart := AState.SelStart;
    mmContent.SelLength := AState.SelLen;
  finally
    Dec(FUndoDepth);
  end;
  FLastState := CurState;
  if mmContent.CanFocus then
    mmContent.SetFocus;
  if mmContent.HandleAllocated then
    SendMessage(mmContent.Handle, EM_SCROLLCARET, 0, 0);
  UpdateUndoButtons;
end;

procedure TfrmLineEditor.DoUndo;
var
  S: TLineEditorState;
begin
  if not Assigned(FUndoList) or not mmContent.Enabled or (FUndoList.Count = 0) then
  begin
    MessageBeep(MB_OK);
    Exit;
  end;
  FTypingGroup := False;
  FUndoTimer.Enabled := False;
  FRedoList.Add(CurState);
  S := FUndoList.Last;
  FUndoList.Delete(FUndoList.Count - 1);
  ApplyState(S);
end;

procedure TfrmLineEditor.DoRedo;
var
  S: TLineEditorState;
begin
  if not Assigned(FRedoList) or not mmContent.Enabled or (FRedoList.Count = 0) then
  begin
    MessageBeep(MB_OK);
    Exit;
  end;
  FTypingGroup := False;
  FUndoTimer.Enabled := False;
  FUndoList.Add(CurState);
  S := FRedoList.Last;
  FRedoList.Delete(FRedoList.Count - 1);
  ApplyState(S);
end;

procedure TfrmLineEditor.UpdateUndoButtons;
begin
  if not Assigned(FbtnUndo) then Exit;
  FbtnUndo.Enabled := mmContent.Enabled and (FUndoList.Count > 0);
  FbtnRedo.Enabled := mmContent.Enabled and (FRedoList.Count > 0);
end;

procedure TfrmLineEditor.UndoTimerTick(Sender: TObject);
begin
  FUndoTimer.Enabled := False;
  FTypingGroup := False;
end;

procedure TfrmLineEditor.btnUndoClick(Sender: TObject);
begin
  DoUndo;
end;

procedure TfrmLineEditor.btnRedoClick(Sender: TObject);
begin
  DoRedo;
end;

procedure TfrmLineEditor.EnsureEditContextMenu;
var
  I: Integer;
begin
  if not Assigned(FEditContextMenu) then
  begin
    FEditContextMenu := TPopupMenu.Create(Self);
    FEditContextMenu.OnPopup := EditContextMenuPopup;

    FContextUndo := TMenuItem.Create(FEditContextMenu);
    FContextUndo.OnClick := EditContextUndo;
    FEditContextMenu.Items.Add(FContextUndo);

    FContextUndoSeparator := TMenuItem.Create(FEditContextMenu);
    FContextUndoSeparator.Caption := '-';
    FEditContextMenu.Items.Add(FContextUndoSeparator);

    FContextCut := TMenuItem.Create(FEditContextMenu);
    FContextCut.OnClick := EditContextCut;
    FEditContextMenu.Items.Add(FContextCut);

    FContextCopy := TMenuItem.Create(FEditContextMenu);
    FContextCopy.OnClick := EditContextCopy;
    FEditContextMenu.Items.Add(FContextCopy);

    FContextPaste := TMenuItem.Create(FEditContextMenu);
    FContextPaste.OnClick := EditContextPaste;
    FEditContextMenu.Items.Add(FContextPaste);

    FContextDelete := TMenuItem.Create(FEditContextMenu);
    FContextDelete.OnClick := EditContextDelete;
    FEditContextMenu.Items.Add(FContextDelete);

    FContextSeparator := TMenuItem.Create(FEditContextMenu);
    FContextSeparator.Caption := '-';
    FEditContextMenu.Items.Add(FContextSeparator);

    FContextSelectAll := TMenuItem.Create(FEditContextMenu);
    FContextSelectAll.OnClick := EditContextSelectAll;
    FEditContextMenu.Items.Add(FContextSelectAll);
  end;
  for I := 0 to ComponentCount - 1 do
    if Components[I] is TCustomEdit then
      TLineEditorControlAccess(Components[I]).PopupMenu := FEditContextMenu;
  FEditContextMenu.BiDiMode := Application.BiDiMode;
end;

function TfrmLineEditor.EditContextTarget: TCustomEdit;
var
  C: TComponent;
begin
  Result := nil;
  if Assigned(FEditContextMenu) then
  begin
    C := FEditContextMenu.PopupComponent;
    if C is TCustomEdit then
      Exit(TCustomEdit(C));
  end;
  C := FindControl(GetFocus);
  if C is TCustomEdit then
    Result := TCustomEdit(C)
  else
    Result := mmContent;
end;

procedure TfrmLineEditor.EditContextMenuPopup(Sender: TObject);
var
  Target: TCustomEdit;
  HasSelection, CanUndo: Boolean;
begin
  FContextUndo.Caption := TrText('LineEditor.Undo');
  FContextCut.Caption := TrText('Cut');
  FContextCopy.Caption := TrText('Copy');
  FContextPaste.Caption := TrText('Paste');
  FContextDelete.Caption := TrText('Delete');
  FContextSelectAll.Caption := TrText('Select All');
  Target := EditContextTarget;
  HasSelection := False;
  CanUndo := False;
  if Assigned(Target) then
  begin
    HasSelection := Target.SelLength > 0;
    if Target = mmContent then
      CanUndo := Assigned(FUndoList) and (FUndoList.Count > 0)
    else
      CanUndo := SendMessage(Target.Handle, EM_CANUNDO, 0, 0) <> 0;
    FContextCut.Enabled := HasSelection and Target.Enabled and not Target.ReadOnly;
    FContextCopy.Enabled := HasSelection and Target.Enabled;
    FContextPaste.Enabled := Target.Enabled and not Target.ReadOnly and
      (Clipboard.HasFormat(CF_TEXT) or Clipboard.HasFormat(CF_UNICODETEXT));
    FContextDelete.Enabled := FContextCut.Enabled;
    FContextSelectAll.Enabled := Target.Enabled and (Length(Target.Text) > 0);
  end
  else
  begin
    FContextCut.Enabled := False;
    FContextCopy.Enabled := False;
    FContextPaste.Enabled := False;
    FContextDelete.Enabled := False;
    FContextSelectAll.Enabled := False;
  end;
  FContextUndo.Enabled := Assigned(Target) and Target.Enabled and CanUndo;
  FEditContextMenu.BiDiMode := Application.BiDiMode;
end;

procedure TfrmLineEditor.EditContextUndo(Sender: TObject);
var
  Target: TCustomEdit;
begin
  Target := EditContextTarget;
  if Target = mmContent then
    DoUndo
  else if Assigned(Target) and Target.Enabled then
    SendMessage(Target.Handle, EM_UNDO, 0, 0);
end;

procedure TfrmLineEditor.EditContextCut(Sender: TObject);
var
  Target: TCustomEdit;
begin
  Target := EditContextTarget;
  if not Assigned(Target) or not Target.Enabled or Target.ReadOnly or
     (Target.SelLength <= 0) then Exit;
  if Target = mmContent then
    UndoBegin;
  try
    Target.CutToClipboard;
  finally
    if Target = mmContent then
      UndoEnd;
  end;
end;

procedure TfrmLineEditor.EditContextCopy(Sender: TObject);
var
  Target: TCustomEdit;
begin
  Target := EditContextTarget;
  if Assigned(Target) and Target.Enabled and (Target.SelLength > 0) then
    Target.CopyToClipboard;
end;

procedure TfrmLineEditor.EditContextPaste(Sender: TObject);
var
  Target: TCustomEdit;
begin
  Target := EditContextTarget;
  if not Assigned(Target) or not Target.Enabled or Target.ReadOnly or
     not (Clipboard.HasFormat(CF_TEXT) or Clipboard.HasFormat(CF_UNICODETEXT)) then
    Exit;
  if Target = mmContent then
    MemoPaste
  else
    Target.PasteFromClipboard;
  UpdateMemoToolButtons;
end;

procedure TfrmLineEditor.EditContextDelete(Sender: TObject);
var
  Target: TCustomEdit;
begin
  Target := EditContextTarget;
  if not Assigned(Target) or not Target.Enabled or Target.ReadOnly or
     (Target.SelLength <= 0) then Exit;
  if Target = mmContent then
    UndoBegin;
  try
    Target.SelText := '';
  finally
    if Target = mmContent then
      UndoEnd;
  end;
end;

procedure TfrmLineEditor.EditContextSelectAll(Sender: TObject);
var
  Target: TCustomEdit;
begin
  Target := EditContextTarget;
  if Assigned(Target) and Target.Enabled then
    Target.SelectAll;
end;

function TfrmLineEditor.FindTextMissing: Boolean;
begin
  Result := FedtFind.Text = '';
  if not Result then Exit;
  FFindHits := nil;
  UpdateFindCount;
  FastFileMsgWarn(TrText('LineEditor.FindEmpty'));
  FocusFind;
end;

function TfrmLineEditor.FindFailed(const AErr: string; AHits: Integer): Boolean;
begin
  Result := (AErr <> '') or (AHits = 0);
  if not Result then Exit;
  if AErr <> '' then
    FastFileMsgWarn(Format(TrText('LineEditor.FindBadRegexMsg: %s'), [FedtFind.Text]))
  else
    FastFileMsgInfo(Format(TrText('LineEditor.FindNoneMsg: %s'), [FedtFind.Text]));
  FocusFind;
end;

function TfrmLineEditor.ConfirmEmptyReplace(ACount: Integer; AOnce: Boolean): Boolean;
begin
  Result := (FedtRepl.Text <> '') or (AOnce and FEmptyReplOk);
  if Result then Exit;
  Result := FastFileMessageDlg(
    Format(TrText('LineEditor.ReplaceEmptyConfirm: %d %s'), [ACount, FedtFind.Text]),
    mtConfirmation, [mbYes, mbNo], 0) = mrYes;
  if Result and AOnce then
    FEmptyReplOk := True;
end;

procedure TfrmLineEditor.edtReplChange(Sender: TObject);
begin
  FEmptyReplOk := False;
end;

procedure TfrmLineEditor.btnSelectAllClick(Sender: TObject);
begin
  MemoSelectAll;
end;

procedure TfrmLineEditor.btnCopyClick(Sender: TObject);
begin
  MemoCopy;
end;

procedure TfrmLineEditor.btnPasteClick(Sender: TObject);
begin
  MemoPaste;
  UpdateMemoToolButtons;
end;

procedure TfrmLineEditor.mmContentKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if not mmContent.Enabled then Exit;
  if ssCtrl in Shift then
  begin
    case Key of
      Ord('A'), Ord('a'):
        begin
          MemoSelectAll;
          Key := 0;
        end;
      Ord('C'), Ord('c'):
        begin
          MemoCopy;
          Key := 0;
        end;
      Ord('V'), Ord('v'):
        begin
          { So disparamos WM_PASTE uma vez; Key=0 evita o colar nativo em dobro. }
          FSuppressCtrlChar := True;
          MemoPaste;
          UpdateMemoToolButtons;
          Key := 0;
        end;
    end;
  end;
end;

procedure TfrmLineEditor.ApplyUiLanguage;
var
  W, MaxWidth: Integer;
  WorkArea: TRect;
  BL: IInterface;
begin
  EnsureEditContextMenu;
  BL := BidiLayoutScope([Self, pnlFooter]);
  Caption := TrText('File Line Editor');
  Label1.Caption := TrText('Operation:');
  Label2.Caption := TrText('Line Number:');
  Label3.Caption := TrText('Content:');
  btnSelectAll.Caption := WithKey(TrText('Select All'), cKeySelectAll);
  btnCopy.Caption := WithKey(TrText('Copy'), cKeyCopy);
  btnPaste.Caption := WithKey(TrText('Paste'), cKeyPaste);
  btnClear.Caption := WithKey(TrText('LineEditor.Clear'), cKeyClear);
  btnClear.Hint := TrText('LineEditor.ClearHint');
  btnClear.ShowHint := True;
  btnAskAI.Caption := WithKey(TrText('ListView.AskAI'), cKeyAskAI);
  btnAskAI.Hint := TrText('LineEditor.AskAIHint');
  btnAskAI.ShowHint := True;
  chkMergeLines.Caption := TrText('LineEditor.MergeLines');
  chkMergeLines.Hint := TrText('LineEditor.MergeLinesHint');
  chkMergeLines.ShowHint := True;
  lblMergeHint.Caption := TrText('LineEditor.MergeListHint');
  btnConfirm.Caption := WithKey(TrText('Confirm'), cKeyConfirm);
  btnCancel.Caption := WithKey(TrText('Cancel'), cKeyCancel);

  if Assigned(FbtnUndo) then
  begin
    FbtnUndo.Caption := WithKey(TrText('LineEditor.Undo'), cKeyUndo);
    FbtnUndo.Hint := TrText('LineEditor.UndoHint');
    FbtnRedo.Caption := WithKey(TrText('LineEditor.Redo'), cKeyRedo);
    FbtnRedo.Hint := TrText('LineEditor.RedoHint');
  end;
  if Assigned(FbtnAnon) then
  begin
    FbtnAnon.Caption := WithKey(TrText('LineEditor.Anon'), cKeyAnon);
    FbtnAnon.Hint := TrText('LineEditor.AnonHint');
  end;
  if Assigned(FbtnExtract) then
  begin
    FbtnExtract.Caption := WithKey(TrText('Extract.Button'), cKeyExtract);
    FbtnExtract.Hint := TrText('Extract.Hint');
  end;

  if FMultiMode then
  begin
    Caption := Format(TrText('LineEditor.MultiCaption'), [Length(FMultiLines)]);
    Label2.Caption := TrText('LineEditor.MultiLinesLabel');
    Label3.Caption := TrText('LineEditor.MultiContent');
    btnConfirm.Caption := WithKey(TrText('LineEditor.PreviewConfirm'), cKeyConfirm);
  end;

  btnConfirm.Width := FitButtonWidth(btnConfirm, FfPx(90));
  btnCancel.Width := FitButtonWidth(btnCancel, FfPx(90));
  ApplyFindCaptions;
  LayoutAdjacentButtons;

  { Legendas com atalhos alargam as barras: o formulário cresce até o limite da tela;
    acima disso a barra de ferramentas quebra em mais linhas. }
  W := MemoToolsWantedWidth + 2 * pnlMemoTools.Left;
  if Assigned(FbtnNextLine) then
    W := Max(W, FbtnNextLine.Left + FbtnNextLine.Width + pnlMemoTools.Left);
  FfWorkAreaOf(Self, WorkArea);
  MaxWidth := Min(FfPx(1100), WorkArea.Right - WorkArea.Left - FfPx(40));
  if MaxWidth < FfPx(320) then
    MaxWidth := FfPx(320);
  W := Min(W, MaxWidth);
  if ClientWidth < W then
    ClientWidth := W;
end;

procedure TfrmLineEditor.LayoutMemoTools;
var
  Btns: array[0..8] of TButton;
  i, x, y, w, h, gap: Integer;
  BL: IInterface;
begin
  BL := BidiLayoutScope([pnlMemoTools]);
  Btns[0] := btnSelectAll;
  Btns[1] := btnCopy;
  Btns[2] := btnPaste;
  Btns[3] := btnClear;
  Btns[4] := FbtnUndo;
  Btns[5] := FbtnRedo;
  Btns[6] := btnAskAI;
  Btns[7] := FbtnAnon;
  Btns[8] := FbtnExtract;
  h := btnSelectAll.Height;
  gap := FfPx(6);
  x := 0;
  y := FfPx(2);
  for i := Low(Btns) to High(Btns) do
  begin
    if not Assigned(Btns[i]) then Continue;
    w := FitButtonWidth(Btns[i], FfPx(80));
    if (x > 0) and (x + w > pnlMemoTools.ClientWidth) then
    begin
      x := 0;
      Inc(y, h + FfPx(4));
    end;
    Btns[i].SetBounds(x, y, w, h);
    Inc(x, w + gap);
  end;
  pnlMemoTools.Height := y + h + FfPx(2);
end;

function TfrmLineEditor.MemoToolsWantedWidth: Integer;
var
  Btns: array[0..8] of TButton;
  i: Integer;
begin
  Btns[0] := btnSelectAll;
  Btns[1] := btnCopy;
  Btns[2] := btnPaste;
  Btns[3] := btnClear;
  Btns[4] := FbtnUndo;
  Btns[5] := FbtnRedo;
  Btns[6] := btnAskAI;
  Btns[7] := FbtnAnon;
  Btns[8] := FbtnExtract;
  Result := 0;
  for i := Low(Btns) to High(Btns) do
    if Assigned(Btns[i]) then
      Inc(Result, FitButtonWidth(Btns[i], FfPx(80)) + FfPx(6));
end;

procedure TfrmLineEditor.CreateAdjacentButtons;

  function NewBtn(AClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.OnClick := AClick;
    Result.ShowHint := True;
    Result.Visible := False;
  end;

begin
  if Assigned(FbtnPrevLine) then Exit;
  FbtnPrevLine := NewBtn(btnPrevLineClick);
  FbtnNextLine := NewBtn(btnNextLineClick);
  FbtnPrevLine.TabOrder := edtLineNumber.TabOrder + 1;
  FbtnNextLine.TabOrder := FbtnPrevLine.TabOrder + 1;
  FLineCount := -1;
  edtLineNumber.OnChange := edtLineNumberChange;
end;

procedure TfrmLineEditor.LayoutAdjacentButtons;
var
  H, T: Integer;
  BL: IInterface;
begin
  if not Assigned(FbtnPrevLine) then Exit;
  BL := BidiLayoutScope([Self]);
  FbtnPrevLine.Caption := WithKey(TrText('LineEditor.CopyPrevLine'), cKeyPrevLine);
  FbtnNextLine.Caption := WithKey(TrText('LineEditor.CopyNextLine'), cKeyNextLine);
  H := btnSelectAll.Height;
  T := edtLineNumber.Top + (edtLineNumber.Height - H) div 2;
  FbtnPrevLine.SetBounds(chkMergeLines.Left, T, FitButtonWidth(FbtnPrevLine), H);
  FbtnNextLine.SetBounds(FbtnPrevLine.Left + FbtnPrevLine.Width + FfPx(6), T,
    FitButtonWidth(FbtnNextLine), H);
end;

function TfrmLineEditor.IsInsertOp: Boolean;
begin
  Result := (cbOperation.ItemIndex in [3, 4]) and not chkMergeLines.Checked;
end;

function TfrmLineEditor.AdjacentLineNo(ADir: Integer): Int64;
var
  Base: Int64;
begin
  Base := StrToInt64Def(Trim(edtLineNumber.Text), 0);
  if Base < 1 then Exit(0);
  { Antes de N: vizinhas N-1 e N. Depois de N: vizinhas N e N+1. }
  if cbOperation.ItemIndex = 4 then
  begin
    if ADir < 0 then Result := Base else Result := Base + 1;
  end
  else
  begin
    if ADir < 0 then Result := Base - 1 else Result := Base;
  end;
end;

function TfrmLineEditor.AdjacentLineText(ALine: Int64; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
  if ALine < 1 then Exit;
  if Assigned(FGetCount) then
  begin
    if FLineCount < 0 then
      FLineCount := FGetCount();
    if ALine > FLineCount then Exit;
  end;
  if Assigned(FGetLine) then
    AText := FGetLine(ALine)
  else if ALine = FOrigLineNo then
    AText := FOrigText
  else
    Exit;
  Result := Trim(AText) <> '';
end;

procedure TfrmLineEditor.UpdateAdjacentButtons;

  procedure UpdBtn(ABtn: TButton; ADir: Integer);
  var
    Ln: Int64;
    S: string;
  begin
    Ln := AdjacentLineNo(ADir);
    ABtn.Enabled := AdjacentLineText(Ln, S);
    if ABtn.Enabled then
      ABtn.Hint := Format(TrText('LineEditor.CopyLineHint: %d'), [Ln])
    else
      ABtn.Hint := TrText('LineEditor.AdjLineUnavailable');
  end;

var
  Show: Boolean;
begin
  if not Assigned(FbtnPrevLine) then Exit;
  if FMultiMode then
  begin
    FbtnPrevLine.Visible := False;
    FbtnNextLine.Visible := False;
    chkMergeLines.Visible := False;
    Exit;
  end;
  Show := IsInsertOp;
  FbtnPrevLine.Visible := Show;
  FbtnNextLine.Visible := Show;
  chkMergeLines.Visible := not Show;
  if not Show then Exit;
  UpdBtn(FbtnPrevLine, -1);
  UpdBtn(FbtnNextLine, 1);
end;

procedure TfrmLineEditor.btnPrevLineClick(Sender: TObject);
var
  S: string;
begin
  if AdjacentLineText(AdjacentLineNo(-1), S) then
  begin
    UndoBegin;
    try
      mmContent.Text := S;
    finally
      UndoEnd;
    end;
    mmContent.SetFocus;
  end;
end;

procedure TfrmLineEditor.btnNextLineClick(Sender: TObject);
var
  S: string;
begin
  if AdjacentLineText(AdjacentLineNo(1), S) then
  begin
    UndoBegin;
    try
      mmContent.Text := S;
    finally
      UndoEnd;
    end;
    mmContent.SetFocus;
  end;
end;

procedure TfrmLineEditor.edtLineNumberChange(Sender: TObject);
begin
  UpdateAdjacentButtons;
end;

procedure TfrmLineEditor.LayoutMergePanel(AShow: Boolean;
  AAdjustHeight: Boolean);
var
  ContentBottom, MemoH, NeedH, MergeH, Gap, Margin, MinMemo: Integer;
  MaxClientH, FrameH, GutterW, LabelH: Integer;
  WorkArea: TRect;
  BL: IInterface;
begin
  BL := BidiLayoutScope([Self, pnlMemoTools, pnlMerge, pnlFooter, FpnlFind]);
  MergeH := FfPx(168);
  Gap := FfPx(8);
  Margin := FfPx(16);
  MinMemo := FfPx(110);
  { Opaque panels — avoid AlphaControls/ParentBackground see-through. }
  Color := clBtnFace;
  if Assigned(pnlFooter) then
  begin
    pnlFooter.ParentBackground := False;
    pnlFooter.Color := clBtnFace;
  end;
  if Assigned(pnlMerge) then
  begin
    pnlMerge.ParentBackground := False;
    pnlMerge.Color := clBtnFace;
  end;
  if Assigned(pnlMemoTools) then
  begin
    pnlMemoTools.ParentBackground := False;
    pnlMemoTools.Color := clBtnFace;
  end;

  pnlMemoTools.Width := ClientWidth - 2 * Margin;
  LayoutMemoTools;
  LayoutFindBar;

  pnlMerge.Visible := AShow;
  if AShow then
    NeedH := mmContent.Top + MinMemo + Gap + MergeH + Gap + pnlFooter.Height
  else
    NeedH := mmContent.Top + FfPx(180) + Gap + pnlFooter.Height;
  if NeedH < FfPx(400) then NeedH := FfPx(400);
  if AShow and (NeedH < FfPx(540)) then NeedH := FfPx(540);
  if AAdjustHeight then
  begin
    FfWorkAreaOf(Self, WorkArea);
    FrameH := Height - ClientHeight;
    MaxClientH := WorkArea.Bottom - WorkArea.Top - FrameH - FfPx(16);
    if MaxClientH < FfPx(160) then
      MaxClientH := FfPx(160);
    if NeedH > MaxClientH then
      NeedH := MaxClientH;
    ClientHeight := NeedH;
  end;

  if Assigned(pnlFooter) then
  begin
    btnCancel.Left := pnlFooter.ClientWidth - Margin - btnCancel.Width;
    btnConfirm.Left := btnCancel.Left - Gap - btnConfirm.Width;
    btnConfirm.Top := FfPx(14);
    btnCancel.Top := FfPx(14);
    if Assigned(Bevel1) then
    begin
      if pnlFooter.ClientWidth - 2 * Margin > FfPx(100) then
        Bevel1.Width := pnlFooter.ClientWidth - 2 * Margin
      else
        Bevel1.Width := FfPx(100);
    end;
  end;

  ContentBottom := ClientHeight - pnlFooter.Height - Gap;
  if AShow then
  begin
    MergeH := Min(MergeH, Max(0, ContentBottom - mmContent.Top - FfPx(48) - Gap));
    pnlMerge.SetBounds(Margin, ContentBottom - MergeH,
      ClientWidth - 2 * Margin, MergeH);
    lblMergeHint.SetBounds(0, 0, pnlMerge.ClientWidth, FfPx(28));
    clbMerge.SetBounds(0, FfPx(30), pnlMerge.ClientWidth,
      Max(0, pnlMerge.ClientHeight - FfPx(30)));
    MemoH := pnlMerge.Top - mmContent.Top - Gap;
  end
  else
    MemoH := ContentBottom - mmContent.Top;

  if not AAdjustHeight and (MemoH < FfPx(48)) then
    MemoH := Max(0, MemoH);
  GutterW := GutterWidth;
  if GutterW > 0 then
  begin
    FGutter.SetBounds(Margin, mmContent.Top, GutterW, MemoH);
    edtLineNumber.SetBounds(Margin, edtLineNumber.Top, ClientWidth - 2 * Margin,
      edtLineNumber.Height);
    Label2.Left := Margin;
    pnlMemoTools.Left := Margin;
    { O texto explica a regra e e' longo: em janela estreita termina em reticencias e fica na dica. }
    Label3.AutoSize := False;
    Label3.EllipsisPosition := epEndEllipsis;
    Label3.ShowHint := True;
    Canvas.Font.Assign(Label3.Font);
    LabelH := Canvas.TextHeight('Wg');
    Label3.SetBounds(Margin, Min(Label3.Top, pnlMemoTools.Top - LabelH - 1),
      ClientWidth - 2 * Margin, LabelH);
  end;
  mmContent.SetBounds(Margin + GutterW, mmContent.Top, ClientWidth - 2 * Margin - GutterW, MemoH);
  SetMemoColor(clWindow);
  pnlMemoTools.Width := ClientWidth - 2 * Margin;
  cbOperation.Width := pnlMemoTools.Width;
  LayoutFindBar;
end;

procedure TfrmLineEditor.PopulateMergeList;
var
  Base, Lo, Hi, I, Total: Int64;
  Cap, Txt: string;
  Idx: Integer;
begin
  clbMerge.Items.Clear;
  if not Assigned(FGetLine) or not Assigned(FGetCount) then Exit;
  Total := FGetCount();
  if Total < 1 then Exit;
  Base := StrToInt64Def(Trim(edtLineNumber.Text), 1);
  if Base < 1 then Base := 1;
  if Base > Total then Base := Total;
  Lo := Max(Int64(1), Base - 40);
  Hi := Min(Total, Base + 40);
  clbMerge.Items.BeginUpdate;
  try
    I := Lo;
    while I <= Hi do
    begin
      Txt := FGetLine(I);
      if Length(Txt) > 72 then
        Txt := Copy(Txt, 1, 69) + '...';
      Cap := Format('%d: %s', [I, Txt]);
      Idx := clbMerge.Items.AddObject(Cap, TObject(NativeInt(I)));
      if I = Base then
        clbMerge.Checked[Idx] := True;
      Inc(I);
    end;
  finally
    clbMerge.Items.EndUpdate;
  end;
end;

procedure TfrmLineEditor.RefreshMergePreview;
var
  Target: Int64;
  Del: TList;
  Joined: string;
begin
  if FUpdatingMergePreview then Exit;
  if not chkMergeLines.Checked then Exit;
  Del := TList.Create;
  try
    if CollectMergeSelection(Target, Del, Joined, True) then
    begin
      FUpdatingMergePreview := True;
      UndoBegin;
      try
        mmContent.Text := Joined;
        edtLineNumber.Text := IntToStr(Target);
      finally
        UndoEnd;
        FUpdatingMergePreview := False;
      end;
    end;
  finally
    Del.Free;
  end;
end;

function TfrmLineEditor.CollectMergeSelection(out ATargetLine: Int64;
  ADeleteLines: TList; out AJoined: string;
  const ASilent: Boolean): Boolean;
var
  I: Integer;
  Ln: Int64;
  Parts: TStringList;
  First: Boolean;
begin
  Result := False;
  ATargetLine := 0;
  AJoined := '';
  if Assigned(ADeleteLines) then
    ADeleteLines.Clear;
  if not Assigned(FGetLine) then Exit;

  Parts := TStringList.Create;
  try
    First := True;
    for I := 0 to clbMerge.Items.Count - 1 do
      if clbMerge.Checked[I] then
      begin
        Ln := NativeInt(clbMerge.Items.Objects[I]);
        if Ln < 1 then Continue;
        if First then
        begin
          ATargetLine := Ln;
          First := False;
        end
        else if Assigned(ADeleteLines) then
          ADeleteLines.Add(Pointer(NativeInt(Ln)));
        Parts.Add(FGetLine(Ln));
      end;
    if Parts.Count < 2 then
    begin
      if not ASilent then
        ShowAppMessage(TrText('LineEditor.MergeNeedTwo'));
      Exit;
    end;
    { Join into one physical line (no separators) — user can edit before confirm. }
    AJoined := '';
    for I := 0 to Parts.Count - 1 do
      AJoined := AJoined + Parts[I];
    Result := True;
  finally
    Parts.Free;
  end;
end;

procedure TfrmLineEditor.chkMergeLinesClick(Sender: TObject);
begin
  if chkMergeLines.Checked then
  begin
    if (not Assigned(FGetLine)) or (not Assigned(FGetCount)) then
    begin
      chkMergeLines.Checked := False;
      ShowAppMessage(TrText('LineEditor.MergeUnavailable'));
      Exit;
    end;
    { Force edit mode for merge. }
    cbOperation.ItemIndex := 2;
    cbOperationChange(nil);
    cbOperation.Enabled := False;
    PopulateMergeList;
    LayoutMergePanel(True);
    RefreshMergePreview;
  end
  else
  begin
    if not (Tag = 1) then { Tag=1 means ALockOperation }
      cbOperation.Enabled := True;
    LayoutMergePanel(False);
  end;
end;

procedure TfrmLineEditor.clbMergeClickCheck(Sender: TObject);
begin
  RefreshMergePreview;
end;

function TfrmLineEditor.PromptAskAiGoal(out AGoal: string): Boolean;
var
  Frm: TForm;
  Lbl: TLabel;
  Memo: TMemo;
  Footer: TPanel;
  BtnOk, BtnCancel: TButton;
  LineHint, Cap: string;
  R: TRect;
  LabelH, MemoTop, MemoH: Integer;
begin
  Result := False;
  AGoal := '';
  LineHint := Trim(edtLineNumber.Text);
  Frm := TForm.CreateNew(nil);
  try
    Frm.BorderStyle := bsDialog;
    Frm.Position := poOwnerFormCenter;
    Frm.Caption := TrText('ListView.AskAI');
    Frm.Font.Name := FONT_SEGOE_UI;
    Frm.Font.Size := 9;
    Frm.Color := clBtnFace;
    FfPrepareDialog(Frm, 480, 280);

    Footer := TPanel.Create(Frm);
    Footer.Parent := Frm;
    Footer.Align := alBottom;
    Footer.Height := 48;
    Footer.BevelOuter := bvNone;
    Footer.ParentBackground := False;
    Footer.Color := clBtnFace;

    BtnCancel := TButton.Create(Frm);
    BtnCancel.Parent := Footer;
    BtnCancel.Caption := TrText('Cancel');
    BtnCancel.ModalResult := mrCancel;
    BtnCancel.Cancel := True;
    BtnCancel.SetBounds(Footer.ClientWidth - 12 - 88, 12, 88, 28);
    BtnCancel.Anchors := [akTop, akRight];

    BtnOk := TButton.Create(Frm);
    BtnOk.Parent := Footer;
    BtnOk.Caption := TrText('OK');
    BtnOk.ModalResult := mrOk;
    BtnOk.Default := True;
    BtnOk.SetBounds(BtnCancel.Left - 8 - 88, 12, 88, 28);
    BtnOk.Anchors := [akTop, akRight];

    if chkMergeLines.Checked then
      Cap := TrText('LineEditor.AskAI.MergePrompt')
    else
      Cap := Format(TrText('LineEditor.AskAI.PromptLabel: %s'), [LineHint]);

    Lbl := TLabel.Create(Frm);
    Lbl.Parent := Frm;
    Lbl.AutoSize := False;
    Lbl.WordWrap := True;
    Lbl.Transparent := True;
    Lbl.Layout := tlTop;
    Lbl.Caption := Cap;
    Lbl.SetBounds(12, 12, Frm.ClientWidth - 24, 40);
    Frm.Canvas.Font.Assign(Lbl.Font);
    R := Rect(0, 0, Lbl.Width, 0);
    DrawText(Frm.Canvas.Handle, PChar(Cap), Length(Cap), R,
      DT_LEFT or DT_WORDBREAK or DT_CALCRECT or DT_NOPREFIX);
    LabelH := R.Bottom - R.Top + 4;
    if LabelH < 20 then LabelH := 20;
    if LabelH > 72 then LabelH := 72;
    Lbl.Height := LabelH;

    MemoTop := Lbl.Top + Lbl.Height + 8;
    MemoH := Frm.ClientHeight - Footer.Height - MemoTop - 8;
    if MemoH < 80 then MemoH := 80;
    Memo := TMemo.Create(Frm);
    Memo.Parent := Frm;
    Memo.ScrollBars := ssVertical;
    Memo.WantReturns := True;
    Memo.SetBounds(12, MemoTop, Frm.ClientWidth - 24, MemoH);

    if Frm.ShowModal = mrOk then
    begin
      AGoal := Trim(Memo.Text);
      Result := AGoal <> '';
      if not Result then
        ShowAppMessage(TrText('ListView.AskAI.NeedGoal'));
    end;
  finally
    Frm.Free;
  end;
end;

procedure TfrmLineEditor.btnAskAIClick(Sender: TObject);
var
  Goal, Prompt, Excerpt, LineNums: string;
  Target: Int64;
  Del: TList;
  Joined: string;
  I: Integer;
  Ln: Int64;
begin
  if FAskAIInProgress then Exit;
  if not PromptAskAiGoal(Goal) then Exit;

  LineNums := Trim(edtLineNumber.Text);
  Excerpt := mmContent.Text;

  if chkMergeLines.Checked then
  begin
    Del := TList.Create;
    try
      if CollectMergeSelection(Target, Del, Joined) then
      begin
        LineNums := IntToStr(Target);
        for I := 0 to Del.Count - 1 do
          LineNums := LineNums + ',' + IntToStr(NativeInt(Del[I]));
        Excerpt := Joined;
      end;
    finally
      Del.Free;
    end;
  end;

  if FMultiMode then
    LineNums := MultiLineSummary(500) + '. The input has ' +
      IntToStr(Length(FMultiLines)) + ' lines, one per file line, in this order; ' +
      'return exactly ' + IntToStr(Length(FMultiLines)) +
      ' lines in the same order and never merge or split lines';

  Prompt :=
    'Apply the user instruction to the complete input text from line(s) ' +
    LineNums + '.' + #13#10 +
    'Preserve every character, field, delimiter, spacing, and line break that ' +
    'the instruction does not ask to change. Return only the complete ' +
    'transformed text, with no explanation, quotation marks, or Markdown.' + #13#10 +
    'If the instruction is ambiguous or cannot be applied, return the input ' +
    'text unchanged.' + #13#10#13#10 +
    'USER INSTRUCTION:' + #13#10 + Goal + #13#10#13#10 +
    'INPUT TEXT:' + #13#10 + Excerpt;

  if Assigned(FAIThread) then
  begin
    FAIThread.WaitFor;
    FreeAndNil(FAIThread);
  end;
  FAskAICaption := btnAskAI.Caption;
  FAskAIOldConfirmEnabled := btnConfirm.Enabled;
  FAskAIOldCancelEnabled := btnCancel.Enabled;
  FAskAIOldMemoEnabled := mmContent.Enabled;
  FAskAIOldAskEnabled := btnAskAI.Enabled;
  FAskAIInProgress := True;
  btnAskAI.Caption := TrText('Assistant.Thinking');
  btnAskAI.Enabled := False;
  if Assigned(FbtnRegexAI) then
    FbtnRegexAI.Enabled := False;
  btnConfirm.Enabled := False;
  btnCancel.Enabled := False;
  mmContent.Enabled := False;
  LayoutMemoTools;
  try
    FAIThread := TLineEditorAIThread.Create(Self, WideString(Prompt));
    FAIThread.Start;
  except
    on E: Exception do
      AskAIResult(False, '', E.Message);
  end;
end;

function FirstRegexPatternLine(const AAnswer: string): string;
var
  SL: TStringList;
  I: Integer;
begin
  Result := '';
  SL := TStringList.Create;
  try
    SL.Text := AAnswer;
    for I := 0 to SL.Count - 1 do
    begin
      Result := Trim(SL[I]);
      if (Result = '') or (Copy(Result, 1, 3) = '```') then
        Continue;
      if (Length(Result) >= 2) and (Result[1] = '`') and (Result[Length(Result)] = '`') then
        Result := Trim(Copy(Result, 2, Length(Result) - 2));
      Exit;
    end;
    Result := '';
  finally
    SL.Free;
  end;
end;

procedure TfrmLineEditor.btnRegexAIClick(Sender: TObject);
var
  Pat, Prompt: string;
begin
  if FAskAIInProgress then Exit;
  Pat := Trim(FedtFind.Text);
  if Pat = '' then
    Pat := '-';
  Prompt := TrText('AI.Context.LineEditorRegex') + #13#10 + Pat;
  if Assigned(FAIThread) then
  begin
    FAIThread.WaitFor;
    FreeAndNil(FAIThread);
  end;
  FRegexAsk := True;
  FRegexAskCaption := FbtnRegexAI.Caption;
  FAskAICaption := btnAskAI.Caption;
  FAskAIOldConfirmEnabled := btnConfirm.Enabled;
  FAskAIOldCancelEnabled := btnCancel.Enabled;
  FAskAIOldMemoEnabled := mmContent.Enabled;
  FAskAIOldAskEnabled := btnAskAI.Enabled;
  FAskAIInProgress := True;
  FbtnRegexAI.Caption := TrText('Assistant.Thinking');
  FbtnRegexAI.Enabled := False;
  btnAskAI.Enabled := False;
  btnConfirm.Enabled := False;
  btnCancel.Enabled := False;
  mmContent.Enabled := False;
  LayoutMemoTools;
  try
    FAIThread := TLineEditorAIThread.Create(Self, WideString(Prompt));
    FAIThread.Start;
  except
    on E: Exception do
      AskAIResult(False, '', E.Message);
  end;
end;

procedure TfrmLineEditor.AskAIResult(AOk: Boolean; const AAnswer: WideString;
  const AError: string);
var
  RegexAsk: Boolean;
  Pattern: string;
begin
  RegexAsk := FRegexAsk;
  FRegexAsk := False;
  FAskAIInProgress := False;
  btnAskAI.Caption := FAskAICaption;
  btnAskAI.Enabled := FAskAIOldAskEnabled;
  if Assigned(FbtnRegexAI) then
  begin
    if FRegexAskCaption <> '' then
      FbtnRegexAI.Caption := FRegexAskCaption;
    FbtnRegexAI.Enabled := True;
  end;
  btnConfirm.Enabled := FAskAIOldConfirmEnabled;
  btnCancel.Enabled := FAskAIOldCancelEnabled;
  mmContent.Enabled := FAskAIOldMemoEnabled;
  LayoutMemoTools;
  if not AOk then
  begin
    ShowAppMessage(Format(TrText('LineEditor.AskAI.RequestFailed: %s'), [AError]));
    Exit;
  end;
  if Trim(AAnswer) = '' then
  begin
    ShowAppMessage(TrText('LineEditor.AskAI.EmptyResponse'));
    Exit;
  end;
  if RegexAsk then
  begin
    Pattern := FirstRegexPatternLine(string(AAnswer));
    if Pattern = '' then
    begin
      ShowAppMessage(TrText('LineEditor.AskAI.EmptyResponse'));
      Exit;
    end;
    FedtFind.Text := Pattern;
    if not FchkFindRegex.Checked then
      FchkFindRegex.Checked := True;
    if FedtFind.CanFocus then
      FedtFind.SetFocus;
    Exit;
  end;
  UndoBegin;
  try
    mmContent.Text := string(AAnswer);
  finally
    UndoEnd;
  end;
  if mmContent.Enabled then
    mmContent.SetFocus;
end;

procedure TfrmLineEditor.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if FAskAIInProgress then
    CanClose := False;
end;

class function TfrmLineEditor.Execute(var Op: TOperationType;
  var LineNum: Int64; var TextContent: String;
  const ALockOperation: Boolean = False;
  AGetLine: TLineEditorGetLineEvent = nil;
  AGetCount: TLineEditorGetCountEvent = nil;
  AMergeDeleteLines: TList = nil;
  const AInsertAfter: Boolean = False;
  const ASelStart: Integer = -1; const ASelLen: Integer = 0;
  const AAskLineBreaks: Boolean = False): Boolean;
var
  InitialOp: TOperationType;
  InitialText, TempText: String;
  Target: Int64;
  Joined: string;
  WantInsertAfter: Boolean;

  function NormalizeEditorNewlines(const S: string): string;
  begin
    Result := StringReplace(S, #13#10, #10, [rfReplaceAll]);
    Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
  end;
begin
  Result := False;
  if Assigned(AMergeDeleteLines) then
    AMergeDeleteLines.Clear;
  frmLineEditor := TfrmLineEditor.Create(nil);
  try
    frmLineEditor.Color := clBtnFace;
    frmLineEditor.DoubleBuffered := True;
    frmLineEditor.AlphaBlend := False;
    ApplyTranslationsToForm(frmLineEditor);
    frmLineEditor.FAskLineBreaks := AAskLineBreaks;
    frmLineEditor.FGetLine := AGetLine;
    frmLineEditor.FGetCount := AGetCount;
    frmLineEditor.FMergeDeleteLines := AMergeDeleteLines;
    frmLineEditor.CreateUndo;
    frmLineEditor.CreateFindBar;
    frmLineEditor.CreateAdjacentButtons;
    FfPrepareDialog(frmLineEditor, 600, 420);
    frmLineEditor.ApplyUiLanguage;
    InitialOp := Op;
    InitialText := NormalizeEditorNewlines(TextContent);
    frmLineEditor.FOrigText := TextContent;
    frmLineEditor.FOrigLineNo := LineNum;
    frmLineEditor.OnShow := frmLineEditor.FormShow;
    if Op = otInsert then
    begin
      frmLineEditor.FPendingSelStart := -1;
      frmLineEditor.FPendingSelLen := 0;
    end
    else
    begin
      frmLineEditor.FPendingSelStart := ASelStart;
      frmLineEditor.FPendingSelLen := ASelLen;
    end;

    frmLineEditor.cbOperation.Items.Clear;
    frmLineEditor.cbOperation.Items.Add(TrText('Delete Line'));
    frmLineEditor.cbOperation.Items.Add(TrText('Duplicate Line'));
    frmLineEditor.cbOperation.Items.Add(TrText('Edit Line'));
    frmLineEditor.cbOperation.Items.Add(TrText('Insert line before'));
    frmLineEditor.cbOperation.Items.Add(TrText('Insert line after'));

    case Op of
      otDelete:    frmLineEditor.cbOperation.ItemIndex := 0;
      otDuplicate: frmLineEditor.cbOperation.ItemIndex := 1;
      otEdit:      frmLineEditor.cbOperation.ItemIndex := 2;
      otInsert:
        if AInsertAfter then
          frmLineEditor.cbOperation.ItemIndex := 4
        else
          frmLineEditor.cbOperation.ItemIndex := 3;
    else
      frmLineEditor.cbOperation.ItemIndex := 2;
    end;

    if ALockOperation then
    begin
      frmLineEditor.Tag := 1;
      frmLineEditor.cbOperation.Enabled := False;
      frmLineEditor.edtLineNumber.ReadOnly := True;
      frmLineEditor.edtLineNumber.Color := clBtnFace;
    end
    else
      frmLineEditor.Tag := 0;

    frmLineEditor.chkMergeLines.Enabled :=
      Assigned(AGetLine) and Assigned(AGetCount) and Assigned(AMergeDeleteLines);
    frmLineEditor.LayoutMergePanel(False);

    frmLineEditor.cbOperationChange(nil);

    if LineNum > 0 then
      frmLineEditor.edtLineNumber.Text := IntToStr(LineNum)
    else
      frmLineEditor.edtLineNumber.Text := '';

    if Op = otInsert then
      frmLineEditor.mmContent.Text := ''
    else
      frmLineEditor.mmContent.Text := TextContent;
    frmLineEditor.ApplyInitialSelection;
    frmLineEditor.UndoReset;
    frmLineEditor.UpdateMemoToolButtons;
    frmLineEditor.UpdateAdjacentButtons;

    if frmLineEditor.ShowModal = mrOk then
    begin
      if frmLineEditor.chkMergeLines.Checked then
      begin
        if not frmLineEditor.CollectMergeSelection(Target,
          AMergeDeleteLines, Joined) then
        begin
          Result := False;
          Exit;
        end;
        Op := otEdit;
        LineNum := Target;
        TextContent := NormalizeEditorNewlines(frmLineEditor.mmContent.Text);
        if (Length(TextContent) > 0) and (TextContent[Length(TextContent)] = #10) then
          SetLength(TextContent, Length(TextContent) - 1);
        Result := True;
        Exit;
      end;

      WantInsertAfter := False;
      if ALockOperation then
      begin
        Op := InitialOp;
        WantInsertAfter := AInsertAfter and (Op = otInsert);
      end
      else
        case frmLineEditor.cbOperation.ItemIndex of
          0: Op := otDelete;
          1: Op := otDuplicate;
          2: Op := otEdit;
          3: Op := otInsert;
          4: begin Op := otInsert; WantInsertAfter := True; end;
        end;

      LineNum := StrToInt64Def(frmLineEditor.edtLineNumber.Text, 0);

      TempText := NormalizeEditorNewlines(frmLineEditor.mmContent.Text);
      if (Length(TempText) > 0) and (TempText[Length(TempText)] = #10) then
        SetLength(TempText, Length(TempText) - 1);
      TextContent := TempText;

      if Op = otDuplicate then
      begin
        Op := otInsert;
        Inc(LineNum);
      end
      else if WantInsertAfter then
        Inc(LineNum);

      if (InitialOp = otEdit) and (Op = otEdit) and
         (NormalizeEditorNewlines(TextContent) = InitialText) then
      begin
        Result := False;
        Exit;
      end;
      Result := True;
    end;
  finally
    FreeAndNil(frmLineEditor);
  end;
end;

class function TfrmLineEditor.ExecuteMulti(const ALineNos: array of Int64;
  AOld, ANew: TStrings): Boolean;
var
  I, Shift: Integer;
  SB: TStringBuilder;
  Frm: TfrmLineEditor;
begin
  Result := False;
  if Assigned(ANew) then
    ANew.Clear;
  if (Length(ALineNos) = 0) or not Assigned(AOld) or not Assigned(ANew) or
     (AOld.Count <> Length(ALineNos)) then
    Exit;
  Frm := TfrmLineEditor.Create(nil);
  frmLineEditor := Frm;
  try
    Frm.Color := clBtnFace;
    Frm.DoubleBuffered := True;
    Frm.AlphaBlend := False;
    ApplyTranslationsToForm(Frm);
    Frm.FMultiMode := True;
    SetLength(Frm.FMultiLines, Length(ALineNos));
    for I := 0 to High(ALineNos) do
      Frm.FMultiLines[I] := ALineNos[I];
    Frm.FMultiOld := AOld;
    Frm.CreateUndo;
    Frm.CreateFindBar;
    Frm.CreateAdjacentButtons;
    Frm.CreateLineGutter;
    { A operacao e' fixa e o titulo ja' diz qual e': a altura fica para o texto. }
    Shift := Frm.Label2.Top - Frm.Label1.Top;
    for I := 0 to Frm.ControlCount - 1 do
      if (Frm.Controls[I].Align = alNone) and (Frm.Controls[I].Top >= Frm.Label2.Top) then
        Frm.Controls[I].Top := Frm.Controls[I].Top - Shift;
    Frm.Label1.Visible := False;
    Frm.cbOperation.Visible := False;
    FfPrepareDialog(Frm, 760, 520);
    Frm.ApplyUiLanguage;

    Frm.Tag := 1;
    Frm.cbOperation.Items.Clear;
    Frm.cbOperation.Items.Add(TrText('LineEditor.MultiOp'));
    Frm.cbOperation.ItemIndex := 0;
    Frm.cbOperation.Enabled := False;
    Frm.chkMergeLines.Checked := False;
    Frm.chkMergeLines.Enabled := False;
    Frm.LayoutMergePanel(False);
    Frm.edtLineNumber.ReadOnly := True;
    Frm.edtLineNumber.Color := clBtnFace;
    Frm.edtLineNumber.Text := Frm.MultiLineSummary(12);
    Frm.edtLineNumber.Hint := Frm.MultiLineSummary(300);
    Frm.edtLineNumber.ShowHint := True;

    Frm.mmContent.WordWrap := False;
    Frm.mmContent.ScrollBars := ssBoth;
    SB := TStringBuilder.Create;
    try
      for I := 0 to AOld.Count - 1 do
      begin
        if I > 0 then
          SB.Append(#13#10);
        SB.Append(AOld[I]);
      end;
      Frm.mmContent.Text := SB.ToString;
    finally
      SB.Free;
    end;
    Frm.cbOperationChange(nil);
    Frm.UndoReset;
    Frm.UpdateMemoToolButtons;
    Frm.UpdateAdjacentButtons;
    Frm.ActiveControl := Frm.mmContent;

    if (Frm.ShowModal = mrOk) and Assigned(Frm.FMultiResult) then
    begin
      ANew.Assign(Frm.FMultiResult);
      Result := ANew.Count = AOld.Count;
    end;
  finally
    frmLineEditor := nil;
    Frm.Free;
  end;
end;

function TfrmLineEditor.MultiLineSummary(AMaxShown: Integer): string;
var
  I, N: Integer;
begin
  Result := '';
  N := Min(Length(FMultiLines), AMaxShown);
  for I := 0 to N - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + IntToStr(FMultiLines[I]);
  end;
  if Length(FMultiLines) > N then
    Result := Result + ', ' + #$2026;
end;

{ O memo tem de manter uma linha por linha selecionada; a gravacao so acontece
  depois da pre-visualizacao confirmada. }
procedure TfrmLineEditor.ConfirmMulti;
var
  T: string;
  L: TStringList;
  I, Start, N, Changed: Integer;
begin
  T := StringReplace(mmContent.Text, #13#10, #10, [rfReplaceAll]);
  T := StringReplace(T, #13, #10, [rfReplaceAll]);
  N := Length(FMultiLines);
  L := TStringList.Create;
  try
    Start := 1;
    for I := 1 to Length(T) do
      if T[I] = #10 then
      begin
        L.Add(Copy(T, Start, I - Start));
        Start := I + 1;
      end;
    L.Add(Copy(T, Start, MaxInt));
    if (L.Count = N + 1) and (L[L.Count - 1] = '') then
      L.Delete(L.Count - 1);
    if L.Count <> N then
    begin
      ShowAppMessage(Format(TrText('LineEditor.MultiCountMismatch'), [N, L.Count]));
      if mmContent.CanFocus then
        mmContent.SetFocus;
      Exit;
    end;
    Changed := 0;
    for I := 0 to N - 1 do
      if L[I] <> FMultiOld[I] then
        Inc(Changed);
    if Changed = 0 then
    begin
      ShowAppMessage(TrText('LineEditor.MultiNoChange'));
      Exit;
    end;
    if not ShowLinesChangePreview(Self, TrText('LinesPreview.Caption'), FMultiLines,
      FMultiOld, L) then
      Exit;
    FreeAndNil(FMultiResult);
    FMultiResult := L;
    L := nil;
    ModalResult := mrOk;
  finally
    L.Free;
  end;
end;

procedure TfrmLineEditor.cbOperationChange(Sender: TObject);
begin
  if FMultiMode or chkMergeLines.Checked then
  begin
    mmContent.Enabled := True;
    SetMemoColor(clWindow);
    UpdateMemoToolButtons;
    UpdateAdjacentButtons;
    Exit;
  end;
  mmContent.Enabled := (cbOperation.ItemIndex in [2, 3, 4]);
  if not mmContent.Enabled then
    SetMemoColor(clBtnFace)
  else
    SetMemoColor(clWindow);
  if Sender <> nil then
  begin
    UndoBegin;
    try
      if IsInsertOp then
      begin
        if mmContent.Text = FOrigText then
          mmContent.Text := '';
      end
      else if mmContent.Text = '' then
        mmContent.Text := FOrigText;
    finally
      UndoEnd;
    end;
  end;
  UpdateMemoToolButtons;
  UpdateAdjacentButtons;
end;

{ O word wrap do memo nao grava quebras, mas Enter e colar gravam. Com mais de uma linha,
  pergunta antes de fechar: gravar X linhas, juntar numa so ou continuar editando.
  True = seguir para a confirmacao normal. Quebras no fim sao descartadas. }
function TfrmLineEditor.ResolveLineBreaks: Boolean;
var
  S: string;
  I, N: Integer;

  procedure SetContent(const AText: string);
  begin
    UndoBegin;
    try
      mmContent.Text := AText;
    finally
      UndoEnd;
    end;
  end;

begin
  Result := True;
  if not FAskLineBreaks or (cbOperation.ItemIndex <> 2) then Exit;
  S := StringReplace(mmContent.Text, #13#10, #10, [rfReplaceAll]);
  S := StringReplace(S, #13, #10, [rfReplaceAll]);
  N := Length(S);
  while (N > 0) and (S[N] = #10) do
    Dec(N);
  I := Length(S) - N;
  SetLength(S, N);
  { Execute descarta uma quebra no fim, nao varias. }
  if I > 1 then
    SetContent(StringReplace(S, #10, #13#10, [rfReplaceAll]));
  N := 1;
  for I := 1 to Length(S) do
    if S[I] = #10 then
      Inc(N);
  if N = 1 then Exit;
  case FastFileMessageDlg(Format(TrText('LineEditor.SplitAsk'), [N, FOrigLineNo]),
    mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes:
      begin
        { A pergunta ja foi a confirmacao. }
        ModalResult := mrOk;
        Result := False;
      end;
    mrNo:
      SetContent(StringReplace(S, #10, '', [rfReplaceAll]));
  else
    begin
      if mmContent.CanFocus then
        mmContent.SetFocus;
      Result := False;
    end;
  end;
end;

procedure TfrmLineEditor.btnConfirmClick(Sender: TObject);
var
  OpText, MsgText: string;
  Target: Int64;
  Del: TList;
  Joined: string;
  Extra: string;
begin
  if FMultiMode then
  begin
    ConfirmMulti;
    Exit;
  end;
  if Trim(edtLineNumber.Text) = '' then
  begin
    ShowAppMessage('Line Number is required.');
    Exit;
  end;

  if chkMergeLines.Checked then
  begin
    Del := TList.Create;
    try
      if not CollectMergeSelection(Target, Del, Joined) then Exit;
      MsgText := TrText('LineEditor.MergeConfirm') + #13#10#13#10 +
        Format(TrText('LineEditor.MergeConfirmDetail: %d %d'),
          [Target, Del.Count + 1]) + #13#10#13#10 +
        TrText('Do you want to continue?');
      if FastFileMessageDlg(MsgText, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
        Exit;
      ModalResult := mrOk;
    finally
      Del.Free;
    end;
    Exit;
  end;

  if not ResolveLineBreaks then Exit;

  case cbOperation.ItemIndex of
    0: OpText := TrText('Delete Line');
    1: OpText := TrText('Duplicate Line');
    2: OpText := TrText('Edit Line');
    3: OpText := TrText('Insert line before');
    4: OpText := TrText('Insert line after');
  else
    OpText := TrText('Operation');
  end;
  Extra := '';
  MsgText := TrText('Confirm the operation?') + #13#10#13#10 +
             OpText + #13#10 +
             TrText('Line: ') + Trim(edtLineNumber.Text) + Extra + #13#10#13#10 +
             TrText('Do you want to continue?');
  if FastFileMessageDlg(MsgText, mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  ModalResult := mrOk;
end;

procedure TfrmLineEditor.btnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TfrmLineEditor.FormResize(Sender: TObject);
begin
  if not Assigned(mmContent) or not Assigned(pnlMerge) then
    Exit;
  LayoutMergePanel(pnlMerge.Visible, False);
end;

procedure TfrmLineEditor.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Mods: TShiftState;
  InCombo, InEdit: Boolean;
  K: Word;

  procedure Handled(ACtrlChar: Boolean = False);
  begin
    Key := 0;
    FSuppressCtrlChar := ACtrlChar;
  end;

begin
  K := Key;
  Mods := Shift * [ssCtrl, ssShift, ssAlt];
  InCombo := ActiveControl = cbOperation;
  InEdit := (ActiveControl is TCustomEdit) or InCombo;

  if (Key = VK_RETURN) and (Mods = [ssCtrl]) then
  begin
    Handled(True);
    if btnConfirm.Enabled then
      btnConfirm.Click;
    Exit;
  end;
  if (Key = VK_DELETE) and (Mods = [ssCtrl, ssShift]) then
  begin
    Handled;
    if btnClear.Enabled then
      btnClearClick(btnClear);
    Exit;
  end;
  if (Key = Ord('A')) and (Mods = [ssCtrl, ssShift]) then
  begin
    Handled(True);
    if btnAskAI.Enabled then
      btnAskAIClick(btnAskAI);
    Exit;
  end;
  if (Key = Ord('D')) and (Mods = [ssCtrl, ssShift]) then
  begin
    Handled(True);
    if Assigned(FbtnAnon) and FbtnAnon.Enabled then
      AnonymizeContent;
    Exit;
  end;
  if (Key = Ord('E')) and (Mods = [ssCtrl, ssShift]) then
  begin
    Handled(True);
    if Assigned(FbtnExtract) and FbtnExtract.Enabled then
      ExtractContent;
    Exit;
  end;
  { Ctrl+Z / Ctrl+Y usam a pilha própria do memo; nos campos Procurar/Substituir fica o padrão. }
  if ((ActiveControl = mmContent) or not InEdit) and
     (((K = Ord('Z')) and (Mods = [ssCtrl])) or
      ((K = Ord('Y')) and (Mods = [ssCtrl])) or
      ((K = Ord('Z')) and (Mods = [ssCtrl, ssShift]))) then
  begin
    Handled(True);
    if (K = Ord('Z')) and (Mods = [ssCtrl]) then DoUndo else DoRedo;
    Exit;
  end;
  { Fora dos campos de texto, Ctrl+A/C/V agem sobre o memo. }
  if (Mods = [ssCtrl]) and not InEdit and
     ((Key = Ord('A')) or (Key = Ord('C')) or (Key = Ord('V'))) then
  begin
    Handled(True);
    case K of
      Ord('A'): MemoSelectAll;
      Ord('C'): MemoCopy;
    else
      MemoPaste;
      UpdateMemoToolButtons;
    end;
    Exit;
  end;
  if ((Key = VK_UP) or (Key = VK_DOWN)) and (Mods = [ssAlt]) and not InCombo and
     Assigned(FbtnPrevLine) and FbtnPrevLine.Visible then
  begin
    Handled;
    if (K = VK_UP) and FbtnPrevLine.Enabled then
      btnPrevLineClick(FbtnPrevLine)
    else if (K = VK_DOWN) and FbtnNextLine.Enabled then
      btnNextLineClick(FbtnNextLine);
    Exit;
  end;
  if (Key = VK_F4) and Assigned(FedtRepl) and not InCombo and
     ((Mods = []) or (Mods = [ssShift])) then
  begin
    Handled;
    if ssShift in Mods then ReplaceAll else ReplaceCurrent;
    Exit;
  end;

  if Assigned(FedtFind) then
  begin
    if ((Key = Ord('F')) and (ssCtrl in Shift)) then
    begin
      Handled(True);
      FocusFind;
      Exit;
    end;
    if ((Key = Ord('H')) and (ssCtrl in Shift)) then
    begin
      Handled(True);
      FocusReplace;
      Exit;
    end;
    if Key = VK_F3 then
    begin
      Key := 0;
      if ssShift in Shift then FindStep(-1) else FindStep(1);
      Exit;
    end;
    if (Key = VK_ESCAPE) and (ActiveControl = FedtFind) and (FedtFind.Text <> '') then
    begin
      Key := 0;
      FedtFind.Text := '';
      Exit;
    end;
  end;
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

end.
