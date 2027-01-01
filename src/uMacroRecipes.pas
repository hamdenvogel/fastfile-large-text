unit uMacroRecipes;

{
  Python macros kept as named recipes: one UTF-8 file per recipe in
  %APPDATA%\FastFile\MacroRecipes. Nothing here runs a macro.

  Stored: name, date and code. The path of the source file is never stored;
  MacroRecipeWarnings tells what the code itself carries, to warn before saving.

  The file name is a generated id, so any recipe name is safe on disk. A SHA-256 of the
  content detects damage and edits made outside FastFile (it is not a signature): such
  a recipe is listed, but its code is never handed out. The same goes for a file
  written by a later version of the format.
}

interface

uses
  SysUtils;

const
  { 2 = with description. A recipe without one is still written as 1. }
  MACRO_RECIPE_VERSION = 2;
  MACRO_RECIPE_EXT = '.ffmacro';
  MACRO_RECIPE_MAX_NAME = 80;
  MACRO_RECIPE_MAX_DESC = 300;
  MACRO_RECIPE_MAX_CODE = 60000;

type
  TMacroRecipeState = (mrsOk, mrsDamaged, mrsNewer, mrsUnreadable);

  TMacroRecipeInfo = record
    { File name, without folder. }
    Id: string;
    { Empty when the file does not give a valid one. }
    Name: string;
    Desc: string;
    { yyyy-mm-dd hh:nn:ss, or empty. }
    Created: string;
    State: TMacroRecipeState;
  end;

  TMacroRecipeResult = (mrrOk, mrrBadName, mrrDuplicate, mrrNoCode, mrrCodeTooLong,
    mrrNotFound, mrrDamaged, mrrNewer, mrrUnreadable, mrrNoAccess);

  TMacroRecipeWarning = (mrwPersonalData, mrwFilePath);
  TMacroRecipeWarnings = set of TMacroRecipeWarning;

function MacroRecipeDir: string;
{ Tests only: other folder. Empty goes back to the user folder. }
procedure MacroRecipeUseDir(const ADir: string);

{ Usable recipes by name, then the others. A folder that does not exist is an empty list. }
function MacroRecipeList(out AList: TArray<TMacroRecipeInfo>; out AErr: string): TMacroRecipeResult;
{ Reads and checks the file again: AName and ACode are filled only on mrrOk. }
function MacroRecipeLoad(const AId: string; out AName, ACode: string): TMacroRecipeResult; overload;
function MacroRecipeLoad(const AId: string; out AName, ADesc, ACode: string): TMacroRecipeResult; overload;
{ mrrDuplicate: the name is taken (case ignored) and AReplace is False. AErr: Windows message. }
function MacroRecipeSave(const AName, ACode: string; AReplace: Boolean;
  out AErr: string): TMacroRecipeResult; overload;
function MacroRecipeSave(const AName, ADesc, ACode: string; AReplace: Boolean;
  out AErr: string): TMacroRecipeResult; overload;
function MacroRecipeRename(const AId, ANewName: string; out AErr: string): TMacroRecipeResult;
function MacroRecipeSetDesc(const AId, ADesc: string; out AErr: string): TMacroRecipeResult;
function MacroRecipeDelete(const AId: string; out AErr: string): TMacroRecipeResult;
{ Copy with a free name: "Name (2)". }
function MacroRecipeDuplicate(const AId: string; out ANewId, AErr: string): TMacroRecipeResult;

{ A recipe file outside the recipe folder. Export replaces ADest. }
function MacroRecipeExport(const AId, ADest: string; out AErr: string): TMacroRecipeResult;
{ Checks the file as any other recipe and saves a copy; never runs it. A taken name gets a
  number; mrrDuplicate: the same name and code are already saved (AId = that recipe). }
function MacroRecipeImport(const AFileName: string; out AId, AErr: string): TMacroRecipeResult;
{ AName without what Windows does not allow in a file name. }
function MacroRecipeFileName(const AName: string): string;

{ What the text to save carries. ASourcePath: file open now, compared and not stored. }
function MacroRecipeCheckText(const AText, ASourcePath: string): TMacroRecipeWarnings;
{ One line, without control characters and within the limit: a name to offer. }
function MacroRecipeSuggestName(const AText: string): string;
function MacroRecipeCleanDesc(const AText: string): string;

implementation

