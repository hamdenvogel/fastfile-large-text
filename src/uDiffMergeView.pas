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
    Hidden: Int64;            { dvGap: linhas iguais escondidas }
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
    { 3 arquivos: a linha da base. }
    HasBase: Boolean;
    BaseText: string;
  end;

  TDvDropEvent = procedure(ASide: THdSide; const APath: string) of object;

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
    FBusy: Boolean;
    FBmp: TBitmap;
    FOnChange, FOnEditLine: TNotifyEvent;
    FOnKey: TKeyEvent;
    FOnDrop: TDvDropEvent;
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
    procedure UpdateBars;
    procedure Changed;
    procedure DrawCellText(const C: TDvCell; S: THdSide; const R: TRect; ABack, AMark: TColor);
    function RowScale: Int64;
    function RowAtY(Y: Integer): Int64;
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
    function Resolve(const ARow: Int64; out R: TDvRow): Boolean;
    function RowOfBlock(I: Integer): Int64;
    function RowOfLine(S: THdSide; const ALine: Int64): Int64;
    procedure GotoRow(const ARow: Int64; ACenter: Boolean = True);
    { ADir: -1/+1 a partir do cursor; -2 primeira; 2 ultima. }
    function GotoDiff(ADir: Integer): Boolean;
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
    { O contrario de selecionar: nenhuma linha nem diferenca atual, sem sair do lugar. }
    procedure ClearSelection;
    function SelFirst: Int64;
    function SelLast: Int64;
    { Blocos tocados pela selecao. }
    function SelectedBlocks(out AFirst, ALast: TDvRow): Boolean;
    property Model: THugeDiff read FModel write FModel;
    property Context: Integer read FContext write SetContext;   { -1 = todas as linhas }
    property Total: Int64 read FTotal;
    property Caret: Int64 read FCaret;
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
  cMapWidth = 34;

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
      if FModel.Blocks[Mid].Kind = AKind then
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
    Result := Rect(MapW, 0, MapW + L - 2, DetailRect.Top)
  else
    Result := Rect(MapW + L + 2, 0, ClientWidth, DetailRect.Top);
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
      Inc(Row, GapRows(I, GapLines(I)) + FModel.Blocks[I].Rows);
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
    R.Kind := dvBlock;
    R.Block := Lo;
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
        Exit(FMap[Lo] + GapRows(Lo, GapLines(Lo)) + ALine - B.Line[S]);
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
  if C.Row.Kind = dvGap then Exit;
  if C.Row.Kind = dvBlock then
  begin
    FModel.Lock;
    B := FModel.Blocks[C.Row.Block];
    FModel.Unlock;
    C.Trivial := B.Trivial;
    C.Pending := B.Pending;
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
    Ra, Rb: Int64;
    D: TDvRow;
    B: THdBlock;
    Q: THdSide;
    X: TRect;
    Lo, Hi, M: Integer;
    BR: Int64;
  begin
    H := DetailRect.Top;
    Cv.Brush.Color := clBtnFace;
    Cv.FillRect(Rect(0, 0, MapW, H));
    if (FTotal = 0) or (H < 10) then Exit;
    Half := (MapW - 12) div 2;
    Cv.Brush.Color := clWhite;
    Cv.FillRect(Rect(4, 0, 4 + Half, H));
    Cv.FillRect(Rect(8 + Half, 0, 8 + 2 * Half, H));
    for Py := 0 to H - 1 do
    begin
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
      if Lo >= FMapCount then Break;
      BR := RowOfBlock(Lo);
      if BR >= Rb then Continue;
      if not Resolve(Max(BR, Ra), D) or (D.Kind <> dvBlock) then Continue;
      FModel.Lock;
      B := FModel.Blocks[D.Block];
      FModel.Unlock;
      for Q := hdLeft to hdRight do
      begin
        X := Rect(4 + Ord(Q) * (Half + 4), Py, 4 + Ord(Q) * (Half + 4) + Half, Py + 1);
        if B.Pending then Cv.Brush.Color := cDvPending
        else if D.Line[Q] = 0 then Cv.Brush.Color := cDvGhost
        else if B.Trivial then Cv.Brush.Color := cDvTrivial
        else if D.Block = FCur then Cv.Brush.Color := cDvSel
        else if B.Conflict then Cv.Brush.Color := cDvConflict
        else if B.Moved > 0 then Cv.Brush.Color := cDvMoved
        else Cv.Brush.Color := cDvDiff;
        Cv.FillRect(X);
      end;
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
        Cv.Brush.Color := cDvTrivial;
        if C.Row.Hidden < 0 then Cv.Brush.Color := clWhite;
        Cv.FillRect(Rect(P.Left, R.Top, P.Right, R.Bottom));
        if C.Row.Hidden > 0 then
        begin
          Cv.Font.Color := clGray;
          Txt := DvUiText(Format(TrText('DiffX.Hidden: %s'), [FormatFloat('#,##0', C.Row.Hidden)]));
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
  Cv.Brush.Color := clBtnShadow;
  Cv.FillRect(Rect(P.Right, 0, PaneRect(hdRight).Left, P.Bottom));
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
  FTop := T;
  UpdateBars;
  Invalidate;
  Msg.Result := 0;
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
  if ADelta < 0 then Inc(FTop, 3) else Dec(FTop, 3);
  UpdateBars;
  Invalidate;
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
  if (Lo >= FMapCount) or (RowOfBlock(Lo) > Z) then Exit;
  S := Max(A, RowOfBlock(Lo));
  if not Resolve(S, AFirst) then Exit;
  Hi := FMapCount - 1;
  while Lo < Hi do
  begin
    Mid := (Lo + Hi + 1) div 2;
    if RowOfBlock(Mid) <= Z then Lo := Mid else Hi := Mid - 1;
  end;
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

