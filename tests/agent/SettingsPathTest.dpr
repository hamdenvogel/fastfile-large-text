program SettingsPathTest;

{ Preferencias, sessoes salvas, historico, .delta e arquivos comparados ao lado do programa (FastFileSettingsPath): o arquivo que uma versao antiga deixou
  em fastfile_temp e' trazido com o conteudo. Mexe nos arquivos ao lado do .exe: rodar em uma
  pasta so' dele. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, Vcl.Forms,
  UnConsts, uFastFilePaths, uFileSessionHistory, uDiffVersions, uDiffMergePanel, uToolTabUi, uFilePartsTabs;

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

procedure TestSessions;
var
  I: Integer;
  H: THandle;
  Kept: string;

  function S(const AName: string): string;
  begin
    Result := NewDir + 'fastfile_sessions\' + AName + '.ffsession';
  end;

begin
  Check('session, none: new folder', FastFileSessionPath('x.txt') = S('x.txt'));
  Check('session, none: not created', not FileExists(S('x.txt')));
  { Nome com pontos, espacos e letras de outros alfabetos. }
  for I := 1 to 300 do Put(OldDir + Format('C__a b.part%d.csv.ffsession', [I]), IntToStr(I));
  Kept := 'C__' + #$65E5#$672C + '_' + #$05E9#$05DC + '_' + #$00E7 + '.txt';
  Put(OldDir + Kept + '.ffsession', 'text');
  { Sessao nos dois lugares: vale a nova, e a antiga nao se perde. }
  Put(OldDir + 'both.ffsession', 'old');
  Put(S('both'), 'new');
  { Outros arquivos da pasta ficam. }
  Put(OldDir + 'x.ffckpt', 'index');
  Put(OldDir + 'busy.ffsession', 'busy');
  Put(OldDir + 'ToolTabs.ini', 'tabs');
  H := CreateFile(PChar(OldDir + 'busy.ffsession'), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  I := FastFileMoveKeptFilesOutOfTemp;
  Check('startup: moved ' + IntToStr(I), I = 301);
  Check('startup: busy stays', FastFileSessionPath('busy') = OldDir + 'busy.ffsession');
  CloseHandle(H);
  Check('startup: content', TFile.ReadAllText(S('C__a b.part300.csv')) = '300');
  Check('startup: other alphabets', TFile.ReadAllText(S(Kept)) = 'text');
  Check('startup: both', (TFile.ReadAllText(FastFileSessionPath('both')) = 'new') and
    (TFile.ReadAllText(OldDir + 'both.ffsession') = 'old'));
  Check('startup: index stays', FileExists(OldDir + 'x.ffckpt'));
  Check('startup: preferences', TFile.ReadAllText(NewDir + 'ToolTabs.ini') = 'tabs');
  Check('again: only the busy one', FastFileMoveKeptFilesOutOfTemp = 1);
  Check('again: content', TFile.ReadAllText(S('busy')) = 'busy');
  TFile.Delete(NewDir + 'ToolTabs.ini');
end;

procedure TestHistory;
var
  H: THandle;
  O, N, J, D: string;
begin
  D := NewDir + 'b.txt';
  Put(D, 'data');
  O := OldDir + 'FastFileSessionHistory\';
  N := NewDir + 'FastFileSessionHistory\';
  J := ExtractFileName(FFHistoryJournalPath(D));
  Check('history, none: new folder', FFHistoryJournalPath(D) = N + J);
  Check('history, none: old not created', not DirectoryExists(O));
  TDirectory.Delete(N, True);
  ForceDirectories(O);
  Put(O + J, 'old journal');
  Put(O + 'mru_hidden.txt', 'hidden');
  { Um arquivo preso: a pasta inteira continua valendo onde esta', sem dividir o historico. }
  H := CreateFile(PChar(O + J), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  FastFileMoveKeptFilesOutOfTemp;
  Check('history, busy: stays whole', (FFHistoryJournalPath(D) = O + J) and
    FileExists(O + 'mru_hidden.txt') and not DirectoryExists(N));
  CloseHandle(H);
  Check('history, busy: same folder until the next start', FFHistoryJournalPath(D) = O + J);
  FastFileMoveKeptFilesOutOfTemp;
  FFHistoryAppendLineOp(D, 'UPD', 1, 'x', 'y');
  Check('history: moved', FileExists(N + J) and FileExists(N + 'mru_hidden.txt') and not DirectoryExists(O));
  Check('history: old events first', Pos('old journal', TFile.ReadAllText(N + J)) = 1);
  Check('history: new event after', Pos('UPD', TFile.ReadAllText(N + J)) > 0);
  { Uma versao antiga rodou de novo: o que so' existe la' vem, o repetido fica onde esta'. }
  ForceDirectories(O);
  Put(O + 'ffhist_1_other.log', 'other');
  Put(O + 'mru_hidden.txt', 'again');
  FastFileMoveKeptFilesOutOfTemp;
  Check('history, both: missing one came', TFile.ReadAllText(N + 'ffhist_1_other.log') = 'other');
  Check('history, both: nothing lost', (TFile.ReadAllText(N + 'mru_hidden.txt') = 'hidden') and
    (TFile.ReadAllText(O + 'mru_hidden.txt') = 'again'));
  TFile.Delete(O + 'mru_hidden.txt');
  FastFileMoveKeptFilesOutOfTemp;
  Check('history: empty old folder removed', not DirectoryExists(O));

  N := NewDir + 'fastfile_deltas\';
  Check('delta, none', FastFileDeltaPath('C:\a\b.part1.csv') = N + 'b.part1.delta');
  Put(OldDir + 'b.part1.delta', '1: x');
  Put(OldDir + 'c.delta', '2: y');
  Check('delta: moved by use', FastFileDeltaPath('C:\a\b.part1.csv') = N + 'b.part1.delta');
  Check('delta: startup', FastFileMoveKeptFilesOutOfTemp = 1);
  Check('delta: content', (TFile.ReadAllText(N + 'b.part1.delta') = '1: x') and
    (TFile.ReadAllText(N + 'c.delta') = '2: y') and not FileExists(OldDir + 'c.delta'));
end;

procedure TestPairs;
var
  L: TStringList;
  A, B, C, N, O: string;
begin
  A := NewDir + 'a.csv';
  B := NewDir + #$65E5#$672C + '.csv';
  C := NewDir + 'c.csv';
  Put(A, '1');
  Put(B, '1');
  Put(C, '1');
  N := NewDir + 'DiffPairs.txt';
  O := OldDir + 'DiffPairs.txt';
  L := TStringList.Create;
  try
    Put(O, A + #9 + B + #13#10);
    DiffPairsOf(A, L);
    Check('pairs: old list kept', (L.Count = 1) and SameText(L[0], B));
    Check('pairs: moved', FileExists(N) and not FileExists(O));
    DiffPairAdd(A, C);
    DiffPairsOf(A, L);
    Check('pairs: old and new', (L.Count = 2) and SameText(L[0], C) and SameText(L[1], B));
    Check('pairs: not in the old folder', not FileExists(O));
    { As duas existem: vale a nova, e limpar nao traz a antiga de volta. }
    Put(O, B + #9 + C + #13#10);
    DiffPairsOf(B, L);
    Check('pairs, both: the new one', (L.Count = 1) and SameText(L[0], A));
    DiffPairsClear;
    DiffPairsOf(B, L);
    Check('pairs: cleared for good', (L.Count = 0) and not FileExists(N) and not FileExists(O));
    Put(O, A + #9 + B + #13#10);
    FastFileMoveKeptFilesOutOfTemp;
    Check('pairs: startup', FileExists(N) and not FileExists(O));
  finally
    L.Free;
  end;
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
    TestSessions;
    TestHistory;
    TestPairs;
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
