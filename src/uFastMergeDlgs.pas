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
{ O que exportar. ACounts: linhas de cada tipo; APending: ha' decisoes por salvar. }
function EditExport(AOwner: TComponent; const ACounts: TDxCounts; APending: Boolean;
  var AOpt: TDxOptions): Boolean;
{ As operacoes desta sessao. AToFile: gravar tambem em disco. }
procedure ShowFmLog(AOwner: TComponent; var AToFile: Boolean);

var
  { Testes: recebe a janela pronta no lugar de ShowModal; True = OK. }
  FmDlgProbe: TFunc<TObject, Boolean>;

implementation

uses
  Winapi.Windows, Winapi.Messages, System.Types, System.Math,
  System.RegularExpressions, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  uI18n, UnConsts, uFastFileScale, uFastFileMsgDlg, uBidiLayout, uFastMergeLog;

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
    constructor CreateDlg(AOwner: TComponent; const ATitle, AOkText: string; AWidth, AHeight: Integer);
    destructor Destroy; override;
    procedure OkClick(Sender: TObject);
    function AddLabel(const S: string; AMuted: Boolean = False): TLabel;
    function AddEdit(const ALabel, AValue: string): TEdit;
    function AddCombo(const ALabel: string; const AItems: array of string; AIndex: Integer): TComboBox;
    function AddCheck(const S: string; AValue: Boolean): TCheckBox;
    function AddMemo(AHeight: Integer): TMemo;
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
    { Botoes: em uma linha ou, sem espaco, o extra em cima. }
    H := BH + 2 * FfPx(8);
    X := ClientWidth - M - BtnW(FCancel);
    FCancel.SetBounds(X, FfPx(8), BtnW(FCancel), BH);
    Dec(X, FfPx(8) + BtnW(FOk));
    FOk.SetBounds(X, FfPx(8), BtnW(FOk), BH);
    for I := 0 to FFoot.ControlCount - 1 do
      if FFoot.Controls[I].Tag = 1 then
      begin
        W := BtnW(TButton(FFoot.Controls[I]));
        if M + W + FfPx(8) > X then
        begin
          FOk.Top := FfPx(8) + BH + FfPx(6);
          FCancel.Top := FOk.Top;
          Inc(H, BH + FfPx(6));
        end;
        FFoot.Controls[I].SetBounds(M, FfPx(8), Min(W, ClientWidth - 2 * M), BH);
      end;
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
      if C is TMemo then Memo := C;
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

end.
