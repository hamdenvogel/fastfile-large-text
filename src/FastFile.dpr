program FastFile;

uses
  FastMM4 in 'FastMM4-master\FastMM4.pas',
{$IFDEF WIN64}
  { FastCode uses x86 assembly; Win64 builds use the Delphi RTL directly. }
{$ELSE}
  Fastcode in 'FastCode.Libraries-0.6.4\FastCode.pas',
{$ENDIF}
  Winapi.Windows,
  Forms,
  sDialogs,
  SysUtils,
  uFastFileAIClient in 'uFastFileAIClient.pas',
  uVBScriptRegex in 'uVBScriptRegex.pas',
  uFastFileAIScreenHelp in 'uFastFileAIScreenHelp.pas',
  uFastFileAIPythonMacroHelp in 'uFastFileAIPythonMacroHelp.pas',
  UnUtils in 'UnUtils.pas',
  uDiskSpaceCheck in 'uDiskSpaceCheck.pas',
  UnDM in 'UnDM.pas' {DataModule1: TDataModule},
  UnitPopupScaling in 'UnitPopupScaling.pas' {FormPopupScaling},
  UnSplash in 'UnSplash.pas' {frmSplash},
  UnFormAboutFF in 'UnFormAboutFF.pas' {frmAboutFF},
  unHardwareInformation in 'unHardwareInformation.pas',
  unSplitView in 'unSplitView.pas' {frmSplitView},
  MruHelper in 'MruHelper.pas',
  UnConsts in 'UnConsts.pas',
  uFileOpenPolicy in 'uFileOpenPolicy.pas',
  uPosBMH in 'uPosBMH.pas',
  uFastLineSearch in 'uFastLineSearch.pas',
  uLogSeverity in 'uLogSeverity.pas',
  uLogJsonPreview in 'uLogJsonPreview.pas',
  UnConsumerAI in 'UnConsumerAI.pas',
  UnConsumerDialog in 'UnConsumerDialog.pas',
  uTemporaryFileStream in 'uTemporaryFileStream.pas',
  uZeroScanBlockIndex in 'uZeroScanBlockIndex.pas',
  uLineIndexScan in 'uLineIndexScan.pas',
  uFastLineEdit in 'uFastLineEdit.pas',
  uSmoothLoading in 'uSmoothLoading.pas' {frmSmoothLoadingForm},
  uFfOverlayButton in 'uFfOverlayButton.pas',
  uFileParts in 'uFileParts.pas',
  uToolTabUi in 'uToolTabUi.pas',
  uFilePartsTabs in 'uFilePartsTabs.pas',
  uMergeLinesTab in 'uMergeLinesTab.pas',
  uFileSessionHistory in 'uFileSessionHistory.pas',
  uMruFileOps in 'uMruFileOps.pas',
  uMruFileChat in 'uMruFileChat.pas',
  uMruIconTip in 'uMruIconTip.pas',
  uHintCard in 'uHintCard.pas',
  uI18nHintCards in 'uI18nHintCards.pas',
  uLineDiffCore in 'uLineDiffCore.pas',
  uHistPagedPreview in 'uHistPagedPreview.pas',
  uHistChangedIndex in 'uHistChangedIndex.pas',
  uMergeApply in 'uMergeApply.pas',
  uHistLineDetailDlg in 'uHistLineDetailDlg.pas',
  uHugeDiff in 'uHugeDiff.pas',
  uDiffVersions in 'uDiffVersions.pas',
  uDiffMergeView in 'uDiffMergeView.pas',
  uDiffMergePanel in 'uDiffMergePanel.pas',
  uDiffRules in 'uDiffRules.pas',
  uDiffExport in 'uDiffExport.pas',
  uDiffLegend in 'uDiffLegend.pas',
  uDiffWatch in 'uDiffWatch.pas',
  uKeyDiff in 'uKeyDiff.pas',
  uSaveUndo in 'uSaveUndo.pas',
  uFastMergeLog in 'uFastMergeLog.pas',
  uAppLog in 'uAppLog.pas',
  uAppErrors in 'uAppErrors.pas',
  uInputGuard in 'uInputGuard.pas',
  uAsyncWork in 'uAsyncWork.pas',
  uI18n in 'uI18n.pas',
  uI18nAppLog in 'uI18nAppLog.pas',
  uI18nCloud in 'uI18nCloud.pas',
  uCloudFiles in 'uCloudFiles.pas',
  uCloudUi in 'uCloudUi.pas',
  uKeyDiffPanel in 'uKeyDiffPanel.pas',
  uPatchApply in 'uPatchApply.pas',
  uFastMergeDlgs in 'uFastMergeDlgs.pas',
  uI18nFastMerge in 'uI18nFastMerge.pas',
  uI18nFileFormat in 'uI18nFileFormat.pas',
  uI18nConvert in 'uI18nConvert.pas',
  uI18nSmallScreen in 'uI18nSmallScreen.pas',
  uI18nMultiEdit in 'uI18nMultiEdit.pas',
  uI18nMergeAlign in 'uI18nMergeAlign.pas',
  uI18nMergeFlow in 'uI18nMergeFlow.pas',
  uConvertBatch in 'uConvertBatch.pas',
  uConvertTab in 'uConvertTab.pas',
  uNewFileDlg in 'uNewFileDlg.pas',
  uPathEdit in 'uPathEdit.pas',
  uFastMergeUI in 'uFastMergeUI.pas',
  uMainToolbar in 'uMainToolbar.pas',
  uToolbarOrder in 'uToolbarOrder.pas',
  uWrapRows in 'uWrapRows.pas',
  uCompareMergeUI in 'uCompareMergeUI.pas' {frmCompareMerge},
  uLineLocator in 'uLineLocator.pas',
  uBlockLineScan in 'uBlockLineScan.pas',
  uBlockTotals in 'uBlockTotals.pas',
  uTailMacro in 'uTailMacro.pas',
  uTailExportDialog in 'uTailExportDialog.pas',
  uLineStats in 'uLineStats.pas',
  uEmEditorFeatures in 'uEmEditorFeatures.pas',
  uAnonymize in 'uAnonymize.pas',
  uAnonymizeDialog in 'uAnonymizeDialog.pas',
  uLineExtract in 'uLineExtract.pas',
  uLinesChangePreview in 'uLinesChangePreview.pas',
  uScriptRunPreview in 'uScriptRunPreview.pas',
  uSourceValidators in 'uSourceValidators.pas',
  uSourceCodeHelpDlg in 'uSourceCodeHelpDlg.pas',
  uAgentPrefs in 'uAgentPrefs.pas',
  uAgentProtocol in 'uAgentProtocol.pas',
  uAgentTools in 'uAgentTools.pas',
  uAgentPatch in 'uAgentPatch.pas',
  uAgentMatchIntent in 'uAgentMatchIntent.pas',
  uAgentSqlRow in 'uAgentSqlRow.pas',
  uAgentSql in 'uAgentSql.pas',
  uExportDoneDlg in 'uExportDoneDlg.pas',
  uAgentBridge in 'uAgentBridge.pas',
  uAICapabilitiesDlg in 'uAICapabilitiesDlg.pas',
  uAgentLoop in 'uAgentLoop.pas',
  uAgentTargets in 'uAgentTargets.pas',
  uAgentDescribe in 'uAgentDescribe.pas',
  uAgentActions in 'uAgentActions.pas',
  uAgentDecision in 'uAgentDecision.pas',
  uAgentWorkspace in 'uAgentWorkspace.pas',
  uAgentHubModel in 'uAgentHubModel.pas',
  uAgentDiscovery in 'uAgentDiscovery.pas',
  uAgentLogScan in 'uAgentLogScan.pas',
  uAgentPrivacyScan in 'uAgentPrivacyScan.pas',
  uAgentFolderCompare in 'uAgentFolderCompare.pas',
  uAgentHub in 'uAgentHub.pas',
  uAgentHubWorkspace in 'uAgentHubWorkspace.pas',
  uAgentRunHistory in 'uAgentRunHistory.pas',
  uAgentRunHistoryDlg in 'uAgentRunHistoryDlg.pas',
  uMacroRecipes in 'uMacroRecipes.pas',
  uMacroRecipesDlg in 'uMacroRecipesDlg.pas',
  uMacroRun in 'uMacroRun.pas',
  uSourceLabWorkspace in 'uSourceLabWorkspace.pas',
  uFolderPickDlg in 'uFolderPickDlg.pas',
  uFastFileAssistantHost in 'uFastFileAssistantHost.pas',
  uFastFileAssistantMap in 'uFastFileAssistantMap.pas',
  uFastFileAssistantRAG in 'uFastFileAssistantRAG.pas',
  uFastFileAssistantCatalog in 'uFastFileAssistantCatalog.pas',
  uFastFileAssistantIntent in 'uFastFileAssistantIntent.pas',
  uFastFileComposeExport in 'uFastFileComposeExport.pas',
  uFastFileNotice in 'uFastFileNotice.pas',
  uFastFileMsgDlg in 'uFastFileMsgDlg.pas',
  uBidiLayout in 'uBidiLayout.pas',
  uFastFileScale in 'uFastFileScale.pas',
  uFastFileFloatHost in 'uFastFileFloatHost.pas',
  uFastFileAssistant in 'uFastFileAssistant.pas',
  uAssistantPipelineStore in 'uAssistantPipelineStore.pas',
  uAssistantPostAction in 'uAssistantPostAction.pas',
  uFastFileExternalExe in 'uFastFileExternalExe.pas',
  uFileFormatConvert in 'uFileFormatConvert.pas',
  uEolPolicy in 'uEolPolicy.pas',
  uSoftPanelButtons in 'uSoftPanelButtons.pas',
  uFilterBar in 'uFilterBar.pas',
  uFindOccurrencesBar in 'uFindOccurrencesBar.pas',
  uBookmarkBar in 'uBookmarkBar.pas',
  uSearchCommands in 'uSearchCommands.pas',
  uDelimOrder in 'uDelimOrder.pas',
  uSearchCommandDialog in 'uSearchCommandDialog.pas',
  uMruFind in 'uMruFind.pas',
  uAppLocale in 'uAppLocale.pas',
  uUserPrefs in 'uUserPrefs.pas',
  uPrefsDialog in 'uPrefsDialog.pas',
  uFastFileAppGuard in 'uFastFileAppGuard.pas',
  uFastFileWatchdog in 'uFastFileWatchdog.pas',
  UnitPopupMruList in 'UnitPopupMruList.pas' {FormPopupMruList},
  MainUnit in 'MainUnit.pas' {frmMain};

