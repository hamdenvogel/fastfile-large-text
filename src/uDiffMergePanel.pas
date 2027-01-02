unit uDiffMergePanel;

{ Aba "Diff entre dois arquivos" no estilo do WinMerge: arquivos no alto de cada lado, barra de
  comandos, os dois paineis (uDiffMergeView) e a linha de estado. O motor e' uHugeDiff.
  Copiar linhas so' marca; Salvar grava. Comparar, gravar, procurar e exportar rodam em thread. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Dialogs,
  sSpeedButton, uHugeDiff, uDiffMergeView, uDiffRules, uKeyDiff, uDiffLegend, uKeyDiffPanel, uPatchApply, uDiffExport,
  uDiffWatch;

type
  { AStage: 0 soltar o arquivo, 1 reabrir, 2 so' redesenhar (como em uCompareMergeUI). }
  TDiffFileEvent = procedure(const APath: string; AStage: Integer) of object;
  TDiffListEvent = procedure(AList: TStrings) of object;
  { Aviso de espera na frente da tela. AShow com ATitle: abrir; sem ATitle: atualizar;
    AShow = False: fechar. ACancel: o usuario pediu para cancelar. }
  TDiffWaitEvent = procedure(AShow: Boolean; const ATitle, ADetail: string; APercent: Integer;
    var ACancel: Boolean) of object;

  TDiffJob = class(TThread)
  private
    FWork: TProc<TDiffJob>;
  protected
    procedure Execute; override;
  public
    Cancel: Boolean;
    Error: Exception;
    Done, Total: Int64;
    constructor Create(const AWork: TProc<TDiffJob>);
    destructor Destroy; override;
  end;

  { Texto com fundo proprio. O skin do programa troca as cores de TLabel e TPanel; estas ficam. }
  TDiffTag = class(TGraphicControl)
  private
    procedure CMTextChanged(var Msg: TMessage); message CM_TEXTCHANGED;
  protected
    procedure Paint; override;
  public
    Wrap: Boolean;            { varias linhas a' esquerda; senao, uma so' no centro }
    property Caption;
    property Color;
    property Font;
  end;

  { O skin escolhe os paineis pelo nome da classe. }
  TDiffNotice = class(TPanel);

  THdSides = set of THdSide;

  TDiffJobKind = (djNone, djSave, djSaveCopy, djFind, djExport, djRule, djPatch, djBase, djKeyExport, djUndoSave, djRedoSave,
    djLines, djSesSave, djSesOpen, djCopy);

  TDiffMergePanel = class(TPanel)
  private
    FModel: THugeDiff;
    FView: TDiffMergeView;
    FEdit: array[THdSide] of TEdit;
    FBrowse, FVers: array[THdSide] of TButton;
    FInfo: array[THdSide] of TLabel;
    FMod: array[THdSide] of TDiffTag;   { [Modificado]: ha' alteracoes por salvar neste lado }
    FHover: string;            { o que faz o botao sob o mouse: na linha de estado }
    FPosLen: Integer;          { tamanho do maior texto do botao '2 / 15' }
    FCompact: Boolean;         { janela estreita: alguns botoes so' com o simbolo }
    FBtns: array of TsSpeedButton;
    FStatus: TLabel;
    FBar: TProgressBar;
    FCancel: TButton;
    FLog: TLabel;
    FLogPop: TPopupMenu;
    FOpTick: UInt64;           { inicio da operacao em andamento, para o log }
    FOpFiles: string;
    FCompareLog: Boolean;      { comparacao por linhas ainda sem linha no log }
    FUndoSaves: Boolean;
    FAskUndo: Boolean;
    FKeepBig: Integer;         { 0 perguntar, 1 guardar, 2 nao guardar }
    FAskKeepBytes: Int64;
    FUndoSide: THdSide;
    FTimer: TTimer;
    FPop, FCtx: TPopupMenu;
    FOpen: TOpenDialog;
    FJob: TDiffJob;
    FJobKind: TDiffJobKind;
    FJobTick: Cardinal;
    FJobShown, FJobFocus: Boolean;
    FWaitAfterMs: Cardinal;
    FJobSaved: array[THdSide] of THdSaveResult;
    FReleased: array[THdSide] of Boolean;
    FNote: string;
    FLastState: THdState;
    FJumpFirst: Boolean;
    FGoFirst: Boolean;         { opcao: ao comparar, ir para a primeira diferenca }
    FFindText: string;
    FFindDown: Boolean;
    FFound: Int64;
    FFindSide: THdSide;
    FBackup: Boolean;
    FDiscardOk, FAutoDone: Boolean;
    FOpt: THdOptions;
    FVersPaths: TStringList;
    FVersSide: THdSide;
    FOnFile: TDiffFileEvent;
    FOnSaved: TGetStrProc;
    FOnWait: TDiffWaitEvent;
    FOnHistoryFiles: TDiffListEvent;
    FOnAskAi: TGetStrProc;
    FLegend: TDiffLegend;
    FShowLegend: Boolean;
    FKey: TKeyDiff;
    FKeyOpt: TKeyOptions;
    FKeyPanel: TKeyDiffPanel;
    { FKeyMode: a tela mostra o resultado por chave. FKeyBusy: comparando por chave. }
    FKeyMode, FKeyBusy: Boolean;
    FGotoSide: THdSide;
    FGotoLine: Int64;         { linha para mostrar quando a comparacao terminar }
    FRule: THdMergeRule;
    FRuleTake: THdTake;
    FRuleRows: Int64;
    FPatch: TPatchResult;
    FBaseDone: Integer;
    FExpOpt: TDxOptions;
    FExpLines: Int64;
    FCopyText: string;
    FCopyLines: Integer;
    FCopyCut: Boolean;
    FOnCopied: TProc<string>;
    FCopyMaxChars: Integer;
    FEditRow: TDvRow;
    FEditSide: THdSide;
    FReviewSave: Boolean;      { opcao: revisar antes de salvar }
    { Decisoes e marcas para devolver quando a comparacao dos mesmos arquivos terminar. }
    FCarry: THdDecisions;
    FCarryPending: Boolean;
    FPlaceBack: Boolean;       { depois desta comparacao, voltar aonde o cursor estava ao gravar }
    FSession: THdSession;
    FSessionVer: Integer;      { versao do modelo que esta' guardada em uma sessao }
    FJobVer: Integer;
    FWatch: IDiffWatchState;
    FWatchPath: array[THdSide] of string;
    FWatchSize, FWatchTime: array[THdSide] of Int64;
    FDisk: TPanel;             { 'mudou no disco depois da comparacao' }
    FDiskText: TDiffTag;
    FDiskAgain, FDiskSkip: TButton;
    FDiskIgnore: Boolean;
    procedure GutterClick(ABlock: Integer; AAction: TDvGutter);
    procedure GutterHover(ABlock: Integer; AAction: TDvGutter);
    procedure GoDiff(ADir: Integer);
    procedure MarkSeen(AFirst, ALast: Integer; AOn, AKeepTop: Boolean);
    procedure ToggleSeen;
    procedure ApplyCarry(AFailed: Boolean);
    procedure SaveSessionAs;
    procedure OpenSessionAs;
    procedure SessionLoaded;
    procedure WatchTick;
    procedure ShowDisk(const AText: string);
    procedure DiskAgain(Sender: TObject);
    procedure DiskSkip(Sender: TObject);
    procedure LineEdited(const AText: string; AChanged: Boolean; AMove: Integer);
    procedure BeginLineEdit(AQuiet: Boolean);
    procedure LegendPick(AKind: THdKind);
    procedure UpdateLegend;
    procedure ShowTools(ABtn: TControl);
    procedure BtnEnter(Sender: TObject);
    procedure BtnLeave(Sender: TObject);
    function BarText(ATag: Integer; ACompact: Boolean): string;
    function PositionText(AWidest: Boolean): string;
    procedure UpdatePosition;
    procedure UpdateModified;
    procedure KeyCompare;
    procedure KeyTick;
    procedure SetKeyMode(AOn: Boolean);
    procedure KeyBack(Sender: TObject);
    procedure KeyGoto(ASide: THdSide; const ALine: Int64);
    procedure KeyExport(Sender: TObject);
    procedure EditRules;
    procedure MergeByRule;
    function PreviewRule(const ARule: THdMergeRule): string;
    procedure PatchLeft;
    procedure MergeBase;
    procedure AskAi;
    procedure ExportLines;
    procedure ClearClick;
    function JobStop(J: TDiffJob): THdStop;
    function JobProgress(J: TDiffJob): THdProgress;
    procedure AddBtn(ATag: Integer; const AText: string);
    procedure BtnClick(Sender: TObject);
    procedure Command(ACmd: Integer);
    procedure BrowseClick(Sender: TObject);
    procedure VersionsClick(Sender: TObject);
    procedure VersionPick(Sender: TObject);
    procedure MenuPick(Sender: TObject);
    procedure EditEnter(Sender: TObject);
    procedure ViewKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ViewChange(Sender: TObject);
    procedure ViewDrop(ASide: THdSide; const APath: string);
    procedure CtxPopup(Sender: TObject);
    procedure TimerTick(Sender: TObject);
    function AddItem(AMenu: TPopupMenu; const ACaption: string; ACmd: Integer;
      AEnabled: Boolean = True; AChecked: Boolean = False): TMenuItem;
    procedure DropMenu(AMenu: TPopupMenu; ABtn: TControl);
    procedure ShowOptions(ABtn: TControl);
    procedure Take(ATake: THdTake; ANext, AExactRows: Boolean);
    procedure EditCurrentLine(Sender: TObject);
    procedure CancelClick(Sender: TObject);
    procedure LogClick(Sender: TObject);
    procedure LogOp(const AName, AResult: string; const ABytes: Int64; const ADetail: string = '');
    procedure LogBegin(const AFiles: string);
    function JobTitle(AKind: TDiffJobKind): string;
    procedure LogJob(AKind: TDiffJobKind; J: TDiffJob; const AName: string);
    procedure LogCompare;
    procedure ViewLog;
    procedure OpenLogFolder;
    procedure SaveBack(AUndo: Boolean);
    function BeforeSwap(J: TDiffJob; AWhich: THdSides): TProc;
    function KeepForUndo(S: THdSide; ABackup: Boolean): Boolean;
    procedure StartJob(AKind: TDiffJobKind; const AWork: TProc<TDiffJob>);
    procedure FinishJob;
    procedure JobWait;
    procedure JobWaitEnd;
    procedure SaveSides(ALeft, ARight: Boolean);
    procedure SaveCopy;
    procedure ExportReport;
    procedure AskFind;
    procedure FindNext(ADown: Boolean);
    procedure AskGoto;
    procedure CopyText;
    procedure ReadCopy(J: TDiffJob; S: THdSide; const ARuns: TArray<THdPoint>; ATotal: Integer; AEol: Boolean);
    procedure SetFilter;
    procedure UpdateButtons;
    procedure UpdateStatus;
    procedure UpdateInfo;
    procedure ShowError(E: Exception);
    procedure NotifyMain(S: THdSide);
    class function PrefsPath: string; static;
    procedure LoadPrefs;
    procedure SavePrefs;
    function Running: Boolean;
    { Os campos mostram os arquivos comparados: so' assim da' para copiar e salvar. }
    function PathsMatch: Boolean;
    procedure EditChange(Sender: TObject);
  protected
    procedure Resize; override;
  public
    class var
      { Arquivo das preferencias; vazio = DiffMerge.ini ao lado do programa. Cada teste usa o seu. }
      PrefsFile: string;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyLanguage;
    procedure DoLayout;
    { Preenche os lados: arquivo aberto e, a' direita, a ultima versao comparada com ele. }
    procedure SetFiles(const ALeft, ARight: string);
    procedure Compare;
    { Sem janelas de opcoes: as mesmas acoes do menu Ferramentas. }
    procedure StartKeyCompare(const AOpt: TKeyOptions);
    procedure StartRule(const ARule: THdMergeRule; ATake: THdTake);
    procedure StartPatch(const APatch, AOut: string);
    procedure StartBase(const ABase: string);
    { So' as linhas diferentes. Com AOpt.Split, um arquivo por lado (DxSplitPath). }
    procedure StartExportLines(const AOpt: TDxOptions; const AOut: string);
    { Como a tela acabada de abrir: sem arquivos, resultados nem regras. As preferencias ficam. }
    procedure ClearAll;
    procedure SetRules(const ARules: TDiffRules);
    { O resumo das diferencas que vai para a IA. }
    function AiText(AAnonymous: Boolean): string;
    { Os itens do menu Opcoes, com o estado de agora. }
    procedure FillOptions;
    { Os menus ao lado dos botoes de navegar e de copiar. }
    procedure FillNavMenu;
    procedure FillCopyMenu;
    { A marca [Modificado] de um lado. '' = nada por salvar. }
    function ModifiedText(S: THdSide): string;
    property Legend: TDiffLegend read FLegend;
    property KeyPanel: TKeyDiffPanel read FKeyPanel;
    property KeyDiff: TKeyDiff read FKey;
    property KeyMode: Boolean read FKeyMode;
    property KeyBusy: Boolean read FKeyBusy;
    property OnAskAi: TGetStrProc read FOnAskAi write FOnAskAi;
    procedure StopAll;
    { Cancela o que estiver em andamento. False: nada estava. }
    function CancelWork: Boolean;
    property UndoSaves: Boolean read FUndoSaves write FUndoSaves;
    { Confirmacao ao desfazer/refazer uma gravacao. }
    property AskUndo: Boolean read FAskUndo write FAskUndo;
    { Versao anterior grande: 0 perguntar, 1 guardar, 2 nao guardar; a partir de AskKeepBytes. }
    property KeepBig: Integer read FKeepBig write FKeepBig;
    property AskKeepBytes: Int64 read FAskKeepBytes write FAskKeepBytes;
    property CancelButton: TButton read FCancel;
    property LogLink: TLabel read FLog;
    function HasPending: Boolean;
    { True: nada pendente, ou o usuario aceitou descartar. AKeepSeen: as marcas de revisado
      continuam depois. }
    function ConfirmDiscard(AKeepSeen: Boolean = False): Boolean;
    { Guarda em disco a comparacao e as decisoes, e continua de onde parou. }
    procedure StartSaveSession(const APath: string);
    procedure StartOpenSession(const APath: string);
    { O aviso de arquivo mudado no disco; '' = nenhum. }
    function DiskText: string;
    property ReviewSave: Boolean read FReviewSave write FReviewSave;
    property DiskPanel: TPanel read FDisk;
    { Primeira vez que a aba aparece: compara sozinho se os arquivos forem pequenos. }
    procedure AutoStart;
    function ScrollAt(const APt: TPoint; ADelta: Integer): Boolean;
    function PathEdit(S: THdSide): TEdit;
    property View: TDiffMergeView read FView;
    property Model: THugeDiff read FModel;
    property OnFile: TDiffFileEvent read FOnFile write FOnFile;
    property OnSaved: TGetStrProc read FOnSaved write FOnSaved;
    property Backup: Boolean read FBackup write FBackup;
    { Testes: recebe o texto no lugar da area de transferencia. }
    property OnCopied: TProc<string> read FOnCopied write FOnCopied;
    property CopyMaxChars: Integer read FCopyMaxChars write FCopyMaxChars;
    property WaitAfterMs: Cardinal read FWaitAfterMs write FWaitAfterMs;
    property FindText: string read FFindText write FFindText;
    property OnWait: TDiffWaitEvent read FOnWait write FOnWait;
    property OnHistoryFiles: TDiffListEvent read FOnHistoryFiles write FOnHistoryFiles;
  end;

implementation

uses uAsyncWork, uFileFormatConvert, uAppLog, uAppErrors, uCloudUi,
  Winapi.ShellAPI, System.Math, System.IniFiles, System.RegularExpressions, uI18n, UnConsts, uBidiLayout,
  uFastFileMsgDlg, uFastMergeDlgs, uFastMergeLog, uSaveUndo, uAnonymize, uDiffVersions, uFastFilePaths, uTextEncoding, uUserPrefs, UnUtils, uPathEdit;

const
  cmCompare = 1;
  cmFirst = 2;
  cmPrev = 3;
  cmNext = 4;
  cmLast = 5;
  cmToLeft = 6;
  cmToRight = 7;
  cmToLeftNext = 8;
  cmToRightNext = 9;
  cmAllLeft = 10;
  cmAllRight = 11;
  cmUndo = 12;
  cmRedo = 13;
  cmSaveLeft = 14;
  cmSaveRight = 15;
  cmFind = 16;
  cmGoto = 17;
  cmOptions = 18;
  cmOnlyDiffs = 19;
  cmReport = 20;
  cmSwap = 21;
  cmSaveCopy = 22;
  cmEdit = 23;
  cmLinesLeft = 24;
  cmLinesRight = 25;
  cmCopyText = 26;
  cmSelectAll = 27;
  cmWhite0 = 30;
  cmCase = 33;
  cmEol = 34;
  cmBlank = 35;
  cmNumbers = 36;
  cmFilter = 37;
  cmBackup = 38;
  cmClearPairs = 39;
  cmTools = 40;
  cmKeyCompare = 41;
  cmRules = 42;
  cmRuleMerge = 43;
  cmPatch = 44;
  cmBase = 45;
  cmAi = 46;
  cmLegend = 47;
  cmGotoMoved = 48;
  cmLogView = 49;
  cmLogFile = 50;
  cmLogFolder = 51;
  cmLogClear = 52;
  cmUndoSaves = 53;
  cmAskAgain = 54;
  cmClear = 55;
  cmExportLines = 56;
  cmDeselect = 57;
  cmGoFirst = 58;
  cmNavMenu = 59;
  cmCopyMenu = 60;
  cmReview = 61;
  cmSeen = 62;
  cmHideSeen = 63;
  cmClearSeen = 64;
  cmSesSave = 65;
  cmSesOpen = 66;

  cAutoCompareBytes = Int64(256) * 1024 * 1024;
  cContextLines = 3;
  cWaitAfterMs = 400;       { trabalhos curtos nao piscam o aviso de espera }
  cAskKeepBytes = Int64(1) shl 30;
  cMaxCopyLines = 100000;
  cMaxCopyChars = 50 * 1024 * 1024;
  cCopyWaitMs = 60;
  cMaxEditChars = 30000;
  cSessionExt = '.ffmerge';
  cModifiedBack = TColor($00005AB4);   { com letra branca, legivel em qualquer tema }

function Num(const V: Int64): string;
begin
  Result := FormatFloat('#,##0', V);
end;

function FileSizeOnDisk(const APath: string): Int64;
var
  A: TWin32FileAttributeData;
begin
  Result := -1;
  if (APath <> '') and GetFileAttributesEx(PChar(APath), GetFileExInfoStandard, @A) and
     (A.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY = 0) then
    Result := (Int64(A.nFileSizeHigh) shl 32) or A.nFileSizeLow;
end;

function FileTimeInt(const A: TFileTime): Int64;
begin
  Result := (Int64(A.dwHighDateTime) shl 32) or A.dwLowDateTime;
end;

function SizeText(const V: Int64): string;
begin
  if V >= Int64(1) shl 30 then Result := FormatFloat('#,##0.00', V / (1 shl 30)) + ' GB'
  else if V >= 1 shl 20 then Result := FormatFloat('#,##0.0', V / (1 shl 20)) + ' MB'
  else Result := FormatFloat('#,##0.0', V / 1024) + ' KB';
  { No meio de uma frase da direita para a esquerda, o numero fica antes da unidade. }
  if IsRtlLanguage(GetCurrentLanguage) then Result := #$202A + Result + #$202C;
end;

{ TDiffJob }

constructor TDiffJob.Create(const AWork: TProc<TDiffJob>);
begin
  FWork := AWork;
  inherited Create(False);
end;

destructor TDiffJob.Destroy;
begin
  inherited;
  Error.Free;
end;

procedure TDiffJob.Execute;
begin
  try
    FWork(Self);
  except
    Error := Exception(AcquireExceptionObject);
  end;
end;

{ TDiffTag }

procedure TDiffTag.CMTextChanged(var Msg: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TDiffTag.Paint;
var
  R: TRect;
begin
  R := ClientRect;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(R);
  Canvas.Font := Font;
  Canvas.Brush.Style := bsClear;
  if Wrap then DrawText(Canvas.Handle, PChar(Caption), -1, R, DT_WORDBREAK or DT_NOPREFIX)
  else DrawText(Canvas.Handle, PChar(Caption), -1, R, DT_CENTER or DT_VCENTER or DT_SINGLELINE or
    DT_NOPREFIX or DT_END_ELLIPSIS);
end;

{ TDiffMergePanel }

constructor TDiffMergePanel.Create(AOwner: TComponent);
var
  S: THdSide;
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';
  ShowCaption := False;
  { Pinta o proprio fundo: transparente, os vaos entre os botoes ficavam com restos da aba anterior. }
  ParentBackground := False;
  ParentColor := False;
  Color := clBtnFace;
  { Esquerda e direita sao lados fisicos: nada aqui e' espelhado em arabe/hebraico. }
  BidiKeepLayout(Self);
  FModel := THugeDiff.Create;
  FVersPaths := TStringList.Create;
  FOpt := THdOptions.Default;
  FAskKeepBytes := cAskKeepBytes;
  FCopyMaxChars := cMaxCopyChars;
  LoadPrefs;
  { O que uma sessao que terminou mal deixou no disco. }
  KeptCleanup;
  for S := hdLeft to hdRight do
  begin
    FEdit[S] := uPathEdit.TEdit.Create(Self);
    FEdit[S].Parent := Self;
    FEdit[S].Tag := Ord(S);
    uPathEdit.TEdit(FEdit[S]).OnEnterKey := EditEnter;
    FEdit[S].OnChange := EditChange;
    FVers[S] := TButton.Create(Self);
    FVers[S].Parent := Self;
    FVers[S].Tag := Ord(S);
    FVers[S].Caption := #$25BC;
    FVers[S].ShowHint := True;
    FVers[S].OnClick := VersionsClick;
    FBrowse[S] := TButton.Create(Self);
    FBrowse[S].Parent := Self;
    FBrowse[S].Tag := Ord(S);
    FBrowse[S].OnClick := BrowseClick;
    FInfo[S] := TLabel.Create(Self);
    FInfo[S].Parent := Self;
    FInfo[S].AutoSize := False;
    FInfo[S].Transparent := True;
    FMod[S] := TDiffTag.Create(Self);
    FMod[S].Parent := Self;
    FMod[S].Visible := False;
    FMod[S].Color := cModifiedBack;
    FMod[S].Font.Color := clWhite;
    FMod[S].Font.Style := [fsBold];
    FMod[S].ShowHint := True;
  end;
  AddBtn(cmCompare, '');
  AddBtn(cmClear, '');
  { Primeira, ultima, copiar tudo e copiar e avancar ficam nos dois menus. }
  AddBtn(cmPrev, '');
  AddBtn(cmNavMenu, '');
  AddBtn(cmNext, '');
  AddBtn(cmToLeft, '');
  AddBtn(cmToRight, '');
  AddBtn(cmCopyMenu, '');
  AddBtn(cmUndo, '');
  AddBtn(cmRedo, '');
  AddBtn(cmSaveLeft, '');
  AddBtn(cmSaveRight, '');
  AddBtn(cmFind, '');
  AddBtn(cmGoto, '');
  AddBtn(cmOnlyDiffs, '');
  AddBtn(cmSwap, '');
  AddBtn(cmReport, '');
  AddBtn(cmTools, '');
  AddBtn(cmOptions, '');
  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.AutoSize := False;
  FStatus.EllipsisPosition := epEndEllipsis;
  FStatus.Transparent := True;
  FWaitAfterMs := cWaitAfterMs;
  FBar := TProgressBar.Create(Self);
  FBar.Parent := Self;
  FBar.Max := 1000;
  FBar.Visible := False;
  FCancel := TButton.Create(Self);
  FCancel.Parent := Self;
  FCancel.Visible := False;
  FCancel.ShowHint := True;
  FCancel.OnClick := CancelClick;
  FLog := TLabel.Create(Self);
  FLog.Parent := Self;
  FLog.AutoSize := False;
  FLog.Alignment := taRightJustify;
  FLog.Transparent := True;
  FLog.Cursor := crHandPoint;
  FLog.ShowHint := True;
  FLog.Font.Color := clGrayText;
  FLog.OnClick := LogClick;
  FView := TDiffMergeView.Create(Self);
  FView.Parent := Self;
  FView.Model := FModel;
  FView.OnChange := ViewChange;
  FView.OnEditLine := EditCurrentLine;
  FView.OnCommandKey := ViewKey;
  FView.OnDropFile := ViewDrop;
  FView.OnGutter := GutterClick;
  FView.OnGutterHover := GutterHover;
  FPop := TPopupMenu.Create(Self);
  FCtx := TPopupMenu.Create(Self);
  FCtx.OnPopup := CtxPopup;
  AddItem(FCtx, '-', 0);
  FLogPop := TPopupMenu.Create(Self);
  FView.PopupMenu := FCtx;
  FLegend := TDiffLegend.Create(Self);
  FLegend.Parent := Self;
  FLegend.Font.Assign(FBtns[0].Font);
  FLegend.OnPick := LegendPick;
  FKeyPanel := TKeyDiffPanel.Create(Self);
  FKeyPanel.Parent := Self;
  FKeyPanel.Visible := False;
  FKeyPanel.OnBack := KeyBack;
  FKeyPanel.OnGoto := KeyGoto;
  FKeyPanel.OnExport := KeyExport;
  FKey := TKeyDiff.Create;
  FKeyOpt.Rules := TDiffRules.Default;
  FKeyOpt.Rules.Header := True;
  FRule.Kinds := [hkChanged, hkOnlyLeft, hkOnlyRight, hkMoved];
  FRuleTake := htLeft;
  FExpOpt := TDxOptions.Default;
  FDisk := TDiffNotice.Create(Self);
  FDisk.Parent := Self;
  FDisk.Visible := False;
  FDisk.BevelOuter := bvNone;
  FDisk.ShowCaption := False;
  FDisk.ParentBackground := False;
  FDisk.Color := $00B4F0FF;
  FDisk.Font.Assign(FBtns[0].Font);
  FDisk.Font.Color := clBlack;
  FDiskText := TDiffTag.Create(Self);
  FDiskText.Parent := FDisk;
  FDiskText.Wrap := True;
  FDiskText.Color := FDisk.Color;
  FDiskText.Font.Assign(FDisk.Font);
  FDiskAgain := TButton.Create(Self);
  FDiskAgain.Parent := FDisk;
  FDiskAgain.OnClick := DiskAgain;
  FDiskSkip := TButton.Create(Self);
  FDiskSkip.Parent := FDisk;
  FDiskSkip.OnClick := DiskSkip;
  FSessionVer := -1;
  FWatch := StartDiffWatch;
  FOpen := TOpenDialog.Create(Self);
  FOpen.Options := FOpen.Options + [ofFileMustExist, ofHideReadOnly];
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 150;
  FTimer.OnTimer := TimerTick;
end;

destructor TDiffMergePanel.Destroy;
begin
  FTimer.Enabled := False;
  FOnSaved := nil;
  StopAll;
  FWatch.Quit;
  FWatch := nil;
  FView.Model := nil;
  FKey.Free;
  FModel.Free;
  FVersPaths.Free;
  inherited;
end;

function TDiffMergePanel.PathEdit(S: THdSide): Vcl.StdCtrls.TEdit;
begin
  Result := FEdit[S];
end;

procedure TDiffMergePanel.StopAll;
var
  S: THdSide;
begin
  FKey.Stop;
  FKey.WaitDone;
  FKeyBusy := False;
  FModel.Stop;
  FModel.WaitDone;
  if not Assigned(FJob) then Exit;
  { Cancelada antes da troca, a gravacao deixa o original; depois dela, ja' terminou. }
  FJob.Cancel := True;
  FJob.WaitFor;
  FreeAndNil(FJob);
  FView.Busy := False;
  JobWaitEnd;
  if FJobKind in [djSave, djUndoSave, djRedoSave] then
    for S := hdLeft to hdRight do NotifyMain(S);
  FJobKind := djNone;
  FreeAndNil(FSession);
  FModel.ClearSkips;
end;

function TDiffMergePanel.CancelWork: Boolean;
begin
  Result := True;
  if FKeyBusy then FKey.Stop
  else if Assigned(FJob) then FJob.Cancel := True
  else if Running then FModel.Stop
  else Result := False;
end;

procedure TDiffMergePanel.CancelClick(Sender: TObject);
begin
  CancelWork;
end;

function TDiffMergePanel.PathsMatch: Boolean;
begin
  Result := SameText(Trim(FEdit[hdLeft].Text), FModel.Info(hdLeft).Path) and
    SameText(Trim(FEdit[hdRight].Text), FModel.Info(hdRight).Path);
end;

procedure TDiffMergePanel.EditChange(Sender: TObject);
begin
  if Assigned(FView) then UpdateButtons;
end;

function TDiffMergePanel.Running: Boolean;
begin
  Result := FModel.State = hsRunning;
end;

procedure TDiffMergePanel.AddBtn(ATag: Integer; const AText: string);
var
  B: TsSpeedButton;
begin
  B := TsSpeedButton.Create(Self);
  B.Parent := Self;
  B.Tag := ATag;
  B.Caption := AText;
  B.Flat := True;
  B.ShowCaption := True;
  B.ShowHint := True;
  B.ParentShowHint := False;
  B.ParentFont := False;
  if Screen.Fonts.IndexOf(FONT_SEGOE_UI) >= 0 then
    B.Font.Name := FONT_SEGOE_UI
  else
    B.Font.Name := FONT_TAHOMA;
  B.Font.Size := 9;
  B.OnClick := BtnClick;
  B.OnMouseEnter := BtnEnter;
  B.OnMouseLeave := BtnLeave;
  try
    B.SkinData.SkinSection := 'TOOLBUTTON';
  except
    on E: Exception do TAppLog.Silent('uDiffMergePanel.AddBtn', E);
  end;
  SetLength(FBtns, Length(FBtns) + 1);
  FBtns[High(FBtns)] := B;
end;

{ Vale tambem com as dicas do programa desligadas. }
procedure TDiffMergePanel.BtnEnter(Sender: TObject);
begin
  FHover := TControl(Sender).Hint;
  UpdateStatus;
end;

procedure TDiffMergePanel.BtnLeave(Sender: TObject);
begin
  FHover := '';
  UpdateStatus;
end;

{ Textos dos botoes com simbolo. ACompact: so' o simbolo, nos menos usados. }
function TDiffMergePanel.BarText(ATag: Integer; ACompact: Boolean): string;

  function Sign(const ASign, AKey: string): string;
  begin
    if ACompact then Result := ASign else Result := ASign + ' ' + TrText(AKey);
  end;

begin
  Result := '';
  case ATag of
    cmPrev: Result := #$25B2' ' + TrText('FMx.Prev');
    cmNext: Result := #$25BC' ' + TrText('FMx.Next');
    cmNavMenu: Result := PositionText(False);
    cmToLeft: Result := #$25C4' ' + TrText('DiffX.ToLeft');
    cmToRight: Result := TrText('DiffX.ToRight') + ' '#$25BA;
    cmCopyMenu: Result := TrText('FMx.CopyMore') + ' '#$25BE;
    cmUndo: Result := Sign(#$21B6, 'Undo');
    cmRedo: Result := Sign(#$21B7, 'Redo');
    cmSwap: Result := Sign(#$21C4, 'DiffX.Swap');
  end;
end;

{ '2 / 15': a diferenca atual e o total. AWidest: o texto mais largo com este total. }
function TDiffMergePanel.PositionText(AWidest: Boolean): string;
var
  T: string;
begin
  if AWidest then T := Num(FModel.Count)
  else if FView.CurBlock >= 0 then T := Num(FView.CurBlock + 1)
  else T := #$2013;
  Result := T + ' / ' + Num(FModel.Count) + ' '#$25BE;
end;

procedure TDiffMergePanel.UpdatePosition;
var
  B: TsSpeedButton;
  T: string;
  Grew: Boolean;
begin
  for B in FBtns do
    if B.Tag = cmNavMenu then
    begin
      T := PositionText(False);
      if B.Caption = T then Exit;
      { A largura so' muda com o numero de algarismos: a barra nao fica mexendo. }
      Grew := Length(PositionText(True)) <> FPosLen;
      FPosLen := Length(PositionText(True));
      B.Caption := T;
      if Grew then DoLayout;
      Exit;
    end;
end;

function TDiffMergePanel.ModifiedText(S: THdSide): string;
begin
  Result := '';
  if FMod[S].Visible then Result := FMod[S].Caption;
end;

{ Durante uma gravacao fica como estava: o modelo e' da thread. }
procedure TDiffMergePanel.UpdateModified;
var
  S: THdSide;
  N: Integer;
  T: string;
  Moved: Boolean;
begin
  if Assigned(FJob) then Exit;
  Moved := False;
  for S := hdLeft to hdRight do
  begin
    N := 0;
    if not Running then N := FModel.PendingCount(S);
    T := '';
    if N > 0 then
    begin
      T := DvUiText('[' + TrText('FMx.Modified') + '] '#$2013' ' + ExtractFileName(FModel.Info(S).Path));
      FMod[S].Hint := FModel.Info(S).Path + #13#10 + Format(TrText('FMx.ModifiedHint: %s'), [Num(N)]);
    end;
    if (T = FMod[S].Caption) and (FMod[S].Visible = (N > 0)) then Continue;
    FMod[S].Caption := T;
    FMod[S].Visible := N > 0;
    Moved := True;
  end;
  if Moved then DoLayout;
end;

procedure TDiffMergePanel.ApplyLanguage;
var
  B: TsSpeedButton;
  S: THdSide;

  procedure Text(const ACaption, AHint: string);
  begin
    if ACaption <> '' then B.Caption := ACaption;
    B.Hint := AHint;
  end;

begin
  for B in FBtns do
    case B.Tag of
      cmCompare:
        if Running or FKeyBusy or Assigned(FJob) then Text(TrText('Hub.Stop'), TrText('Hub.Stop') + ' (Esc)')
        else Text(TrText('DiffX.Compare'), TrText('DiffX.Compare') + ' (F5)');
      cmClear: Text(TrText('FMx.Reset'), TrText('FMx.ResetHint'));
      { A tecla F7/F8 ja' esta' no texto. }
      cmPrev: Text(BarText(cmPrev, False), TrText('Diff.PrevChange') + ' (Alt+'#$2191')');
      cmNext: Text(BarText(cmNext, False), TrText('Diff.NextChange') + ' (Alt+'#$2193')');
      cmNavMenu: Text(PositionText(False), TrText('FMx.NavHint'));
      cmToLeft: Text(BarText(cmToLeft, False), TrText('DiffX.ToLeft') + ' (Alt+'#$2190')');
      cmToRight: Text(BarText(cmToRight, False), TrText('DiffX.ToRight') + ' (Alt+'#$2192')');
      cmCopyMenu: Text(BarText(cmCopyMenu, False), TrText('FMx.CopyMoreHint'));
      cmUndo, cmRedo: B.Caption := BarText(B.Tag, FCompact);
      cmSaveLeft: Text(TrText('DiffX.SaveLeft'), TrText('DiffX.SaveLeft') + ' (Ctrl+S)');
      cmSaveRight: Text(TrText('DiffX.SaveRight'), TrText('DiffX.SaveRight') + ' (Ctrl+S)');
      cmFind: Text(TrText('Search'), TrText('Search') + ' (Ctrl+F, F3)');
      cmGoto: Text(TrText('Ir para linha'), TrText('Ir para linha') + ' (Ctrl+G)');
      cmOnlyDiffs:
        if FView.Context < 0 then Text(TrText('DiffX.ShowDiffs'), TrText('DiffX.ShowDiffs'))
        else Text(TrText('DiffX.ShowAll'), TrText('DiffX.ShowAll'));
      cmSwap: Text(BarText(cmSwap, FCompact), TrText('DiffX.Swap'));
      cmReport: Text(TrText('DiffX.Report'), TrText('DiffX.Report'));
      cmTools: Text(TrText('FMx.Tools') + ' '#$25BE, TrText('FMx.Tools'));
      cmOptions: Text(TrText('Options') + ' '#$25BE, TrText('Options'));
    end;
  for S := hdLeft to hdRight do
  begin
    FBrowse[S].Caption := TrText('Browse...');
    FVers[S].Hint := TrText('DiffX.VersionsHint');
  end;
  FCancel.Caption := TrText('Cancel');
  FCancel.Hint := TrText('Cancel') + ' (Esc)';
  FLog.Caption := TrText('FMx.Log') + ' '#$25BE;
  FLog.Hint := TrText('FMx.LogInfo');
  FEdit[hdLeft].TextHint := TrText('Left file');
  FEdit[hdRight].TextHint := TrText('Right file');
  FLegend.ApplyLanguage;
  FDiskAgain.Caption := TrText('FMx.CompareAgain');
  FDiskSkip.Caption := TrText('FMx.Ignore');
  FKeyPanel.ApplyLanguage;
  UpdateButtons;
  UpdateStatus;
  DoLayout;
  FView.Invalidate;
end;

procedure TDiffMergePanel.Resize;
begin
  inherited;
  if Assigned(FView) then DoLayout;
end;

procedure TDiffMergePanel.DoLayout;
const
  { Ultimo botao de cada grupo; os que vem depois de Salvar quebram um a um. }
  cGroupEnd = [cmClear, cmNext, cmCopyMenu, cmRedo, cmSaveRight, cmFind, cmGoto, cmOnlyDiffs, cmSwap,
    cmReport, cmTools, cmOptions];
  cGap = [cmClear, cmNext, cmCopyMenu, cmRedo, cmSaveRight, cmOnlyDiffs];
var
  Bmp: TBitmap;
  H, Y, X, W, Half, BW, TH, BarY: Integer;
  Rc: TRect;
  S: THdSide;

  function BtnW(B: TsSpeedButton): Integer;
  begin
    Bmp.Canvas.Font.Assign(B.Font);
    if B.Tag = cmNavMenu then Result := Bmp.Canvas.TextWidth(PositionText(True))
    else Result := Bmp.Canvas.TextWidth(B.Caption);
    Result := Max(H, Result + 16);
  end;

  { Os botoes, a partir de Y; um grupo so' se divide se nao couber em uma linha. }
  function Bar(ACompact: Boolean): Integer;
  var
    I, J, GW: Integer;
    First: Boolean;
    B: TsSpeedButton;
  begin
    for B in FBtns do
      if B.Tag in [cmUndo, cmRedo, cmSwap] then B.Caption := BarText(B.Tag, ACompact);
    Result := 1;
    X := 4;
    First := True;
    for I := 0 to High(FBtns) do
    begin
      B := FBtns[I];
      W := BtnW(B);
      GW := W;
      if First then
        for J := I to High(FBtns) - 1 do
        begin
          if FBtns[J].Tag in cGroupEnd then Break;
          Inc(GW, BtnW(FBtns[J + 1]) + 2);
        end;
      if GW > ClientWidth - 8 then GW := W;
      if (X + GW > ClientWidth - 4) and (X > 4) then
      begin
        X := 4;
        Inc(Y, H + 2);
        Inc(Result);
      end;
      B.SetBounds(X, Y, W, H);
      Inc(X, W + 2);
      First := B.Tag in cGroupEnd;
      if B.Tag in cGap then Inc(X, 12);
    end;
  end;

begin
  if (ClientWidth < 100) or not Assigned(FView) then Exit;
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(FBtns[0].Font);
    TH := Bmp.Canvas.TextHeight('Wg');
    H := TH + 10;
    Half := (ClientWidth - 12) div 2;
    { Um arquivo acima de cada painel. }
    for S := hdLeft to hdRight do
    begin
      X := 4 + Ord(S) * (Half + 4);
      BW := Bmp.Canvas.TextWidth(FBrowse[S].Caption) + 20;
      FEdit[S].SetBounds(X, 4, Max(60, Half - BW - H - 6), H);
      FVers[S].SetBounds(X + Half - BW - H - 3, 4, H, H);
      FBrowse[S].SetBounds(X + Half - BW, 4, BW, H);
      W := 0;
      if FMod[S].Visible then
      begin
        Bmp.Canvas.Font.Assign(FMod[S].Font);
        W := Min(Half - 4, Bmp.Canvas.TextWidth(FMod[S].Caption) + 14);
        FMod[S].SetBounds(X, 6 + H, W, TH + 2);
        Inc(W, 6);
        Bmp.Canvas.Font.Assign(FBtns[0].Font);
      end;
      FInfo[S].SetBounds(X + 2 + W, 6 + H, Max(0, Half - 4 - W), TH + 2);
    end;
    Y := H + TH + 10;
    { Em janela estreita, desfazer, refazer e trocar ficam so' com o simbolo. }
    BarY := Y;
    FCompact := Bar(False) > 2;
    if FCompact then
    begin
      Y := BarY;
      Bar(True);
    end;
    Inc(Y, H + 4);
    if FDisk.Visible then
    begin
      Bmp.Canvas.Font.Assign(FDisk.Font);
      BW := Bmp.Canvas.TextWidth(FDiskAgain.Caption) + 20;
      W := Bmp.Canvas.TextWidth(FDiskSkip.Caption) + 20;
      Rc := Rect(0, 0, Bmp.Canvas.TextWidth(FDiskText.Caption) + 4, TH);
      X := ClientWidth - 8 - BW - W - 12;
      { O texto ao lado dos botoes; sem espaco, em cima deles. }
      if Rc.Right <= X - 16 then
      begin
        BarY := 3;
        FDiskText.SetBounds(8, 3 + (H - TH) div 2, Rc.Right, TH + 2);
      end
      else
      begin
        Rc := Rect(0, 0, ClientWidth - 24, 0);
        DrawText(Bmp.Canvas.Handle, PChar(FDiskText.Caption), -1, Rc, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
        FDiskText.SetBounds(8, 4, ClientWidth - 24, Rc.Bottom + 2);
        BarY := Rc.Bottom + 8;
        X := Max(4, X);
      end;
      FDiskAgain.SetBounds(X, BarY, BW, H);
      FDiskSkip.SetBounds(X + BW + 6, BarY, W, H);
      FDisk.SetBounds(4, Y, ClientWidth - 8, BarY + H + 3);
      Inc(Y, FDisk.Height + 3);
      Bmp.Canvas.Font.Assign(FBtns[0].Font);
    end;
    W := Min(260, ClientWidth div 4);
    FBar.SetBounds(6, ClientHeight - TH - 6, W, TH + 2);
    if FBar.Visible then X := W + 14 else X := 6;
    { Cancelar ao lado da barra, enquanto houver algo em andamento. }
    if FCancel.Visible then
    begin
      Bmp.Canvas.Font.Assign(FCancel.Font);
      BW := Bmp.Canvas.TextWidth(FCancel.Caption) + 20;
      FCancel.SetBounds(X - 4, ClientHeight - TH - 9, BW, TH + 8);
      Inc(X, BW + 4);
    end;
    Bmp.Canvas.Font.Assign(FLog.Font);
    BW := Bmp.Canvas.TextWidth(FLog.Caption) + 6;
    FLog.SetBounds(ClientWidth - 8 - BW, ClientHeight - TH - 6, BW, TH + 4);
    FStatus.SetBounds(X, ClientHeight - TH - 6, ClientWidth - 16 - BW - X, TH + 4);
    { Legenda entre os paineis e a linha de estado. }
    FLegend.Visible := FShowLegend and not FKeyMode;
    W := ClientHeight - TH - 10;
    if FLegend.Visible then
    begin
      X := FLegend.Arrange(ClientWidth - 8);
      FLegend.SetBounds(4, W - X, ClientWidth - 8, X);
      Dec(W, X + 2);
    end;
    FView.SetBounds(4, Y, ClientWidth - 8, Max(60, W - Y));
    FKeyPanel.SetBounds(4, Y, ClientWidth - 8, Max(60, ClientHeight - TH - 10 - Y));
  finally
    Bmp.Free;
  end;
end;

procedure TDiffMergePanel.SetFiles(const ALeft, ARight: string);
var
  L: TStringList;
  R: string;
begin
  FAutoDone := False;
  FEdit[hdLeft].Text := '';
  if FileExists(ALeft) then FEdit[hdLeft].Text := ALeft;
  R := ARight;
  if (R = '') and (FEdit[hdLeft].Text <> '') then
  begin
    L := TStringList.Create;
    try
      DiffPairsOf(ALeft, L);
      if L.Count > 0 then R := L[0];
    finally
      L.Free;
    end;
  end;
  FEdit[hdRight].Text := R;
  UpdateInfo;
  UpdateButtons;
  UpdateStatus;
end;

procedure TDiffMergePanel.AutoStart;
var
  S: THdSide;
  Total, Sz: Int64;
begin
  if FAutoDone or (FModel.State <> hsIdle) then Exit;
  FAutoDone := True;
  Total := 0;
  for S := hdLeft to hdRight do
  begin
    Sz := FileSizeOnDisk(Trim(FEdit[S].Text));
    if Sz < 0 then Exit;
    Inc(Total, Sz);
  end;
  if Total <= cAutoCompareBytes then Compare;
end;

procedure TDiffMergePanel.UpdateInfo;
var
  S: THdSide;
  F: THdFileInfo;
  T: string;
begin
  for S := hdLeft to hdRight do
  begin
    T := '';
    { O nome do arquivo fica no fim do caminho: mostrar o fim. }
    FEdit[S].Hint := FEdit[S].Text;
    FEdit[S].ShowHint := True;
    if FEdit[S].HandleAllocated and not FEdit[S].Focused then
    begin
      SendMessage(FEdit[S].Handle, EM_SETSEL, Length(FEdit[S].Text), Length(FEdit[S].Text));
      SendMessage(FEdit[S].Handle, EM_SCROLLCARET, 0, 0);
    end;
    F := FModel.Info(S);
    if (FModel.State <> hsIdle) and SameText(F.Path, Trim(FEdit[S].Text)) then
    begin
      T := SizeText(F.Size) + '  '#$00B7'  ' + F.Enc + '  '#$00B7'  ';
      if F.Term = 13 then T := T + 'CR'
      else if Length(F.Eol) > F.UnitLen then T := T + 'CR LF'
      else T := T + 'LF';
    end;
    FInfo[S].Caption := T;
  end;
end;

procedure TDiffMergePanel.EditEnter(Sender: TObject);
var
  E: TCustomEdit;
begin
  E := TCustomEdit(Sender);
  { Pasta escolhida na lista: entra nela, para continuar ate' o arquivo. }
  if (Trim(E.Text) <> '') and DirectoryExists(Trim(E.Text)) then
  begin
    E.Text := IncludeTrailingPathDelimiter(Trim(E.Text));
    E.SelStart := Length(E.Text);
    Exit;
  end;
  Compare;
end;

procedure TDiffMergePanel.BrowseClick(Sender: TObject);
var
  S: THdSide;
begin
  S := THdSide(TComponent(Sender).Tag);
  FOpen.FileName := Trim(FEdit[S].Text);
  if (FOpen.FileName = '') and (Trim(FEdit[HdOther(S)].Text) <> '') then
    FOpen.InitialDir := ExtractFilePath(Trim(FEdit[HdOther(S)].Text));
  if FOpen.Execute then ViewDrop(S, FOpen.FileName);
end;

{ Um arquivo escolhido: compara logo se os dois lados existem. }
procedure TDiffMergePanel.ViewDrop(ASide: THdSide; const APath: string);
begin
  if SameText(ExtractFileExt(APath), cSessionExt) then
  begin
    StartOpenSession(APath);
    Exit;
  end;
  FEdit[ASide].Text := APath;
  UpdateInfo;
  if FileExists(Trim(FEdit[hdLeft].Text)) and FileExists(Trim(FEdit[hdRight].Text)) then
    Compare;
end;

function TDiffMergePanel.AddItem(AMenu: TPopupMenu; const ACaption: string; ACmd: Integer;
  AEnabled, AChecked: Boolean): TMenuItem;
begin
  Result := TMenuItem.Create(AMenu);
  Result.Caption := ACaption;
  Result.Tag := ACmd;
  Result.Enabled := AEnabled;
  Result.Checked := AChecked;
  Result.OnClick := MenuPick;
  AMenu.Items.Add(Result);
end;

procedure TDiffMergePanel.DropMenu(AMenu: TPopupMenu; ABtn: TControl);
var
  P: TPoint;
begin
  P := ABtn.ClientToScreen(Point(0, ABtn.Height));
  AMenu.Popup(P.X, P.Y);
end;

procedure TDiffMergePanel.VersionsClick(Sender: TObject);
var
  Base: string;
  L: TStringList;
  Any: Boolean;

  procedure Section(const ATitle: string);
  var
    I: Integer;
    M: TMenuItem;
  begin
    for I := L.Count - 1 downto 0 do
      if SameText(L[I], Base) or (FVersPaths.IndexOf(L[I]) >= 0) then L.Delete(I);
    if L.Count = 0 then Exit;
    if Any then AddItem(FPop, '-', 0);
    AddItem(FPop, ATitle, 0, False);
    for I := 0 to Min(L.Count, 20) - 1 do
    begin
      M := AddItem(FPop, StringReplace(FastFileShortenPathForUi(L[I], 90), '&', '&&', [rfReplaceAll]), 0);
      M.Tag := FVersPaths.Add(L[I]);
      M.Hint := L[I];
      M.OnClick := VersionPick;
    end;
    Any := True;
  end;

begin
  FVersSide := THdSide(TComponent(Sender).Tag);
  Base := Trim(FEdit[HdOther(FVersSide)].Text);
  if Base = '' then Base := Trim(FEdit[FVersSide].Text);
  FPop.Items.Clear;
  FVersPaths.Clear;
  FVersPaths.CaseSensitive := False;
  Any := False;
  L := TStringList.Create;
  try
    DiffPairsOf(Base, L);
    Section(TrText('DiffX.VerBefore'));
    DiffSimilarFiles(Base, L);
    Section(TrText('DiffX.VerSimilar'));
    L.Clear;
    if Assigned(FOnHistoryFiles) then FOnHistoryFiles(L);
    Section(TrText('DiffX.VerHistory'));
  finally
    L.Free;
  end;
  if not Any then AddItem(FPop, TrText('DiffX.VerNone'), 0, False);
  AddItem(FPop, '-', 0);
  AddItem(FPop, TrText('DiffX.VerClear'), cmClearPairs);
  DropMenu(FPop, TControl(Sender));
end;

procedure TDiffMergePanel.VersionPick(Sender: TObject);
begin
  ViewDrop(FVersSide, FVersPaths[TMenuItem(Sender).Tag]);
end;

procedure TDiffMergePanel.MenuPick(Sender: TObject);
begin
  if TMenuItem(Sender).Tag > 0 then Command(TMenuItem(Sender).Tag);
end;

procedure TDiffMergePanel.ShowOptions(ABtn: TControl);
begin
  FillOptions;
  DropMenu(FPop, ABtn);
end;

procedure TDiffMergePanel.FillOptions;
begin
  FPop.Items.Clear;
  AddItem(FPop, TrText('DiffX.White0'), cmWhite0, True, FOpt.White = hwCompare).RadioItem := True;
  AddItem(FPop, TrText('DiffX.White1'), cmWhite0 + 1, True, FOpt.White = hwChanges).RadioItem := True;
  AddItem(FPop, TrText('DiffX.White2'), cmWhite0 + 2, True, FOpt.White = hwAll).RadioItem := True;
  AddItem(FPop, '-', 0);
  AddItem(FPop, TrText('DiffX.IgnoreBlank'), cmBlank, True, FOpt.IgnoreBlank);
  AddItem(FPop, TrText('DiffX.IgnoreCase'), cmCase, True, FOpt.IgnoreCase);
  AddItem(FPop, TrText('DiffX.IgnoreEol'), cmEol, True, FOpt.IgnoreEol);
  AddItem(FPop, TrText('DiffX.IgnoreNumbers'), cmNumbers, True, FOpt.IgnoreNumbers);
  AddItem(FPop, TrText('DiffX.Filter'), cmFilter, True, FOpt.Filter <> '');
  AddItem(FPop, '-', 0);
  AddItem(FPop, TrText('FMx.GoFirst'), cmGoFirst, True, FGoFirst);
  AddItem(FPop, TrText('FMx.Deselect') + #9'Ctrl+D', cmDeselect, FView.HasSelection);
  AddItem(FPop, '-', 0);
  AddItem(FPop, TrText('FMx.ShowLegend'), cmLegend, True, FShowLegend);
  AddItem(FPop, TrText('FMx.Review'), cmReview, True, FReviewSave);
  AddItem(FPop, TrText('DiffX.Backup'), cmBackup, True, FBackup);
  AddItem(FPop, TrText('FMx.UndoSaves'), cmUndoSaves, True, FUndoSaves);
  if not FAskUndo or (FKeepBig <> 0) then AddItem(FPop, TrText('FMx.AskAgain'), cmAskAgain);
  AddItem(FPop, TrText('DiffX.SaveCopy'), cmSaveCopy, FModel.Ready and not Assigned(FJob));
  AddItem(FPop, TrText('FMx.LogView') + '...', cmLogView);
end;

procedure TDiffMergePanel.FillNavMenu;
begin
  FPop.Items.Clear;
  AddItem(FPop, TrText('DiffX.First') + #9'Alt+Home', cmFirst);
  AddItem(FPop, TrText('DiffX.Last') + #9'Alt+End', cmLast);
  AddItem(FPop, '-', 0);
  AddItem(FPop, TrText('FMx.MarkSeen') + #9'Space', cmSeen, FModel.Ready and not Assigned(FJob) and FView.HasSelection);
  AddItem(FPop, TrText('FMx.HideSeen'), cmHideSeen, True, FView.HideSeen);
  AddItem(FPop, TrText('FMx.ClearSeen'), cmClearSeen, FModel.Ready and not Assigned(FJob) and (FModel.SeenMarks > 0));
end;

procedure TDiffMergePanel.FillCopyMenu;
var
  A, B: TDvRow;
  Sel: Boolean;
begin
  Sel := FView.SelectedBlocks(A, B);
  FPop.Items.Clear;
  AddItem(FPop, TrText('DiffX.ToLeftNext') + #9'Ctrl+Alt+'#$2190, cmToLeftNext);
  AddItem(FPop, TrText('DiffX.ToRightNext') + #9'Ctrl+Alt+'#$2192, cmToRightNext);
  AddItem(FPop, '-', 0);
  AddItem(FPop, TrText('DiffX.LinesLeft'), cmLinesLeft, Sel);
  AddItem(FPop, TrText('DiffX.LinesRight'), cmLinesRight, Sel);
  AddItem(FPop, '-', 0);
  AddItem(FPop, TrText('DiffX.AllLeft'), cmAllLeft);
  AddItem(FPop, TrText('DiffX.AllRight'), cmAllRight);
end;

procedure TDiffMergePanel.CtxPopup(Sender: TObject);
var
  A, B: TDvRow;
  Sel, Ok: Boolean;
begin
  FCtx.Items.Clear;
  Ok := FModel.Ready and not Assigned(FJob);
  Sel := Ok and FView.SelectedBlocks(A, B);
  AddItem(FCtx, TrText('DiffX.ToRight'), cmToRight, Sel);
  AddItem(FCtx, TrText('DiffX.ToLeft'), cmToLeft, Sel);
  AddItem(FCtx, TrText('DiffX.LinesRight'), cmLinesRight, Sel);
  AddItem(FCtx, TrText('DiffX.LinesLeft'), cmLinesLeft, Sel);
  AddItem(FCtx, TrText('FMx.MarkSeen') + #9'Space', cmSeen, Ok and FView.HasSelection);
  AddItem(FCtx, '-', 0);
  AddItem(FCtx, TrText('Edit Line'), cmEdit, Ok);
  if FView.Resolve(FView.Caret, A) and (A.Kind = dvBlock) and (FModel.Blocks[A.Block].Moved > 0) then
    AddItem(FCtx, TrText('FMx.GotoMoved'), cmGotoMoved);
  if FModel.CanUndoSave then AddItem(FCtx, TrText('FMx.UndoSave') + '...', cmUndo, not Assigned(FJob))
  else AddItem(FCtx, TrText('Undo'), cmUndo, Ok and FModel.CanUndo);
  if FModel.CanRedoSave then AddItem(FCtx, TrText('FMx.RedoSave') + '...', cmRedo, not Assigned(FJob))
  else AddItem(FCtx, TrText('Redo'), cmRedo, Ok and FModel.CanRedo);
  AddItem(FCtx, '-', 0);
  AddItem(FCtx, TrText('FMx.ExpDiffs') + '...', cmExportLines, Ok and PathsMatch and (FModel.Count > 0));
  AddItem(FCtx, TrText('Copy selection'), cmCopyText, FView.HasSelection);
  AddItem(FCtx, TrText('Select all'), cmSelectAll, FView.Total > 0);
  AddItem(FCtx, TrText('FMx.Deselect') + #9'Ctrl+D', cmDeselect, FView.HasSelection);
  AddItem(FCtx, TrText('Ir para linha'), cmGoto, FView.Total > 0);
end;

procedure TDiffMergePanel.BtnClick(Sender: TObject);
begin
  FView.EndEdit(True);
  if TComponent(Sender).Tag = cmOptions then
    ShowOptions(TControl(Sender))
  else if TComponent(Sender).Tag = cmTools then
    ShowTools(TControl(Sender))
  else if TComponent(Sender).Tag = cmNavMenu then
  begin
    FillNavMenu;
    DropMenu(FPop, TControl(Sender));
  end
  else if TComponent(Sender).Tag = cmCopyMenu then
  begin
    FillCopyMenu;
    DropMenu(FPop, TControl(Sender));
  end
  else
    Command(TComponent(Sender).Tag);
end;

procedure TDiffMergePanel.Command(ACmd: Integer);

  procedure Changed;
  begin
    SavePrefs;
    { Muda o resultado: compara de novo, se ja' havia comparado. }
    if FModel.State <> hsIdle then Compare;
  end;

begin
  FView.EndEdit(True);
  FNote := '';
  FHover := '';     { o resultado do comando aparece na linha de estado }
  FDiscardOk := False;
  case ACmd of
    cmCompare:
      if not CancelWork then Compare;
    cmFirst: FView.GotoDiff(-2);
    cmPrev: GoDiff(-1);
    cmNext: GoDiff(1);
    cmLast: FView.GotoDiff(2);
    cmToLeft: Take(htRight, False, False);
    cmToRight: Take(htLeft, False, False);
    cmToLeftNext: Take(htRight, True, False);
    cmToRightNext: Take(htLeft, True, False);
    cmLinesLeft: Take(htRight, False, True);
    cmLinesRight: Take(htLeft, False, True);
    cmAllLeft, cmAllRight:
      if FModel.Ready and not Assigned(FJob) then
      begin
        if ACmd = cmAllLeft then FModel.TakeBlocks(0, FModel.Count - 1, htRight)
        else FModel.TakeBlocks(0, FModel.Count - 1, htLeft);
        FView.Sync;
      end;
    cmUndo:
      if not Assigned(FJob) then
        if FModel.CanUndoSave then
          SaveBack(True)
        else
        begin
          FModel.Undo;
          FView.Sync;
        end;
    cmRedo:
      if not Assigned(FJob) then
        if FModel.CanRedoSave then
          SaveBack(False)
        else
        begin
          FModel.Redo;
          FView.Sync;
        end;
    cmSaveLeft: SaveSides(True, False);
    cmSaveRight: SaveSides(False, True);
    cmSaveCopy: SaveCopy;
    cmFind: AskFind;
    cmGoto: AskGoto;
    cmReport: ExportReport;
    cmEdit: EditCurrentLine(nil);
    cmCopyText: CopyText;
    cmSelectAll: FView.SelectAll;
    cmDeselect: FView.ClearSelection;
    cmGoFirst: begin FGoFirst := not FGoFirst; SavePrefs; end;
    cmOnlyDiffs:
      begin
        if FView.Context < 0 then FView.Context := cContextLines else FView.Context := -1;
        ApplyLanguage;
      end;
    cmSwap:
      if not Running and not Assigned(FJob) then
      begin
        FModel.SwapSides;
        FOpen.FileName := FEdit[hdLeft].Text;
        FEdit[hdLeft].Text := FEdit[hdRight].Text;
        FEdit[hdRight].Text := FOpen.FileName;
        UpdateInfo;
        FView.Sync;
      end;
    cmWhite0..cmWhite0 + 2:
      begin
        FOpt.White := THdWhite(ACmd - cmWhite0);
        Changed;
      end;
    cmCase: begin FOpt.IgnoreCase := not FOpt.IgnoreCase; Changed; end;
    cmEol: begin FOpt.IgnoreEol := not FOpt.IgnoreEol; Changed; end;
    cmBlank: begin FOpt.IgnoreBlank := not FOpt.IgnoreBlank; Changed; end;
    cmNumbers: begin FOpt.IgnoreNumbers := not FOpt.IgnoreNumbers; Changed; end;
    cmFilter: SetFilter;
    cmReview: begin FReviewSave := not FReviewSave; SavePrefs; end;
    cmSeen: ToggleSeen;
    cmHideSeen: FView.HideSeen := not FView.HideSeen;
    cmClearSeen:
      if FModel.Ready and not Assigned(FJob) and (FModel.SeenMarks > 0) and
         FastFileMsgYesNo(TrText('FMx.SeenLost'), '', False) then
        MarkSeen(0, FModel.Count - 1, False, False);
    cmSesSave: SaveSessionAs;
    cmSesOpen: OpenSessionAs;
    cmBackup: begin FBackup := not FBackup; SavePrefs; end;
    cmUndoSaves: begin FUndoSaves := not FUndoSaves; SavePrefs; end;
    cmAskAgain:
      begin
        FAskUndo := True;
        FKeepBig := 0;
        SavePrefs;
      end;
    cmLogView: ViewLog;
    cmLogFile: begin TFmLog.ToFile := not TFmLog.ToFile; SavePrefs; end;
    cmLogFolder: OpenLogFolder;
    cmLogClear: TFmLog.Clear;
    cmClearPairs: DiffPairsClear;
    cmKeyCompare: KeyCompare;
    cmRules: EditRules;
    cmRuleMerge: MergeByRule;
    cmPatch: PatchLeft;
    cmBase: MergeBase;
    cmAi: AskAi;
    cmExportLines: ExportLines;
    cmClear: ClearClick;
    cmGotoMoved: FView.GotoMoved;
    cmLegend:
      begin
        FShowLegend := not FShowLegend;
        SavePrefs;
        DoLayout;
      end;
  end;
  UpdateButtons;
  UpdateStatus;
end;

procedure TDiffMergePanel.ViewKey(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Cmd: Integer;
begin
  Cmd := 0;
  if Shift = [ssAlt] then
    case Key of
      VK_UP: Cmd := cmPrev;
      VK_DOWN: Cmd := cmNext;
      VK_HOME: Cmd := cmFirst;
      VK_END: Cmd := cmLast;
      VK_LEFT: Cmd := cmToLeft;
      VK_RIGHT: Cmd := cmToRight;
    end
  else if Shift = [ssCtrl, ssAlt] then
    case Key of
      VK_LEFT: Cmd := cmToLeftNext;
      VK_RIGHT: Cmd := cmToRightNext;
    end
  else if Shift = [ssCtrl] then
    case Key of
      Ord('Z'): Cmd := cmUndo;
      Ord('Y'): Cmd := cmRedo;
      Ord('F'): Cmd := cmFind;
      Ord('G'): Cmd := cmGoto;
      Ord('C'), VK_INSERT: Cmd := cmCopyText;
      Ord('A'): Cmd := cmSelectAll;
      Ord('D'): Cmd := cmDeselect;
      Ord('S'):
        begin
          Key := 0;
          SaveSides(True, True);
          Exit;
        end;
    end
  else if Shift = [ssShift] then
  begin
    if Key = VK_F3 then
    begin
      Key := 0;
      FindNext(False);
    end;
    Exit;
  end
  else if Shift = [] then
    case Key of
      VK_F5: Cmd := cmCompare;
      VK_F7: Cmd := cmPrev;
      VK_F8: Cmd := cmNext;
      VK_SPACE: Cmd := cmSeen;
      VK_F3:
        begin
          Key := 0;
          FindNext(True);
          Exit;
        end;
      VK_ESCAPE:
        if Running or FKeyBusy or Assigned(FJob) then Cmd := cmCompare;
    end;
  if Cmd = 0 then Exit;
  Key := 0;
  Command(Cmd);
end;

procedure TDiffMergePanel.ViewChange(Sender: TObject);
begin
  UpdateButtons;
  UpdateStatus;
end;

{ --- comparar --------------------------------------------------------------- }

procedure TDiffMergePanel.Compare;
var
  L, R: string;
  Same: Boolean;
begin
  if Assigned(FJob) or FKeyBusy then Exit;
  FView.EndEdit(True);
  L := Trim(FEdit[hdLeft].Text);
  R := Trim(FEdit[hdRight].Text);
  if (L = '') or not FileExists(L) then
  begin
    FastFileMsgWarn(TrText('Please choose an existing left file.'));
    Exit;
  end;
  if (R = '') or not FileExists(R) then
  begin
    FastFileMsgWarn(TrText('Please choose an existing right file.'));
    Exit;
  end;
  L := ExpandFileName(L);
  R := ExpandFileName(R);
  if SameText(L, R) then
  begin
    FastFileMsgWarn(TrText('DiffX.SameFile'));
    Exit;
  end;
  if not CloudReady([L, R]) then Exit;
  { Os mesmos arquivos, sem mudanca: as marcas de revisado continuam valendo. }
  Same := FModel.Ready and SameText(L, FModel.Info(hdLeft).Path) and SameText(R, FModel.Info(hdRight).Path) and
    (DiskText = '');
  try
    Same := Same and HdSameFile(L, FModel.Info(hdLeft).Id) and HdSameFile(R, FModel.Info(hdRight).Id);
  except
    { Quem nao deixa abrir e' avisado ao comparar. }
    Same := False;
  end;
  if not ConfirmDiscard(Same) then
  begin
    { Ficou na comparacao atual: os campos voltam a mostrar os arquivos dela. }
    FEdit[hdLeft].Text := FModel.Info(hdLeft).Path;
    FEdit[hdRight].Text := FModel.Info(hdRight).Path;
    UpdateInfo;
    Exit;
  end;
  FDiscardOk := False;
  FCarry := nil;
  FCarryPending := False;
  FPlaceBack := False;
  if Same then FCarry := FModel.TakeDecisions(False);
  FDiskIgnore := False;
  ShowDisk('');
  FEdit[hdLeft].Text := L;
  FEdit[hdRight].Text := R;
  FNote := '';
  try
    FModel.Start(L, R, FOpt);
  except
    on E: Exception do
    begin
      FGotoLine := 0;
      FCarry := nil;
      FLastState := FModel.State;
      FView.Reset;
      ApplyLanguage;
      ShowError(E);
      Exit;
    end;
  end;
  { Antes de qualquer repintura: os blocos anteriores nao existem mais. }
  FView.Reset;
  SetKeyMode(False);
  DiffPairAdd(L, R);
  LogBegin('');
  FCompareLog := True;
  FJumpFirst := FGoFirst;
  FLastState := hsRunning;
  FView.Reset;
  UpdateInfo;
  ApplyLanguage;
  if FView.CanFocus and FView.Visible and Showing then FView.SetFocus;
end;

function TDiffMergePanel.HasPending: Boolean;
begin
  Result := (Assigned(FJob) and (FJobKind in [djSave, djUndoSave, djRedoSave])) or
    FCarryPending or
    (not Running and ((FModel.PendingCount(hdLeft) > 0) or (FModel.PendingCount(hdRight) > 0)));
end;

function TDiffMergePanel.ConfirmDiscard(AKeepSeen: Boolean): Boolean;
begin
  FView.EndEdit(True);
  { Tudo guardado em uma sessao: nada se perde. }
  if FDiscardOk or (not Assigned(FJob) and not FCarryPending and (FSessionVer = FModel.Version)) then
    Result := True
  else if HasPending then
    Result := FastFileMsgYesNo(TrText('DiffX.Discard'), '', False)
  else
    Result := AKeepSeen or Running or Assigned(FJob) or (FModel.SeenMarks = 0) or
      FastFileMsgYesNo(TrText('FMx.SeenLost'), '', False);
  { Fechar a aba e reabri-la nao pergunta de novo. }
  FDiscardOk := Result;
end;

procedure TDiffMergePanel.TimerTick(Sender: TObject);
var
  St: THdState;
begin
  WatchTick;
  if Assigned(FJob) then
  begin
    if FJob.Finished then
      FinishJob
    else
    begin
      UpdateStatus;
      JobWait;
    end;
    Exit;
  end;
  if FKeyBusy then
  begin
    KeyTick;
    Exit;
  end;
  St := FModel.State;
  if (St <> hsRunning) and (St = FLastState) then Exit;
  if (St <> hsRunning) and (FCarry <> nil) then ApplyCarry(St = hsFailed);
  FView.Sync;
  { Mostra a primeira diferenca assim que ela aparece, sem esperar o fim do arquivo. }
  if FJumpFirst and (FModel.Count > 0) and not FView.HasSelection then
    if FView.GotoDiff(-2) then FJumpFirst := False;
  if St <> FLastState then
  begin
    FLastState := St;
    LogCompare;
    ApplyLanguage;
    if (FGotoLine > 0) and (St in [hsDone, hsStopped]) then
    begin
      FView.Side := FGotoSide;
      FView.GotoRow(FView.RowOfLine(FGotoSide, FGotoLine));
      FJumpFirst := False;
    end;
    { Quem ja' escolheu outra linha enquanto comparava fica nela. }
    if FPlaceBack and (St in [hsDone, hsStopped]) and not FView.HasSelection then FView.BackToPlace(True);
    FPlaceBack := False;
    FGotoLine := 0;
    if St = hsFailed then
      if FModel.Error = '*longline*' then FastFileMsgWarn(TrText('DiffX.LongLine'))
      else if FModel.Error = '*changed*' then FastFileMsgWarn(TrText('Merge.FileChanged'))
      else FastFileMsgError(FModel.Error);
  end
  else
    UpdateStatus;
end;

{ --- decisoes ---------------------------------------------------------------- }

procedure TDiffMergePanel.Take(ATake: THdTake; ANext, AExactRows: Boolean);
var
  A, B: TDvRow;
  Row: Int64;
begin
  if not FModel.Ready or Assigned(FJob) or not PathsMatch then Exit;
  if not FView.SelectedBlocks(A, B) then
  begin
    if ANext then FView.GotoDiff(1)
    else FNote := TrText('FMx.PickDiff');
    Exit;
  end;
  Row := FView.Caret;
  try
    if AExactRows or (FView.SelLast > FView.SelFirst) then
      FModel.TakeRows(A.Block, A.BlockRow, B.Block, B.BlockRow, ATake)
    else
      FModel.TakeBlocks(A.Block, A.Block, ATake);
  except
    on E: Exception do ShowError(E);
  end;
  FView.Sync;
  if ANext then
  begin
    if not FView.GotoDiff(1) then FView.GotoRow(Row, False);
  end
  else if FView.SelLast = FView.SelFirst then
    FView.GotoRow(Row, False);
end;

procedure TDiffMergePanel.EditCurrentLine(Sender: TObject);
begin
  BeginLineEdit(False);
end;

{ Abre a linha do cursor para editar no proprio painel. AQuiet: sem aviso se nao der. }
procedure TDiffMergePanel.BeginLineEdit(AQuiet: Boolean);
var
  R: TDvRow;
  S, Q: THdSide;
  B: THdBlock;
  Raw: RawByteString;
  T: TArray<RawByteString>;
  Old: string;
begin
  if not FModel.Ready or Assigned(FJob) or FKeyBusy then Exit;
  S := FView.Side;
  if not FView.Resolve(FView.Caret, R) or (R.Kind = dvGap) or (R.Line[S] = 0) then Exit;
  Raw := '';
  B := Default(THdBlock);
  Q := S;
  if R.Kind = dvBlock then
  begin
    B := FModel.Blocks[R.Block];
    { Linha ja' copiada do outro lado: edita o texto que esta' na tela. }
    if (B.Take <> htNone) and (B.Take <> HdTakeOf(S)) then Q := HdOther(S);
    if R.Line[Q] = 0 then Exit;
    if B.Edit[Q] <> 0 then Raw := FModel.EditText(B.Edit[Q]);
  end;
  if B.Edit[Q] = 0 then
  begin
    T := FModel.ReadLines(Q, R.Line[Q], 1, cMaxEditChars * 4);
    if Length(T) = 0 then Exit;
    Raw := T[0];
  end;
  Old := FModel.DecodeText(Q, Raw);
  { Texto que nao volta aos mesmos bytes, cortado ou com caracteres de controle nao passa por
    um campo de edicao sem perda. }
  if (Length(Old) > cMaxEditChars) or (Pos(#0, Old) > 0) or (Pos(#13, Old) > 0) or
     (RawByteString(UnicodeTextToFileBytes(Old, FModel.Info(Q).Enc)) <> Raw) then
  begin
    if not AQuiet then FastFileMsgWarn(TrText('DiffX.EditNo'));
    Exit;
  end;
  FEditRow := R;
  FEditSide := S;
  FView.BeginEdit(Old, LineEdited);
  FNote := TrText('FMx.EditHint');
  UpdateStatus;
  FNote := '';
end;

procedure TDiffMergePanel.LineEdited(const AText: string; AChanged: Boolean; AMove: Integer);
var
  Done: Boolean;
  Row: Int64;
  R: TDvRow;
  N: Integer;
begin
  if AChanged and FModel.Ready and not Assigned(FJob) then
  begin
    Done := False;
    try
      if FEditRow.Kind = dvBlock then
        Done := FModel.EditLine(FEditSide, FEditRow.Block, FEditRow.BlockRow, 0, 0, AText)
      else
        Done := FModel.EditLine(FEditSide, -1, 0, FEditRow.Line[hdLeft], FEditRow.Line[hdRight], AText);
    except
      on E: Exception do ShowError(E);
    end;
    if Done then
    begin
      FView.Sync;
      FView.GotoRow(FView.Caret, False);
    end;
  end;
  UpdateStatus;
  if AMove = 0 then Exit;
  { Proxima linha que existe deste lado. }
  Row := FView.Caret;
  for N := 1 to 1000 do
  begin
    Inc(Row, AMove);
    if (Row < 0) or (Row >= FView.Total) then Exit;
    if FView.Resolve(Row, R) and (R.Kind <> dvGap) and (R.Line[FEditSide] > 0) then
    begin
      FView.Side := FEditSide;
      FView.GotoRow(Row, False);
      BeginLineEdit(True);
      Exit;
    end;
  end;
end;

{ --- legenda e ferramentas ------------------------------------------------------ }

procedure TDiffMergePanel.LegendPick(AKind: THdKind);
begin
  if Assigned(FJob) then Exit;
  FView.GotoKind(AKind);
  if FView.CanFocus and Showing then FView.SetFocus;
end;

procedure TDiffMergePanel.UpdateLegend;
begin
  if Assigned(FJob) then Exit;
  if FLegend.SetCounts(FModel.KindCounts, FModel.State <> hsIdle, FModel.SeenMarks > 0) and FLegend.Visible then DoLayout;
end;

procedure TDiffMergePanel.ShowTools(ABtn: TControl);
var
  Files, Ok: Boolean;

  procedure Add(const AKey: string; ACmd: Integer; AEnabled: Boolean; AChecked: Boolean = False);
  begin
    AddItem(FPop, TrText(AKey) + '...', ACmd, AEnabled, AChecked);
  end;

begin
  FPop.Items.Clear;
  Files := FileExists(Trim(FEdit[hdLeft].Text)) and FileExists(Trim(FEdit[hdRight].Text));
  Ok := FModel.Ready and PathsMatch and not FKeyMode;
  Add('FMx.KeyCompare', cmKeyCompare, Files);
  Add('FMx.Rules', cmRules, True, FOpt.Rules.Active);
  AddItem(FPop, '-', 0);
  Add('FMx.RuleMerge', cmRuleMerge, Ok and (FModel.Count > 0));
  Add('FMx.Base', cmBase, Ok and (FModel.State = hsDone));
  Add('FMx.Patch', cmPatch, FileExists(Trim(FEdit[hdLeft].Text)));
  AddItem(FPop, '-', 0);
  Add('FMx.ExpDiffs', cmExportLines, Ok and (FModel.Count > 0));
  Add('FMx.AI', cmAi, Ok and (FModel.DiffTotal > 0) and Assigned(FOnAskAi));
  AddItem(FPop, '-', 0);
  Add('FMx.SesSave', cmSesSave, Ok);
  Add('FMx.SesOpen', cmSesOpen, True);
  DropMenu(FPop, ABtn);
end;

{ --- entre os paineis, revisadas e sessao --- }

{ Um clique, sem selecionar antes: a selecao e a rolagem ficam como estao. }
procedure TDiffMergePanel.GutterClick(ABlock: Integer; AAction: TDvGutter);
const
  cTake: array[dgNone..dgRight] of THdTake = (htNone, htRight, htNone, htNone, htLeft);
begin
  if not FModel.Ready or Assigned(FJob) or not PathsMatch or (ABlock < 0) or (ABlock >= FModel.Count) then Exit;
  FNote := '';
  FHover := '';
  FDiscardOk := False;
  if AAction = dgSeen then
    MarkSeen(ABlock, ABlock, not FModel.Blocks[ABlock].Seen, True)
  else
  begin
    FModel.TakeBlocks(ABlock, ABlock, cTake[AAction]);
    FView.Sync;
  end;
  UpdateButtons;
  UpdateStatus;
end;

procedure TDiffMergePanel.GutterHover(ABlock: Integer; AAction: TDvGutter);
begin
  case AAction of
    dgLeft: FHover := #$25C4' ' + TrText('DiffX.ToLeft');
    dgRight: FHover := TrText('DiffX.ToRight') + ' '#$25BA;
    dgDrop: FHover := TrText('FMx.DropCopy');
    dgSeen: FHover := TrText('FMx.MarkSeen');
    dgMap: FHover := Format(TrText('DiffX.Position: %s %s'), [Num(ABlock + 1), Num(FModel.Count)]);
  else
    FHover := '';
  end;
  UpdateStatus;
end;

{ Pula as revisadas; com tudo revisado, passa por elas. }
procedure TDiffMergePanel.GoDiff(ADir: Integer);
begin
  if not FView.GotoDiff(ADir, True) and not Running and not Assigned(FJob) and
     (FModel.DoneCount >= FModel.SeenTotal) then FView.GotoDiff(ADir);
end;

procedure TDiffMergePanel.MarkSeen(AFirst, ALast: Integer; AOn, AKeepTop: Boolean);
begin
  if FView.HideSeen then
    FView.Remap(
      procedure
      begin
        FModel.MarkSeen(AFirst, ALast, AOn);
      end, AKeepTop)
  else
  begin
    FModel.MarkSeen(AFirst, ALast, AOn);
    FView.Sync;
  end;
end;

{ Marca a diferenca atual, ou as selecionadas, e vai para a proxima; se ja' estava, desmarca. }
procedure TDiffMergePanel.ToggleSeen;
var
  A, B: TDvRow;
  I: Integer;
  All: Boolean;
begin
  if not FModel.Ready or Assigned(FJob) then Exit;
  if (FView.SelFirst = FView.SelLast) and FView.HasSelection and FView.Resolve(FView.Caret, A) and
     (A.Kind = dvGap) and (A.Block >= 0) then
  begin
    MarkSeen(A.Block, A.Block, False, False);
    Exit;
  end;
  if not FView.SelectedBlocks(A, B) then
  begin
    FNote := TrText('FMx.PickDiff');
    Exit;
  end;
  All := True;
  for I := A.Block to B.Block do
    if not FModel.Blocks[I].Seen and not FModel.Blocks[I].Trivial then
    begin
      All := False;
      Break;
    end;
  MarkSeen(A.Block, B.Block, not All, False);
  if not All then FView.GotoDiff(1, True);
end;

{ A mesma dupla foi comparada de novo: devolve o que o usuario ja' tinha decidido. }
procedure TDiffMergePanel.ApplyCarry(AFailed: Boolean);
var
  C: THdDecisions;
  N, I: Integer;
begin
  C := FCarry;
  FCarry := nil;
  FCarryPending := False;
  if AFailed then
  begin
    N := 0;
    for I := 0 to High(C) do
      if (C[I].Take <> htNone) or C[I].HasText[hdLeft] or C[I].HasText[hdRight] then Inc(N);
  end
  else
    N := FModel.ApplyDecisions(C);
  if N = 0 then Exit;
  if FNote <> '' then FNote := FNote + '   |   ';
  FNote := FNote + Format(TrText('FMx.KeepLost: %s'), [Num(N)]);
end;

procedure TDiffMergePanel.SaveSessionAs;
var
  D: TSaveDialog;
  Path: string;
begin
  if not FModel.Ready or Assigned(FJob) then Exit;
  D := TSaveDialog.Create(nil);
  try
    D.Title := TrText('FMx.SesSave');
    D.Options := D.Options + [ofOverwritePrompt];
    D.Filter := TrText('FMx.SesFilter') + ' (*' + cSessionExt + ')|*' + cSessionExt;
    D.DefaultExt := Copy(cSessionExt, 2, MaxInt);
    D.InitialDir := ExtractFilePath(FModel.Info(hdLeft).Path);
    D.FileName := ChangeFileExt(ExtractFileName(FModel.Info(hdLeft).Path), '') + cSessionExt;
    if not D.Execute then Exit;
    Path := ExpandFileName(D.FileName);
  finally
    D.Free;
  end;
  StartSaveSession(Path);
end;

procedure TDiffMergePanel.StartSaveSession(const APath: string);
var
  Ui: THdSessionUi;
  Path: string;
begin
  if not FModel.Ready or Assigned(FJob) then Exit;
  Path := ExpandFileName(APath);
  if SameText(Path, FModel.Info(hdLeft).Path) or SameText(Path, FModel.Info(hdRight).Path) or
     (FModel.HasBase and SameText(Path, FModel.BasePath)) then
  begin
    FastFileMsgWarn(TrText('ScriptRun.SameFile'));
    Exit;
  end;
  Ui.Row := -1;
  if FView.HasSelection then Ui.Row := FView.Caret;
  Ui.Side := FView.Side;
  Ui.Context := FView.Context;
  Ui.HideSeen := FView.HideSeen;
  FJobVer := FModel.Version;
  FNote := Path;
  StartJob(djSesSave,
    procedure(J: TDiffJob)
    begin
      FModel.WriteSession(Path, Ui, JobStop(J), JobProgress(J));
    end);
end;

procedure TDiffMergePanel.OpenSessionAs;
var
  D: TOpenDialog;
  Path: string;
begin
  if Assigned(FJob) then Exit;
  D := TOpenDialog.Create(nil);
  try
    D.Title := TrText('FMx.SesOpen');
    D.Options := D.Options + [ofFileMustExist, ofHideReadOnly];
    D.Filter := TrText('FMx.SesFilter') + ' (*' + cSessionExt + ')|*' + cSessionExt + '|*.*|*.*';
    if FModel.State <> hsIdle then D.InitialDir := ExtractFilePath(FModel.Info(hdLeft).Path);
    if not D.Execute then Exit;
    Path := ExpandFileName(D.FileName);
  finally
    D.Free;
  end;
  StartOpenSession(Path);
end;

procedure TDiffMergePanel.StartOpenSession(const APath: string);
var
  Path: string;
begin
  if Assigned(FJob) or FKeyBusy or not ConfirmDiscard then Exit;
  Path := ExpandFileName(APath);
  if Running then
  begin
    FModel.Stop;
    FModel.WaitDone;
  end;
  FNote := Path;
  StartJob(djSesOpen,
    procedure(J: TDiffJob)
    begin
      FSession := THugeDiff.ReadSession(Path, JobStop(J), JobProgress(J));
    end);
end;

{ A sessao foi lida. Se um dos arquivos mudou, a tela fica como estava. }
procedure TDiffMergePanel.SessionLoaded;
var
  X: THdSession;
  S: THdSide;
  Name: string;
begin
  X := FSession;
  FSession := nil;
  Name := FNote;
  FNote := '';
  try
    try
      FModel.Restore(X);
    except
      on E: EHdChanged do
      begin
        FastFileMsgWarn(Format(TrText('FMx.SesChanged: %s'), [E.Message]));
        Exit;
      end;
    end;
    SetKeyMode(False);
    FCarry := nil;
    FCarryPending := False;
    FDiskIgnore := False;
    ShowDisk('');
    FOpt := X.Opt;
    FGotoLine := 0;
    FPlaceBack := False;
    FJumpFirst := False;
    FCompareLog := False;
    FAutoDone := True;
    FLastState := FModel.State;
    for S := hdLeft to hdRight do FEdit[S].Text := FModel.Info(S).Path;
    FView.Reset;
    FView.Context := X.Ui.Context;
    FView.HideSeen := X.Ui.HideSeen;
    FView.Side := X.Ui.Side;
    if X.Ui.Row >= 0 then FView.GotoRow(X.Ui.Row) else FView.ClearSelection;
    FSessionVer := FModel.Version;
    DiffPairAdd(FModel.Info(hdLeft).Path, FModel.Info(hdRight).Path);
    UpdateInfo;
    FNote := Format(TrText('FMx.SesOpened: %s'), [ExtractFileName(Name)]);
    { Espaco, F7 e F8 ja' valem para as diferencas. }
    if FView.CanFocus and Showing then FView.SetFocus;
  finally
    X.Free;
  end;
end;

{ --- arquivo mudado no disco --- }

procedure TDiffMergePanel.WatchTick;
var
  S: THdSide;
  F: THdFileInfo;
  T: string;
  Tm: Int64;
begin
  { Enquanto compara ou grava, o proprio trabalho confere os arquivos. }
  if Assigned(FJob) or FKeyBusy or FKeyMode or not (FModel.State in [hsDone, hsStopped]) or FDiskIgnore then
  begin
    if FWatchPath[hdLeft] <> '' then
    begin
      FWatch.Pause;
      FWatchPath[hdLeft] := '';
      FWatchPath[hdRight] := '';
    end;
    if not Assigned(FJob) then ShowDisk('');
    Exit;
  end;
  T := '';
  for S := hdLeft to hdRight do
  begin
    F := FModel.Info(S);
    Tm := FileTimeInt(F.Id.ftLastWriteTime);
    if (F.Path <> FWatchPath[S]) or (F.Size <> FWatchSize[S]) or (Tm <> FWatchTime[S]) then
    begin
      FWatchPath[S] := F.Path;
      FWatchSize[S] := F.Size;
      FWatchTime[S] := Tm;
      FWatch.Expect(Ord(S), F.Path, F.Size, Tm);
    end
    else if FWatch.Changed(Ord(S)) then
    begin
      if T <> '' then T := T + ', ';
      T := T + ExtractFileName(F.Path);
    end;
  end;
  if T <> '' then T := DvUiText(Format(TrText('FMx.DiskChanged: %s'), [T]));
  ShowDisk(T);
end;

procedure TDiffMergePanel.ShowDisk(const AText: string);
begin
  if (FDisk.Visible = (AText <> '')) and (FDiskText.Caption = AText) then Exit;
  FDiskText.Caption := AText;
  FDisk.Visible := AText <> '';
  DoLayout;
end;

function TDiffMergePanel.DiskText: string;
begin
  Result := '';
  if FDisk.Visible then Result := FDiskText.Caption;
end;

{ Os arquivos comparados, mesmo que os campos ja' mostrem outros. }
procedure TDiffMergePanel.DiskAgain(Sender: TObject);
begin
  FEdit[hdLeft].Text := FModel.Info(hdLeft).Path;
  FEdit[hdRight].Text := FModel.Info(hdRight).Path;
  Compare;
end;

procedure TDiffMergePanel.DiskSkip(Sender: TObject);
begin
  FDiskIgnore := True;
  ShowDisk('');
  if FView.CanFocus and Showing then FView.SetFocus;
end;

function TDiffMergePanel.JobStop(J: TDiffJob): THdStop;
begin
  Result :=
    function: Boolean
    begin
      Result := J.Cancel;
    end;
end;

function TDiffMergePanel.JobProgress(J: TDiffJob): THdProgress;
begin
  Result :=
    procedure(const ADone, ATotal: Int64)
    begin
      J.Done := ADone;
      J.Total := ATotal;
    end;
end;

procedure TDiffMergePanel.EditRules;
var
  R: TDiffRules;
begin
  R := FOpt.Rules;
  if EditDiffRules(Self, R) then SetRules(R);
end;

{ Como o filtro, as regras nao sao guardadas entre sessoes. }
procedure TDiffMergePanel.SetRules(const ARules: TDiffRules);
begin
  FOpt.Rules := ARules;
  if FModel.State <> hsIdle then Compare;
end;

{ --- log --- }

procedure TDiffMergePanel.LogBegin(const AFiles: string);
begin
  FOpTick := GetTickCount64;
  FOpFiles := AFiles;
end;

{ Operacao | resultado | tempo e velocidade | arquivos | detalhes }
procedure TDiffMergePanel.LogOp(const AName, AResult: string; const ABytes: Int64; const ADetail: string);
var
  T: string;
  Ms: UInt64;
  S: THdSide;
begin
  Ms := GetTickCount64 - FOpTick;
  T := AName + ' | ' + AResult + ' | ' + FormatFloat('0.00', Ms / 1000) + ' s';
  { Muito pouco para dizer a velocidade. }
  if (ABytes >= 10 * 1024 * 1024) and (Ms > 0) then
    T := T + ' (' + FormatFloat('#,##0', ABytes / 1048576 / Ms * 1000) + ' MB/s)';
  for S := hdLeft to hdRight do
    if Trim(FEdit[S].Text) <> '' then
      T := T + ' | ' + Trim(FEdit[S].Text) + ' (' + SizeText(Max(Int64(0),
        FileSizeOnDisk(Trim(FEdit[S].Text)))) + ')';
  if FOpFiles <> '' then T := T + ' | -> ' + FOpFiles;
  if ADetail <> '' then T := T + ' | ' + ADetail;
  { As marcas de direcao dos numeros so' servem na tela. }
  T := StringReplace(StringReplace(T, #$202A, '', [rfReplaceAll]), #$202C, '', [rfReplaceAll]);
  TFmLog.Add(T);
end;

procedure TDiffMergePanel.LogJob(AKind: TDiffJobKind; J: TDiffJob; const AName: string);
var
  T, D: string;
  S: THdSide;
begin
  if J.Error is EHdCancelled then T := TrText('FMx.Cancelled')
  else if Assigned(J.Error) then T := TrText('Error') + ': ' + J.Error.ClassName + ' ' + J.Error.Message
  else T := 'OK';
  D := '';
  case AKind of
    { O texto procurado e' conteudo: fica fora. }
    djFind: if (J.Error = nil) and (FFound = 0) then T := '0';
    djRule: if J.Error = nil then T := T + ' ' + Num(FRuleRows);
    djBase: if J.Error = nil then T := T + ' ' + Num(FBaseDone);
    djLines: if J.Error = nil then T := T + ' ' + Num(FExpLines);
    djCopy: if J.Error = nil then T := T + ' ' + Num(FCopyLines);
    djPatch: if J.Error = nil then T := T + ' ' + Num(FPatch.Hunks) + ' (+' + Num(FPatch.Added) + ' -' +
      Num(FPatch.Removed) + ')';
    djSave, djUndoSave, djRedoSave:
      for S := hdLeft to hdRight do
        if FJobSaved[S].Changed then
        begin
          if D <> '' then D := D + ', ';
          D := D + ExtractFileName(FModel.Info(S).Path);
          if FJobSaved[S].Blocks > 0 then D := D + ' ' + Num(FJobSaved[S].Blocks);
          if FJobSaved[S].BackupPath <> '' then D := D + ' (' + ExtractFileName(FJobSaved[S].BackupPath) + ')';
        end;
  end;
  LogOp(StringReplace(JobTitle(AKind), '...', '', []), T, 0, D);
end;

procedure TDiffMergePanel.LogCompare;
var
  T: string;
begin
  if not FCompareLog or (FModel.State = hsRunning) then Exit;
  FCompareLog := False;
  FOpFiles := '';
  case FModel.State of
    hsDone: T := Format(TrText('DiffX.Done: %s %s'), [Num(FModel.DiffTotal), Num(FModel.DiffLines)]);
    hsStopped: T := TrText('FMx.Cancelled') + ' ' + FormatFloat('0.0', FModel.Percent) + '%';
  else
    T := TrText('Error') + ': ' + FModel.Error;
  end;
  LogOp(TrText('DiffX.Compare'), T, FModel.BytesDone,
    FModel.Info(hdLeft).Enc + ' / ' + FModel.Info(hdRight).Enc);
end;

procedure TDiffMergePanel.LogClick(Sender: TObject);
begin
  FLogPop.Items.Clear;
  AddItem(FLogPop, TrText('FMx.LogView') + '...', cmLogView);
  AddItem(FLogPop, TrText('FMx.LogToFile'), cmLogFile, True, TFmLog.ToFile);
  AddItem(FLogPop, TrText('FMx.LogFolder'), cmLogFolder, FileExists(TFmLog.FilePath));
  AddItem(FLogPop, '-', 0);
  AddItem(FLogPop, TrText('FMx.LogClear'), cmLogClear, (TFmLog.Text <> '') or FileExists(TFmLog.FilePath));
  DropMenu(FLogPop, FLog);
end;

procedure TDiffMergePanel.ViewLog;
var
  F: Boolean;
begin
  F := TFmLog.ToFile;
  ShowFmLog(Self, F);
  if F = TFmLog.ToFile then Exit;
  TFmLog.ToFile := F;
  SavePrefs;
end;

procedure TDiffMergePanel.OpenLogFolder;
begin
  ShellExecute(0, 'open', 'explorer.exe', PChar('/select,"' + TFmLog.FilePath + '"'), nil, SW_SHOWNORMAL);
end;

{ --- por chave --- }

procedure TDiffMergePanel.KeyCompare;
var
  O: TKeyOptions;
  Head: TArray<string>;
begin
  try
    Head := THugeDiff.HeadLines(Trim(FEdit[hdLeft].Text), 50);
  except
    on E: Exception do
    begin
      ShowError(E);
      Exit;
    end;
  end;
  O := FKeyOpt;
  if EditKeyOptions(Self, Head, O) then StartKeyCompare(O);
end;

procedure TDiffMergePanel.StartKeyCompare(const AOpt: TKeyOptions);
begin
  if Assigned(FJob) or Running then Exit;
  FKeyOpt := AOpt;
  FKeyPanel.ShowResult(nil);
  try
    FKey.Start(ExpandFileName(Trim(FEdit[hdLeft].Text)), ExpandFileName(Trim(FEdit[hdRight].Text)), AOpt);
  except
    on E: Exception do
    begin
      SetKeyMode(False);
      ShowError(E);
      Exit;
    end;
  end;
  DiffPairAdd(FKey.Path(hdLeft), FKey.Path(hdRight));
  FKeyBusy := True;
  LogBegin('');
  FNote := '';
  ApplyLanguage;
end;

procedure TDiffMergePanel.KeyTick;

  procedure LogKey;
  var
    T: string;
  begin
    case FKey.State of
      hsDone:
        T := FKeyPanel.KindName(kkChanged) + ' ' + Num(FKey.Total(kkChanged)) + ', ' +
          FKeyPanel.KindName(kkOnlyLeft) + ' ' + Num(FKey.Total(kkOnlyLeft)) + ', ' +
          FKeyPanel.KindName(kkOnlyRight) + ' ' + Num(FKey.Total(kkOnlyRight));
      hsFailed: T := TrText('Error') + ': ' + FKey.Error;
    else
      T := TrText('FMx.Cancelled');
    end;
    if FKey.State = hsDone then
      LogOp(TrText('FMx.KeyCompare'), T, FKey.Info(hdLeft).Size + FKey.Info(hdRight).Size,
        Format('key=%s, passes=%d, temp=%s', [FKeyOpt.Key, 1 + Ord(FKey.TwoPass),
        SizeText(FKey.TempBytes)]))
    else
      LogOp(TrText('FMx.KeyCompare'), T, 0);
  end;

begin
  if FKey.State = hsRunning then
  begin
    UpdateStatus;
    Exit;
  end;
  FKey.WaitDone;
  FKeyBusy := False;
  if FKey.State = hsDone then
  begin
    FKeyPanel.ShowResult(FKey);
    SetKeyMode(True);
  end
  else
    SetKeyMode(False);
  ApplyLanguage;
  LogKey;
  if FKey.State <> hsFailed then Exit;
  if FKey.Error = '*longline*' then FastFileMsgWarn(TrText('DiffX.LongLine'))
  else if FKey.Error = '*changed*' then FastFileMsgWarn(TrText('Merge.FileChanged'))
  else if FKey.Error = '*space*' then FastFileMsgWarn(TrText('FMx.NoTempSpace'))
  else FastFileMsgError(FKey.Error);
end;

procedure TDiffMergePanel.SetKeyMode(AOn: Boolean);
begin
  if FKeyMode = AOn then Exit;
  FKeyMode := AOn;
  FView.Visible := not AOn;
  FKeyPanel.Visible := AOn;
  if not AOn then
  begin
    FKeyPanel.ShowResult(nil);
    FKey.CloseFiles;
  end;
  UpdateButtons;
  UpdateStatus;
  DoLayout;
end;

procedure TDiffMergePanel.KeyBack(Sender: TObject);
begin
  SetKeyMode(False);
end;

{ O registro na comparacao por linhas; se ela ainda nao foi feita, compara primeiro. }
procedure TDiffMergePanel.KeyGoto(ASide: THdSide; const ALine: Int64);
var
  L: Int64;
begin
  L := ALine;
  SetKeyMode(False);
  if (FModel.State in [hsDone, hsStopped]) and PathsMatch and (L <= FModel.EndLine(ASide)) then
  begin
    FView.Side := ASide;
    FView.GotoRow(FView.RowOfLine(ASide, L));
    if FView.CanFocus and Showing then FView.SetFocus;
    Exit;
  end;
  FGotoSide := ASide;
  FGotoLine := L;
  Compare;
end;

procedure TDiffMergePanel.KeyExport(Sender: TObject);
var
  D: TSaveDialog;
  Path: string;
  Kinds, Head: TArray<string>;
begin
  if Assigned(FJob) then Exit;
  D := TSaveDialog.Create(nil);
  try
    D.Options := D.Options + [ofOverwritePrompt];
    D.Filter := 'CSV (*.csv)|*.csv';
    D.DefaultExt := 'csv';
    D.FileName := ChangeFileExt(ExtractFileName(FKey.Path(hdLeft)), '') + '_diff';
    if not D.Execute then Exit;
    Path := ExpandFileName(D.FileName);
  finally
    D.Free;
  end;
  if SameText(Path, FKey.Path(hdLeft)) or SameText(Path, FKey.Path(hdRight)) then
  begin
    FastFileMsgWarn(TrText('ScriptRun.SameFile'));
    Exit;
  end;
  Kinds := [FKeyPanel.KindName(kkChanged), FKeyPanel.KindName(kkOnlyLeft), FKeyPanel.KindName(kkOnlyRight)];
  Head := [TrText('FMx.Col.Kind'), TrText('FMx.Col.Key'), TrText('FMx.Col.Column'), TrText('Left file'),
    TrText('Right file'), TrText('FMx.Col.LineL'), TrText('FMx.Col.LineR')];
  FNote := Path;
  { A lista e a exportacao leem os mesmos arquivos: a lista espera. }
  FKeyPanel.Enabled := False;
  StartJob(djKeyExport,
    procedure(J: TDiffJob)
    begin
      FKey.ExportCsv(Path, JobStop(J), JobProgress(J), Kinds, Head);
    end);
end;

{ --- mesclagem por regra, patch, tres arquivos e IA --- }

function TDiffMergePanel.PreviewRule(const ARule: THdMergeRule): string;
const
  cShow = 20;
  cMs = 2000;
var
  M: THdMarks;
  Rows, L: Int64;
  I: Integer;
  B: THdBlock;
  S: THdSide;
  T: TArray<RawByteString>;
  Plus: string;
  Rule: THdMergeRule;
begin
  Rule := ARule;
  FModel.MarksMaxMs := cMs;
  try
    RunUiWork(TrText('Searching...'),
      procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
      begin
        M := FModel.FindMarks(Rule,
          function: Boolean
          begin
            Result := ACancel();
          end, nil, Rows);
      end);
    if FModel.MarksCut then Plus := '+' else Plus := '';
    Result := Format(TrText('FMx.RuleFound: %s %s'), [Num(Rows) + Plus, Num(Length(M)) + Plus]);
    for I := 0 to Min(Length(M), cShow) - 1 do
    begin
      B := FModel.Blocks[M[I].Block];
      for S := hdLeft to hdRight do
      begin
        if M[I].First >= B.Count[S] then Continue;
        L := B.Line[S] + M[I].First;
        T := FModel.ReadLines(S, L, 1, 800);
        if Length(T) = 0 then Continue;
        if S = hdLeft then Plus := #$25C4' ' else Plus := #$25BA' ';
        Result := Result + #13#10 + Plus + Num(L) + ': ' + Copy(FModel.DecodeText(S, T[0]), 1, 200);
      end;
    end;
  finally
    FModel.MarksMaxMs := 0;
  end;
end;

procedure TDiffMergePanel.MergeByRule;
var
  R: THdMergeRule;
  T: THdTake;
begin
  if not FModel.Ready or Assigned(FJob) or not PathsMatch then Exit;
  R := FRule;
  T := FRuleTake;
  if EditMergeRule(Self, R, T, PreviewRule) then StartRule(R, T);
end;

procedure TDiffMergePanel.StartRule(const ARule: THdMergeRule; ATake: THdTake);
begin
  if not FModel.Ready or Assigned(FJob) or not PathsMatch then Exit;
  FRule := ARule;
  FRuleTake := ATake;
  StartJob(djRule,
    procedure(J: TDiffJob)
    var
      M: THdMarks;
    begin
      M := FModel.FindMarks(FRule, JobStop(J), JobProgress(J), FRuleRows);
      FModel.TakeMarks(M, FRuleTake);
    end);
end;

procedure TDiffMergePanel.PatchLeft;
var
  O: TOpenDialog;
  D: TSaveDialog;
  L, P: string;
begin
  if Assigned(FJob) or Running or not ConfirmDiscard then Exit;
  L := ExpandFileName(Trim(FEdit[hdLeft].Text));
  O := TOpenDialog.Create(nil);
  D := TSaveDialog.Create(nil);
  try
    O.Title := TrText('FMx.Patch');
    O.Options := O.Options + [ofFileMustExist, ofHideReadOnly];
    O.Filter := 'Patch (*.patch;*.diff)|*.patch;*.diff|*.*|*.*';
    O.InitialDir := ExtractFilePath(L);
    if not O.Execute then Exit;
    P := ExpandFileName(O.FileName);
    { O original nunca e' alterado: o resultado e' outro arquivo. }
    D.Options := D.Options + [ofOverwritePrompt];
    D.InitialDir := ExtractFilePath(L);
    D.FileName := ChangeFileExt(L, '') + '_patched' + ExtractFileExt(L);
    if not D.Execute then Exit;
    StartPatch(P, ExpandFileName(D.FileName));
  finally
    O.Free;
    D.Free;
  end;
end;

procedure TDiffMergePanel.StartPatch(const APatch, AOut: string);
var
  L, P, R: string;
begin
  L := ExpandFileName(Trim(FEdit[hdLeft].Text));
  P := APatch;
  R := AOut;
  if Assigned(FJob) or Running then Exit;
  if SameText(R, L) or SameText(R, P) then
  begin
    FastFileMsgWarn(TrText('ScriptRun.SameFile'));
    Exit;
  end;
  SetKeyMode(False);
  FModel.CloseViews;
  FNote := R;
  StartJob(djPatch,
    procedure(J: TDiffJob)
    begin
      FPatch := ApplyPatchFile(L, P, R, JobStop(J), JobProgress(J));
    end);
end;

procedure TDiffMergePanel.MergeBase;
var
  O: TOpenDialog;
begin
  O := TOpenDialog.Create(nil);
  try
    O.Title := TrText('FMx.BasePick');
    O.Options := O.Options + [ofFileMustExist, ofHideReadOnly];
    O.InitialDir := ExtractFilePath(FModel.Info(hdLeft).Path);
    if O.Execute then StartBase(ExpandFileName(O.FileName));
  finally
    O.Free;
  end;
end;

procedure TDiffMergePanel.StartBase(const ABase: string);
var
  P: string;
begin
  P := ABase;
  if not FModel.Ready or (FModel.State <> hsDone) or Assigned(FJob) or not PathsMatch then Exit;
  if SameText(P, FModel.Info(hdLeft).Path) or SameText(P, FModel.Info(hdRight).Path) then
  begin
    FastFileMsgWarn(TrText('DiffX.SameFile'));
    Exit;
  end;
  if not CloudReady([P]) then Exit;
  StartJob(djBase,
    procedure(J: TDiffJob)
    begin
      FBaseDone := FModel.Merge3(P, JobStop(J), JobProgress(J));
    end);
end;

{ Quantidades e algumas diferencas espalhadas pelo arquivo. Sem nomes de arquivo nem pastas. }
function TDiffMergePanel.AiText(AAnonymous: Boolean): string;
const
  cSamples = 30;
  cLines = 3;
  cChars = 240;
  cBefore = 60;       { texto igual antes da diferenca }
  cEdge = 200;        { lido a mais dos dois lados: um dado pessoal cortado nao seria reconhecido }
  cPeek = 64 * 1024;
  cUtf8 = 'UTF-8 (no BOM)';
  cNames: array[THdKind] of string = ('FMx.Legend.Changed', 'FMx.Legend.OnlyLeft', 'FMx.Legend.OnlyRight',
    'FMx.Legend.Moved', 'FMx.Legend.Conflict', 'FMx.Legend.Ignored', 'FMx.Legend.Pending');
var
  C: THdKindCounts;
  K: THdKind;
  I, N, Step, J: Integer;
  B: THdBlock;
  S: THdSide;
  T: array[THdSide] of TArray<string>;
  Raw: TArray<RawByteString>;
  E: TAnonEngine;
  X: string;
  Hit: Boolean;

  { Onde as duas linhas de um par deixam de ser iguais, com um pouco do que vem antes. }
  function FromCol(AIdx: Integer): Integer;
  var
    M: Integer;
  begin
    Result := 1;
    if (AIdx > High(T[hdLeft])) or (AIdx > High(T[hdRight])) then Exit;
    M := Min(Length(T[hdLeft][AIdx]), Length(T[hdRight][AIdx]));
    while (Result <= M) and (T[hdLeft][AIdx][Result] = T[hdRight][AIdx][Result]) do Inc(Result);
    if (Result <= M) or (Length(T[hdLeft][AIdx]) <> Length(T[hdRight][AIdx])) then
      Result := Max(1, Result - cBefore)
    else
      Result := 1;
    { O comeco da linha cabe inteiro com a diferenca. }
    if Result <= cChars - 2 * cBefore then Result := 1;
  end;

  function Piece(const V: string; AFrom: Integer): string;
  var
    Lead: Integer;
  begin
    Lead := Min(AFrom - 1, cEdge);
    Result := Copy(V, AFrom - Lead, Lead + cChars + cEdge);
    if Assigned(E) then
      Result := FileBytesToUnicodeText(AnonPreviewBytes(E, UnicodeTextToFileBytes(Result, cUtf8), 0, Hit), cUtf8);
    Result := Copy(Result, Lead + 1, cChars);
    if AFrom > 1 then Result := #$2026' ' + Result;
    if AFrom + cChars <= Length(V) then Result := Result + ' '#$2026;
  end;

begin
  C := FModel.KindCounts;
  Result := TrText('FMx.AiPrompt') + #13#10#13#10;
  for K := Low(THdKind) to High(THdKind) do
    if C[K] > 0 then Result := Result + '- ' + TrText(cNames[K]) + ': ' + Num(C[K]) + #13#10;
  E := nil;
  if AAnonymous then E := TAnonEngine.Create(AnonDefaultOptions, cUtf8);
  try
    Step := Max(1, FModel.Count div cSamples);
    I := 0;
    N := 0;
    while (I < FModel.Count) and (N < cSamples) do
    begin
      { O primeiro que conta a partir daqui. }
      while (I < FModel.Count) and FModel.Blocks[I].Trivial do Inc(I);
      if I >= FModel.Count then Break;
      B := FModel.Blocks[I];
      Inc(N);
      Result := Result + #13#10 + Format('[%s] %s / %s'#13#10, [TrText(cNames[B.Kind]),
        Num(B.Line[hdLeft]), Num(B.Line[hdRight])]);
      for S := hdLeft to hdRight do
      begin
        Raw := FModel.BlockHead(S, B, cLines, cPeek);
        SetLength(T[S], Length(Raw));
        for J := 0 to High(Raw) do T[S][J] := FModel.DecodeText(S, Raw[J]);
      end;
      for S := hdLeft to hdRight do
      begin
        for J := 0 to High(T[S]) do
        begin
          X := Piece(T[S][J], FromCol(J));
          if S = hdLeft then Result := Result + '- ' + X + #13#10 else Result := Result + '+ ' + X + #13#10;
        end;
        if B.Count[S] > cLines then
          Result := Result + '  (+' + Num(B.Count[S] - cLines) + ')'#13#10;
      end;
      Inc(I, Step);
    end;
  finally
    E.Free;
  end;
end;

procedure TDiffMergePanel.AskAi;
var
  T: string;
begin
  if not FModel.Ready or not Assigned(FOnAskAi) then Exit;
  if ConfirmAiText(Self, AiText, T) then FOnAskAi(T);
end;

{ --- exportar so' as diferencas e limpar --- }

procedure TDiffMergePanel.ExportLines;
var
  D: TSaveDialog;
  Path, Ext, P: string;
  O: TDxOptions;
  S: THdSide;
  Outs: TArray<string>;
begin
  if not FModel.Ready or Assigned(FJob) or not PathsMatch or (FModel.Count = 0) then Exit;
  O := FExpOpt;
  if not EditExport(Self, DxCount(FModel), HasPending, O) then Exit;
  FExpOpt := O;
  if O.Sides = [hdRight] then S := hdRight else S := hdLeft;
  { So' as linhas: o mesmo tipo de arquivo do original. }
  case O.Format of
    dfPlain: Ext := ExtractFileExt(FModel.Info(S).Path);
    dfCsv: Ext := '.csv';
  else
    Ext := '.txt';
  end;
  D := TSaveDialog.Create(nil);
  try
    { Com dois arquivos os nomes finais sao outros: a pergunta vem depois. }
    if not O.Split then D.Options := D.Options + [ofOverwritePrompt];
    if Ext <> '' then D.Filter := UpperCase(Copy(Ext, 2, MaxInt)) + ' (*' + Ext + ')|*' + Ext + '|*.*|*.*'
    else D.Filter := '*.*|*.*';
    D.DefaultExt := Copy(Ext, 2, MaxInt);
    D.FileName := ChangeFileExt(ExtractFileName(FModel.Info(S).Path), '') + '_diff';
    if not D.Execute then Exit;
    Path := ExpandFileName(D.FileName);
  finally
    D.Free;
  end;
  if O.Split then Outs := [DxSplitPath(Path, hdLeft), DxSplitPath(Path, hdRight)] else Outs := [Path];
  for P in Outs do
    if SameText(P, FModel.Info(hdLeft).Path) or SameText(P, FModel.Info(hdRight).Path) then
    begin
      FastFileMsgWarn(TrText('ScriptRun.SameFile'));
      Exit;
    end
    else if O.Split and FileExists(P) and
      not FastFileMsgYesNo(Format(TrText('MergeFiles.Join.OverwriteConfirm'), [P]), '', False) then Exit;
  StartExportLines(O, Path);
end;

procedure TDiffMergePanel.StartExportLines(const AOpt: TDxOptions; const AOut: string);
const
  cNames: array[THdKind] of string = ('FMx.Legend.Changed', 'FMx.Legend.OnlyLeft', 'FMx.Legend.OnlyRight',
    'FMx.Legend.Moved', 'FMx.Legend.Conflict', 'FMx.Legend.Ignored', 'FMx.Legend.Pending');
var
  O: TDxOptions;
  K: THdKind;
  Path: string;
begin
  if not FModel.Ready or Assigned(FJob) then Exit;
  O := AOpt;
  for K := Low(THdKind) to High(THdKind) do O.KindNames[K] := TrText(cNames[K]);
  O.HeadKind := TrText('FMx.Col.Kind');
  O.HeadLine[hdLeft] := TrText('FMx.Col.LineL');
  O.HeadLine[hdRight] := TrText('FMx.Col.LineR');
  O.HeadText[hdLeft] := TrText('Left file');
  O.HeadText[hdRight] := TrText('Right file');
  Path := AOut;
  FNote := Path;
  if O.Split and (O.Sides = [hdLeft, hdRight]) then
    FNote := DxSplitPath(Path, hdLeft) + ', ' + ExtractFileName(DxSplitPath(Path, hdRight));
  FExpLines := 0;
  StartJob(djLines,
    procedure(J: TDiffJob)
    begin
      FExpLines := DxExport(FModel, Path, O, JobStop(J), JobProgress(J));
    end);
end;

procedure TDiffMergePanel.ClearClick;
begin
  if Assigned(FJob) or not ConfirmDiscard then Exit;
  ClearAll;
end;

procedure TDiffMergePanel.ClearAll;
var
  S: THdSide;
begin
  FView.EndEdit(False);
  StopAll;
  SetKeyMode(False);
  { Os resultados por chave podem ocupar muita memoria. }
  FKeyPanel.ShowResult(nil);
  FreeAndNil(FKey);
  FKey := TKeyDiff.Create;
  FModel.Clear;
  { Logo em seguida: qualquer repintura usaria a posicao de blocos que nao existem mais. }
  FView.Reset;
  FView.Context := -1;
  FView.HideSeen := False;
  FCarry := nil;
  FCarryPending := False;
  FSessionVer := -1;
  FDiskIgnore := False;
  ShowDisk('');
  { O que so' valia para aqueles arquivos. }
  FKeyOpt := Default(TKeyOptions);
  FKeyOpt.Rules := TDiffRules.Default;
  FKeyOpt.Rules.Header := True;
  FRule := Default(THdMergeRule);
  FRule.Kinds := [hkChanged, hkOnlyLeft, hkOnlyRight, hkMoved];
  FRuleTake := htLeft;
  FExpOpt := TDxOptions.Default;
  FOpt.Rules := TDiffRules.Default;
  FOpt.Filter := '';
  FFindText := '';
  FNote := '';
  FFound := 0;
  FGotoLine := 0;
  FPlaceBack := False;
  FJumpFirst := False;
  FCompareLog := False;
  FDiscardOk := False;
  { Nao comparar sozinho ao voltar para a aba. }
  FAutoDone := True;
  FLastState := hsIdle;
  for S := hdLeft to hdRight do FEdit[S].Text := '';
  FView.Side := hdLeft;
  UpdateInfo;
  ApplyLanguage;
  if FEdit[hdLeft].CanFocus and Showing then FEdit[hdLeft].SetFocus;
end;

{ --- trabalhos em thread ------------------------------------------------------ }

procedure TDiffMergePanel.StartJob(AKind: TDiffJobKind; const AWork: TProc<TDiffJob>);
begin
  FJobKind := AKind;
  { Nestes, FNote e' o arquivo que vai ser criado. }
  if AKind in [djSaveCopy, djExport, djPatch, djKeyExport, djLines, djSesSave, djSesOpen] then LogBegin(FNote) else LogBegin('');
  FJobTick := GetTickCount;
  FJobShown := False;
  if AKind in [djSave, djUndoSave, djRedoSave] then FView.KeepPlace;
  FView.Busy := True;
  FJob := TDiffJob.Create(AWork);
  UpdateButtons;
  UpdateStatus;
  if FWaitAfterMs = 0 then JobWait;
end;

function TDiffMergePanel.JobTitle(AKind: TDiffJobKind): string;
begin
  case AKind of
    djFind: Result := TrText('BgLoad.Finding');
    djCopy: Result := TrText('Copy selection');
    djExport, djKeyExport, djLines: Result := TrText('Exporting lines to file...');
    djRule: Result := TrText('FMx.RuleMerge');
    djPatch: Result := TrText('FMx.Patch');
    djBase: Result := TrText('FMx.Base');
    djUndoSave: Result := TrText('FMx.UndoSave');
    djRedoSave: Result := TrText('FMx.RedoSave');
    djSesSave: Result := TrText('FMx.SesSave');
    djSesOpen: Result := TrText('FMx.SesOpen');
  else
    Result := TrText('Saving file...');
  end;
end;

{ Trabalho demorado: aviso de espera com porcentagem e Cancelar. }
procedure TDiffMergePanel.JobWait;
var
  Title, Detail: string;
  Cancel: Boolean;
  Pct: Double;
begin
  Title := '';
  if not FJobShown then
  begin
    if GetTickCount - FJobTick < FWaitAfterMs then Exit;
    FJobShown := True;
    FJobFocus := FView.Focused;
    Title := JobTitle(FJobKind);
    ApplyLanguage;   { o botao Comparar passa a ser Parar }
  end;
  if not Assigned(FOnWait) then Exit;
  Pct := 0;
  Detail := FormatFloat('0.0', Pct) + '%';
  if FJob.Total > 0 then
  begin
    Pct := Min(100.0, FJob.Done * 100 / FJob.Total);
    Detail := FormatFloat('0.0', Pct) + '%';
    { Nestes o total nao e' em bytes. }
    if not (FJobKind in [djRule, djKeyExport, djSesSave, djCopy]) then
      Detail := FormatFloat('0.0', Pct) + '%  '#$00B7'  ' + SizeText(FJob.Done) + ' / ' +
      SizeText(FJob.Total);
  end;
  Cancel := False;
  FOnWait(True, Title, Detail, Trunc(Pct), Cancel);
  if Cancel and Assigned(FJob) then FJob.Cancel := True;
end;

procedure TDiffMergePanel.JobWaitEnd;
var
  Cancel: Boolean;
begin
  if not FJobShown then Exit;
  FJobShown := False;
  ApplyLanguage;
  Cancel := False;
  if Assigned(FOnWait) then FOnWait(False, '', '', 0, Cancel);
  if FJobFocus and not (csDestroying in ComponentState) and Showing and FView.CanFocus then
    FView.SetFocus;
end;

procedure TDiffMergePanel.SaveSides(ALeft, ARight: Boolean);
var
  Which: THdSides;
  Bak, Ask, Some: Boolean;
  S: THdSide;
  I: Integer;
  Keep: array[THdSide] of Boolean;
begin
  if not FModel.Ready or Assigned(FJob) or not PathsMatch then Exit;
  Which := [];
  if ALeft and (FModel.PendingCount(hdLeft) > 0) then Include(Which, hdLeft);
  if ARight and (FModel.PendingCount(hdRight) > 0) then Include(Which, hdRight);
  if Which = [] then Exit;
  FModel.ClearSkips;
  if FReviewSave then
  begin
    Ask := True;
    if not ReviewChanges(Self, FModel, hdLeft in Which, hdRight in Which, Ask) then Exit;
    if not Ask then
    begin
      FReviewSave := False;
      SavePrefs;
    end;
    { Lado em que tudo ficou para depois: o arquivo nem e' tocado. }
    for S := hdLeft to hdRight do
    begin
      Some := False;
      if S in Which then
        for I in FModel.PendingBlocks(S) do
          if not FModel.Blocks[I].Skip[S] then
          begin
            Some := True;
            Break;
          end;
      if not Some then Exclude(Which, S);
    end;
  end;
  Bak := FBackup;
  for S := hdLeft to hdRight do Keep[S] := (S in Which) and KeepForUndo(S, Bak);
  FJobSaved[hdLeft] := Default(THdSaveResult);
  FJobSaved[hdRight] := Default(THdSaveResult);
  FReleased[hdLeft] := False;
  FReleased[hdRight] := False;
  StartJob(djSave,
    procedure(J: TDiffJob)
    var
      S: THdSide;
    begin
      for S := hdLeft to hdRight do
        if S in Which then
        begin
          FModel.KeepUndo := Keep[S];
          FJobSaved[S] := FModel.Save(S, '', Bak, JobStop(J), JobProgress(J), BeforeSwap(J, Which));
        end;
    end);
end;

{ Quem tiver o arquivo aberto na janela principal precisa solta'-lo antes da troca. }
function TDiffMergePanel.BeforeSwap(J: TDiffJob; AWhich: THdSides): TProc;
begin
  Result :=
    procedure
    begin
      TThread.Synchronize(J,
        procedure
        var
          Q: THdSide;
        begin
          for Q := hdLeft to hdRight do
            if (Q in AWhich) and not FJobSaved[Q].Changed and not FReleased[Q] then
            begin
              FReleased[Q] := True;
              if Assigned(FOnFile) then FOnFile(FModel.Info(Q).Path, 0);
            end;
        end);
    end;
end;

{ Guardar a versao anterior inteira ocupa disco: em arquivo grande, o usuario decide. }
function TDiffMergePanel.KeepForUndo(S: THdSide; ABackup: Boolean): Boolean;
var
  Need, Free: Int64;
  Dont: Boolean;
begin
  if not FUndoSaves then Exit(False);
  Need := FModel.SaveKeeps(S, ABackup);
  if Need < FAskKeepBytes then Exit(True);
  if FKeepBig <> 0 then Exit(FKeepBig = 1);
  if not VolumeFreeBytes(FModel.Info(S).Path, Free) then Free := 0;
  Dont := False;
  Result := FastFileMsgYesNoCheck(ExtractFileName(FModel.Info(S).Path) + #13#10#13#10 +
    Format(TrText('FMx.KeepAsk: %s %s'), [SizeText(Need), SizeText(Free)]), '',
    TrText('FMx.DontAsk'), Dont);
  if not Dont then Exit;
  if Result then FKeepBig := 1 else FKeepBig := 2;
  SavePrefs;
end;

{ Desfaz (ou refaz) a ultima gravacao: o arquivo no disco volta ao que era. }
procedure TDiffMergePanel.SaveBack(AUndo: Boolean);
var
  Path, T: string;
  Dont, Yes: Boolean;
  K: TDiffJobKind;
begin
  Path := FModel.UndoSavePath(AUndo);
  if (Path = '') or Assigned(FJob) or not PathsMatch then Exit;
  if FAskUndo then
  begin
    if AUndo then T := TrText('FMx.UndoSaveAsk') else T := TrText('FMx.RedoSaveAsk');
    Dont := False;
    Yes := FastFileMsgYesNoCheck(T + #13#10#13#10 + FastFileShortenPathForUi(Path, 90) + #13#10 +
      SizeText(FileSizeOnDisk(Path)), '', TrText('FMx.DontAsk'), Dont);
    if not Yes then Exit;
    if Dont then
    begin
      FAskUndo := False;
      SavePrefs;
    end;
  end;
  if SameText(FModel.Info(hdLeft).Path, Path) then FUndoSide := hdLeft else FUndoSide := hdRight;
  FJobSaved[hdLeft] := Default(THdSaveResult);
  FJobSaved[hdRight] := Default(THdSaveResult);
  FReleased[hdLeft] := False;
  FReleased[hdRight] := False;
  if AUndo then K := djUndoSave else K := djRedoSave;
  StartJob(K,
    procedure(J: TDiffJob)
    begin
      if AUndo then
        FJobSaved[FUndoSide] := FModel.UndoSave(JobStop(J), JobProgress(J), BeforeSwap(J, [FUndoSide]))
      else
        FJobSaved[FUndoSide] := FModel.RedoSave(JobStop(J), JobProgress(J), BeforeSwap(J, [FUndoSide]));
    end);
end;

{ Reabre na janela principal o arquivo solto ou gravado. }
procedure TDiffMergePanel.NotifyMain(S: THdSide);
begin
  if not Assigned(FOnFile) then Exit;
  if FReleased[S] or (FJobSaved[S].Changed and not FJobSaved[S].SameSize) then
    FOnFile(FModel.Info(S).Path, 1)
  else if FJobSaved[S].Changed then
    FOnFile(FModel.Info(S).Path, 2);
  FReleased[S] := False;
end;

procedure TDiffMergePanel.SaveCopy;
var
  D: TSaveDialog;
  S: THdSide;
  Path: string;
begin
  if not FModel.Ready or Assigned(FJob) then Exit;
  S := FView.Side;
  D := TSaveDialog.Create(nil);
  try
    D.Options := D.Options + [ofOverwritePrompt];
    D.FileName := FModel.Info(S).Path;
    if not D.Execute then Exit;
    Path := ExpandFileName(D.FileName);
  finally
    D.Free;
  end;
  if SameText(Path, FModel.Info(hdLeft).Path) or SameText(Path, FModel.Info(hdRight).Path) then
  begin
    FastFileMsgWarn(TrText('ScriptRun.SameFile'));
    Exit;
  end;
  FNote := Path;
  StartJob(djSaveCopy,
    procedure(J: TDiffJob)
    begin
      FModel.Save(S, Path, False,
        function: Boolean
        begin
          Result := J.Cancel;
        end,
        procedure(const ADone, ATotal: Int64)
        begin
          J.Done := ADone;
          J.Total := ATotal;
        end, nil);
    end);
end;

procedure TDiffMergePanel.ExportReport;
var
  D: TSaveDialog;
  Path: string;
  Html: Boolean;
begin
  if Running or Assigned(FJob) or (FModel.Count = 0) then Exit;
  D := TSaveDialog.Create(nil);
  try
    D.Options := D.Options + [ofOverwritePrompt];
    D.Filter := 'HTML (*.html)|*.html|Patch (*.patch)|*.patch';
    D.DefaultExt := 'html';
    D.FileName := ChangeFileExt(ExtractFileName(FModel.Info(hdLeft).Path), '') + '_diff';
    if not D.Execute then Exit;
    Path := ExpandFileName(D.FileName);
    Html := not SameText(ExtractFileExt(Path), '.patch') and not SameText(ExtractFileExt(Path), '.diff');
  finally
    D.Free;
  end;
  if SameText(Path, FModel.Info(hdLeft).Path) or SameText(Path, FModel.Info(hdRight).Path) then
  begin
    FastFileMsgWarn(TrText('ScriptRun.SameFile'));
    Exit;
  end;
  FNote := Path;
  StartJob(djExport,
    procedure(J: TDiffJob)
    begin
      FModel.ExportDiff(Path, Html,
        function: Boolean
        begin
          Result := J.Cancel;
        end,
        procedure(const ADone, ATotal: Int64)
        begin
          J.Done := ADone;
          J.Total := ATotal;
        end);
    end);
end;

procedure TDiffMergePanel.AskFind;
var
  T: string;
begin
  if (FView.Total = 0) or Running then Exit;
  T := FFindText;
  if not InputQuery(TrText('Search'), TrText('Type the text to search:'), T) or (T = '') then Exit;
  FFindText := T;
  FindNext(True);
end;

procedure TDiffMergePanel.FindNext(ADown: Boolean);
var
  R: TDvRow;
  From: Int64;
  S: THdSide;
begin
  if (FView.Total = 0) or Running or Assigned(FJob) then Exit;
  if FFindText = '' then
  begin
    AskFind;
    Exit;
  end;
  S := FView.Side;
  From := 1;
  if FView.Resolve(FView.Caret, R) then
  begin
    From := R.Line[S];
    { Linha fantasma: a proxima linha real deste lado. }
    if From = 0 then
      if R.Block >= 0 then
        From := FModel.Blocks[R.Block].Line[S] + FModel.Blocks[R.Block].Count[S]
      else
        From := 1
    else if ADown then
      Inc(From);
    if not ADown then Dec(From);
  end;
  if (From < 1) or (From > FModel.EndLine(S)) then
    if ADown then From := 1 else From := FModel.EndLine(S);
  FFindSide := S;
  FFindDown := ADown;
  StartJob(djFind,
    procedure(J: TDiffJob)
    begin
      { Do cursor ate' o fim e, se preciso, de volta do outro extremo. }
      FModel.FindText(FFindSide, FFindText, False, From, FFindDown, FFound,
        function: Boolean
        begin
          Result := J.Cancel;
        end, True,
        procedure(const ADone, ATotal: Int64)
        begin
          J.Done := ADone;
          J.Total := ATotal;
        end);
    end);
end;

procedure TDiffMergePanel.FinishJob;
var
  J: TDiffJob;
  K: TDiffJobKind;
  S: THdSide;
  Msg: string;
  Lossy: Int64;
begin
  J := FJob;
  K := FJobKind;
  FJob := nil;
  FJobKind := djNone;
  FView.Busy := False;
  FKeyPanel.Enabled := True;
  if K in [djSave, djUndoSave, djRedoSave] then FModel.ClearSkips;
  try
    J.WaitFor;
    JobWaitEnd;
    LogJob(K, J, FNote);
    Msg := '';
    if K in [djSave, djUndoSave, djRedoSave] then
    begin
      Lossy := 0;
      for S := hdLeft to hdRight do
      begin
        NotifyMain(S);
        if not FJobSaved[S].Changed then Continue;
        Inc(Lossy, FJobSaved[S].LossyLines);
        if FJobSaved[S].BackupPath <> '' then
          Msg := Format(TrText('DiffX.SavedBak: %s'), [FJobSaved[S].BackupPath])
        else if Msg = '' then
          Msg := Format(TrText('DiffX.Saved: %s'), [FModel.Info(S).Path]);
        if K = djUndoSave then Msg := Format(TrText('FMx.SaveUndone: %s'), [FModel.Info(S).Path])
        else if K = djRedoSave then Msg := Format(TrText('FMx.SaveRedone: %s'), [FModel.Info(S).Path]);
        if Assigned(FOnSaved) then FOnSaved(FModel.Info(S).Path);
      end;
      FNote := Msg;
      if FModel.NeedRecompare then FView.Sync else FView.BackToPlace(False);
      UpdateInfo;
      if Lossy > 0 then
        FastFileMsgWarn(Format(TrText('ScriptOut.Lossy'), [Num(Lossy)]));
      if FModel.NeedRecompare then
      begin
        { O que ficou por salvar volta depois da comparacao. }
        FCarryPending := (FModel.PendingCount(hdLeft) > 0) or (FModel.PendingCount(hdRight) > 0);
        FCarry := FModel.TakeDecisions(True);
        FModel.Start(FModel.Info(hdLeft).Path, FModel.Info(hdRight).Path, FOpt);
        FLastState := hsRunning;
        FView.Reset;
        FPlaceBack := True;
      end;
    end
    else if J.Error = nil then
      case K of
        djSaveCopy, djExport, djKeyExport: FNote := Format(TrText('DiffX.Saved: %s'), [FNote]);
        djSesSave:
          begin
            FNote := Format(TrText('DiffX.Saved: %s'), [FNote]);
            FSessionVer := FJobVer;
          end;
        djSesOpen: SessionLoaded;
        djCopy:
          begin
            if Assigned(FOnCopied) then FOnCopied(FCopyText)
            else ClipboardSetUnicodeText(FCopyText);
            if FCopyCut then FNote := Format(TrText('DiffX.CopyLimit: %d'), [FCopyLines]);
          end;
        djLines: FNote := Format(TrText('DiffX.Saved: %s'), [FNote]) + '   |   ' +
          Format(TrText('FMx.ExpLines: %s'), [Num(FExpLines)]);
        djFind:
          if FFound > 0 then
            FView.GotoRow(FView.RowOfLine(FFindSide, FFound))
          else
            FNote := Format(TrText('DiffX.NotFound: %s'), [FFindText]);
        djRule:
          begin
            FView.Sync;
            FNote := Format(TrText('FMx.RuleDone: %s'), [Num(FRuleRows)]);
          end;
        djBase:
          begin
            FView.Sync;
            FNote := Format(TrText('FMx.BaseDone: %s %s'), [Num(FBaseDone),
              Num(FModel.KindCounts[hkConflict])]);
            if FModel.KindCounts[hkConflict] > 0 then
            begin
              FView.GotoRow(0);
              FView.GotoKind(hkConflict);
            end;
          end;
        djPatch:
          begin
            Msg := Format(TrText('FMx.PatchDone: %s %s %s'), [Num(FPatch.Hunks), Num(FPatch.Added),
              Num(FPatch.Removed)]);
            if FPatch.Moved > 0 then
              Msg := Msg + ' ' + Format(TrText('FMx.PatchMoved: %s'), [Num(FPatch.Moved)]);
            FEdit[hdRight].Text := FNote;
          end;
      end
    else
      FNote := '';
    if Assigned(J.Error) and not (J.Error is EHdCancelled) then
      ShowError(J.Error);
  finally
    FCopyText := '';
    J.Free;
    ApplyLanguage;
  end;
  { O resultado do patch aparece ao lado do original. }
  if (K = djPatch) and (Msg <> '') then
  begin
    Compare;
    FNote := Msg;
    UpdateStatus;
  end;
end;

procedure TDiffMergePanel.ShowError(E: Exception);
begin
  if E is EHdBadSession then
    FastFileMsgWarn(TrText('FMx.SesBad'))
  else if E is EHdChanged then
    FastFileMsgWarn(TrText('Merge.FileChanged'))
  else if E is EHdUndoGone then
    FastFileMsgWarn(TrText('FMx.UndoGone'))
  else if E is EDiffRule then
  begin
    if E.Message = '' then FastFileMsgWarn(TrText('FMx.NoDelim'))
    else FastFileMsgWarn(Format(TrText('FMx.BadCols: %s'), [E.Message]));
  end
  else if E is EPatchMismatch then
    FastFileMsgWarn(Format(TrText('FMx.PatchMismatch: %s %s'), [Num(EPatchMismatch(E).Hunk),
      Num(EPatchMismatch(E).Line)]))
  else if E is EPatchFormat then
    FastFileMsgWarn(TrText('FMx.PatchBad'))
  else if E is EHdNoSpace then
    FastFileMsgWarn(Format(TrText('Merge.NoDiskSpace: %s %s'),
      [SizeText(EHdNoSpace(E).Needed), SizeText(EHdNoSpace(E).FreeBytes)]))
  else if E is EHdLineTooLong then
    FastFileMsgWarn(TrText('DiffX.LongLine'))
  else
    FastFileMsgError(Format(TrText('Merge.WriteFailed: %s'), [UserErrorText(E, 'FastMerge')]));
end;

{ --- outros comandos ----------------------------------------------------------- }

procedure TDiffMergePanel.AskGoto;
var
  T: string;
  N: Int64;
begin
  if FView.Total = 0 then Exit;
  T := '';
  if not InputQuery(TrText('Ir para linha'), TrText('Numero da linha (1..') +
    IntToStr(FModel.EndLine(FView.Side)) + '):', T) then Exit;
  N := StrToInt64Def(Trim(T), -1);
  if N < 1 then Exit;
  FView.GotoRow(FView.RowOfLine(FView.Side, Min(N, FModel.EndLine(FView.Side))));
end;

{ So' os trechos de linhas sao escolhidos aqui; ler e juntar o texto fica com a thread. }
procedure TDiffMergePanel.CopyText;
var
  Row, Stop, L: Int64;
  R: TDvRow;
  N, Max1, K: Integer;
  S: THdSide;
  Runs: TArray<THdPoint>;    { Line: primeira linha; Ofs: quantas }
  Eol: Boolean;
begin
  if not FView.HasSelection or Assigned(FJob) then Exit;
  Max1 := Min(cMaxCopyLines, PrefExportClipboardMaxLines);
  S := FView.Side;
  Row := FView.SelFirst;
  Stop := FView.SelLast;
  N := 0;
  K := 0;
  L := 0;
  Eol := True;
  while (Row <= Stop) and (N < Max1) do
  begin
    if not FView.Resolve(Row, R) then Break;
    if R.Line[S] > 0 then
    begin
      if (K > 0) and (L + 1 = R.Line[S]) then
        Inc(Runs[K - 1].Ofs)
      else
      begin
        if K >= Length(Runs) then SetLength(Runs, Max(16, K * 2));
        Runs[K].Line := R.Line[S];
        Runs[K].Ofs := 1;
        Inc(K);
      end;
      L := R.Line[S];
      Eol := Row < Stop;
      Inc(N);
      Inc(Row);
    end
    else if R.Kind = dvBlock then
      { O resto do bloco so' existe do outro lado: podem ser milhoes de linhas. }
      Row := Row - R.BlockRow + FModel.Blocks[R.Block].Rows
    else
      Inc(Row);
  end;
  SetLength(Runs, K);
  FCopyText := '';
  FCopyLines := 0;
  FCopyCut := Row <= Stop;
  StartJob(djCopy,
    procedure(J: TDiffJob)
    begin
      ReadCopy(J, S, Runs, N, Eol);
    end);
  { O caso comum acaba em poucos milissegundos: colar logo em seguida ja' funciona. }
  if WaitForSingleObject(FJob.Handle, cCopyWaitMs) = WAIT_OBJECT_0 then FinishJob;
end;

procedure TDiffMergePanel.ReadCopy(J: TDiffJob; S: THdSide; const ARuns: TArray<THdPoint>; ATotal: Integer;
  AEol: Boolean);
const
  cMaxLine = 1024 * 1024;
  cPageBytes = 4 * 1024 * 1024;
var
  B: TStringBuilder;
  T: TArray<RawByteString>;
  I, K, Page: Integer;
  L, Left, Bytes: Int64;
begin
  J.Total := ATotal;
  Page := 16;
  B := TStringBuilder.Create;
  try
    for I := 0 to High(ARuns) do
    begin
      L := ARuns[I].Line;
      Left := ARuns[I].Ofs;
      while Left > 0 do
      begin
        if J.Cancel then raise EHdCancelled.Create('stopped');
        T := FModel.ReadLines(S, L, Min(Left, Int64(Page)), cMaxLine);
        if Length(T) = 0 then Break;
        Bytes := 0;
        for K := 0 to High(T) do
        begin
          { A area de transferencia fica na memoria. }
          if (FCopyLines > 0) and (B.Length + Length(T[K]) > FCopyMaxChars) then
          begin
            FCopyCut := True;
            FCopyText := B.ToString;
            Exit;
          end;
          B.Append(FModel.DecodeText(S, T[K]));
          Inc(FCopyLines);
          Inc(Bytes, Length(T[K]));
          if AEol or (FCopyLines < ATotal) then B.Append(#13#10);
        end;
        { Linhas longas: poucas por vez, para o Cancelar responder. }
        Page := EnsureRange(cPageBytes div (Bytes div Length(T) + 1), 1, 1024);
        Inc(L, Length(T));
        Dec(Left, Length(T));
        J.Done := FCopyLines;
      end;
    end;
    FCopyText := B.ToString;
  finally
    B.Free;
  end;
end;

procedure TDiffMergePanel.SetFilter;
var
  T: string;
begin
  T := FOpt.Filter;
  if not InputQuery(TrText('Options'), TrText('DiffX.FilterPrompt'), T) or
     (T = FOpt.Filter) then Exit;
  if T <> '' then
    try
      TRegEx.IsMatch('', T);
    except
      on E: Exception do
      begin
        FastFileMsgWarn(Format(TrText('DiffX.FilterBad: %s'), [E.Message]));
        Exit;
      end;
    end;
  FOpt.Filter := T;
  SavePrefs;
  if FModel.State <> hsIdle then Compare;
end;

procedure TDiffMergePanel.UpdateButtons;
var
  B: TsSpeedButton;
  Ok, HasBlocks, Saves: Boolean;
begin
  HasBlocks := (FModel.Count > 0) and not FKeyMode;
  Ok := FModel.Ready and not Assigned(FJob) and not FKeyMode and not FKeyBusy and PathsMatch;
  Saves := not Running and not Assigned(FJob) and not FKeyMode and not FKeyBusy and PathsMatch;
  for B in FBtns do
    case B.Tag of
      cmPrev, cmNext, cmNavMenu: B.Enabled := HasBlocks;
      { Durante uma comparacao tambem: ela para. Os outros trabalhos se cancelam antes. }
      cmClear: B.Enabled := not Assigned(FJob) and ((FModel.State <> hsIdle) or FKeyMode or FKeyBusy or
        (FEdit[hdLeft].Text <> '') or (FEdit[hdRight].Text <> ''));
      cmToLeft, cmToRight, cmCopyMenu: B.Enabled := Ok and HasBlocks;
      cmUndo:
        begin
          B.Enabled := (Ok and FModel.CanUndo) or (Saves and FModel.CanUndoSave);
          if FModel.CanUndoSave then B.Hint := TrText('FMx.UndoSave') + ' (Ctrl+Z)'
          else B.Hint := TrText('Undo') + ' (Ctrl+Z)';
        end;
      cmRedo:
        begin
          B.Enabled := (Ok and FModel.CanRedo) or (Saves and FModel.CanRedoSave);
          if FModel.CanRedoSave then B.Hint := TrText('FMx.RedoSave') + ' (Ctrl+Y)'
          else B.Hint := TrText('Redo') + ' (Ctrl+Y)';
        end;
      cmSaveLeft: B.Enabled := Ok and (FModel.PendingCount(hdLeft) > 0);
      cmSaveRight: B.Enabled := Ok and (FModel.PendingCount(hdRight) > 0);
      cmFind, cmGoto, cmOnlyDiffs: B.Enabled := not FKeyMode and ((FView.Total > 0) or (B.Tag = cmOnlyDiffs));
      cmReport: B.Enabled := Ok and HasBlocks;
      cmSwap: B.Enabled := not Running and not Assigned(FJob) and not FKeyBusy and not FKeyMode;
      cmOptions, cmTools: B.Enabled := not Running and not Assigned(FJob) and not FKeyBusy;
    end;
end;

procedure TDiffMergePanel.UpdateStatus;
var
  T: string;
  Pos: Int64;
  L, R: Integer;

  procedure Add(const S: string);
  begin
    if S = '' then Exit;
    if T <> '' then T := T + '   |   ';
    T := T + S;
  end;

begin
  T := '';
  UpdateLegend;
  UpdatePosition;
  UpdateModified;
  if FKeyBusy then
    Add(TrText('FMx.KeyCompare') + ': ' + FormatFloat('0.0', FKey.Percent) + '%')
  else if FKeyMode then
    Add(TrText('FMx.KeyCompare'))
  else if Assigned(FJob) then
  begin
    if FJobKind = djFind then
      Add(TrText('Searching...') + ' ' +
        FormatFloat('0.0', FJob.Done * 100 / Max(Int64(1), FJob.Total)) + '%')
    else
      Add(Format(TrText('DiffX.Writing: %s'),
        [FormatFloat('0.0', FJob.Done * 100 / Max(Int64(1), FJob.Total))]));
  end
  else
    case FModel.State of
      hsRunning:
        Add(Format(TrText('DiffX.Running: %s %s %s %s'), [FormatFloat('0.0', FModel.Percent),
          SizeText(FModel.BytesDone), SizeText(FModel.BytesTotal), Num(FModel.DiffTotal)]));
      hsDone, hsStopped:
        begin
          if FModel.State = hsStopped then
            Add(Format(TrText('DiffX.Stopped: %s'), [FormatFloat('0.0', FModel.Percent)]));
          if FModel.DiffTotal = 0 then
          begin
            if FModel.State = hsDone then Add(TrText('DiffX.Equal'));
          end
          else
          begin
            Add(Format(TrText('DiffX.Done: %s %s'), [Num(FModel.DiffTotal), Num(FModel.DiffLines)]));
            Pos := FView.CurBlock;
            if Pos >= 0 then
              Add(Format(TrText('DiffX.Position: %s %s'), [Num(Pos + 1), Num(FModel.Count)]));
          end;
          L := FModel.PendingCount(hdLeft);
          R := FModel.PendingCount(hdRight);
          if (L > 0) or (R > 0) then
            Add(Format(TrText('DiffX.Pending: %d %d'), [L, R]));
          if FModel.SeenMarks > 0 then
            Add(Format(TrText('FMx.SeenCount: %s %s'), [Num(FModel.DoneCount), Num(FModel.SeenTotal)]));
          if FModel.Grouped then Add(TrText('DiffX.Grouped'));
        end;
    end;
  if not FKeyMode and not FKeyBusy and (FModel.State <> hsIdle) and FModel.Options.Rules.Active then
    Add(TrText('FMx.RulesOn'));
  if FModel.HasBase and not FKeyMode then
    Add(TrText('FMx.BaseLabel') + ' (B): ' + ExtractFileName(FModel.BasePath));
  if not Assigned(FJob) then Add(FNote);
  { Barra: comparacao (a tela continua livre) e trabalhos em andamento. }
  if FBar.Visible <> (Running or FJobShown or FKeyBusy) then
  begin
    FBar.Position := 0;
    FBar.Visible := Running or FJobShown or FKeyBusy;
    if FCancel.Focused and not FBar.Visible and FView.CanFocus then FView.SetFocus;
    FCancel.Visible := FBar.Visible;
    DoLayout;
  end;
  if FBar.Visible then
    if FKeyBusy then
      FBar.Position := Trunc(FKey.Percent * 10)
    else if Assigned(FJob) then
      FBar.Position := Trunc(FJob.Done * 1000.0 / Max(Int64(1), FJob.Total))
    else
      FBar.Position := Trunc(FModel.Percent * 10);
  { O que o botao sob o mouse faz, enquanto nada estiver em andamento. }
  if (FHover <> '') and not FBar.Visible then T := FHover;
  T := DvUiText(T);
  if FStatus.Caption <> T then
  begin
    FStatus.Caption := T;
    FStatus.Hint := T;
    FStatus.ShowHint := True;
  end;
end;

function TDiffMergePanel.ScrollAt(const APt: TPoint; ADelta: Integer): Boolean;
begin
  if FKeyMode then
  begin
    Result := FKeyPanel.HandleAllocated and PtInRect(FKeyPanel.ClientRect, FKeyPanel.ScreenToClient(APt));
    if Result then FKeyPanel.ScrollWheel(APt, ADelta);
    Exit;
  end;
  Result := FView.HandleAllocated and IsWindowVisible(FView.Handle) and
    PtInRect(FView.ClientRect, FView.ScreenToClient(APt));
  if Result then FView.ScrollWheel(ADelta);
end;

class function TDiffMergePanel.PrefsPath: string;
begin
  Result := PrefsFile;
  if Result = '' then Result := FastFileSettingsPath(DIFF_MERGE_PREFS_FILE);
end;

procedure TDiffMergePanel.LoadPrefs;
var
  Ini: TMemIniFile;
begin
  FBackup := False;
  FShowLegend := True;
  FGoFirst := False;
  FReviewSave := True;
  FUndoSaves := True;
  FAskUndo := True;
  FKeepBig := 0;
  try
    Ini := TMemIniFile.Create(PrefsPath, TEncoding.UTF8);
    try
      FOpt.White := THdWhite(EnsureRange(Ini.ReadInteger('Diff', 'White', 0), 0, 2));
      FOpt.IgnoreCase := Ini.ReadBool('Diff', 'IgnoreCase', False);
      FOpt.IgnoreEol := Ini.ReadBool('Diff', 'IgnoreEol', True);
      FOpt.IgnoreBlank := Ini.ReadBool('Diff', 'IgnoreBlank', False);
      FOpt.IgnoreNumbers := Ini.ReadBool('Diff', 'IgnoreNumbers', False);
      FBackup := Ini.ReadBool('Diff', 'Backup', False);
      FShowLegend := Ini.ReadBool('Diff', 'Legend', True);
      FGoFirst := Ini.ReadBool('Diff', 'GoFirst', False);
      FReviewSave := Ini.ReadBool('Diff', 'ReviewSave', True);
      FUndoSaves := Ini.ReadBool('Diff', 'UndoSaves', True);
      FAskUndo := Ini.ReadBool('Diff', 'AskUndo', True);
      FKeepBig := EnsureRange(Ini.ReadInteger('Diff', 'KeepBig', 0), 0, 2);
      TFmLog.ToFile := Ini.ReadBool('Diff', 'Log', False);
    finally
      Ini.Free;
    end;
  except
    { Sem preferencias gravadas: ficam os padroes. }
    on E: Exception do TAppLog.Silent('uDiffMergePanel.LoadPrefs', E);
  end;
  if not FileExists(PrefsPath) then SavePrefs;
end;

procedure TDiffMergePanel.SavePrefs;
var
  Ini: TMemIniFile;
begin
  { O filtro nao e' guardado: esquecido ligado, esconderia diferencas em outro arquivo. }
  try
    Ini := TMemIniFile.Create(PrefsPath, TEncoding.UTF8);
    try
      Ini.WriteInteger('Diff', 'White', Ord(FOpt.White));
      Ini.WriteBool('Diff', 'IgnoreCase', FOpt.IgnoreCase);
      Ini.WriteBool('Diff', 'IgnoreEol', FOpt.IgnoreEol);
      Ini.WriteBool('Diff', 'IgnoreBlank', FOpt.IgnoreBlank);
      Ini.WriteBool('Diff', 'IgnoreNumbers', FOpt.IgnoreNumbers);
      Ini.WriteBool('Diff', 'Backup', FBackup);
      Ini.WriteBool('Diff', 'Legend', FShowLegend);
      Ini.WriteBool('Diff', 'GoFirst', FGoFirst);
      Ini.WriteBool('Diff', 'ReviewSave', FReviewSave);
      Ini.WriteBool('Diff', 'UndoSaves', FUndoSaves);
      Ini.WriteBool('Diff', 'AskUndo', FAskUndo);
      Ini.WriteInteger('Diff', 'KeepBig', FKeepBig);
      Ini.WriteBool('Diff', 'Log', TFmLog.ToFile);
      Ini.UpdateFile;
    finally
      Ini.Free;
    end;
  except
    on E: Exception do TAppLog.Silent('uDiffMergePanel.SavePrefs', E);
  end;
end;

end.
