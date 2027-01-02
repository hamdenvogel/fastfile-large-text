unit uPrefsDialog;

{ Pilot preferences dialog: MRU sizes + line-hint delay/limits. Built in code (no DFM). }

interface

uses
  Classes, Controls, Forms, StdCtrls, ExtCtrls, SysUtils, Messages;

type
  TfrmUserPrefs = class(TForm)
  private
    FLblIntro: TLabel;
    FGrpMru: TGroupBox;
    FLblFilterMru: TLabel;
    FEdtFilterMru: TEdit;
    FLblFilterMruHint: TLabel;
    FLblAssistMru: TLabel;
    FEdtAssistMru: TEdit;
    FLblAssistMruHint: TLabel;
    FLblTabsMru: TLabel;
    FEdtTabsMru: TEdit;
    FLblTabsMruHint: TLabel;
    FGrpHints: TGroupBox;
    FLblHintDelay: TLabel;
    FEdtHintDelay: TEdit;
    FLblHintDelayHint: TLabel;
    FLblHintChars: TLabel;
    FEdtHintChars: TEdit;
    FLblHintCharsHint: TLabel;
    FLblHintLines: TLabel;
    FEdtHintLines: TEdit;
    FLblHintLinesHint: TLabel;
    FGrpHistory: TGroupBox;
    FLblHistExcerpt: TLabel;
    FEdtHistExcerpt: TEdit;
    FLblHistExcerptHint: TLabel;
    FGrpLocale: TGroupBox;
    FLblLocaleMode: TLabel;
    FCboLocaleMode: TComboBox;
    FLblLocaleDate: TLabel;
    FCboLocaleDate: TComboBox;
    FLblLocalePreview: TLabel;
    FLblLocaleHint: TLabel;
    FGrpDisplay: TGroupBox;
    FLblUIScale: TLabel;
    FEdtUIScale: TEdit;
    FLblUIScaleHint: TLabel;
    FChkShowWorkflowWizard: TCheckBox;
    FChkShowLogSeverity: TCheckBox;
    FChkShowJsonPreview: TCheckBox;
    FChkAskBeforeOpen: TCheckBox;
    FChkAskCloud: TCheckBox;
    FChkControlHints: TCheckBox;
    FChkWordWrap: TCheckBox;
    FChkAssistant: TCheckBox;
    FChkLogToFile: TCheckBox;
    FChkLineHints: TCheckBox;
    FBtnShowWorkflowWizardNow: TButton;
    FShowWorkflowWizardNow: Boolean;
    FGrpAiCert: TGroupBox;
    FLblAiServerUrl: TLabel;
    FEdtAiServerUrl: TEdit;
    FLblAiServerUrlHint: TLabel;
    FLblAiServerModel: TLabel;
    FEdtAiServerModel: TEdit;
    FLblAiServerModelHint: TLabel;
    FChkAiIgnoreCertCn: TCheckBox;
    FLblAiIgnoreCertCnHint: TLabel;
    FLoadingPrefs: Boolean;
    FGrpAgent: TGroupBox;
    FLblAgentSecs: TLabel;
    FEdtAgentSecs: TEdit;
    FLblAgentSecsHint: TLabel;
    FLblAgentSample: TLabel;
    FEdtAgentSample: TEdit;
    FLblAgentSampleHint: TLabel;
    FLblPythonMacroSample: TLabel;
    FEdtPythonMacroSample: TEdit;
    FLblPythonMacroSampleHint: TLabel;
    FLblAgentMaxFiles: TLabel;
    FEdtAgentMaxFiles: TEdit;
    FLblAgentMaxFilesHint: TLabel;
    FLblAgentMaxReadLines: TLabel;
    FEdtAgentMaxReadLines: TEdit;
    FLblAgentMaxReadLinesHint: TLabel;
    FLblAgentMaxSearchHits: TLabel;
    FEdtAgentMaxSearchHits: TEdit;
    FLblAgentMaxSearchHitsHint: TLabel;
    FLblAgentSampleWarn: TLabel;
    FGrpSelLines: TGroupBox;
    FLblSelLinesMax: TLabel;
    FEdtSelLinesMax: TEdit;
    FLblSelLinesMaxHint: TLabel;
    FLblEditMax: TLabel;
    FEdtEditMax: TEdit;
    FLblEditMaxHint: TLabel;
    FLblAnonMax: TLabel;
    FEdtAnonMax: TEdit;
    FLblAnonMaxHint: TLabel;
    FLblMergeMax: TLabel;
    FEdtMergeMax: TEdit;
    FLblMergeMaxHint: TLabel;
    FLblTranslateMax: TLabel;
    FEdtTranslateMax: TEdit;
    FLblTranslateMaxHint: TLabel;
    FGrpMore: TGroupBox;
    FLblExportClip: TLabel;
    FEdtExportClip: TEdit;
    FLblExportClipHint: TLabel;
    FLblExportFile: TLabel;
    FEdtExportFile: TEdit;
    FLblExportFileHint: TLabel;
    FLblInsertMax: TLabel;
    FEdtInsertMax: TEdit;
    FLblInsertMaxHint: TLabel;
    FLblSplitFiles: TLabel;
    FEdtSplitFiles: TEdit;
    FLblSplitFilesHint: TLabel;
    FLblSplitParts: TLabel;
    FEdtSplitParts: TEdit;
    FLblSplitPartsHint: TLabel;
    FScroll: TScrollBox;
    FBtnBar: TPanel;
    FBtnReset: TButton;
    FBtnOK: TButton;
    FBtnCancel: TButton;
    procedure BuildUi;
    procedure LayoutAfterI18n;
    procedure LoadFromPrefs;
    function CheckAiServerUrl(const AUrl: string): Boolean;
    procedure ApplyI18n;
    function CollectToPrefs: Boolean;
    procedure btnResetClick(Sender: TObject);
    procedure btnOKClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure btnShowWorkflowWizardNowClick(Sender: TObject);
    procedure chkAiIgnoreCertCnClick(Sender: TObject);
    procedure LocaleControlsChanged(Sender: TObject);
    procedure RefreshLocalePreview;
    procedure SyncLocaleCustomEnabled;
  public
    procedure MouseWheelHandler(var Message: TMessage); override;
    class function Execute(out AShowWorkflowWizardNow: Boolean): Boolean;
  end;

implementation

uses uAppLog,
  Graphics, Windows, Dialogs, Math, Menus, uI18n, UnConsts, uUserPrefs, uAppLocale,
  uFastFileAIClient, uAgentPrefs, uFastFileMsgDlg;

function RangeHint(AMin, AMax, ADef: Integer): string;
begin
  Result := Format(TrText('Prefs.RangeDefault'), [AMin, AMax, ADef]);
end;

procedure TfrmUserPrefs.BuildUi;
const
  L = 20;
  W = 640;
  EDIT_W = 88;
var
  FooterDivider: TPanel;
  Accent: TPanel;
  Sections: array[0..7] of TGroupBox;
  I: Integer;
