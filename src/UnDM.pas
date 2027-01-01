unit UnDM;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, sSkinManager, sStoreUtils,
  DB, DBClient, UnUtils, UnConsts;

type
  TDataModule1 = class(TDataModule)
    sSkinManager1: TsSkinManager;
    clFiles: TClientDataSet;
    clFilesID: TIntegerField;
    clFilesFilename: TStringField;
    clFilesFileSize: TStringField;
    clFilesSourceLine: TStringField;
    clFilesTargetLine: TStringField;
    clFilesExclude: TClientDataSet;
    clFolders: TClientDataSet;
    clFoldersFolder: TStringField;
    clFilesExcludeFile: TStringField;
    clFilesExcludeStatus: TBooleanField;
    clFilesExcludeFileExclude: TStringField;
    procedure DataModuleCreate(Sender: TObject);
    procedure LoadInternalConfigs;
  end;

var
  DataModule1: TDataModule1;
  { Arquivos que faltavam e nao puderam ser criados; a janela principal avisa. }
  SettingsNotRestored: string;

implementation

{$R *.DFM}
{$R folders.res}

uses
  uAppLog, uAppErrors, uI18n;

function SkinsFolderReady(const SkinsDir: string): Boolean;
var
  SR: TSearchRec;
begin
  Result := False;
  if not DirectoryExists(SkinsDir) then
    Exit;
  if FindFirst(IncludeTrailingPathDelimiter(SkinsDir) + '*.asz', faAnyFile, SR) = 0 then
  begin
    Result := True;
    SysUtils.FindClose(SR);
  end;
end;

procedure TDataModule1.DataModuleCreate(Sender: TObject);
begin
  LoadInternalConfigs;
end;

procedure TDataModule1.LoadInternalConfigs;
var
  Dir, IniName: string;

  { Um arquivo que falta volta com o conteudo padrao, que esta' no programa. Uma falha (pasta sem
    permissao de gravacao, por exemplo) nao impede os outros nem a abertura. }
  procedure Restore(const AResource, AFile: string);
  begin
    if FileExists(Dir + AFile) then Exit;
    try
      UnUtils.extractResource(AResource, Dir + AFile);
      TAppLog.Add('FastFile', AFile + ': ' + TrText('AppLog.HelpConfig'));
    except
      on E: Exception do
      begin
        UserErrorText(E, 'LoadInternalConfigs ' + AFile);
        if SettingsNotRestored <> '' then SettingsNotRestored := SettingsNotRestored + ', ';
        SettingsNotRestored := SettingsNotRestored + AFile;
      end;
    end;
  end;

begin
  Dir := ExtractFilePath(Application.ExeName);
  IniName := Dir + ASKIN_INI;
  Restore('FOLDERS', XMLFOLDERS);
  Restore('FILES', XMLFILES);
  Restore('SKINSINI', ASKIN_INI);
  try
    if not SkinsFolderReady(Dir + FOLDERSKIN) then
      UnUtils.ExtractDirResource('SKINS', Dir + FOLDERSKIN);
  except
    on E: Exception do TAppLog.Silent('LoadInternalConfigs skins', E);
  end;
  try
    if FileExists(IniName) then
      sStoreUtils.WriteIniStr('FastFile', 'SkinDirectory', Dir + FOLDERSKIN, IniName);  // Skin directory
  except
    on E: Exception do TAppLog.Silent('LoadInternalConfigs SkinDirectory', E);
  end;
  Restore('TEXTURE', TEXTURE);
  Restore('LOGO', LOGO);
end;

end.