uses uAppErrors,
  Windows, Classes, Hash, uAgentPrivacyScan;

const
  RECIPE_MAGIC = 'FASTFILE-MACRO-RECIPE';
  RECIPE_CODE_MARK = '[code]';
  { UTF-8 takes at most 3 bytes per UTF-16 unit; the rest is for the header and CRLF. }
  RECIPE_MAX_BYTES = MACRO_RECIPE_MAX_CODE * 4 + 4096;

type
  TRecipe = record
    Name, Desc, Created, Code: string;
  end;

var
  GDirOverride: string;

function MacroRecipeDir: string;
begin
  if GDirOverride <> '' then
    Result := GDirOverride
  else
    Result := GetEnvironmentVariable('APPDATA');
  if Result = '' then
    Result := ExtractFilePath(ParamStr(0));
  Result := IncludeTrailingPathDelimiter(Result);
  if GDirOverride = '' then
    Result := Result + 'FastFile\MacroRecipes\';
end;

procedure MacroRecipeUseDir(const ADir: string);
begin
  GDirOverride := ADir;
end;

function ToLf(const S: string): string;
begin
  Result := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
end;

function OneLine(const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if (Ord(S[I]) < 32) or ((Ord(S[I]) >= 127) and (Ord(S[I]) < 160)) or
      (Ord(S[I]) = $2028) or (Ord(S[I]) = $2029) then
      Exit(False);
  Result := True;
end;

function ValidName(const AName: string): Boolean;
begin
  Result := (Trim(AName) <> '') and (Length(AName) <= MACRO_RECIPE_MAX_NAME) and OneLine(AName);
end;

{ Ids come from the folder listing, but never leave the recipe folder. }
function ValidId(const AId: string): Boolean;
begin
  Result := (AId <> '') and (ExtractFileName(AId) = AId) and (Pos(':', AId) = 0) and
    SameText(ExtractFileExt(AId), MACRO_RECIPE_EXT);
end;

function RecipeHash(const R: TRecipe): string;
begin
  if R.Desc = '' then
    Result := R.Name + #10 + R.Created + #10 + R.Code
  else
    Result := R.Name + #10 + R.Desc + #10 + R.Created + #10 + R.Code;
  Result := LowerCase(THashSHA2.GetHashString(Result));
end;

function TakeLine(const S: string; var APos: Integer): string;
var
  E: Integer;
begin
  E := APos;
  while (E <= Length(S)) and (S[E] <> #10) do
    Inc(E);
  Result := Copy(S, APos, E - APos);
  APos := E + 1;
end;

function ParseRecipe(const AText: string; out R: TRecipe): TMacroRecipeState;
var
  S, Line, Key, Value, Sum: string;
  P, Eq, Version: Integer;
  HasCode: Boolean;
begin
  R := Default(TRecipe);
  S := ToLf(AText);
  P := 1;
  if TakeLine(S, P) <> RECIPE_MAGIC then
    Exit(mrsDamaged);
  Version := 0;
  Sum := '';
  HasCode := False;
  while P <= Length(S) do
  begin
    Line := TakeLine(S, P);
    if Line = RECIPE_CODE_MARK then
    begin
      HasCode := True;
      Break;
    end;
    Eq := Pos('=', Line);
    if Eq = 0 then Continue;
    Key := Copy(Line, 1, Eq - 1);
    Value := Copy(Line, Eq + 1, MaxInt);
    if Key = 'version' then
      Version := StrToIntDef(Value, 0)
    else if Key = 'name' then
      R.Name := Value
    else if Key = 'description' then
      R.Desc := Value
    else if Key = 'created' then
      R.Created := Value
    else if Key = 'sha256' then
      Sum := Value;
  end;
  if not ValidName(R.Name) then
    R.Name := '';
  if Version > MACRO_RECIPE_VERSION then
  begin
    R.Created := '';
    R.Desc := '';
    Exit(mrsNewer);
  end;
  if HasCode then
    R.Code := Copy(S, P, MaxInt);
  if (Version < 1) or (R.Name = '') or ((Version = 1) <> (R.Desc = '')) or
    (Length(R.Desc) > MACRO_RECIPE_MAX_DESC) or not OneLine(R.Desc) or (Trim(R.Code) = '') or
    (Length(R.Code) > MACRO_RECIPE_MAX_CODE) or (Pos(#0, R.Code) > 0) or
    not SameText(Sum, RecipeHash(R)) then
  begin
    { Nothing of a damaged recipe is trusted, not even the name. }
    R := Default(TRecipe);
    Exit(mrsDamaged);
  end;
  Result := mrsOk;
end;

function ReadRecipeFile(const AFileName: string; out R: TRecipe): TMacroRecipeState;
var
  F: TFileStream;
  B: TBytes;
  Skip: Integer;
begin
  R := Default(TRecipe);
  try
    F := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
    try
      if (F.Size <= 0) or (F.Size > RECIPE_MAX_BYTES) then
        Exit(mrsDamaged);
      SetLength(B, F.Size);
      F.ReadBuffer(B[0], Length(B));
    finally
      F.Free;
    end;
  except
    on Exception do
      Exit(mrsUnreadable);
  end;
  try
    Skip := 0;
    if (Length(B) >= 3) and (B[0] = $EF) and (B[1] = $BB) and (B[2] = $BF) then
      Skip := 3;
    Result := ParseRecipe(TEncoding.UTF8.GetString(B, Skip, Length(B) - Skip), R);
  except
    { Not UTF-8. }
    on Exception do
    begin
      R := Default(TRecipe);
      Result := mrsDamaged;
    end;
  end;
end;

function ReadRecipe(const AId: string; out R: TRecipe): TMacroRecipeState;
begin
  Result := ReadRecipeFile(MacroRecipeDir + AId, R);
end;

{ Writes beside the target and swaps: a failure keeps the previous recipe. }
function WriteRecipeFile(const AFileName: string; const R: TRecipe; out AErr: string): TMacroRecipeResult;
var
  Tmp, Text: string;
  B: TBytes;
  F: TFileStream;
  Code: DWORD;
begin
  AErr := '';
  Result := mrrNoAccess;
  Tmp := AFileName + '.tmp';
  try
    if not ForceDirectories(ExtractFileDir(AFileName)) then
    begin
      AErr := SysErrorMessage(GetLastError);
      Exit;
    end;
    Text := RECIPE_MAGIC + #10 + 'version=' + IntToStr(1 + Ord(R.Desc <> '')) + #10 +
      'name=' + R.Name + #10 + 'created=' + R.Created + #10 + 'sha256=' + RecipeHash(R) + #10 +
      RECIPE_CODE_MARK + #10 + R.Code;
    if R.Desc <> '' then
      Text := StringReplace(Text, #10'created=', #10'description=' + R.Desc + #10'created=', []);
    B := TEncoding.UTF8.GetBytes(StringReplace(Text, #10, #13#10, [rfReplaceAll]));
    F := TFileStream.Create(Tmp, fmCreate);
    try
      F.WriteBuffer(B[0], Length(B));
    finally
      F.Free;
    end;
    if MoveFileEx(PChar(Tmp), PChar(AFileName),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      Exit(mrrOk);
    Code := GetLastError;
    AErr := UserOsErrorText(Code, 'MacroRecipes');
  except
    on E: Exception do
      AErr := UserErrorText(E, 'MacroRecipes');
  end;
  Windows.DeleteFile(PChar(Tmp));
end;

function WriteRecipe(const AId: string; const R: TRecipe; out AErr: string): TMacroRecipeResult;
begin
  Result := WriteRecipeFile(MacroRecipeDir + AId, R, AErr);
end;

function StateResult(AState: TMacroRecipeState): TMacroRecipeResult;
begin
  case AState of
    mrsOk: Result := mrrOk;
    mrsNewer: Result := mrrNewer;
    mrsUnreadable: Result := mrrUnreadable;
  else
    Result := mrrDamaged;
  end;
end;

function InfoAfter(const A, B: TMacroRecipeInfo): Boolean;
var
  C: Integer;
begin
  if (A.State = mrsOk) <> (B.State = mrsOk) then
    Exit(A.State <> mrsOk);
  C := AnsiCompareText(A.Name, B.Name);
  if C = 0 then
    C := CompareText(A.Id, B.Id);
  Result := C > 0;
end;

function MacroRecipeList(out AList: TArray<TMacroRecipeInfo>; out AErr: string): TMacroRecipeResult;
var
  SR: TSearchRec;
  Code, I, N: Integer;
  Info: TMacroRecipeInfo;
  R: TRecipe;
begin
  AList := nil;
  AErr := '';
  Code := FindFirst(MacroRecipeDir + '*' + MACRO_RECIPE_EXT, faAnyFile, SR);
  if Code <> 0 then
  begin
    if (Code = ERROR_FILE_NOT_FOUND) or (Code = ERROR_PATH_NOT_FOUND) or
      (Code = ERROR_NO_MORE_FILES) then
      Exit(mrrOk);
    AErr := UserOsErrorText(Code, 'MacroRecipes');
    Exit(mrrNoAccess);
  end;
  try
    repeat
      if ((SR.Attr and faDirectory) <> 0) or not ValidId(SR.Name) then
        Continue;
      Info := Default(TMacroRecipeInfo);
      Info.Id := SR.Name;
      Info.State := ReadRecipe(SR.Name, R);
      Info.Name := R.Name;
      Info.Desc := R.Desc;
      Info.Created := R.Created;
      N := Length(AList);
      SetLength(AList, N + 1);
      I := N;
      while (I > 0) and InfoAfter(AList[I - 1], Info) do
      begin
        AList[I] := AList[I - 1];
        Dec(I);
      end;
      AList[I] := Info;
    until FindNext(SR) <> 0;
  finally
    SysUtils.FindClose(SR);
  end;
  Result := mrrOk;
end;

function MacroRecipeLoad(const AId: string; out AName, ACode: string): TMacroRecipeResult;
var
  Desc: string;
begin
  Result := MacroRecipeLoad(AId, AName, Desc, ACode);
end;

function MacroRecipeLoad(const AId: string; out AName, ADesc, ACode: string): TMacroRecipeResult;
var
  R: TRecipe;
begin
  AName := '';
  ADesc := '';
  ACode := '';
  if not ValidId(AId) or not FileExists(MacroRecipeDir + AId) then
    Exit(mrrNotFound);
  Result := StateResult(ReadRecipe(AId, R));
  if Result = mrrOk then
  begin
    AName := R.Name;
    ADesc := R.Desc;
    ACode := StringReplace(R.Code, #10, #13#10, [rfReplaceAll]);
  end;
end;

{ Recipe that already has the name, other than ASkipId. }
function FindName(const AName, ASkipId: string; out AInfo: TMacroRecipeInfo;
  out AErr: string): TMacroRecipeResult;
var
  L: TArray<TMacroRecipeInfo>;
  I: Integer;
begin
  AInfo := Default(TMacroRecipeInfo);
  Result := MacroRecipeList(L, AErr);
  if Result <> mrrOk then Exit;
  for I := 0 to High(L) do
    if (L[I].Name <> '') and AnsiSameText(L[I].Name, AName) and
      not SameText(L[I].Id, ASkipId) then
    begin
      AInfo := L[I];
      Exit(mrrDuplicate);
    end;
end;

function NewId: string;
var
  Base: string;
  I: Integer;
begin
  Base := 'macro_' + FormatDateTime('yyyymmddhhnnsszzz', Now);
  Result := Base + MACRO_RECIPE_EXT;
  I := 1;
  while FileExists(MacroRecipeDir + Result) do
  begin
    Result := Base + '_' + IntToStr(I) + MACRO_RECIPE_EXT;
    Inc(I);
  end;
end;

function MacroRecipeSave(const AName, ACode: string; AReplace: Boolean;
  out AErr: string): TMacroRecipeResult;
begin
  Result := MacroRecipeSave(AName, '', ACode, AReplace, AErr);
end;

function MacroRecipeSave(const AName, ADesc, ACode: string; AReplace: Boolean;
  out AErr: string): TMacroRecipeResult;
var
  R: TRecipe;
  Other: TMacroRecipeInfo;
  Id: string;
begin
  AErr := '';
  R.Name := Trim(AName);
  R.Desc := MacroRecipeCleanDesc(ADesc);
  R.Code := ToLf(ACode);
  R.Created := FormatDateTime('yyyy"-"mm"-"dd hh":"nn":"ss', Now);
  if not ValidName(R.Name) then
    Exit(mrrBadName);
  if (Trim(R.Code) = '') or (Pos(#0, R.Code) > 0) or
    (Pos('def transform', R.Code) = 0) then
    Exit(mrrNoCode);
  if Length(R.Code) > MACRO_RECIPE_MAX_CODE then
    Exit(mrrCodeTooLong);
  Result := FindName(R.Name, '', Other, AErr);
  if Result = mrrDuplicate then
  begin
    { A recipe of a later version is never overwritten. }
    if Other.State <> mrsOk then
      Exit(StateResult(Other.State));
    if not AReplace then Exit;
    Id := Other.Id;
  end
  else if Result = mrrOk then
    Id := NewId
  else
    Exit;
  Result := WriteRecipe(Id, R, AErr);
end;

function MacroRecipeRename(const AId, ANewName: string; out AErr: string): TMacroRecipeResult;
var
  R: TRecipe;
  Other: TMacroRecipeInfo;
  Name: string;
begin
  AErr := '';
  if not ValidId(AId) or not FileExists(MacroRecipeDir + AId) then
    Exit(mrrNotFound);
  Name := Trim(ANewName);
  if not ValidName(Name) then
    Exit(mrrBadName);
  Result := StateResult(ReadRecipe(AId, R));
  if Result <> mrrOk then Exit;
  Result := FindName(Name, AId, Other, AErr);
  if Result <> mrrOk then Exit;
  if R.Name = Name then Exit;
  R.Name := Name;
  Result := WriteRecipe(AId, R, AErr);
end;

function MacroRecipeSetDesc(const AId, ADesc: string; out AErr: string): TMacroRecipeResult;
var
  R: TRecipe;
  D: string;
begin
  AErr := '';
  if not ValidId(AId) or not FileExists(MacroRecipeDir + AId) then
    Exit(mrrNotFound);
  Result := StateResult(ReadRecipe(AId, R));
  D := MacroRecipeCleanDesc(ADesc);
  if (Result <> mrrOk) or (R.Desc = D) then Exit;
  R.Desc := D;
  Result := WriteRecipe(AId, R, AErr);
end;

{ Name, or "Name (2)", "Name (3)"... within the limit. }
function FreeName(const AName: string; out AFree, AErr: string): TMacroRecipeResult;
var
  L: TArray<TMacroRecipeInfo>;
  Suffix: string;
  I, N: Integer;
  Taken: Boolean;
begin
  AFree := AName;
  Result := MacroRecipeList(L, AErr);
  if Result <> mrrOk then Exit;
  N := 1;
  repeat
    Taken := False;
    for I := 0 to High(L) do
      Taken := Taken or ((L[I].Name <> '') and AnsiSameText(L[I].Name, AFree));
    if Taken then
    begin
      Inc(N);
      Suffix := ' (' + IntToStr(N) + ')';
      AFree := TrimRight(Copy(AName, 1, MACRO_RECIPE_MAX_NAME - Length(Suffix))) + Suffix;
    end;
  until not Taken;
end;

function MacroRecipeDuplicate(const AId: string; out ANewId, AErr: string): TMacroRecipeResult;
var
  R: TRecipe;
  Free: string;
begin
  AErr := '';
  ANewId := '';
  if not ValidId(AId) or not FileExists(MacroRecipeDir + AId) then
    Exit(mrrNotFound);
  Result := StateResult(ReadRecipe(AId, R));
  if Result = mrrOk then
    Result := FreeName(R.Name, Free, AErr);
  if Result <> mrrOk then Exit;
  R.Name := Free;
  ANewId := NewId;
  Result := WriteRecipe(ANewId, R, AErr);
end;

function MacroRecipeExport(const AId, ADest: string; out AErr: string): TMacroRecipeResult;
var
  R: TRecipe;
begin
  AErr := '';
  if not ValidId(AId) or not FileExists(MacroRecipeDir + AId) then
    Exit(mrrNotFound);
  Result := StateResult(ReadRecipe(AId, R));
  if Result = mrrOk then
    Result := WriteRecipeFile(ExpandFileName(ADest), R, AErr);
end;

function MacroRecipeImport(const AFileName: string; out AId, AErr: string): TMacroRecipeResult;
var
  R, Have: TRecipe;
  L: TArray<TMacroRecipeInfo>;
  Free: string;
  I: Integer;
begin
  AErr := '';
  AId := '';
  Result := StateResult(ReadRecipeFile(AFileName, R));
  if Result = mrrOk then
    Result := MacroRecipeList(L, AErr);
  if Result <> mrrOk then Exit;
  for I := 0 to High(L) do
    if (L[I].State = mrsOk) and AnsiSameText(L[I].Name, R.Name) and
      (ReadRecipe(L[I].Id, Have) = mrsOk) and (Have.Code = R.Code) then
    begin
      AId := L[I].Id;
      Exit(mrrDuplicate);
    end;
  Result := FreeName(R.Name, Free, AErr);
  if Result <> mrrOk then Exit;
  R.Name := Free;
  AId := NewId;
  Result := WriteRecipe(AId, R, AErr);
end;

function MacroRecipeFileName(const AName: string): string;
var
  I: Integer;
begin
  Result := AName;
  for I := 1 to Length(Result) do
    if (Ord(Result[I]) < 32) or CharInSet(Result[I], ['\', '/', ':', '*', '?', '"', '<', '>', '|']) then
      Result[I] := '_';
  Result := Trim(Result);
  while (Result <> '') and CharInSet(Result[Length(Result)], ['.', ' ']) do
    SetLength(Result, Length(Result) - 1);
  { Also keeps CON, NUL, COM1... away. }
  if (Result = '') or (Length(Result) <= 4) then
    Result := 'macro_' + Result;
end;

function MacroRecipeDelete(const AId: string; out AErr: string): TMacroRecipeResult;
var
  Code: DWORD;
begin
  AErr := '';
  if not ValidId(AId) then
    Exit(mrrNotFound);
  if Windows.DeleteFile(PChar(MacroRecipeDir + AId)) then
    Exit(mrrOk);
  Code := GetLastError;
  if (Code = ERROR_FILE_NOT_FOUND) or (Code = ERROR_PATH_NOT_FOUND) then
    Exit(mrrNotFound);
  AErr := UserOsErrorText(Code, 'MacroRecipes');
  Result := mrrNoAccess;
end;

function IsLetter(C: Char): Boolean;
begin
  Result := CharInSet(C, ['A'..'Z', 'a'..'z']);
end;

function HasFilePath(const S: string): Boolean;
var
  I, J: Integer;
  Low: string;
begin
  for I := 1 to Length(S) - 2 do
  begin
    { C:\ or C:/ }
    if (S[I + 1] = ':') and CharInSet(S[I + 2], ['\', '/']) and IsLetter(S[I]) and
      ((I = 1) or not CharInSet(S[I - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_'])) then
      Exit(True);
    { '\\server\share', also written with doubled backslashes }
    if CharInSet(S[I], ['''', '"']) and (S[I + 1] = '\') and (S[I + 2] = '\') then
    begin
      J := I + 3;
      while (J <= Length(S)) and (S[J] = '\') do
        Inc(J);
      if (J <= Length(S)) and CharInSet(S[J], ['A'..'Z', 'a'..'z', '0'..'9']) then
      begin
        while (J <= Length(S)) and CharInSet(S[J], ['A'..'Z', 'a'..'z', '0'..'9', '.', '-', '_', '$']) do
          Inc(J);
        if (J < Length(S)) and (S[J] = '\') and
          CharInSet(S[J + 1], ['\', 'A'..'Z', 'a'..'z', '0'..'9']) then
          Exit(True);
      end;
    end;
  end;
  Low := LowerCase(S);
  Result := (Pos('/home/', Low) > 0) or (Pos('/users/', Low) > 0) or (Pos('\users\', Low) > 0);
end;

function MacroRecipeCheckText(const AText, ASourcePath: string): TMacroRecipeWarnings;
var
  F: string;
begin
  Result := [];
  if PrivacyMaskText(AText) <> AText then
    Include(Result, mrwPersonalData);
  F := AnsiLowerCase(ExtractFileName(ASourcePath));
  if HasFilePath(AText) or ((Length(F) > 2) and (Pos(F, AnsiLowerCase(AText)) > 0)) then
    Include(Result, mrwFilePath);
end;

function Flat(const AText: string; AMax: Integer): string;
var
  I: Integer;
begin
  Result := AText;
  for I := 1 to Length(Result) do
    if not OneLine(Result[I]) then
      Result[I] := ' ';
  Result := Trim(Copy(Trim(Result), 1, AMax));
end;

function MacroRecipeSuggestName(const AText: string): string;
begin
  Result := Flat(AText, MACRO_RECIPE_MAX_NAME);
end;

function MacroRecipeCleanDesc(const AText: string): string;
begin
  Result := Flat(AText, MACRO_RECIPE_MAX_DESC);
end;

end.