const
  showDeveloperInfo: Boolean = True;
var
  //i: integer;
  Map: THandle;

{$R *.RES}
{$SetPEFlags $0020} // IMAGE_FILE_LARGE_ADDRESS_AWARE: allows 4 GB VA on 64-bit Windows (vs 2 GB default)
{$i sDefs.inc}

begin
  { Single instance per platform (Win32 and Win64 may run together).
    Use Local\ — Global\ needs SeCreateGlobalPrivilege and fails for normal
    users with CreateFileMapping=0 ("Error memory allocation."). }
{$IFDEF WIN64}
  Map := CreateFileMapping(INVALID_HANDLE_VALUE, nil, PAGE_READONLY, 0, 32,
    'Local\FastFile_SingleInstance_x64');
{$ELSE}
  Map := CreateFileMapping(INVALID_HANDLE_VALUE, nil, PAGE_READONLY, 0, 32,
    'Local\FastFile_SingleInstance_x86');
{$ENDIF}
  if Map = 0 then
  begin
    sShowMessage(UserOsErrorText(GetLastError, 'Single-instance lock'));
    Halt;
  end
  else if GetLastError = ERROR_ALREADY_EXISTS then
  begin
    sShowMessage(TrText('App.AlreadyRunning'));
    Halt;
  end; //End checking for one instance

  Application.Initialize;
  { Right-to-left UI languages (Arabic / Hebrew): text direction for every form. }
  BidiSyncApplication;
  FfInstallFormLayoutManager;
  InstallFastFileExceptionGuard;
  InstallFastFileWatchdog;
  try
    // DataModule with TsSkinManager component should be created first
    //  if LoadProfilerDll then
    //    ShowProfileForm;
  {$IFDEF D2007}
    {$IFDEF DEBUG}
    ReportMemoryLeaksOnShutdown := True;
    {$ENDIF}
    Application.MainFormOnTaskBar := True;
  {$ENDIF}
    //  acAllowLatestCommonDialogs := True;
    Application.Title := 'FastFile Professional';
    DataModule1 := TDataModule1.Create(Application);
    (*frmSplash := TfrmSplash.Create(Application);
    //frmSplash.lblInfo.Caption := UnUtils.LoadConfig(showDeveloperInfo);
    frmSplash.Show;
    // Here maybe placed any initialization or other code
    for i := 300 downto 1 do
    begin
      //fmSplash.sLabelFX2.Caption := 'This form will be shown for ' + IntToStr(i div 1000 + 1) + ' seconds...';
      Application.ProcessMessages;
      Sleep(1);
    end;  *)
    Application.CreateForm(TfrmMain, frmMain);
    FfFitFormToWorkArea(Application.MainForm);
  except
    on E: Exception do
    begin
      ReportFastFileException('Startup', E, True);
      Halt(1);
    end;
  end;
  try
    Application.Run;
  except
    on E: Exception do
      ReportFastFileException('Application.Run', E, True);
  end;
end.