function TDiffMergeView.GotoDiff(ADir: Integer): Boolean;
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
    if not B.Trivial and (B.Take = htNone) then
    begin
      GotoRow(RowOfBlock(I));
      Exit(True);
    end;
    Inc(I, D);
  end;
end;

procedure TDiffMergeView.SetContext(const Value: Integer);
var
  R: TDvRow;
  Ok, Was: Boolean;
begin
  if FContext = Value then Exit;
  Was := FPicked;
  Ok := Resolve(FCaret, R);
  FContext := Value;
  FMapVersion := -1;
  Sync;
  if Ok and (R.Line[hdLeft] > 0) then GotoRow(RowOfLine(hdLeft, R.Line[hdLeft]))
  else if Ok and (R.Line[hdRight] > 0) then GotoRow(RowOfLine(hdRight, R.Line[hdRight]));
  if not Was then ClearSelection;
end;

function TDiffMergeView.RowAtY(Y: Integer): Int64;
begin
  if Y < 0 then Dec(Y, FLineH);
  Result := EnsureRange(FTop + Y div Max(1, FLineH), 0, Max(Int64(0), FTotal - 1));
end;

procedure TDiffMergeView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Row: Int64;
begin
  inherited;
  if CanFocus and not Focused then SetFocus;
  if not Assigned(FModel) or (FTotal = 0) or (Y >= DetailRect.Top) then Exit;
  if X < MapW then
  begin
    if Button = mbLeft then
      GotoRow(Trunc(Y / Max(1, DetailRect.Top) * FTotal));
    Exit;
  end;
  if (X >= PaneRect(hdLeft).Right - 2) and (X <= PaneRect(hdRight).Left + 2) then
  begin
    FSplitting := Button = mbLeft;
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
  Row: Int64;
begin
  inherited;
  if FSplitting then
  begin
    FSplit := EnsureRange((X - MapW) / Max(1, ClientWidth - MapW), 0.1, 0.9);
    UpdateBars;
    Invalidate;
    Exit;
  end;
  if (X >= PaneRect(hdLeft).Right - 2) and (X <= PaneRect(hdRight).Left + 2) and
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
  inherited;
end;

procedure TDiffMergeView.DblClick;
begin
  inherited;
  FSelecting := False;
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
