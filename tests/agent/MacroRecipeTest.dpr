program MacroRecipeTest;

{ Python macros kept as recipes: save, list, open, rename, delete, repeated and invalid names,
  damaged, edited and later-version files, folder without write access, and the warnings about
  personal data and paths. Works in a folder in %TEMP% and removes it at the end.
  "reopen <folder>" is the second process: it reads what the first one saved. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.IOUtils, Winapi.Windows,
  uMacroRecipes;

const
  CODE = 'import re'#13#10#13#10'def transform(line, ctx):'#13#10 +
    '    # acentuação, 日本語 e emoji 😀'#13#10'    return line.upper()'#13#10;

var
  Checks, Fails: Integer;
  Root, Dir: string;

procedure Check(const Name: string; Value: Boolean);
begin
  Inc(Checks);
  if not Value then
  begin
    Inc(Fails);
    Writeln('FAIL: ', Name);
  end;
end;

procedure CheckRes(const Name: string; Got, Expected: TMacroRecipeResult);
begin
  Check(Format('%s: got %d, expected %d', [Name, Ord(Got), Ord(Expected)]), Got = Expected);
end;

function Run(const ACmd: string): Cardinal;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  S: string;
begin
  Result := MaxInt;
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  S := ACmd;
  UniqueString(S);
  if not CreateProcess(nil, PChar(S), nil, nil, False, CREATE_NO_WINDOW, nil, nil, SI, PI) then Exit;
  WaitForSingleObject(PI.hProcess, 60000);
  GetExitCodeProcess(PI.hProcess, Result);
  CloseHandle(PI.hThread);
  CloseHandle(PI.hProcess);
end;

function List: TArray<TMacroRecipeInfo>;
var
  Err: string;
begin
  CheckRes('list', MacroRecipeList(Result, Err), mrrOk);
end;

function IdOf(const AName: string): string;
var
  I: TMacroRecipeInfo;
begin
  Result := '';
  for I in List do
    if I.Name = AName then
      Exit(I.Id);
end;

function StateOf(const AId: string): TMacroRecipeState;
var
  I: TMacroRecipeInfo;
begin
  Result := mrsOk;
  for I in List do
    if SameText(I.Id, AId) then
      Exit(I.State);
  Check('listed: ' + AId, False);
end;

function Save(const AName: string; const ACode: string = CODE; AReplace: Boolean = False): TMacroRecipeResult;
var
  Err: string;
begin
  Result := MacroRecipeSave(AName, ACode, AReplace, Err);
  if Result = mrrNoAccess then
    Check('access error has a message', Err <> '');
end;

function Text(const AName: string): string;
begin
  Result := TFile.ReadAllText(AName, TEncoding.UTF8);
end;

function Load(const AId: string; out ACode: string): TMacroRecipeResult;
var
  N: string;
begin
  Result := MacroRecipeLoad(AId, N, ACode);
  if Result <> mrrOk then
    Check('nothing handed out: ' + AId, (N = '') and (ACode = ''));
end;

procedure PutRaw(const AId, AText: string);
begin
  TFile.WriteAllBytes(Dir + AId, TEncoding.UTF8.GetBytes(AText));
end;

function Raw(const AId: string): string;
begin
  Result := TEncoding.UTF8.GetString(TFile.ReadAllBytes(Dir + AId));
end;

procedure TestBasic;
var
  C, N, Err, Id: string;
  L: TArray<TMacroRecipeInfo>;
begin
  Check('empty when the folder does not exist', Length(List) = 0);
  Check('listing does not create the folder', not DirectoryExists(Dir));
  CheckRes('save', Save('Upper case'), mrrOk);
  CheckRes('save trims', Save('  abc  '), mrrOk);
  L := List;
  Check('two recipes', Length(L) = 2);
  if Length(L) <> 2 then Exit;
  Check('sorted by name', (L[0].Name = 'abc') and (L[1].Name = 'Upper case'));
  Check('date', (Length(L[0].Created) = 19) and (L[0].Created[5] = '-') and (L[0].Created[14] = ':'));
  Id := L[1].Id;
  CheckRes('load', MacroRecipeLoad(Id, N, C), mrrOk);
  Check('same code', C = CODE);
  Check('same name', N = 'Upper case');
  Check('no temporary left', Length(TDirectory.GetFiles(Dir, '*.tmp')) = 0);
  Check('second process reads it', Run('"' + ParamStr(0) + '" reopen "' + Dir + '"') = 0);

  CheckRes('rename', MacroRecipeRename(Id, 'Maiúsculas', Err), mrrOk);
  CheckRes('load renamed', MacroRecipeLoad(Id, N, C), mrrOk);
  Check('renamed keeps the code', (N = 'Maiúsculas') and (C = CODE));
  CheckRes('rename only the case', MacroRecipeRename(Id, 'MAIÚSCULAS', Err), mrrOk);
  CheckRes('rename to a name in use', MacroRecipeRename(Id, 'ABC', Err), mrrDuplicate);
  CheckRes('rename to an invalid name', MacroRecipeRename(Id, '  ', Err), mrrBadName);
  Check('refused rename keeps the name', IdOf('MAIÚSCULAS') = Id);

  CheckRes('delete', MacroRecipeDelete(Id, Err), mrrOk);
  CheckRes('delete again', MacroRecipeDelete(Id, Err), mrrNotFound);
  CheckRes('load deleted', Load(Id, C), mrrNotFound);
  CheckRes('rename deleted', MacroRecipeRename(Id, 'x', Err), mrrNotFound);
  Check('one left', Length(List) = 1);
end;

procedure TestNames;
var
  C, Err, Id: string;
begin
  CheckRes('repeated name', Save('ABC', 'def transform(line, ctx):'#10'    return None'), mrrDuplicate);
  Id := IdOf('abc');
  CheckRes('first one untouched', Load(Id, C), mrrOk);
  Check('first code untouched', C = CODE);
  CheckRes('replace', Save('ABC', 'def transform(line, ctx):'#10'    return None', True), mrrOk);
  Check('replaced in place', (IdOf('ABC') = Id) and (Length(List) = 1));
  CheckRes('load replaced', Load(Id, C), mrrOk);
  Check('new code, CRLF', C = 'def transform(line, ctx):'#13#10'    return None');

  CheckRes('empty name', Save(''), mrrBadName);
  CheckRes('blank name', Save('   '), mrrBadName);
  CheckRes('line break in the name', Save('a'#13#10'version=9'), mrrBadName);
  CheckRes('long name', Save(StringOfChar('n', MACRO_RECIPE_MAX_NAME + 1)), mrrBadName);
  CheckRes('longest name', Save(StringOfChar('q', MACRO_RECIPE_MAX_NAME)), mrrOk);
  { Not valid as file names, fine as recipe names: they never become a path. }
  CheckRes('path as a name', Save('..\..\fora:*?"<>|.txt'), mrrOk);
  CheckRes('reserved name', Save('CON'), mrrOk);
  CheckRes('equal sign', Save('a=b [code]'), mrrOk);
  Check('they are all listed', (IdOf('..\..\fora:*?"<>|.txt') <> '') and (IdOf('CON') <> '') and
    (IdOf('a=b [code]') <> ''));
  Check('nothing outside the folder', Length(TDirectory.GetFiles(Root)) = 0);

  CheckRes('empty code', Save('v', ''), mrrNoCode);
  CheckRes('code without transform', Save('v', 'print(1)'), mrrNoCode);
  CheckRes('code too long', Save('v', 'def transform(line, ctx):' +
    StringOfChar(' ', MACRO_RECIPE_MAX_CODE)), mrrCodeTooLong);

  CheckRes('id outside the folder', Load('..\x' + MACRO_RECIPE_EXT, C), mrrNotFound);
  CheckRes('id of another type', MacroRecipeDelete('x.txt', Err), mrrNotFound);
  Check('suggested name', MacroRecipeSuggestName(' Troca'#13#10'; por ,'#9) = 'Troca  ; por ,');
  Check('suggested name limit', Length(MacroRecipeSuggestName(StringOfChar('z', 500))) =
    MACRO_RECIPE_MAX_NAME);
end;

procedure TestDamaged;
const
  BAD: array[0..5] of string = ('', 'not a recipe', 'FASTFILE-MACRO-RECIPE',
    'FASTFILE-MACRO-RECIPE'#13#10'version=1'#13#10'name=x'#13#10'[code]'#13#10'def transform(line, ctx): pass',
    'FASTFILE-MACRO-RECIPE'#13#10'version=abc'#13#10'[code]'#13#10, '[code]'#13#10'='#13#10#0#0);
var
  Good, Id, C, Err: string;
  I, Before: Integer;
  B: TBytes;
  L: TArray<TMacroRecipeInfo>;

  procedure Refused(const AName: string; AState: TMacroRecipeState; ARes: TMacroRecipeResult);
  begin
    Check(AName + ': state', StateOf(Id) = AState);
    CheckRes(AName + ': load', Load(Id, C), ARes);
    CheckRes(AName + ': rename', MacroRecipeRename(Id, 'other', Err), ARes);
  end;

begin
  CheckRes('base', Save('base'), mrrOk);
  Before := Length(List);
  Good := Raw(IdOf('base'));
  Id := 'macro_bad' + MACRO_RECIPE_EXT;
  for I := 0 to High(BAD) do
  begin
    PutRaw(Id, BAD[I]);
    Refused('damaged ' + IntToStr(I), mrsDamaged, mrrDamaged);
  end;
  PutRaw(Id, StringReplace(Good, 'line.upper()', 'open("x","w")', []));
  Refused('code edited outside', mrsDamaged, mrrDamaged);
  PutRaw(Id, StringReplace(Good, 'name=base', 'name=other', []));
  Refused('name edited outside', mrsDamaged, mrrDamaged);
  PutRaw(Id, Copy(Good, 1, Length(Good) - 10));
  Refused('cut', mrsDamaged, mrrDamaged);
  B := TEncoding.UTF8.GetBytes(Good);
  B[Length(B) - 5] := $FF;
  TFile.WriteAllBytes(Dir + Id, B);
  Refused('not UTF-8', mrsDamaged, mrrDamaged);
  SetLength(B, 5 * 1024 * 1024);
  TFile.WriteAllBytes(Dir + Id, B);
  Refused('huge file', mrsDamaged, mrrDamaged);
  { Only the line breaks changed: same recipe. }
  PutRaw(Id, StringReplace(StringReplace(Good, 'name=base', 'name=base', []), #13#10, #10, [rfReplaceAll]));
  CheckRes('LF file', Load(Id, C), mrrOk);
  Check('LF file code', C = CODE);

  PutRaw(Id, StringReplace(StringReplace(Good, 'version=1', 'version=3', []), 'name=base', 'name=future', []));
  Refused('later version', mrsNewer, mrrNewer);
  CheckRes('later version keeps its name', Save('Future'), mrrNewer);
  CheckRes('later version is not replaced', Save('Future', CODE, True), mrrNewer);
  L := List;
  Check('the others are still listed', Length(L) = Before + 1);
  Check('unusable goes last', L[High(L)].Id = Id);
  CheckRes('later version can be deleted', MacroRecipeDelete(Id, Err), mrrOk);
end;

procedure TestNoAccess;
var
  Id, C, Err, Blocked: string;
  H: THandle;
  N: Integer;
begin
  Id := IdOf('base');
  N := Length(List);

  H := CreateFile(PChar(Dir + Id), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);
  Check('locked: state', StateOf(Id) = mrsUnreadable);
  CheckRes('locked: load', Load(Id, C), mrrUnreadable);
  CheckRes('locked: delete', MacroRecipeDelete(Id, Err), mrrNoAccess);
  CloseHandle(H);
  CheckRes('unlocked', Load(Id, C), mrrOk);

  SetFileAttributes(PChar(Dir + Id), FILE_ATTRIBUTE_READONLY);
  CheckRes('read-only: replace', Save('base', 'def transform(line, ctx): pass', True), mrrNoAccess);
  CheckRes('read-only: rename', MacroRecipeRename(Id, 'moved', Err), mrrNoAccess);
  CheckRes('read-only: delete', MacroRecipeDelete(Id, Err), mrrNoAccess);
  CheckRes('read-only: still there', Load(Id, C), mrrOk);
  Check('read-only: same code', C = CODE);
  SetFileAttributes(PChar(Dir + Id), FILE_ATTRIBUTE_NORMAL);

  { Everyone: no new files in the folder. }
  Check('deny', Run('icacls.exe "' + ExcludeTrailingPathDelimiter(Dir) + '" /deny *S-1-1-0:(WD,AD)') = 0);
  try
    CheckRes('folder without write access: save', Save('denied'), mrrNoAccess);
    CheckRes('folder without write access: rename', MacroRecipeRename(Id, 'moved', Err), mrrNoAccess);
    Check('folder without write access: list', Length(List) = N);
    CheckRes('folder without write access: load', Load(Id, C), mrrOk);
  finally
    Check('restore', Run('icacls.exe "' + ExcludeTrailingPathDelimiter(Dir) + '" /reset') = 0);
  end;
  Check('no temporary left', Length(TDirectory.GetFiles(Dir, '*.tmp')) = 0);

  { Everyone: the folder cannot be listed. }
  Check('deny list', Run('icacls.exe "' + ExcludeTrailingPathDelimiter(Dir) + '" /deny *S-1-1-0:(RD)') = 0);
  try
    CheckRes('folder without read access: save', Save('denied'), mrrNoAccess);
  finally
    Check('restore list', Run('icacls.exe "' + ExcludeTrailingPathDelimiter(Dir) + '" /reset') = 0);
  end;

  { A file where the folder should be. }
  Blocked := Root + 'blocked';
  TFile.WriteAllText(Blocked, 'x');
  MacroRecipeUseDir(Blocked);
  CheckRes('folder cannot be created', Save('x'), mrrNoAccess);
  MacroRecipeUseDir(Dir);
  Check('back to normal', Length(List) = N);
end;

procedure TestWarnings;
begin
  Check('clean code', MacroRecipeCheckText(CODE, 'C:\dados\clientes.csv') = []);
  Check('e-mail', MacroRecipeCheckText('x = "maria@empresa.com.br"', '') = [mrwPersonalData]);
  Check('CPF', MacroRecipeCheckText('x = "529.982.247-25"', '') = [mrwPersonalData]);
  Check('Windows path', MacroRecipeCheckText('open(r"C:\dados\x.txt")', '') = [mrwFilePath]);
  Check('path with slashes', MacroRecipeCheckText('open("d:/dados/x.txt")', '') = [mrwFilePath]);
  Check('network path', MacroRecipeCheckText('open("\\\\srv01\\dados\\x")', '') = [mrwFilePath]);
  Check('raw network path', MacroRecipeCheckText('open(r"\\srv01\dados")', '') = [mrwFilePath]);
  Check('unix path', MacroRecipeCheckText('open("/home/ana/x")', '') = [mrwFilePath]);
  Check('name of the open file', MacroRecipeCheckText('# Clientes.CSV', 'C:\dados\clientes.csv') = [mrwFilePath]);
  Check('both', MacroRecipeCheckText('open("c:\\a") # a@b.com.br', '') = [mrwPersonalData, mrwFilePath]);
  Check('URL is not a path', MacroRecipeCheckText('x = "https://example.com/a"', '') = []);
  Check('regex is not a path', MacroRecipeCheckText('re.sub(r"\\d+\s", "", line)', '') = []);
end;

function Reopen: Integer;
var
  C: string;
begin
  MacroRecipeUseDir(ParamStr(2));
  Result := 1;
  if (Length(List) = 2) and (Load(IdOf('Upper case'), C) = mrrOk) and (C = CODE) and (Fails = 0) then
    Result := 0;
end;

procedure TestDescription;
var
  Id, N, D, C, Err, Raw: string;
begin
  CheckRes('save with description', MacroRecipeSave('desc', ' Conta por região'#13#10'e mês ', CODE, False, Err), mrrOk);
  Id := IdOf('desc');
  CheckRes('load with description', MacroRecipeLoad(Id, N, D, C), mrrOk);
  Check('description is one line', D = 'Conta por região  e mês');
  Check('code with description', C = CODE);
  Raw := Text(Dir + Id);
  Check('written as version 2', Pos('version=2', Raw) > 0);
  CheckRes('rename keeps description', MacroRecipeRename(Id, 'desc2', Err), mrrOk);
  CheckRes('load after rename', MacroRecipeLoad(Id, N, D, C), mrrOk);
  Check('description kept', (N = 'desc2') and (Pos('Conta', D) = 1));
  CheckRes('remove description', MacroRecipeSetDesc(Id, '  ', Err), mrrOk);
  Check('version 1 without description', Pos('version=1', Text(Dir + Id)) > 0);
  CheckRes('set description', MacroRecipeSetDesc(Id, StringOfChar('d', 999), Err), mrrOk);
  CheckRes('load long', MacroRecipeLoad(Id, N, D, C), mrrOk);
  Check('description limit', Length(D) = MACRO_RECIPE_MAX_DESC);
  Raw := Text(Dir + Id);
  TFile.WriteAllText(Dir + Id, StringReplace(Raw, 'description=dd', 'description=de', []), TEncoding.UTF8);
  CheckRes('edited description', MacroRecipeLoad(Id, N, D, C), mrrDamaged);
  TFile.WriteAllText(Dir + Id, StringReplace(Raw, 'version=2', 'version=1', []), TEncoding.UTF8);
  CheckRes('description in version 1', MacroRecipeLoad(Id, N, D, C), mrrDamaged);
  CheckRes('description of a damaged one', MacroRecipeSetDesc(Id, 'x', Err), mrrDamaged);
  CheckRes('description of nothing', MacroRecipeSetDesc('none.ffmacro', 'x', Err), mrrNotFound);
  CheckRes('drop', MacroRecipeDelete(Id, Err), mrrOk);
end;

procedure TestCopies;
var
  Id, Id2, N, D, C, Err, F: string;
  Before: Integer;
begin
  CheckRes('save', MacroRecipeSave('copy: a/b?', 'why', CODE, False, Err), mrrOk);
  Id := IdOf('copy: a/b?');
  CheckRes('duplicate', MacroRecipeDuplicate(Id, Id2, Err), mrrOk);
  CheckRes('load duplicate', MacroRecipeLoad(Id2, N, D, C), mrrOk);
  Check('duplicate content', (N = 'copy: a/b? (2)') and (D = 'why') and (C = CODE) and (Id2 <> Id));
  CheckRes('duplicate again', MacroRecipeDuplicate(Id, Id2, Err), mrrOk);
  Check('third name', IdOf('copy: a/b? (3)') = Id2);
  CheckRes('long name', Save(StringOfChar('w', MACRO_RECIPE_MAX_NAME)), mrrOk);
  CheckRes('duplicate long', MacroRecipeDuplicate(IdOf(StringOfChar('w', MACRO_RECIPE_MAX_NAME)), Id2, Err), mrrOk);
  Check('long name fits', IdOf(StringOfChar('w', MACRO_RECIPE_MAX_NAME - 4) + ' (2)') = Id2);
  CheckRes('duplicate nothing', MacroRecipeDuplicate('none.ffmacro', Id2, Err), mrrNotFound);

  Check('file name', MacroRecipeFileName('copy: a/b? .') = 'copy_ a_b_');
  Check('device name', MacroRecipeFileName('con') = 'macro_con');
  F := Root + 'out\' + MacroRecipeFileName('copy: a/b?') + MACRO_RECIPE_EXT;
  CheckRes('export', MacroRecipeExport(Id, F, Err), mrrOk);
  Check('exported file', FileExists(F));
  CheckRes('export nothing', MacroRecipeExport('none.ffmacro', F, Err), mrrNotFound);

  Before := Length(List);
  CheckRes('import known', MacroRecipeImport(F, Id2, Err), mrrDuplicate);
  Check('points to the saved one', Id2 = Id);
  Check('nothing added', Length(List) = Before);
  CheckRes('delete', MacroRecipeDelete(Id, Err), mrrOk);
  CheckRes('import', MacroRecipeImport(F, Id2, Err), mrrOk);
  CheckRes('load imported', MacroRecipeLoad(Id2, N, D, C), mrrOk);
  Check('imported content', (N = 'copy: a/b?') and (D = 'why') and (C = CODE));
  CheckRes('other code, same name', Save('copy: a/b?', CODE + '# 2', True), mrrOk);
  CheckRes('import beside it', MacroRecipeImport(F, Id2, Err), mrrOk);
  Check('gets a number', IdOf('copy: a/b? (4)') = Id2);

  Before := Length(List);
  C := Text(F);
  TFile.WriteAllText(F, StringReplace(C, 'upper', 'lower', []), TEncoding.UTF8);
  CheckRes('import edited', MacroRecipeImport(F, Id2, Err), mrrDamaged);
  TFile.WriteAllText(F, StringReplace(C, 'version=2', 'version=9', []), TEncoding.UTF8);
  CheckRes('import newer', MacroRecipeImport(F, Id2, Err), mrrNewer);
  TFile.WriteAllText(F, 'def transform(line, ctx): pass', TEncoding.UTF8);
  CheckRes('import a plain script', MacroRecipeImport(F, Id2, Err), mrrDamaged);
  CheckRes('import missing', MacroRecipeImport(Root + 'no.ffmacro', Id2, Err), mrrUnreadable);
  Check('refused ones add nothing', Length(List) = Before);
end;

begin
  if ParamStr(1) = 'reopen' then
    Halt(Reopen);
  Check('default folder is the user folder', SameText(MacroRecipeDir,
    IncludeTrailingPathDelimiter(System.SysUtils.GetEnvironmentVariable('APPDATA')) + 'FastFile\MacroRecipes\'));
  Root := IncludeTrailingPathDelimiter(TPath.GetTempPath) + 'ff_recipes_' + IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(Root);
  Dir := Root + 'sub\recipes\';
  MacroRecipeUseDir(Dir);
  try
    try
      TestBasic;
      TestNames;
      TestDamaged;
      TestNoAccess;
      TestWarnings;
      TestDescription;
      TestCopies;
    except
      on E: Exception do
        Check('exception ' + E.ClassName + ': ' + E.Message, False);
    end;
  finally
    TDirectory.Delete(ExcludeTrailingPathDelimiter(Root), True);
  end;
  Writeln(Format('MacroRecipeTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then
    Halt(1);
end.
