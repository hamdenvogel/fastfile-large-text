unit uMacroRecipesDlg;

{
  Saved Python macros (uMacroRecipes): list, search, code, open, rename, describe, copy,
  export, import and delete, the values of the macro parameters (uMacroRun), and the
  "save as recipe" flow with its warnings. Never runs a macro: opening hands the code to
  the caller. Texts: Recipe.* in uI18n.
}

interface

uses
  Classes;

{ True when the user chose a usable recipe to put in the macro panel. }
{ ASourcePath: open file, only compared with what is exported. }
function ShowMacroRecipes(AOwner: TComponent; const ASourcePath: string;
  out AName, ADesc, ACode: string): Boolean;
{ Values of the marked constants of ACode. False: cancelled, or the macro has none (says how to
  mark one when AExplain). AName may be empty. }
function EditMacroParams(AOwner: TComponent; const AName: string; AExplain: Boolean;
  var ACode: string): Boolean;
{ Asks the name and the description, warns about personal data and paths, and about a repeated name.
  ASourcePath is only compared with the code. Returns the saved name in AName. }
function SaveMacroRecipeAs(const ACode, ASourcePath, ASuggestedName: string;
  var ADesc: string; out AName: string): Boolean;

implementation

uses
  Windows, SysUtils, Controls, Forms, StdCtrls, ExtCtrls, Dialogs,
  Menus, Graphics, Types, uI18n, uFastFileScale, uBidiLayout, uFastFileMsgDlg, uMacroRecipes, uMacroRun;