begin
  BorderStyle := bsDialog;
  Position := poScreenCenter;
  ClientWidth := 684;
  ClientHeight := 500;
  Font.Name := FONT_SEGOE_UI;
  Font.Size := 9;
  Color := $00F1F4F8;

  FBtnBar := TPanel.Create(Self);
  FBtnBar.Parent := Self;
  FBtnBar.Align := alBottom;
  FBtnBar.Height := 54;
  FBtnBar.BevelOuter := bvNone;
  FBtnBar.Color := clWhite;
  FBtnBar.ParentBackground := False;

  FooterDivider := TPanel.Create(FBtnBar);
  FooterDivider.Parent := FBtnBar;
  FooterDivider.Align := alTop;
  FooterDivider.Height := 1;
  FooterDivider.BevelOuter := bvNone;
  FooterDivider.ParentColor := False;
  FooterDivider.Color := $00DCE4ED;

  FScroll := TScrollBox.Create(Self);
  FScroll.Parent := Self;
  FScroll.Align := alClient;
  FScroll.BorderStyle := bsNone;
  FScroll.Color := $00F1F4F8;
  FScroll.ParentBackground := False;
  FScroll.HorzScrollBar.Visible := False;
  FScroll.VertScrollBar.Tracking := True;

  FLblIntro := TLabel.Create(Self);
  FLblIntro.Parent := FScroll;
  FLblIntro.AutoSize := False;
  FLblIntro.WordWrap := True;
  FLblIntro.SetBounds(L, 12, W, 40);
  FLblIntro.Font.Color := $0054677A;

  FGrpMru := TGroupBox.Create(Self);
  FGrpMru.Parent := FScroll;
  FGrpMru.SetBounds(L, 58, W, 150);

  FLblFilterMru := TLabel.Create(Self);
  FLblFilterMru.Parent := FGrpMru;
  FLblFilterMru.SetBounds(12, 24, 280, 13);
  FEdtFilterMru := TEdit.Create(Self);
  FEdtFilterMru.Parent := FGrpMru;
  FEdtFilterMru.SetBounds(310, 20, EDIT_W, 21);
  FLblFilterMruHint := TLabel.Create(Self);
  FLblFilterMruHint.Parent := FGrpMru;
  FLblFilterMruHint.SetBounds(12, 42, 420, 13);
  FLblFilterMruHint.Font.Color := clGrayText;

  FLblAssistMru := TLabel.Create(Self);
  FLblAssistMru.Parent := FGrpMru;
  FLblAssistMru.SetBounds(12, 66, 280, 13);
  FEdtAssistMru := TEdit.Create(Self);
  FEdtAssistMru.Parent := FGrpMru;
  FEdtAssistMru.SetBounds(310, 62, EDIT_W, 21);
  FLblAssistMruHint := TLabel.Create(Self);
  FLblAssistMruHint.Parent := FGrpMru;
  FLblAssistMruHint.SetBounds(12, 84, 420, 13);
  FLblAssistMruHint.Font.Color := clGrayText;

  FLblTabsMru := TLabel.Create(Self);
  FLblTabsMru.Parent := FGrpMru;
  FLblTabsMru.SetBounds(12, 108, 280, 13);
  FEdtTabsMru := TEdit.Create(Self);
  FEdtTabsMru.Parent := FGrpMru;
  FEdtTabsMru.SetBounds(310, 104, EDIT_W, 21);
  FLblTabsMruHint := TLabel.Create(Self);
  FLblTabsMruHint.Parent := FGrpMru;
  FLblTabsMruHint.SetBounds(12, 126, 420, 13);
  FLblTabsMruHint.Font.Color := clGrayText;

  FGrpHints := TGroupBox.Create(Self);
  FGrpHints.Parent := FScroll;
  FGrpHints.SetBounds(L, 220, W, 150);

  FLblHintDelay := TLabel.Create(Self);
  FLblHintDelay.Parent := FGrpHints;
  FLblHintDelay.SetBounds(12, 24, 280, 13);
  FEdtHintDelay := TEdit.Create(Self);
  FEdtHintDelay.Parent := FGrpHints;
  FEdtHintDelay.SetBounds(310, 20, EDIT_W, 21);
  FLblHintDelayHint := TLabel.Create(Self);
  FLblHintDelayHint.Parent := FGrpHints;
  FLblHintDelayHint.SetBounds(12, 42, 420, 13);
  FLblHintDelayHint.Font.Color := clGrayText;

  FLblHintChars := TLabel.Create(Self);
  FLblHintChars.Parent := FGrpHints;
  FLblHintChars.SetBounds(12, 66, 280, 13);
  FEdtHintChars := TEdit.Create(Self);
  FEdtHintChars.Parent := FGrpHints;
  FEdtHintChars.SetBounds(310, 62, EDIT_W, 21);
  FLblHintCharsHint := TLabel.Create(Self);
  FLblHintCharsHint.Parent := FGrpHints;
  FLblHintCharsHint.SetBounds(12, 84, 420, 13);
  FLblHintCharsHint.Font.Color := clGrayText;

  FLblHintLines := TLabel.Create(Self);
  FLblHintLines.Parent := FGrpHints;
  FLblHintLines.SetBounds(12, 108, 280, 13);
  FEdtHintLines := TEdit.Create(Self);
  FEdtHintLines.Parent := FGrpHints;
  FEdtHintLines.SetBounds(310, 104, EDIT_W, 21);
  FLblHintLinesHint := TLabel.Create(Self);
  FLblHintLinesHint.Parent := FGrpHints;
  FLblHintLinesHint.SetBounds(12, 126, 420, 13);
  FLblHintLinesHint.Font.Color := clGrayText;

  for I := 0 to FGrpHints.ControlCount - 1 do
    FGrpHints.Controls[I].Top := FGrpHints.Controls[I].Top + 26;
  FGrpHints.Height := FGrpHints.Height + 26;
  FChkLineHints := TCheckBox.Create(Self);
  FChkLineHints.Parent := FGrpHints;
  FChkLineHints.SetBounds(12, 20, W - 24, 20);

  FGrpHistory := TGroupBox.Create(Self);
  FGrpHistory.Parent := FScroll;
  FGrpHistory.SetBounds(L, 380, W, 66);

  FLblHistExcerpt := TLabel.Create(Self);
  FLblHistExcerpt.Parent := FGrpHistory;
  FLblHistExcerpt.SetBounds(12, 24, 290, 13);
  FEdtHistExcerpt := TEdit.Create(Self);
  FEdtHistExcerpt.Parent := FGrpHistory;
  FEdtHistExcerpt.SetBounds(310, 20, EDIT_W, 21);
  FLblHistExcerptHint := TLabel.Create(Self);
  FLblHistExcerptHint.Parent := FGrpHistory;
  FLblHistExcerptHint.SetBounds(12, 42, 420, 13);
  FLblHistExcerptHint.Font.Color := clGrayText;

  FGrpLocale := TGroupBox.Create(Self);
  FGrpLocale.Parent := FScroll;
  FGrpLocale.SetBounds(L, 456, W, 128);

  FLblLocaleMode := TLabel.Create(Self);
  FLblLocaleMode.Parent := FGrpLocale;
  FLblLocaleMode.SetBounds(12, 24, 290, 13);
  FCboLocaleMode := TComboBox.Create(Self);
  FCboLocaleMode.Parent := FGrpLocale;
  FCboLocaleMode.SetBounds(310, 20, 280, 21);
  FCboLocaleMode.Style := csDropDownList;
  FCboLocaleMode.OnChange := LocaleControlsChanged;

  FLblLocaleDate := TLabel.Create(Self);
  FLblLocaleDate.Parent := FGrpLocale;
  FLblLocaleDate.SetBounds(12, 52, 290, 13);
  FCboLocaleDate := TComboBox.Create(Self);
  FCboLocaleDate.Parent := FGrpLocale;
  FCboLocaleDate.SetBounds(310, 48, 160, 21);
  FCboLocaleDate.Style := csDropDownList;
  FCboLocaleDate.OnChange := LocaleControlsChanged;

  FLblLocalePreview := TLabel.Create(Self);
  FLblLocalePreview.Parent := FGrpLocale;
  FLblLocalePreview.SetBounds(12, 78, W - 36, 13);
  FLblLocalePreview.Font.Color := $00374656;

  FLblLocaleHint := TLabel.Create(Self);
  FLblLocaleHint.Parent := FGrpLocale;
  FLblLocaleHint.SetBounds(12, 98, W - 36, 22);
  FLblLocaleHint.AutoSize := False;
  FLblLocaleHint.WordWrap := True;
  FLblLocaleHint.Font.Color := clGrayText;

  FGrpDisplay := TGroupBox.Create(Self);
  FGrpDisplay.Parent := FScroll;
  FGrpDisplay.SetBounds(L, 594, W, 316);

  FLblUIScale := TLabel.Create(Self);
  FLblUIScale.Parent := FGrpDisplay;
  FLblUIScale.SetBounds(12, 24, 290, 13);
  FEdtUIScale := TEdit.Create(Self);
  FEdtUIScale.Parent := FGrpDisplay;
  FEdtUIScale.SetBounds(310, 20, EDIT_W, 21);
  FLblUIScaleHint := TLabel.Create(Self);
  FLblUIScaleHint.Parent := FGrpDisplay;
  FLblUIScaleHint.SetBounds(12, 42, 420, 13);
  FLblUIScaleHint.Font.Color := clGrayText;
  FChkShowWorkflowWizard := TCheckBox.Create(Self);
  FChkShowWorkflowWizard.Parent := FGrpDisplay;
  FChkShowWorkflowWizard.SetBounds(12, 64, W - 24, 20);
  FChkShowLogSeverity := TCheckBox.Create(Self);
  FChkShowLogSeverity.Parent := FGrpDisplay;
  FChkShowLogSeverity.SetBounds(12, 88, W - 24, 20);
  FChkShowJsonPreview := TCheckBox.Create(Self);
  FChkShowJsonPreview.Parent := FGrpDisplay;
  FChkShowJsonPreview.SetBounds(12, 112, W - 24, 20);
  FChkAskBeforeOpen := TCheckBox.Create(Self);
  FChkAskBeforeOpen.Parent := FGrpDisplay;
  FChkAskBeforeOpen.SetBounds(12, 136, W - 24, 20);
  FChkAskCloud := TCheckBox.Create(Self);
  FChkAskCloud.Parent := FGrpDisplay;
  FChkAskCloud.SetBounds(12, 160, W - 24, 20);
  FChkControlHints := TCheckBox.Create(Self);
  FChkControlHints.Parent := FGrpDisplay;
  FChkControlHints.SetBounds(12, 184, W - 24, 20);
  FChkWordWrap := TCheckBox.Create(Self);
  FChkWordWrap.Parent := FGrpDisplay;
  FChkWordWrap.SetBounds(12, 208, W - 24, 20);
  FChkAssistant := TCheckBox.Create(Self);
  FChkAssistant.Parent := FGrpDisplay;
  FChkAssistant.SetBounds(12, 232, W - 24, 20);
  FChkLogToFile := TCheckBox.Create(Self);
  FChkLogToFile.Parent := FGrpDisplay;
  FChkLogToFile.SetBounds(12, 256, W - 24, 20);
  FBtnShowWorkflowWizardNow := TButton.Create(Self);
  FBtnShowWorkflowWizardNow.Parent := FGrpDisplay;
  FBtnShowWorkflowWizardNow.SetBounds(12, 282, 180, 26);
  FBtnShowWorkflowWizardNow.OnClick := btnShowWorkflowWizardNowClick;

  FGrpAiCert := TGroupBox.Create(Self);
  FGrpAiCert.Parent := FScroll;
  FGrpAiCert.SetBounds(L, 776, W, 96);

  { Positions: LayoutAfterI18n. }
  FLblAiServerUrl := TLabel.Create(Self);
  FLblAiServerUrl.Parent := FGrpAiCert;
  FEdtAiServerUrl := TEdit.Create(Self);
  FEdtAiServerUrl.Parent := FGrpAiCert;
  FEdtAiServerUrl.MaxLength := 500;
  FEdtAiServerUrl.BiDiMode := bdLeftToRight;
  FLblAiServerUrlHint := TLabel.Create(Self);
  FLblAiServerUrlHint.Parent := FGrpAiCert;
  FLblAiServerUrlHint.AutoSize := False;
  FLblAiServerUrlHint.WordWrap := True;
  FLblAiServerUrlHint.Font.Color := clGrayText;

  FLblAiServerModel := TLabel.Create(Self);
  FLblAiServerModel.Parent := FGrpAiCert;
  FEdtAiServerModel := TEdit.Create(Self);
  FEdtAiServerModel.Parent := FGrpAiCert;
  FEdtAiServerModel.MaxLength := 200;
  FEdtAiServerModel.BiDiMode := bdLeftToRight;
  FLblAiServerModelHint := TLabel.Create(Self);
  FLblAiServerModelHint.Parent := FGrpAiCert;
  FLblAiServerModelHint.AutoSize := False;
  FLblAiServerModelHint.WordWrap := True;
  FLblAiServerModelHint.Font.Color := clGrayText;

  FChkAiIgnoreCertCn := TCheckBox.Create(Self);
  FChkAiIgnoreCertCn.Parent := FGrpAiCert;
  FChkAiIgnoreCertCn.SetBounds(12, 24, W - 24, 20);
  FChkAiIgnoreCertCn.OnClick := chkAiIgnoreCertCnClick;
  FLblAiIgnoreCertCnHint := TLabel.Create(Self);
  FLblAiIgnoreCertCnHint.Parent := FGrpAiCert;
  FLblAiIgnoreCertCnHint.SetBounds(12, 48, W - 36, 40);
  FLblAiIgnoreCertCnHint.AutoSize := False;
  FLblAiIgnoreCertCnHint.WordWrap := True;
  FLblAiIgnoreCertCnHint.Font.Color := clGrayText;

  FGrpAgent := TGroupBox.Create(Self);
  FGrpAgent.Parent := FScroll;
  FGrpAgent.SetBounds(L, 882, W, 292);

  FLblAgentSecs := TLabel.Create(Self);
  FLblAgentSecs.Parent := FGrpAgent;
  FLblAgentSecs.SetBounds(12, 24, 290, 13);
  FEdtAgentSecs := TEdit.Create(Self);
  FEdtAgentSecs.Parent := FGrpAgent;
  FEdtAgentSecs.SetBounds(310, 20, EDIT_W, 21);
  FEdtAgentSecs.MaxLength := 4;
  FLblAgentSecsHint := TLabel.Create(Self);
  FLblAgentSecsHint.Parent := FGrpAgent;
  FLblAgentSecsHint.SetBounds(12, 42, 420, 13);
  FLblAgentSecsHint.Font.Color := clGrayText;

  FLblAgentSample := TLabel.Create(Self);
  FLblAgentSample.Parent := FGrpAgent;
  FLblAgentSample.SetBounds(12, 66, 290, 13);
  FEdtAgentSample := TEdit.Create(Self);
  FEdtAgentSample.Parent := FGrpAgent;
  FEdtAgentSample.SetBounds(310, 62, EDIT_W, 21);
  FEdtAgentSample.MaxLength := 4;
  FLblAgentSampleHint := TLabel.Create(Self);
  FLblAgentSampleHint.Parent := FGrpAgent;
  FLblAgentSampleHint.SetBounds(12, 84, 420, 13);
  FLblAgentSampleHint.Font.Color := clGrayText;

  FLblPythonMacroSample := TLabel.Create(Self);
  FLblPythonMacroSample.Parent := FGrpAgent;
  FLblPythonMacroSample.SetBounds(12, 108, 290, 13);
  FEdtPythonMacroSample := TEdit.Create(Self);
  FEdtPythonMacroSample.Parent := FGrpAgent;
  FEdtPythonMacroSample.SetBounds(310, 104, EDIT_W, 21);
  FEdtPythonMacroSample.MaxLength := 3;
  FLblPythonMacroSampleHint := TLabel.Create(Self);
  FLblPythonMacroSampleHint.Parent := FGrpAgent;
  FLblPythonMacroSampleHint.SetBounds(12, 126, 420, 13);
  FLblPythonMacroSampleHint.Font.Color := clGrayText;

  FLblAgentMaxFiles := TLabel.Create(Self);
  FLblAgentMaxFiles.Parent := FGrpAgent;
  FLblAgentMaxFiles.SetBounds(12, 150, 290, 13);
  FEdtAgentMaxFiles := TEdit.Create(Self);
  FEdtAgentMaxFiles.Parent := FGrpAgent;
  FEdtAgentMaxFiles.SetBounds(310, 146, EDIT_W, 21);
  FEdtAgentMaxFiles.MaxLength := 5;
  FLblAgentMaxFilesHint := TLabel.Create(Self);
  FLblAgentMaxFilesHint.Parent := FGrpAgent;
  FLblAgentMaxFilesHint.SetBounds(12, 168, 420, 13);
  FLblAgentMaxFilesHint.Font.Color := clGrayText;

  FLblAgentMaxReadLines := TLabel.Create(Self);
  FLblAgentMaxReadLines.Parent := FGrpAgent;
  FLblAgentMaxReadLines.SetBounds(12, 192, 290, 13);
  FEdtAgentMaxReadLines := TEdit.Create(Self);
  FEdtAgentMaxReadLines.Parent := FGrpAgent;
  FEdtAgentMaxReadLines.SetBounds(310, 188, EDIT_W, 21);
  FEdtAgentMaxReadLines.MaxLength := 3;
  FLblAgentMaxReadLinesHint := TLabel.Create(Self);
  FLblAgentMaxReadLinesHint.Parent := FGrpAgent;
  FLblAgentMaxReadLinesHint.SetBounds(12, 210, 420, 13);
  FLblAgentMaxReadLinesHint.Font.Color := clGrayText;

  FLblAgentMaxSearchHits := TLabel.Create(Self);
  FLblAgentMaxSearchHits.Parent := FGrpAgent;
  FLblAgentMaxSearchHits.SetBounds(12, 234, 290, 13);
  FEdtAgentMaxSearchHits := TEdit.Create(Self);
  FEdtAgentMaxSearchHits.Parent := FGrpAgent;
  FEdtAgentMaxSearchHits.SetBounds(310, 230, EDIT_W, 21);
  FEdtAgentMaxSearchHits.MaxLength := 2;
  FLblAgentMaxSearchHitsHint := TLabel.Create(Self);
  FLblAgentMaxSearchHitsHint.Parent := FGrpAgent;
  FLblAgentMaxSearchHitsHint.SetBounds(12, 252, 420, 13);
  FLblAgentMaxSearchHitsHint.Font.Color := clGrayText;

  FLblAgentSampleWarn := TLabel.Create(Self);
  FLblAgentSampleWarn.Parent := FGrpAgent;
  FLblAgentSampleWarn.AutoSize := False;
  FLblAgentSampleWarn.WordWrap := True;
  FLblAgentSampleWarn.Font.Color := clGrayText;
  FLblAgentSampleWarn.SetBounds(12, 270, W - 36, 36);

  FGrpSelLines := TGroupBox.Create(Self);
  FGrpSelLines.Parent := FScroll;
  FGrpSelLines.SetBounds(L, 936, W, 234);

  FLblSelLinesMax := TLabel.Create(Self);
  FLblSelLinesMax.Parent := FGrpSelLines;
  FLblSelLinesMax.SetBounds(12, 24, 290, 13);
  FEdtSelLinesMax := TEdit.Create(Self);
  FEdtSelLinesMax.Parent := FGrpSelLines;
  FEdtSelLinesMax.SetBounds(310, 20, EDIT_W, 21);
  FEdtSelLinesMax.MaxLength := 5;
  FLblSelLinesMaxHint := TLabel.Create(Self);
  FLblSelLinesMaxHint.Parent := FGrpSelLines;
  FLblSelLinesMaxHint.SetBounds(12, 42, 420, 13);
  FLblSelLinesMaxHint.Font.Color := clGrayText;

  FLblEditMax := TLabel.Create(Self);
  FLblEditMax.Parent := FGrpSelLines;
  FLblEditMax.SetBounds(12, 66, 290, 13);
  FEdtEditMax := TEdit.Create(Self);
  FEdtEditMax.Parent := FGrpSelLines;
  FEdtEditMax.SetBounds(310, 62, EDIT_W, 21);
  FEdtEditMax.MaxLength := 5;
  FLblEditMaxHint := TLabel.Create(Self);
  FLblEditMaxHint.Parent := FGrpSelLines;
  FLblEditMaxHint.SetBounds(12, 84, 420, 13);
  FLblEditMaxHint.Font.Color := clGrayText;

  FLblAnonMax := TLabel.Create(Self);
  FLblAnonMax.Parent := FGrpSelLines;
  FLblAnonMax.SetBounds(12, 108, 290, 13);
  FEdtAnonMax := TEdit.Create(Self);
  FEdtAnonMax.Parent := FGrpSelLines;
  FEdtAnonMax.SetBounds(310, 104, EDIT_W, 21);
  FEdtAnonMax.MaxLength := 5;
  FLblAnonMaxHint := TLabel.Create(Self);
  FLblAnonMaxHint.Parent := FGrpSelLines;
  FLblAnonMaxHint.SetBounds(12, 126, 420, 13);
  FLblAnonMaxHint.Font.Color := clGrayText;

  FLblMergeMax := TLabel.Create(Self);
  FLblMergeMax.Parent := FGrpSelLines;
  FLblMergeMax.SetBounds(12, 150, 290, 13);
  FEdtMergeMax := TEdit.Create(Self);
  FEdtMergeMax.Parent := FGrpSelLines;
  FEdtMergeMax.SetBounds(310, 146, EDIT_W, 21);
  FEdtMergeMax.MaxLength := 5;
  FLblMergeMaxHint := TLabel.Create(Self);
  FLblMergeMaxHint.Parent := FGrpSelLines;
  FLblMergeMaxHint.SetBounds(12, 168, 420, 13);
  FLblMergeMaxHint.Font.Color := clGrayText;

  FLblTranslateMax := TLabel.Create(Self);
  FLblTranslateMax.Parent := FGrpSelLines;
  FLblTranslateMax.SetBounds(12, 192, 290, 13);
  FEdtTranslateMax := TEdit.Create(Self);
  FEdtTranslateMax.Parent := FGrpSelLines;
  FEdtTranslateMax.SetBounds(310, 188, EDIT_W, 21);
  FEdtTranslateMax.MaxLength := 4;
  FLblTranslateMaxHint := TLabel.Create(Self);
  FLblTranslateMaxHint.Parent := FGrpSelLines;
  FLblTranslateMaxHint.SetBounds(12, 210, 420, 13);
  FLblTranslateMaxHint.Font.Color := clGrayText;

  FGrpMore := TGroupBox.Create(Self);
  FGrpMore.Parent := FScroll;
  FGrpMore.SetBounds(L, 1180, W, 234);

  FLblExportClip := TLabel.Create(Self);
  FLblExportClip.Parent := FGrpMore;
  FLblExportClip.SetBounds(12, 24, 290, 13);
  FEdtExportClip := TEdit.Create(Self);
  FEdtExportClip.Parent := FGrpMore;
  FEdtExportClip.SetBounds(310, 20, EDIT_W, 21);
  FEdtExportClip.MaxLength := 5;
  FLblExportClipHint := TLabel.Create(Self);
  FLblExportClipHint.Parent := FGrpMore;
  FLblExportClipHint.SetBounds(12, 42, 420, 13);
  FLblExportClipHint.Font.Color := clGrayText;

  FLblExportFile := TLabel.Create(Self);
  FLblExportFile.Parent := FGrpMore;
  FLblExportFile.SetBounds(12, 66, 290, 13);
  FEdtExportFile := TEdit.Create(Self);
  FEdtExportFile.Parent := FGrpMore;
  FEdtExportFile.SetBounds(310, 62, EDIT_W, 21);
  FEdtExportFile.MaxLength := 7;
  FLblExportFileHint := TLabel.Create(Self);
  FLblExportFileHint.Parent := FGrpMore;
  FLblExportFileHint.SetBounds(12, 84, 420, 13);
  FLblExportFileHint.Font.Color := clGrayText;

  FLblInsertMax := TLabel.Create(Self);
  FLblInsertMax.Parent := FGrpMore;
  FLblInsertMax.SetBounds(12, 108, 290, 13);
  FEdtInsertMax := TEdit.Create(Self);
  FEdtInsertMax.Parent := FGrpMore;
  FEdtInsertMax.SetBounds(310, 104, EDIT_W, 21);
  FEdtInsertMax.MaxLength := 6;
  FLblInsertMaxHint := TLabel.Create(Self);
  FLblInsertMaxHint.Parent := FGrpMore;
  FLblInsertMaxHint.SetBounds(12, 126, 420, 13);
  FLblInsertMaxHint.Font.Color := clGrayText;

  FLblSplitFiles := TLabel.Create(Self);
  FLblSplitFiles.Parent := FGrpMore;
  FLblSplitFiles.SetBounds(12, 150, 290, 13);
  FEdtSplitFiles := TEdit.Create(Self);
  FEdtSplitFiles.Parent := FGrpMore;
  FEdtSplitFiles.SetBounds(310, 146, EDIT_W, 21);
  FEdtSplitFiles.MaxLength := 4;
  FLblSplitFilesHint := TLabel.Create(Self);
  FLblSplitFilesHint.Parent := FGrpMore;
  FLblSplitFilesHint.SetBounds(12, 168, 420, 13);
  FLblSplitFilesHint.Font.Color := clGrayText;

  FLblSplitParts := TLabel.Create(Self);
  FLblSplitParts.Parent := FGrpMore;
  FLblSplitParts.SetBounds(12, 192, 290, 13);
  FEdtSplitParts := TEdit.Create(Self);
  FEdtSplitParts.Parent := FGrpMore;
  FEdtSplitParts.SetBounds(310, 188, EDIT_W, 21);
  FEdtSplitParts.MaxLength := 4;
  FLblSplitPartsHint := TLabel.Create(Self);
  FLblSplitPartsHint.Parent := FGrpMore;
  FLblSplitPartsHint.SetBounds(12, 210, 420, 13);
  FLblSplitPartsHint.Font.Color := clGrayText;

  FBtnReset := TButton.Create(Self);
  FBtnReset.Parent := FBtnBar;
  FBtnReset.SetBounds(L, 458, 120, 25);
  FBtnReset.OnClick := btnResetClick;

  FBtnOK := TButton.Create(Self);
  FBtnOK.Parent := FBtnBar;
  FBtnOK.SetBounds(296, 458, 88, 25);
  FBtnOK.Default := True;
  FBtnOK.OnClick := btnOKClick;

  FBtnCancel := TButton.Create(Self);
  FBtnCancel.Parent := FBtnBar;
  FBtnCancel.SetBounds(392, 458, 88, 25);
  FBtnCancel.Cancel := True;
  FBtnCancel.OnClick := btnCancelClick;

  Sections[0] := FGrpMru;
  Sections[1] := FGrpHints;
  Sections[2] := FGrpHistory;
  Sections[3] := FGrpLocale;
  Sections[4] := FGrpDisplay;
  Sections[5] := FGrpAgent;
  Sections[6] := FGrpSelLines;
  Sections[7] := FGrpMore;
  for I := Low(Sections) to High(Sections) do
  begin
    Accent := TPanel.Create(Sections[I]);
    Accent.Parent := Sections[I];
    Accent.Align := alLeft;
    Accent.Width := 3;
    Accent.BevelOuter := bvNone;
    Accent.ParentColor := False;
    Accent.Color := $00D48831;
  end;
