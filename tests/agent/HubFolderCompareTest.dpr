program HubFolderCompareTest;

{ Folder comparison in AI diagnosis: side-by-side inventory, no AI.
  Writes sample folders under %TEMP% and removes them at the end. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes,
  uAgentFolderCompare, uAgentPrefs, uAgentHubModel, uAgentHub, uUserPrefs, uI18n;

var
  Checks, Fails: Integer;
  Root, LeftDir, RightDir: string;

procedure Check(const Name: string; Value: Boolean);
begin
  Inc(Checks);
  if not Value then
  begin
    Inc(Fails);
    Writeln('FAIL: ', Name);
  end;
end;

procedure CheckInt(const Name: string; Got, Expected: Int64);
begin
  Check(Format('%s: got %d, expected %d', [Name, Got, Expected]), Got = Expected);
end;

procedure Put(const APath, AText: string);
var
  F: TFileStream;
  B: TBytes;
begin
  ForceDirectories(ExtractFilePath(APath));
  F := TFileStream.Create(APath, fmCreate);
  try
    B := TEncoding.ASCII.GetBytes(AText);
    if Length(B) > 0 then
      F.WriteBuffer(B[0], Length(B));
  finally
    F.Free;
  end;
end;

procedure RemoveTree(const ADir: string);
var
  SR: TSearchRec;
  P: string;
begin
  if FindFirst(IncludeTrailingPathDelimiter(ADir) + '*', faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      P := IncludeTrailingPathDelimiter(ADir) + SR.Name;
      if (SR.Attr and faDirectory) <> 0 then
        RemoveTree(P)
      else
        DeleteFile(P);
    until FindNext(SR) <> 0;
  finally
    FindClose(SR);
  end;
  RemoveDir(ADir);
end;

procedure RelPathChecks;
begin
  Check('relative nested',
    FolderCompareRelPath('C:\a', 'C:\a\sub\f.txt') = 'sub\f.txt');
  Check('relative same case ignored',
    SameText(FolderCompareRelPath('C:\A', 'c:\a\X.LOG'), 'X.LOG'));
end;

procedure CompareChecks;
var
  Roots: TStringList;
  Cmp: TFolderCompareResult;
  Prefs: TAgentPrefs;
  Flag: Integer;
  Why: string;
  Left, Right: string;
begin
  Roots := TStringList.Create;
  Cmp := TFolderCompareResult.Create;
  try
    Prefs := DefaultAgentPrefs;
    Prefs.Mask := '*.*';
    Flag := 0;
    Check('one folder is refused', not FolderCompareRootsOk(Roots, Left, Right, Why));
    Check('need two key', Why = 'Hub.Compare.NeedTwo');

    Roots.Add(LeftDir);
    Roots.Add(RightDir);
    Check('two folders accepted', FolderCompareRootsOk(Roots, Left, Right, Why));
    Check('compare runs', AgentFolderCompare(Roots, Prefs, @Flag, Cmp, nil, Why));
    CheckInt('left files', Cmp.LeftFiles, 4);
    CheckInt('right files', Cmp.RightFiles, 4);
    CheckInt('only left', Cmp.OnlyLeft.Count, 1);
    CheckInt('only right', Cmp.OnlyRight.Count, 1);
    CheckInt('diff size', Cmp.DiffSize.Count, 1);
    CheckInt('same size', Cmp.SameSize, 2);
    Check('not identical', not Cmp.Identical);
    if Cmp.OnlyLeft.Count = 1 then
      Check('only left path', Cmp.OnlyLeft[0].RelPath = 'only-left.log');
    if Cmp.OnlyRight.Count = 1 then
      Check('only right path', Cmp.OnlyRight[0].RelPath = 'only-right.log');
    if Cmp.DiffSize.Count = 1 then
    begin
      Check('diff path', Cmp.DiffSize[0].RelPath = 'changed.txt');
      Check('diff left size', Cmp.DiffSize[0].LeftBytes = 4);
      Check('diff right size', Cmp.DiffSize[0].RightBytes = 8);
    end;
    Check('nested same size', Cmp.SameSize = 2);

    Prefs.MaxFiles := 2;
    Check('truncated compare', AgentFolderCompare(Roots, Prefs, @Flag, Cmp, nil, Why));
    Check('left truncated', Cmp.LeftTruncated);
    Check('right truncated', Cmp.RightTruncated);
    Check('truncated is not identical', not Cmp.Identical);
  finally
    Cmp.Free;
    Roots.Free;
  end;
end;

procedure DiagnosisChecks;
var
  Roots: TStringList;
  Rep: THubReport;
  Opt: THubRunOptions;
  V: TUserPrefValues;
  Flag: Integer;
begin
  Roots := TStringList.Create;
  Rep := THubReport.Create;
  try
    V := GetUserPrefValues;
    V.AiServerUrl := 'http://127.0.0.1:1/should-not-be-called';
    V.AiServerModel := '';
    SetUserPrefValues(V);
    Roots.Add(LeftDir);
    Roots.Add(RightDir);
    Opt := DefaultHubRunOptions;
    Opt.Prefs := DefaultAgentPrefs;
    Opt.Prefs.Mask := '*.*';
    Opt.Request := '';
    Opt.CompareFolders := True;
    Flag := 0;
    Check('hub compare runs without AI', AgentHubRun(Roots, Opt, @Flag, nil, Rep));
    Check('no AI executive text', Pos(TrText('Hub.Compare.NoAI'), Rep.Markdown) > 0);
    Check('totals in the report',
      Pos(Format(TrText('Hub.Compare.Totals'), [1, 1, 2, 1]), Rep.Markdown) > 0);
    Check('extension row', Pos('.txt', Rep.Markdown) > 0);
    Check('only left listed', Pos('only-left.log', Rep.Markdown) > 0);
    Check('only right listed', Pos('only-right.log', Rep.Markdown) > 0);
    Check('size diff listed', Pos('changed.txt', Rep.Markdown) > 0);
    Check('findings present', Rep.Findings.Count >= 3);
    if Rep.Findings.Count >= 1 then
    begin
      Check('finding id', Copy(Rep.Findings[0].Id, 1, 4) = 'CMP-');
      Check('finding opens a file', Rep.Findings[0].Evidence.FilePath <> '');
    end;
    Check('inventory is the comparison', Rep.InventorySection = Rep.CompareSection);

    Roots.Clear;
    Roots.Add(LeftDir);
    Check('one folder fails', not AgentHubRun(Roots, Opt, @Flag, nil, Rep));
    Check('need two in the report', Pos(TrText('Hub.Compare.NeedTwo'), Rep.Markdown) > 0);
  finally
    Rep.Free;
    Roots.Free;
  end;
end;

begin
  Root := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) +
    'ff_foldercmp_' + IntToStr(Random(1000000));
  LeftDir := Root + '\left';
  RightDir := Root + '\right';
  ForceDirectories(LeftDir + '\sub');
  ForceDirectories(RightDir + '\sub');
  try
    Put(LeftDir + '\same.txt', 'AAAA');
    Put(RightDir + '\same.txt', 'AAAA');
    Put(LeftDir + '\changed.txt', 'AAAA');
    Put(RightDir + '\changed.txt', 'BBBBBBBB');
    Put(LeftDir + '\only-left.log', 'left');
    Put(RightDir + '\only-right.log', 'right');
    Put(LeftDir + '\sub\keep.csv', 'a,b');
    Put(RightDir + '\sub\keep.csv', 'a,b');
    RelPathChecks;
    CompareChecks;
    DiagnosisChecks;
  except
    on E: Exception do
      Check(E.ClassName + ': ' + E.Message, False);
  end;
  RemoveTree(Root);
  Writeln(Format('HubFolderCompareTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