type
  TfrmMacroRecipes = class(TForm)
  private
    lblNote, lblDesc: TLabel;
    pnlLeft: TPanel;
    edtSearch: TEdit;
    lstRecipes: TListBox;
    spl: TSplitter;
    memCode: TMemo;
    pnlBottom: TPanel;
    btnOpen, btnRename, btnDelete, btnMore, btnClose: TButton;
    pmMore: TPopupMenu;
    miDesc, miDuplicate, miExport, miExportAll, miImport: TMenuItem;
    FList: TArray<TMacroRecipeInfo>;
    { Row of the list box -> position in FList. }
    FRows: TArray<Integer>;
    FName, FDesc, FCode, FSourcePath: string;
    procedure BuildUi;
    procedure ReloadList(const ASelectId: string);
    procedure FillRows(const ASelectId: string);
    function ConfirmExport(const AText: string): Boolean;
    procedure ShowSelected;
    procedure ShowText(const AText: string; ACode: Boolean);
    function Selected(out AInfo: TMacroRecipeInfo): Boolean;
    procedure ListClick(Sender: TObject);
    procedure OpenClick(Sender: TObject);
    procedure RenameClick(Sender: TObject);
    procedure DeleteClick(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure MoreClick(Sender: TObject);
    procedure DescClick(Sender: TObject);
    procedure DuplicateClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure ExportAllClick(Sender: TObject);
    procedure ImportClick(Sender: TObject);
  public
    constructor CreateRecipes(AOwner: TComponent);
  end;

function ResultText(AResult: TMacroRecipeResult; const AName, AErr: string): string;
begin
  case AResult of
    mrrBadName: Result := Format(TrText('Recipe.BadName'), [MACRO_RECIPE_MAX_NAME]);
    mrrDuplicate: Result := Format(TrText('Recipe.NameInUse'), [AName]);
    mrrNoCode, mrrCodeTooLong: Result := Format(TrText('Recipe.NoCode'), [MACRO_RECIPE_MAX_CODE]);
    mrrDamaged: Result := TrText('Recipe.Damaged');
    mrrNewer: Result := TrText('Recipe.Newer');
    mrrNotFound, mrrUnreadable: Result := TrText('Recipe.Unreadable');
    mrrNoAccess: Result := Format(TrText('Recipe.NoAccess'), [MacroRecipeDir, Trim(AErr)]);
  else
    Result := '';
  end;
end;

procedure ShowResult(AResult: TMacroRecipeResult; const AName, AErr: string);
begin
  MessageBoxTrInfo(ResultText(AResult, AName, AErr), TrText('Recipe.Title'));
end;

function RecipeCaption(const AInfo: TMacroRecipeInfo): string;
begin
  if AInfo.State = mrsOk then
    Exit(AInfo.Name + '  (' + Copy(AInfo.Created, 1, 10) + ')');
  Result := AInfo.Name;
  if Result = '' then
    Result := AInfo.Id;
  Result := '(!) ' + Result;
end;

{ Text to show in a warning for AText; empty when there is nothing to say. }
function WarningText(AWarn: TMacroRecipeWarnings): string;
begin
  Result := '';
  if mrwPersonalData in AWarn then
    Result := TrText('Recipe.WarnPersonal') + #13#10#13#10;
  if mrwFilePath in AWarn then
    Result := Result + TrText('Recipe.WarnPath') + #13#10#13#10;
end;

constructor TfrmMacroRecipes.CreateRecipes(AOwner: TComponent);
begin
  inherited CreateNew(AOwner);
  BuildUi;
  ReloadList('');
end;

procedure TfrmMacroRecipes.BuildUi;

  function AddItem(const ACaption: string; AClick: TNotifyEvent): TMenuItem;
  begin
    Result := TMenuItem.Create(Self);
    Result.Caption := ACaption;
    Result.OnClick := AClick;
    pmMore.Items.Add(Result);
  end;

  function AddButton(const ACaption: string; ALeft, AWidth: Integer; AClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := pnlBottom;
    Result.SetBounds(ALeft, 8, AWidth, 28);
    Result.Caption := ACaption;
    Result.OnClick := AClick;
  end;

begin
  Caption := TrText('Recipe.Title');
  BorderStyle := bsSizeable;
  Position := poOwnerFormCenter;
  Width := 860;
  Height := 520;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  FfPrepareDialog(Self, 860, 520);

  pnlBottom := TPanel.Create(Self);
  pnlBottom.Parent := Self;
  pnlBottom.Align := alBottom;
  pnlBottom.Height := 44;
  pnlBottom.BevelOuter := bvNone;
  btnOpen := AddButton(TrText('Recipe.Open'), 8, 190, OpenClick);
  btnRename := AddButton(TrText('Recipe.Rename'), 206, 150, RenameClick);
  btnDelete := AddButton(TrText('Recipe.Delete'), 364, 160, DeleteClick);
  btnMore := AddButton(TrText('Recipe.More') + ' '#$25BE, 532, 130, MoreClick);
  btnClose := AddButton(TrText('Close'), pnlBottom.ClientWidth - 138, 130, nil);
  btnClose.Anchors := [akTop, akRight];
  btnClose.Cancel := True;
  btnClose.ModalResult := mrCancel;

  pmMore := TPopupMenu.Create(Self);
  miDesc := AddItem(TrText('Recipe.EditDesc'), DescClick);
  miDuplicate := AddItem(TrText('Recipe.Duplicate'), DuplicateClick);
  AddItem('-', nil);
  miExport := AddItem(TrText('Recipe.Export'), ExportClick);
  miExportAll := AddItem(TrText('Recipe.ExportAll'), ExportAllClick);
  miImport := AddItem(TrText('Recipe.Import'), ImportClick);

  lblNote := TLabel.Create(Self);
  lblNote.Parent := Self;
  lblNote.Align := alTop;
  lblNote.AlignWithMargins := True;
  lblNote.WordWrap := True;
  lblNote.ShowAccelChar := False;
  lblNote.Caption := Format(TrText('Recipe.Note'), [MacroRecipeDir]);

  pnlLeft := TPanel.Create(Self);
  pnlLeft.Parent := Self;
  pnlLeft.Align := alLeft;
  pnlLeft.Width := 300;
  pnlLeft.BevelOuter := bvNone;

  edtSearch := TEdit.Create(Self);
  edtSearch.Parent := pnlLeft;
  edtSearch.Align := alTop;
  edtSearch.TextHint := TrText('Recipe.Search');
  edtSearch.OnChange := SearchChange;

  lstRecipes := TListBox.Create(Self);
  lstRecipes.Parent := pnlLeft;
  lstRecipes.Align := alClient;
  lstRecipes.OnClick := ListClick;
  lstRecipes.OnDblClick := OpenClick;

  spl := TSplitter.Create(Self);
  spl.Parent := Self;
  spl.Left := pnlLeft.Left + pnlLeft.Width + 1;
  spl.Align := alLeft;
  spl.Width := 6;

  lblDesc := TLabel.Create(Self);
  lblDesc.Parent := Self;
  lblDesc.Top := lblNote.Top + lblNote.Height + 1;
  lblDesc.Align := alTop;
  lblDesc.AlignWithMargins := True;
  lblDesc.WordWrap := True;
  lblDesc.ShowAccelChar := False;
  lblDesc.Font.Style := [fsBold];
  lblDesc.Visible := False;

  memCode := TMemo.Create(Self);
  memCode.Parent := Self;
  memCode.Align := alClient;
  memCode.ReadOnly := True;
  memCode.ScrollBars := ssBoth;
  memCode.WordWrap := False;
  memCode.Font.Name := 'Consolas';
  memCode.Font.Size := 9;
end;

procedure TfrmMacroRecipes.ReloadList(const ASelectId: string);
var
  Err: string;
  Res: TMacroRecipeResult;
begin
  Res := MacroRecipeList(FList, Err);
  FillRows(ASelectId);
  if Res <> mrrOk then
    ShowText(ResultText(Res, '', Err), False);
end;

{ Rows whose name or description has every word typed in the search. }
procedure TfrmMacroRecipes.FillRows(const ASelectId: string);
var
  I: Integer;
  W, Hay: string;
  Fits: Boolean;
begin
  FRows := nil;
  lstRecipes.Items.BeginUpdate;
  try
    lstRecipes.Items.Clear;
    for I := 0 to High(FList) do
    begin
      Hay := AnsiLowerCase(RecipeCaption(FList[I]) + ' ' + FList[I].Desc);
      Fits := True;
      for W in AnsiLowerCase(edtSearch.Text).Split([' ']) do
        Fits := Fits and ((W = '') or (Pos(W, Hay) > 0));
      if not Fits then Continue;
      FRows := FRows + [I];
      lstRecipes.Items.Add(RecipeCaption(FList[I]));
    end;
  finally
    lstRecipes.Items.EndUpdate;
  end;
  for I := 0 to High(FRows) do
    if (I = 0) or SameText(FList[FRows[I]].Id, ASelectId) then
      lstRecipes.ItemIndex := I;
  ShowSelected;
end;

procedure TfrmMacroRecipes.SearchChange(Sender: TObject);
var
  Info: TMacroRecipeInfo;
begin
  if not Selected(Info) then
    Info.Id := '';
  FillRows(Info.Id);
end;

function TfrmMacroRecipes.Selected(out AInfo: TMacroRecipeInfo): Boolean;
begin
  Result := (lstRecipes.ItemIndex >= 0) and (lstRecipes.ItemIndex <= High(FRows));
  if Result then
    AInfo := FList[FRows[lstRecipes.ItemIndex]];
end;

{ Code scrolls sideways; a message wraps, which a horizontal bar would prevent. }
procedure TfrmMacroRecipes.ShowText(const AText: string; ACode: Boolean);
begin
  memCode.WordWrap := not ACode;
  if ACode then
    memCode.ScrollBars := ssBoth
  else
    memCode.ScrollBars := ssVertical;
  memCode.Text := AText;
end;

procedure TfrmMacroRecipes.ShowSelected;
var
  Info: TMacroRecipeInfo;
  Name, Desc, Code, Shown: string;
  Res: TMacroRecipeResult;
begin
  Res := mrrNotFound;
  Desc := '';
  if not Selected(Info) then
  begin
    if Length(FList) > 0 then
      Shown := TrText('Recipe.NoMatch')
    else
    Shown := Format(TrText('Recipe.Empty'),
      [StringReplace(TrText('Recipe.SaveButton'), '...', '', [])]);
  end
  else
  begin
    Res := MacroRecipeLoad(Info.Id, Name, Desc, Code);
    if Res = mrrOk then
      Shown := Code
    else
      Shown := ResultText(Res, '', '');
  end;
  ShowText(Shown, Res = mrrOk);
  btnOpen.Enabled := Res = mrrOk;
  btnRename.Enabled := Res = mrrOk;
  btnDelete.Enabled := lstRecipes.ItemIndex >= 0;
  lblDesc.Caption := Desc;
  lblDesc.Visible := Desc <> '';
  miDesc.Enabled := Res = mrrOk;
  miDuplicate.Enabled := Res = mrrOk;
  miExport.Enabled := Res = mrrOk;
  miExportAll.Enabled := Length(FList) > 0;
end;

procedure TfrmMacroRecipes.ListClick(Sender: TObject);
begin
  ShowSelected;
end;

procedure TfrmMacroRecipes.OpenClick(Sender: TObject);
var
  Info: TMacroRecipeInfo;
  Res: TMacroRecipeResult;
begin
  if not Selected(Info) then Exit;
  { Read again: the file may have changed since it was shown. }
  Res := MacroRecipeLoad(Info.Id, FName, FDesc, FCode);
  if Res = mrrOk then
    ModalResult := mrOk
  else
  begin
    ShowResult(Res, Info.Name, '');
    ReloadList(Info.Id);
  end;
end;

procedure TfrmMacroRecipes.RenameClick(Sender: TObject);
var
  Info: TMacroRecipeInfo;
  Name, Err: string;
  Res: TMacroRecipeResult;
begin
  if not Selected(Info) then Exit;
  Name := Info.Name;
  repeat
    if not InputQuery(TrText('Recipe.Title'), TrText('Recipe.NamePrompt'), Name) then Exit;
    Name := Trim(Name);
    Res := MacroRecipeRename(Info.Id, Name, Err);
    if Res <> mrrOk then
      ShowResult(Res, Name, Err);
  until not (Res in [mrrBadName, mrrDuplicate]);
  ReloadList(Info.Id);
end;

procedure TfrmMacroRecipes.DeleteClick(Sender: TObject);
var
  Info: TMacroRecipeInfo;
  Name, Err: string;
  Res: TMacroRecipeResult;
begin
  if not Selected(Info) then Exit;
  Name := Info.Name;
  if Name = '' then
    Name := Info.Id;
  if not MessageBoxTrYesNo(Format(TrText('Recipe.DeleteConfirm'), [Name]), TrText('Recipe.Title')) then
    Exit;
  Res := MacroRecipeDelete(Info.Id, Err);
  if not (Res in [mrrOk, mrrNotFound]) then
    ShowResult(Res, Name, Err);
  ReloadList('');
end;

procedure TfrmMacroRecipes.MoreClick(Sender: TObject);
var
  P: TPoint;
begin
  P := btnMore.ClientToScreen(Point(0, btnMore.Height));
  pmMore.Popup(P.X, P.Y);
end;

procedure TfrmMacroRecipes.DescClick(Sender: TObject);
var
  Info: TMacroRecipeInfo;
  Desc, Err: string;
  Res: TMacroRecipeResult;
begin
  if not Selected(Info) then Exit;
  Desc := Info.Desc;
  if not InputQuery(TrText('Recipe.Title'), TrText('Recipe.DescPrompt'), Desc) then Exit;
  Res := MacroRecipeSetDesc(Info.Id, Desc, Err);
  if Res <> mrrOk then
    ShowResult(Res, Info.Name, Err);
  ReloadList(Info.Id);
end;

procedure TfrmMacroRecipes.DuplicateClick(Sender: TObject);
var
  Info: TMacroRecipeInfo;
  Id, Err: string;
  Res: TMacroRecipeResult;
begin
  if not Selected(Info) then Exit;
  Res := MacroRecipeDuplicate(Info.Id, Id, Err);
  if Res <> mrrOk then
    ShowResult(Res, Info.Name, Err);
  ReloadList(Id);
end;

{ Leaving the recipe folder: the person may not remember what is written in the code. }
function TfrmMacroRecipes.ConfirmExport(const AText: string): Boolean;
var
  Msg: string;
begin
  Msg := WarningText(MacroRecipeCheckText(AText, FSourcePath));
  Result := (Msg = '') or MessageBoxTrYesNo(Msg + TrText('Recipe.WarnAsk'), TrText('Recipe.Title'));
end;

procedure TfrmMacroRecipes.ExportClick(Sender: TObject);
var
  Info: TMacroRecipeInfo;
  D: TSaveDialog;
  Name, Desc, Code, Err: string;
  Res: TMacroRecipeResult;
begin
  if not Selected(Info) then Exit;
  Res := MacroRecipeLoad(Info.Id, Name, Desc, Code);
  if Res = mrrOk then
  begin
    if not ConfirmExport(Name + #10 + Desc + #10 + Code) then Exit;
    D := TSaveDialog.Create(Self);
    try
      D.Filter := TrText('Recipe.FileFilter') + '|*' + MACRO_RECIPE_EXT;
      D.DefaultExt := Copy(MACRO_RECIPE_EXT, 2, MaxInt);
      D.FileName := MacroRecipeFileName(Name) + MACRO_RECIPE_EXT;
      D.Options := D.Options + [ofOverwritePrompt, ofPathMustExist, ofNoReadOnlyReturn];
      if not D.Execute(Handle) then Exit;
      Res := MacroRecipeExport(Info.Id, D.FileName, Err);
      if Res = mrrOk then
      begin
        MessageBoxTrInfo(Format(TrText('Recipe.Exported'), [1, D.FileName]), TrText('Recipe.Title'));
        Exit;
      end;
    finally
      D.Free;
    end;
  end;
  ShowResult(Res, Info.Name, Err);
end;

procedure TfrmMacroRecipes.ExportAllClick(Sender: TObject);
var
  D: TFileOpenDialog;
  Info: TMacroRecipeInfo;
  Name, Desc, Code, All, Dir, Base, Dest, Err: string;
  Res: TMacroRecipeResult;
  N, K: Integer;
begin
  All := '';
  for Info in FList do
    if MacroRecipeLoad(Info.Id, Name, Desc, Code) = mrrOk then
      All := All + Name + #10 + Desc + #10 + Code + #10;
  if (All = '') or not ConfirmExport(All) then Exit;
  D := TFileOpenDialog.Create(Self);
  try
    D.Options := D.Options + [fdoPickFolders, fdoPathMustExist, fdoForceFileSystem];
    if not D.Execute(Handle) then Exit;
    Dir := IncludeTrailingPathDelimiter(D.FileName);
  finally
    D.Free;
  end;
  N := 0;
  for Info in FList do
  begin
    if Info.State <> mrsOk then Continue;
    Base := Dir + MacroRecipeFileName(Info.Name);
    Dest := Base + MACRO_RECIPE_EXT;
    K := 1;
    { Never over a file that is already there. }
    while FileExists(Dest) do
    begin
      Inc(K);
      Dest := Base + ' (' + IntToStr(K) + ')' + MACRO_RECIPE_EXT;
    end;
    Res := MacroRecipeExport(Info.Id, Dest, Err);
    if Res = mrrOk then
      Inc(N)
    else if Res = mrrNoAccess then
    begin
      MessageBoxTrInfo(Format(TrText('Recipe.NoAccess'), [Dir, Trim(Err)]), TrText('Recipe.Title'));
      Break;
    end;
  end;
  if N > 0 then
    MessageBoxTrInfo(Format(TrText('Recipe.Exported'), [N, Dir]), TrText('Recipe.Title'));
end;

procedure TfrmMacroRecipes.ImportClick(Sender: TObject);
var
  D: TOpenDialog;
  F, Id, Last, Err: string;
  Added, Known, Refused: Integer;
  Res: TMacroRecipeResult;
begin
  Added := 0;
  Known := 0;
  Refused := 0;
  Last := '';
  D := TOpenDialog.Create(Self);
  try
    D.Filter := TrText('Recipe.FileFilter') + '|*' + MACRO_RECIPE_EXT;
    D.Options := D.Options + [ofAllowMultiSelect, ofFileMustExist];
    if not D.Execute(Handle) then Exit;
    for F in D.Files do
    begin
      Res := MacroRecipeImport(F, Id, Err);
      case Res of
        mrrOk: Inc(Added);
        mrrDuplicate: Inc(Known);
        mrrNoAccess:
          begin
            ShowResult(Res, '', Err);
            Break;
          end;
      else
        Inc(Refused);
      end;
      if Id <> '' then
        Last := Id;
    end;
  finally
    D.Free;
  end;
  edtSearch.Text := '';
  ReloadList(Last);
  if Added + Known + Refused > 0 then
    MessageBoxTrInfo(Format(TrText('Recipe.Imported'), [Added, Known, Refused]), TrText('Recipe.Title'));
end;

function ShowMacroRecipes(AOwner: TComponent; const ASourcePath: string;
  out AName, ADesc, ACode: string): Boolean;
var
  F: TfrmMacroRecipes;
begin
  AName := '';
  ADesc := '';
  ACode := '';
  F := TfrmMacroRecipes.CreateRecipes(AOwner);
  try
    F.FSourcePath := ASourcePath;
    BidiKeepLtr(F.memCode);
    BidiApplyForm(F);
    Result := F.ShowModal = mrOk;
    if Result then
    begin
      AName := F.FName;
      ADesc := F.FDesc;
      ACode := F.FCode;
    end;
  finally
    F.Free;
  end;
end;

type
  TfrmMacroParams = class(TForm)
  private
    lblIntro: TLabel;
    sbx: TScrollBox;
    pnlBottom: TPanel;
    btnOk, btnCancel: TButton;
    FParams: TArray<TMacroParam>;
    FInputs: TArray<TWinControl>;
    procedure BuildUi(const AName: string);
    procedure OkClick(Sender: TObject);
  public
    constructor CreateParams2(AOwner: TComponent; const AName: string;
      const AParams: TArray<TMacroParam>);
  end;

function ShowBreaks(const AParam: TMacroParam): string;
begin
  Result := StringReplace(StringReplace(AParam.Value, #9, '\t', [rfReplaceAll]),
    #10, '\n', [rfReplaceAll]);
end;

constructor TfrmMacroParams.CreateParams2(AOwner: TComponent; const AName: string;
  const AParams: TArray<TMacroParam>);
begin
  inherited CreateNew(AOwner);
  FParams := AParams;
  BuildUi(AName);
end;

procedure TfrmMacroParams.BuildUi(const AName: string);
var
  I, Y, W: Integer;
  L: TLabel;
  E: TEdit;
  C: TCheckBox;
begin
  Caption := TrText('Param.Title');
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu];
  Position := poOwnerFormCenter;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  Width := 520;
  Height := 170 + 54 * Length(FParams);
  if Height > 560 then
    Height := 560;

  pnlBottom := TPanel.Create(Self);
  pnlBottom.Parent := Self;
  pnlBottom.Align := alBottom;
  pnlBottom.Height := 44;
  pnlBottom.BevelOuter := bvNone;
  btnCancel := TButton.Create(Self);
  btnCancel.Parent := pnlBottom;
  btnCancel.SetBounds(pnlBottom.ClientWidth - 128, 8, 120, 28);
  btnCancel.Anchors := [akTop, akRight];
  btnCancel.Caption := TrText('Cancel');
  btnCancel.Cancel := True;
  btnCancel.ModalResult := mrCancel;
  btnOk := TButton.Create(Self);
  btnOk.Parent := pnlBottom;
  btnOk.SetBounds(btnCancel.Left - 128, 8, 120, 28);
  btnOk.Anchors := [akTop, akRight];
  btnOk.Caption := TrText('OK');
  btnOk.Default := True;
  btnOk.OnClick := OkClick;

  lblIntro := TLabel.Create(Self);
  lblIntro.Parent := Self;
  lblIntro.Align := alTop;
  lblIntro.AlignWithMargins := True;
  lblIntro.WordWrap := True;
  lblIntro.ShowAccelChar := False;
  lblIntro.Caption := TrText('Param.Intro');
  if AName <> '' then
    lblIntro.Caption := AName + #13#10 + lblIntro.Caption;

  sbx := TScrollBox.Create(Self);
  sbx.Parent := Self;
  sbx.Align := alClient;
  sbx.BorderStyle := bsNone;
  sbx.VertScrollBar.Tracking := True;
  Y := 4;
  W := sbx.ClientWidth - 32;
  SetLength(FInputs, Length(FParams));
  for I := 0 to High(FParams) do
    if FParams[I].Kind = mpkBoolean then
    begin
      C := TCheckBox.Create(Self);
      C.Parent := sbx;
      C.SetBounds(12, Y + 16, W, 22);
      C.Anchors := [akLeft, akTop, akRight];
      C.Caption := StringReplace(FParams[I].Caption, '&', '&&', [rfReplaceAll]);
      C.Checked := FParams[I].Value = 'True';
      FInputs[I] := C;
      Inc(Y, 50);
    end
    else
    begin
      L := TLabel.Create(Self);
      L.Parent := sbx;
      L.AutoSize := False;
      L.EllipsisPosition := epEndEllipsis;
      L.ShowAccelChar := False;
      L.SetBounds(12, Y, W, 17);
      L.Anchors := [akLeft, akTop, akRight];
      L.Caption := FParams[I].Caption;
      E := TEdit.Create(Self);
      E.Parent := sbx;
      E.SetBounds(12, Y + 19, W, 23);
      E.Anchors := [akLeft, akTop, akRight];
      { An edit holds one line: tab and line break are shown as \t and \n. }
      E.Text := ShowBreaks(FParams[I]);
      FInputs[I] := E;
      Inc(Y, 50);
    end;
  FfPrepareDialog(Self, 520, Height);
  if Length(FInputs) > 0 then
    ActiveControl := FInputs[0];
end;

procedure TfrmMacroParams.OkClick(Sender: TObject);
var
  I: Integer;
  V: string;
begin
  for I := 0 to High(FParams) do
  begin
    if FInputs[I] is TCheckBox then
      V := BoolToStr(TCheckBox(FInputs[I]).Checked, True)
    else
    begin
      V := TEdit(FInputs[I]).Text;
      { Not touched: keeps the exact value, whatever it has. }
      if V = ShowBreaks(FParams[I]) then Continue;
      if FParams[I].Kind = mpkText then
        V := StringReplace(StringReplace(V, '\t', #9, [rfReplaceAll]), '\n', #10, [rfReplaceAll]);
      if not MacroParamValue(FParams[I].Kind, V, V) then
      begin
        MessageBoxTrInfo(Format(TrText('Param.BadNumber'), [FParams[I].Caption]), TrText('Param.Title'));
        ActiveControl := FInputs[I];
        Exit;
      end;
    end;
    FParams[I].Value := V;
  end;
  ModalResult := mrOk;
end;

function EditMacroParams(AOwner: TComponent; const AName: string; AExplain: Boolean;
  var ACode: string): Boolean;
var
  F: TfrmMacroParams;
  P: TArray<TMacroParam>;
begin
  Result := False;
  P := MacroParams(ACode);
  if P = nil then
  begin
    if AExplain then
      MessageBoxTrInfo(TrText('Param.Help') + #13#10#13#10'COLUMN = 2  # @param ' +
        TrText('Param.Example'), TrText('Param.Title'));
    Exit;
  end;
  F := TfrmMacroParams.CreateParams2(AOwner, AName, P);
  try
    BidiApplyForm(F);
    Result := F.ShowModal = mrOk;
    if Result then
      ACode := MacroSetParams(ACode, F.FParams);
  finally
    F.Free;
  end;
end;

function SaveMacroRecipeAs(const ACode, ASourcePath, ASuggestedName: string;
  var ADesc: string; out AName: string): Boolean;
var
  Name, Err, Msg: string;
  Values: array of string;
  Res: TMacroRecipeResult;
  Warn, Accepted: TMacroRecipeWarnings;
begin
  Result := False;
  AName := '';
  { Before asking a name for something that cannot be saved. }
  if (Trim(ACode) = '') or (Pos('def transform', ACode) = 0) then
  begin
    ShowResult(mrrNoCode, '', '');
    Exit;
  end;
  Name := MacroRecipeSuggestName(ASuggestedName);
  Accepted := [];
  repeat
    Values := [Name, ADesc];
    if not InputQuery(TrText('Recipe.Title'),
      [TrText('Recipe.NamePrompt'), TrText('Recipe.DescPrompt')], Values) then Exit;
    Name := Trim(Values[0]);
    ADesc := MacroRecipeCleanDesc(Values[1]);
    Warn := MacroRecipeCheckText(Name + #10 + ADesc + #10 + ACode, ASourcePath);
    { Another name for the same code: do not ask again. }
    if Warn - Accepted <> [] then
    begin
      Msg := WarningText(Warn);
      if not MessageBoxTrYesNo(Msg + TrText('Recipe.WarnAsk'), TrText('Recipe.Title')) then Exit;
      Accepted := Warn;
    end;
    Res := MacroRecipeSave(Name, ADesc, ACode, False, Err);
    if Res = mrrDuplicate then
    begin
      if not MessageBoxTrYesNo(Format(TrText('Recipe.ReplaceConfirm'), [Name]),
        TrText('Recipe.Title')) then
        Continue;
      Res := MacroRecipeSave(Name, ADesc, ACode, True, Err);
    end;
    { The name belongs to a recipe that cannot be replaced here. }
    if Res = mrrNewer then
      Res := mrrDuplicate;
    if Res <> mrrOk then
      ShowResult(Res, Name, Err);
  until not (Res in [mrrBadName, mrrDuplicate]);
  Result := Res = mrrOk;
  if Result then
    AName := Name;
end;

end.