end;

procedure TfrmUserPrefs.LayoutAfterI18n;
const
  L = 20;
  MIN_W = 640;
  MIN_LBL_W = 286;
  EDIT_W = 88;
  GAP = 14;
  BTN_H = 30;
  MIN_BTN_W = 88;
  BTN_PAD = 24;
var
  IntroH, Y, NeedH, MaxH, MaxW, W, LblW, HintW, EditLeft, ResetW, OkW,
    CancelW, ShowNowW, I, G: Integer;
  R: TRect;
  Groups: array[0..8] of TGroupBox;
  C: TControl;
  IsHint: Boolean;

  { Places a wrapped hint of the AI group and returns the next free top. }
  function PlaceHint(ALabel: TLabel; ATop: Integer): Integer;
  var
    HR: TRect;
  begin
    HR := Rect(0, 0, W - 36, 0);
    DrawText(Canvas.Handle, PChar(ALabel.Caption), -1, HR,
      DT_LEFT or DT_WORDBREAK or DT_CALCRECT or DT_NOPREFIX);
    ALabel.SetBounds(12, ATop, W - 36, Max(13, HR.Bottom - HR.Top));
    Result := ALabel.Top + ALabel.Height;
  end;

begin
  Canvas.Font := Font;
  Groups[0] := FGrpMru;
  Groups[1] := FGrpHints;
  Groups[2] := FGrpHistory;
  Groups[3] := FGrpLocale;
  Groups[4] := FGrpDisplay;
  Groups[5] := FGrpAiCert;
  Groups[6] := FGrpAgent;
  Groups[7] := FGrpSelLines;
  Groups[8] := FGrpMore;

  for G := 0 to High(Groups) do
  begin
    Groups[G].ParentBackground := False;
    Groups[G].ParentFont := False;
    Groups[G].Color := clWhite;
    Groups[G].Font.Assign(Font);
    Groups[G].Font.Color := $00415A70;
    Groups[G].Font.Style := [fsBold];
  end;

  FLblIntro.ParentFont := False;
  FLblIntro.Font.Assign(Font);
  FLblIntro.Font.Size := 9;
  FLblIntro.Font.Color := $0054677A;

  { Size columns/buttons from the translated captions (long in DE/PL/HU...). }
  LblW := MIN_LBL_W;
  HintW := 0;
  for G := 0 to High(Groups) do
    for I := 0 to Groups[G].ControlCount - 1 do
    begin
      C := Groups[G].Controls[I];
      if C is TLabel then
      begin
        IsHint := TLabel(C).Font.Color = clGrayText;
        TLabel(C).ParentFont := False;
        TLabel(C).Font.Assign(Font);
        if IsHint then
        begin
          TLabel(C).Font.Color := $00738393;
          TLabel(C).Tag := 1;
          { These wrap: they do not widen the dialog. }
          if (C <> FLblAiServerUrlHint) and (C <> FLblAiServerModelHint) and
            (C <> FLblAgentSampleWarn) then
            HintW := Max(HintW, Canvas.TextWidth(TLabel(C).Caption));
        end
        else
        begin
          TLabel(C).Font.Color := $00374656;
          { Has a line of its own. }
          if C <> FLblAiServerUrl then
            LblW := Max(LblW, Canvas.TextWidth(TLabel(C).Caption) + 8);
        end;
      end
      else if C is TEdit then
      begin
        TEdit(C).ParentFont := False;
        TEdit(C).Font.Assign(Font);
        TEdit(C).Color := clWhite;
      end
      else if C is TCheckBox then
      begin
        TCheckBox(C).ParentFont := False;
        TCheckBox(C).Font.Assign(Font);
      end
      else if C is TComboBox then
      begin
        TComboBox(C).ParentFont := False;
        TComboBox(C).Font.Assign(Font);
      end
      else if C is TButton then
      begin
        TButton(C).ParentFont := False;
        TButton(C).Font.Assign(Font);
        TButton(C).Font.Style := [fsBold];
      end;
    end;

  ResetW := Max(120, Canvas.TextWidth(StripHotkey(FBtnReset.Caption)) + BTN_PAD);
  OkW := Max(MIN_BTN_W, Canvas.TextWidth(StripHotkey(FBtnOK.Caption)) + BTN_PAD);
  CancelW := Max(MIN_BTN_W, Canvas.TextWidth(StripHotkey(FBtnCancel.Caption)) + BTN_PAD);
  ShowNowW := Max(160,
    Canvas.TextWidth(StripHotkey(FBtnShowWorkflowWizardNow.Caption)) + 36);
  EditLeft := 12 + LblW + 12;
  W := Max(MIN_W,
    Max(EditLeft + EDIT_W + 16, Max(12 + HintW + 16,
    ResetW + 8 + OkW + 8 + CancelW)));
  MaxW := 960;
  if Assigned(Screen) and (Screen.WorkAreaWidth > 500) then
    MaxW := Max(MIN_W, Screen.WorkAreaWidth - 80);
  W := Min(W, MaxW);
  LblW := Min(LblW, Max(220, W - EDIT_W - 56));
  EditLeft := 12 + LblW + 12;

  ClientWidth := W + 2 * L + 18;
  for G := 0 to High(Groups) do
    for I := 0 to Groups[G].ControlCount - 1 do
    begin
      C := Groups[G].Controls[I];
      if C is TEdit then
      begin
        C.Left := EditLeft;
        C.Width := EDIT_W;
      end
      else if C is TComboBox then
      begin
        C.Left := EditLeft;
        if C = FCboLocaleMode then
          C.Width := Max(180, W - EditLeft - 24)
        else
          C.Width := Max(EDIT_W, 160);
      end
      else if C is TCheckBox then
        C.Width := W - 24
      else if C is TLabel then
      begin
        if TLabel(C).Tag = 1 then
          C.Width := W - 24
        else if (C = FLblLocalePreview) or (C = FLblLocaleHint) or
          (C = FLblAiIgnoreCertCnHint) then
          C.Width := W - 24
        else
          C.Width := LblW;
      end;
    end;

  R := Rect(0, 0, W, 0);
  DrawText(Canvas.Handle, PChar(FLblIntro.Caption), -1, R,
    DT_LEFT or DT_WORDBREAK or DT_CALCRECT or DT_NOPREFIX);
  IntroH := R.Bottom - R.Top;
  if IntroH < 13 then IntroH := 13;
  FLblIntro.SetBounds(L, 12, W, IntroH);

  Y := FLblIntro.Top + FLblIntro.Height + GAP;
  FGrpMru.SetBounds(L, Y, W, FGrpMru.Height);
  Y := FGrpMru.Top + FGrpMru.Height + GAP;
  FGrpHints.SetBounds(L, Y, W, FGrpHints.Height);
  Y := FGrpHints.Top + FGrpHints.Height + GAP;
  FGrpHistory.SetBounds(L, Y, W, FGrpHistory.Height);
  Y := FGrpHistory.Top + FGrpHistory.Height + GAP;
  FGrpLocale.SetBounds(L, Y, W, 128);
  Y := FGrpLocale.Top + FGrpLocale.Height + GAP;
  FGrpDisplay.SetBounds(L, Y, W, 316);
  FChkShowWorkflowWizard.SetBounds(12, 64, W - 24, 20);
  FChkShowLogSeverity.SetBounds(12, 88, W - 24, 20);
  FChkShowJsonPreview.SetBounds(12, 112, W - 24, 20);
  FChkAskBeforeOpen.SetBounds(12, 136, W - 24, 20);
  FChkAskCloud.SetBounds(12, 160, W - 24, 20);
  FChkControlHints.SetBounds(12, 184, W - 24, 20);
  FChkWordWrap.SetBounds(12, 208, W - 24, 20);
  FChkAssistant.SetBounds(12, 232, W - 24, 20);
  FChkLogToFile.SetBounds(12, 256, W - 24, 20);
  FChkLineHints.SetBounds(12, 20, W - 24, 20);
  FBtnShowWorkflowWizardNow.SetBounds(12, 282, Min(ShowNowW, W - 40), 28);
  Y := FGrpDisplay.Top + FGrpDisplay.Height + GAP;
  FLblAiServerUrl.SetBounds(12, 24, W - 36, 16);
  FEdtAiServerUrl.SetBounds(12, 42, W - 36, 21);
  I := PlaceHint(FLblAiServerUrlHint, 70) + 12;
  FLblAiServerModel.SetBounds(12, I + 4, LblW, 16);
  FEdtAiServerModel.SetBounds(EditLeft, I, W - EditLeft - 24, 21);
  I := PlaceHint(FLblAiServerModelHint, I + 27) + 12;
  FChkAiIgnoreCertCn.SetBounds(12, I, W - 24, 20);
  I := PlaceHint(FLblAiIgnoreCertCnHint, I + 24);
  FGrpAiCert.SetBounds(L, Y, W, I + 10);
  Y := FGrpAiCert.Top + FGrpAiCert.Height + GAP;
  I := PlaceHint(FLblAgentSampleWarn, 270);
  FGrpAgent.SetBounds(L, Y, W, I + 10);
  Y := FGrpAgent.Top + FGrpAgent.Height + GAP;
  FGrpSelLines.SetBounds(L, Y, W, FGrpSelLines.Height);
  Y := FGrpSelLines.Top + FGrpSelLines.Height + GAP;
  FGrpMore.SetBounds(L, Y, W, FGrpMore.Height);
  Y := FGrpMore.Top + FGrpMore.Height + 8;

  FBtnReset.SetBounds(L, 12, ResetW, BTN_H);
  FBtnCancel.SetBounds(L + W - CancelW, 12, CancelW, BTN_H);
  FBtnOK.SetBounds(FBtnCancel.Left - 8 - OkW, 12, OkW, BTN_H);

  NeedH := Y + FBtnBar.Height;
  MaxH := 480;
  if Assigned(Screen) and (Screen.WorkAreaHeight > 400) then
    MaxH := Screen.WorkAreaHeight - 64;
  if NeedH > MaxH then
    NeedH := MaxH;
  ClientHeight := NeedH;
