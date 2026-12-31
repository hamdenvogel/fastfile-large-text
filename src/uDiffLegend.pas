unit uDiffLegend;

{ Legenda do FastMerge: a cor e a quantidade de cada tipo de diferenca. Clicar em um tipo vai para
  a proxima diferenca dele. As cores que nao sao de um tipo vem depois, sem quantidade. Quebra em
  varias linhas conforme a largura. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, Vcl.Graphics,
  Vcl.Controls, uHugeDiff;

type
  TDiffLegendPick = procedure(AKind: THdKind) of object;

  TDiffLegend = class(TGraphicControl)
  private
    FItems: array of record
      Text: string;
      Color: TColor;
      Mark: string;            { sinal no lugar da cor }
      Kind: Integer;           { -1: so' informa }
      Count: Int64;
      R: TRect;
    end;
    FCounts: THdKindCounts;
    FReady: Boolean;
    FShowSeen: Boolean;
    FHot: Integer;
    FOnPick: TDiffLegendPick;
    procedure Build;
    function ItemAt(X, Y: Integer): Integer;
    function RowH: Integer;
    procedure CMMouseLeave(var Msg: TMessage); message CM_MOUSELEAVE;
    procedure CMHintShow(var Msg: TCMHintShow); message CM_HINTSHOW;
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    { AShowSeen: ha' diferencas revisadas. True: a legenda mudou de tamanho; a tela precisa ser arrumada. }
    function SetCounts(const ACounts: THdKindCounts; AReady: Boolean; AShowSeen: Boolean = False): Boolean;
    procedure ApplyLanguage;
    { Arruma os itens na largura e devolve a altura. }
    function Arrange(AWidth: Integer): Integer;
    function ItemCount: Integer;
    function ItemText(I: Integer): string;
    function ItemRect(I: Integer): TRect;
    property OnPick: TDiffLegendPick read FOnPick write FOnPick;
    property Font;
  end;

implementation

uses
  System.Math, uDiffMergeView, uI18n;

const
  cPad = 6;
  cGap = 5;

constructor TDiffLegend.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  ShowHint := True;
  FHot := -1;
  Build;
end;

procedure TDiffLegend.Build;
const
  cKeys: array[THdKind] of string = ('FMx.Legend.Changed', 'FMx.Legend.OnlyLeft',
    'FMx.Legend.OnlyRight', 'FMx.Legend.Moved', 'FMx.Legend.Conflict', 'FMx.Legend.Ignored',
    'FMx.Legend.Pending');
  cColors: array[THdKind] of TColor = (cDvDiff, cDvDiff, cDvDiff, cDvMoved, cDvConflict, cDvTrivial,
    cDvPending);
var
  K: THdKind;

  procedure Add(const AKey: string; AColor: TColor; const AMark: string; AKind: Integer; const ACount: Int64);
  begin
    SetLength(FItems, Length(FItems) + 1);
    with FItems[High(FItems)] do
    begin
      Text := TrText(AKey);
      if AKind >= 0 then
        if FReady then Text := Text + ': ' + FormatFloat('#,##0', ACount);
      Text := DvUiText(Text);
      Color := AColor;
      Mark := AMark;
      Kind := AKind;
      Count := ACount;
    end;
  end;

begin
  FItems := nil;
  FHot := -1;
  for K := Low(THdKind) to High(THdKind) do
    { Os menos comuns so' aparecem quando existem. }
    if (K in [hkChanged, hkOnlyLeft, hkOnlyRight, hkPending]) or (FCounts[K] > 0) then
      Add(cKeys[K], cColors[K], '', Ord(K), FCounts[K]);
  Add('FMx.Legend.Current', cDvSel, '', -1, 0);
  if FShowSeen then Add('FMx.Legend.Seen', cDvSeen, '', -1, 0);
  Add('FMx.Legend.Words', cDvWord, '', -1, 0);
  Add('FMx.Legend.Extra', cDvExtra, '', -1, 0);
  Add('FMx.Legend.Ghost', cDvGhost, '', -1, 0);
  Add('FMx.Legend.Other', clNone, #$00AB' '#$00BB, -1, 0);
  Add('FMx.Legend.Edited', clNone, '*', -1, 0);
end;

function TDiffLegend.SetCounts(const ACounts: THdKindCounts; AReady, AShowSeen: Boolean): Boolean;
var
  H: Integer;
begin
  Result := False;
  if (AReady = FReady) and (AShowSeen = FShowSeen) and CompareMem(@ACounts, @FCounts, SizeOf(FCounts)) then Exit;
  FCounts := ACounts;
  FReady := AReady;
  FShowSeen := AShowSeen;
  H := Height;
  Build;
  Result := Arrange(Width) <> H;
  Invalidate;
end;

procedure TDiffLegend.ApplyLanguage;
begin
  Build;
  Arrange(Width);
  Invalidate;
end;

function TDiffLegend.RowH: Integer;
begin
  Canvas.Font.Assign(Font);
  Result := Canvas.TextHeight('Wg') + 6;
end;

function TDiffLegend.Arrange(AWidth: Integer): Integer;
var
  I, X, Y, W, H, Sw: Integer;
  Bmp: TBitmap;
begin
  { Sem depender de janela: tambem vale antes de a aba aparecer. }
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(Font);
    H := Bmp.Canvas.TextHeight('Wg') + 6;
    X := 0;
    Y := 0;
    for I := 0 to High(FItems) do
    begin
      if FItems[I].Mark <> '' then Sw := Bmp.Canvas.TextWidth(FItems[I].Mark) else Sw := H - 8;
      W := Min(Sw + cGap + Bmp.Canvas.TextWidth(FItems[I].Text) + 2 * cPad, Max(40, AWidth));
      if (X > 0) and (X + W > AWidth) then
      begin
        X := 0;
        Inc(Y, H);
      end;
      FItems[I].R := Rect(X, Y, X + W, Y + H);
      Inc(X, W + 2);
    end;
    Result := Y + H;
  finally
    Bmp.Free;
  end;
end;

function TDiffLegend.ItemCount: Integer;
begin
  Result := Length(FItems);
end;

function TDiffLegend.ItemText(I: Integer): string;
begin
  Result := FItems[I].Text;
end;

function TDiffLegend.ItemRect(I: Integer): TRect;
begin
  Result := FItems[I].R;
end;

procedure TDiffLegend.Paint;
var
  I, X, H: Integer;
  R, Q: TRect;
begin
  Canvas.Font.Assign(Font);
  Canvas.Brush.Color := clBtnFace;
  Canvas.FillRect(ClientRect);
  H := RowH;
  for I := 0 to High(FItems) do
  begin
    R := FItems[I].R;
    if I = FHot then
    begin
      Canvas.Brush.Color := cl3DLight;
      Canvas.FillRect(R);
    end;
    X := R.Left + cPad;
    if FItems[I].Mark <> '' then
    begin
      Canvas.Brush.Style := bsClear;
      Canvas.Font.Color := clGrayText;
      Canvas.TextOut(X, R.Top + 3, FItems[I].Mark);
      Inc(X, Canvas.TextWidth(FItems[I].Mark));
    end
    else
    begin
      Q := Rect(X, R.Top + 4, X + H - 8, R.Top + H - 4);
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := FItems[I].Color;
      Canvas.Pen.Color := clBtnShadow;
      Canvas.Rectangle(Q);
      { Os dois "so' de um lado" tem a mesma cor: a parte que falta em cinza mostra qual e' qual. }
      if FItems[I].Kind in [Ord(hkOnlyLeft), Ord(hkOnlyRight)] then
      begin
        InflateRect(Q, -1, -1);
        if FItems[I].Kind = Ord(hkOnlyLeft) then Q.Left := (Q.Left + Q.Right) div 2
        else Q.Right := (Q.Left + Q.Right) div 2;
        Canvas.Brush.Color := cDvGhost;
        Canvas.FillRect(Q);
      end;
      Inc(X, H - 8);
    end;
    Canvas.Brush.Style := bsClear;
    if (FItems[I].Kind >= 0) and FReady and (FItems[I].Count = 0) then Canvas.Font.Color := clGrayText
    else Canvas.Font.Color := clBtnText;
    Q := Rect(X + cGap, R.Top + 3, R.Right, R.Bottom);
    DrawText(Canvas.Handle, PChar(FItems[I].Text), -1, Q, DT_SINGLELINE or DT_NOPREFIX or DT_END_ELLIPSIS);
  end;
  Canvas.Brush.Style := bsSolid;
end;

function TDiffLegend.ItemAt(X, Y: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    if PtInRect(FItems[I].R, Point(X, Y)) then Exit(I);
  Result := -1;
end;

procedure TDiffLegend.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  inherited;
  I := ItemAt(X, Y);
  if (I >= 0) and ((FItems[I].Kind < 0) or (FItems[I].Count = 0)) then I := -1;
  if I = FHot then Exit;
  FHot := I;
  if I >= 0 then Cursor := crHandPoint else Cursor := crDefault;
  Invalidate;
end;

procedure TDiffLegend.CMMouseLeave(var Msg: TMessage);
begin
  inherited;
  if FHot < 0 then Exit;
  FHot := -1;
  Invalidate;
end;

procedure TDiffLegend.CMHintShow(var Msg: TCMHintShow);
var
  I: Integer;
begin
  I := ItemAt(Msg.HintInfo.CursorPos.X, Msg.HintInfo.CursorPos.Y);
  if I < 0 then
  begin
    Msg.Result := 1;
    Exit;
  end;
  Msg.HintInfo.HintStr := FItems[I].Text;
  if (FItems[I].Kind >= 0) and (FItems[I].Count > 0) then
    Msg.HintInfo.HintStr := FItems[I].Text + #13#10 + TrText('FMx.Legend.Hint');
  Msg.HintInfo.CursorRect := FItems[I].R;
end;

procedure TDiffLegend.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  I: Integer;
begin
  inherited;
  if Button <> mbLeft then Exit;
  I := ItemAt(X, Y);
  if (I >= 0) and (FItems[I].Kind >= 0) and (FItems[I].Count > 0) and Assigned(FOnPick) then
    FOnPick(THdKind(FItems[I].Kind));
end;

end.
