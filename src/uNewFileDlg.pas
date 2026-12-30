unit uNewFileDlg;

{ Janela de novo arquivo: caminho, codificacao e fim de linha. Usa os cartoes das abas de
  ferramenta, por isso acompanha idioma, zoom e tamanho de tela do mesmo jeito. }

interface

uses
  System.Classes, Vcl.Forms, uFileFormatConvert;

type
  TNewFileChoice = record
    Path: string;              { entrada: sugestao }
    Enc: string;
    Eol: TLineEndingKind;
    SetDefault: Boolean;
  end;

function CreateNewFileDialog(AOwner: TComponent; const AChoice: TNewFileChoice): TForm;
function AskNewFile(AOwner: TComponent; var AChoice: TNewFileChoice): Boolean;
{ Nome livre na pasta: "Novo arquivo.txt", "Novo arquivo (2).txt"... }
function SuggestNewFileName(const AFolder: string): string;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Math, System.IOUtils, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Graphics, Vcl.Menus, sTooledit, sCheckbox, uI18n, uBidiLayout, uFastFileScale, uFastFileMsgDlg,
  uConvertBatch, uToolTabUi;

type
  TNewFileForm = class(TForm)
  private
    FCard: TToolCard;
    FFoot: TPanel;
    FPath: TsFilenameEdit;
    FEnc, FEol: TComboBox;
    FDefault: TsCheckBox;
    FOk, FCancel: TButton;
    FIds: TArray<string>;
    FBusy: Boolean;
    procedure OkClick(Sender: TObject);
    procedure Arrange;
  protected
    procedure Resize; override;
    procedure DoShow; override;
  public
    procedure Build(const AChoice: TNewFileChoice);
    procedure Read(var AChoice: TNewFileChoice);
  end;

const
  KINDS: array[0..2] of TLineEndingKind = (lekWindows, lekUnix, lekMac);

function SuggestNewFileName(const AFolder: string): string;
var
  Base, Dir: string;
  N: Integer;
