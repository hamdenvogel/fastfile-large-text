unit uConvertTab;

{ Aba "Converter codificacao e fim de linha": varios arquivos ou uma pasta, numa passada so'.
  O trabalho com bytes esta' em uConvertBatch e uFileFormatConvert. }

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, uAsyncWork, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls,
  Vcl.Forms, sTooledit, sCheckbox, sRadioButton, uFileFormatConvert, uConvertBatch, uToolTabUi;

type
  TConvertTab = class(TToolTabForm)
  private
    FItems: TConvertItems;
    FCards: array[0..2] of TToolCard;
    FAdd, FAddDir, FRemove, FClear, FReport: TButton;
    FSub, FBackup: TsCheckBox;
    FMask: TEdit;
    FList: TListView;
    FSrcEnc, FNewEnc, FNewEol, FLoss: TComboBox;
    FReplace, FOther: TsRadioButton;
    FOutDir: TsDirectoryEdit;
    LMask, LDrop, LSrc, LEnc, LEol, LLoss: TLabel;
    FIds: TArray<string>;
    FWantSrc, FWantEnc: string;
    procedure AddClick(Sender: TObject);
    procedure AddDirClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure ReportClick(Sender: TObject);
    procedure EncChange(Sender: TObject);
    procedure ListData(Sender: TObject; Item: TListItem);
    procedure ListDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
      var DefaultDraw: Boolean);
    procedure ListTip(Sender: TObject; Item: TListItem; var InfoTip: string);
    procedure ListKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ListResize(Sender: TObject);
    procedure SyncList;
    procedure FillEncodings;
  protected
    procedure Build; override;
    procedure ApplyTexts; override;
    procedure UpdateState; override;
    procedure UpdateFacts; override;
    procedure ResetOptions; override;
    procedure LoadPrefs(AIni: TCustomIniFile); override;
    procedure SavePrefs(AIni: TCustomIniFile); override;
    procedure DropPaths(const APaths: TArray<string>); override;
    function AcceptsFolders: Boolean; override;
    function PreviewWork: TToolPreviewWork; override;
    function GuideText: string; override;
    function OkText: string; override;
  public
    { Arquivos e pastas; os repetidos entram uma vez. }
    procedure AddPaths(const APaths: TArray<string>);
    function Options: TConvertBatchOptions;
    { AEnc = '' e lekUnknown: manter. }
    procedure Choose(const AEnc: string; AEol: TLineEndingKind);
    function Contains(const APath: string): Boolean;
    procedure RefreshPath(const APath: string);
    function ReplacesOriginals: Boolean;
    { Confere, pergunta e converte. AInUse: arquivo aberto no programa, trocado por ASwap. }
    function Execute(const AInUse: string; const ASwap: TConvertSwap): Boolean;
    function ResultText(const AItem: TConvertItem): string;
    property Items: TConvertItems read FItems;
  end;

{ Roda AWork fora da thread da tela, com porcentagem e Cancelar. }
procedure RunConvertWork(AControl: TWinControl; const ACaption: string; const AWork: TUiWork);

implementation

uses uAppErrors,
  Winapi.Windows, Winapi.CommCtrl, System.Math, System.StrUtils, System.UITypes,
  System.Generics.Collections, Vcl.Graphics, Vcl.Dialogs, uI18n, uBidiLayout, uFastFileScale,
  uFastFileMsgDlg, uFastFileWatchdog, uSmoothLoading, uDiskSpaceCheck, uFileParts, uFilePartsTabs,
  uCloudFiles, uCloudUi, UnUtils;

type
  TControlHack = class(TControl);

{ A espera comum do programa (uAsyncWork): bloqueia os outros comandos e permite cancelar. }
procedure RunConvertWork(AControl: TWinControl; const ACaption: string; const AWork: TUiWork);
begin
  RunUiWork(ACaption, AWork, True, 0);
end;

{ TConvertTab }

procedure TConvertTab.Build;

  function Combo(ACard: TToolCard; AChange: TNotifyEvent): TComboBox;
  begin
    Result := TComboBox.Create(Self);
    Result.Parent := ACard;
    Result.Style := csDropDownList;
    Result.DropDownCount := 20;
    Result.OnChange := AChange;
    ACard.Add(Result, [cfFill], 170);
  end;

  function Check(ACard: TToolCard; AFlags: TCellFlags): TsCheckBox;
  begin
    Result := TsCheckBox.Create(Self);
    Result.Parent := ACard;
    Result.OnClick := Changed;
    ACard.Add(Result, AFlags);
  end;

  function Radio(ACard: TToolCard): TsRadioButton;
  begin
    Result := TsRadioButton.Create(Self);
    Result.Parent := ACard;
    Result.OnClick := Changed;
    ACard.Add(Result, [cfNewLine]);
  end;

