unit uKeyDiffPanel;

{ Resultado da comparacao por chave, no lugar dos dois paineis do FastMerge: a lista dos registros
  que diferem e, embaixo, os campos do registro escolhido lado a lado. As duas listas sao
  virtuais: so' as linhas visiveis sao lidas do disco. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, Vcl.Graphics,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, uHugeDiff, uKeyDiff;

type
  TKeyGotoEvent = procedure(ASide: THdSide; const ALine: Int64) of object;

  TKeyDiffPanel = class(TPanel)
  private
    FDiff: TKeyDiff;
    FFilter: TComboBox;
    FBack, FExport, FGoto: TButton;
    FInfo: TLabel;
    FList, FDetail: TListView;
    FShown: TArray<Integer>;
    FShownCount: Integer;
    FAll: Boolean;
    FCacheRow: Integer;
    FCache: array[0..4] of string;
    FA, FB: TArray<string>;
    FCols: TArray<Integer>;
    FOnBack, FOnExport: TNotifyEvent;
    FOnGoto: TKeyGotoEvent;
    procedure ListData(Sender: TObject; Item: TListItem);
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ListDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    procedure DetailData(Sender: TObject; Item: TListItem);
    procedure DetailDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    procedure FilterChange(Sender: TObject);
    procedure BackClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure GotoClick(Sender: TObject);
    function ItemOf(ARow: Integer): Integer;
    function Changed(ACol: Integer): Boolean;
    procedure FillDetail;
  protected
    procedure Resize; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ApplyLanguage;
    procedure DoLayout;
    { Mostra o resultado terminado. nil: esvazia. }
    procedure ShowResult(ADiff: TKeyDiff);
    function KindName(AKind: TKeyKind): string;
    procedure ScrollWheel(const APt: TPoint; ADelta: Integer);
    property List: TListView read FList;
    property Detail: TListView read FDetail;
    property Filter: TComboBox read FFilter;
    property OnBack: TNotifyEvent read FOnBack write FOnBack;
    property OnExport: TNotifyEvent read FOnExport write FOnExport;
    property OnGoto: TKeyGotoEvent read FOnGoto write FOnGoto;
  end;

implementation

uses
  System.Math, uI18n, uBidiLayout, uDiffMergeView;

const
  cCut = 300;

constructor TKeyDiffPanel.Create(AOwner: TComponent);

  function Btn(const AClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.OnClick := AClick;
  end;

  function Lv(ACols: Integer): TListView;
  begin
    Result := TListView.Create(Self);
    Result.Parent := Self;
    Result.ViewStyle := vsReport;
    Result.ReadOnly := True;
    Result.RowSelect := True;
    Result.HideSelection := False;
    Result.OwnerData := True;
    Result.DoubleBuffered := True;
    while Result.Columns.Count < ACols do Result.Columns.Add;
  end;

begin
  inherited;
  BevelOuter := bvNone;
  ShowCaption := False;
  ParentBackground := False;
  Color := clBtnFace;
  { Esquerda e direita sao lados fisicos, como nos dois paineis. }
  BidiKeepLayout(Self);
  FBack := Btn(BackClick);
  FGoto := Btn(GotoClick);
  FExport := Btn(ExportClick);
  FFilter := TComboBox.Create(Self);
  FFilter.Parent := Self;
  FFilter.Style := csDropDownList;
  FFilter.OnChange := FilterChange;
  FInfo := TLabel.Create(Self);
  FInfo.Parent := Self;
  FInfo.AutoSize := False;
  FInfo.WordWrap := True;
  FInfo.ShowAccelChar := False;
  FInfo.Transparent := True;
  FList := Lv(5);
  FList.OnData := ListData;
  FList.OnSelectItem := ListSelect;
  FList.OnCustomDrawItem := ListDraw;
  FList.OnDblClick := GotoClick;
  FDetail := Lv(3);
  FDetail.OnData := DetailData;
  FDetail.OnCustomDrawItem := DetailDraw;
  FCacheRow := -1;
end;

function TKeyDiffPanel.KindName(AKind: TKeyKind): string;
begin
  case AKind of
    kkChanged: Result := TrText('FMx.Legend.Changed');
    kkOnlyLeft: Result := TrText('FMx.Legend.OnlyLeft');
  else
    Result := TrText('FMx.Legend.OnlyRight');
  end;
end;

procedure TKeyDiffPanel.ApplyLanguage;
var
  I: Integer;
  K: TKeyKind;
  N: Int64;
begin
  FBack.Caption := TrText('FMx.Back');
  FGoto.Caption := TrText('FMx.GotoLine');
  FExport.Caption := TrText('FMx.Export');
  FList.Columns[0].Caption := TrText('FMx.Col.Kind');
  FList.Columns[1].Caption := TrText('FMx.Col.Key');
  FList.Columns[2].Caption := TrText('FMx.Col.Changed');
  FList.Columns[3].Caption := TrText('FMx.Col.LineL');
  FList.Columns[4].Caption := TrText('FMx.Col.LineR');
  FDetail.Columns[0].Caption := TrText('FMx.Col.Column');
  FDetail.Columns[1].Caption := TrText('Left file');
  FDetail.Columns[2].Caption := TrText('Right file');
  I := Max(0, FFilter.ItemIndex);
  FFilter.Items.BeginUpdate;
  try
    FFilter.Items.Clear;
    N := 0;
    if Assigned(FDiff) then N := FDiff.Differences;
    FFilter.Items.Add(DvUiText(TrText('All') + ': ' + FormatFloat('#,##0', N)));
    for K := Low(TKeyKind) to High(TKeyKind) do
    begin
      if Assigned(FDiff) then N := FDiff.Total(K);
      FFilter.Items.Add(DvUiText(KindName(K) + ': ' + FormatFloat('#,##0', N)));
    end;
  finally
    FFilter.Items.EndUpdate;
  end;
  FFilter.ItemIndex := I;
  FInfo.Caption := '';
  if Assigned(FDiff) then
  begin
    FInfo.Caption := Format(TrText('FMx.KeySummary: %s %s'), [FormatFloat('#,##0', FDiff.Same),
      FormatFloat('#,##0', FDiff.Repeated)]);
    if FDiff.Differences > FDiff.Count then
      FInfo.Caption := FInfo.Caption + '  ' + Format(TrText('FMx.KeyLimit: %s'), [FormatFloat('#,##0', FDiff.Count)]);
    FInfo.Caption := DvUiText(FInfo.Caption);
  end;
  FCacheRow := -1;
  DoLayout;
  FList.Invalidate;
  FDetail.Invalidate;
end;

procedure TKeyDiffPanel.Resize;
begin
  inherited;
  if Assigned(FDetail) then DoLayout;
end;

procedure TKeyDiffPanel.DoLayout;
var
  Bmp: TBitmap;
  X, Y, H, W, I, TH, LH: Integer;
  C: TControl;
  R: TRect;

  procedure Place(AControl: TControl; AWidth: Integer);
  begin
    AWidth := Min(AWidth, Max(60, ClientWidth - 4));
    if (X > 0) and (X + AWidth > ClientWidth) then
    begin
      X := 0;
      Inc(Y, H + 4);
    end;
    AControl.SetBounds(X, Y, AWidth, H);
    Inc(X, AWidth + 6);
  end;

begin
  if ClientWidth < 100 then Exit;
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(Font);
    TH := Bmp.Canvas.TextHeight('Wg');
    H := Max(TH + 10, FFilter.Height);
    X := 0;
    Y := 2;
    Place(FBack, Bmp.Canvas.TextWidth(FBack.Caption) + 24);
    W := 120;
    for I := 0 to FFilter.Items.Count - 1 do
      W := Max(W, Bmp.Canvas.TextWidth(FFilter.Items[I]) + 36);
    Place(FFilter, W);
    Place(FGoto, Bmp.Canvas.TextWidth(FGoto.Caption) + 24);
    Place(FExport, Bmp.Canvas.TextWidth(FExport.Caption) + 24);
    Inc(Y, H + 4);
    R := Rect(0, 0, ClientWidth - 4, 0);
    DrawText(Bmp.Canvas.Handle, PChar(FInfo.Caption), -1, R, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    FInfo.SetBounds(2, Y, ClientWidth - 4, R.Bottom + 2);
    if FInfo.Caption <> '' then Inc(Y, R.Bottom + 6);
    LH := Max(60, (ClientHeight - Y - 4) * 3 div 5);
    FList.SetBounds(0, Y, ClientWidth, LH);
    Inc(Y, LH + 4);
    FDetail.SetBounds(0, Y, ClientWidth, Max(40, ClientHeight - Y));
    { Colunas pela largura: a de texto fica com o que sobra. }
    W := ClientWidth - GetSystemMetrics(SM_CXVSCROLL) - 6;
    I := Max(Bmp.Canvas.TextWidth('000.000.000') + 16, Max(Bmp.Canvas.TextWidth(FList.Columns[3].Caption),
      Bmp.Canvas.TextWidth(FList.Columns[4].Caption)) + 20);
    I := Min(I, W div 5);
    X := Max(Bmp.Canvas.TextWidth(KindName(kkOnlyLeft)), Max(Bmp.Canvas.TextWidth(KindName(kkOnlyRight)),
      Bmp.Canvas.TextWidth(KindName(kkChanged)))) + 20;
    X := Min(X, W div 4);
    FList.Columns[0].Width := X;
    FList.Columns[3].Width := I;
    FList.Columns[4].Width := I;
    Dec(W, X + 2 * I);
    FList.Columns[1].Width := W * 2 div 5;
    FList.Columns[2].Width := W - W * 2 div 5;
    W := ClientWidth - GetSystemMetrics(SM_CXVSCROLL) - 6;
    FDetail.Columns[0].Width := W div 5;
    FDetail.Columns[1].Width := W * 2 div 5;
    FDetail.Columns[2].Width := W - W div 5 - W * 2 div 5;
  finally
    Bmp.Free;
  end;
  for I := 0 to ControlCount - 1 do
  begin
    C := Controls[I];
    C.Invalidate;
  end;
end;

procedure TKeyDiffPanel.ShowResult(ADiff: TKeyDiff);
begin
  FDiff := ADiff;
  FList.Items.Count := 0;
  FDetail.Items.Count := 0;
  if FFilter.Items.Count > 0 then FFilter.ItemIndex := 0;
  ApplyLanguage;
  FilterChange(nil);
end;

procedure TKeyDiffPanel.FilterChange(Sender: TObject);
var
  I, N: Integer;
begin
  FShown := nil;
  FShownCount := 0;
  FCacheRow := -1;
  FAll := FFilter.ItemIndex <= 0;
  if Assigned(FDiff) then
    if FAll then FShownCount := FDiff.Count
    else
    begin
      SetLength(FShown, FDiff.Count);
      N := 0;
      for I := 0 to FDiff.Count - 1 do
        if Ord(FDiff.Items[I].Kind) = FFilter.ItemIndex - 1 then
        begin
          FShown[N] := I;
          Inc(N);
        end;
      FShownCount := N;
    end;
  FList.Items.Count := FShownCount;
  FList.ItemIndex := -1;
  if FShownCount > 0 then
  begin
    FList.ItemIndex := 0;
    FList.Items[0].MakeVisible(False);
  end;
  FillDetail;
  FList.Invalidate;
end;

function TKeyDiffPanel.ItemOf(ARow: Integer): Integer;
begin
  if not Assigned(FDiff) or (ARow < 0) or (ARow >= FShownCount) then Exit(-1);
  if FAll then Result := ARow else Result := FShown[ARow];
end;

procedure TKeyDiffPanel.ListData(Sender: TObject; Item: TListItem);
var
  I, C: Integer;
  S: string;

  function Num(const V: Int64): string;
  begin
    if V = 0 then Result := '' else Result := FormatFloat('#,##0', V);
  end;

begin
  I := ItemOf(Item.Index);
  if I < 0 then Exit;
  if FCacheRow <> Item.Index then
  begin
    FCache[0] := KindName(FDiff.Items[I].Kind);
    FCache[2] := '';
    try
      FCache[1] := Copy(FDiff.KeyText(I), 1, cCut);
      S := '';
      for C in FDiff.ChangedCols(I) do
      begin
        if S <> '' then S := S + ', ';
        S := S + FDiff.ColName(C);
        if Length(S) > cCut then Break;
      end;
      FCache[2] := Copy(S, 1, cCut);
    except
      { O arquivo sumiu ou esta' preso: a linha fica sem texto. }
      FCache[1] := '?';
    end;
    FCache[3] := Num(FDiff.Items[I].Line[hdLeft]);
    FCache[4] := Num(FDiff.Items[I].Line[hdRight]);
    FCacheRow := Item.Index;
  end;
  Item.Caption := FCache[0];
  for C := 1 to 4 do Item.SubItems.Add(FCache[C]);
end;

procedure TKeyDiffPanel.ListDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
var
  I: Integer;
begin
  I := ItemOf(Item.Index);
  if I < 0 then Exit;
  Sender.Canvas.Font.Color := clBlack;
  { As mesmas cores da legenda. }
  if FDiff.Items[I].Kind = kkChanged then Sender.Canvas.Brush.Color := cDvWord
  else Sender.Canvas.Brush.Color := $00E4E4E4;
end;

procedure TKeyDiffPanel.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  FillDetail;
end;

procedure TKeyDiffPanel.FillDetail;
var
  I: Integer;
begin
  FA := nil;
  FB := nil;
  FCols := nil;
  I := ItemOf(FList.ItemIndex);
  FGoto.Enabled := I >= 0;
  FExport.Enabled := FShownCount > 0;
  if I >= 0 then
    try
      FA := FDiff.Fields(I, hdLeft);
      FB := FDiff.Fields(I, hdRight);
      FCols := FDiff.ChangedCols(I);
    except
      FA := nil;
      FB := nil;
    end;
  FDetail.Items.Count := Max(Length(FA), Length(FB));
  FDetail.Invalidate;
end;

procedure TKeyDiffPanel.DetailData(Sender: TObject; Item: TListItem);

  function At(const F: TArray<string>): string;
  begin
    if Item.Index < Length(F) then Result := Copy(F[Item.Index], 1, cCut * 4) else Result := '';
  end;

begin
  if not Assigned(FDiff) then Exit;
  Item.Caption := FDiff.ColName(Item.Index + 1);
  Item.SubItems.Add(At(FA));
  Item.SubItems.Add(At(FB));
end;

function TKeyDiffPanel.Changed(ACol: Integer): Boolean;
var
  C: Integer;
begin
  for C in FCols do
    if C = ACol then Exit(True);
  Result := False;
end;

procedure TKeyDiffPanel.DetailDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
begin
  if not Changed(Item.Index + 1) then Exit;
  Sender.Canvas.Font.Color := clBlack;
  Sender.Canvas.Brush.Color := cDvDiff;
end;

procedure TKeyDiffPanel.BackClick(Sender: TObject);
begin
  if Assigned(FOnBack) then FOnBack(Self);
end;

procedure TKeyDiffPanel.ExportClick(Sender: TObject);
begin
  if Assigned(FOnExport) then FOnExport(Self);
end;

procedure TKeyDiffPanel.GotoClick(Sender: TObject);
var
  I: Integer;
begin
  I := ItemOf(FList.ItemIndex);
  if (I < 0) or not Assigned(FOnGoto) then Exit;
  if FDiff.Items[I].Line[hdLeft] > 0 then FOnGoto(hdLeft, FDiff.Items[I].Line[hdLeft])
  else FOnGoto(hdRight, FDiff.Items[I].Line[hdRight]);
end;

procedure TKeyDiffPanel.ScrollWheel(const APt: TPoint; ADelta: Integer);
var
  L: TListView;
begin
  L := FList;
  if PtInRect(FDetail.ClientRect, FDetail.ScreenToClient(APt)) then L := FDetail;
  SendMessage(L.Handle, WM_VSCROLL, MakeWParam(IfThen(ADelta > 0, SB_LINEUP, SB_LINEDOWN), 0), 0);
  SendMessage(L.Handle, WM_VSCROLL, MakeWParam(IfThen(ADelta > 0, SB_LINEUP, SB_LINEDOWN), 0), 0);
  SendMessage(L.Handle, WM_VSCROLL, MakeWParam(IfThen(ADelta > 0, SB_LINEUP, SB_LINEDOWN), 0), 0);
end;

end.
