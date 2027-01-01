unit uMergeLinesTab;

{ Aba "Mesclar linhas": troca o conteudo de varias linhas do arquivo aberto de uma vez.
  A lista e' virtual (OwnerData); o texto atual de cada linha so' e' lido quando aparece. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IniFiles, System.Generics.Collections,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.Dialogs, sTooledit, sCheckbox, uToolTabUi;

type
  TDeltaState = (dsUnknown, dsChanged, dsSame, dsBeyond);

  TDeltaLine = record
    Line: Int64;
    Text, Current: string;
    State: TDeltaState;
  end;

  { False: a linha nao pode ser lida (ou nao existe). }
  TDeltaReadLine = function(const ALine: Int64; out AText: string): Boolean of object;

  TMergeLinesTab = class(TToolTabForm)
  private
    FLines: TList<TDeltaLine>;
    FTotal: Int64;
    FFilePath: string;
    FOnReadLine: TDeltaReadLine;
    FNumber, FText: TEdit;
    FLoad, FAdd, FRemove, FCopy, FImport, FExport, FClear: TButton;
    FList: TListView;
    FNewFile: TsCheckBox;
    FOutput: TsFilenameEdit;
    FCards: array[0..2] of TToolCard;
    LNumber, LText, LHint, LStatus, LFormat: TLabel;
    function IndexOf(const ALine: Int64; out AIndex: Integer): Boolean;
    procedure Refresh(AIndex: Integer);
    procedure ListChanged;
    procedure ListData(Sender: TObject; Item: TListItem);
    procedure ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure ListKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    procedure SizeColumns;
    procedure LoadClick(Sender: TObject);
    procedure AddClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure ImportClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure NumberKey(Sender: TObject; var Key: Char);
    procedure TextKey(Sender: TObject; var Key: Char);
    procedure Status(const AMsg: string);
    function DraftLine: Int64;
    function StateText(AState: TDeltaState): string;
    function GetOutput: string;
    procedure SetTotal(const AValue: Int64);
  protected
    procedure Build; override;
    procedure ApplyTexts; override;
    procedure UpdateState; override;
    procedure UpdateFacts; override;
    procedure Resize; override;
    procedure ResetOptions; override;
    procedure LoadPrefs(AIni: TCustomIniFile); override;
    procedure SavePrefs(AIni: TCustomIniFile); override;
    procedure DropPaths(const APaths: TArray<string>); override;
    function PreviewWork: TToolPreviewWork; override;
    function GuideText: string; override;
    function OkText: string; override;
  public
    constructor CreateTool(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Clear;
    procedure SetLine(const ALine: Int64; const AText: string);
    { Le "numero: texto". Devolve quantas entraram; AIgnored: linhas fora do formato ou do limite. }
    function AddLines(ALines: TStrings; out AIgnored: Integer): Integer;
    procedure ImportFile(const APath: string);
    { "numero: texto", em ordem: o formato que a thread de mesclagem le. }
    procedure SaveTo(ADest: TStrings);
    { O que esta' nos campos e ainda nao foi para a lista. }
    procedure FlushDraft;
    function Count: Integer;
    function BeyondCount: Integer;
    procedure FocusFirst;
    property FilePath: string read FFilePath write FFilePath;
    { 0: ainda nao se sabe. }
    property TotalLines: Int64 read FTotal write SetTotal;
    property OnReadLine: TDeltaReadLine read FOnReadLine write FOnReadLine;
    function SaveToNew: Boolean;
    property OutputPath: string read GetOutput;
  end;

implementation

uses uAppErrors,
  System.Math, System.StrUtils, Vcl.Graphics, Vcl.Clipbrd, Winapi.CommCtrl, uI18n, uFastFileMsgDlg,
  UnConsts, uUserPrefs, uBidiLayout, uFastFileScale, uFileParts, uFilePartsTabs, uTextEncoding, UnUtils,
  uDiskSpaceCheck;

const
  { Mais do que isto de texto numa importacao nao e' uma lista de linhas a trocar. }
  IMPORT_MAX_BYTES = 256 * 1024 * 1024;

constructor TMergeLinesTab.CreateTool(AOwner: TComponent);
begin
  FLines := TList<TDeltaLine>.Create;
  inherited;
end;

destructor TMergeLinesTab.Destroy;
begin
  inherited;
  FreeAndNil(FLines);
end;

procedure TMergeLinesTab.Build;

  function Edit: TEdit;
  begin
    Result := TEdit.Create(Self);
    Result.Parent := FCards[0];
  end;

begin
  FCards[0] := NewCard(1);
  FCards[1] := NewCard(2);
  FCards[2] := NewCard(0);

  LNumber := NewLabel(FCards[0]);
  FCards[0].Add(LNumber);
  FNumber := Edit;
  FNumber.MaxLength := 15;
  FNumber.OnKeyPress := NumberKey;
  FNumber.OnChange := Changed;
  FCards[0].Add(FNumber, [], 110);
  FLoad := NewButton(FCards[0], LoadClick);
  FCards[0].Add(FLoad);
  LText := NewLabel(FCards[0]);
  FCards[0].Add(LText, [cfNewLine]);
  FText := Edit;
  FText.OnKeyPress := TextKey;
  BidiKeepLtr(FText);
  FCards[0].Add(FText, [cfNewLine, cfFill], 160);
  FAdd := NewButton(FCards[0], AddClick);
  FCards[0].Add(FAdd);
  LHint := NewLabel(FCards[0], True);
  FCards[0].Add(LHint, [cfWrap]);

  FNewFile := TsCheckBox.Create(Self);
  FNewFile.Parent := FCards[1];
  FNewFile.OnClick := Changed;
  FCards[1].Add(FNewFile);
  FOutput := TsFilenameEdit.Create(Self);
  FOutput.Parent := FCards[1];
  FOutput.DialogKind := dkSave;
  FOutput.MaxLength := 0;
  FOutput.BoundLabel.Active := False;
  FOutput.OnChange := Changed;
  BidiKeepLtr(FOutput);
  FCards[1].Add(FOutput, [cfNewLine, cfFill], 160);
  LFormat := NewLabel(FCards[1], True);
  FCards[1].Add(LFormat, [cfWrap]);

  FRemove := NewButton(FCards[2], RemoveClick);
  FCards[2].Add(FRemove);
  FCopy := NewButton(FCards[2], CopyClick);
  FCards[2].Add(FCopy);
  FImport := NewButton(FCards[2], ImportClick);
  FCards[2].Add(FImport);
  FExport := NewButton(FCards[2], ExportClick);
  FCards[2].Add(FExport);
  FClear := NewButton(FCards[2], ClearClick);
  FCards[2].Add(FClear);
  LStatus := NewLabel(FCards[2], True);
  FCards[2].Add(LStatus);
  FList := TListView.Create(Self);
  FList.Parent := FCards[2];
  FList.ViewStyle := vsReport;
  FList.OwnerData := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.MultiSelect := True;
  FList.HideSelection := False;
  FList.GridLines := True;
  FList.DoubleBuffered := True;
  FList.OnData := ListData;
  FList.OnSelectItem := ListSelect;
  FList.OnKeyDown := ListKey;
  FList.OnCustomDrawItem := ListDraw;
  FList.Columns.Add.Alignment := taRightJustify;
  FList.Columns.Add;
  FList.Columns.Add;
  FList.Columns.Add;
  FCards[2].Add(FList, [cfNewLine, cfFill, cfGrow], 160, 110);
end;

function TMergeLinesTab.GuideText: string;
begin
  Result := TrText('MergeLines.Guide');
end;

function TMergeLinesTab.OkText: string;
begin
  Result := TrText('Merge');
end;

procedure TMergeLinesTab.ApplyTexts;
begin
  Caption := TrText('Merge lines');
  inherited;
  FCards[0].Title := TrText('MergeLines.Edit');
  FCards[1].Title := TrText('ToolTab.WhereToSave');
  FCards[2].Title := TrText('MergeLines.List');
  LNumber.Caption := TrText('Line Number:');
  LText.Caption := TrText('MergeLines.ColNew');
  FLoad.Caption := TrText('MergeLines.LoadCurrent');
  FLoad.Hint := TrText('Tip.LoadLine');
  FAdd.Caption := TrText('Add/Update');
  LHint.Caption := Format(TrText('DeltaEditor.Hint'), [PrefMergeMaxLines]) +
    ' (' + Format(TrText('Limit.DefaultValue'), [DEF_MERGE_MAX_LINES]) + ')';
  FNewFile.Caption := TrText('ToolTab.SaveToNew');
  FOutput.Filter := TrText('All files (*.*)|*.*');
  LFormat.Caption := TrText('MergeLines.ImportHint');
  FRemove.Caption := TrText('Remove');
  FCopy.Caption := TrText('Copy');
  FImport.Caption := TrText('Import');
  FExport.Caption := TrText('AICaps.Export');
  FClear.Caption := TrText('BookmarkBar.ClearAll');
  FList.Columns[0].Caption := TrText('LinesPreview.ColLine');
  FList.Columns[1].Caption := TrText('MergeLines.ColCurrent');
  FList.Columns[2].Caption := TrText('MergeLines.ColNew');
  FList.Columns[3].Caption := TrText('ScriptPreview.ColStatus');
  LStatus.Caption := '';
end;

function TMergeLinesTab.IndexOf(const ALine: Int64; out AIndex: Integer): Boolean;
var
  A, B, M: Integer;
begin
  A := 0;
  B := FLines.Count - 1;
  while A <= B do
  begin
    M := (A + B) div 2;
    if FLines[M].Line = ALine then
    begin
      AIndex := M;
      Exit(True);
    end;
    if FLines[M].Line < ALine then A := M + 1 else B := M - 1;
  end;
  AIndex := A;
  Result := False;
end;

procedure TMergeLinesTab.Refresh(AIndex: Integer);
var
  D: TDeltaLine;
begin
  D := FLines[AIndex];
  if D.State <> dsUnknown then Exit;
  if (FTotal > 0) and (D.Line > FTotal) then
    D.State := dsBeyond
  else if Assigned(FOnReadLine) and FOnReadLine(D.Line, D.Current) then
  begin
    if D.Current = D.Text then D.State := dsSame else D.State := dsChanged;
  end
  else
    Exit;
  FLines[AIndex] := D;
end;

procedure TMergeLinesTab.SetTotal(const AValue: Int64);
var
  I: Integer;
  D: TDeltaLine;
begin
  FTotal := AValue;
  for I := 0 to FLines.Count - 1 do
  begin
    D := FLines[I];
    D.State := dsUnknown;
    FLines[I] := D;
  end;
  ListChanged;
end;

procedure TMergeLinesTab.ListChanged;
begin
  FList.Items.Count := FLines.Count;
  FList.Invalidate;
  Changed(nil);
end;

function TMergeLinesTab.StateText(AState: TDeltaState): string;
begin
  case AState of
    dsChanged: Result := TrText('MergeLines.StChanged');
    dsSame: Result := TrText('MergeLines.StSame');
    dsBeyond: Result := TrText('MergeLines.StBeyond');
  else
    Result := '';
  end;
end;

procedure TMergeLinesTab.ListData(Sender: TObject; Item: TListItem);
var
  D: TDeltaLine;
begin
  if (Item.Index < 0) or (Item.Index >= FLines.Count) then Exit;
  Refresh(Item.Index);
  D := FLines[Item.Index];
  Item.Caption := FormatNumber(D.Line);
  { O controle so' mostra o comeco; textos enormes o deixariam lento. }
  Item.SubItems.Add(Copy(D.Current, 1, 1024));
  Item.SubItems.Add(Copy(D.Text, 1, 1024));
  Item.SubItems.Add(StateText(D.State));
end;

procedure TMergeLinesTab.ListDraw(Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  if (Item.Index < 0) or (Item.Index >= FLines.Count) then Exit;
  case FLines[Item.Index].State of
    dsSame: Sender.Canvas.Font.Color := $00808080;
    dsBeyond: Sender.Canvas.Font.Color := $00004C80;
  end;
end;

procedure TMergeLinesTab.ListSelect(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected and (FList.SelCount = 1) and (Item <> nil) and (Item.Index < FLines.Count) then
  begin
    FNumber.Text := IntToStr(FLines[Item.Index].Line);
    FText.Text := FLines[Item.Index].Text;
  end;
  Changed(nil);
end;

procedure TMergeLinesTab.ListKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) then
    RemoveClick(nil)
  else if (Key = Ord('A')) and (Shift = [ssCtrl]) then
    FList.SelectAll
  else if (Key = Ord('C')) and (Shift = [ssCtrl]) then
    CopyClick(nil)
  else
    Exit;
  Key := 0;
end;

procedure TMergeLinesTab.SizeColumns;
var
  W, L, S: Integer;
begin
  if (FList = nil) or not FList.HandleAllocated or (FList.Columns.Count < 4) then Exit;
  { Trocar o sentido do texto (idioma) recria o controle, que volta sem as linhas. }
  if ListView_GetItemCount(FList.Handle) <> FLines.Count then
    FList.Items.Count := FLines.Count;
  Canvas.Font.Assign(FList.Font);
  L := Max(Canvas.TextWidth(FormatNumber(Max(FTotal, Int64(9999999)))), Canvas.TextWidth(FList.Columns[0].Caption)) + FfPx(20);
  S := Max(Max(Canvas.TextWidth(StateText(dsChanged)), Canvas.TextWidth(StateText(dsBeyond))),
    Max(Canvas.TextWidth(StateText(dsSame)), Canvas.TextWidth(FList.Columns[3].Caption))) + FfPx(20);
  W := FList.Width - GetSystemMetrics(SM_CXVSCROLL) - FfPx(6) - L - S;
  FList.Columns[0].Width := L;
  FList.Columns[1].Width := Max(FfPx(90), W div 2);
  FList.Columns[2].Width := Max(FfPx(90), W - W div 2);
  FList.Columns[3].Width := S;
end;

procedure TMergeLinesTab.Resize;
begin
  inherited;
  SizeColumns;
end;

procedure TMergeLinesTab.UpdateState;
begin
  FLoad.Enabled := DraftLine > 0;
  FAdd.Enabled := DraftLine > 0;
  FRemove.Enabled := FList.SelCount > 0;
  FCopy.Enabled := FList.SelCount > 0;
  FExport.Enabled := FLines.Count > 0;
  FClear.Enabled := FLines.Count > 0;
  FOutput.Visible := FNewFile.Checked;
end;

procedure TMergeLinesTab.UpdateFacts;
const
  { Ler o texto atual de muitas linhas so' para o resumo travaria a tela. }
  STATE_MAX = 2000;
var
  I, NChanged, NSame, NBeyond: Integer;
  Free, Size: Int64;
  Note: string;
  Tone: TToolTone;
begin
  SizeColumns;
  NChanged := 0;
  NSame := 0;
  NBeyond := BeyondCount;
  if FLines.Count <= STATE_MAX then
    for I := 0 to FLines.Count - 1 do
    begin
      Refresh(I);
      case FLines[I].State of
        dsChanged: Inc(NChanged);
        dsSame: Inc(NSame);
      end;
    end;
  Size := 0;
  if (FFilePath <> '') and FileExists(FFilePath) then
    Size := UnUtils.GetFileSize(FFilePath);
  Free := FreeSpaceFor(IfThen(SaveToNew and (OutputPath <> ''), OutputPath, FFilePath));
  Note := '';
  Tone := ttInfo;
  if FLines.Count > PrefMergeMaxLines then
  begin
    Note := Format(TrText('ListView.SelLimitExceeded'), [FLines.Count, PrefMergeMaxLines]);
    Tone := ttError;
  end
  else if NBeyond > 0 then
  begin
    Note := Format(TrText('MergeLines.Beyond'), [NBeyond, FormatNumber(FTotal)]);
    Tone := ttWarn;
  end
  else if SaveToNew and (OutputPath = '') then
  begin
    Note := TrText('Please specify an output filename.');
    Tone := ttWarn;
  end
  else if SaveToNew then
    Note := TrText('SplitByLines.FooterHint');
  SetFacts([
    TrText('MergeLines.List'), FormatNumber(FLines.Count),
    TrText('MergeLines.StChanged'), IfThen(NChanged > 0, FormatNumber(NChanged), ''),
    TrText('MergeLines.StSame'), IfThen(NSame > 0, FormatNumber(NSame), ''),
    TrText('MergeLines.StBeyond'), IfThen(NBeyond > 0, FormatNumber(NBeyond), ''),
    TrText('ExportDone.FileLabel'), IfThen(SaveToNew, OutputPath, FFilePath),
    TrText('Assistant.Offer.FileInfo.Size'), IfThen(Size > 0, FormatByteSize(Size), ''),
    TrText('ToolTab.FreeSpace'), IfThen(Free >= 0, FormatByteSize(Free), '')], Note, Tone);
end;

procedure TMergeLinesTab.ResetOptions;
begin
  FNewFile.Checked := False;
end;

procedure TMergeLinesTab.LoadPrefs(AIni: TCustomIniFile);
begin
  FNewFile.Checked := AIni.ReadBool('MergeLines', 'NewFile', False);
end;

procedure TMergeLinesTab.SavePrefs(AIni: TCustomIniFile);
begin
  AIni.WriteBool('MergeLines', 'NewFile', FNewFile.Checked);
end;

procedure TMergeLinesTab.DropPaths(const APaths: TArray<string>);
begin
  ImportFile(APaths[0]);
end;

function TMergeLinesTab.DraftLine: Int64;
begin
  Result := StrToInt64Def(Trim(FNumber.Text), 0);
end;

procedure TMergeLinesTab.Status(const AMsg: string);
begin
  LStatus.Caption := AMsg;
  Relayout;
end;

procedure TMergeLinesTab.NumberKey(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    FText.SetFocus;
  end
  else if (Key >= ' ') and not CharInSet(Key, ['0'..'9']) then
    Key := #0;
end;

procedure TMergeLinesTab.TextKey(Sender: TObject; var Key: Char);
begin
  if Key <> #13 then Exit;
  Key := #0;
  AddClick(nil);
end;

procedure TMergeLinesTab.LoadClick(Sender: TObject);
var
  S: string;
begin
  if (FTotal > 0) and (DraftLine > FTotal) then
    FastFileMsgInfo(TrText('MergeLines.StBeyond'))
  else if Assigned(FOnReadLine) and FOnReadLine(DraftLine, S) then
  begin
    FText.Text := S;
    FText.SetFocus;
  end;
end;

procedure TMergeLinesTab.SetLine(const ALine: Int64; const AText: string);
var
  D: TDeltaLine;
  I: Integer;
begin
  if ALine < 1 then Exit;
  D := Default(TDeltaLine);
  D.Line := ALine;
  D.Text := AText;
  if IndexOf(ALine, I) then
    FLines[I] := D
  else
    FLines.Insert(I, D);
end;

procedure TMergeLinesTab.AddClick(Sender: TObject);
var
  I: Integer;
  Had: Boolean;
  N: Int64;
begin
  N := DraftLine;
  if N < 1 then
  begin
    FastFileMsgInfo(TrText('Line number must be greater than 0.'));
    FNumber.SetFocus;
    Exit;
  end;
  Had := IndexOf(N, I);
  if not Had and (FLines.Count >= PrefMergeMaxLines) then
  begin
    FastFileMsgInfo(Format(TrText('ListView.SelLimitExceeded'), [FLines.Count + 1, PrefMergeMaxLines]));
    Exit;
  end;
  SetLine(N, FText.Text);
  FNumber.Clear;
  FText.Clear;
  FList.ClearSelection;
  ListChanged;
  FList.Items[I].MakeVisible(False);
  Status(Format(TrText(IfThen(Had, 'DeltaEditor.Updated: %d', 'DeltaEditor.Added: %d')), [N]));
  FNumber.SetFocus;
end;

procedure TMergeLinesTab.FlushDraft;
begin
  if DraftLine < 1 then Exit;
  SetLine(DraftLine, FText.Text);
  ListChanged;
end;

procedure TMergeLinesTab.RemoveClick(Sender: TObject);
var
  I, N: Integer;
  Keep: TList<TDeltaLine>;
begin
  if FList.SelCount = 0 then Exit;
  Keep := TList<TDeltaLine>.Create;
  try
    for I := 0 to FLines.Count - 1 do
      if ListView_GetItemState(FList.Handle, I, LVIS_SELECTED) = 0 then
        Keep.Add(FLines[I]);
    N := FLines.Count - Keep.Count;
    FList.ClearSelection;
    FLines.Clear;
    FLines.AddRange(Keep);
  finally
    Keep.Free;
  end;
  FNumber.Clear;
  FText.Clear;
  ListChanged;
  Status(Format(TrText('DeltaEditor.Removed: %d'), [N]));
end;

procedure TMergeLinesTab.CopyClick(Sender: TObject);
var
  I, N: Integer;
  B: TStringBuilder;
begin
  N := 0;
  B := TStringBuilder.Create;
  try
    for I := 0 to FLines.Count - 1 do
      if ListView_GetItemState(FList.Handle, I, LVIS_SELECTED) <> 0 then
      begin
        B.AppendLine(FLines[I].Text);
        Inc(N);
      end;
    if N = 0 then Exit;
    Clipboard.AsText := B.ToString;
  finally
    B.Free;
  end;
  Status(Format(TrText('DeltaEditor.Copied: %d'), [N]));
end;

function TMergeLinesTab.AddLines(ALines: TStrings; out AIgnored: Integer): Integer;
var
  S, Num: string;
  P, I: Integer;
  N: Int64;
begin
  Result := 0;
  AIgnored := 0;
  for S in ALines do
  begin
    if Trim(S) = '' then Continue;
    { "12: texto" ou "12<TAB>texto" (colado de uma planilha). }
    P := 1;
    while (P <= Length(S)) and not CharInSet(S[P], [':', #9]) do Inc(P);
    Num := Trim(Copy(S, 1, P - 1));
    if (P > Length(S)) or not TryStrToInt64(Num, N) or (N < 1) or
       (not IndexOf(N, I) and (FLines.Count >= PrefMergeMaxLines)) then
    begin
      Inc(AIgnored);
      Continue;
    end;
    if (S[P] = ':') and (Copy(S, P + 1, 1) = ' ') then Inc(P);
    SetLine(N, Copy(S, P + 1, MaxInt));
    Inc(Result);
  end;
  ListChanged;
end;

procedure TMergeLinesTab.ImportFile(const APath: string);
var
  L: TStringList;
  F: TFileStream;
  Raw: AnsiString;
  T: TTextLayout;
  N, Ignored: Integer;
begin
  try
    if UnUtils.GetFileSize(APath) > IMPORT_MAX_BYTES then
    begin
      FastFileMsgInfo(TrText('MergeLines.ImportHint'));
      Exit;
    end;
    T := TextLayoutOf(APath);
    L := TStringList.Create;
    try
      F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
      try
        F.Position := Length(T.Bom);
        SetLength(Raw, F.Size - F.Position);
        if Raw <> '' then F.ReadBuffer(Pointer(Raw)^, Length(Raw));
      finally
        F.Free;
      end;
      L.Text := FileBytesToUnicodeText(Raw, T.Enc);
      N := AddLines(L, Ignored);
    finally
      L.Free;
    end;
    Status(Format(TrText('MergeLines.Imported'), [N, Ignored]));
    if N = 0 then FastFileMsgInfo(TrText('MergeLines.ImportHint'));
  except
    on E: Exception do
      FastFileMsgError(UserErrorText(E, 'MergeLines'));
  end;
end;

procedure TMergeLinesTab.ImportClick(Sender: TObject);
var
  D: TOpenDialog;
begin
  D := TOpenDialog.Create(Self);
  try
    D.Filter := TrText('All files (*.*)|*.*');
    D.Options := D.Options + [ofFileMustExist, ofHideReadOnly];
    if D.Execute(Handle) then ImportFile(D.FileName);
  finally
    D.Free;
  end;
end;

procedure TMergeLinesTab.ExportClick(Sender: TObject);
var
  D: TSaveDialog;
  L: TStringList;
begin
  D := TSaveDialog.Create(Self);
  L := TStringList.Create;
  try
    D.Filter := TrText('All files (*.*)|*.*');
    D.DefaultExt := 'txt';
    D.Options := D.Options + [ofOverwritePrompt, ofPathMustExist];
    if not D.Execute(Handle) then Exit;
    if (FFilePath <> '') and SameText(ExpandFileName(D.FileName), ExpandFileName(FFilePath)) then
    begin
      FastFileMsgInfo(TrText('SplitByLines.Error.SameOutput'));
      Exit;
    end;
    SaveTo(L);
    try
      L.SaveToFile(D.FileName, TEncoding.UTF8);
      Status(ExtractFileName(D.FileName));
    except
      on E: Exception do FastFileMsgError(UserErrorText(E, 'MergeLines'));
    end;
  finally
    L.Free;
    D.Free;
  end;
end;

procedure TMergeLinesTab.Clear;
begin
  FList.ClearSelection;
  FLines.Clear;
  ListChanged;
end;

procedure TMergeLinesTab.ClearClick(Sender: TObject);
var
  N: Integer;
begin
  N := FLines.Count;
  Clear;
  Status(Format(TrText('DeltaEditor.Removed: %d'), [N]));
end;

procedure TMergeLinesTab.SaveTo(ADest: TStrings);
var
  D: TDeltaLine;
begin
  for D in FLines do
    ADest.Add(IntToStr(D.Line) + ': ' + D.Text);
end;

function TMergeLinesTab.Count: Integer;
begin
  Result := FLines.Count;
end;

function TMergeLinesTab.BeyondCount: Integer;
var
  I: Integer;
begin
  Result := 0;
  if FTotal <= 0 then Exit;
  I := FLines.Count - 1;
  while (I >= 0) and (FLines[I].Line > FTotal) do
  begin
    Inc(Result);
    Dec(I);
  end;
end;

procedure TMergeLinesTab.FocusFirst;
begin
  if FNumber.CanFocus then FNumber.SetFocus;
end;

function TMergeLinesTab.SaveToNew: Boolean;
begin
  Result := FNewFile.Checked;
end;

function TMergeLinesTab.GetOutput: string;
begin
  Result := Trim(FOutput.Text);
end;

function TMergeLinesTab.PreviewWork: TToolPreviewWork;
const
  MAX_SHOWN = 1000;
  MAX_COL = 400;
var
  B: TStringBuilder;
  I: Integer;
  D: TDeltaLine;
  S, Num: string;
begin
  { O texto atual vem da tela principal: so' pode ser lido aqui, na thread dela. }
  FlushDraft;
  B := TStringBuilder.Create;
  try
    if FLines.Count = 0 then B.Append(TrText('No lines entered. Operation cancelled.'));
    for I := 0 to Min(FLines.Count, MAX_SHOWN) - 1 do
    begin
      Refresh(I);
      D := FLines[I];
      Num := FormatNumber(D.Line);
      if D.State = dsSame then
        B.AppendLine('= ' + Num + ': ' + Copy(D.Text, 1, MAX_COL))
      else
      begin
        if D.State = dsChanged then
          B.AppendLine('- ' + Num + ': ' + Copy(D.Current, 1, MAX_COL));
        B.AppendLine('+ ' + Num + ': ' + Copy(D.Text, 1, MAX_COL));
      end;
    end;
    if FLines.Count > MAX_SHOWN then B.AppendLine('...');
    S := B.ToString;
  finally
    B.Free;
  end;
  Result := function(const AProgress: TPartProgress; const ACancel: TPartCancel): string
    begin
      Result := S;
    end;
end;

end.