begin
  FCards[0] := NewCard(0);
  FCards[1] := NewCard(1);
  FCards[2] := NewCard(2);

  FAdd := NewButton(FCards[0], AddClick);
  FCards[0].Add(FAdd);
  FAddDir := NewButton(FCards[0], AddDirClick);
  FCards[0].Add(FAddDir);
  FRemove := NewButton(FCards[0], RemoveClick);
  FCards[0].Add(FRemove);
  FClear := NewButton(FCards[0], ClearClick);
  FCards[0].Add(FClear);
  FReport := NewButton(FCards[0], ReportClick);
  FCards[0].Add(FReport);
  FSub := Check(FCards[0], []);
  LMask := NewLabel(FCards[0]);
  FCards[0].Add(LMask, [cfWithNext]);
  FMask := TEdit.Create(Self);
  FMask.Parent := FCards[0];
  BidiKeepLtr(FMask);
  FCards[0].Add(FMask, [], 130);
  LDrop := NewLabel(FCards[0], True);
  FCards[0].Add(LDrop, [cfWrap]);
  FList := TListView.Create(Self);
  FList.Parent := FCards[0];
  FList.ViewStyle := vsReport;
  FList.OwnerData := True;
  FList.ReadOnly := True;
  FList.RowSelect := True;
  FList.MultiSelect := True;
  FList.HideSelection := False;
  FList.GridLines := True;
  FList.DoubleBuffered := True;
  FList.ShowHint := True;
  FList.OnData := ListData;
  FList.OnCustomDrawItem := ListDraw;
  FList.OnInfoTip := ListTip;
  FList.OnKeyDown := ListKey;
  FList.Columns.Add;
  FList.Columns.Add.Alignment := taRightJustify;
  FList.Columns.Add;
  FList.Columns.Add;
  FList.Columns.Add;
  TControlHack(FList).OnResize := ListResize;
  FCards[0].Add(FList, [cfNewLine, cfFill, cfGrow], 160, 120);

  LSrc := NewLabel(FCards[1]);
  FCards[1].Add(LSrc);
  FSrcEnc := Combo(FCards[1], EncChange);
  LEnc := NewLabel(FCards[1]);
  FCards[1].Add(LEnc, [cfNewLine]);
  FNewEnc := Combo(FCards[1], EncChange);
  LEol := NewLabel(FCards[1]);
  FCards[1].Add(LEol, [cfNewLine]);
  FNewEol := Combo(FCards[1], Changed);
  LLoss := NewLabel(FCards[1]);
  FCards[1].Add(LLoss, [cfNewLine]);
  FLoss := Combo(FCards[1], Changed);

  FReplace := Radio(FCards[2]);
  FBackup := Check(FCards[2], [cfNewLine]);
  FOther := Radio(FCards[2]);
  FOutDir := TsDirectoryEdit.Create(Self);
  FOutDir.Parent := FCards[2];
  FOutDir.MaxLength := 0;
  FOutDir.BoundLabel.Active := False;
  FOutDir.OnChange := Changed;
  BidiKeepLtr(FOutDir);
  FCards[2].Add(FOutDir, [cfNewLine, cfFill], 160);
end;

function TConvertTab.GuideText: string;
begin
  Result := TrText('Conv.Guide');
end;

function TConvertTab.OkText: string;
begin
  Result := TrText('Confirm');
end;

procedure TConvertTab.FillEncodings;

  procedure Fill(ACombo: TComboBox; const AFirst, AWanted: string);
  var
    L: TStringList;
    I, K: Integer;
  begin
    L := TStringList.Create;
    try
      L.Add(AFirst);
      FillEncodingChoices(L, FIds);
      K := 0;
      if AWanted <> '' then
        for I := 0 to High(FIds) do
          if SameEncodingChoice(FIds[I], AWanted) then
          begin
            K := I + 1;
            Break;
          end;
      ACombo.Items.Assign(L);
      ACombo.ItemIndex := K;
    finally
      L.Free;
    end;
  end;

begin
  Fill(FSrcEnc, TrText('Conv.Auto'), FWantSrc);
  Fill(FNewEnc, TrText('Conv.Keep'), FWantEnc);
end;

procedure TConvertTab.ApplyTexts;
var
  I: Integer;
