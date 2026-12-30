unit uToolTabUi;

{ Base das abas de ferramenta (dividir, mesclar arquivos, mesclar linhas): cabecalho com os
  passos, cartoes, faixa de resumo e rodape com os mesmos botoes.

  Nada tem posicao fixa. Cada cartao recebe celulas em ordem; elas correm da esquerda para a
  direita e passam para a linha de baixo quando nao cabem. Larguras sao medidas com a fonte
  atual, por isso idioma, zoom, DPI e tamanho de janela usam o mesmo caminho. }

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.ShellAPI, System.SysUtils, System.Classes, System.Types, System.UITypes,
  System.IniFiles, System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Menus, uI18n, uFileParts;

const
  WM_TOOL_RELAYOUT = $8000 + $3A5;

type
  TCellFlag = (
    cfNewLine,   { comeca uma linha nova }
    cfFill,      { ocupa a largura que sobrar }
    cfWithNext,  { rotulo: fica na linha da celula seguinte }
    cfWrap,      { texto em quantas linhas precisar, na largura toda }
    cfGrow);     { ultima celula do cartao: cresce com a altura livre da aba }
  TCellFlags = set of TCellFlag;

  TToolCard = class(TPanel)
  private type
    TCell = record
      Ctl: TControl;
      Flags: TCellFlags;
      MinW, H: Integer;   { medidas de projeto; 0 = medir }
      L, T, W, HH: Integer;
    end;
  private
    FCells: TList<TCell>;
    FTitle: string;
    FGrowH: Integer;
    procedure SetTitle(const AValue: string);
    procedure Measure(var ACell: TCell; AMaxW: Integer);
  protected
    procedure Paint; override;
  public
    Column: Integer;      { 0: largura toda; 1, 2: colunas quando ha' espaco }
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Add(ACtl: TControl; AFlags: TCellFlags = []; AMinW: Integer = 0; AHeight: Integer = 0);
    { Calcula as posicoes para AWidth e devolve a altura; Place aplica. }
    function Arrange(AWidth: Integer): Integer;
    procedure Place(AExtraHeight: Integer);
    property Title: string read FTitle write SetTitle;
    property CanGrow: Integer read FGrowH;
  end;

  TToolTone = (ttInfo, ttWarn, ttError);

  { Faixa pintada: cabecalho com passos numerados ou resumo com numeros e aviso. }
  TToolStrip = class(TCustomControl)
  private type
    TPart = record
      A, B: string;
      R: TRect;
    end;
  private
    FHeader: Boolean;
    FTitle, FNote: string;
    FTone: TToolTone;
    FParts: TArray<TPart>;
    FTitleR, FNoteR: TRect;
    FCompact: Boolean;
    procedure WMEraseBkgnd(var Msg: TMessage); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
  public
    constructor CreateStrip(AOwner: TComponent; AHeader: Boolean);
    procedure SetSteps(const ATitle, AGuide: string);
    procedure SetFacts(const AFacts: array of string; const ANote: string; ATone: TToolTone);
    function Arrange(AWidth: Integer; ACompact: Boolean): Integer;
    property Note: string read FNote;
    property Tone: TToolTone read FTone;
  end;

  { Texto da previa, calculado fora da thread da tela. }
  TToolPreviewWork = reference to function(const AProgress: TPartProgress;
    const ACancel: TPartCancel): string;

  TToolTabForm = class(TForm)
  private
    FHeader, FFacts: TToolStrip;
    FFooter: TPanel;
    FCards: TObjectList<TToolCard>;
    FTimer: TTimer;
    FBusy: Boolean;
    FMenu: TPopupMenu;
    FOnCancel, FOnConfirm, FOnAskAI: TNotifyEvent;
    procedure TimerTick(Sender: TObject);
    procedure FooterPaintLine(Sender: TObject);
    procedure LayoutFooter;
    procedure CancelClick(Sender: TObject);
    procedure ConfirmClick(Sender: TObject);
    procedure AskClick(Sender: TObject);
    procedure ResetClick(Sender: TObject);
    procedure PreviewClick(Sender: TObject);
    procedure MenuPopup(Sender: TObject);
    procedure MenuClick(Sender: TObject);
    function PrefsFile: string;
    procedure WMDropFiles(var Msg: TWMDropFiles); message WM_DROPFILES;
    procedure CMDialogKey(var Msg: TCMDialogKey); message CM_DIALOGKEY;
    procedure WMFfLanguageChanged(var Msg: TMessage); message WM_FF_LANGUAGE_CHANGED;
    procedure CMShowingChanged(var Msg: TMessage); message CM_SHOWINGCHANGED;
    procedure WMRelayoutLater(var Msg: TMessage); message WM_TOOL_RELAYOUT;
  protected
    Body: TScrollBox;
    BtnPreview, BtnReset, BtnAskAI, BtnOk, BtnCancel: TButton;
    procedure CreateWnd; override;
    procedure Resize; override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;

    { A montar por cada aba. }
    procedure Build; virtual; abstract;
    procedure ApplyTexts; virtual;
    procedure UpdateState; virtual;       { visivel e habilitado, na hora }
    procedure UpdateFacts; virtual;       { resumo: le arquivos, por isso com atraso }
    procedure ResetOptions; virtual;
    procedure LoadPrefs(AIni: TCustomIniFile); virtual;
    procedure SavePrefs(AIni: TCustomIniFile); virtual;
    procedure DropPaths(const APaths: TArray<string>); virtual;
    function AcceptsFolders: Boolean; virtual;
    function PreviewWork: TToolPreviewWork; virtual;
    function GuideText: string; virtual;
    function OkText: string; virtual;

    function NewCard(AColumn: Integer): TToolCard;
    function NewLabel(ACard: TToolCard; AMuted: Boolean = False): TLabel;
    function NewButton(ACard: TToolCard; AOnClick: TNotifyEvent): TButton;
    procedure AttachEditMenu(AMemo: TCustomMemo);
    { Ligar em OnChange/OnClick das opcoes. }
    procedure Changed(Sender: TObject);
    procedure SetFacts(const AFacts: array of string; const ANote: string = '';
      ATone: TToolTone = ttInfo);
    { "Tamanho: ...   Linhas: ...": vazio quando o arquivo nao existe. }
    function FileFacts(const APath: string; const AKnownLines: Int64): string;
  public
    constructor CreateTool(AOwner: TComponent); virtual;
    destructor Destroy; override;
    procedure Relayout;
    { Depois das mensagens em curso: o skin muda a escala dos controles ao mostrar a aba. }
    procedure RelayoutLater;
    { Idioma ou DPI mudou: textos e posicoes de novo, sem perder o que foi digitado. }
    procedure Relocalize;
    procedure RememberOptions;
    { Resumo atualizado agora (sem o atraso). }
    procedure FlushFacts;
    function SummaryText: string;
    function TryScrollWheelAt(const ScreenPt: TPoint; WheelDelta: Integer): Boolean;
    property OnCancelTab: TNotifyEvent read FOnCancel write FOnCancel;
    property OnConfirmTab: TNotifyEvent read FOnConfirm write FOnConfirm;
    property OnAskAITab: TNotifyEvent read FOnAskAI write FOnAskAI;
  end;

{ Roda do mouse sobre uma aba embutida: lista ou memo sob o ponteiro, senao AScroll. }
function ScrollTabWheelAt(AForm: TWinControl; AScroll: TScrollBox; const AScreenPt: TPoint;
  AWheelDelta: Integer): Boolean;

{ Janela de previa: abre na hora e mostra o andamento; fechar cancela o calculo. }
procedure ShowToolPreview(AOwner: TComponent; const ATitle: string; const AWork: TToolPreviewWork);

implementation

uses
  System.Math, System.StrUtils, Vcl.Clipbrd, sCheckbox, sRadioButton, uBidiLayout, uFastFileScale,
  uFastFilePaths, uDiskSpaceCheck, UnUtils, uEolPolicy, uFileFormatConvert;

const
  CTitle = TColor($00283038);
  CMuted = TColor($00606870);
  CAccent = TColor($00D77800);
  CSoft = TColor($00FCEBDC);
  CSoftLine = TColor($00F0D4BE);
  CCardLine = TColor($00D8D0C8);
  CFooter = TColor($00F7F5F2);
  CWarnBack = TColor($00D8F2FF);
  CWarnText = TColor($00004C80);
  CErrBack = TColor($00E4E4FC);
  CErrText = TColor($002020A0);

type
  TControlHack = class(TControl);

var
  GMeasure: TBitmap;

function MeasureCanvas(AFont: TFont): TCanvas;
begin
  if GMeasure = nil then
    GMeasure := TBitmap.Create;
  GMeasure.Canvas.Font.Assign(AFont);
  Result := GMeasure.Canvas;
end;

function TextBox(AFont: TFont; const S: string; AMaxW: Integer; ABold: Boolean = False): TSize;
var
  R: TRect;
  C: TCanvas;
begin
  C := MeasureCanvas(AFont);
  if ABold then
    C.Font.Style := C.Font.Style + [fsBold];
  R := Rect(0, 0, Max(1, AMaxW), 0);
  DrawText(C.Handle, PChar(S), Length(S), R, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  Result.cx := R.Right;
  Result.cy := R.Bottom;
end;

function LineH(AFont: TFont): Integer;
begin
  Result := MeasureCanvas(AFont).TextHeight('Wg');
end;

function CtlH(AFont: TFont): Integer;
begin
  Result := Max(FfPx(24), LineH(AFont) + FfPx(9));
end;

{ TToolCard }

constructor TToolCard.Create(AOwner: TComponent);
begin
  inherited;
  FCells := TList<TCell>.Create;
  BevelOuter := bvNone;
  ParentBackground := False;
  Color := clWhite;
  Caption := '';
  DoubleBuffered := True;
end;

destructor TToolCard.Destroy;
begin
  FreeAndNil(FCells);
  inherited;
end;

procedure TToolCard.SetTitle(const AValue: string);
begin
  FTitle := AValue;
  Invalidate;
end;

procedure TToolCard.Add(ACtl: TControl; AFlags: TCellFlags; AMinW, AHeight: Integer);
var
  C: TCell;
begin
  C := Default(TCell);
  C.Ctl := ACtl;
  C.Flags := AFlags;
  C.MinW := AMinW;
  C.H := AHeight;
  ACtl.Parent := Self;
  { A largura e' sempre a do cartao: o ajuste automatico passaria da borda. }
  if ACtl is TsCheckBox then
    TsCheckBox(ACtl).AutoSize := False
  else if ACtl is TsRadioButton then
    TsRadioButton(ACtl).AutoSize := False;
  FCells.Add(C);
end;

procedure TToolCard.Measure(var ACell: TCell; AMaxW: Integer);
var
  F: TFont;
  S: string;
  Sz: TSize;
  Box: Integer;
begin
  F := TControlHack(ACell.Ctl).Font;
  S := StripHotkey(TControlHack(ACell.Ctl).Text);
  if ACell.Ctl is TCustomLabel then
  begin
    { Os textos destes rotulos nao tem tecla de atalho. }
    S := TControlHack(ACell.Ctl).Text;
    Sz := TextBox(F, S, AMaxW);
    ACell.W := Sz.cx + 1;
    ACell.HH := Sz.cy;
    if (S <> '') and ((cfWrap in ACell.Flags) or (Sz.cy > LineH(F))) then
      ACell.W := AMaxW;
  end
  else if (ACell.Ctl is TsCheckBox) or (ACell.Ctl is TsRadioButton) then
  begin
    Box := FfPx(28);
    Sz := TextBox(F, S, AMaxW - Box);
    ACell.W := Sz.cx + Box;
    ACell.HH := Max(FfPx(20), Sz.cy + FfPx(4));
    if Sz.cy > LineH(F) then
      ACell.W := AMaxW;
  end
  else if ACell.Ctl is TButton then
  begin
    ACell.W := Max(FfPx(ACell.MinW), MeasureCanvas(F).TextWidth(S) + FfPx(26));
    ACell.HH := CtlH(F);
  end
  else
  begin
    ACell.W := FfPx(ACell.MinW);
    if ACell.H > 0 then
      ACell.HH := Round(ACell.H * CtlH(F) / 24)
    else
      ACell.HH := CtlH(F);
  end;
  ACell.W := Min(ACell.W, AMaxW);
end;

function TToolCard.Arrange(AWidth: Integer): Integer;
var
  Pad, GapX, GapY, MaxW, X, Y, I, First, K, RowH, Fills, Extra: Integer;
  C, Next: TCell;

  procedure CloseRow(ALast: Integer);
  var
    J, Dx, Add: Integer;
    D: TCell;
  begin
    if ALast < First then Exit;
    RowH := 0;
    Fills := 0;
    X := Pad;
    for J := First to ALast do
      if FCells[J].Ctl.Visible then
      begin
        RowH := Max(RowH, FCells[J].HH);
        if cfFill in FCells[J].Flags then Inc(Fills);
        Inc(X, FCells[J].W + GapX);
      end;
    if RowH = 0 then Exit;
    Extra := Max(0, Pad + MaxW - (X - GapX));
    Dx := Pad;
    for J := First to ALast do
    begin
      D := FCells[J];
      if not D.Ctl.Visible then Continue;
      if (cfFill in D.Flags) and (Fills > 0) then
      begin
        Add := Extra div Fills;
        Inc(D.W, Add);
        Dec(Extra, Add);
        Dec(Fills);
      end;
      D.L := Dx;
      if D.Ctl is TCustomMemo then
        D.T := Y
      else
        D.T := Y + (RowH - D.HH) div 2;
      Inc(Dx, D.W + GapX);
      FCells[J] := D;
    end;
    Inc(Y, RowH + GapY);
    First := ALast + 1;
  end;

begin
  Pad := FfPx(14);
  GapX := FfPx(8);
  GapY := FfPx(7);
  MaxW := Max(FfPx(80), AWidth - 2 * Pad);
  Y := FfPx(10);
  if FTitle <> '' then
    Inc(Y, TextBox(Font, FTitle, MaxW, True).cy + FfPx(9));
  First := 0;
  X := 0;
  FGrowH := 0;
  for I := 0 to FCells.Count - 1 do
  begin
    C := FCells[I];
    if not C.Ctl.Visible then Continue;
    Measure(C, MaxW);
    FCells[I] := C;
    K := C.W;
    if (cfWithNext in C.Flags) and (I < FCells.Count - 1) then
    begin
      Next := FCells[I + 1];
      Measure(Next, MaxW);
      if K + GapX + Next.W <= MaxW then Inc(K, GapX + Next.W);
    end;
    if (X > 0) and ((cfNewLine in C.Flags) or (cfWrap in C.Flags) or (X + K > MaxW)) then
    begin
      CloseRow(I - 1);
      X := 0;
    end;
    Inc(X, C.W + GapX);
    if cfGrow in C.Flags then
      FGrowH := 1;
  end;
  CloseRow(FCells.Count - 1);
  Result := Y - GapY + FfPx(13);
end;

procedure TToolCard.Place(AExtraHeight: Integer);
var
  C: TCell;
  H: Integer;
begin
  for C in FCells do
    if C.Ctl.Visible then
    begin
      H := C.HH;
      if cfGrow in C.Flags then
        Inc(H, Max(0, AExtraHeight));
      if C.Ctl is TLabel then
      begin
        TLabel(C.Ctl).AutoSize := False;
        TLabel(C.Ctl).WordWrap := True;
      end
      else if C.Ctl is TsCheckBox then
        TsCheckBox(C.Ctl).WordWrap := C.HH > FfPx(26)
      else if C.Ctl is TsRadioButton then
        TsRadioButton(C.Ctl).WordWrap := C.HH > FfPx(26);
      C.Ctl.SetBounds(C.L, C.T, C.W, H);
    end;
end;

procedure TToolCard.Paint;
var
  R: TRect;
begin
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := CCardLine;
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(ClientRect);
  if FTitle = '' then Exit;
  Canvas.Font.Assign(Font);
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Color := CTitle;
  R := Rect(FfPx(14), FfPx(10), ClientWidth - FfPx(14), ClientHeight);
  R := BidiRect(R, ClientWidth);
  DrawText(Canvas.Handle, PChar(FTitle), Length(FTitle), R,
    BidiDrawFlags(DT_WORDBREAK or DT_NOPREFIX));
  { Marca curta no canto do titulo, como a barra dos guias. }
  R := BidiRect(Rect(0, FfPx(10), FfPx(3), FfPx(10) + LineH(Canvas.Font)), ClientWidth);
  Canvas.Brush.Color := CAccent;
  Canvas.FillRect(R);
end;

{ TToolStrip }

constructor TToolStrip.CreateStrip(AOwner: TComponent; AHeader: Boolean);
begin
  inherited Create(AOwner);
  FHeader := AHeader;
  DoubleBuffered := True;
  TabStop := False;
end;

procedure TToolStrip.WMEraseBkgnd(var Msg: TMessage);
begin
  Msg.Result := 1;
end;

procedure TToolStrip.SetSteps(const ATitle, AGuide: string);
var
  I, P, N: Integer;
  S, Mark: string;
begin
  { O guia vem como "1) ... 2) ... 3) ..." em todos os idiomas. }
  FTitle := ATitle;
  FParts := nil;
  S := AGuide;
  N := 1;
  I := Pos('1)', S);
  while I > 0 do
  begin
    Mark := IntToStr(N + 1) + ')';
    P := PosEx(Mark, S, I + 2);
    SetLength(FParts, N);
    FParts[N - 1].A := IntToStr(N);
    if P > 0 then
      FParts[N - 1].B := Trim(Copy(S, I + 2, P - I - 2))
    else
      FParts[N - 1].B := Trim(Copy(S, I + 2, MaxInt));
    I := P;
    Inc(N);
  end;
  Invalidate;
end;

procedure TToolStrip.SetFacts(const AFacts: array of string; const ANote: string; ATone: TToolTone);
var
  I, N: Integer;
begin
  FParts := nil;
  N := 0;
  I := 0;
  while I + 1 <= High(AFacts) do
  begin
    if AFacts[I + 1] <> '' then
    begin
      SetLength(FParts, N + 1);
      FParts[N].A := AFacts[I];
      FParts[N].B := AFacts[I + 1];
      Inc(N);
    end;
    Inc(I, 2);
  end;
  FNote := ANote;
  FTone := ATone;
  Invalidate;
end;

function TToolStrip.Arrange(AWidth: Integer; ACompact: Boolean): Integer;
var
  Pad, X, Y, W, H, I, RowH, MaxW: Integer;
  Sz: TSize;
begin
  Pad := FfPx(16);
  MaxW := Max(FfPx(80), AWidth - 2 * Pad);
  FCompact := ACompact;
  FTitleR := Rect(0, 0, 0, 0);
  FNoteR := Rect(0, 0, 0, 0);
  Y := FfPx(7);
  if FHeader and not ACompact then
  begin
    MeasureCanvas(Font);
    H := LineH(Font) * 14 div 10;
    FTitleR := Rect(Pad, Y, Pad + MaxW, Y + H);
    Inc(Y, H + FfPx(5));
  end;
  X := Pad;
  RowH := 0;
  for I := 0 to High(FParts) do
  begin
    { Resumo compacto: so' o aviso. }
    if ACompact and not FHeader then
    begin
      FParts[I].R := Rect(0, 0, 0, 0);
      Continue;
    end;
    if FHeader then
    begin
      Sz := TextBox(Font, FParts[I].B, MaxW - FfPx(28));
      W := Sz.cx + FfPx(28);
      H := Max(FfPx(20), Sz.cy);
    end
    else
    begin
      Sz := TextBox(Font, FParts[I].B, MaxW, True);
      W := Max(Sz.cx, TextBox(Font, FParts[I].A, MaxW).cx) + FfPx(2);
      H := Sz.cy + LineH(Font) + FfPx(1);
    end;
    W := Min(W, MaxW);
    if (X > Pad) and (X + W > Pad + MaxW) then
    begin
      Inc(Y, RowH + FfPx(4));
      X := Pad;
      RowH := 0;
    end;
    FParts[I].R := Bounds(X, Y, W, H);
    Inc(X, W + FfPx(22));
    RowH := Max(RowH, H);
  end;
  Inc(Y, RowH);
  if FNote <> '' then
  begin
    if RowH > 0 then Inc(Y, FfPx(5));
    H := TextBox(Font, FNote, MaxW - FfPx(16)).cy;
    FNoteR := Rect(Pad, Y, Pad + MaxW, Y + H + FfPx(6));
    Y := FNoteR.Bottom;
  end;
  Result := Y + FfPx(8);
  Invalidate;
end;

procedure TToolStrip.Paint;
var
  C: TCanvas;
  R, D: TRect;
  I, S: Integer;
  Back, Fore: TColor;

  procedure Txt(const AText: string; const ARect: TRect; AFlags: UINT);
  var
    T: TRect;
  begin
    T := BidiRect(ARect, ClientWidth);
    DrawText(C.Handle, PChar(AText), Length(AText), T, BidiDrawFlags(AFlags or DT_NOPREFIX));
  end;

begin
  C := Canvas;
  R := ClientRect;
  if FHeader then C.Brush.Color := CSoft else C.Brush.Color := clWhite;
  C.FillRect(R);
  if FHeader then
  begin
    C.Brush.Color := CAccent;
    C.FillRect(BidiRect(Rect(0, 0, FfPx(3), R.Bottom), ClientWidth));
    C.Brush.Color := CSoftLine;
    C.FillRect(Rect(0, R.Bottom - 1, R.Right, R.Bottom));
  end
  else
  begin
    C.Brush.Color := CCardLine;
    C.FillRect(Rect(0, 0, R.Right, 1));
  end;
  C.Font.Assign(Font);
  if FTitleR.Bottom > 0 then
  begin
    C.Font.Height := C.Font.Height * 13 div 10;
    C.Font.Style := [fsBold];
    C.Font.Color := CTitle;
    C.Brush.Style := bsClear;
    Txt(FTitle, FTitleR, DT_SINGLELINE or DT_VCENTER or DT_END_ELLIPSIS);
    C.Font.Assign(Font);
  end;
  for I := 0 to High(FParts) do
  begin
    R := FParts[I].R;
    if R.Bottom = 0 then Continue;
    if FHeader then
    begin
      S := FfPx(20);
      D := BidiRect(Bounds(R.Left, R.Top + (R.Height - S) div 2, S, S), ClientWidth);
      C.Brush.Style := bsSolid;
      C.Brush.Color := CAccent;
      C.Pen.Color := CAccent;
      C.Ellipse(D);
      C.Brush.Style := bsClear;
      C.Font.Color := clWhite;
      C.Font.Style := [fsBold];
      DrawText(C.Handle, PChar(FParts[I].A), -1, D, DT_CENTER or DT_VCENTER or DT_SINGLELINE);
      C.Font.Style := [];
      C.Font.Color := CTitle;
      S := TextBox(Font, FParts[I].B, R.Width - FfPx(26)).cy;
      Txt(FParts[I].B, Rect(R.Left + FfPx(26), R.Top + (R.Height - S) div 2, R.Right + FfPx(2),
        R.Bottom + 1), DT_WORDBREAK);
    end
    else
    begin
      C.Brush.Style := bsClear;
      C.Font.Style := [];
      C.Font.Color := CMuted;
      Txt(FParts[I].A, R, DT_SINGLELINE or DT_END_ELLIPSIS);
      C.Font.Style := [fsBold];
      C.Font.Color := CTitle;
      Txt(FParts[I].B, Rect(R.Left, R.Top + LineH(Font) + FfPx(1), R.Right + FfPx(2), R.Bottom + 1),
        DT_WORDBREAK);
    end;
  end;
  if FNote <> '' then
  begin
    case FTone of
      ttWarn: begin Back := CWarnBack; Fore := CWarnText; end;
      ttError: begin Back := CErrBack; Fore := CErrText; end;
    else
      Back := clWhite;
      Fore := CMuted;
    end;
    C.Brush.Style := bsSolid;
    C.Brush.Color := Back;
    C.FillRect(FNoteR);
    C.Brush.Style := bsClear;
    C.Font.Style := [];
    C.Font.Color := Fore;
    if FTone = ttInfo then S := 0 else S := FfPx(8);
    Txt(FNote, Rect(FNoteR.Left + S, FNoteR.Top + FfPx(3), FNoteR.Right - S, FNoteR.Bottom), DT_WORDBREAK);
  end;
end;

{ TToolTabForm }

constructor TToolTabForm.CreateTool(AOwner: TComponent);
var
  I: Integer;
  Item: TMenuItem;

  function FootBtn(AClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(FFooter);
    Result.Parent := FFooter;
    Result.OnClick := AClick;
  end;

begin
  inherited CreateNew(AOwner);
  Visible := False;
  Position := poDesigned;
  BorderIcons := [];
  BorderStyle := bsNone;
  KeyPreview := True;
  HelpKeyword := 'ff-nofit';
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  FBusy := True;
  FCards := TObjectList<TToolCard>.Create(False);

  FHeader := TToolStrip.CreateStrip(Self, True);
  FHeader.Parent := Self;
  FHeader.Align := alTop;

  FFooter := TPanel.Create(Self);
  FFooter.Parent := Self;
  FFooter.Align := alBottom;
  FFooter.BevelOuter := bvNone;
  FFooter.ParentBackground := False;
  FFooter.Color := CFooter;
  FFooter.Caption := '';
  FFooter.HelpKeyword := 'ff-nofit';
  with TPaintBox.Create(FFooter) do
  begin
    Parent := FFooter;
    Align := alTop;
    Height := 1;
    OnPaint := FooterPaintLine;
  end;

  FFacts := TToolStrip.CreateStrip(Self, False);
  FFacts.Parent := Self;
  FFacts.Align := alBottom;

  Body := TScrollBox.Create(Self);
  Body.Parent := Self;
  Body.Align := alClient;
  Body.BorderStyle := bsNone;
  Body.HorzScrollBar.Visible := False;
  Body.VertScrollBar.Tracking := True;
  Body.HelpKeyword := 'ff-nofit';

  FMenu := TPopupMenu.Create(Self);
  FMenu.OnPopup := MenuPopup;
  for I := 0 to 7 do
  begin
    Item := TMenuItem.Create(FMenu);
    if I in [1, 6] then
      Item.Caption := '-'
    else
      Item.OnClick := MenuClick;
    Item.Tag := I;
    FMenu.Items.Add(Item);
  end;

  Build;
  BtnPreview := FootBtn(PreviewClick);
  BtnReset := FootBtn(ResetClick);
  BtnAskAI := FootBtn(AskClick);
  BtnOk := FootBtn(ConfirmClick);
  BtnCancel := FootBtn(CancelClick);

  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 250;
  FTimer.OnTimer := TimerTick;

  ResetOptions;
  try
    if FileExists(PrefsFile) then
    begin
      var Ini := TMemIniFile.Create(PrefsFile, TEncoding.UTF8);
      try
        LoadPrefs(Ini);
      finally
        Ini.Free;
      end;
    end;
  except
    { Sem preferencias: ficam os padroes. }
  end;
  FBusy := False;
  Relocalize;
end;

destructor TToolTabForm.Destroy;
begin
  FBusy := True;
  FreeAndNil(FCards);
  inherited;
end;

function TToolTabForm.PrefsFile: string;
begin
  Result := FastFileTempPath('ToolTabs.ini');
end;

procedure TToolTabForm.RememberOptions;
var
  Ini: TMemIniFile;
begin
  try
    EnsureFastFileTempDir;
    Ini := TMemIniFile.Create(PrefsFile, TEncoding.UTF8);
    try
      SavePrefs(Ini);
      Ini.UpdateFile;
    finally
      Ini.Free;
    end;
  except
    { Preferencia nao gravada nao impede a operacao. }
  end;
end;

procedure TToolTabForm.CreateWnd;
begin
  inherited;
  DragAcceptFiles(Handle, True);
end;

procedure TToolTabForm.ApplyTexts;
begin
  FHeader.SetSteps(Caption, GuideText);
  BtnPreview.Caption := TrText('Preview');
  BtnReset.Caption := TrText('Prefs.ResetDefaults');
  BtnAskAI.Caption := TrText('MergeFiles.TalkToAI');
  BtnOk.Caption := OkText;
  BtnCancel.Caption := TrText('Cancel');
end;

function TToolTabForm.GuideText: string;
begin
  Result := '';
end;

function TToolTabForm.OkText: string;
begin
  Result := TrText('Confirm');
end;

procedure TToolTabForm.UpdateState;
begin
end;

procedure TToolTabForm.UpdateFacts;
begin
end;

procedure TToolTabForm.ResetOptions;
begin
end;

procedure TToolTabForm.LoadPrefs(AIni: TCustomIniFile);
begin
end;

procedure TToolTabForm.SavePrefs(AIni: TCustomIniFile);
begin
end;

procedure TToolTabForm.DropPaths(const APaths: TArray<string>);
begin
end;

function TToolTabForm.AcceptsFolders: Boolean;
begin
  Result := False;
end;

function TToolTabForm.PreviewWork: TToolPreviewWork;
begin
  Result := nil;
end;

procedure TToolTabForm.Relocalize;
begin
  ApplyTexts;
  UpdateState;
  FlushFacts;
end;

procedure TToolTabForm.WMFfLanguageChanged(var Msg: TMessage);
begin
  Relocalize;
end;

procedure TToolTabForm.Changed(Sender: TObject);
begin
  if FBusy or (csDestroying in ComponentState) then Exit;
  FBusy := True;
  try
    UpdateState;
  finally
    FBusy := False;
  end;
  Relayout;
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TToolTabForm.TimerTick(Sender: TObject);
begin
  FlushFacts;
end;

procedure TToolTabForm.FlushFacts;
begin
  FTimer.Enabled := False;
  try
    UpdateFacts;
  except
    { Arquivo preso ou unidade fora do ar: o erro aparece ao confirmar. }
    on E: Exception do
      SetFacts([], E.Message, ttWarn);
  end;
  { O resumo so' aparece depois de arrumado. }
  Relayout;
end;

procedure TToolTabForm.SetFacts(const AFacts: array of string; const ANote: string; ATone: TToolTone);
begin
  FFacts.SetFacts(AFacts, ANote, ATone);
end;

function TToolTabForm.SummaryText: string;
var
  P: TToolStrip.TPart;
begin
  Result := '';
  for P in FFacts.FParts do
    Result := Result + P.A + ' ' + P.B + #13#10;
  Result := Result + FFacts.Note;
end;

function TToolTabForm.FileFacts(const APath: string; const AKnownLines: Int64): string;
var
  L: TTextLayout;
  Eol: string;
  DT: TDateTime;

  procedure Put(const AName, AValue: string);
  begin
    if AValue = '' then Exit;
    if Result <> '' then Result := Result + '     ';
    Result := Result + AName + ': ' + AValue;
  end;

begin
  Result := '';
  if (APath = '') or not FileExists(APath) then Exit;
  L := TextLayoutOf(APath);
  Put(TrText('Assistant.Offer.FileInfo.Size'), FormatByteSize(L.Size));
  if AKnownLines > 0 then
    Put(TrText('Assistant.Offer.FileInfo.Lines'), FormatNumber(AKnownLines));
  Put(TrText('FileFormat.Enc.Title'), L.Enc);
  if EolKindForFile(APath) = lekMixed then Eol := TrText('FileFormat.EOL.Mixed')
  else if Pos(#13, string(L.Eol)) = 0 then Eol := 'LF'
  else if Pos(#10, string(L.Eol)) = 0 then Eol := 'CR'
  else Eol := 'CRLF';
  Put(TrText('FileFormat.EOL.Title'), Eol);
  if FileAge(APath, DT) then
    Put(TrText('Assistant.Offer.FileInfo.Modified'), DateTimeToStr(DT));
end;

function TToolTabForm.NewCard(AColumn: Integer): TToolCard;
begin
  Result := TToolCard.Create(Self);
  Result.Parent := Body;
  Result.Column := AColumn;
  FCards.Add(Result);
end;

function TToolTabForm.NewLabel(ACard: TToolCard; AMuted: Boolean): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := ACard;
  Result.Transparent := True;
  Result.ShowAccelChar := False;
  if AMuted then
    Result.Font.Color := CMuted;
end;

function TToolTabForm.NewButton(ACard: TToolCard; AOnClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := ACard;
  Result.OnClick := AOnClick;
end;

procedure TToolTabForm.FooterPaintLine(Sender: TObject);
begin
  TPaintBox(Sender).Canvas.Brush.Color := CCardLine;
  TPaintBox(Sender).Canvas.FillRect(TPaintBox(Sender).ClientRect);
end;

procedure TToolTabForm.LayoutFooter;
var
  Btns: array[0..4] of TButton;
  W: array[0..4] of Integer;
  I, X, Y, H, Gap, Pad, Total, LeftW, RightW: Integer;
begin
  Btns[0] := BtnPreview; Btns[1] := BtnReset; Btns[2] := BtnAskAI; Btns[3] := BtnOk;
  Btns[4] := BtnCancel;
  Gap := FfPx(8);
  Pad := FfPx(12);
  H := CtlH(Font) + FfPx(3);
  for I := 0 to 4 do
    W[I] := Min(ClientWidth - 2 * Pad, Max(FfPx(84),
      MeasureCanvas(Btns[I].Font).TextWidth(StripHotkey(Btns[I].Caption)) + FfPx(28)));
  LeftW := W[0] + Gap + W[1];
  RightW := W[2] + Gap + W[3] + Gap + W[4];
  Total := LeftW + 2 * Gap + RightW;
  Y := FfPx(9);
  if (Total <= ClientWidth - 2 * Pad) or
     (Max(LeftW, RightW) <= ClientWidth - 2 * Pad) then
  begin
    Btns[0].SetBounds(Pad, Y, W[0], H);
    Btns[1].SetBounds(Pad + W[0] + Gap, Y, W[1], H);
    if Total > ClientWidth - 2 * Pad then
      Inc(Y, H + FfPx(6));
    X := ClientWidth - Pad;
    for I := 4 downto 2 do
    begin
      Dec(X, W[I]);
      Btns[I].SetBounds(X, Y, W[I], H);
      Dec(X, Gap);
    end;
  end
  else
  begin
    X := Pad;
    for I := 0 to 4 do
    begin
      if (X > Pad) and (X + W[I] > ClientWidth - Pad) then
      begin
        X := Pad;
        Inc(Y, H + FfPx(6));
      end;
      Btns[I].SetBounds(X, Y, W[I], H);
      Inc(X, W[I] + Gap);
    end;
  end;
  FFooter.Height := Y + H + FfPx(9);
end;

procedure TToolTabForm.Relayout;
var
  BL: IInterface;
  Pass, W, M, Gap, ColW, I, Total, Extra, PairExtra, GrowI, Free: Integer;
  Y: array[0..2] of Integer;
  Pos: TArray<TRect>;
  Hosts: TArray<TWinControl>;
  Two, Compact: Boolean;
  C: TToolCard;
begin
  if FBusy or (FCards = nil) or (BtnCancel = nil) or (ClientWidth < FfPx(60)) then Exit;
  FBusy := True;
  DisableAlign;
  try
    Hosts := [Body, FFooter];
    for C in FCards do
      Hosts := Hosts + [TWinControl(C)];
    BL := BidiLayoutScope(Hosts);
    LayoutFooter;
    FHeader.Height := FHeader.Arrange(ClientWidth, ClientHeight < FfPx(430));
    FFacts.Height := FFacts.Arrange(ClientWidth, False);
    { Janela baixa: as opcoes ficam com o espaco. O resumo vira so' o aviso; depois sai o guia. }
    Free := ClientHeight - FFooter.Height - FFacts.Height;
    Compact := Free < FfPx(200);
    if Compact then
    begin
      Inc(Free, FFacts.Height);
      FFacts.Height := FFacts.Arrange(ClientWidth, True);
      if FFacts.Note <> '' then Dec(Free, FFacts.Height);
    end;
    FHeader.Visible := Free - FHeader.Height >= ClientHeight * 4 div 10;
    FFacts.Visible := (Free >= ClientHeight div 4) and not (Compact and (FFacts.Note = ''));
    { alBottom empilha pela posicao: um resumo que cresce iria para baixo dos botoes. }
    FFooter.Top := ClientHeight - FFooter.Height;
    FFacts.Top := FFooter.Top - FFacts.Height;
  finally
    EnableAlign;
    BL := nil;
  end;
  Realign;
  Body.DisableAlign;
  try
    BL := BidiLayoutScope(Hosts);
    M := FfPx(12);
    Gap := FfPx(10);
    for Pass := 1 to 2 do
    begin
      W := Body.ClientWidth;
      Two := W >= Round(FfPx(860) * CtlH(Font) / FfPx(24));
      Y[0] := M; Y[1] := M; Y[2] := M;
      GrowI := -1;
      PairExtra := 0;
      SetLength(Pos, FCards.Count);
      for I := 0 to FCards.Count - 1 do
      begin
        C := FCards[I];
        if not C.Visible then Continue;
        if Two and (C.Column > 0) then
        begin
          ColW := (W - 2 * M - Gap) div 2;
          Pos[I] := Bounds(M + (C.Column - 1) * (ColW + Gap), Y[C.Column], ColW, C.Arrange(ColW));
          { Dois cartoes lado a lado terminam na mesma altura. }
          if (C.Column = 2) and (I > 0) and FCards[I - 1].Visible and (FCards[I - 1].Column = 1) and
             (Pos[I].Top = Pos[I - 1].Top) then
          begin
            Extra := Pos[I - 1].Bottom - Pos[I].Bottom;
            Pos[I].Bottom := Max(Pos[I].Bottom, Pos[I - 1].Bottom);
            Pos[I - 1].Bottom := Pos[I].Bottom;
            if C.CanGrow > 0 then PairExtra := Max(0, Extra);
            Y[1] := Pos[I].Bottom + Gap;
          end;
          Y[C.Column] := Pos[I].Bottom + Gap;
        end
        else
        begin
          Y[1] := Max(Y[1], Y[2]);
          Pos[I] := Bounds(M, Y[1], W - 2 * M, C.Arrange(W - 2 * M));
          Y[1] := Pos[I].Bottom + Gap;
          Y[2] := Y[1];
        end;
        if C.CanGrow > 0 then GrowI := I;
      end;
      Total := Max(Y[1], Y[2]) - Gap + M;
      Extra := 0;
      if GrowI >= 0 then
      begin
        C := FCards[GrowI];
        if Pos[GrowI].Bottom + M >= Total then
          Extra := Max(0, Body.ClientHeight - Total)
        else if C.Column = 0 then
        begin
          { Largura toda com cartoes abaixo: eles descem. }
          Extra := Max(0, Body.ClientHeight - Total);
          for I := GrowI + 1 to FCards.Count - 1 do
            if FCards[I].Visible then Pos[I].Offset(0, Extra);
        end;
        Inc(Pos[GrowI].Bottom, Extra);
        if (GrowI > 0) and (Pos[GrowI - 1].Top = Pos[GrowI].Top) then
          Pos[GrowI - 1].Bottom := Pos[GrowI].Bottom;
        Inc(Extra, PairExtra);
      end;
      for I := 0 to FCards.Count - 1 do
        if FCards[I].Visible then
        begin
          FCards[I].SetBounds(Pos[I].Left, Pos[I].Top - Body.VertScrollBar.Position,
            Pos[I].Width, Pos[I].Height);
          FCards[I].Place(IfThen(I = GrowI, Extra, 0));
          FCards[I].Invalidate;
        end;
      { Margem de baixo dentro da rolagem. }
      Body.VertScrollBar.Margin := M;
      Body.EnableAlign;
      Body.DisableAlign;
      if Body.ClientWidth = W then Break;
    end;
  finally
    BL := nil;
    Body.EnableAlign;
    FBusy := False;
  end;
end;

procedure TToolTabForm.Resize;
begin
  inherited;
  Relayout;
end;

procedure TToolTabForm.CMShowingChanged(var Msg: TMessage);
begin
  inherited;
  RelayoutLater;
end;

procedure TToolTabForm.RelayoutLater;
begin
  if HandleAllocated then PostMessage(Handle, WM_TOOL_RELAYOUT, 0, 0);
end;

procedure TToolTabForm.WMRelayoutLater(var Msg: TMessage);
begin
  if csDestroying in ComponentState then Exit;
  Relayout;
  { O skin guarda a pintura das posicoes anteriores (visivel da direita para a esquerda). }
  if HandleAllocated then
    RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_ALLCHILDREN);
end;

procedure TToolTabForm.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  Relayout;
end;

procedure TToolTabForm.CancelClick(Sender: TObject);
begin
  if Assigned(FOnCancel) then FOnCancel(Self);
end;

procedure TToolTabForm.ConfirmClick(Sender: TObject);
begin
  if Assigned(FOnConfirm) then FOnConfirm(Self);
end;

procedure TToolTabForm.AskClick(Sender: TObject);
begin
  FlushFacts;
  if Assigned(FOnAskAI) then FOnAskAI(Self);
end;

procedure TToolTabForm.ResetClick(Sender: TObject);
begin
  FBusy := True;
  try
    ResetOptions;
  finally
    FBusy := False;
  end;
  RememberOptions;
  Changed(nil);
end;

procedure TToolTabForm.PreviewClick(Sender: TObject);
var
  W: TToolPreviewWork;
begin
  W := PreviewWork();
  if Assigned(W) then
    ShowToolPreview(Self, Caption, W);
end;

procedure TToolTabForm.CMDialogKey(var Msg: TCMDialogKey);
begin
  if (Msg.CharCode = VK_ESCAPE) and Assigned(FOnCancel) then
  begin
    Msg.Result := 1;
    FOnCancel(Self);
    Exit;
  end;
  inherited;
end;

procedure TToolTabForm.WMDropFiles(var Msg: TWMDropFiles);
var
  I, N: Integer;
  S: string;
  L: TArray<string>;
begin
  try
    for I := 0 to Integer(DragQueryFile(Msg.Drop, $FFFFFFFF, nil, 0)) - 1 do
    begin
      N := DragQueryFile(Msg.Drop, I, nil, 0);
      SetLength(S, N);
      DragQueryFile(Msg.Drop, I, PChar(S), N + 1);
      if FileExists(S) or (AcceptsFolders and DirectoryExists(S)) then L := L + [S];
    end;
  finally
    DragFinish(Msg.Drop);
  end;
  Msg.Result := 0;
  if Length(L) > 0 then
  begin
    DropPaths(L);
    Changed(nil);
  end;
end;

procedure TToolTabForm.AttachEditMenu(AMemo: TCustomMemo);
begin
  TMemo(AMemo).PopupMenu := FMenu;
end;

procedure TToolTabForm.MenuPopup(Sender: TObject);
const
  KEYS: array[0..7] of string = ('Undo', '', 'Cut', 'Copy', 'Paste', 'Delete', '', 'Select All');
var
  E: TCustomEdit;
  I: Integer;
  Sel: Boolean;
begin
  FMenu.BiDiMode := Application.BiDiMode;
  for I := 0 to 7 do
    if KEYS[I] <> '' then
      FMenu.Items[I].Caption := TrText(KEYS[I]);
  if not (FMenu.PopupComponent is TCustomEdit) then Exit;
  E := TCustomEdit(FMenu.PopupComponent);
  Sel := E.SelLength > 0;
  FMenu.Items[0].Enabled := E.CanUndo;
  FMenu.Items[2].Enabled := Sel;
  FMenu.Items[3].Enabled := Sel;
  FMenu.Items[4].Enabled := Clipboard.HasFormat(CF_UNICODETEXT);
  FMenu.Items[5].Enabled := Sel;
  FMenu.Items[7].Enabled := E.GetTextLen > 0;
end;

procedure TToolTabForm.MenuClick(Sender: TObject);
var
  E: TCustomEdit;
begin
  if not (FMenu.PopupComponent is TCustomEdit) then Exit;
  E := TCustomEdit(FMenu.PopupComponent);
  case TMenuItem(Sender).Tag of
    0: E.Undo;
    2: E.CutToClipboard;
    3: E.CopyToClipboard;
    4: E.PasteFromClipboard;
    5: E.ClearSelection;
    7: E.SelectAll;
  end;
end;

function TToolTabForm.TryScrollWheelAt(const ScreenPt: TPoint; WheelDelta: Integer): Boolean;
begin
  Result := ScrollTabWheelAt(Self, Body, ScreenPt, WheelDelta);
end;

function ScrollTabWheelAt(AForm: TWinControl; AScroll: TScrollBox; const AScreenPt: TPoint;
  AWheelDelta: Integer): Boolean;
var
  C: TWinControl;
  Steps, Lines, I, StepPx: Integer;
begin
  Result := False;
  { IsWindowVisible: aba inactiva mantem Visible=True mas HWND oculto; sem isto o ScrollBox
    (mesmo rect do PageControl) rouba a roda da ListView. }
  if (AWheelDelta = 0) or not AForm.HandleAllocated or not IsWindowVisible(AForm.Handle) then Exit;
  if (GetKeyState(VK_CONTROL) and $8000) <> 0 then Exit;
  if not Assigned(AScroll) or not AScroll.HandleAllocated or
     not IsWindowVisible(AScroll.Handle) then Exit;
  C := FindVCLWindow(AScreenPt);
  if (C = nil) or not AForm.ContainsControl(C) then Exit;

  { Prefer an inner control that already has its own vertical scrollbar. }
  while Assigned(C) and (C <> AForm) do
  begin
    if (C <> AScroll) and C.HandleAllocated and
       ((GetWindowLong(C.Handle, GWL_STYLE) and WS_VSCROLL) <> 0) then
    begin
      Steps := Max(1, Abs(AWheelDelta) div WHEEL_DELTA);
      if C is TCustomMemo then
        SendMessage(C.Handle, EM_LINESCROLL, 0, -Sign(AWheelDelta) * Steps * 3)
      else
        for I := 1 to Steps * 3 do
          if AWheelDelta > 0 then
            C.Perform(WM_VSCROLL, SB_LINEUP, 0)
          else
            C.Perform(WM_VSCROLL, SB_LINEDOWN, 0);
      Exit(True);
    end;
    C := C.Parent;
  end;

  if AScroll.VertScrollBar.Range <= AScroll.ClientHeight then Exit;
  Lines := Mouse.WheelScrollLines;
  if (Lines < 1) or (DWORD(Lines) = WHEEL_PAGESCROLL) then
    Lines := 3;
  StepPx := AWheelDelta * Lines * FfPx(24) div WHEEL_DELTA;
  if StepPx = 0 then Exit;
  AScroll.VertScrollBar.Position := AScroll.VertScrollBar.Position - StepPx;
  Result := True;
end;

{ Previa }

type
  TPreviewThread = class(TThread)
  private
    FWork: TToolPreviewWork;
  public
    Text: string;
    Percent: Integer;
    constructor Create(const AWork: TToolPreviewWork);
    procedure Execute; override;
  end;

  TToolPreviewForm = class(TForm)
  private
    FMemo: TMemo;
    FState: TLabel;
    FFoot: TPanel;
    FCopy, FClose: TButton;
    FTimer: TTimer;
    FThread: TPreviewThread;
    procedure Tick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure FootResize(Sender: TObject);
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    destructor Destroy; override;
  end;

constructor TPreviewThread.Create(const AWork: TToolPreviewWork);
begin
  inherited Create(True);
  FWork := AWork;
end;

procedure TPreviewThread.Execute;
begin
  try
    Text := FWork(
      procedure(ACounting: Boolean; const ADone, ATotal: Int64; APart: Integer)
      begin
        if ATotal > 0 then Percent := Integer(ADone * 100 div ATotal);
      end,
      function: Boolean
      begin
        Result := Terminated;
      end);
  except
    on EAbort do;
    on E: Exception do
      Text := E.Message;
  end;
end;

destructor TToolPreviewForm.Destroy;
begin
  if FThread <> nil then
  begin
    FThread.Terminate;
    FThread.WaitFor;
    FreeAndNil(FThread);
  end;
  inherited;
end;

procedure TToolPreviewForm.Tick(Sender: TObject);
begin
  if FThread = nil then Exit;
  if not FThread.Finished then
  begin
    FState.Caption := TrText('Anon.Progress.EtaCalc') + ' ' + IntToStr(FThread.Percent) + '%';
    Exit;
  end;
  FTimer.Enabled := False;
  FState.Caption := '';
  FMemo.Lines.Text := FThread.Text;
  FCopy.Enabled := FThread.Text <> '';
end;

procedure TToolPreviewForm.CopyClick(Sender: TObject);
begin
  Clipboard.AsText := FMemo.Text;
end;

procedure TToolPreviewForm.FootResize(Sender: TObject);
var
  BL: IInterface;
  X, W, H, Y: Integer;
begin
  if (FClose = nil) or (FState = nil) then Exit;
  BL := BidiLayoutScope([FFoot]);
  H := CtlH(Font) + FfPx(3);
  Y := (FFoot.ClientHeight - H) div 2;
  X := FFoot.ClientWidth - FfPx(12);
  W := Max(FfPx(84), TextBox(Font, FClose.Caption, MaxInt div 2).cx + FfPx(28));
  Dec(X, W);
  FClose.SetBounds(X, Y, W, H);
  W := Max(FfPx(84), TextBox(Font, FCopy.Caption, MaxInt div 2).cx + FfPx(28));
  Dec(X, W + FfPx(8));
  FCopy.SetBounds(X, Y, W, H);
  FState.SetBounds(FfPx(12), (FFoot.ClientHeight - LineH(Font)) div 2, Max(0, X - FfPx(24)), LineH(Font));
end;

procedure TToolPreviewForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
  inherited;
end;

procedure ShowToolPreview(AOwner: TComponent; const ATitle: string; const AWork: TToolPreviewWork);
var
  F: TToolPreviewForm;
begin
  F := TToolPreviewForm.CreateNew(AOwner);
  try
    F.Caption := TrText('Preview') + ' - ' + ATitle;
    F.KeyPreview := True;
    F.Font.Name := 'Segoe UI';
    F.Font.Size := 9;
    F.BorderIcons := [biSystemMenu, biMaximize];
    FfPrepareDialog(F, 760, 460);
    F.FFoot := TPanel.Create(F);
    F.FFoot.Parent := F;
    F.FFoot.Align := alBottom;
    F.FFoot.Height := FfPx(46);
    F.FFoot.BevelOuter := bvNone;
    F.FFoot.Caption := '';
    F.FFoot.ParentBackground := False;
    F.FFoot.Color := CFooter;
    F.FFoot.HelpKeyword := 'ff-nofit';
    F.FCopy := TButton.Create(F);
    F.FCopy.Parent := F.FFoot;
    F.FCopy.Caption := TrText('Copy');
    F.FCopy.Enabled := False;
    F.FCopy.OnClick := F.CopyClick;
    F.FClose := TButton.Create(F);
    F.FClose.Parent := F.FFoot;
    F.FClose.Caption := TrText('Close');
    F.FClose.ModalResult := mrCancel;
    F.FState := TLabel.Create(F);
    F.FState.Parent := F.FFoot;
    F.FState.AutoSize := False;
    F.FState.Font.Color := CMuted;
    F.FMemo := TMemo.Create(F);
    F.FMemo.Parent := F;
    F.FMemo.Align := alClient;
    F.FMemo.ReadOnly := True;
    F.FMemo.WordWrap := False;
    F.FMemo.ScrollBars := ssBoth;
    F.FMemo.Font.Name := 'Consolas';
    F.FMemo.Font.Size := 10;
    F.FMemo.Color := clWhite;
    { Conteudo de arquivo: sempre da esquerda para a direita. }
    BidiKeepLtr(F.FMemo);
    F.FFoot.OnResize := F.FootResize;
    F.FootResize(nil);
    F.FThread := TPreviewThread.Create(AWork);
    F.FTimer := TTimer.Create(F);
    F.FTimer.Interval := 80;
    F.FTimer.OnTimer := F.Tick;
    F.FThread.Start;
    F.ShowModal;
  finally
    F.Free;
  end;
end;

initialization

finalization
  FreeAndNil(GMeasure);

end.
