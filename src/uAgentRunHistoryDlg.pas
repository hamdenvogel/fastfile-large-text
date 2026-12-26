unit uAgentRunHistoryDlg;

{
  History of AI agent and AI diagnosis runs: list, detail, restore prompt/sources,
  export and clear. Texts: Agent.History* in uI18n.
}

interface

uses
  Classes;

type
  TAgentRunRestoreEvent = procedure(const APrompt: string; ARoots: TStrings) of object;

procedure ShowAgentRunHistory(AOwner: TComponent; AOnRestore: TAgentRunRestoreEvent);

implementation

uses
  Windows, SysUtils, Graphics, Controls, Forms, StdCtrls, ExtCtrls, Dialogs, Clipbrd,
  Math, uI18n, uFastFileScale, uAgentRunHistory, uBidiLayout;

type
  TfrmAgentRunHistory = class(TForm)
  private
    lstRuns: TListBox;
    memDetail: TMemo;
    cmbFilter: TComboBox;
    btnRestore: TButton;
    btnExport: TButton;
    btnClear: TButton;
    btnClose: TButton;
    pnlBottom: TPanel;
    spl: TSplitter;
    FIds: TStringList;
    FOnRestore: TAgentRunRestoreEvent;
    procedure BuildUi;
    procedure ApplyLanguage;
    procedure ReloadList;
    procedure ShowSelected;
    procedure FilterChange(Sender: TObject);
    procedure ListClick(Sender: TObject);
    procedure RestoreClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure ClearClick(Sender: TObject);
    procedure CloseClick(Sender: TObject);
    function SelectedId: string;
    function KindCaption(AKind: TAgentRunKind): string;
    function StatusCaption(AStatus: TAgentRunStatus): string;
  public
    constructor CreateHistory(AOwner: TComponent; AOnRestore: TAgentRunRestoreEvent);
    destructor Destroy; override;
  end;

function ParseListed(const ALine: string; out AId: string;
  out AKind: TAgentRunKind; out AStatus: TAgentRunStatus;
  out AStarted: TDateTime; out AFiles: Integer; out APrompt: string): Boolean;
var
  P: TStringList;
begin
  Result := False;
  AId := '';
  AKind := arhAgent;
  AStatus := arsDone;
  AStarted := 0;
  AFiles := 0;
  APrompt := '';
  P := TStringList.Create;
  try
    P.StrictDelimiter := True;
    P.Delimiter := '|';
    P.DelimitedText := ALine;
    if P.Count < 6 then Exit;
    AId := P[0];
    if SameText(P[1], 'hub') then
      AKind := arhHub
    else
      AKind := arhAgent;
    if SameText(P[2], 'running') then
      AStatus := arsRunning
    else if SameText(P[2], 'stopped') then
      AStatus := arsStopped
    else if SameText(P[2], 'failed') then
      AStatus := arsFailed
    else if SameText(P[2], 'cancelled') then
      AStatus := arsCancelled
    else
      AStatus := arsDone;
    AStarted := 0;
    if Length(P[3]) >= 19 then
      AStarted := EncodeDate(StrToIntDef(Copy(P[3], 1, 4), 2000),
        StrToIntDef(Copy(P[3], 6, 2), 1), StrToIntDef(Copy(P[3], 9, 2), 1)) +
        EncodeTime(StrToIntDef(Copy(P[3], 12, 2), 0), StrToIntDef(Copy(P[3], 15, 2), 0),
        StrToIntDef(Copy(P[3], 18, 2), 0), 0);
    AFiles := StrToIntDef(P[5], 0);
    if P.Count > 6 then
      APrompt := P[6];
    Result := AId <> '';
  finally
    P.Free;
  end;
end;

constructor TfrmAgentRunHistory.CreateHistory(AOwner: TComponent;
  AOnRestore: TAgentRunRestoreEvent);
begin
  inherited CreateNew(AOwner);
  FOnRestore := AOnRestore;
  FIds := TStringList.Create;
  BuildUi;
  ApplyLanguage;
  ReloadList;
end;

destructor TfrmAgentRunHistory.Destroy;
begin
  FIds.Free;
  inherited;
end;

