program SettingsPathTest;

{ Preferencias ao lado do programa (FastFileSettingsPath): o arquivo que uma versao antiga deixou
  em fastfile_temp e' trazido com o conteudo. Mexe nos arquivos ao lado do .exe: rodar em uma
  pasta so' dele. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, Vcl.Forms,
  uFastFilePaths, uDiffMergePanel, uToolTabUi, uFilePartsTabs;

var
  Checks, Fails: Integer;
  NewDir, OldDir: string;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

procedure Put(const APath, AText: string);
begin
  TFile.WriteAllText(APath, AText, TEncoding.UTF8);
end;

procedure TestPath;
var
  H: THandle;
begin
  Check('none: beside the program', FastFileSettingsPath('a.ini') = NewDir + 'a.ini');
  Check('none: nothing created', not FileExists(NewDir + 'a.ini'));
  Put(OldDir + 'a.ini', 'old');
  Check('old: moved', FastFileSettingsPath('a.ini') = NewDir + 'a.ini');
  Check('old: content', TFile.ReadAllText(NewDir + 'a.ini') = 'old');
  Check('old: gone', not FileExists(OldDir + 'a.ini'));
  Put(OldDir + 'a.ini', 'older');
  Check('both: the new one', FastFileSettingsPath('a.ini') = NewDir + 'a.ini');
  Check('both: kept', TFile.ReadAllText(NewDir + 'a.ini') = 'old');
  { Preso por outro programa: continua valendo onde esta', e vem na proxima vez. }
  Put(OldDir + 'b.ini', 'busy');
  H := CreateFile(PChar(OldDir + 'b.ini'), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Check('busy: stays', FastFileSettingsPath('b.ini') = OldDir + 'b.ini');
  CloseHandle(H);
  Check('busy: moved later', FastFileSettingsPath('b.ini') = NewDir + 'b.ini');
end;

procedure TestScreens;
var
  F: TForm;
  P: TDiffMergePanel;
  T: TToolTabForm;
begin
  Put(OldDir + 'DiffMerge.ini', '[Diff]'#13#10'ReviewSave=0'#13#10);
  F := TForm.CreateNew(nil);
  try
    P := TDiffMergePanel.Create(F);
    P.Parent := F;
    Check('FastMerge: old choice kept', not P.ReviewSave);
    Check('FastMerge: moved', FileExists(NewDir + 'DiffMerge.ini') and not FileExists(OldDir + 'DiffMerge.ini'));
    P.StopAll;
  finally
    F.Free;
  end;
  Put(OldDir + 'ToolTabs.ini', '[Split]'#13#10'Rule=1'#13#10'Parts=7'#13#10);
  F := TForm.CreateNew(nil);
  T := TSplitPartsTab.CreateTool(F);
  try
    Check('Split: moved', FileExists(NewDir + 'ToolTabs.ini') and not FileExists(OldDir + 'ToolTabs.ini'));
    T.RememberOptions;
    Check('Split: old choice kept and saved', Pos('Parts=7', TFile.ReadAllText(NewDir + 'ToolTabs.ini')) > 0);
    Check('Split: not in the old folder', not FileExists(OldDir + 'ToolTabs.ini'));
  finally
    F.Free;
  end;
end;

begin
  Application.Initialize;
  NewDir := ExtractFilePath(ParamStr(0));
  OldDir := EnsureFastFileTempDir;
  try
    TestPath;
    TestScreens;
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION ', E.ClassName, ' ', E.Message);
      Inc(Fails);
    end;
  end;
  Writeln(Format('SettingsPathTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
