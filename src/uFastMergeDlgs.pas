unit uFastMergeDlgs;

{ Janelas do FastMerge: regras por coluna, comparacao por chave, mesclagem por regra e o texto que
  vai para a IA. Os campos ficam em uma lista vertical que rola quando a tela e' pequena; os
  botoes ficam sempre visiveis embaixo. }

interface

uses
  System.SysUtils, System.Classes, uHugeDiff, uDiffRules, uKeyDiff, uDiffExport;

type
  { Conta o que a regra alcanca e devolve o texto para mostrar. Vazio: cancelado. }
  TRulePreview = reference to function(const ARule: THdMergeRule): string;

{ False: cancelado. ANames: colunas do cabecalho, so' para sugerir. }
function EditDiffRules(AOwner: TComponent; var ARules: TDiffRules): Boolean;
function EditKeyOptions(AOwner: TComponent; const AHead: TArray<string>; var AOpt: TKeyOptions): Boolean;
function EditMergeRule(AOwner: TComponent; var ARule: THdMergeRule; var ATake: THdTake;
  const APreview: TRulePreview): Boolean;
{ AMake: o texto, com ou sem dados anonimos. }
function ConfirmAiText(AOwner: TComponent; const AMake: TFunc<Boolean, string>; out AText: string): Boolean;
{ As alteracoes por salvar, com antes e depois. O que for desmarcado fica com Skip no modelo.
  AAsk: mostrar esta janela antes de salvar. False: cancelado. }
function ReviewChanges(AOwner: TComponent; AModel: THugeDiff; ALeft, ARight: Boolean; var AAsk: Boolean): Boolean;
{ O que exportar. ACounts: linhas de cada tipo; APending: ha' decisoes por salvar. }
function EditExport(AOwner: TComponent; const ACounts: TDxCounts; APending: Boolean;
  var AOpt: TDxOptions): Boolean;
{ As operacoes desta sessao. AToFile: gravar tambem em disco. }
procedure ShowFmLog(AOwner: TComponent; var AToFile: Boolean);
{ O log de todo o programa. AArea: a aba que abre escolhida; '' = todas. }
procedure ShowAppLog(AOwner: TComponent; const AArea: string; var AToFile: Boolean);

var
  { Testes: recebe a janela pronta no lugar de ShowModal; True = OK. }
  FmDlgProbe: TFunc<TObject, Boolean>;

implementation

uses uAppLog,
  Winapi.Windows, Winapi.Messages, Winapi.CommCtrl, Winapi.ShellAPI, System.Types, System.Math,
  System.RegularExpressions, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  uI18n, UnConsts, uFastFileScale, uFastFileMsgDlg, uBidiLayout, uFastMergeLog, uDiffMergeView;

type
  TFmDlg = class(TForm)
  private
    FBox: TScrollBox;
    FFoot: TPanel;
    FOk, FCancel: TButton;
    FRows: TList;
    FLaying: Boolean;
    function TextH(const S: string; AWidth: Integer): Integer;
    procedure Relayout;
  protected
    procedure Resize; override;
  public
    { Confere os campos; mostra o aviso e devolve False para ficar na janela. }
    OnCheck: TFunc<Boolean>;
    { Depois de arrumar a janela: larguras das colunas. }
    OnArrange: TProc;
    constructor CreateDlg(AOwner: TComponent; const ATitle, AOkText: string; AWidth, AHeight: Integer);
    destructor Destroy; override;
    procedure OkClick(Sender: TObject);
    function AddLabel(const S: string; AMuted: Boolean = False): TLabel;
    function AddEdit(const ALabel, AValue: string): TEdit;
    function AddCombo(const ALabel: string; const AItems: array of string; AIndex: Integer): TComboBox;
    function AddCheck(const S: string; AValue: Boolean): TCheckBox;
    function AddMemo(AHeight: Integer): TMemo;
    { Lista virtual: so' le' as linhas que aparecem. }
    function AddList(const ACols: array of string; AHeight: Integer): TListView;
    { Botao a mais, do lado oposto ao OK. }
    function AddFootButton(const S: string): TButton;
    function Run: Boolean;
  end;

  TDlgHandler = class(TComponent)
  public
    Proc: TProc;
    procedure Go(Sender: TObject);
  end;

procedure TDlgHandler.Go(Sender: TObject);
begin
  Proc();
end;

function Handler(AOwner: TComponent; const AProc: TProc): TNotifyEvent;
var
  H: TDlgHandler;
begin
  H := TDlgHandler.Create(AOwner);
  H.Proc := AProc;
  Result := H.Go;
end;

constructor TFmDlg.CreateDlg(AOwner: TComponent; const ATitle, AOkText: string; AWidth, AHeight: Integer);

  function Btn(const S: string): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := FFoot;
    Result.Caption := S;
    Result.HelpKeyword := 'ff-nofit';
  end;

begin
  inherited CreateNew(nil);
  FRows := TList.Create;
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Position := poDesigned;
  Caption := ATitle;
  Color := clBtnFace;
  { O dono (painel do diff) e' sempre da esquerda para a direita; a janela segue o idioma. }
  ParentBiDiMode := False;
  if BidiIsRtl then BiDiMode := bdRightToLeft else BiDiMode := bdLeftToRight;
  if Screen.Fonts.IndexOf(FONT_SEGOE_UI) >= 0 then Font.Name := FONT_SEGOE_UI
  else Font.Name := FONT_TAHOMA;
  Font.Size := 9;
  FFoot := TPanel.Create(Self);
  FFoot.Parent := Self;
  FFoot.Align := alBottom;
  FFoot.BevelOuter := bvNone;
  FFoot.ParentBackground := False;
  FFoot.Color := clBtnFace;
  FBox := TScrollBox.Create(Self);
  FBox.Parent := Self;
  FBox.Align := alClient;
  FBox.BorderStyle := bsNone;
  FBox.HorzScrollBar.Visible := False;
  FBox.VertScrollBar.Tracking := True;
  FOk := Btn(AOkText);
  FOk.Default := True;
  FOk.OnClick := OkClick;
  FCancel := Btn(TrText('Cancel'));
  FCancel.ModalResult := mrCancel;
  FCancel.Cancel := True;
  FfPrepareDialog(Self, AWidth, AHeight);
end;

destructor TFmDlg.Destroy;
begin
  FreeAndNil(FRows);
  inherited;
end;

procedure TFmDlg.OkClick(Sender: TObject);
begin
  if Assigned(OnCheck) and not OnCheck() then Exit;
  ModalResult := mrOk;
end;

function TFmDlg.TextH(const S: string; AWidth: Integer): Integer;
var
  R: TRect;
begin
  Canvas.Font.Assign(Font);
  R := Rect(0, 0, Max(20, AWidth), 0);
  DrawText(Canvas.Handle, PChar(S), -1, R, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  Result := R.Bottom;
end;

function TFmDlg.AddLabel(const S: string; AMuted: Boolean): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := FBox;
  Result.AutoSize := False;
  Result.WordWrap := True;
  Result.ShowAccelChar := False;
  Result.Caption := S;
  Result.HelpKeyword := 'ff-nofit';
  if AMuted then Result.Font.Color := clGrayText;
  FRows.Add(Result);
end;

function TFmDlg.AddEdit(const ALabel, AValue: string): TEdit;
begin
  AddLabel(ALabel);
  Result := TEdit.Create(Self);
  Result.Parent := FBox;
  Result.Text := AValue;
  FRows.Add(Result);
end;

function TFmDlg.AddCombo(const ALabel: string; const AItems: array of string; AIndex: Integer): TComboBox;
var
  S: string;
begin
  AddLabel(ALabel);
  Result := TComboBox.Create(Self);
  Result.Parent := FBox;
  Result.Style := csDropDownList;
  for S in AItems do Result.Items.Add(S);
  Result.ItemIndex := AIndex;
  FRows.Add(Result);
end;

function TFmDlg.AddCheck(const S: string; AValue: Boolean): TCheckBox;
begin
  Result := TCheckBox.Create(Self);
  Result.Parent := FBox;
  Result.WordWrap := True;
  Result.Caption := StringReplace(S, '&', '&&', [rfReplaceAll]);
  Result.Checked := AValue;
  Result.HelpKeyword := 'ff-nofit';
  FRows.Add(Result);
end;

function TFmDlg.AddMemo(AHeight: Integer): TMemo;
begin
  Result := TMemo.Create(Self);
  Result.Parent := FBox;
  Result.ReadOnly := True;
  Result.ScrollBars := ssVertical;
  Result.Height := FfPx(AHeight);
  FRows.Add(Result);
end;

function TFmDlg.AddList(const ACols: array of string; AHeight: Integer): TListView;
var
  S: string;
begin
  Result := TListView.Create(Self);
  Result.Parent := FBox;
  { Conteudo dos arquivos: da esquerda para a direita em qualquer idioma. }
  BidiKeepLtr(Result);
  Result.ViewStyle := vsReport;
  Result.ReadOnly := True;
  Result.RowSelect := True;
  Result.MultiSelect := True;
  Result.HideSelection := False;
  Result.OwnerData := True;
  Result.DoubleBuffered := True;
  for S in ACols do Result.Columns.Add.Caption := S;
  Result.Height := FfPx(AHeight);
  FRows.Add(Result);
end;

function TFmDlg.AddFootButton(const S: string): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := FFoot;
  Result.Caption := S;
  Result.Tag := 1;
  Result.HelpKeyword := 'ff-nofit';
end;

procedure TFmDlg.Relayout;
var
  I, Y, W, M, H, BH, X, Rest: Integer;
  C: TControl;
  Bl: IInterface;
  Memo: TControl;

  function BtnW(B: TButton): Integer;
  begin
    Canvas.Font.Assign(Font);
    Result := Max(FfPx(88), Canvas.TextWidth(B.Caption) + FfPx(24));
  end;

begin
  if FLaying or not Assigned(FRows) or not Assigned(FCancel) or (ClientWidth < 50) then Exit;
  FLaying := True;
  Bl := BidiLayoutScope([FBox, FFoot]);
  try
    M := FfPx(12);
    BH := Max(FfPx(28), Canvas.TextHeight('Wg') + FfPx(10));
    { Botoes: os extras do lado oposto ao OK, em quantas linhas precisar. }
    X := M;
    H := FfPx(8);
    for I := 0 to FFoot.ControlCount - 1 do
      if FFoot.Controls[I].Tag = 1 then
      begin
        W := Min(BtnW(TButton(FFoot.Controls[I])), ClientWidth - 2 * M);
        if (X > M) and (X + W > ClientWidth - M) then
        begin
          X := M;
          Inc(H, BH + FfPx(6));
        end;
        FFoot.Controls[I].SetBounds(X, H, W, BH);
        Inc(X, W + FfPx(8));
      end;
    { OK e Cancelar na ultima linha ou, sem espaco, em mais uma. }
    W := ClientWidth - M - BtnW(FCancel) - FfPx(8) - BtnW(FOk);
    if (X > M) and (X > W) then Inc(H, BH + FfPx(6));
    FOk.SetBounds(W, H, BtnW(FOk), BH);
    FCancel.SetBounds(W + FOk.Width + FfPx(8), H, BtnW(FCancel), BH);
    Inc(H, BH + FfPx(8));
    FFoot.Height := H;
    FBox.VertScrollBar.Position := 0;
    { Espaco da barra de rolagem sempre reservado: nada fica embaixo dela. }
    W := ClientWidth - 2 * M - GetSystemMetrics(SM_CXVSCROLL);
    Y := FfPx(10);
    Memo := nil;
    for I := 0 to FRows.Count - 1 do
    begin
      C := FRows[I];
      if not C.Visible then Continue;
      if C is TLabel then H := TextH(TLabel(C).Caption, W) + 2
      else if C is TCheckBox then H := TextH(TCheckBox(C).Caption, W - FfPx(22)) + FfPx(4)
      else H := C.Height;
      if (C is TMemo) or (C is TListView) then Memo := C;
      C.SetBounds(M, Y, W, H);
      Inc(Y, H);
      { O nome fica junto do seu campo. }
      if C is TLabel then Inc(Y, FfPx(3)) else Inc(Y, FfPx(9));
    end;
    { A area de texto usa a altura que sobra. }
    Rest := ClientHeight - FFoot.Height - Y;
    if (Memo <> nil) and (Memo.Height + Rest >= FfPx(60)) then
    begin
      Memo.Height := Memo.Height + Rest;
      for I := FRows.IndexOf(Memo) + 1 to FRows.Count - 1 do
        TControl(FRows[I]).Top := TControl(FRows[I]).Top + Rest;
    end;
    if Assigned(OnArrange) then OnArrange();
  finally
    Bl := nil;
    FLaying := False;
  end;
end;

procedure TFmDlg.Resize;
begin
  inherited;
  Relayout;
end;

function TFmDlg.Run: Boolean;
begin
  Relayout;
  BidiApplyForm(Self);
  Relayout;
  if Assigned(FmDlgProbe) then Exit(FmDlgProbe(Self));
  Result := ShowModal = mrOk;
end;

{ --- regras por coluna --------------------------------------------------------- }

const
  cDelims: array[0..4] of Char = (#0, ';', ',', #9, '|');

type
  TRuleFields = record
    Delim: TComboBox;
    Header, Dates, Value: TCheckBox;
    Ignore, Tol: TEdit;
    procedure Add(D: TFmDlg; const R: TDiffRules);
    function Read(out R: TDiffRules): Boolean;
  end;

procedure TRuleFields.Add(D: TFmDlg; const R: TDiffRules);
var
  I, K: Integer;
begin
  K := 0;
  for I := 0 to High(cDelims) do
    if cDelims[I] = R.Delim then K := I;
  if R.Fixed then K := 5;
  Delim := D.AddCombo(TrText('FMx.Delim'), [TrText('FMx.DelimAuto'), ';', ',', TrText('FMx.DelimTab'), '|',
    TrText('FMx.DelimFixed')], K);
  Header := D.AddCheck(TrText('FMx.Header'), R.Header);
  Ignore := D.AddEdit(TrText('FMx.IgnoreCols'), R.Ignore);
  D.AddLabel(TrText('FMx.ColsHint'), True);
  Dates := D.AddCheck(TrText('FMx.IgnoreDates'), R.IgnoreDates);
  Value := D.AddCheck(TrText('FMx.ByValue'), R.ByValue);
  if R.Tolerance > 0 then
    Tol := D.AddEdit(TrText('FMx.Tolerance'), FormatFloat('0.##########', R.Tolerance))
  else
    Tol := D.AddEdit(TrText('FMx.Tolerance'), '');
end;

function TRuleFields.Read(out R: TDiffRules): Boolean;
var
  T: string;
  Fs: TFormatSettings;
begin
  R := TDiffRules.Default;
  R.Fixed := Delim.ItemIndex = 5;
  if not R.Fixed then R.Delim := cDelims[Max(0, Delim.ItemIndex)];
  R.Header := Header.Checked;
  R.Ignore := Trim(Ignore.Text);
  R.IgnoreDates := Dates.Checked;
  R.ByValue := Value.Checked;
  T := StringReplace(Trim(Tol.Text), ',', '.', [rfReplaceAll]);
  Fs := TFormatSettings.Invariant;
  Result := (T = '') or (TryStrToFloat(T, R.Tolerance, Fs) and (R.Tolerance >= 0) and
    not IsInfinite(R.Tolerance) and not IsNan(R.Tolerance));
  if not Result then
  begin
    FastFileMsgWarn(TrText('FMx.BadNumber'));
    if Tol.CanFocus then Tol.SetFocus;
  end;
end;

function EditDiffRules(AOwner: TComponent; var ARules: TDiffRules): Boolean;
var
  D: TFmDlg;
  F: TRuleFields;
  R: TDiffRules;
begin
  D := TFmDlg.CreateDlg(AOwner, TrText('FMx.Rules'), TrText('OK'), 480, 400);
  try
    F.Add(D, ARules);
    D.OnCheck :=
      function: Boolean
      begin
        Result := F.Read(R);
      end;
    D.AddFootButton(TrText('FMx.Clear')).OnClick := Handler(D,
      procedure
      begin
        F.Ignore.Text := '';
        F.Tol.Text := '';
        F.Dates.Checked := False;
        F.Value.Checked := False;
      end);
    Result := D.Run;
    if Result then ARules := R;
  finally
    D.Free;
  end;
end;

function EditKeyOptions(AOwner: TComponent; const AHead: TArray<string>; var AOpt: TKeyOptions): Boolean;
var
  D: TFmDlg;
  F: TRuleFields;
  O: TKeyOptions;
  Key: TEdit;
  Names: TLabel;
  CaseBox, TrimBox: TCheckBox;
  Head: TArray<string>;
  NamesText: TFunc<string>;

begin
  Head := AHead;
  { As colunas da primeira linha, para escolher sem abrir o arquivo. }
  NamesText :=
    function: string
    var
      C: Char;
      T: TArray<string>;
      I: Integer;
    begin
      Result := '';
      if (Length(Head) = 0) or (F.Delim.ItemIndex = 5) then Exit;
      C := cDelims[Max(0, F.Delim.ItemIndex)];
      if C = #0 then C := DiffGuessDelim(Head);
      if C = #0 then Exit;
      T := DiffSplitText(Head[0], C);
      for I := 0 to Min(High(T), 30) do
      begin
        if I > 0 then Result := Result + '   ';
        Result := Result + IntToStr(I + 1) + ' = ' + Copy(T[I], 1, 24);
      end;
      if Length(T) > 31 then Result := Result + '   ...';
      { Dados do arquivo: da esquerda para a direita tambem em arabe e hebraico. }
      if BidiIsRtl then Result := #$202A + Result + #$202C;
    end;
  O := AOpt;
  D := TFmDlg.CreateDlg(AOwner, TrText('FMx.KeyCompare'), TrText('DiffX.Compare'), 520, 540);
  try
    Key := D.AddEdit(TrText('FMx.KeyCols'), AOpt.Key);
    Names := D.AddLabel(' ', True);
    F.Add(D, AOpt.Rules);
    CaseBox := D.AddCheck(TrText('DiffX.IgnoreCase'), AOpt.IgnoreCase);
    TrimBox := D.AddCheck(TrText('FMx.Trim'), AOpt.IgnoreSpace);
    Names.Caption := NamesText();
    F.Delim.OnChange := Handler(D,
      procedure
      begin
        Names.Caption := NamesText();
        D.Relayout;
      end);
    D.OnCheck :=
      function: Boolean
      begin
        Result := F.Read(O.Rules);
        if not Result then Exit;
        O.Key := Trim(Key.Text);
        O.IgnoreCase := CaseBox.Checked;
        O.IgnoreSpace := TrimBox.Checked;
        Result := O.Key <> '';
        if Result then Exit;
        FastFileMsgWarn(TrText('FMx.KeyCols'));
        Key.SetFocus;
      end;
    Result := D.Run;
    if Result then AOpt := O;
  finally
    D.Free;
  end;
end;

{ --- mesclagem por regra --------------------------------------------------------- }

function EditMergeRule(AOwner: TComponent; var ARule: THdMergeRule; var ATake: THdTake;
  const APreview: TRulePreview): Boolean;
const
  cKinds: array[0..4] of THdKind = (hkChanged, hkOnlyLeft, hkOnlyRight, hkMoved, hkConflict);
  cKeys: array[0..4] of string = ('FMx.Legend.Changed', 'FMx.Legend.OnlyLeft', 'FMx.Legend.OnlyRight',
    'FMx.Legend.Moved', 'FMx.Legend.Conflict');
var
  D: TFmDlg;
  Dir, Where: TComboBox;
  Txt: TEdit;
  Rx, Cs: TCheckBox;
  Kd: array[0..4] of TCheckBox;
  Memo: TMemo;
  I: Integer;
  R: THdMergeRule;
  T: THdTake;
  Read: TFunc<Boolean>;
begin
  D := TFmDlg.CreateDlg(AOwner, TrText('FMx.RuleMerge'), TrText('FMx.Apply'), 520, 580);
  try
    Dir := D.AddCombo(TrText('FMx.Direction'), [TrText('DiffX.ToRight'), TrText('DiffX.ToLeft')],
      Ord(ATake = THdTake.htRight));
    Txt := D.AddEdit(TrText('FMx.Contains'), ARule.Text);
    Rx := D.AddCheck(TrText('FMx.Regex'), ARule.Regex);
    Cs := D.AddCheck(TrText('FMx.CaseSens'), ARule.CaseSensitive);
    Where := D.AddCombo(TrText('FMx.Where'), [TrText('FMx.Both'), TrText('Left file'), TrText('Right file')],
      ARule.Where);
    D.AddLabel(TrText('FMx.Kinds'));
    for I := 0 to 4 do Kd[I] := D.AddCheck(TrText(cKeys[I]), cKinds[I] in ARule.Kinds);
    Memo := D.AddMemo(90);
    Read :=
      function: Boolean
      var
        K: Integer;
      begin
        R := Default(THdMergeRule);
        R.Text := Txt.Text;
        R.Regex := Rx.Checked and (R.Text <> '');
        R.CaseSensitive := Cs.Checked;
        R.Where := Max(0, Where.ItemIndex);
        for K := 0 to 4 do
          if Kd[K].Checked then Include(R.Kinds, cKinds[K]);
        if Dir.ItemIndex = 1 then T := THdTake.htRight else T := THdTake.htLeft;
        Result := True;
        if R.Regex then
          try
            TRegEx.IsMatch('', R.Text);
          except
            on E: Exception do
            begin
              FastFileMsgWarn(Format(TrText('DiffX.FilterBad: %s'), [E.Message]));
              Result := False;
            end;
          end;
      end;
    D.OnCheck := Read;
    D.AddFootButton(TrText('FMx.Preview')).OnClick := Handler(D,
      procedure
      begin
        if Read() then Memo.Text := APreview(R);
      end);
    Result := D.Run;
    if not Result then Exit;
    ARule := R;
    ATake := T;
  finally
    D.Free;
  end;
end;

{ --- texto para a IA ---------------------------------------------------------------- }

function ConfirmAiText(AOwner: TComponent; const AMake: TFunc<Boolean, string>; out AText: string): Boolean;
var
  D: TFmDlg;
  Memo: TMemo;
  Anon: TCheckBox;
begin
  D := TFmDlg.CreateDlg(AOwner, TrText('FMx.AI'), TrText('FMx.AiSend'), 640, 480);
  try
    D.AddLabel(TrText('FMx.AiInfo'));
    Anon := D.AddCheck(TrText('FMx.AiAnon'), True);
    Memo := D.AddMemo(280);
    Memo.Text := AMake(True);
    Anon.OnClick := Handler(D,
      procedure
      begin
        Memo.Text := AMake(Anon.Checked);
      end);
    Result := D.Run;
    AText := Memo.Text;
  finally
    D.Free;
  end;
end;

{ --- revisar antes de salvar ---------------------------------------------------------- }

type
  { A lista: so' numeros; os textos sao lidos quando a linha aparece. }
  TReviewList = class(TComponent)
  private
    FModel: THugeDiff;
    FItems: array[THdSide] of TArray<Integer>;
    FList: TListView;
    FOnChange: TProc;
    procedure Data(Sender: TObject; Item: TListItem);
    procedure Click(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Key(Sender: TObject; var K: Word; Shift: TShiftState);
    function At(I: Integer; out S: THdSide): Integer;
    procedure Texts(const B: THdBlock; S: THdSide; out AKind, ABefore, AAfter: string);
  public
    On1: array[THdSide] of Integer;     { marcados em cada lado }
    function Total: Integer;
    procedure SetOn(I: Integer; AOn: Boolean);
    procedure SetAll(AOn: Boolean);
  end;

function TReviewList.Total: Integer;
begin
  Result := Length(FItems[hdLeft]) + Length(FItems[hdRight]);
end;

function TReviewList.At(I: Integer; out S: THdSide): Integer;
begin
  S := hdLeft;
  if I >= Length(FItems[hdLeft]) then
  begin
    S := hdRight;
    Dec(I, Length(FItems[hdLeft]));
  end;
  Result := FItems[S][I];
end;

procedure TReviewList.SetOn(I: Integer; AOn: Boolean);
var
  S: THdSide;
  B: Integer;
begin
  B := At(I, S);
  if FModel.Blocks[B].Skip[S] <> AOn then Exit;
  FModel.SetSkip(S, B, not AOn);
  if AOn then Inc(On1[S]) else Dec(On1[S]);
end;

procedure TReviewList.SetAll(AOn: Boolean);
var
  I: Integer;
begin
  for I := 0 to Total - 1 do SetOn(I, AOn);
  FList.Invalidate;
  FOnChange();
end;

{ O que muda no lado S, a partir de onde os textos deixam de ser iguais. }
procedure TReviewList.Texts(const B: THdBlock; S: THdSide; out AKind, ABefore, AAfter: string);
const
  cLines = 20;
  cChars = 64 * 1024;
  cShow = 240;
  cLead = 20;
var
  Src: THdSide;
  E, I, K, M: Integer;
  A, Z: TArray<RawByteString>;
  N: Int64;

  function Cut(const V: string): string;
  var
    J: Integer;
  begin
    Result := Copy(V, K, cShow);
    if K > 1 then Result := #$2026 + Result;
    if K + cShow <= Length(V) then Result := Result + #$2026;
    for J := 1 to Length(Result) do
      if Result[J] < ' ' then Result[J] := ' ';
  end;

begin
  AKind := '';
  ABefore := '';
  AAfter := '';
  if not FModel.SourceOf(B, S, Src, E) then Exit;
  A := FModel.BlockHead(S, B, cLines, cChars);
  if E <> 0 then Z := [FModel.EditText(E)] else Z := FModel.BlockHead(Src, B, cLines, cChars);
  N := Max(B.Count[S], B.Count[Src]);
  if B.Count[S] = 0 then AKind := TrText('FMx.RevAdded')
  else if B.Count[Src] = 0 then AKind := TrText('FMx.RevRemoved')
  else if E <> 0 then AKind := TrText('FMx.Legend.Edited')
  else AKind := TrText('FMx.Legend.Changed');
  if N > 1 then AKind := AKind + ' (' + FormatFloat('#,##0', N) + ')';
  { A primeira linha que muda. }
  I := 0;
  if (Length(A) > 0) and (Length(Z) > 0) then
    while (I < High(A)) and (I < High(Z)) and
      (FModel.DecodeText(S, A[I]) = FModel.DecodeText(Src, Z[I])) do Inc(I);
  if I <= High(A) then ABefore := FModel.DecodeText(S, A[I]);
  if I <= High(Z) then AAfter := FModel.DecodeText(Src, Z[I]);
  K := 1;
  M := Min(Length(ABefore), Length(AAfter));
  while (K <= M) and (ABefore[K] = AAfter[K]) do Inc(K);
  if (K <= 2 * cLead) or (ABefore = AAfter) then K := 1 else Dec(K, cLead);
  { Nao comecar no meio de um caractere de dois codigos. }
  if (K > 1) and (K <= M) and (Word(ABefore[K]) and $FC00 = $DC00) then Dec(K);
  ABefore := Cut(ABefore);
  AAfter := Cut(AAfter);
end;

procedure TReviewList.Data(Sender: TObject; Item: TListItem);
const
  cBox: array[Boolean] of string = (#$2611' ', #$2610' ');
  cArrow: array[THdSide] of string = (#$25C4' ', #$25BA' ');
var
  S: THdSide;
  I: Integer;
  B: THdBlock;
  K, X, Y: string;
begin
  if (Item.Index < 0) or (Item.Index >= Total) then Exit;
  I := At(Item.Index, S);
  B := FModel.Blocks[I];
  Item.Caption := cBox[B.Skip[S]] + cArrow[S] + FormatFloat('#,##0', B.Line[S]);
  try
    Texts(B, S, K, X, Y);
  except
    { O arquivo pode ter sumido: a gravacao avisa. }
    X := '?';
  end;
  Item.SubItems.Add(DvUiText(K));
  Item.SubItems.Add(X);
  Item.SubItems.Add(Y);
end;

procedure TReviewList.Click(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  H: TLVHitTestInfo;
  S: THdSide;
begin
  if (Button <> mbLeft) or (Shift * [ssShift, ssCtrl] <> []) then Exit;
  FillChar(H, SizeOf(H), 0);
  H.pt := Point(X, Y);
  if (SendMessage(FList.Handle, LVM_SUBITEMHITTEST, 0, LPARAM(@H)) < 0) or (H.iSubItem <> 0) or
     (H.iItem < 0) or (H.iItem >= Total) then Exit;
  SetOn(H.iItem, FModel.Blocks[At(H.iItem, S)].Skip[S]);
  FList.Invalidate;
  FOnChange();
end;

procedure TReviewList.Key(Sender: TObject; var K: Word; Shift: TShiftState);
var
  I: Integer;
  S: THdSide;
  V: Boolean;
begin
  if (K <> VK_SPACE) or (Shift <> []) then Exit;
  K := 0;
  I := ListView_GetNextItem(FList.Handle, -1, LVNI_SELECTED);
  if (I < 0) or (I >= Total) then Exit;
  { Todos os selecionados ficam como o primeiro passar a estar. }
  V := FModel.Blocks[At(I, S)].Skip[S];
  while I >= 0 do
  begin
    SetOn(I, V);
    I := ListView_GetNextItem(FList.Handle, I, LVNI_SELECTED);
  end;
  FList.Invalidate;
  FOnChange();
end;

function ReviewChanges(AOwner: TComponent; AModel: THugeDiff; ALeft, ARight: Boolean; var AAsk: Boolean): Boolean;
var
  D: TFmDlg;
  L: TReviewList;
  V: TListView;
  Count: TLabel;
  Ask: TCheckBox;
begin
  D := TFmDlg.CreateDlg(AOwner, TrText('FMx.Review'), TrText('FMx.SaveNow'), 860, 520);
  try
    L := TReviewList.Create(D);
    L.FModel := AModel;
    AModel.ClearSkips;
    if ALeft then L.FItems[hdLeft] := AModel.PendingBlocks(hdLeft);
    if ARight then L.FItems[hdRight] := AModel.PendingBlocks(hdRight);
    L.On1[hdLeft] := Length(L.FItems[hdLeft]);
    L.On1[hdRight] := Length(L.FItems[hdRight]);
    if ALeft then D.AddLabel(#$25C4' ' + TrText('Left file') + ': ' + ExtractFileName(AModel.Info(hdLeft).Path));
    if ARight then D.AddLabel(#$25BA' ' + TrText('Right file') + ': ' + ExtractFileName(AModel.Info(hdRight).Path));
    D.AddLabel(TrText('FMx.RevInfo'), True);
    V := D.AddList([TrText('Line'), TrText('FMx.Col.Kind'), TrText('FMx.Col.Before'),
      TrText('FMx.Col.After')], 260);
    L.FList := V;
    { As duas caixinhas na mesma fonte: senao, cada uma sai de um tamanho. }
    if Screen.Fonts.IndexOf('Segoe UI Symbol') >= 0 then V.Font.Name := 'Segoe UI Symbol';
    V.OnData := L.Data;
    V.OnMouseDown := L.Click;
    V.OnKeyDown := L.Key;
    Count := D.AddLabel(' ');
    Ask := D.AddCheck(TrText('FMx.Review'), AAsk);
    L.FOnChange :=
      procedure
      begin
        Count.Caption := Format(TrText('FMx.RevSel: %s %s'), [FormatFloat('#,##0', L.On1[hdLeft] + L.On1[hdRight]),
          FormatFloat('#,##0', L.Total)]);
      end;
    L.FOnChange();
    V.Items.Count := L.Total;
    D.OnArrange :=
      procedure
      var
        W: Integer;
      begin
        D.Canvas.Font.Assign(D.Font);
        V.Columns[0].Width := Max(FfPx(110), D.Canvas.TextWidth(V.Columns[0].Caption) + FfPx(24));
        V.Columns[1].Width := Max(FfPx(120), D.Canvas.TextWidth(V.Columns[1].Caption) + FfPx(24));
        W := V.Width - V.Columns[0].Width - V.Columns[1].Width - GetSystemMetrics(SM_CXVSCROLL) - 6;
        W := Max(FfPx(120), W div 2);
        V.Columns[2].Width := W;
        V.Columns[3].Width := W;
      end;
    D.AddFootButton(TrText('FMx.RevToggle')).OnClick := Handler(D,
      procedure
      begin
        L.SetAll(L.On1[hdLeft] + L.On1[hdRight] < L.Total);
      end);
    D.OnCheck :=
      function: Boolean
      begin
        Result := L.On1[hdLeft] + L.On1[hdRight] > 0;
        if not Result then FastFileMsgWarn(TrText('FMx.RevNone'));
      end;
    Result := D.Run;
    if Result then AAsk := Ask.Checked
    else AModel.ClearSkips;
  finally
    D.OnArrange := nil;
    D.Free;
  end;
end;

{ --- exportar so' as diferencas ------------------------------------------------------ }

function EditExport(AOwner: TComponent; const ACounts: TDxCounts; APending: Boolean;
  var AOpt: TDxOptions): Boolean;
const
  cKinds: array[0..5] of THdKind = (hkChanged, hkOnlyLeft, hkOnlyRight, hkMoved, hkConflict, hkIgnored);
  cKeys: array[0..5] of string = ('FMx.Legend.Changed', 'FMx.Legend.OnlyLeft', 'FMx.Legend.OnlyRight',
    'FMx.Legend.Moved', 'FMx.Legend.Conflict', 'FMx.Legend.Ignored');
var
  D: TFmDlg;
  Side, Fmt: TComboBox;
  Kd: array[0..5] of TCheckBox;
  Total: TLabel;
  C: TDxCounts;
  O: TDxOptions;
  I: Integer;
  Read: TFunc<Int64>;
  Show: TProc;
begin
  C := ACounts;
  D := TFmDlg.CreateDlg(AOwner, TrText('FMx.ExpDiffs'), TrText('FMx.ExpGo'), 480, 470);
  try
    I := 2;
    if AOpt.Sides = [hdLeft] then I := 0
    else if AOpt.Sides = [hdRight] then I := 1
    else if AOpt.Split then I := 3;
    Side := D.AddCombo(TrText('FMx.ExpSide'), [TrText('Left file'), TrText('Right file'),
      TrText('FMx.ExpBoth1'), TrText('FMx.ExpBoth2')], I);
    D.AddLabel(TrText('FMx.Kinds'));
    for I := 0 to High(cKinds) do
    begin
      Kd[I] := D.AddCheck(TrText(cKeys[I]) + ' (0)', cKinds[I] in AOpt.Kinds);
      { Os menos comuns so' aparecem quando existem. }
      Kd[I].Visible := (I < 3) or (DxTotal(C, [cKinds[I]], [hdLeft, hdRight]) > 0);
    end;
    Fmt := D.AddCombo(TrText('FMx.ExpFormat'), [TrText('FMx.ExpPlain'), TrText('FMx.ExpMarked'), 'CSV (;)'],
      Ord(AOpt.Format));
    Total := D.AddLabel(' ');
    if APending then D.AddLabel(TrText('FMx.ExpInfo'), True);
    { Le' os campos e devolve quantas linhas saem. }
    Read :=
      function: Int64
      var
        K: Integer;
      begin
        O := TDxOptions.Default;
        case Side.ItemIndex of
          0: O.Sides := [hdLeft];
          1: O.Sides := [hdRight];
          3: O.Split := True;
        end;
        O.Format := TDxFormat(Max(0, Fmt.ItemIndex));
        O.Kinds := [];
        for K := 0 to High(cKinds) do
          if Kd[K].Checked and Kd[K].Visible then Include(O.Kinds, cKinds[K]);
        Result := DxTotal(C, O.Kinds, O.Sides);
      end;
    Show :=
      procedure
      var
        K: Integer;
      begin
        Total.Caption := Format(TrText('FMx.ExpLines: %s'), [FormatFloat('#,##0', Read())]);
        for K := 0 to High(cKinds) do
          Kd[K].Caption := StringReplace(TrText(cKeys[K]), '&', '&&', [rfReplaceAll]) + ' (' +
            FormatFloat('#,##0', DxTotal(C, [cKinds[K]], O.Sides)) + ')';
        D.Relayout;
      end;
    Side.OnChange := Handler(D, Show);
    for I := 0 to High(cKinds) do Kd[I].OnClick := Side.OnChange;
    Show();
    D.OnCheck :=
      function: Boolean
      begin
        Result := Read() > 0;
        if not Result then FastFileMsgWarn(Total.Caption);
      end;
    Result := D.Run;
    if Result then
    begin
      Read();
      AOpt := O;
    end;
  finally
    { Os metodos anonimos se referem uns aos outros. }
    Show := nil;
    Read := nil;
    D.Free;
  end;
end;

procedure ShowFmLog(AOwner: TComponent; var AToFile: Boolean);
var
  D: TFmDlg;
  Memo: TMemo;
  Chk: TCheckBox;
begin
  D := TFmDlg.CreateDlg(AOwner, TrText('FMx.Log') + ' - FastMerge', 'OK', 760, 480);
  try
    D.AddLabel(TrText('FMx.LogInfo'));
    Memo := D.AddMemo(300);
    Memo.WordWrap := True;
    { Caminhos e numeros se embaralham da direita para a esquerda. }
    BidiKeepLtr(Memo);
    Memo.Text := TFmLog.Text;
    if Memo.Text = '' then Memo.Text := TrText('FMx.LogEmpty');
    Memo.SelStart := Length(Memo.Text);
    Chk := D.AddCheck(TrText('FMx.LogToFile') + ' (' + ExtractFileName(TFmLog.FilePath) + ')', AToFile);
    D.AddFootButton(TrText('FMx.LogCopy')).OnClick := Handler(D,
      procedure
      begin
        Memo.SelectAll;
        Memo.CopyToClipboard;
      end);
    if D.Run then AToFile := Chk.Checked;
  finally
    D.Free;
  end;
end;

procedure ShowAppLog(AOwner: TComponent; const AArea: string; var AToFile: Boolean);
var
  D: TFmDlg;
  Memo: TMemo;
  Chk, Bad: TCheckBox;
  Area: TComboBox;
  L: TStringList;
  Items: TArray<string>;
  I, Sel: Integer;
  Fill: TProc;
begin
  D := TFmDlg.CreateDlg(AOwner, TrText('FMx.Log') + ' - FastFile', 'OK', 800, 560);
  L := TStringList.Create;
  try
    D.AddLabel(TrText('FMx.LogInfo'));
    L.Text := TAppLog.Areas;
    { A aba pedida aparece mesmo sem registro: assim fica claro que nada aconteceu nela. }
    if (AArea <> '') and (L.IndexOf(AArea) < 0) then L.Insert(0, AArea);
    Items := [TrText('AppLog.AllAreas')];
    for I := 0 to L.Count - 1 do Items := Items + [L[I]];
    Sel := 0;
    if AArea <> '' then Sel := L.IndexOf(AArea) + 1;
    Area := D.AddCombo(TrText('AppLog.Area'), Items, Sel);
    Bad := D.AddCheck(TrText('AppLog.Problems'), False);
    Memo := D.AddMemo(300);
    Memo.WordWrap := True;
    { Caminhos e numeros se embaralham da direita para a esquerda. }
    BidiKeepLtr(Memo);
    Fill := procedure
      var
        S: string;
      begin
        S := '';
        if Area.ItemIndex > 0 then S := Area.Items[Area.ItemIndex];
        S := TAppLog.Text(S, Bad.Checked);
        if S = '' then S := TrText('FMx.LogEmpty');
        Memo.Text := S;
        Memo.SelStart := Length(S);
        Memo.Perform(EM_SCROLLCARET, 0, 0);
      end;
    Fill();
    Area.OnChange := Handler(D, Fill);
    Bad.OnClick := Handler(D, Fill);
    Chk := D.AddCheck(TrText('FMx.LogToFile') + ' (' + ExtractFileName(TAppLog.FilePath) + ')', AToFile);
    D.AddFootButton(TrText('FMx.LogCopy')).OnClick := Handler(D,
      procedure
      begin
        Memo.SelectAll;
        Memo.CopyToClipboard;
      end);
    D.AddFootButton(TrText('FMx.LogFolder')).OnClick := Handler(D,
      procedure
      begin
        if FileExists(TAppLog.FilePath) then
          ShellExecute(0, 'open', 'explorer.exe', PChar('/select,"' + TAppLog.FilePath + '"'), nil, SW_SHOWNORMAL)
        else
          ShellExecute(0, 'open', PChar(ExtractFileDir(TAppLog.FilePath)), nil, nil, SW_SHOWNORMAL);
      end);
    D.AddFootButton(TrText('FMx.LogClear')).OnClick := Handler(D,
      procedure
      begin
        TAppLog.Clear;
        Fill();
      end);
    if D.Run then AToFile := Chk.Checked;
  finally
    { Fill guarda a si mesmo nos botoes. }
    Fill := nil;
    L.Free;
    D.Free;
  end;
end;

end.