procedure TfrmAgentRunHistory.BuildUi;
begin
  BorderStyle := bsSizeable;
  Position := poOwnerFormCenter;
  Width := 860;
  Height := 560;
  Font.Name := 'Segoe UI';
  Font.Size := 9;
  FfPrepareDialog(Self, 860, 560);

  pnlBottom := TPanel.Create(Self);
  pnlBottom.Parent := Self;
  pnlBottom.Align := alBottom;
  pnlBottom.Height := 44;
  pnlBottom.BevelOuter := bvNone;

  btnRestore := TButton.Create(Self);
  btnRestore.Parent := pnlBottom;
  btnRestore.SetBounds(8, 8, 140, 28);
  btnRestore.OnClick := RestoreClick;

  btnExport := TButton.Create(Self);
  btnExport.Parent := pnlBottom;
  btnExport.SetBounds(156, 8, 120, 28);
  btnExport.OnClick := ExportClick;

  btnClear := TButton.Create(Self);
  btnClear.Parent := pnlBottom;
  btnClear.SetBounds(284, 8, 140, 28);
  btnClear.OnClick := ClearClick;

  btnClose := TButton.Create(Self);
  btnClose.Parent := pnlBottom;
  btnClose.SetBounds(720, 8, 120, 28);
  btnClose.Anchors := [akTop, akRight];
  btnClose.OnClick := CloseClick;
  btnClose.Cancel := True;

  cmbFilter := TComboBox.Create(Self);
  cmbFilter.Parent := Self;
  cmbFilter.Align := alTop;
  cmbFilter.Style := csDropDownList;
  cmbFilter.OnChange := FilterChange;

  lstRuns := TListBox.Create(Self);
  lstRuns.Parent := Self;
  lstRuns.Align := alLeft;
  lstRuns.Width := 320;
  lstRuns.OnClick := ListClick;
  lstRuns.OnDblClick := RestoreClick;

  spl := TSplitter.Create(Self);
  spl.Parent := Self;
  spl.Align := alLeft;
  spl.Width := 6;

  memDetail := TMemo.Create(Self);
  memDetail.Parent := Self;
  memDetail.Align := alClient;
  memDetail.ReadOnly := True;
  memDetail.ScrollBars := ssBoth;
  memDetail.Font.Name := 'Consolas';
  memDetail.Font.Size := 9;
end;

procedure TfrmAgentRunHistory.ApplyLanguage;
begin
  Caption := TrText('Agent.HistoryTitle');
  btnRestore.Caption := TrText('Agent.HistoryRestore');
  btnExport.Caption := TrText('Agent.HistoryExport');
  btnClear.Caption := TrText('Agent.HistoryClear');
  btnClose.Caption := TrText('Close');
  cmbFilter.Items.BeginUpdate;
  try
    cmbFilter.Items.Clear;
    cmbFilter.Items.Add(TrText('Agent.HistoryFilterAll'));
    cmbFilter.Items.Add(TrText('Agent.HistoryFilterAgent'));
    cmbFilter.Items.Add(TrText('Agent.HistoryFilterHub'));
    cmbFilter.ItemIndex := 0;
  finally
    cmbFilter.Items.EndUpdate;
  end;
end;

function TfrmAgentRunHistory.KindCaption(AKind: TAgentRunKind): string;
begin
  if AKind = arhHub then
    Result := TrText('Agent.HistoryKindHub')
  else
    Result := TrText('Agent.HistoryKindAgent');
end;

function TfrmAgentRunHistory.StatusCaption(AStatus: TAgentRunStatus): string;
begin
  case AStatus of
    arsRunning: Result := TrText('Agent.HistoryStatusRunning');
    arsStopped: Result := TrText('Agent.HistoryStatusStopped');
    arsFailed: Result := TrText('Agent.HistoryStatusFailed');
    arsCancelled: Result := TrText('Agent.HistoryStatusCancelled');
  else
    Result := TrText('Agent.HistoryStatusDone');
  end;
end;

procedure TfrmAgentRunHistory.ReloadList;
var
  Raw: TStringList;
  I, Filter: Integer;
  Id, Prompt, Line: string;
  Kind: TAgentRunKind;
  Status: TAgentRunStatus;
  Started: TDateTime;
  Files: Integer;
