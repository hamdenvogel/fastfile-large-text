@echo off
call "%ProgramFiles(x86)%\Embarcadero\Studio\21.0\bin\rsvars.bat"
if errorlevel 1 exit /b 1
cd /d "%~dp0"
if not exist dcu mkdir dcu
set S=..\..\src;..\..\src\FastMM4-master;..\..\src\FastCode.Libraries-0.6.4;..\..\..\acnt_reg;..\..\..\Findfile
set NS=Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell;System;Xml;Data;Datasnap;Web;Soap;Winapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu LanguageTests.dpr
if errorlevel 1 exit /b 1
LanguageTests.exe "%~dp0..\.."
if errorlevel 1 exit /b 1
del LanguageTests.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\NewLanguagesTest.dpr
if errorlevel 1 exit /b 1
NewLanguagesTest.exe
if errorlevel 1 exit /b 1
del NewLanguagesTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\EncodingTest.dpr
if errorlevel 1 exit /b 1
EncodingTest.exe
if errorlevel 1 exit /b 1
del EncodingTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\ConvertBatchTest.dpr
if errorlevel 1 exit /b 1
ConvertBatchTest.exe
if errorlevel 1 exit /b 1
del ConvertBatchTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\HubContinueTest.dpr
if errorlevel 1 exit /b 1
HubContinueTest.exe
if errorlevel 1 exit /b 1
del HubContinueTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\AiServerTest.dpr
if errorlevel 1 exit /b 1
AiServerTest.exe
if errorlevel 1 exit /b 1
del AiServerTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\HubLogScanTest.dpr
if errorlevel 1 exit /b 1
HubLogScanTest.exe
if errorlevel 1 exit /b 1
del HubLogScanTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\HubPrivacyScanTest.dpr
if errorlevel 1 exit /b 1
HubPrivacyScanTest.exe
if errorlevel 1 exit /b 1
del HubPrivacyScanTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\HubFolderCompareTest.dpr
if errorlevel 1 exit /b 1
HubFolderCompareTest.exe
if errorlevel 1 exit /b 1
del HubFolderCompareTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\HubResumeTest.dpr
if errorlevel 1 exit /b 1
HubResumeTest.exe
if errorlevel 1 exit /b 1
del HubResumeTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\AgentSqlJoinTest.dpr
if errorlevel 1 exit /b 1
AgentSqlJoinTest.exe
if errorlevel 1 exit /b 1
del AgentSqlJoinTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\AgentPauseTest.dpr
if errorlevel 1 exit /b 1
AgentPauseTest.exe
if errorlevel 1 exit /b 1
del AgentPauseTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\AgentBigWriteTest.dpr
if errorlevel 1 exit /b 1
AgentBigWriteTest.exe
if errorlevel 1 exit /b 1
del AgentBigWriteTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\AgentLineIndexTest.dpr
if errorlevel 1 exit /b 1
AgentLineIndexTest.exe
if errorlevel 1 exit /b 1
del AgentLineIndexTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\AgentStaleIndexTest.dpr
if errorlevel 1 exit /b 1
AgentStaleIndexTest.exe
if errorlevel 1 exit /b 1
del AgentStaleIndexTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\FastEditGrowTest.dpr
if errorlevel 1 exit /b 1
FastEditGrowTest.exe
if errorlevel 1 exit /b 1
del FastEditGrowTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\LongLineScanTest.dpr
if errorlevel 1 exit /b 1
LongLineScanTest.exe
if errorlevel 1 exit /b 1
del LongLineScanTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\BlockReaderTest.dpr
if errorlevel 1 exit /b 1
BlockReaderTest.exe
if errorlevel 1 exit /b 1
del BlockReaderTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\BlockScanTest.dpr
if errorlevel 1 exit /b 1
BlockScanTest.exe
if errorlevel 1 exit /b 1
del BlockScanTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\BlockTotalsTest.dpr
if errorlevel 1 exit /b 1
BlockTotalsTest.exe
if errorlevel 1 exit /b 1
del BlockTotalsTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\SqlBlockTest.dpr
if errorlevel 1 exit /b 1
SqlBlockTest.exe
if errorlevel 1 exit /b 1
del SqlBlockTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\MacroRecipeTest.dpr
if errorlevel 1 exit /b 1
MacroRecipeTest.exe
if errorlevel 1 exit /b 1
del MacroRecipeTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\MacroRunTest.dpr
if errorlevel 1 exit /b 1
MacroRunTest.exe
if errorlevel 1 exit /b 1
del MacroRunTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\HugeDiffTest.dpr
if errorlevel 1 exit /b 1
HugeDiffTest.exe
if errorlevel 1 exit /b 1
del HugeDiffTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\DiffPanelTest.dpr
if errorlevel 1 exit /b 1
DiffPanelTest.exe
if errorlevel 1 exit /b 1
del DiffPanelTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\MainToolbarTest.dpr
if errorlevel 1 exit /b 1
MainToolbarTest.exe
if errorlevel 1 exit /b 1
del MainToolbarTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\LineEditorBreaksTest.dpr
if errorlevel 1 exit /b 1
LineEditorBreaksTest.exe
if errorlevel 1 exit /b 1
del LineEditorBreaksTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\SplitLineTest.dpr
if errorlevel 1 exit /b 1
SplitLineTest.exe
if errorlevel 1 exit /b 1
del SplitLineTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\MultiEditTest.dpr
if errorlevel 1 exit /b 1
MultiEditTest.exe
if errorlevel 1 exit /b 1
del MultiEditTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\OccurrenceScanTest.dpr
if errorlevel 1 exit /b 1
OccurrenceScanTest.exe
if errorlevel 1 exit /b 1
del OccurrenceScanTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\WrapRowsTest.dpr
if errorlevel 1 exit /b 1
WrapRowsTest.exe
if errorlevel 1 exit /b 1
del WrapRowsTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\RewriteTest.dpr
if errorlevel 1 exit /b 1
RewriteTest.exe
if errorlevel 1 exit /b 1
del RewriteTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\BigFileWriteTest.dpr
if errorlevel 1 exit /b 1
BigFileWriteTest.exe
if errorlevel 1 exit /b 1
del BigFileWriteTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\BigFileToolsTest.dpr
if errorlevel 1 exit /b 1
BigFileToolsTest.exe
if errorlevel 1 exit /b 1
del BigFileToolsTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\FilePartsTest.dpr
if errorlevel 1 exit /b 1
FilePartsTest.exe
if errorlevel 1 exit /b 1
del FilePartsTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\ToolTabsTest.dpr
if errorlevel 1 exit /b 1
ToolTabsTest.exe
if errorlevel 1 exit /b 1
del ToolTabsTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\OpenFileFlowTest.dpr
if errorlevel 1 exit /b 1
OpenFileFlowTest.exe
if errorlevel 1 exit /b 1
del OpenFileFlowTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\MruFileTest.dpr
if errorlevel 1 exit /b 1
MruFileTest.exe
if errorlevel 1 exit /b 1
del MruFileTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\AppLogTest.dpr
if errorlevel 1 exit /b 1
AppLogTest.exe
if errorlevel 1 exit /b 1
del AppLogTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\CloudFilesTest.dpr
if errorlevel 1 exit /b 1
CloudFilesTest.exe
if errorlevel 1 exit /b 1
del CloudFilesTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\HintCardTest.dpr
if errorlevel 1 exit /b 1
HintCardTest.exe
if errorlevel 1 exit /b 1
del HintCardTest.exe
dcc64 -B -Q -NS%NS% -U%S% -I%S% -R%S% -E. -NUdcu ..\agent\SettingsPathTest.dpr
if errorlevel 1 exit /b 1
rem Mexe nos arquivos ao lado do .exe: roda em uma pasta so dele.
if exist "%TEMP%\fastfile_settings_test" rd /s /q "%TEMP%\fastfile_settings_test"
mkdir "%TEMP%\fastfile_settings_test"
move /y SettingsPathTest.exe "%TEMP%\fastfile_settings_test\" >nul
"%TEMP%\fastfile_settings_test\SettingsPathTest.exe"
if errorlevel 1 exit /b 1
rd /s /q "%TEMP%\fastfile_settings_test"
python ..\agent\test_script_engine.py
if errorlevel 1 exit /b 1
python -m unittest discover -s . -p test_extra_i18n.py
if errorlevel 1 exit /b 1