end;

procedure TfrmUserPrefs.ApplyI18n;
var
  I: Integer;
  function WithDefault(const ACaption: string; ADefault: Integer): string;
  begin
    Result := ACaption + ' (' + Format(TrText('Limit.DefaultValue'), [ADefault]) + ')';
  end;
begin
  Caption := TrText('Prefs.Caption');
  FLblIntro.Caption := TrText('Prefs.Intro');
  FGrpMru.Caption := TrText('Prefs.Section.MRU');
  FLblFilterMru.Caption := TrText('Prefs.FilterRecentMax');
  FLblAssistMru.Caption := TrText('Prefs.AssistantRecentMax');
  FLblTabsMru.Caption := TrText('Prefs.OpenTabsMruMax');
  FGrpHints.Caption := TrText('Prefs.Section.Hints');
  FLblHintDelay.Caption := TrText('Prefs.LineHintShowDelayMs');
  FLblHintChars.Caption := TrText('Prefs.LineHintMaxChars');
  FLblHintLines.Caption := TrText('Prefs.LineHintMaxLines');
  FLblFilterMruHint.Caption := RangeHint(MIN_FILTER_RECENT_MAX, MAX_FILTER_RECENT_MAX, DEF_FILTER_RECENT_MAX);
  FLblAssistMruHint.Caption := RangeHint(MIN_ASSISTANT_RECENT_MAX, MAX_ASSISTANT_RECENT_MAX, DEF_ASSISTANT_RECENT_MAX);
  FLblTabsMruHint.Caption := RangeHint(MIN_OPEN_TABS_MRU_MAX, MAX_OPEN_TABS_MRU_MAX, DEF_OPEN_TABS_MRU_MAX);
  FLblHintDelayHint.Caption := RangeHint(MIN_LINE_HINT_SHOW_DELAY_MS, MAX_LINE_HINT_SHOW_DELAY_MS, DEF_LINE_HINT_SHOW_DELAY_MS);
  FLblHintCharsHint.Caption := RangeHint(MIN_LINE_HINT_MAX_CHARS, MAX_LINE_HINT_MAX_CHARS, DEF_LINE_HINT_MAX_CHARS);
  FLblHintLinesHint.Caption := RangeHint(MIN_LINE_HINT_MAX_LINES, MAX_LINE_HINT_MAX_LINES, DEF_LINE_HINT_MAX_LINES);
  FGrpHistory.Caption := TrText('Prefs.Section.History');
  FLblHistExcerpt.Caption := TrText('Prefs.HistoryLineExcerptMax');
  FLblHistExcerptHint.Caption := RangeHint(MIN_HISTORY_LINE_EXCERPT_MAX,
    MAX_HISTORY_LINE_EXCERPT_MAX, DEF_HISTORY_LINE_EXCERPT_MAX);
  FGrpLocale.Caption := TrText('Prefs.Section.Locale');
  FLblLocaleMode.Caption := TrText('Prefs.LocaleMode');
  FLblLocaleDate.Caption := TrText('Prefs.Locale.DateOrder');
  FLblLocaleHint.Caption := TrText('Prefs.Locale.Hint');
  FLblLocaleHint.Tag := 1;
  FCboLocaleMode.Items.BeginUpdate;
  try
    FCboLocaleMode.Items.Clear;
    FCboLocaleMode.Items.Add(TrText('Prefs.LocaleMode.FollowWindows'));
    FCboLocaleMode.Items.Add(TrText('Prefs.LocaleMode.FollowUI'));
    FCboLocaleMode.Items.Add(TrText('Prefs.LocaleMode.Custom'));
  finally
    FCboLocaleMode.Items.EndUpdate;
  end;
  FCboLocaleDate.Items.BeginUpdate;
  try
    FCboLocaleDate.Items.Clear;
    for I := Low(cAppLocaleDatePatterns) to High(cAppLocaleDatePatterns) do
      FCboLocaleDate.Items.Add(cAppLocaleDatePatterns[I]);
  finally
    FCboLocaleDate.Items.EndUpdate;
  end;
  FGrpDisplay.Caption := TrText('Prefs.Section.Display');
  FLblUIScale.Caption := TrText('Prefs.DefaultUIScalePPI');
  FLblUIScaleHint.Caption := Format(TrText('Prefs.DefaultUIScalePPIHint'),
    [MIN_UI_SCALE_PPI, MAX_UI_SCALE_PPI]);
  FChkShowWorkflowWizard.Caption := TrText('WorkflowWizard.Pref.Show');
  FChkShowLogSeverity.Caption := Tr('Log.SeverityHighlight', 'Highlight log severity');
  FChkShowJsonPreview.Caption := Tr('Log.JsonPreview', 'JSON preview (read-only)');
  FChkAskBeforeOpen.Caption := TrText('Prefs.AskBeforeOpen');
  FChkAskCloud.Caption := TrText('Prefs.AskCloudDownload');
  FChkControlHints.Caption := TrText('Prefs.ShowControlHints');
  FChkWordWrap.Caption := TrText('Prefs.WordWrap');
  FChkAssistant.Caption := TrText('Prefs.ShowAssistant');
  FChkLogToFile.Caption := TrText('FMx.Log') + ': ' + TrText('FMx.LogToFile') + ' (' +
    ExtractFileName(TAppLog.FilePath) + ')';
  FChkLineHints.Caption := TrText('Prefs.ShowLineHints');
  FBtnShowWorkflowWizardNow.Caption := TrText('WorkflowWizard.ShowNow');
  FGrpAiCert.Caption := TrText('Prefs.Section.AiCert');
  FLblAiServerUrl.Caption := TrText('Prefs.AiServerUrl');
  FLblAiServerUrlHint.Caption := TrText('Prefs.AiServerUrlHint');
  FLblAiServerModel.Caption := TrText('Prefs.AiServerModel');
  FLblAiServerModelHint.Caption := TrText('Prefs.AiServerModelHint');
  { The dialog is left-to-right; without this the address splits an Arabic/Hebrew sentence. }
  if IsRtlLanguage(GetCurrentLanguage) then
  begin
    FLblAiServerUrl.BiDiMode := bdRightToLeftReadingOnly;
    FLblAiServerUrlHint.BiDiMode := bdRightToLeftReadingOnly;
    FLblAiServerModel.BiDiMode := bdRightToLeftReadingOnly;
    FLblAiServerModelHint.BiDiMode := bdRightToLeftReadingOnly;
  end;
  FChkAiIgnoreCertCn.Caption := TrText('Prefs.AiIgnoreCertCn');
  FLblAiIgnoreCertCnHint.Caption := TrText('Prefs.AiIgnoreCertCnHint');
  FLblAiIgnoreCertCnHint.Tag := 1;
  FGrpAgent.Caption := TrText('Prefs.Section.Agent');
  FLblAgentSecs.Caption := TrText('Prefs.AgentDecisionSeconds');
  FLblAgentSecsHint.Caption := RangeHint(MIN_AGENT_DECISION_SECONDS,
    MAX_AGENT_DECISION_SECONDS, DEF_AGENT_DECISION_SECONDS);
  FLblAgentSample.Caption := WithDefault(TrText('Prefs.AgentSampleLines'), DEF_AGENT_SAMPLE_LINES);
  FLblAgentSampleHint.Caption := RangeHint(MIN_AGENT_SAMPLE_LINES,
    MAX_AGENT_SAMPLE_LINES, DEF_AGENT_SAMPLE_LINES);
  FLblPythonMacroSample.Caption := WithDefault(
    TrText('Prefs.PythonMacroSampleLines'), DEF_PYTHON_MACRO_SAMPLE_LINES);
  FLblPythonMacroSampleHint.Caption :=
    TrText('Prefs.PythonMacroSampleLinesHint') + ' ' +
    RangeHint(MIN_PYTHON_MACRO_SAMPLE_LINES, MAX_PYTHON_MACRO_SAMPLE_LINES,
      DEF_PYTHON_MACRO_SAMPLE_LINES);
  FLblAgentMaxFiles.Caption := WithDefault(TrText('Prefs.AgentMaxFiles'), AGENT_DEF_MAX_FILES);
  FLblAgentMaxFilesHint.Caption := RangeHint(AGENT_MIN_MAX_FILES, AGENT_MAX_MAX_FILES,
    AGENT_DEF_MAX_FILES);
  FLblAgentMaxReadLines.Caption := WithDefault(TrText('Prefs.AgentMaxReadLines'),
    AGENT_DEF_MAX_READ_LINES);
  FLblAgentMaxReadLinesHint.Caption := RangeHint(AGENT_MIN_MAX_READ_LINES,
    AGENT_MAX_MAX_READ_LINES, AGENT_DEF_MAX_READ_LINES);
  FLblAgentMaxSearchHits.Caption := WithDefault(TrText('Prefs.AgentMaxSearchHits'),
    AGENT_DEF_MAX_SEARCH_HITS);
  FLblAgentMaxSearchHitsHint.Caption := RangeHint(AGENT_MIN_MAX_SEARCH_HITS,
    AGENT_MAX_MAX_SEARCH_HITS, AGENT_DEF_MAX_SEARCH_HITS);
  FLblAgentSampleWarn.Caption := TrText('Prefs.AgentLargeFileSampleHint');
  FLblAgentSampleWarn.Tag := 1;
  FGrpSelLines.Caption := TrText('Prefs.Section.SelLines');
  FLblSelLinesMax.Caption := WithDefault(TrText('MultiEdit.PrefOtherActions'), DEF_SELECTED_LINES_ACTION_MAX);
  FLblSelLinesMaxHint.Caption := RangeHint(MIN_SELECTED_LINES_ACTION_MAX,
    MAX_SELECTED_LINES_ACTION_MAX, DEF_SELECTED_LINES_ACTION_MAX);
  FLblEditMax.Caption := WithDefault(TrText('MultiEdit.PrefMaxLines'), DEF_EDIT_MAX_LINES);
  FLblEditMaxHint.Caption := RangeHint(MIN_EDIT_MAX_LINES, MAX_EDIT_MAX_LINES, DEF_EDIT_MAX_LINES);
  FLblAnonMax.Caption := WithDefault(TrText('Prefs.AnonymizeMaxLines'), DEF_ANONYMIZE_MAX_LINES);
  FLblAnonMaxHint.Caption := RangeHint(MIN_ANONYMIZE_MAX_LINES,
    MAX_ANONYMIZE_MAX_LINES, DEF_ANONYMIZE_MAX_LINES);
  FLblMergeMax.Caption := WithDefault(TrText('Prefs.MergeMaxLines'), DEF_MERGE_MAX_LINES);
  FLblMergeMaxHint.Caption := RangeHint(MIN_MERGE_MAX_LINES,
    MAX_MERGE_MAX_LINES, DEF_MERGE_MAX_LINES);
  FLblTranslateMax.Caption := WithDefault(TrText('Prefs.TranslateMaxLines'), DEF_TRANSLATE_MAX_LINES);
  FLblTranslateMaxHint.Caption := RangeHint(MIN_TRANSLATE_MAX_LINES,
    MAX_TRANSLATE_MAX_LINES, DEF_TRANSLATE_MAX_LINES);
  FGrpMore.Caption := TrText('Prefs.Section.MoreLimits');
  FLblExportClip.Caption := WithDefault(TrText('Prefs.ExportClipboardMaxLines'), DEF_EXPORT_CLIPBOARD_MAX_LINES);
  FLblExportClipHint.Caption := RangeHint(MIN_EXPORT_CLIPBOARD_MAX_LINES,
    MAX_EXPORT_CLIPBOARD_MAX_LINES, DEF_EXPORT_CLIPBOARD_MAX_LINES);
  FLblExportFile.Caption := WithDefault(TrText('Prefs.ExportFileMaxLines'), DEF_EXPORT_FILE_MAX_LINES);
  FLblExportFileHint.Caption := RangeHint(MIN_EXPORT_FILE_MAX_LINES,
    MAX_EXPORT_FILE_MAX_LINES, DEF_EXPORT_FILE_MAX_LINES);
  FLblInsertMax.Caption := WithDefault(TrText('Prefs.InsertMaxLines'), DEF_INSERT_MAX_LINES);
  FLblInsertMaxHint.Caption := RangeHint(MIN_INSERT_MAX_LINES,
    MAX_INSERT_MAX_LINES, DEF_INSERT_MAX_LINES);
  FLblSplitFiles.Caption := WithDefault(TrText('Prefs.SplitFilesMax'), DEF_SPLIT_FILES_MAX);
  FLblSplitFilesHint.Caption := RangeHint(MIN_SPLIT_FILES_MAX,
    MAX_SPLIT_FILES_MAX, DEF_SPLIT_FILES_MAX);
  FLblSplitParts.Caption := WithDefault(TrText('Prefs.SplitPartsMax'), DEF_SPLIT_PARTS_MAX);
  FLblSplitPartsHint.Caption := RangeHint(MIN_SPLIT_PARTS_MAX,
    MAX_SPLIT_PARTS_MAX, DEF_SPLIT_PARTS_MAX);
  FBtnReset.Caption := TrText('Prefs.ResetDefaults');
  FBtnOK.Caption := TrText('OK');
  FBtnCancel.Caption := TrText('Cancel');
  LayoutAfterI18n;