begin
  Base := Trim(StringReplace(StripHotkey(TrText('FileFormat.Menu.NewFile')), '...', '', []));
  Base := StringReplace(Base, #$2026, '', [rfReplaceAll]);
  Dir := AFolder;
  if (Dir = '') or not DirectoryExists(Dir) then Dir := TPath.GetDocumentsPath;
  Dir := IncludeTrailingPathDelimiter(Dir);
  Result := Dir + Base + '.txt';
  N := 2;
  while FileExists(Result) do
  begin
    Result := Dir + Base + ' (' + IntToStr(N) + ').txt';
    Inc(N);
  end;
end;

procedure TNewFileForm.Build(const AChoice: TNewFileChoice);
var
  L: TStringList;
  I: Integer;

  procedure AddLabel(const ACaption: string);
  var
    T: TLabel;
  begin
    T := TLabel.Create(Self);
    T.Parent := FCard;
    T.Transparent := True;
    T.ShowAccelChar := False;
    T.Caption := ACaption;
    FCard.Add(T, [cfNewLine]);
  end;

  function Combo: TComboBox;
  begin
    Result := TComboBox.Create(Self);
    Result.Parent := FCard;
    Result.Style := csDropDownList;
    Result.DropDownCount := 20;
    FCard.Add(Result, [cfNewLine, cfFill], 200);
  end;

begin
  Caption := Trim(StringReplace(StripHotkey(TrText('FileFormat.Menu.NewFile')), '...', '', []));
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  HelpKeyword := 'ff-nofit';
  BorderIcons := [biSystemMenu];
  Color := clWhite;
  FBusy := True;
  FCard := TToolCard.Create(Self);
  FCard.Parent := Self;
  AddLabel(TrText('File name:'));
  FPath := TsFilenameEdit.Create(Self);
  FPath.Parent := FCard;
  FPath.DialogKind := dkSave;
  FPath.MaxLength := 0;
  FPath.BoundLabel.Active := False;
  FPath.Filter := TrText('Text files (*.txt)') + '|*.txt|' + TrText('All files (*.*)') + '|*.*';
  FPath.Text := AChoice.Path;
  BidiKeepLtr(FPath);
  FCard.Add(FPath, [cfNewLine, cfFill], 200);
  AddLabel(TrText('FileFormat.Enc.Title') + ':');
  FEnc := Combo;
  L := TStringList.Create;
  try
    FillEncodingChoices(L, FIds);
    FEnc.Items.Assign(L);
  finally
    L.Free;
  end;
  FEnc.ItemIndex := 0;
  for I := 0 to High(FIds) do
    if SameEncodingChoice(FIds[I], AChoice.Enc) then
    begin
      FEnc.ItemIndex := I;
      Break;
    end;
  AddLabel(TrText('FileFormat.EOL.Title') + ':');
  FEol := Combo;
  for I := 0 to High(KINDS) do
  begin
    FEol.Items.Add(LineEndingKindCaption(KINDS[I]));
    if KINDS[I] = AChoice.Eol then FEol.ItemIndex := I;
  end;
  if FEol.ItemIndex < 0 then FEol.ItemIndex := 0;
  FDefault := TsCheckBox.Create(Self);
  FDefault.Parent := FCard;
  FDefault.Caption := TrText('Conv.SetDefault');
  FDefault.Checked := AChoice.SetDefault;
  FCard.Add(FDefault, [cfNewLine]);

  FFoot := TPanel.Create(Self);
  FFoot.Parent := Self;
  FFoot.BevelOuter := bvNone;
  FFoot.Caption := '';
  FFoot.ParentBackground := False;
  FFoot.Color := TColor($00F7F5F2);
  FFoot.HelpKeyword := 'ff-nofit';
  FOk := TButton.Create(Self);
  FOk.Parent := FFoot;
  FOk.Caption := TrText('OK');
  FOk.Default := True;
  FOk.OnClick := OkClick;
  FCancel := TButton.Create(Self);
  FCancel.Parent := FFoot;
  FCancel.Caption := TrText('Cancel');
  FCancel.Cancel := True;
  FCancel.ModalResult := mrCancel;
  FBusy := False;
  Canvas.Font.Assign(Font);
  FfPrepareDialog(Self, 520, 280);
  Arrange;
end;

procedure TNewFileForm.Arrange;
var
  BL: IInterface;
  H, FootH, BtnH, W, X: Integer;

  function BtnW(AButton: TButton): Integer;
  begin
    Result := Max(FfPx(84), Canvas.TextWidth(AButton.Caption) + FfPx(28));
  end;

begin
  if FBusy or (FCancel = nil) or (ClientWidth < FfPx(100)) then Exit;
  FBusy := True;
  try
    Canvas.Font.Assign(Font);
    BL := BidiLayoutScope([FCard, FFoot]);
    H := FCard.Arrange(ClientWidth);
    BtnH := Max(FfPx(27), Canvas.TextHeight('Wg') + FfPx(12));
    FootH := BtnH + FfPx(18);
    ClientHeight := H + FootH;
    FCard.SetBounds(0, 0, ClientWidth, H);
    FCard.Place(0);
    FFoot.SetBounds(0, ClientHeight - FootH, ClientWidth, FootH);
    X := ClientWidth - FfPx(12);
    W := BtnW(FCancel);
    Dec(X, W);
    FCancel.SetBounds(X, FfPx(9), W, BtnH);
    W := BtnW(FOk);
    Dec(X, W + FfPx(8));
    FOk.SetBounds(X, FfPx(9), W, BtnH);
  finally
    BL := nil;
    FBusy := False;
  end;
end;

procedure TNewFileForm.Resize;
begin
  inherited;
  Arrange;
end;

procedure TNewFileForm.DoShow;
begin
  inherited;
  Arrange;
  { So' o nome, sem a pasta e a extensao: digitar ja' troca. }
  FPath.SetFocus;
  FPath.SelStart := Length(ExtractFilePath(FPath.Text));
  FPath.SelLength := Length(ChangeFileExt(ExtractFileName(FPath.Text), ''));
end;

procedure TNewFileForm.OkClick(Sender: TObject);
var
  P: string;
begin
  P := Trim(FPath.Text).Trim(['"']);
  if ExtractFileName(P) = '' then
  begin
    FastFileMsgWarn(TrText('Please specify an output filename.'), Caption);
    Exit;
  end;
  P := ExpandFileName(P);
  if ExtractFileExt(P) = '' then P := P + '.txt';
  if not DirectoryExists(ExtractFilePath(P)) then
  begin
    FastFileMsgWarn(TrText('ToolTab.NoFolder') + #13#10 + ExtractFilePath(P), Caption);
    Exit;
  end;
  if FileExists(P) and not FastFileMsgYesNo(Format(TrText('MergeFiles.Join.OverwriteConfirm'), [P]),
    Caption, False) then Exit;
  FPath.Text := P;
  ModalResult := mrOk;
end;

procedure TNewFileForm.Read(var AChoice: TNewFileChoice);
begin
  AChoice.Path := FPath.Text;
  AChoice.Enc := FIds[EnsureRange(FEnc.ItemIndex, 0, High(FIds))];
  AChoice.Eol := KINDS[EnsureRange(FEol.ItemIndex, 0, High(KINDS))];
  AChoice.SetDefault := FDefault.Checked;
end;

function CreateNewFileDialog(AOwner: TComponent; const AChoice: TNewFileChoice): TForm;
begin
  Result := TNewFileForm.CreateNew(AOwner);
  TNewFileForm(Result).Build(AChoice);
end;

function AskNewFile(AOwner: TComponent; var AChoice: TNewFileChoice): Boolean;
var
  F: TForm;
begin
  F := CreateNewFileDialog(AOwner, AChoice);
  try
    F.Position := poOwnerFormCenter;
    Result := F.ShowModal = mrOk;
    if Result then TNewFileForm(F).Read(AChoice);
  finally
    F.Free;
  end;
end;

end.
