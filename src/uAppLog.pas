unit uAppLog;

{ Log comum do programa, no padrao do FastMerge: hora, area (a aba ou janela), operacao, tempo e
  resultado. Nunca o conteudo dos arquivos. O desta sessao fica na memoria; em disco, so' se o
  usuario pedir (Preferencias ou a propria janela do log). Pode ser usado em qualquer thread. }

interface

uses
  System.SysUtils;

type
  TAppLogLevel = (allInfo, allWarn, allError);

  TAppLog = class
  public
    { AArea vazia: a aba ou janela em uso (so' na thread da interface). }
    class procedure Add(const AArea, ALine: string; ALevel: TAppLogLevel = allInfo); static;
    { Erro que o programa contornou sozinho: fica registrado, sem incomodar o usuario. }
    class procedure Silent(const AContext: string; E: TObject); static;
    { Uma operacao demorada: o tempo e o resultado saem em EndOp. Um BeginOp novo encerra o anterior. }
    class procedure BeginOp(const AName: string); static;
    class procedure EndOp(const AResult: string); static;
    { AArea vazia: todas. }
    class function Text(const AArea: string = ''; AOnlyProblems: Boolean = False): string; static;
    { As areas que tem registro, separadas por quebra de linha. }
    class function Areas: string; static;
    class procedure Clear; static;
    class function FilePath: string; static;
    class function CurrentArea: string; static;
    class var ToFile: Boolean;
  end;

var
  { A aba ou janela em uso; dada pela janela principal. So' e' chamada na thread da interface. }
  AppLogAreaProc: function: string = nil;

implementation

uses
  Winapi.Windows, System.Classes, System.SyncObjs, uFastFilePaths;

const
  cFile = 'FastFile.log';
  cMaxLines = 5000;
  cMaxLine = 600;
  cMaxBytes = 2 * 1024 * 1024;      { acima disso o arquivo vira .old e comeca outro }
  cMark: array[TAppLogLevel] of string = ('', '[!] ', '[X] ');
  cMaxSame = 3;                     { o mesmo erro contornado, no maximo estas vezes }

type
  TEntry = record
    Area, Line: string;
    Level: TAppLogLevel;
  end;

var
  GLock: TCriticalSection;
  GItems: array of TEntry;          { circular }
  GFirst, GCount: Integer;
  GSame: TStringList;
  GOp, GOpArea: string;
  GOpTick: UInt64;

class function TAppLog.FilePath: string;
begin
  Result := FastFileTempPath(cFile);
end;

class function TAppLog.CurrentArea: string;
begin
  Result := '';
  if (GetCurrentThreadId <> MainThreadID) or not Assigned(AppLogAreaProc) then Exit;
  try
    Result := AppLogAreaProc();
  except
    Result := '';
  end;
end;

{ Chamar com GLock. Um log que nao grava nunca pode atrapalhar a operacao. }
procedure WriteToDisk(const ALine: string);
var
  H: THandle;
  B: TBytes;
  N: DWORD;
  Size: Int64;
  Path: string;
begin
  try
    EnsureFastFileTempDir;
    Path := TAppLog.FilePath;
    H := CreateFile(PChar(Path), FILE_APPEND_DATA, FILE_SHARE_READ or FILE_SHARE_WRITE or
      FILE_SHARE_DELETE, nil, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if H = INVALID_HANDLE_VALUE then Exit;
    try
      if not GetFileSizeEx(H, Size) then Size := 0;
      B := TEncoding.UTF8.GetBytes(ALine + #13#10);
      if Size = 0 then B := TEncoding.UTF8.GetPreamble + B;
      WriteFile(H, B[0], Length(B), N, nil);
    finally
      CloseHandle(H);
    end;
    if Size > cMaxBytes then
      MoveFileEx(PChar(Path), PChar(Path + '.old'), MOVEFILE_REPLACE_EXISTING);
  except
  end;
end;

class procedure TAppLog.Add(const AArea, ALine: string; ALevel: TAppLogLevel);
var
  T: TEntry;
  I: Integer;
begin
  if (GLock = nil) or (Trim(ALine) = '') then Exit;
  T.Area := AArea;
  if T.Area = '' then T.Area := CurrentArea;
  if T.Area = '' then T.Area := 'FastFile';
  T.Level := ALevel;
  T.Line := Trim(StringReplace(StringReplace(StringReplace(ALine, #13#10, ' ', [rfReplaceAll]), #13, ' ',
    [rfReplaceAll]), #10, ' ', [rfReplaceAll]));
  if Length(T.Line) > cMaxLine then T.Line := Copy(T.Line, 1, cMaxLine) + '...';
  T.Line := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + '  ' + cMark[ALevel] + T.Area + ' | ' + T.Line;
  GLock.Enter;
  try
    if GItems = nil then SetLength(GItems, cMaxLines);
    I := (GFirst + GCount) mod cMaxLines;
    GItems[I] := T;
    if GCount < cMaxLines then Inc(GCount)
    else GFirst := (GFirst + 1) mod cMaxLines;
    if ToFile then WriteToDisk(T.Line);
  finally
    GLock.Leave;
  end;
end;

class procedure TAppLog.Silent(const AContext: string; E: TObject);
var
  S: string;
  I, N: Integer;
begin
  if (GLock = nil) or (E is EAbort) then Exit;
  if E is Exception then S := E.ClassName + ': ' + Exception(E).Message
  else if E <> nil then S := E.ClassName
  else S := '?';
  S := AContext + ': ' + S;
  GLock.Enter;
  try
    I := GSame.IndexOf(S);
    if I < 0 then
    begin
      { Mensagens com numeros sao sempre diferentes: a lista nao pode crescer sem fim. }
      if GSame.Count >= 2000 then GSame.Clear;
      I := GSame.Add(S);
    end;
    N := Integer(GSame.Objects[I]) + 1;
    GSame.Objects[I] := TObject(N);
  finally
    GLock.Leave;
  end;
  if N <= cMaxSame then Add('FastFile', S, allWarn);
end;

class procedure TAppLog.BeginOp(const AName: string);
begin
  if GetCurrentThreadId <> MainThreadID then Exit;
  if GOp = AName then Exit;
  if GOp <> '' then EndOp('OK');
  GOp := AName;
  GOpArea := CurrentArea;
  GOpTick := GetTickCount64;
end;

class procedure TAppLog.EndOp(const AResult: string);
var
  N: string;
begin
  if (GetCurrentThreadId <> MainThreadID) or (GOp = '') then Exit;
  N := GOp;
  GOp := '';
  Add(GOpArea, N + ' | ' + AResult + ' | ' + FormatFloat('0.00', (GetTickCount64 - GOpTick) / 1000) + ' s');
end;

class function TAppLog.Text(const AArea: string; AOnlyProblems: Boolean): string;
var
  B: TStringBuilder;
  I: Integer;
begin
  Result := '';
  if GLock = nil then Exit;
  B := TStringBuilder.Create;
  try
    GLock.Enter;
    try
      for I := 0 to GCount - 1 do
        with GItems[(GFirst + I) mod cMaxLines] do
          if ((AArea = '') or SameText(Area, AArea)) and (not AOnlyProblems or (Level <> allInfo)) then
            B.Append(Line).Append(#13#10);
    finally
      GLock.Leave;
    end;
    Result := B.ToString;
  finally
    B.Free;
  end;
end;

class function TAppLog.Areas: string;
var
  L: TStringList;
  I: Integer;
begin
  Result := '';
  if GLock = nil then Exit;
  L := TStringList.Create;
  try
    L.Sorted := True;
    L.Duplicates := dupIgnore;
    GLock.Enter;
    try
      for I := 0 to GCount - 1 do L.Add(GItems[(GFirst + I) mod cMaxLines].Area);
    finally
      GLock.Leave;
    end;
    Result := L.Text;
  finally
    L.Free;
  end;
end;

class procedure TAppLog.Clear;
begin
  if GLock = nil then Exit;
  GLock.Enter;
  try
    GItems := nil;
    GFirst := 0;
    GCount := 0;
    GSame.Clear;
    System.SysUtils.DeleteFile(FilePath);
    System.SysUtils.DeleteFile(FilePath + '.old');
  finally
    GLock.Leave;
  end;
end;

initialization
  GSame := TStringList.Create;
  GSame.CaseSensitive := True;
  GLock := TCriticalSection.Create;

finalization
  FreeAndNil(GLock);
  FreeAndNil(GSame);

end.
