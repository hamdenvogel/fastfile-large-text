unit uDiffMergeView;

{ Os dois paineis do diff, desenhados juntos: mapa de posicao, numeros de linha, texto com a
  parte alterada realcada, linhas fantasma e o detalhe da linha atual. So' as linhas visiveis
  sao lidas do disco. Linha da tela -> bloco/linha: soma acumulada por bloco (FMap). }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, uHugeDiff;

type
  TDvKind = (dvEqual, dvBlock, dvGap);

  TDvRow = record
    Kind: TDvKind;
    Block: Integer;           { dvBlock }
    BlockRow: Int64;
    Line: array[THdSide] of Int64;   { 0 = nao existe deste lado }
    Hidden: Int64;            { dvGap: linhas iguais escondidas ou, com Block, as de um bloco revisado }
  end;

  TDvSpan = record
    A, B: Integer;            { [A, B) em caracteres }
  end;

  TDvCell = record
    Row: TDvRow;
    Text: array[THdSide] of string;
    Ghost: array[THdSide] of Boolean;
    Num: array[THdSide] of string;
    Marks: array[THdSide] of TArray<TDvSpan>;
    Trivial, Pending: Boolean;
    { Linha que sobra num bloco alterado (2 linhas trocadas por 3). }
    Extra: Boolean;
    Moved, Conflict: Boolean;
    Seen, Taken: Boolean;     { revisado; copiado de um lado para o outro }
    { 3 arquivos: a linha da base. }
    HasBase: Boolean;
    BaseText: string;
  end;

  TDvDropEvent = procedure(ASide: THdSide; const APath: string) of object;

  { Botoes entre os dois paineis, ao lado de cada diferenca; dgMap: a diferenca no mapa. }
  TDvGutter = (dgNone, dgLeft, dgDrop, dgSeen, dgRight, dgMap);
  TDvGutterEvent = procedure(ABlock: Integer; AAction: TDvGutter) of object;

  { AText: texto novo, se AChanged. AMove: -1/+1 para editar tambem a linha de cima/baixo. }
  TDvEditEvent = procedure(const AText: string; AChanged: Boolean; AMove: Integer) of object;

  { Editor sobre a propria linha. }
  TDvLineEdit = class(TEdit)
  private
    FDone: Boolean;
    FOld: string;
    FOnAccept: TDvEditEvent;
    procedure Finish(AAccept: Boolean; AMove: Integer);
    procedure CNKeyDown(var Msg: TWMKeyDown); message CN_KEYDOWN;
    procedure WMKillFocus(var Msg: TWMKillFocus); message WM_KILLFOCUS;
  end;

  TDiffMergeView = class(TCustomControl)
  private
    FEditor: TDvLineEdit;
    FModel: THugeDiff;
    FMap: TArray<Int64>;
    FMapCount: Integer;       { blocos ja' somados em FMap }
    FMapVersion: Integer;
    FTotal: Int64;
    FContext: Integer;
    FTop, FCaret, FAnchor: Int64;
    { KeepPlace: cursor, ancora e topo da tela. }
    FHeld: array[0..2] of Int64;
    FHeldPicked: Boolean;
    { Altura do cursor na tela. O comeco e o fim do arquivo podem nao deixar usa-la (FWantH); ela
      vale de novo na proxima gravacao ou desfazer, se ninguem andou ate' la'. }
    FHeldH, FWantH, FWantCaret, FWantTop: Int64;
    { Como BackToPlace deixou a tela: se nada mudou, o lugar guardado ainda e' o exato, mesmo
      que a linha tenha ficado escondida entre as iguais. }
    FBack: array[0..2] of Int64;
    FBackVersion: Integer;
    FHPos: Integer;
    FSide: THdSide;
    FCur: Integer;
    { False: ha' cursor, mas nenhuma linha ou diferenca selecionada (como o WinMerge ao abrir). }
    FPicked: Boolean;
    FCells: TArray<TDvCell>;
    FCellsTop: Int64;
    FCellsOk: Boolean;
    FDetail: TDvCell;
    FDetailRow: Int64;
    FLineH, FCharW, FNumW: Integer;
    FSplit: Double;
    FSplitting, FSelecting: Boolean;
    { Arraste no mapa: como a barra de rolagem, a tela acompanha o mouse. }
    FMapDrag, FMapMoved: Boolean;
    FMapDragY: Integer;
    FMapDragTop: Int64;
    { Linha da tela da diferenca desenhada em cada ponto do mapa; -1: nenhuma. }
    FMapMarks: TArray<Int64>;
    FBusy: Boolean;
    FBmp: TBitmap;
    FOnChange, FOnEditLine: TNotifyEvent;
    FOnKey: TKeyEvent;
    FOnDrop: TDvDropEvent;
    FHideSeen: Boolean;
    FHotBlock: Integer;
    FHot: TDvGutter;
    FOnGutter, FOnGutterHover: TDvGutterEvent;
    procedure SetHideSeen(AValue: Boolean);
    function HiddenBlock(I: Integer): Boolean;
    function BlockRows(I: Integer): Int64;
    function GutterCell: Integer;
    function GutterW: Integer;
    procedure SetHot(ABlock: Integer; AAction: TDvGutter);
    procedure CMMouseLeave(var Msg: TMessage); message CM_MOUSELEAVE;
    procedure PaintGutter(ACanvas: TCanvas);
    procedure Metrics;
    function MapW: Integer;
    function PaneRect(S: THdSide): TRect;
    function DetailRect: TRect;
    function VisibleRows: Integer;
    function GapLines(I: Integer): Int64;
    function GapRows(I: Integer; const ALines: Int64): Int64;
    procedure LoadCell(const ARow: Int64; var C: TDvCell);
    procedure LoadCells;
    procedure FillText(var ACells: TArray<TDvCell>);
    procedure LoadMarks(H: Integer);
    procedure UpdateBars;
    { Rola e desenha na hora, sem esperar o mouse parar. }
    procedure ScrollTo(const ATop: Int64);
    procedure Changed;
    procedure DrawCellText(const C: TDvCell; S: THdSide; const R: TRect; ABack, AMark: TColor);
    function RowScale: Int64;
    function RowAtY(Y: Integer): Int64;
    function SpotAt(const ARow: Int64): THdSpot;
    function RowOfSpot(const X: THdSpot): Int64;
    procedure SetContext(const Value: Integer);
    procedure WMGetDlgCode(var Msg: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure WMVScroll(var Msg: TWMVScroll); message WM_VSCROLL;
    procedure WMHScroll(var Msg: TWMHScroll); message WM_HSCROLL;
    procedure WMEraseBkgnd(var Msg: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;
    procedure WMSetFocus(var Msg: TWMSetFocus); message WM_SETFOCUS;
    procedure WMKillFocus(var Msg: TWMKillFocus); message WM_KILLFOCUS;
    procedure CMFontChanged(var Msg: TMessage); message CM_FONTCHANGED;
    { Antes dos atalhos do formulario principal (Ctrl+Z, F5, Alt+setas...). }
    procedure CNKeyDown(var Msg: TWMKeyDown); message CN_KEYDOWN;
    procedure CNSysKeyDown(var Msg: TWMSysKeyDown); message CN_SYSKEYDOWN;
    function HandleKey(var Msg: TWMKey): Boolean;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { Recalcula linhas da tela depois de mudancas no modelo. }
    procedure Sync;
    procedure Reset;
    { Mudou o que cada linha da tela mostra: refaz e fica no mesmo lugar. AKeepTop: sem rolar
      ate' o cursor. }
    procedure Remap(const AChange: TProc; AKeepTop: Boolean = False);
    { Antes de gravar e depois: o cursor continua na mesma diferenca, na mesma altura da tela.
      ACompared: os arquivos foram comparados de novo e so' os numeros das linhas valem. }
    procedure KeepPlace;
    procedure BackToPlace(ACompared: Boolean);
    function Resolve(const ARow: Int64; out R: TDvRow): Boolean;
    function RowOfBlock(I: Integer): Int64;
    function RowOfLine(S: THdSide; const ALine: Int64): Int64;
    procedure GotoRow(const ARow: Int64; ACenter: Boolean = True);
    { ADir: -1/+1 a partir do cursor; -2 primeira; 2 ultima. }
    function GotoDiff(ADir: Integer; ASkipSeen: Boolean = False): Boolean;
    { O botao entre os paineis neste ponto, e onde fica o de um bloco (vazio: fora da tela). }
    function GutterAt(X, Y: Integer; out ABlock: Integer): TDvGutter;
    function GutterRect(ABlock: Integer; AAction: TDvGutter): TRect;
    { A diferenca desenhada no mapa neste ponto ou logo ao lado; -1: nenhuma. }
    function MapRowAt(Y: Integer): Int64;
    procedure ScrollWheel(ADelta: Integer);
    { Abre o editor sobre a linha do cursor, no lado atual. }
    procedure BeginEdit(const AText: string; const AOnAccept: TDvEditEvent);
    procedure EndEdit(AAccept: Boolean);
    function Editing: Boolean;
    { Proximo bloco do tipo, depois do atual e, no fim, do comeco. }
    function GotoKind(AKind: THdKind): Boolean;
    { Bloco movido: vai para onde o mesmo texto esta' do outro lado. }
    function GotoMoved: Boolean;
    procedure SelectAll;
    procedure SelectRows(const AFrom, ATo: Int64);
    { O contrario de selecionar: nenhuma linha nem diferenca atual, sem sair do lugar. }
    procedure ClearSelection;
    function SelFirst: Int64;
    function SelLast: Int64;
    { Blocos tocados pela selecao. }
    function SelectedBlocks(out AFirst, ALast: TDvRow): Boolean;
    property Model: THugeDiff read FModel write FModel;
    property Context: Integer read FContext write SetContext;   { -1 = todas as linhas }
    { Blocos revisados viram uma linha so'. }
    property HideSeen: Boolean read FHideSeen write SetHideSeen;
    property OnGutter: TDvGutterEvent read FOnGutter write FOnGutter;
    property OnGutterHover: TDvGutterEvent read FOnGutterHover write FOnGutterHover;
    property Total: Int64 read FTotal;
    property Caret: Int64 read FCaret;
    property TopRow: Int64 read FTop;
    property Side: THdSide read FSide write FSide;
    property CurBlock: Integer read FCur;
    property HasSelection: Boolean read FPicked;
    { A linha do cursor, como aparece no rodape. }
    function DetailText(S: THdSide): string;
    { True: nao ler os arquivos (gravacao em andamento). }
    property Busy: Boolean read FBusy write FBusy;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnEditLine: TNotifyEvent read FOnEditLine write FOnEditLine;
    property OnCommandKey: TKeyEvent read FOnKey write FOnKey;
    property OnDropFile: TDvDropEvent read FOnDrop write FOnDrop;
    property Font;
    property PopupMenu;
    property Align;
  end;

const
  { Cores do WinMerge. }
  cDvDiff = TColor($0005CBEF);
  cDvWord = TColor($00ADE2F1);
  cDvSel = TColor($007477EF);
  cDvSelWord = TColor($00C0C0F0);
  cDvExtra = TColor($0082AAFF);
  cDvSelExtra = TColor($006C81C8);
  cDvGhost = TColor($00C0C0C0);
  cDvTrivial = TColor($00BFF2FB);
  cDvPending = TColor($00C8EFC8);
  { Do FastMerge: bloco movido e conflito entre tres arquivos. }
  cDvMoved = TColor($00FFDCBE);
  cDvConflict = TColor($00BE96FF);
  cDvSeen = TColor($00CCE0E6);

{ Trechos diferentes entre duas linhas: por palavra ou, dentro de uma palavra muito longa (dados
  de largura fixa), por caractere. }
procedure DvInlineDiff(const A, B: string; out MA, MB: TArray<TDvSpan>);
{ Frase da interface dentro de um controle que fica da esquerda para a direita. }
function DvUiText(const S: string): string;

implementation

uses
  System.Math, Winapi.ShellAPI, uI18n;

const
  cMaxText = 32 * 1024;
  cTab = 4;
  cMapWidth = 44;
  { Altura minima de uma diferenca no mapa. }
  cMapMark = 3;

function DvUiText(const S: string): string;
begin
  Result := S;
  if IsRtlLanguage(GetCurrentLanguage) and (S <> '') then
    Result := #$202B + S + #$202C;
end;

function DvExpand(const S: string): string;
var
  I, O, K: Integer;
begin
  O := 0;
  for I := 1 to Length(S) do
    if S[I] = #9 then Inc(O, cTab) else Inc(O);
  SetLength(Result, O);
  O := 0;
  for I := 1 to Length(S) do
    if S[I] = #9 then
    begin
      K := cTab - O mod cTab;
      while K > 0 do
      begin
        Inc(O);
        Result[O] := ' ';
        Dec(K);
      end;
    end
    else
    begin
      Inc(O);
      if S[I] < ' ' then Result[O] := #$00B7 else Result[O] := S[I];
    end;
  SetLength(Result, O);
end;

procedure DvInlineDiff(const A, B: string; out MA, MB: TArray<TDvSpan>);
const
  cMaxTok = 300;
  cLongWord = 24;
  { Iguais por acaso entre dois caracteres trocados: um trecho so'. }
  cJoin = 2;
type
  TTok = record
    P, N: Integer;
  end;
var
  Pre, Suf, LA, LB, I, J, NA, NB: Integer;
  TA, TB: TArray<TTok>;
  L: TArray<TArray<Word>>;
  Long: Boolean;

  { A palavra que passa por P (ou encosta nele) e' longa. }
  function InLongWord(const S: string; P: Integer): Boolean;
  var
    F, T: Integer;
  begin
    F := P;
    while (F >= 1) and (F <= Length(S)) and (P - F <= cLongWord) and IsCharAlphaNumericW(S[F]) do Dec(F);
    T := P + 1;
    while (T <= Length(S)) and (T - P <= cLongWord) and IsCharAlphaNumericW(S[T]) do Inc(T);
    Result := T - F - 1 > cLongWord;
  end;

  function Tokens(const S: string; AFrom, ATo: Integer; out N: Integer): TArray<TTok>;
  var
    P, Q: Integer;
  begin
    SetLength(Result, 64);
    N := 0;
    P := AFrom;
    while P <= ATo do
    begin
      Q := P;
      if IsCharAlphaNumericW(S[P]) then
        while (Q < ATo) and IsCharAlphaNumericW(S[Q + 1]) do Inc(Q);
      if N >= Length(Result) then SetLength(Result, N * 2);
      Result[N].P := P;
      Result[N].N := Q - P + 1;
      Inc(N);
      P := Q + 1;
    end;
  end;

  function Same(I, J: Integer): Boolean;
  begin
    Result := (TA[I].N = TB[J].N) and
      CompareMem(@A[TA[I].P], @B[TB[J].P], TA[I].N * SizeOf(Char));
  end;

  procedure Mark(var M: TArray<TDvSpan>; P, N: Integer);
  begin
    if N <= 0 then Exit;
    if (M <> nil) and (M[High(M)].B = P - 1) then
      Inc(M[High(M)].B, N)
    else
    begin
      SetLength(M, Length(M) + 1);
      M[High(M)].A := P - 1;
      M[High(M)].B := P - 1 + N;
    end;
  end;

begin
  MA := nil;
  MB := nil;
  LA := Length(A);
  LB := Length(B);
  Pre := 0;
  while (Pre < LA) and (Pre < LB) and (A[Pre + 1] = B[Pre + 1]) do Inc(Pre);
  if (Pre = LA) and (Pre = LB) then Exit;
  Suf := 0;
  while (Suf < LA - Pre) and (Suf < LB - Pre) and (A[LA - Suf] = B[LB - Suf]) do Inc(Suf);
  { Recuar ate' o comeco/fim da palavra: 100 x 200 marca o numero, nao um digito. }
  Long := InLongWord(A, Pre) or InLongWord(B, Pre) or InLongWord(A, LA - Suf) or InLongWord(B, LB - Suf);
  if Long and (LA = LB) then
  begin
    { Campos trocados no lugar: as posicoes se correspondem. Dentro da mesma palavra vale um
      trecho so', da primeira 'a ultima troca, como no WinMerge. }
    I := Pre + 1;
    while I <= LA - Suf do
    begin
      J := I;
      NA := I;
      NB := I;                 { ate' aqui a palavra nao acabou }
      while (J <= LA - Suf) and ((J - NA <= cJoin + 1) or (NB = J)) do
      begin
        if A[J] <> B[J] then NA := J;
        if (NB = J) and IsCharAlphaNumericW(A[J]) and IsCharAlphaNumericW(B[J]) then Inc(NB);
        Inc(J);
      end;
      Mark(MA, I, NA - I + 1);
      Mark(MB, I, NA - I + 1);
      I := NA + 1;
      while (I <= LA - Suf) and (A[I] = B[I]) do Inc(I);
    end;
    Exit;
  end;
  while not Long and (Pre > 0) and IsCharAlphaNumericW(A[Pre]) and
    ((Pre < LA) and IsCharAlphaNumericW(A[Pre + 1]) or
     (Pre < LB) and IsCharAlphaNumericW(B[Pre + 1])) do Dec(Pre);
  while not Long and (Suf > 0) and IsCharAlphaNumericW(A[LA - Suf + 1]) and
    ((LA - Suf > Pre) and IsCharAlphaNumericW(A[LA - Suf]) or
     (LB - Suf > Pre) and IsCharAlphaNumericW(B[LB - Suf])) do Dec(Suf);
  TA := Tokens(A, Pre + 1, LA - Suf, NA);
  TB := Tokens(B, Pre + 1, LB - Suf, NB);
  if (NA = 0) or (NB = 0) or (NA > cMaxTok) or (NB > cMaxTok) then
  begin
    Mark(MA, Pre + 1, LA - Suf - Pre);
    Mark(MB, Pre + 1, LB - Suf - Pre);
    Exit;
  end;
  SetLength(L, NA + 1, NB + 1);
  for I := NA - 1 downto 0 do
    for J := NB - 1 downto 0 do
      if Same(I, J) then
        L[I][J] := L[I + 1][J + 1] + 1
      else
        L[I][J] := Max(L[I + 1][J], L[I][J + 1]);
  I := 0;
  J := 0;
  while (I < NA) or (J < NB) do
    if (I < NA) and (J < NB) and Same(I, J) then
    begin
      Inc(I);
      Inc(J);
    end
    else if (J >= NB) or ((I < NA) and (L[I + 1][J] >= L[I][J + 1])) then
    begin
      Mark(MA, TA[I].P, TA[I].N);
      Inc(I);
    end
    else
    begin
      Mark(MB, TB[J].P, TB[J].N);
      Inc(J);
    end;
end;

{ TDiffMergeView }

constructor TDiffMergeView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque, csClickEvents, csDoubleClicks, csCaptureMouse];
  TabStop := True;
  FBmp := TBitmap.Create;
  FContext := -1;
  FSplit := 0.5;
  FCur := -1;
  FMapVersion := -1;
  FDetailRow := -1;
  FHotBlock := -1;
  ParentFont := False;
  Font.Name := 'Consolas';
  Font.Size := 9;
end;

destructor TDiffMergeView.Destroy;
begin
  FBmp.Free;
  inherited;
end;

{ TDvLineEdit }

procedure TDvLineEdit.Finish(AAccept: Boolean; AMove: Integer);
var
  Ev: TDvEditEvent;
  T: string;
  V: TWinControl;
begin
  if FDone or (csDestroying in ComponentState) or (Parent = nil) then Exit;
  FDone := True;
  Ev := FOnAccept;
  T := Text;
  AAccept := AAccept and (T <> FOld);
  V := Parent;
  if Focused and V.CanFocus then V.SetFocus;
  Hide;
  if Assigned(Ev) and (AAccept or (AMove <> 0)) then
    Ev(T, AAccept, AMove);
end;

{ Sem os atalhos do programa: aqui Ctrl+Z, Del e setas sao do texto. }
procedure TDvLineEdit.CNKeyDown(var Msg: TWMKeyDown);
begin
  Msg.Result := 1;
  case Msg.CharCode of
    VK_RETURN: Finish(True, 0);
    VK_ESCAPE: Finish(False, 0);
    VK_UP: Finish(True, -1);
    VK_DOWN: Finish(True, 1);
    VK_TAB: ;
    Ord('A'):
      if GetKeyState(VK_CONTROL) < 0 then SelectAll else Msg.Result := 0;
  else
    Msg.Result := 0;
  end;
end;

procedure TDvLineEdit.WMKillFocus(var Msg: TWMKillFocus);
begin
  inherited;
  Finish(True, 0);
end;

procedure TDiffMergeView.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or WS_VSCROLL or WS_HSCROLL or WS_CLIPCHILDREN;
  Params.WindowClass.style := Params.WindowClass.style and not (CS_HREDRAW or CS_VREDRAW);
end;

procedure TDiffMergeView.CreateWnd;
begin
  inherited;
  DragAcceptFiles(Handle, True);
  UpdateBars;
end;

{ Um arquivo solto vai para o lado em que caiu; dois vao um para cada lado. }
procedure TDiffMergeView.WMDropFiles(var Msg: TWMDropFiles);
var
  P: TPoint;
  N: Integer;
  S: THdSide;

  function Name(I: Integer): string;
  begin
    SetLength(Result, DragQueryFile(Msg.Drop, I, nil, 0));
    if Result <> '' then DragQueryFile(Msg.Drop, I, PChar(Result), Length(Result) + 1);
  end;

begin
  try
    N := DragQueryFile(Msg.Drop, $FFFFFFFF, nil, 0);
    DragQueryPoint(Msg.Drop, P);
    if P.X < PaneRect(hdRight).Left then S := hdLeft else S := hdRight;
    if not Assigned(FOnDrop) or (N = 0) then Exit;
    if N >= 2 then
    begin
      FOnDrop(hdLeft, Name(0));
      FOnDrop(hdRight, Name(1));
    end
    else
      FOnDrop(S, Name(0));
  finally
    DragFinish(Msg.Drop);
  end;
  Msg.Result := 0;
end;

procedure TDiffMergeView.Metrics;
var
  Digits: Integer;
  Mx: Int64;
begin
  FBmp.Canvas.Font.Assign(Font);
  FLineH := Max(8, FBmp.Canvas.TextHeight('Wg') + 2);
  FCharW := Max(4, FBmp.Canvas.TextWidth('0'));
  Mx := 9999;
  if Assigned(FModel) then
    Mx := Max(Mx, Max(FModel.EndLine(hdLeft), FModel.EndLine(hdRight)));
  Digits := Length(IntToStr(Mx));
  FNumW := (Digits + 2) * FCharW;
end;

function TDiffMergeView.Editing: Boolean;
begin
  Result := Assigned(FEditor) and not FEditor.FDone;
end;

procedure TDiffMergeView.EndEdit(AAccept: Boolean);
begin
  if Editing then FEditor.Finish(AAccept, 0);
end;

procedure TDiffMergeView.BeginEdit(const AText: string; const AOnAccept: TDvEditEvent);
var
  P: TRect;
begin
  EndEdit(True);
  GotoRow(FCaret, False);
  P := PaneRect(FSide);
  { Um so' campo, escondido entre usos: pode reabrir de dentro de uma tecla dele mesmo. }
  if not Assigned(FEditor) then
  begin
    FEditor := TDvLineEdit.Create(Self);
    FEditor.FDone := True;
    FEditor.Visible := False;
    FEditor.Parent := Self;
  end;
  FEditor.BiDiMode := bdLeftToRight;
  FEditor.Font := Font;
  FEditor.AutoSize := False;
  FEditor.BorderStyle := bsNone;
  FEditor.Color := clInfoBk;
  FEditor.MaxLength := 0;
  FEditor.FOld := AText;
  FEditor.Text := AText;
  { O controle nativo pode nao aceitar algum caractere: comparar com o que ele mostra. }
  FEditor.FOld := FEditor.Text;
  FEditor.FOnAccept := AOnAccept;
  FEditor.SetBounds(P.Left + FNumW, Integer(FCaret - FTop) * FLineH, Max(20, P.Right - P.Left - FNumW), FLineH);
  FEditor.FDone := False;
  FEditor.Show;
  if FEditor.CanFocus then FEditor.SetFocus;
  FEditor.SelStart := 0;
end;

function TDiffMergeView.GotoKind(AKind: THdKind): Boolean;
var
  I, N, From: Integer;
  Lo, Hi, Mid: Integer;
begin
  Result := False;
  if not Assigned(FModel) or (FMapCount = 0) then Exit;
  From := FCur;
  if From < 0 then
  begin
    { Fora de um bloco: a partir do primeiro depois do cursor. }
    Lo := 0;
    Hi := FMapCount;
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if FMap[Mid + 1] <= FCaret then Lo := Mid + 1 else Hi := Mid;
    end;
    From := Lo - 1;
  end;
  I := -1;
  FModel.Lock;
  try
    for N := 1 to FMapCount do
    begin
      Mid := (From + N) mod FMapCount;
      if (FModel.Blocks[Mid].Kind = AKind) and not HiddenBlock(Mid) then
      begin
        I := Mid;
        Break;
      end;
    end;
  finally
    FModel.Unlock;
  end;
  Result := I >= 0;
  if Result then GotoRow(RowOfBlock(I));
end;

function TDiffMergeView.GotoMoved: Boolean;
var
  R: TDvRow;
  B: THdBlock;
  S: THdSide;
begin
  Result := False;
  if not Resolve(FCaret, R) or (R.Kind <> dvBlock) then Exit;
  FModel.Lock;
  B := FModel.Blocks[R.Block];
  FModel.Unlock;
  if B.Moved <= 0 then Exit;
  if B.Count[hdLeft] > 0 then S := hdRight else S := hdLeft;
  FSide := S;
  GotoRow(RowOfLine(S, B.Moved + R.BlockRow));
  Result := True;
end;

function TDiffMergeView.MapW: Integer;
begin
  Result := cMapWidth;
end;

function TDiffMergeView.DetailRect: TRect;
begin
  { Com tres arquivos, a linha da base vai entre as duas. }
  if Assigned(FModel) and FModel.HasBase then
    Result := Rect(0, Max(0, ClientHeight - 3 * FLineH - 9), ClientWidth, ClientHeight)
  else
    Result := Rect(0, Max(0, ClientHeight - 2 * FLineH - 8), ClientWidth, ClientHeight);
end;

function TDiffMergeView.PaneRect(S: THdSide): TRect;
var
  W, L: Integer;
begin
  W := Max(100, ClientWidth - MapW);
  L := Round(W * FSplit);
  if S = hdLeft then
    Result := Rect(MapW, 0, MapW + L - GutterW div 2, DetailRect.Top)
  else
    Result := Rect(MapW + L - GutterW div 2 + GutterW, 0, ClientWidth, DetailRect.Top);
end;

{ --- entre os paineis --- }

function TDiffMergeView.GutterCell: Integer;
begin
  Result := EnsureRange(FLineH, 14, 32);
end;

function TDiffMergeView.GutterW: Integer;
begin
  Result := 3 * GutterCell + 4;
end;

{ Os botoes ficam na primeira linha visivel de cada bloco. }
function TDiffMergeView.GutterRect(ABlock: Integer; AAction: TDvGutter): TRect;
var
  I, K: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  if (AAction = dgNone) or not Assigned(FModel) or not FModel.Ready then Exit;
  for I := 0 to High(FCells) do
    if (FCells[I].Row.Block = ABlock) and (FCells[I].Row.Hidden >= 0) then
    begin
      if (I + 1) * FLineH > DetailRect.Top then Exit;
      if FCells[I].Row.Kind = dvGap then
      begin
        if AAction <> dgSeen then Exit;
      end
      else if FCells[I].Taken then
      begin
        if AAction <> dgDrop then Exit;
      end
      else if (AAction = dgDrop) or (AAction = dgSeen) and FCells[I].Trivial then Exit;
      K := 1;
      if AAction = dgLeft then K := 0 else if AAction = dgRight then K := 2;
      Result.Left := PaneRect(hdLeft).Right + 2 + K * GutterCell;
      Result.Top := I * FLineH;
      Result.Right := Result.Left + GutterCell;
      Result.Bottom := Result.Top + FLineH;
      Exit;
    end;
end;

function TDiffMergeView.GutterAt(X, Y: Integer; out ABlock: Integer): TDvGutter;
var
  I: Integer;
  G: TDvGutter;
begin
  Result := dgNone;
  ABlock := -1;
  if (X < PaneRect(hdLeft).Right) or (X >= PaneRect(hdRight).Left) or (Y < 0) or (Y >= DetailRect.Top) then Exit;
  I := Y div Max(1, FLineH);
  if (I > High(FCells)) or (FCells[I].Row.Block < 0) then Exit;
  for G := dgLeft to dgRight do
    if PtInRect(GutterRect(FCells[I].Row.Block, G), Point(X, Y)) then
    begin
      ABlock := FCells[I].Row.Block;
      Exit(G);
    end;
end;

procedure TDiffMergeView.SetHot(ABlock: Integer; AAction: TDvGutter);
begin
  if AAction = dgNone then ABlock := -1;
  if (ABlock = FHotBlock) and (AAction = FHot) then Exit;
  FHotBlock := ABlock;
  FHot := AAction;
  Invalidate;
  if Assigned(FOnGutterHover) then FOnGutterHover(ABlock, AAction);
end;

procedure TDiffMergeView.CMMouseLeave(var Msg: TMessage);
begin
  inherited;
  SetHot(-1, dgNone);
end;

procedure TDiffMergeView.PaintGutter(ACanvas: TCanvas);
var
  Area, R: TRect;
  I, Last, X, Y, D: Integer;
  G: TDvGutter;
begin
  Area := Rect(PaneRect(hdLeft).Right, 0, PaneRect(hdRight).Left, DetailRect.Top);
  ACanvas.Brush.Color := clBtnFace;
  ACanvas.FillRect(Area);
  ACanvas.Brush.Color := clBtnShadow;
  ACanvas.FillRect(Rect(Area.Left, Area.Top, Area.Left + 1, Area.Bottom));
  ACanvas.FillRect(Rect(Area.Right - 1, Area.Top, Area.Right, Area.Bottom));
  Last := -1;
  for I := 0 to High(FCells) do
  begin
    if (FCells[I].Row.Block < 0) or (FCells[I].Row.Block = Last) then Continue;
    Last := FCells[I].Row.Block;
    for G := dgLeft to dgRight do
    begin
      R := GutterRect(Last, G);
      if R.Right <= R.Left then Continue;
      if (FHotBlock = Last) and (FHot = G) then
      begin
        ACanvas.Brush.Color := clWhite;
        ACanvas.Pen.Color := clBtnShadow;
        ACanvas.Pen.Width := 1;
        ACanvas.Rectangle(R);
      end;
      { Desenhado, e nao letra: igual em qualquer fonte. }
      X := (R.Left + R.Right) div 2;
      Y := (R.Top + R.Bottom) div 2;
      D := Max(3, GutterCell div 4);
      case G of
        dgLeft, dgRight:
          begin
            ACanvas.Brush.Color := $00B06000;
            ACanvas.Pen.Color := $00B06000;
            if G = dgLeft then ACanvas.Polygon([Point(X + D, Y - D), Point(X + D, Y + D), Point(X - D, Y)])
            else ACanvas.Polygon([Point(X - D, Y - D), Point(X - D, Y + D), Point(X + D, Y)]);
          end;
        dgDrop, dgSeen:
          begin
            ACanvas.Pen.Width := Max(2, GutterCell div 9);
            if G = dgDrop then
            begin
              ACanvas.Pen.Color := $003030C0;
              ACanvas.MoveTo(X - D, Y - D);
              ACanvas.LineTo(X + D, Y + D);
              ACanvas.MoveTo(X + D, Y - D);
              ACanvas.LineTo(X - D, Y + D);
            end
            else
            begin
              if FCells[I].Seen then ACanvas.Pen.Color := $00308030 else ACanvas.Pen.Color := $00B8B8B8;
              ACanvas.MoveTo(X - D, Y);
              ACanvas.LineTo(X - D div 3, Y + D - 1);
              ACanvas.LineTo(X + D, Y - D + 1);
            end;
            ACanvas.Pen.Width := 1;
          end;
      end;
    end;
  end;
end;

{ --- blocos revisados --- }

function TDiffMergeView.HiddenBlock(I: Integer): Boolean;
begin
  Result := FHideSeen and FModel.Blocks[I].Seen;
end;

function TDiffMergeView.BlockRows(I: Integer): Int64;
begin
  if HiddenBlock(I) then Result := 1 else Result := FModel.Blocks[I].Rows;
end;

procedure TDiffMergeView.SetHideSeen(AValue: Boolean);
begin
  if AValue = FHideSeen then Exit;
  Remap(
    procedure
    begin
      FHideSeen := AValue;
    end);
end;

function TDiffMergeView.VisibleRows: Integer;
begin
  if FLineH = 0 then Metrics;
  Result := Max(1, DetailRect.Top div FLineH);
end;

{ Linhas iguais antes do bloco I (I = Count: depois do ultimo). Chamar com Lock. }
function TDiffMergeView.GapLines(I: Integer): Int64;
var
  First, Next: Int64;
begin
  if I = 0 then First := 1
  else First := FModel.Blocks[I - 1].Line[hdLeft] + FModel.Blocks[I - 1].Count[hdLeft];
  if I < FModel.Count then Next := FModel.Blocks[I].Line[hdLeft]
  else Next := FModel.EndLine(hdLeft) + 1;
  Result := Max(Int64(0), Next - First);
end;

function TDiffMergeView.GapRows(I: Integer; const ALines: Int64): Int64;
var
  Lim: Int64;
begin
  Result := ALines;
  if FContext < 0 then Exit;
  Lim := 0;
  if I > 0 then Inc(Lim, FContext);
  if I < FModel.Count then Inc(Lim, FContext);
  if ALines > Lim + 1 then Result := Lim + 1;
end;

procedure TDiffMergeView.Reset;
begin
  EndEdit(False);
  FMapVersion := -1;
  FMapCount := 0;
  FTotal := 0;
  FTop := 0;
  FCaret := 0;
  FAnchor := 0;
  FHPos := 0;
  FCur := -1;
  FBackVersion := -1;
  FPicked := False;
  FCellsOk := False;
  FDetailRow := -1;
  Sync;
end;

procedure TDiffMergeView.Sync;
var
  R: TDvRow;
  I, From: Integer;
  Row, Old: Int64;
begin
  if not Assigned(FModel) then Exit;
  Metrics;
  Old := FTotal;
  FModel.Lock;
  try
    if FMapVersion <> FModel.Version then
    begin
      From := 0;
      FCellsOk := False;
      FDetailRow := -1;
    end
    else
      { O ultimo bloco ainda podia crescer. }
      From := Max(0, FMapCount - 1);
    FMapVersion := FModel.Version;
    if Length(FMap) < FModel.Count + 1 then
      SetLength(FMap, FModel.Count + FModel.Count div 2 + 256);
    if From = 0 then Row := 0 else Row := FMap[From];
    for I := From to FModel.Count - 1 do
    begin
      FMap[I] := Row;
      Inc(Row, GapRows(I, GapLines(I)) + BlockRows(I));
    end;
    FMapCount := FModel.Count;
    FMap[FMapCount] := Row;
    FTotal := Row + GapRows(FMapCount, GapLines(FMapCount));
  finally
    FModel.Unlock;
  end;
  if FCaret >= FTotal then FCaret := Max(Int64(0), FTotal - 1);
  if FAnchor >= FTotal then FAnchor := FCaret;
  { Os blocos podem ter mudado sob o cursor (gravacao, desfazer). }
  FCur := -1;
  if FPicked and Resolve(FCaret, R) and (R.Kind = dvBlock) then FCur := R.Block;
  { O rodape pode ter sido lido antes de a linha do cursor existir. }
  if Old <> FTotal then FDetailRow := -1;
  { Linhas novas alem da tela nao mudam o que esta' desenhado. }
  if (Old <> FTotal) and (Old < FTop + VisibleRows + 1) then FCellsOk := False;
  UpdateBars;
  Invalidate;
end;

function TDiffMergeView.Resolve(const ARow: Int64; out R: TDvRow): Boolean;
var
  Lo, Hi, Mid: Integer;
  Lines, Rows, K: Int64;
  S: THdSide;
  P: array[THdSide] of Int64;
begin
  R := Default(TDvRow);
  R.Block := -1;
  Result := Assigned(FModel) and (ARow >= 0) and (ARow < FTotal);
  if not Result then Exit;
  FModel.Lock;
  try
    if FMapCount > FModel.Count then Exit(False);
    Lo := 0;
    Hi := FMapCount;
    while Lo < Hi do
    begin
      Mid := (Lo + Hi + 1) div 2;
      if FMap[Mid] <= ARow then Lo := Mid else Hi := Mid - 1;
    end;
    K := ARow - FMap[Lo];
    for S := hdLeft to hdRight do
      if Lo = 0 then P[S] := 1
      else P[S] := FModel.Blocks[Lo - 1].Line[S] + FModel.Blocks[Lo - 1].Count[S];
    Lines := GapLines(Lo);
    if Lo = FMapCount then
      { Durante a comparacao o fim anda: vale o que foi somado. }
      Rows := FTotal - FMap[Lo]
    else
      Rows := GapRows(Lo, Lines);
    if K < Rows then
    begin
      R.Kind := dvEqual;
      if (FContext >= 0) and (Rows < Lines) then
      begin
        Lo := IfThen(Lo > 0, FContext, 0);
        if K = Lo then
        begin
          R.Kind := dvGap;
          R.Hidden := Lines - Rows + 1;
          Exit;
        end;
        if K > Lo then Inc(K, Lines - Rows);
      end;
      R.Line[hdLeft] := P[hdLeft] + K;
      R.Line[hdRight] := P[hdRight] + K;
      Exit;
    end;
    Dec(K, Rows);
    if Lo >= FMapCount then Exit(False);
    R.Block := Lo;
    if HiddenBlock(Lo) then
    begin
      R.Kind := dvGap;
      R.Hidden := FModel.Blocks[Lo].Rows;
      Exit;
    end;
    R.Kind := dvBlock;
    R.BlockRow := K;
    for S := hdLeft to hdRight do
      if K < FModel.Blocks[Lo].Count[S] then
        R.Line[S] := FModel.Blocks[Lo].Line[S] + K;
  finally
    FModel.Unlock;
  end;
end;

function TDiffMergeView.RowOfBlock(I: Integer): Int64;
begin
  Result := -1;
  if (I < 0) or (I >= FMapCount) then Exit;
  FModel.Lock;
  Result := FMap[I] + GapRows(I, GapLines(I));
  FModel.Unlock;
end;

function TDiffMergeView.RowOfLine(S: THdSide; const ALine: Int64): Int64;
var
  Lo, Hi, Mid: Integer;
  B: THdBlock;
  K, Lines, Rows, Pre: Int64;
begin
  Result := -1;
  if not Assigned(FModel) or (ALine < 1) then Exit;
  FModel.Lock;
  try
    { Ultimo bloco que comeca na linha ou antes. }
    Lo := 0;
    Hi := FMapCount;
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if FModel.Blocks[Mid].Line[S] + FModel.Blocks[Mid].Count[S] <= ALine then Lo := Mid + 1
      else Hi := Mid;
    end;
    if Lo < FMapCount then
    begin
      B := FModel.Blocks[Lo];
      if (ALine >= B.Line[S]) then
        if HiddenBlock(Lo) then Exit(FMap[Lo] + GapRows(Lo, GapLines(Lo)))
        else Exit(FMap[Lo] + GapRows(Lo, GapLines(Lo)) + ALine - B.Line[S]);
    end;
    if Lo > 0 then
      K := ALine - FModel.Blocks[Lo - 1].Line[S] - FModel.Blocks[Lo - 1].Count[S]
    else
      K := ALine - 1;
    Lines := GapLines(Lo);
    Rows := GapRows(Lo, Lines);
    if Rows < Lines then
    begin
      Pre := IfThen(Lo > 0, FContext, 0);
      if K >= Pre then
        K := Max(Pre, K - (Lines - Rows));
    end;
    Result := Min(FMap[Lo] + K, FTotal - 1);
  finally
    FModel.Unlock;
  end;
end;

procedure TDiffMergeView.LoadCell(const ARow: Int64; var C: TDvCell);
var
  B: THdBlock;
  S, Q: THdSide;
begin
  C := Default(TDvCell);
  if not Resolve(ARow, C.Row) then
  begin
    C.Row.Kind := dvGap;
    C.Row.Hidden := -1;
    Exit;
  end;
  if C.Row.Kind = dvGap then
  begin
    C.Seen := C.Row.Block >= 0;
    Exit;
  end;
  if C.Row.Kind = dvBlock then
  begin
    FModel.Lock;
    B := FModel.Blocks[C.Row.Block];
    FModel.Unlock;
    C.Trivial := B.Trivial;
    C.Pending := B.Pending;
    C.Seen := B.Seen;
    C.Taken := B.Take <> htNone;
    C.Moved := B.Kind = hkMoved;
    C.Conflict := B.Kind = hkConflict;
    if (B.Base > 0) and (C.Row.BlockRow < B.BaseCount) then
    begin
      C.HasBase := True;
      C.BaseText := '';
      C.Row.Hidden := B.Base + C.Row.BlockRow;
    end;
  end;
  for S := hdLeft to hdRight do
  begin
    Q := S;
    if (C.Row.Kind = dvBlock) and (B.Take <> htNone) and (B.Take <> HdTakeOf(S)) then
      Q := HdOther(S);
    C.Ghost[S] := C.Row.Line[Q] = 0;
    if C.Ghost[S] then Continue;
    C.Num[S] := IntToStr(C.Row.Line[Q]);
    if Q <> S then
      if S = hdRight then C.Num[S] := #$00BB else C.Num[S] := #$00AB;
    if (C.Row.Kind = dvBlock) and (B.Edit[Q] <> 0) then
    begin
      C.Text[S] := DvExpand(FModel.DecodeText(Q, FModel.EditText(B.Edit[Q])));
      C.Num[S] := C.Num[S] + '*';
    end;
  end;
  C.Extra := (C.Row.Kind = dvBlock) and not C.Trivial and not C.Pending and
    (B.Count[hdLeft] > 0) and (B.Count[hdRight] > 0) and (C.Ghost[hdLeft] <> C.Ghost[hdRight]);
end;

{ Le' o texto das celulas: trechos de linhas seguidas em uma leitura so'. }
procedure TDiffMergeView.FillText(var ACells: TArray<TDvCell>);
var
  S, Q: THdSide;
  I, J, K: Integer;
  T: TArray<RawByteString>;
  L: Int64;

  function Need(X: Integer; out ALine: Int64): Boolean;
  begin
    Result := False;
    with ACells[X] do
    begin
      if (Row.Kind = dvGap) or Ghost[S] or (Num[S] = '') or
         (Num[S][Length(Num[S])] = '*') then Exit;
      Result := ((Num[S] <> #$00BB) and (Num[S] <> #$00AB)) = (Q = S);
      ALine := Row.Line[Q];
    end;
  end;

begin
  if FBusy then Exit;
  { So' a linha do cursor mostra a base (Hidden guarda o numero dela). }
  if (Length(ACells) = 1) and FModel.HasBase then
    try
      if ACells[0].HasBase then ACells[0].BaseText := DvExpand(FModel.BaseText(ACells[0].Row.Hidden, cMaxText * 4))
      else if ACells[0].Row.Kind = dvEqual then ACells[0].BaseText := '';
    except
      ACells[0].BaseText := '';
    end;
  for S := hdLeft to hdRight do
    for Q := hdLeft to hdRight do
    begin
      I := 0;
      while I < Length(ACells) do
      begin
        if not Need(I, L) then
        begin
          Inc(I);
          Continue;
        end;
        J := I + 1;
        K := I;
        while J < Length(ACells) do
        begin
          var L2: Int64;
          if Need(J, L2) then
          begin
            if L2 <> L + (J - I) then Break;
            K := J;
          end
          else
            Break;
          Inc(J);
        end;
        try
          T := FModel.ReadLines(Q, L, K - I + 1, cMaxText);
        except
          T := nil;   { arquivo removido ou alterado: a gravacao tambem vai recusar }
        end;
        for J := 0 to High(T) do
          ACells[I + J].Text[S] := DvExpand(FModel.DecodeText(Q, T[J]));
        I := K + 1;
      end;
    end;
  for I := 0 to High(ACells) do
    if ACells[I].Extra then
    begin
      if ACells[I].Ghost[hdLeft] then S := hdRight else S := hdLeft;
      SetLength(ACells[I].Marks[S], 1);
      ACells[I].Marks[S][0].A := 0;
      ACells[I].Marks[S][0].B := Length(ACells[I].Text[S]);
    end
    else if (ACells[I].Row.Kind = dvBlock) and not ACells[I].Ghost[hdLeft] and
       not ACells[I].Ghost[hdRight] then
      DvInlineDiff(ACells[I].Text[hdLeft], ACells[I].Text[hdRight],
        ACells[I].Marks[hdLeft], ACells[I].Marks[hdRight]);
end;

procedure TDiffMergeView.LoadCells;
var
  N, I: Integer;
  One: TArray<TDvCell>;
begin
  N := Min(Int64(VisibleRows + 1), Max(Int64(0), FTotal - FTop));
  if not (FCellsOk and (FCellsTop = FTop) and (Length(FCells) = N)) and not FBusy then
  begin
    SetLength(FCells, N);
    for I := 0 to N - 1 do LoadCell(FTop + I, FCells[I]);
    FillText(FCells);
    FCellsTop := FTop;
    FCellsOk := True;
  end;
  if (FDetailRow <> FCaret) and not FBusy then
  begin
    SetLength(One, 1);
    LoadCell(FCaret, One[0]);
    FillText(One);
    FDetail := One[0];
    FDetailRow := FCaret;
  end;
end;

procedure TDiffMergeView.DrawCellText(const C: TDvCell; S: THdSide; const R: TRect;
  ABack, AMark: TColor);
var
  Cv: TCanvas;
  T: string;
  First, N, I, A, B, X: Integer;
  Q: TRect;
begin
  Cv := FBmp.Canvas;
  Cv.Brush.Color := ABack;
  Cv.FillRect(R);
  First := FHPos;
  N := (R.Right - R.Left) div FCharW + 2;
  T := Copy(C.Text[S], First + 1, N);
  { Realce posicionado pela largura real do texto (acentos, CJK). }
  for I := 0 to High(C.Marks[S]) do
  begin
    A := EnsureRange(C.Marks[S][I].A - First, 0, Length(T));
    B := EnsureRange(C.Marks[S][I].B - First, 0, Length(T));
    if B <= A then Continue;
    X := R.Left + 3 + Cv.TextWidth(Copy(T, 1, A));
    Q := Rect(X, R.Top, Min(R.Right, X + Cv.TextWidth(Copy(T, A + 1, B - A))), R.Bottom);
    Cv.Brush.Color := AMark;
    if Q.Left < R.Right then Cv.FillRect(Q);
  end;
  if T = '' then Exit;
  SetBkMode(Cv.Handle, TRANSPARENT);
  Q := R;
  ExtTextOut(Cv.Handle, R.Left + 3, R.Top + 1, ETO_CLIPPED, @Q, PChar(T), Length(T), nil);
end;

{ Uma diferenca pequena em um arquivo grande ocupa menos de um ponto: sozinha, fica com a altura
  minima. Entre vizinhas sobra sempre um vao, para nao parecerem uma so'. }
procedure TDiffMergeView.LoadMarks(H: Integer);
var
  Py, A, B, Lo, Hi, M: Integer;
  Ra, Rb, BR: Int64;

  function Blank(Y: Integer): Boolean;
  begin
    Result := (Y < 0) or (Y >= H) or (FMapMarks[Y] < 0);
  end;

begin
  SetLength(FMapMarks, H);
  for Py := 0 to H - 1 do
  begin
    FMapMarks[Py] := -1;
    Ra := Trunc(Py / H * FTotal);
    Rb := Max(Ra + 1, Trunc((Py + 1) / H * FTotal));
    { Primeiro bloco que termina depois de Ra. }
    Lo := 0;
    Hi := FMapCount;
    while Lo < Hi do
    begin
      M := (Lo + Hi) div 2;
      if FMap[M + 1] <= Ra then Lo := M + 1 else Hi := M;
    end;
    if Lo >= FMapCount then Continue;
    BR := RowOfBlock(Lo);
    if (BR < Rb) and not HiddenBlock(Lo) then FMapMarks[Py] := Max(BR, Ra);
  end;
  B := 0;
  while B < H do
  begin
    A := B;
    while (B < H) and not Blank(B) do Inc(B);
    if B = A then
    begin
      Inc(B);
      Continue;
    end;
    while B - A < cMapMark do
      if (B < H) and Blank(B) and Blank(B + 1) then
      begin
        FMapMarks[B] := FMapMarks[B - 1];
        Inc(B);
      end
      else if (A > 0) and Blank(A - 1) and Blank(A - 2) then
      begin
        FMapMarks[A - 1] := FMapMarks[A];
        Dec(A);
      end
      else
        Break;
  end;
end;

function TDiffMergeView.MapRowAt(Y: Integer): Int64;
const
  cNear = 2;
var
  D: Integer;
begin
  for D := 0 to cNear do
  begin
    if (Y - D >= 0) and (Y - D < Length(FMapMarks)) and (FMapMarks[Y - D] >= 0) then Exit(FMapMarks[Y - D]);
    if (Y + D >= 0) and (Y + D < Length(FMapMarks)) and (FMapMarks[Y + D] >= 0) then Exit(FMapMarks[Y + D]);
  end;
  Result := -1;
end;

procedure TDiffMergeView.Paint;
var
  Cv: TCanvas;
  I, Y, Mid: Integer;
  S: THdSide;
  R, P: TRect;
  C: ^TDvCell;
  Back, Mark: TColor;
  SelA, SelB, Row: Int64;
  Txt: string;

  procedure PaintMap;
  var
    H, Py, Half: Integer;
    X: TRect;

    procedure Mark(AFrom, ATo: Integer; const ARow: Int64);
    var
      D: TDvRow;
      B: THdBlock;
      Q: THdSide;
    begin
      if not Resolve(ARow, D) or (D.Kind <> dvBlock) then Exit;
      FModel.Lock;
      B := FModel.Blocks[D.Block];
      FModel.Unlock;
      for Q := hdLeft to hdRight do
      begin
        if B.Pending then Cv.Brush.Color := cDvPending
        else if D.Line[Q] = 0 then Cv.Brush.Color := cDvGhost
        else if B.Trivial then Cv.Brush.Color := cDvTrivial
        else if D.Block = FCur then Cv.Brush.Color := cDvSel
        else if B.Seen then Cv.Brush.Color := cDvSeen
        else if B.Conflict then Cv.Brush.Color := cDvConflict
        else if B.Moved > 0 then Cv.Brush.Color := cDvMoved
        else Cv.Brush.Color := cDvDiff;
        Cv.FillRect(Rect(4 + Ord(Q) * (Half + 4), AFrom, 4 + Ord(Q) * (Half + 4) + Half, ATo));
      end;
    end;

  begin
    H := DetailRect.Top;
    Cv.Brush.Color := clBtnFace;
    Cv.FillRect(Rect(0, 0, MapW, H));
    FMapMarks := nil;
    if (FTotal = 0) or (H < 10) then Exit;
    Half := (MapW - 12) div 2;
    Cv.Brush.Color := clWhite;
    Cv.FillRect(Rect(4, 0, 4 + Half, H));
    Cv.FillRect(Rect(8 + Half, 0, 8 + 2 * Half, H));
    LoadMarks(H);
    for Py := 0 to H - 1 do
      if FMapMarks[Py] >= 0 then Mark(Py, Py + 1, FMapMarks[Py]);
    { A atual por cima: outra diferenca pode ocupar o mesmo ponto. }
    if (FCur >= 0) and (FCur < FMapCount) and not HiddenBlock(FCur) then
    begin
      Py := EnsureRange(Trunc(RowOfBlock(FCur) / FTotal * H), 0, H - cMapMark);
      Mark(Py, EnsureRange(Trunc((RowOfBlock(FCur) + BlockRows(FCur)) / FTotal * H), Py + cMapMark, H),
        RowOfBlock(FCur));
    end;
    Py := Trunc(FTop / FTotal * H);
    X := Rect(1, Py, MapW - 1, Max(Py + 4, Trunc(Min(FTotal, FTop + VisibleRows) / FTotal * H)));
    Cv.Brush.Style := bsClear;
    Cv.Pen.Color := clNavy;
    Cv.Rectangle(X);
    Cv.Brush.Style := bsSolid;
  end;

begin
  if (ClientWidth <= 0) or (ClientHeight <= 0) then Exit;
  Metrics;
  FBmp.SetSize(ClientWidth, ClientHeight);
  Cv := FBmp.Canvas;
  Cv.Font.Assign(Font);
  Cv.Font.Color := clBlack;
  Cv.Brush.Color := clWhite;
  Cv.FillRect(ClientRect);
  if Assigned(FModel) then LoadCells;
  SelA := SelFirst;
  SelB := SelLast;
  for S := hdLeft to hdRight do
  begin
    P := PaneRect(S);
    Cv.Brush.Color := clBtnFace;
    Cv.FillRect(Rect(P.Left, P.Top, P.Left + FNumW, P.Bottom));
    for I := 0 to High(FCells) do
    begin
      Y := I * FLineH;
      if Y >= P.Bottom then Break;
      C := @FCells[I];
      Row := FCellsTop + I;
      R := Rect(P.Left + FNumW, Y, P.Right, Min(Y + FLineH, P.Bottom));
      if C.Row.Kind = dvGap then
      begin
        if C.Row.Block >= 0 then Cv.Brush.Color := cDvSeen else Cv.Brush.Color := cDvTrivial;
        if C.Row.Hidden < 0 then Cv.Brush.Color := clWhite;
        Cv.FillRect(Rect(P.Left, R.Top, P.Right, R.Bottom));
        if C.Row.Hidden > 0 then
        begin
          Cv.Font.Color := clGray;
          if C.Row.Block >= 0 then Txt := TrText('FMx.SeenHidden: %s') else Txt := TrText('DiffX.Hidden: %s');
          Txt := DvUiText(Format(Txt, [FormatFloat('#,##0', C.Row.Hidden)]));
          Cv.TextRect(R, R.Left + 3, R.Top + 1, Txt);
          Cv.Font.Color := clBlack;
        end;
        Continue;
      end;
      Back := clWhite;
      Mark := cDvWord;
      if C.Row.Kind = dvBlock then
      begin
        if C.Pending then Back := cDvPending
        else if C.Trivial then Back := cDvTrivial
        else if C.Row.Block = FCur then
        begin
          Back := cDvSel;
          Mark := cDvSelWord;
        end
        else if C.Seen then Back := cDvSeen
        else if C.Conflict then Back := cDvConflict
        else if C.Moved then Back := cDvMoved
        else Back := cDvDiff;
        if C.Extra then
          if C.Row.Block = FCur then Mark := cDvSelExtra else Mark := cDvExtra;
        if C.Ghost[S] then Back := cDvGhost;
      end;
      if (Row >= SelA) and (Row <= SelB) and (SelB > SelA) then
        Back := RGB(GetRValue(ColorToRGB(Back)) * 3 div 4, GetGValue(ColorToRGB(Back)) * 3 div 4 + 20,
          GetBValue(ColorToRGB(Back)) * 3 div 4 + 63);
      DrawCellText(C^, S, R, Back, Mark);
      { Numero da linha }
      if (Row >= SelA) and (Row <= SelB) then Cv.Brush.Color := cl3DLight else Cv.Brush.Color := clBtnFace;
      R := Rect(P.Left, Y, P.Left + FNumW - 2, Min(Y + FLineH, P.Bottom));
      Cv.FillRect(R);
      if C.Num[S] <> '' then
      begin
        Cv.Font.Color := clGrayText;
        Cv.TextRect(R, R.Right - FCharW div 2 - Cv.TextWidth(C.Num[S]), Y + 1, C.Num[S]);
        Cv.Font.Color := clBlack;
      end;
      if (Row = FCaret) and (FTotal > 0) then
      begin
        if Focused and (S = FSide) then Cv.Pen.Color := clNavy else Cv.Pen.Color := clSilver;
        Cv.MoveTo(P.Left + FNumW, Y);
        Cv.LineTo(P.Right, Y);
        Cv.MoveTo(P.Left + FNumW, Y + FLineH - 1);
        Cv.LineTo(P.Right, Y + FLineH - 1);
      end;
    end;
  end;
  { Divisoria }
  P := PaneRect(hdLeft);
  PaintGutter(Cv);
  if Assigned(FModel) then PaintMap
  else
  begin
    Cv.Brush.Color := clBtnFace;
    Cv.FillRect(Rect(0, 0, MapW, P.Bottom));
  end;
  { Detalhe: a linha atual dos dois lados, uma sobre a outra. }
  P := DetailRect;
  Cv.Brush.Color := clBtnShadow;
  Cv.FillRect(Rect(P.Left, P.Top, P.Right, P.Top + 3));
  Cv.Brush.Color := clWhite;
  Cv.FillRect(Rect(P.Left, P.Top + 3, P.Right, P.Bottom));
  if FTotal > 0 then
    for S := hdLeft to hdRight do
    begin
      Mid := P.Top + 4 + Ord(S) * (FLineH + 1);
      if (S = hdRight) and FModel.HasBase then
      begin
        { Base: entre a esquerda e a direita. }
        Cv.Brush.Color := clBtnFace;
        Cv.FillRect(Rect(0, Mid, MapW, Mid + FLineH));
        SetBkMode(Cv.Handle, TRANSPARENT);
        Cv.Font.Color := clGrayText;
        Cv.TextOut(MapW div 2 - FCharW div 2, Mid + 1, 'B');
        Cv.Font.Color := clBlack;
        if (FDetail.Row.Kind = dvBlock) and not FDetail.HasBase then Back := cDvGhost else Back := clWhite;
        R := Rect(MapW, Mid, P.Right, Mid + FLineH);
        Cv.Brush.Color := Back;
        Cv.FillRect(R);
        Txt := Copy(FDetail.BaseText, FHPos + 1, (R.Right - R.Left) div FCharW + 2);
        SetBkMode(Cv.Handle, TRANSPARENT);
        if Txt <> '' then
          ExtTextOut(Cv.Handle, R.Left + 3, R.Top + 1, ETO_CLIPPED, @R, PChar(Txt), Length(Txt), nil);
        Inc(Mid, FLineH + 1);
      end;
      Cv.Brush.Color := clBtnFace;
      Cv.FillRect(Rect(0, Mid, MapW, Mid + FLineH));
      if FDetail.Row.Kind = dvGap then Continue;
      Back := clWhite;
      if FDetail.Row.Kind = dvBlock then Back := cDvDiff;
      if FDetail.Moved then Back := cDvMoved;
      if FDetail.Conflict then Back := cDvConflict;
      if FDetail.Pending then Back := cDvPending;
      if FDetail.Ghost[S] then Back := cDvGhost;
      if FDetail.Extra then Mark := cDvExtra else Mark := cDvWord;
      DrawCellText(FDetail, S, Rect(MapW, Mid, P.Right, Mid + FLineH), Back, Mark);
      Cv.Font.Color := clGrayText;
      SetBkMode(Cv.Handle, TRANSPARENT);
      if S = hdLeft then Txt := #$25C4 else Txt := #$25BA;
      Cv.TextOut(MapW div 2 - FCharW div 2, Mid + 1, Txt);
      Cv.Font.Color := clBlack;
    end;
  Canvas.Draw(0, 0, FBmp);
end;

procedure TDiffMergeView.WMEraseBkgnd(var Msg: TWMEraseBkgnd);
begin
  Msg.Result := 1;
end;

procedure TDiffMergeView.CMFontChanged(var Msg: TMessage);
begin
  inherited;
  FLineH := 0;
  FCellsOk := False;
  if HandleAllocated then
  begin
    Metrics;
    UpdateBars;
    Invalidate;
  end;
end;

procedure TDiffMergeView.Resize;
begin
  EndEdit(True);
  inherited;
  if HandleAllocated then
  begin
    UpdateBars;
    Invalidate;
  end;
end;

{ A barra do Windows tem 32 bits; o arquivo pode ter bilhoes de linhas. }
function TDiffMergeView.RowScale: Int64;
begin
  Result := FTotal div 1000000000 + 1;
end;

procedure TDiffMergeView.UpdateBars;
var
  Si: TScrollInfo;
begin
  if not HandleAllocated then Exit;
  FTop := EnsureRange(FTop, 0, Max(Int64(0), FTotal - VisibleRows));
  FillChar(Si, SizeOf(Si), 0);
  Si.cbSize := SizeOf(Si);
  Si.fMask := SIF_ALL or SIF_DISABLENOSCROLL;
  Si.nMax := Integer(Max(Int64(0), (FTotal - 1) div RowScale));
  Si.nPage := Max(1, VisibleRows div RowScale);
  Si.nPos := Integer(FTop div RowScale);
  SetScrollInfo(Handle, SB_VERT, Si, True);
  Si.nMax := cMaxText;
  Si.nPage := Max(1, (PaneRect(hdLeft).Width - FNumW) div FCharW);
  Si.nPos := FHPos;
  SetScrollInfo(Handle, SB_HORZ, Si, True);
end;

procedure TDiffMergeView.WMVScroll(var Msg: TWMVScroll);
var
  Si: TScrollInfo;
  T: Int64;
begin
  EndEdit(True);
  T := FTop;
  case Msg.ScrollCode of
    SB_LINEUP: Dec(T);
    SB_LINEDOWN: Inc(T);
    SB_PAGEUP: Dec(T, VisibleRows - 1);
    SB_PAGEDOWN: Inc(T, VisibleRows - 1);
    SB_TOP: T := 0;
    SB_BOTTOM: T := FTotal;
    SB_THUMBTRACK, SB_THUMBPOSITION:
      begin
        FillChar(Si, SizeOf(Si), 0);
        Si.cbSize := SizeOf(Si);
        Si.fMask := SIF_TRACKPOS or SIF_POS;
        GetScrollInfo(Handle, SB_VERT, Si);
        if Msg.ScrollCode = SB_THUMBTRACK then T := Int64(Si.nTrackPos) * RowScale
        else if RowScale = 1 then T := Msg.Pos or (Si.nPos and Integer($FFFF0000))
        else Exit;
        if Msg.ScrollCode = SB_THUMBPOSITION then T := FTop;
      end;
  end;
  ScrollTo(T);
  Msg.Result := 0;
end;

procedure TDiffMergeView.ScrollTo(const ATop: Int64);
var
  Old: Int64;
begin
  Old := FTop;
  FTop := ATop;
  UpdateBars;
  if FTop = Old then Exit;
  Invalidate;
  Update;
end;

procedure TDiffMergeView.WMHScroll(var Msg: TWMHScroll);
var
  Si: TScrollInfo;
begin
  EndEdit(True);
  case Msg.ScrollCode of
    SB_LINEUP: Dec(FHPos, 4);
    SB_LINEDOWN: Inc(FHPos, 4);
    SB_PAGEUP: Dec(FHPos, 40);
    SB_PAGEDOWN: Inc(FHPos, 40);
    SB_TOP: FHPos := 0;
    SB_THUMBTRACK:
      begin
        FillChar(Si, SizeOf(Si), 0);
        Si.cbSize := SizeOf(Si);
        Si.fMask := SIF_TRACKPOS;
        GetScrollInfo(Handle, SB_HORZ, Si);
        FHPos := Si.nTrackPos;
      end;
  end;
  FHPos := EnsureRange(FHPos, 0, cMaxText);
  UpdateBars;
  Invalidate;
  Msg.Result := 0;
end;

procedure TDiffMergeView.ScrollWheel(ADelta: Integer);
begin
  EndEdit(True);
  if ADelta < 0 then ScrollTo(FTop + 3) else ScrollTo(FTop - 3);
end;

function TDiffMergeView.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  Result := not (ssCtrl in Shift);
  if not Result then Exit;
  if ssShift in Shift then
  begin
    EndEdit(True);
    FHPos := EnsureRange(FHPos - Sign(WheelDelta) * 8, 0, cMaxText);
    UpdateBars;
    Invalidate;
  end
  else
    ScrollWheel(WheelDelta);
end;

procedure TDiffMergeView.WMGetDlgCode(var Msg: TWMGetDlgCode);
begin
  Msg.Result := DLGC_WANTARROWS or DLGC_WANTCHARS;
end;

procedure TDiffMergeView.WMSetFocus(var Msg: TWMSetFocus);
begin
  inherited;
  Invalidate;
end;

procedure TDiffMergeView.WMKillFocus(var Msg: TWMKillFocus);
begin
  inherited;
  Invalidate;
end;

function TDiffMergeView.SelFirst: Int64;
begin
  Result := Min(FCaret, FAnchor);
end;

function TDiffMergeView.SelLast: Int64;
begin
  Result := Max(FCaret, FAnchor);
end;

function TDiffMergeView.DetailText(S: THdSide): string;
begin
  Result := FDetail.Text[S];
end;

procedure TDiffMergeView.ClearSelection;
begin
  EndEdit(True);
  FPicked := False;
  FSelecting := False;
  FAnchor := FCaret;
  Changed;
end;

procedure TDiffMergeView.SelectRows(const AFrom, ATo: Int64);
begin
  FPicked := FTotal > 0;
  FAnchor := EnsureRange(AFrom, 0, Max(Int64(0), FTotal - 1));
  FCaret := EnsureRange(ATo, 0, Max(Int64(0), FTotal - 1));
  Changed;
end;

procedure TDiffMergeView.SelectAll;
begin
  FPicked := FTotal > 0;
  FAnchor := 0;
  FCaret := Max(Int64(0), FTotal - 1);
  Changed;
end;

function TDiffMergeView.SelectedBlocks(out AFirst, ALast: TDvRow): Boolean;
var
  Lo, Hi, Mid: Integer;
  B: THdBlock;
  A, Z, S: Int64;
begin
  Result := False;
  if (FTotal = 0) or not FPicked then Exit;
  A := SelFirst;
  Z := SelLast;
  { Primeiro bloco que termina em A ou depois; ultimo que comeca em Z ou antes. }
  Lo := 0;
  Hi := FMapCount;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if FMap[Mid + 1] <= A then Lo := Mid + 1 else Hi := Mid;
  end;
  { Um bloco escondido nao e' ponta de selecao. }
  while (Lo < FMapCount) and HiddenBlock(Lo) do Inc(Lo);
  if (Lo >= FMapCount) or (RowOfBlock(Lo) > Z) then Exit;
  S := Max(A, RowOfBlock(Lo));
  if not Resolve(S, AFirst) then Exit;
  Hi := FMapCount - 1;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi + 1) div 2;
    if RowOfBlock(Mid) <= Z then Lo := Mid else Hi := Mid - 1;
  end;
  while (Lo > AFirst.Block) and HiddenBlock(Lo) do Dec(Lo);
  FModel.Lock;
  B := FModel.Blocks[Lo];
  FModel.Unlock;
  S := Min(Z, RowOfBlock(Lo) + B.Rows - 1);
  Result := Resolve(S, ALast) and (AFirst.Kind = dvBlock) and (ALast.Kind = dvBlock);
end;

procedure TDiffMergeView.Changed;
var
  R: TDvRow;
begin
  FCur := -1;
  if FPicked and Resolve(FCaret, R) and (R.Kind = dvBlock) then FCur := R.Block;
  Invalidate;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TDiffMergeView.GotoRow(const ARow: Int64; ACenter: Boolean);
begin
  EndEdit(True);
  if FTotal = 0 then Exit;
  FCaret := EnsureRange(ARow, 0, FTotal - 1);
  FAnchor := FCaret;
  FPicked := True;
  if (FCaret < FTop) or (FCaret >= FTop + VisibleRows) then
    if ACenter then FTop := FCaret - VisibleRows div 3
    else if FCaret < FTop then FTop := FCaret
    else FTop := FCaret - VisibleRows + 1;
  UpdateBars;
  Changed;
end;

function TDiffMergeView.GotoDiff(ADir: Integer; ASkipSeen: Boolean): Boolean;
var
  I, Lo, Hi, Mid, D: Integer;
  B: THdBlock;
begin
  Result := False;
  if FMapCount = 0 then Exit;
  { Primeiro bloco cuja parte final passa do cursor. }
  Lo := 0;
  Hi := FMapCount;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if FMap[Mid + 1] <= FCaret then Lo := Mid + 1 else Hi := Mid;
  end;
  case ADir of
    -2: begin I := 0; D := 1; end;
    2: begin I := FMapCount - 1; D := -1; end;
    -1: begin I := Lo - 1; D := -1; end;
  else
    I := Lo;
    D := 1;
    { Sem selecao, a diferenca em que o cursor esta' ainda e' a proxima. }
    if FPicked and (I < FMapCount) and (RowOfBlock(I) <= FCaret) then Inc(I);
  end;
  while (I >= 0) and (I < FMapCount) do
  begin
    FModel.Lock;
    B := FModel.Blocks[I];
    FModel.Unlock;
    if not B.Trivial and (B.Take = htNone) and not (B.Seen and (ASkipSeen or FHideSeen)) then
    begin
      GotoRow(RowOfBlock(I));
      Exit(True);
    end;
    Inc(I, D);
  end;
end;

procedure TDiffMergeView.SetContext(const Value: Integer);
begin
  if FContext = Value then Exit;
  Remap(
    procedure
    begin
      FContext := Value;
    end);
end;

procedure TDiffMergeView.Remap(const AChange: TProc; AKeepTop: Boolean);
var
  R, T: TDvRow;
  Ok, Was, TopOk: Boolean;
  Off: Integer;

  { A linha dos arquivos que esta' em ARow, mesmo com o bloco escondido. }
  function At(const ARow: Int64; out X: TDvRow): Boolean;
  begin
    Result := Resolve(ARow, X);
    if not Result or (X.Kind <> dvGap) then Exit;
    if X.Block < 0 then Exit(False);
    if FModel.Blocks[X.Block].Count[hdLeft] > 0 then
      X.Line[hdLeft] := FModel.Blocks[X.Block].Line[hdLeft]
    else
      X.Line[hdRight] := FModel.Blocks[X.Block].Line[hdRight];
  end;

  function RowOf(const X: TDvRow): Int64;
  begin
    if X.Line[hdLeft] > 0 then Result := RowOfLine(hdLeft, X.Line[hdLeft])
    else Result := RowOfLine(hdRight, X.Line[hdRight]);
  end;

begin
  Was := FPicked;
  Ok := At(FCaret, R);
  Off := 0;
  TopOk := False;
  if AKeepTop then
    while (Off < VisibleRows) and not TopOk do
    begin
      TopOk := At(FTop + Off, T);
      if not TopOk then Inc(Off);
    end;
  AChange();
  FBackVersion := -1;
  FMapVersion := -1;
  Sync;
  if AKeepTop then
  begin
    { A tela nao sai do lugar, mesmo com o cursor longe dela. }
    if Ok then FCaret := EnsureRange(RowOf(R), 0, Max(Int64(0), FTotal - 1));
    FAnchor := FCaret;
    if TopOk then FTop := RowOf(T) - Off;
    FCellsOk := False;
    UpdateBars;
    Changed;
    Exit;
  end;
  if Ok then GotoRow(RowOf(R));
  if not Was then ClearSelection;
end;

function TDiffMergeView.SpotAt(const ARow: Int64): THdSpot;
var
  R: TDvRow;
  S: THdSide;
  B: THdBlock;
begin
  Result := Default(THdSpot);
  Result.Block := -1;
  Result.Next[hdLeft] := 1;
  Result.Next[hdRight] := 1;
  if not Resolve(ARow, R) then Exit;
  if R.Block >= 0 then
  begin
    B := FModel.Blocks[R.Block];
    Result.Block := R.Block;
    Result.Row := R.BlockRow;
    for S := hdLeft to hdRight do Result.Next[S] := B.Line[S] + Min(R.BlockRow, B.Count[S]);
    if R.BlockRow >= B.Count[hdLeft] then Result.Side := hdRight;
  end
  else if R.Kind = dvEqual then
    for S := hdLeft to hdRight do Result.Next[S] := R.Line[S]
  else if ARow + 1 < FTotal then
  begin
    { Linhas iguais escondidas: a ultima delas. }
    Result := SpotAt(ARow + 1);
    Result.Block := -1;
    Result.Side := hdLeft;
    for S := hdLeft to hdRight do Dec(Result.Next[S]);
  end
  else
    for S := hdLeft to hdRight do Result.Next[S] := FModel.EndLine(S);
end;

function TDiffMergeView.RowOfSpot(const X: THdSpot): Int64;
begin
  if (X.Block >= 0) and (X.Block < FMapCount) then
    Result := RowOfBlock(X.Block) + Min(X.Row, BlockRows(X.Block) - 1)
  else
    Result := RowOfLine(X.Side, X.Next[X.Side]);
  Result := EnsureRange(Result, 0, Max(Int64(0), FTotal - 1));
end;

procedure TDiffMergeView.KeepPlace;
var
  I: Integer;
begin
  FHeld[0] := FCaret;
  FHeld[1] := FAnchor;
  FHeld[2] := FTop;
  FHeldPicked := FPicked;
  if (FBackVersion = FModel.Version) and (FCaret = FWantCaret) and (FTop = FWantTop) then
    FHeldH := FWantH
  else
    FHeldH := FCaret - FTop;
  FModel.Lock;
  try
    for I := 0 to High(FHeld) do
      if (FBackVersion <> FModel.Version) or (FBack[I] <> FHeld[I]) then
        FModel.Spots[I] := SpotAt(FHeld[I]);
  finally
    FModel.Unlock;
  end;
end;

procedure TDiffMergeView.BackToPlace(ACompared: Boolean);
var
  Now: array[0..2] of Int64;
  I: Integer;
  Last, H: Int64;
begin
  if ACompared then
  begin
    for I := 0 to High(Now) do
    begin
      Now[I] := FHeld[I];
      FModel.Spots[I].Block := -1;
    end;
    FPicked := FHeldPicked;
  end
  else
  begin
    { Quem andou pela tela durante a gravacao continua a essa distancia. }
    Now[0] := FCaret;
    Now[1] := FAnchor;
    Now[2] := FTop;
  end;
  FMapVersion := -1;
  Sync;
  Last := Max(Int64(0), FTotal - 1);
  FCaret := EnsureRange(RowOfSpot(FModel.Spots[0]) + Now[0] - FHeld[0], 0, Last);
  FAnchor := EnsureRange(RowOfSpot(FModel.Spots[1]) + Now[1] - FHeld[1], 0, Last);
  H := Now[0] - Now[2];
  if (Now[0] = FHeld[0]) and (Now[2] = FHeld[2]) then H := FHeldH;
  if (H >= 0) and (H < VisibleRows) then
    FTop := FCaret - H
  else
    FTop := RowOfSpot(FModel.Spots[2]) + Now[2] - FHeld[2];
  FCellsOk := False;
  FDetailRow := -1;
  UpdateBars;
  FWantH := H;
  FWantCaret := FCaret;
  FWantTop := FTop;
  FBackVersion := FModel.Version;
  { Quem andou durante a gravacao, ou rolou junto com o cursor, nao esta' mais no lugar guardado. }
  FBack[0] := IfThen(Now[0] = FHeld[0], FCaret, -1);
  FBack[1] := IfThen(Now[1] = FHeld[1], FAnchor, -1);
  FBack[2] := -1;
  Changed;
end;

function TDiffMergeView.RowAtY(Y: Integer): Int64;
begin
  if Y < 0 then Dec(Y, FLineH);
  Result := EnsureRange(FTop + Y div Max(1, FLineH), 0, Max(Int64(0), FTotal - 1));
end;

procedure TDiffMergeView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Row: Int64;
  B: Integer;
  G: TDvGutter;
begin
  inherited;
  if CanFocus and not Focused then SetFocus;
  if not Assigned(FModel) or (FTotal = 0) or (Y >= DetailRect.Top) then Exit;
  if X < MapW then
  begin
    if Button = mbLeft then
    begin
      { Em cima de uma diferenca: exatamente nela, e nao na linha proporcional. }
      Row := MapRowAt(Y);
      if Row < 0 then Row := Trunc(Y / Max(1, DetailRect.Top) * FTotal);
      GotoRow(Row);
      FMapDrag := True;
      FMapMoved := False;
      FMapDragY := Y;
      FMapDragTop := FTop;
    end;
    Exit;
  end;
  if (X >= PaneRect(hdLeft).Right - 2) and (X <= PaneRect(hdRight).Left + 2) then
  begin
    { Uma edicao aberta pode criar um bloco: primeiro ela, depois o botao sob o mouse. }
    EndEdit(True);
    LoadCells;
    G := GutterAt(X, Y, B);
    if G = dgNone then FSplitting := Button = mbLeft
    { O segundo clique de um duplo nao desfaz o primeiro. }
    else if (Button = mbLeft) and not (ssDouble in Shift) and not FBusy and Assigned(FOnGutter) then
    begin
      SetHot(-1, dgNone);
      FOnGutter(B, G);
    end;
    Exit;
  end;
  if X < PaneRect(hdRight).Left then FSide := hdLeft else FSide := hdRight;
  Row := RowAtY(Y);
  { Botao direito dentro da selecao: manter a selecao para o menu. }
  if (Button = mbRight) and FPicked and (Row >= SelFirst) and (Row <= SelLast) then
  begin
    Invalidate;
    Exit;
  end;
  FCaret := Row;
  if not (ssShift in Shift) or not FPicked then FAnchor := Row;
  FPicked := True;
  FSelecting := Button = mbLeft;
  Changed;
end;

procedure TDiffMergeView.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  R: TDvRow;
  Row: Int64;
  B: Integer;
  G: TDvGutter;
begin
  inherited;
  if FMapDrag and not (ssLeft in Shift) then FMapDrag := False;
  if FMapDrag then
  begin
    { A mao treme no clique: um ponto do mapa pode valer milhares de linhas. }
    if not FMapMoved and (Abs(Y - FMapDragY) <= GetSystemMetrics(SM_CYDRAG)) then Exit;
    FMapMoved := True;
    ScrollTo(FMapDragTop + Trunc((Y - FMapDragY) / Max(1, DetailRect.Top) * FTotal));
    Exit;
  end;
  if FSplitting then
  begin
    FSplit := EnsureRange((X - MapW) / Max(1, ClientWidth - MapW), 0.1, 0.9);
    UpdateBars;
    Invalidate;
    Exit;
  end;
  G := dgNone;
  if not FSelecting then
    if X >= MapW then G := GutterAt(X, Y, B)
    else if (Y < DetailRect.Top) and Resolve(MapRowAt(Y), R) and (R.Kind = dvBlock) then
    begin
      G := dgMap;
      B := R.Block;
    end;
  SetHot(B, G);
  if G <> dgNone then Cursor := crHandPoint
  else if (X >= PaneRect(hdLeft).Right - 2) and (X <= PaneRect(hdRight).Left + 2) and
     (Y < DetailRect.Top) then Cursor := crHSplit
  else Cursor := crDefault;
  if not FSelecting then Exit;
  if Y < 0 then Dec(FTop) else if Y > DetailRect.Top then Inc(FTop);
  if (Y < 0) or (Y > DetailRect.Top) then UpdateBars;
  Row := RowAtY(EnsureRange(Y, 0, DetailRect.Top - 1));
  if Row <> FCaret then
  begin
    FCaret := Row;
    Changed;
  end;
end;

procedure TDiffMergeView.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FSplitting := False;
  FSelecting := False;
  FMapDrag := False;
  inherited;
end;

procedure TDiffMergeView.DblClick;
var
  X: Integer;
begin
  inherited;
  FSelecting := False;
  X := ScreenToClient(Mouse.CursorPos).X;
  if (X >= PaneRect(hdLeft).Right - 2) and (X <= PaneRect(hdRight).Left + 2) then Exit;
  if (FTotal > 0) and (ScreenToClient(Mouse.CursorPos).X >= MapW) and Assigned(FOnEditLine) then
    FOnEditLine(Self);
end;

function TDiffMergeView.HandleKey(var Msg: TWMKey): Boolean;
var
  Shift: TShiftState;
  Key: Word;
  C: Int64;
begin
  Result := False;
  Shift := KeyDataToShiftState(Msg.KeyData);
  Key := Msg.CharCode;
  if Assigned(FOnKey) then
  begin
    FOnKey(Self, Key, Shift);
    if Key = 0 then Exit(True);
  end;
  if (Shift - [ssShift, ssCtrl]) <> [] then Exit;
  C := FCaret;
  case Key of
    VK_UP: Dec(C);
    VK_DOWN: Inc(C);
    VK_PRIOR: Dec(C, VisibleRows - 1);
    VK_NEXT: Inc(C, VisibleRows - 1);
    VK_HOME: if ssCtrl in Shift then C := 0 else FHPos := 0;
    VK_END: if ssCtrl in Shift then C := FTotal - 1 else Exit;
    VK_LEFT: FHPos := Max(0, FHPos - 4);
    VK_RIGHT: FHPos := Min(cMaxText, FHPos + 4);
    VK_RETURN:
      begin
        if Assigned(FOnEditLine) and (Shift = []) then FOnEditLine(Self);
        Exit(True);
      end;
  else
    Exit;
  end;
  Result := True;
  if FTotal = 0 then Exit;
  C := EnsureRange(C, 0, FTotal - 1);
  if (ssShift in Shift) then
  begin
    FPicked := True;
    FCaret := C;
    if FCaret < FTop then FTop := FCaret
    else if FCaret >= FTop + VisibleRows then FTop := FCaret - VisibleRows + 1;
    UpdateBars;
    Changed;
  end
  else if (C <> FCaret) or not FPicked and (Key in [VK_UP, VK_DOWN, VK_PRIOR, VK_NEXT]) then
    GotoRow(C, False)
  else
  begin
    UpdateBars;
    Invalidate;
  end;
end;

procedure TDiffMergeView.CNKeyDown(var Msg: TWMKeyDown);
begin
  if HandleKey(TWMKey(Msg)) then Msg.Result := 1 else inherited;
end;

procedure TDiffMergeView.CNSysKeyDown(var Msg: TWMSysKeyDown);
begin
  if HandleKey(TWMKey(Msg)) then Msg.Result := 1 else inherited;
end;

end.