begin
  Caption := TrText('Conv.Title');
  inherited;
  FCards[0].Title := TrText('MergeFiles.Sec.Files');
  FCards[1].Title := TrText('Conv.Title');
  FCards[2].Title := TrText('ToolTab.WhereToSave');
  FAdd.Caption := TrText('Add files...');
  FAddDir.Caption := TrText('Add folder...');
  FRemove.Caption := TrText('Remove');
  FClear.Caption := TrText('Clear');
  FReport.Caption := TrText('Conv.SaveReport');
  FSub.Caption := TrText('Include subfolders');
  LMask.Caption := TrText('File mask').TrimRight([':', ' ']) + ':';
  LDrop.Caption := TrText('Conv.NoFiles');
  LSrc.Caption := TrText('Conv.SourceEnc');
  LEnc.Caption := TrText('Conv.NewEnc');
  LEol.Caption := TrText('Conv.NewEol');
  LLoss.Caption := TrText('Conv.OnLoss');
  FReplace.Caption := TrText('Conv.Replace');
  FBackup.Caption := TrText('Conv.Backup');
  FOther.Caption := TrText('Conv.OtherFolder');
  FillEncodings;
  I := FNewEol.ItemIndex;
  FNewEol.Items.Text := TrText('Conv.Keep') + #13#10 + LineEndingKindCaption(lekWindows) + #13#10 +
    LineEndingKindCaption(lekUnix) + #13#10 + LineEndingKindCaption(lekMac);
  FNewEol.ItemIndex := Max(0, I);
  I := FLoss.ItemIndex;
  FLoss.Items.Text := TrText('Conv.LossSkip') + #13#10 + TrText('Conv.LossGo');
  FLoss.ItemIndex := Max(0, I);
  FList.Columns[0].Caption := TrText('File name:').TrimRight([':', #$FF1A, ' ', #$00A0, #$202F]);
  FList.Columns[1].Caption := TrText('Size');
  FList.Columns[2].Caption := TrText('FileFormat.Enc.Title');
  FList.Columns[3].Caption := TrText('FileFormat.EOL.Title');
  FList.Columns[4].Caption := TrText('ScriptPreview.ColResult');
  ListResize(nil);
  FList.Invalidate;
end;

procedure TConvertTab.ListResize(Sender: TObject);
var
  W, I, K, Rest: Integer;
  B: TBitmap;

  function TextW(const S: string): Integer;
  begin
    Result := B.Canvas.TextWidth(S) + FfPx(18);
  end;

begin
  if (FList = nil) or (FList.Columns.Count < 5) or (FList.Width < 40) then Exit;
  B := TBitmap.Create;
  try
    B.Canvas.Font.Assign(TControlHack(FList).Font);
    Rest := FList.Width - GetSystemMetrics(SM_CXVSCROLL) - 6;
    for I := 1 to 3 do
    begin
      case I of
        1: W := TextW('9.999,99 MB');
        2: W := TextW('UTF-8 (no BOM)');
      else
        W := TextW('CRLF');
        for K := 0 to High(FItems) do
          if FItems[K].Eol = lekMixed then
          begin
            W := TextW(TrText('FileFormat.EOL.Mixed'));
            Break;
          end;
      end;
      W := Min(Max(W, TextW(FList.Columns[I].Caption)), FfPx(210));
      FList.Columns[I].Width := W;
      Dec(Rest, W);
    end;
    { O resto: nome e resultado. }
    Rest := Max(FfPx(200), Rest);
    FList.Columns[4].Width := Rest * 55 div 100;
    FList.Columns[0].Width := Rest - FList.Columns[4].Width;
  finally
    B.Free;
  end;
end;

procedure TConvertTab.EncChange(Sender: TObject);

  function IdOf(ACombo: TComboBox): string;
  begin
    Result := '';
    if (ACombo.ItemIndex > 0) and (ACombo.ItemIndex <= Length(FIds)) then
      Result := FIds[ACombo.ItemIndex - 1];
  end;

begin
  FWantSrc := IdOf(FSrcEnc);
  FWantEnc := IdOf(FNewEnc);
  Changed(Sender);
end;

function TConvertTab.Options: TConvertBatchOptions;
const
  KINDS: array[0..3] of TLineEndingKind = (lekUnknown, lekWindows, lekUnix, lekMac);
begin
  Result := Default(TConvertBatchOptions);
  Result.SrcEnc := FWantSrc;
  Result.DstEnc := FWantEnc;
  Result.Eol := KINDS[EnsureRange(FNewEol.ItemIndex, 0, 3)];
  if FOther.Checked then Result.OutDir := Trim(FOutDir.Text);
  Result.KeepBackup := FReplace.Checked and FBackup.Checked;
  Result.AllowLoss := FLoss.ItemIndex = 1;
end;

procedure TConvertTab.Choose(const AEnc: string; AEol: TLineEndingKind);
begin
  FWantEnc := AEnc;
  FillEncodings;
  case AEol of
    lekWindows: FNewEol.ItemIndex := 1;
    lekUnix: FNewEol.ItemIndex := 2;
    lekMac: FNewEol.ItemIndex := 3;
  else
    FNewEol.ItemIndex := 0;
  end;
  Changed(nil);
end;

function TConvertTab.Contains(const APath: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if APath = '' then Exit;
  for I := 0 to High(FItems) do
    if SameText(FItems[I].Path, ExpandFileName(APath)) then Exit(True);
end;

function TConvertTab.ReplacesOriginals: Boolean;
begin
  Result := FReplace.Checked;
end;

procedure TConvertTab.UpdateState;
begin
  FBackup.Enabled := FReplace.Checked;
  FOutDir.Enabled := FOther.Checked;
  FLoss.Enabled := FWantEnc <> '';
  LLoss.Enabled := FLoss.Enabled;
  FRemove.Enabled := FItems <> nil;
  FClear.Enabled := FItems <> nil;
  FReport.Enabled := FItems <> nil;
  LDrop.Visible := FItems = nil;
  BtnOk.Enabled := FItems <> nil;
  BtnPreview.Enabled := FItems <> nil;
  ListResize(nil);
end;

procedure TConvertTab.UpdateFacts;
var
  I: Integer;
  Total, Need, Free: Int64;
  O: TConvertBatchOptions;
  Note, Where: string;
  Tone: TToolTone;
begin
  { Trocar de idioma pode recriar a lista, que volta vazia. }
  if ListView_GetItemCount(FList.Handle) <> Length(FItems) then
  begin
    FList.Items.Count := 0;
    FList.Items.Count := Length(FItems);
  end;
  O := Options;
  Total := 0;
  for I := 0 to High(FItems) do Inc(Total, FItems[I].Size);
  Note := '';
  Tone := ttInfo;
  Free := -1;
  if FItems = nil then
    Note := TrText('Conv.NoFiles')
  else
  begin
    if FOther.Checked then Where := O.OutDir else Where := ExtractFilePath(FItems[0].Path);
    if Where <> '' then Free := FreeSpaceFor(IncludeTrailingPathDelimiter(Where));
    Need := ConvertBatchSpace(FItems, O);
    if (O.DstEnc = '') and (O.Eol = lekUnknown) then
      Note := TrText('Conv.NoChange')
    else if FOther.Checked and (O.OutDir = '') then
      Note := TrText('Conv.OtherFirst')
    else if (Free >= 0) and (Free < Need) then
    begin
      Note := Format(TrText('Not enough disk space: need %s, free %s.'),
        [FormatByteSize(Need), FormatByteSize(Free)]);
      Tone := ttError;
    end
    else if FReplace.Checked and not FBackup.Checked then
    begin
      Note := TrText('Conv.NoBackup');
      Tone := ttWarn;
    end;
  end;
  if FItems = nil then
    SetFacts([], Note)
  else
    SetFacts([
      TrText('Files:'), FormatNumber(Length(FItems)),
      TrText('Assistant.Offer.FileInfo.Size'), FormatByteSize(Total),
      TrText('ToolTab.FreeSpace'), IfThen(Free >= 0, FormatByteSize(Max(Int64(0), Free)), '')],
      Note, Tone);
end;

procedure TConvertTab.ResetOptions;
begin
  FWantSrc := '';
  FWantEnc := 'UTF-8 (no BOM)';
  FillEncodings;
  FNewEol.ItemIndex := 0;
  FLoss.ItemIndex := 0;
  FReplace.Checked := True;
  FBackup.Checked := True;
  FOutDir.Text := '';
  FSub.Checked := True;
  FMask.Text := '*.txt;*.csv;*.log';
end;

procedure TConvertTab.LoadPrefs(AIni: TCustomIniFile);
begin
  { A codificacao atual nao fica: valeria sem aviso para outros arquivos. }
  FWantEnc := AIni.ReadString('Convert', 'Encoding', FWantEnc);
  if SameText(FWantEnc, 'keep') then FWantEnc := '';
  FNewEol.Items.Text := '0'#13#10'1'#13#10'2'#13#10'3';
  FNewEol.ItemIndex := EnsureRange(AIni.ReadInteger('Convert', 'Eol', 0), 0, 3);
  FBackup.Checked := AIni.ReadBool('Convert', 'Backup', True);
  FSub.Checked := AIni.ReadBool('Convert', 'Subfolders', True);
  FMask.Text := AIni.ReadString('Convert', 'Mask', FMask.Text);
end;

procedure TConvertTab.SavePrefs(AIni: TCustomIniFile);
begin
  AIni.WriteString('Convert', 'Encoding', IfThen(FWantEnc = '', 'keep', FWantEnc));
  AIni.WriteInteger('Convert', 'Eol', FNewEol.ItemIndex);
  AIni.WriteBool('Convert', 'Backup', FBackup.Checked);
  AIni.WriteBool('Convert', 'Subfolders', FSub.Checked);
  AIni.WriteString('Convert', 'Mask', Trim(FMask.Text));
end;

procedure TConvertTab.RefreshPath(const APath: string);
var
  I: Integer;
begin
  for I := 0 to High(FItems) do
    if SameText(FItems[I].Path, APath) then
    begin
      if RefreshConvertItem(FItems[I]) then SyncList;
      Break;
    end;
end;

procedure TConvertTab.SyncList;
begin
  FList.Items.Count := Length(FItems);
  FList.Invalidate;
  Changed(nil);
end;

procedure TConvertTab.AddPaths(const APaths: TArray<string>);
var
  Known: TDictionary<string, Boolean>;
  Found: TConvertItems;
  I, Folders: Integer;
  Masks: string;
  Sub, Ready: Boolean;
  P: string;
  Cloud: TCloudItems;            { so' na nuvem, e onde cada um esta' em Found }
  CloudAt: TArray<Integer>;
  CloudPaths: TArray<string>;

  { Fora da tela quando ha' pasta ou muitos arquivos. }
  function Gather: TUiWork;
  begin
    Result := procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
      var
        Part, All: TConvertItems;
        J: Integer;
        Q: string;
        Item: TCloudItem;
        N: Integer;
      begin
        N := 0;
        All := nil;
        for Q in APaths do
          if DirectoryExists(Q) then
          begin
            Part := FindFilesToConvert(Q, Masks, Sub, ACancel);
            All := All + Part;
          end
          else
            All := All + [ConvertItemOf(Q)];
        for J := 0 to High(All) do
        begin
          if Assigned(ACancel) and ACancel() then
          begin
            { O que ja' foi lido fica. }
            SetLength(All, J);
            Break;
          end;
          { So' na nuvem: examinar ja' baixaria. Fica para depois da pergunta. }
          Item := CloudItemOf(All[J].Path);
          if Item.State <> csLocal then
          begin
            if N = Length(Cloud) then
            begin
              SetLength(Cloud, N * 2 + 16);
              SetLength(CloudAt, Length(Cloud));
            end;
            Cloud[N] := Item;
            CloudAt[N] := J;
            Inc(N);
          end
          else
            InspectConvertItem(All[J]);
          if Assigned(AProgress) then AProgress(J + 1, Length(All));
        end;
        SetLength(Cloud, N);
        SetLength(CloudAt, N);
        Found := All;
      end;
  end;

  { Examina os que vieram da nuvem e tira da lista os que ficaram la'. }
  function Arrived: TUiWork;
  begin
    Result := procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
      var
        Keep: TConvertItems;
        J, K, N: Integer;
        Here: Boolean;
      begin
        SetLength(Keep, Length(Found));
        N := 0;
        K := 0;
        for J := 0 to High(Found) do
        begin
          Here := True;
          if (K < Length(CloudAt)) and (CloudAt[K] = J) then
          begin
            Inc(K);
            Here := Ready and not (Assigned(ACancel) and ACancel()) and (CloudStateOf(Found[J].Path) = csLocal);
            if Here then InspectConvertItem(Found[J]);
          end;
          if Here then
          begin
            Keep[N] := Found[J];
            Inc(N);
          end;
          if Assigned(AProgress) then AProgress(J + 1, Length(Found));
        end;
        SetLength(Keep, N);
        Found := Keep;
      end;
  end;

begin
  if APaths = nil then Exit;
  Found := nil;
  Cloud := nil;
  CloudAt := nil;
  Ready := False;
  Masks := FMask.Text;
  Sub := FSub.Checked;
  Folders := 0;
  for P in APaths do
    if DirectoryExists(P) then Inc(Folders);
  if (Folders = 0) and (Length(APaths) <= 4) then
    Gather()(nil, nil)
  else
    RunConvertWork(Self, TrText('Agent.PreviewLoading'), Gather());
  if Cloud <> nil then
  begin
    if Folders = 0 then
    begin
      SetLength(CloudPaths, Length(Cloud));
      for I := 0 to High(Cloud) do CloudPaths[I] := Cloud[I].Path;
      Ready := CloudReady(CloudPaths);
    end
    else
      Ready := CloudOffer(Cloud, True);
    RunConvertWork(Self, TrText('Agent.PreviewLoading'), Arrived());
  end;

  Known := TDictionary<string, Boolean>.Create;
  try
    for I := 0 to High(FItems) do Known.AddOrSetValue(AnsiUpperCase(FItems[I].Path), True);
    for I := 0 to High(Found) do
      if Known.TryAdd(AnsiUpperCase(Found[I].Path), True) then FItems := FItems + [Found[I]];
  finally
    Known.Free;
  end;
  SyncList;
end;

procedure TConvertTab.DropPaths(const APaths: TArray<string>);
begin
  AddPaths(APaths);
end;

function TConvertTab.AcceptsFolders: Boolean;
begin
  Result := True;
end;

procedure TConvertTab.AddClick(Sender: TObject);
var
  D: TOpenDialog;
begin
  D := TOpenDialog.Create(Self);
  try
    D.Filter := TrText('All files (*.*)|*.*');
    D.Options := [ofAllowMultiSelect, ofFileMustExist, ofEnableSizing, ofHideReadOnly];
    if D.Execute then AddPaths(D.Files.ToStringArray);
  finally
    D.Free;
  end;
end;

procedure TConvertTab.AddDirClick(Sender: TObject);
var
  D: TFileOpenDialog;
begin
  D := TFileOpenDialog.Create(Self);
  try
    D.Options := [fdoPickFolders, fdoPathMustExist, fdoAllowMultiSelect];
    D.Title := TrText('Add folder...');
    if D.Execute then AddPaths(D.Files.ToStringArray);
  finally
    D.Free;
  end;
end;

procedure TConvertTab.RemoveClick(Sender: TObject);
var
  I, N: Integer;
begin
  N := 0;
  for I := 0 to High(FItems) do
    if ListView_GetItemState(FList.Handle, I, LVIS_SELECTED) = 0 then
    begin
      if N <> I then FItems[N] := FItems[I];
      Inc(N);
    end;
  SetLength(FItems, N);
  FList.ClearSelection;
  SyncList;
end;

procedure TConvertTab.ClearClick(Sender: TObject);
begin
  FItems := nil;
  FList.ClearSelection;
  SyncList;
end;

procedure TConvertTab.ListKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_DELETE) and (Shift = []) then RemoveClick(nil);
  if (Key = Ord('A')) and (Shift = [ssCtrl]) then FList.SelectAll;
end;

function ShownName(const AItem: TConvertItem): string;
begin
  Result := AItem.Rel;
  if Result = '' then Result := ExtractFileName(AItem.Path);
end;

function TConvertTab.ResultText(const AItem: TConvertItem): string;
begin
  case AItem.State of
    csDone:
      if AItem.Lost > 0 then
        Result := Format(TrText('Conv.St.Lossy'), [FormatNumber(AItem.Lost), FormatNumber(AItem.FirstLine)])
      else
        Result := TrText('Conv.St.Done');
    csSame: Result := TrText('Conv.St.Same');
    csLoss: Result := Format(TrText('Conv.St.Loss'), [FormatNumber(AItem.Lost), FormatNumber(AItem.FirstLine)]);
    csBinary: Result := TrText('Conv.St.Binary');
    csError: Result := TrText('Error').TrimRight([':', ' ']) + ': ' + AItem.Error;
    csCancelled: Result := TrText('Cancelled');
  else
    Result := '';
  end;
end;

procedure TConvertTab.ListData(Sender: TObject; Item: TListItem);
begin
  if (Item.Index < 0) or (Item.Index > High(FItems)) then Exit;
  Item.Caption := ShownName(FItems[Item.Index]);
  Item.SubItems.Add(FormatByteSize(FItems[Item.Index].Size));
  if FItems[Item.Index].State = csBinary then
  begin
    Item.SubItems.Add('');
    Item.SubItems.Add('');
  end
  else
  begin
    Item.SubItems.Add(EncodingDisplayCaption(FItems[Item.Index].Enc));
    if FItems[Item.Index].Eol = lekUnknown then
      Item.SubItems.Add('')
    else if FItems[Item.Index].Eol = lekMixed then
      Item.SubItems.Add(TrText('FileFormat.EOL.Mixed'))
    else
      Item.SubItems.Add(LineEndingKindShort(FItems[Item.Index].Eol));
  end;
  Item.SubItems.Add(ResultText(FItems[Item.Index]));
end;

procedure TConvertTab.ListDraw(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean);
begin
  if (Item.Index < 0) or (Item.Index > High(FItems)) then Exit;
  case FItems[Item.Index].State of
    csError: Sender.Canvas.Font.Color := $002020A0;
    csLoss: Sender.Canvas.Font.Color := $00004C80;
    csBinary, csSame, csCancelled: Sender.Canvas.Font.Color := $00808080;
    csDone: Sender.Canvas.Font.Color := $00206020;
  end;
end;

procedure TConvertTab.ListTip(Sender: TObject; Item: TListItem; var InfoTip: string);
begin
  if (Item = nil) or (Item.Index < 0) or (Item.Index > High(FItems)) then Exit;
  InfoTip := FItems[Item.Index].Path;
  if ResultText(FItems[Item.Index]) <> '' then
    InfoTip := InfoTip + #13#10 + ResultText(FItems[Item.Index]);
end;

procedure TConvertTab.ReportClick(Sender: TObject);
var
  D: TSaveDialog;
  B: TStringBuilder;
  W: TStreamWriter;
  Sep: string;
  I: Integer;

  function Cell(const S: string): string;
  begin
    Result := '"' + ReplaceStr(S, '"', '""') + '"' + Sep;
  end;

begin
  D := TSaveDialog.Create(Self);
  try
    D.Filter := 'CSV (*.csv)|*.csv';
    D.DefaultExt := 'csv';
    D.Options := [ofOverwritePrompt, ofPathMustExist, ofEnableSizing, ofHideReadOnly];
    if not D.Execute then Exit;
    Sep := FormatSettings.ListSeparator;
    B := TStringBuilder.Create;
    try
      for I := 0 to FList.Columns.Count - 1 do B.Append(Cell(FList.Columns[I].Caption));
      B.AppendLine(Cell(TrText('ExportDone.FileLabel').TrimRight([':', ' '])) + Cell('.bak'));
      for I := 0 to High(FItems) do
      begin
        B.Append(Cell(FItems[I].Path)).Append(Cell(IntToStr(FItems[I].Size)));
        B.Append(Cell(EncodingDisplayCaption(FItems[I].Enc)));
        B.Append(Cell(LineEndingKindShort(FItems[I].Eol))).Append(Cell(ResultText(FItems[I])));
        B.AppendLine(Cell(FItems[I].OutPath) + Cell(FItems[I].BackupPath));
      end;
      try
        W := TStreamWriter.Create(D.FileName, False, System.SysUtils.TEncoding.UTF8);
        try
          W.Write(B.ToString);
        finally
          W.Free;
        end;
      except
        on E: Exception do FastFileMsgError(UserErrorText(E, 'ConvertTab.Report'), Caption);
      end;
    finally
      B.Free;
    end;
  finally
    D.Free;
  end;
end;

function TConvertTab.Execute(const AInUse: string; const ASwap: TConvertSwap): Boolean;
var
  O: TConvertBatchOptions;
  Work: TConvertItems;
  I, Existing, Waiting: Integer;
  Free, Need: Int64;
  Count: array[TConvertState] of Integer;
  S: TConvertState;
  Ask, Out_: string;
  Kind: TFfMsgKind;
begin
  Result := False;
  O := Options;
  if FItems = nil then
  begin
    FastFileMsgInfo(TrText('Conv.NoFiles'), Caption);
    Exit;
  end;
  if (O.DstEnc = '') and (O.Eol = lekUnknown) then
  begin
    FastFileMsgInfo(TrText('Conv.NoChange'), Caption);
    Exit;
  end;
  if FOther.Checked and (O.OutDir = '') then
  begin
    FastFileMsgInfo(TrText('Conv.OtherFirst'), Caption);
    Exit;
  end;
  Existing := 0;
  Waiting := 0;
  for I := 0 to High(FItems) do
  begin
    if FItems[I].State = csBinary then Continue;
    Inc(Waiting);
    if O.OutDir = '' then Continue;
    Out_ := ConvertOutPath(FItems[I], O);
    if SameText(Out_, FItems[I].Path) then
    begin
      FastFileMsgWarn(TrText('Conv.OtherFirst') + #13#10 + Out_, Caption);
      Exit;
    end;
    if FileExists(Out_) then Inc(Existing);
  end;
  if O.OutDir <> '' then
    Free := FreeSpaceFor(IncludeTrailingPathDelimiter(O.OutDir))
  else
    Free := FreeSpaceFor(FItems[0].Path);
  Need := ConvertBatchSpace(FItems, O);
  if (Free >= 0) and (Free < Need) then
  begin
    FastFileMsgError(Format(TrText('Not enough disk space: need %s, free %s.'),
      [FormatByteSize(Need), FormatByteSize(Free)]), Caption);
    Exit;
  end;
  Ask := Format(TrText('Conv.Confirm'), [FormatNumber(Waiting)]);
  if Existing > 0 then
    Ask := Ask + #13#10 + Format(TrText('Conv.Existing'), [FormatNumber(Existing)]);
  if FReplace.Checked and not O.KeepBackup then Ask := Ask + #13#10 + TrText('Conv.NoBackup');
  if not FastFileMsgYesNo(Ask + #13#10#13#10 + TrText('Continue?'), Caption) then Exit;

  Work := Copy(FItems);
  RunConvertWork(Self, TrText('FileFormat.Converting'),
    procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
    begin
      RunConvertBatch(Work, O, AProgress, ACancel, AInUse, ASwap);
    end);
  FItems := Work;
  Result := True;
  RememberOptions;
  for S := Low(S) to High(S) do Count[S] := 0;
  for I := 0 to High(FItems) do Inc(Count[FItems[I].State]);
  SyncList;
  Kind := fmkSuccess;
  if Count[csError] > 0 then Kind := fmkError
  else if Count[csLoss] + Count[csCancelled] > 0 then Kind := fmkWarning;
  FastFileMsgDlg(Format(TrText('Conv.Summary'), [FormatNumber(Count[csDone]),
    FormatNumber(Count[csSame]),
    FormatNumber(Count[csLoss] + Count[csBinary] + Count[csCancelled]),
    FormatNumber(Count[csError])]), Kind, [mbOK], Caption);
end;

function TConvertTab.PreviewWork: TToolPreviewWork;
const
  cMaxLines = 2000;
var
  List: TConvertItems;
  O: TConvertBatchOptions;
  I: Integer;
  NoLoss, More, Keep, Mixed: string;
begin
  { So' as linhas escolhidas na lista, quando ha' alguma. }
  List := nil;
  for I := 0 to High(FItems) do
    if ListView_GetItemState(FList.Handle, I, LVIS_SELECTED) <> 0 then List := List + [FItems[I]];
  if List = nil then List := Copy(FItems);
  O := Options;
  NoLoss := TrText('Conv.NoLoss');
  More := TrText('Conv.MoreLines');
  Keep := '=';
  Mixed := TrText('FileFormat.EOL.Mixed');
  Result := function(const AProgress: TPartProgress; const ACancel: TPartCancel): string
    var
      B: TStringBuilder;
      St: TConvertStats;
      Err, Src: string;
      K, J, Lines: Integer;
      Total, Before: Int64;
      Cancel: TConvertCancel;
      Show: TConvertProgress;
    begin
      Total := 0;
      for K := 0 to High(List) do Inc(Total, List[K].Size);
      Before := 0;
      Lines := 0;
      Cancel := function: Boolean
        begin
          Result := Assigned(ACancel) and ACancel();
        end;
      Show := procedure(const ADone, ATotal: Int64)
        begin
          if Assigned(AProgress) then AProgress(False, Before + ADone, Max(Int64(1), Total), 0);
        end;
      B := TStringBuilder.Create;
      try
        for K := 0 to High(List) do
        begin
          B.AppendLine(List[K].Path);
          RefreshConvertItem(List[K]);
          if List[K].State = csBinary then
          begin
            B.AppendLine('    ' + TrText('Conv.St.Binary')).AppendLine;
            Continue;
          end;
          Src := SourceEncodingOf(List[K], O);
          if not ConvertTextFile(List[K].Path, '', Src, O.DstEnc, O.Eol, St, Err, Show, Cancel) then
          begin
            if St.Cancelled then Exit(B.ToString);
            B.AppendLine('    ' + Err).AppendLine;
            Continue;
          end;
          Inc(Before, List[K].Size);
          B.Append('    ').Append(EncodingDisplayCaption(Src));
          if O.DstEnc <> '' then B.Append('  ->  ').Append(EncodingDisplayCaption(O.DstEnc));
          B.Append('        ');
          if St.LineEnding = lekMixed then B.Append(Mixed).Append(': ');
          if St.Crlf > 0 then B.Append('CRLF ').Append(FormatNumber(St.Crlf)).Append('  ');
          if St.Lf > 0 then B.Append('LF ').Append(FormatNumber(St.Lf)).Append('  ');
          if St.Cr > 0 then B.Append('CR ').Append(FormatNumber(St.Cr)).Append('  ');
          if O.Eol <> lekUnknown then B.Append('->  ').Append(LineEndingKindShort(O.Eol));
          B.AppendLine;
          if St.Lost + St.Bad = 0 then
            B.AppendLine('    ' + NoLoss)
          else
          begin
            for J := 0 to High(St.Issues) do
            begin
              B.Append(FormatNumber(St.Issues[J].Line).PadLeft(14)).Append('  ');
              B.Append(ReplaceStr(St.Issues[J].Chars, #0, ' ').PadRight(8)).Append('  ');
              B.AppendLine(ReplaceStr(ReplaceStr(St.Issues[J].Text, #0, ' '), #9, ' '));
              Inc(Lines);
              if Lines >= cMaxLines then Break;
            end;
            if (Length(St.Issues) >= cMaxConvertIssues) or (Lines >= cMaxLines) then
              B.AppendLine('    ' + More);
          end;
          B.AppendLine;
          if Lines >= cMaxLines then Break;
        end;
        Result := B.ToString;
      finally
        B.Free;
      end;
    end;
end;

end.