begin
  Filter := cmbFilter.ItemIndex;
  Raw := TStringList.Create;
  try
    AgentRunHistoryList(Raw);
    lstRuns.Items.BeginUpdate;
    try
      lstRuns.Items.Clear;
      FIds.Clear;
      for I := 0 to Raw.Count - 1 do
      begin
        if not ParseListed(Raw[I], Id, Kind, Status, Started, Files, Prompt) then
          Continue;
        if (Filter = 1) and (Kind <> arhAgent) then Continue;
        if (Filter = 2) and (Kind <> arhHub) then Continue;
        Line := FormatDateTime('yyyy-mm-dd hh:nn', Started) + '  ' +
          KindCaption(Kind) + '  ' + StatusCaption(Status);
        if Prompt <> '' then
          Line := Line + '  ' + Prompt;
        lstRuns.Items.Add(Line);
        FIds.Add(Id);
      end;
    finally
      lstRuns.Items.EndUpdate;
    end;
  finally
    Raw.Free;
  end;
  if lstRuns.Items.Count = 0 then
    memDetail.Text := TrText('Agent.HistoryEmpty')
  else
  begin
    lstRuns.ItemIndex := 0;
    ShowSelected;
  end;
  btnRestore.Enabled := lstRuns.Items.Count > 0;
  btnExport.Enabled := lstRuns.Items.Count > 0;
  btnClear.Enabled := AgentRunHistoryCount > 0;
end;

function TfrmAgentRunHistory.SelectedId: string;
begin
  Result := '';
  if (lstRuns.ItemIndex >= 0) and (lstRuns.ItemIndex < FIds.Count) then
    Result := FIds[lstRuns.ItemIndex];
end;

procedure TfrmAgentRunHistory.ShowSelected;
var
  Id: string;
begin
  Id := SelectedId;
  if Id = '' then
    memDetail.Text := TrText('Agent.HistoryEmpty')
  else
    memDetail.Text := AgentRunHistoryLoad(Id);
end;

procedure TfrmAgentRunHistory.FilterChange(Sender: TObject);
begin
  ReloadList;
end;

procedure TfrmAgentRunHistory.ListClick(Sender: TObject);
begin
  ShowSelected;
end;

procedure TfrmAgentRunHistory.RestoreClick(Sender: TObject);
var
  Id, Prompt: string;
  Roots: TStringList;
begin
  Id := SelectedId;
  if Id = '' then Exit;
  Prompt := AgentRunHistoryPrompt(Id);
  Roots := TStringList.Create;
  try
    AgentRunHistoryRoots(Id, Roots);
    if Assigned(FOnRestore) then
      FOnRestore(Prompt, Roots);
  finally
    Roots.Free;
  end;
  ModalResult := mrOk;
end;

procedure TfrmAgentRunHistory.ExportClick(Sender: TObject);
var
  Dlg: TSaveDialog;
  Id: string;
  SL: TStringList;
begin
  Id := SelectedId;
  if Id = '' then Exit;
  Dlg := TSaveDialog.Create(Self);
  try
    Dlg.Title := TrText('Agent.HistoryExport');
    Dlg.Filter := TrText('AICaps.ExportFilter');
    Dlg.DefaultExt := 'txt';
    Dlg.FileName := 'FastFile-AI-history-' + Id;
    Dlg.Options := Dlg.Options + [ofOverwritePrompt, ofPathMustExist];
    if not Dlg.Execute(Handle) then Exit;
    SL := TStringList.Create;
    try
      SL.Text := AgentRunHistoryLoad(Id);
      SL.SaveToFile(Dlg.FileName, TEncoding.UTF8);
    finally
      SL.Free;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TfrmAgentRunHistory.ClearClick(Sender: TObject);
begin
  if AgentRunHistoryCount = 0 then Exit;
  if not MessageBoxTrYesNo(TrText('Agent.HistoryClearConfirm'), TrText('Agent.HistoryTitle')) then
    Exit;
  AgentRunHistoryClear;
  ReloadList;
end;

procedure TfrmAgentRunHistory.CloseClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure ShowAgentRunHistory(AOwner: TComponent; AOnRestore: TAgentRunRestoreEvent);
var
  F: TfrmAgentRunHistory;
  BL: IInterface;
begin
  F := TfrmAgentRunHistory.CreateHistory(AOwner, AOnRestore);
  try
    BL := BidiLayoutScope([F]);
    F.ShowModal;
  finally
    F.Free;
  end;
end;

end.