end;

procedure TfrmUserPrefs.SyncLocaleCustomEnabled;
begin
  FCboLocaleDate.Enabled := FCboLocaleMode.ItemIndex = Ord(almCustom);
  FLblLocaleDate.Enabled := FCboLocaleDate.Enabled;
end;

procedure TfrmUserPrefs.RefreshLocalePreview;
var
  Mode: TAppLocaleMode;
  Pat: string;
  P: TAppLocaleProfile;
  SampleNum: string;
  FS: TFormatSettings;
begin
  if FCboLocaleMode.ItemIndex < 0 then
    Mode := almFollowWindows
  else
    Mode := TAppLocaleMode(FCboLocaleMode.ItemIndex);
  if FCboLocaleDate.ItemIndex >= 0 then
    Pat := FCboLocaleDate.Items[FCboLocaleDate.ItemIndex]
  else
    Pat := cAppLocaleDatePatterns[0];
  case Mode of
    almFollowUILanguage: P := DefaultLocaleProfileForLanguage(GetCurrentLanguage);
    almCustom: P := CustomLocaleProfile(Pat);
  else
    P := WindowsLocaleProfile;
  end;
  FS := FormatSettings;
  FS.ShortDateFormat := P.ShortDateFormat;
  FS.DateSeparator := P.DateSeparator;
  FS.DecimalSeparator := P.DecimalSeparator;
  FS.ThousandSeparator := P.ThousandSeparator;
  if FS.ThousandSeparator = FS.DecimalSeparator then
    if FS.DecimalSeparator = ',' then
      FS.ThousandSeparator := '.'
    else
      FS.ThousandSeparator := ',';
  SampleNum := FormatFloat('#,##0', 165062, FS);
  FLblLocalePreview.Caption := Format(TrText('Prefs.Locale.Preview'),
    [FormatDateTime(P.ShortDateFormat, Date, FS) + '  '#$00B7'  ' + SampleNum]);
end;

procedure TfrmUserPrefs.LocaleControlsChanged(Sender: TObject);
begin
  SyncLocaleCustomEnabled;
  RefreshLocalePreview;
end;

procedure TfrmUserPrefs.LoadFromPrefs;
var
  V: TUserPrefValues;
  P: TAgentPrefs;
  I: Integer;
begin
  FLoadingPrefs := True;
  try
  V := GetUserPrefValues;
  FEdtFilterMru.Text := IntToStr(V.FilterRecentMax);
  FEdtAssistMru.Text := IntToStr(V.AssistantRecentMax);
  FEdtTabsMru.Text := IntToStr(V.OpenTabsMruMax);
  FEdtHintDelay.Text := IntToStr(V.LineHintShowDelayMs);
  FEdtHintChars.Text := IntToStr(V.LineHintMaxChars);
  FEdtHintLines.Text := IntToStr(V.LineHintMaxLines);
  FEdtHistExcerpt.Text := IntToStr(V.HistoryLineExcerptMax);
  FCboLocaleMode.ItemIndex := Ord(V.LocaleMode);
  FCboLocaleDate.ItemIndex := 0;
  for I := 0 to FCboLocaleDate.Items.Count - 1 do
    if SameText(FCboLocaleDate.Items[I], V.LocaleCustomShortDate) then
    begin
      FCboLocaleDate.ItemIndex := I;
      Break;
    end;
  SyncLocaleCustomEnabled;
  RefreshLocalePreview;
  FEdtUIScale.Text := IntToStr(V.DefaultUIScalePPI);
  FChkShowWorkflowWizard.Checked := V.ShowWorkflowWizard;
  FChkShowLogSeverity.Checked := V.ShowLogSeverity;
  FChkShowJsonPreview.Checked := V.ShowJsonPreview;
  FChkAskBeforeOpen.Checked := V.AskBeforeOpen;
  FChkAskCloud.Checked := V.AskCloudDownload;
  FChkControlHints.Checked := V.ShowControlHints;
  FChkWordWrap.Checked := V.WordWrap;
  FChkAssistant.Checked := V.ShowAssistant;
  FChkLogToFile.Checked := V.LogToFile;
  FChkLineHints.Checked := V.ShowLineHints;
  FEdtAiServerUrl.Text := V.AiServerUrl;
  FEdtAiServerModel.Text := V.AiServerModel;
  FChkAiIgnoreCertCn.Checked := V.AiIgnoreCertCnInvalid;
  FEdtAgentSecs.Text := IntToStr(V.AgentDecisionSeconds);
  FEdtAgentSample.Text := IntToStr(V.AgentSampleLines);
  FEdtPythonMacroSample.Text := IntToStr(V.PythonMacroSampleLines);
  P := LoadAgentPrefs;
  FEdtAgentMaxFiles.Text := IntToStr(P.MaxFiles);
  FEdtAgentMaxReadLines.Text := IntToStr(P.MaxReadLines);
  FEdtAgentMaxSearchHits.Text := IntToStr(P.MaxSearchHits);
  FEdtSelLinesMax.Text := IntToStr(V.SelectedLinesActionMax);
  FEdtEditMax.Text := IntToStr(V.EditMaxLines);
  FEdtAnonMax.Text := IntToStr(V.AnonymizeMaxLines);
  FEdtMergeMax.Text := IntToStr(V.MergeMaxLines);
  FEdtTranslateMax.Text := IntToStr(V.TranslateMaxLines);
  FEdtExportClip.Text := IntToStr(V.ExportClipboardMaxLines);
  FEdtExportFile.Text := IntToStr(V.ExportFileMaxLines);
  FEdtInsertMax.Text := IntToStr(V.InsertMaxLines);
  FEdtSplitFiles.Text := IntToStr(V.SplitFilesMax);
  FEdtSplitParts.Text := IntToStr(V.SplitPartsMax);
  finally
    FLoadingPrefs := False;
  end;
end;

{ Strict: digits only, never blank. On any problem the default goes back into the field
  and the dialog stays open, so the user sees the value that will be saved. }
function ParseStrictField(Edt: TEdit; AMin, AMax, ADefault: Integer; const ALabel: string;
  out AValue: Integer): Boolean;
var
  S, Msg: string;
  I, N: Integer;
begin
  Result := False;
  AValue := ADefault;
  S := Trim(Edt.Text);
  Msg := '';
  N := -1;
  if S = '' then
    Msg := Format(TrText('Prefs.EmptyValue'), [ALabel])
  else
  begin
    for I := 1 to Length(S) do
      if not CharInSet(S[I], ['0'..'9']) then
      begin
        Msg := Format(TrText('Prefs.InvalidNumber'), [ALabel]);
        Break;
      end;
    if Msg = '' then
    begin
      N := StrToIntDef(S, -1);
      if (N < AMin) or (N > AMax) then
        Msg := Format(TrText('Prefs.OutOfRange'), [ALabel, AMin, AMax]);
    end;
  end;
  if Msg <> '' then
  begin
    FastFileMessageBox(Msg + #13#10#13#10 + Format(TrText('Prefs.DefaultRestored'), [ADefault]),
      APPLICATION_NAME, MB_OK or MB_ICONWARNING);
    Edt.Text := IntToStr(ADefault);
    if Edt.CanFocus then
    begin
      Edt.SetFocus;
      Edt.SelectAll;
    end;
    Exit;
  end;
  AValue := N;
  Result := True;
end;

function ParseField(Edt: TEdit; AMin, AMax, ADefault: Integer; const ALabel: string;
  out AValue: Integer): Boolean;
var
  N: Integer;
  S: string;
begin
  Result := False;
  S := Trim(Edt.Text);
  if S = '' then
  begin
    AValue := ADefault;
    Result := True;
    Exit;
  end;
  N := StrToIntDef(S, -MaxInt);
  if N = -MaxInt then
  begin
    FastFileMessageBox(Format(TrText('Prefs.InvalidNumber'), [ALabel]),
      APPLICATION_NAME, MB_OK or MB_ICONWARNING);
    if Edt.CanFocus then Edt.SetFocus;
    Exit;
  end;
  if (N < AMin) or (N > AMax) then
  begin
    FastFileMessageBox(Format(TrText('Prefs.OutOfRange'), [ALabel, AMin, AMax]),
      APPLICATION_NAME, MB_OK or MB_ICONWARNING);
    if Edt.CanFocus then Edt.SetFocus;
    Exit;
  end;
  AValue := N;
  Result := True;
end;

{ Blank is fine: FastFile gateway. Plain http outside this PC needs a confirmation, once. }
function TfrmUserPrefs.CheckAiServerUrl(const AUrl: string): Boolean;
var
  Server: TFastFileAIServer;
begin
  Result := AUrl = '';
  if Result then Exit;
  if not FastFileAIParseServerUrl(AUrl, Server) then
    FastFileMessageBox(Format(TrText('AI.ServerUrlInvalid'), [AUrl]),
      APPLICATION_NAME, MB_OK or MB_ICONWARNING)
  else
    Result := Server.Secure or Server.Loopback or
      (AUrl = GetUserPrefValues.AiServerUrl) or
      (MessageDlg(TrText('Prefs.AiServerHttpConfirm'), mtWarning, [mbYes, mbNo], 0) = mrYes);
  if not Result and FEdtAiServerUrl.CanFocus then
    FEdtAiServerUrl.SetFocus;
end;

function TfrmUserPrefs.CollectToPrefs: Boolean;
var
  V: TUserPrefValues;
  MaxFiles, MaxReadLines, MaxSearchHits: Integer;
begin
  Result := False;
  if not ParseField(FEdtFilterMru, MIN_FILTER_RECENT_MAX, MAX_FILTER_RECENT_MAX,
    DEF_FILTER_RECENT_MAX, TrText('Prefs.FilterRecentMax'), V.FilterRecentMax) then Exit;
  if not ParseField(FEdtAssistMru, MIN_ASSISTANT_RECENT_MAX, MAX_ASSISTANT_RECENT_MAX,
    DEF_ASSISTANT_RECENT_MAX, TrText('Prefs.AssistantRecentMax'), V.AssistantRecentMax) then Exit;
  if not ParseField(FEdtTabsMru, MIN_OPEN_TABS_MRU_MAX, MAX_OPEN_TABS_MRU_MAX,
    DEF_OPEN_TABS_MRU_MAX, TrText('Prefs.OpenTabsMruMax'), V.OpenTabsMruMax) then Exit;
  if not ParseField(FEdtHintDelay, MIN_LINE_HINT_SHOW_DELAY_MS, MAX_LINE_HINT_SHOW_DELAY_MS,
    DEF_LINE_HINT_SHOW_DELAY_MS, TrText('Prefs.LineHintShowDelayMs'), V.LineHintShowDelayMs) then Exit;
  if not ParseField(FEdtHintChars, MIN_LINE_HINT_MAX_CHARS, MAX_LINE_HINT_MAX_CHARS,
    DEF_LINE_HINT_MAX_CHARS, TrText('Prefs.LineHintMaxChars'), V.LineHintMaxChars) then Exit;
  if not ParseField(FEdtHintLines, MIN_LINE_HINT_MAX_LINES, MAX_LINE_HINT_MAX_LINES,
    DEF_LINE_HINT_MAX_LINES, TrText('Prefs.LineHintMaxLines'), V.LineHintMaxLines) then Exit;
  if not ParseField(FEdtHistExcerpt, MIN_HISTORY_LINE_EXCERPT_MAX, MAX_HISTORY_LINE_EXCERPT_MAX,
    DEF_HISTORY_LINE_EXCERPT_MAX, TrText('Prefs.HistoryLineExcerptMax'), V.HistoryLineExcerptMax) then Exit;
  if FCboLocaleMode.ItemIndex < 0 then
    V.LocaleMode := almFollowWindows
  else
    V.LocaleMode := TAppLocaleMode(FCboLocaleMode.ItemIndex);
  if FCboLocaleDate.ItemIndex >= 0 then
    V.LocaleCustomShortDate := FCboLocaleDate.Items[FCboLocaleDate.ItemIndex]
  else
    V.LocaleCustomShortDate := cAppLocaleDatePatterns[0];
  { 0 = Windows DPI, otherwise MIN_UI_SCALE_PPI..MAX_UI_SCALE_PPI. }
  if not ParseField(FEdtUIScale, 0, MAX_UI_SCALE_PPI,
    DEF_UI_SCALE_PPI, TrText('Prefs.DefaultUIScalePPI'), V.DefaultUIScalePPI) then Exit;
  V.ShowWorkflowWizard := FChkShowWorkflowWizard.Checked;
  V.ShowLogSeverity := FChkShowLogSeverity.Checked;
  V.ShowJsonPreview := FChkShowJsonPreview.Checked;
  V.AskBeforeOpen := FChkAskBeforeOpen.Checked;
  V.AskCloudDownload := FChkAskCloud.Checked;
  V.ShowControlHints := FChkControlHints.Checked;
  V.WordWrap := FChkWordWrap.Checked;
  V.ShowAssistant := FChkAssistant.Checked;
  V.LogToFile := FChkLogToFile.Checked;
  V.ShowLineHints := FChkLineHints.Checked;
  V.AiIgnoreCertCnInvalid := FChkAiIgnoreCertCn.Checked;
  V.AiServerUrl := Trim(FEdtAiServerUrl.Text);
  V.AiServerModel := Trim(FEdtAiServerModel.Text);
  if not CheckAiServerUrl(V.AiServerUrl) then Exit;
  if (V.DefaultUIScalePPI > 0) and (V.DefaultUIScalePPI < MIN_UI_SCALE_PPI) then
  begin
    MessageDlg(Format(TrText('Prefs.OutOfRange'),
      [TrText('Prefs.DefaultUIScalePPI'), MIN_UI_SCALE_PPI, MAX_UI_SCALE_PPI]), mtError, [mbOK], 0);
    if FEdtUIScale.CanFocus then FEdtUIScale.SetFocus;
    Exit;
  end;
  if not ParseStrictField(FEdtAgentSecs, MIN_AGENT_DECISION_SECONDS, MAX_AGENT_DECISION_SECONDS,
    DEF_AGENT_DECISION_SECONDS, TrText('Prefs.AgentDecisionSeconds'), V.AgentDecisionSeconds) then Exit;
  if not ParseStrictField(FEdtAgentSample, MIN_AGENT_SAMPLE_LINES, MAX_AGENT_SAMPLE_LINES,
    DEF_AGENT_SAMPLE_LINES, TrText('Prefs.AgentSampleLines'), V.AgentSampleLines) then Exit;
  if not ParseStrictField(FEdtPythonMacroSample, MIN_PYTHON_MACRO_SAMPLE_LINES,
    MAX_PYTHON_MACRO_SAMPLE_LINES, DEF_PYTHON_MACRO_SAMPLE_LINES,
    TrText('Prefs.PythonMacroSampleLines'), V.PythonMacroSampleLines) then Exit;
  if not ParseStrictField(FEdtAgentMaxFiles, AGENT_MIN_MAX_FILES, AGENT_MAX_MAX_FILES,
    AGENT_DEF_MAX_FILES, TrText('Prefs.AgentMaxFiles'), MaxFiles) then Exit;
  if not ParseStrictField(FEdtAgentMaxReadLines, AGENT_MIN_MAX_READ_LINES, AGENT_MAX_MAX_READ_LINES,
    AGENT_DEF_MAX_READ_LINES, TrText('Prefs.AgentMaxReadLines'), MaxReadLines) then Exit;
  if not ParseStrictField(FEdtAgentMaxSearchHits, AGENT_MIN_MAX_SEARCH_HITS, AGENT_MAX_MAX_SEARCH_HITS,
    AGENT_DEF_MAX_SEARCH_HITS, TrText('Prefs.AgentMaxSearchHits'), MaxSearchHits) then Exit;
  if not ParseStrictField(FEdtSelLinesMax, MIN_SELECTED_LINES_ACTION_MAX, MAX_SELECTED_LINES_ACTION_MAX,
    DEF_SELECTED_LINES_ACTION_MAX, TrText('MultiEdit.PrefOtherActions'), V.SelectedLinesActionMax) then Exit;
  if not ParseStrictField(FEdtEditMax, MIN_EDIT_MAX_LINES, MAX_EDIT_MAX_LINES,
    DEF_EDIT_MAX_LINES, TrText('MultiEdit.PrefMaxLines'), V.EditMaxLines) then Exit;
  if not ParseStrictField(FEdtAnonMax, MIN_ANONYMIZE_MAX_LINES, MAX_ANONYMIZE_MAX_LINES,
    DEF_ANONYMIZE_MAX_LINES, TrText('Prefs.AnonymizeMaxLines'), V.AnonymizeMaxLines) then Exit;
  if not ParseStrictField(FEdtMergeMax, MIN_MERGE_MAX_LINES, MAX_MERGE_MAX_LINES,
    DEF_MERGE_MAX_LINES, TrText('Prefs.MergeMaxLines'), V.MergeMaxLines) then Exit;
  if not ParseStrictField(FEdtTranslateMax, MIN_TRANSLATE_MAX_LINES, MAX_TRANSLATE_MAX_LINES,
    DEF_TRANSLATE_MAX_LINES, TrText('Prefs.TranslateMaxLines'), V.TranslateMaxLines) then Exit;
  if not ParseStrictField(FEdtExportClip, MIN_EXPORT_CLIPBOARD_MAX_LINES, MAX_EXPORT_CLIPBOARD_MAX_LINES,
    DEF_EXPORT_CLIPBOARD_MAX_LINES, TrText('Prefs.ExportClipboardMaxLines'), V.ExportClipboardMaxLines) then Exit;
  if not ParseStrictField(FEdtExportFile, MIN_EXPORT_FILE_MAX_LINES, MAX_EXPORT_FILE_MAX_LINES,
    DEF_EXPORT_FILE_MAX_LINES, TrText('Prefs.ExportFileMaxLines'), V.ExportFileMaxLines) then Exit;
  if not ParseStrictField(FEdtInsertMax, MIN_INSERT_MAX_LINES, MAX_INSERT_MAX_LINES,
    DEF_INSERT_MAX_LINES, TrText('Prefs.InsertMaxLines'), V.InsertMaxLines) then Exit;
  if not ParseStrictField(FEdtSplitFiles, MIN_SPLIT_FILES_MAX, MAX_SPLIT_FILES_MAX,
    DEF_SPLIT_FILES_MAX, TrText('Prefs.SplitFilesMax'), V.SplitFilesMax) then Exit;
  if not ParseStrictField(FEdtSplitParts, MIN_SPLIT_PARTS_MAX, MAX_SPLIT_PARTS_MAX,
    DEF_SPLIT_PARTS_MAX, TrText('Prefs.SplitPartsMax'), V.SplitPartsMax) then Exit;
  SetUserPrefValues(V);
  SaveAgentScanCaps(MaxFiles, MaxReadLines, MaxSearchHits);
  Result := True;
end;

procedure TfrmUserPrefs.MouseWheelHandler(var Message: TMessage);
var
  Pt: TPoint;
  Lines, Step, Delta: Integer;

  function ComboDropped(ACombo: TComboBox): Boolean;
  begin
    Result := Assigned(ACombo) and ACombo.HandleAllocated and
      (SendMessage(ACombo.Handle, CB_GETDROPPEDSTATE, 0, 0) <> 0);
  end;

begin
  { VCL forwards WM_MOUSEWHEEL to the form as TCMMouseWheel. }
  if ComboDropped(FCboLocaleMode) or ComboDropped(FCboLocaleDate) then
  begin
    inherited MouseWheelHandler(Message);
    Exit;
  end;
  if Assigned(FScroll) and FScroll.HandleAllocated and GetCursorPos(Pt) and
     HandleAllocated and PtInRect(ClientRect, ScreenToClient(Pt)) then
  begin
    Lines := Mouse.WheelScrollLines;
    if (Lines < 1) or (DWORD(Lines) = WHEEL_PAGESCROLL) then
      Lines := 3;
    Delta := TCMMouseWheel(Message).WheelDelta;
    Step := Delta * Lines * 24 div WHEEL_DELTA;
    if Step <> 0 then
      FScroll.VertScrollBar.Position := FScroll.VertScrollBar.Position - Step;
    Message.Result := 1;
    Exit;
  end;
  inherited MouseWheelHandler(Message);
end;

procedure TfrmUserPrefs.btnResetClick(Sender: TObject);
var
  Saved: TUserPrefValues;
  Url, Model: string;
begin
  { Only fills the fields; OK applies them. The AI server stays: resetting it here would
    send the next request to the FastFile gateway. }
  Saved := GetUserPrefValues;
  Url := FEdtAiServerUrl.Text;
  Model := FEdtAiServerModel.Text;
  ResetUserPrefsToDefaults;
  try
    LoadFromPrefs;
  finally
    SetUserPrefValues(Saved);
  end;
  FEdtAiServerUrl.Text := Url;
  FEdtAiServerModel.Text := Model;
  FEdtAgentMaxFiles.Text := IntToStr(AGENT_DEF_MAX_FILES);
  FEdtAgentMaxReadLines.Text := IntToStr(AGENT_DEF_MAX_READ_LINES);
  FEdtAgentMaxSearchHits.Text := IntToStr(AGENT_DEF_MAX_SEARCH_HITS);
end;

procedure TfrmUserPrefs.btnOKClick(Sender: TObject);
begin
  if CollectToPrefs then
    ModalResult := mrOk;
end;

procedure TfrmUserPrefs.btnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TfrmUserPrefs.btnShowWorkflowWizardNowClick(Sender: TObject);
begin
  FShowWorkflowWizardNow := True;
  FChkShowWorkflowWizard.Checked := True;
  btnOKClick(Sender);
end;

procedure TfrmUserPrefs.chkAiIgnoreCertCnClick(Sender: TObject);
begin
  if FLoadingPrefs then Exit;
  if not FChkAiIgnoreCertCn.Checked then Exit;
  if MessageDlg(TrText('Prefs.AiIgnoreCertCnConfirm'), mtWarning, [mbYes, mbNo], 0) <> mrYes then
    FChkAiIgnoreCertCn.Checked := False;
end;

class function TfrmUserPrefs.Execute(
  out AShowWorkflowWizardNow: Boolean): Boolean;
var
  Frm: TfrmUserPrefs;
begin
  AShowWorkflowWizardNow := False;
  Frm := TfrmUserPrefs.CreateNew(nil);
  try
    Frm.BuildUi;
    Frm.ApplyI18n;
    Frm.LoadFromPrefs;
    Result := Frm.ShowModal = mrOk;
    if Result then
      AShowWorkflowWizardNow := Frm.FShowWorkflowWizardNow;
  finally
    Frm.Free;
  end;
end;

end.
