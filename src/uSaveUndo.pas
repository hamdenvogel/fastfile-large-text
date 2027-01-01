unit uSaveUndo;

{ Versao anterior de um arquivo gravado, guardada ao lado dele (mesmo disco: e' so' um renomear)
  para desfazer a gravacao. Some quando a comparacao fecha. Se o programa cair, a lista em
  fastfile_temp diz o que ficou para tras e KeptCleanup apaga na proxima vez. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes;

type
  TKeptFile = class
  private
    FPath: string;
    FOwn: Boolean;
    FH: THandle;
  public
    { AOwn = False: copia de seguranca pedida pelo usuario; nunca e' apagada aqui. }
    constructor Create(const APath: string; AOwn: Boolean);
    destructor Destroy; override;
    { Aberto, nenhum outro programa consegue apagar ou renomear. }
    procedure Hold;
    procedure Release;
    { O arquivo voltou para o lugar: nao ha' mais o que apagar. }
    procedure Gone;
    property Path: string read FPath;
    property Own: Boolean read FOwn;
  end;

{ Nome livre, na pasta de ARef. }
function KeptNewPath(const ARef: string): string;
{ Coloca ANew no lugar de ADest e deixa o conteudo atual em AOld. Em falha, ADest fica como estava. }
procedure KeptSwap(const ADest, ANew, AOld: string);
{ Apaga o que uma sessao interrompida deixou. O que esta' em uso noutra janela fica. }
procedure KeptCleanup;

implementation

uses uAppLog,
  UnConsts, uFastFilePaths;

const
  cTag = 'undo';
  cList = 'FastMergeUndo.lst';
  cMutex = 'FastFile.FastMerge.Undo';

function KeptNewPath(const ARef: string): string;
begin
  Result := FastFileScratchTempPathNearFile(cTag, ARef);
  while FileExists(Result) do
  begin
    Sleep(16);
    Result := FastFileScratchTempPathNearFile(cTag, ARef);
  end;
end;

procedure KeptSwap(const ADest, ANew, AOld: string);
var
  Err: DWORD;
begin
  if ReplaceFile(PChar(ADest), PChar(ANew), PChar(AOld), 2, nil, nil) then Exit;
  Err := GetLastError;
  { O Windows pode parar no meio, com o original ja' renomeado. }
  if not FileExists(ADest) and FileExists(AOld) then
    MoveFileEx(PChar(AOld), PChar(ADest), 0);
  RaiseLastOSError(Err);
end;

{ So' os nomes que este programa cria: a lista e' um arquivo de texto e pode ter sido mexida. }
function IsOurs(const APath: string): Boolean;
var
  N: string;
begin
  N := ExtractFileName(APath);
  Result := SameText(Copy(N, 1, Length(FASTFILE_TEMP_SCRATCH_PREFIX + cTag) + 1),
    FASTFILE_TEMP_SCRATCH_PREFIX + cTag + '_') and
    SameText(ExtractFileExt(N), FASTFILE_TEMP_SCRATCH_EXT);
end;

{ AAdd/ADel: caminho que entra ou sai. AClean: apaga os que sobraram. Nunca levanta excecao. }
procedure UpdateList(const AAdd, ADel: string; AClean: Boolean);
var
  M: THandle;
  L: TStringList;
  F: string;
  I: Integer;
  Changed: Boolean;
begin
  M := CreateMutex(nil, False, cMutex);
  if M = 0 then Exit;
  try
    if not (WaitForSingleObject(M, 3000) in [WAIT_OBJECT_0, WAIT_ABANDONED]) then Exit;
    L := TStringList.Create;
    try
      L.CaseSensitive := False;
      try
        F := FastFileTempPath(cList);
        if FileExists(F) then L.LoadFromFile(F, TEncoding.UTF8);
        Changed := False;
        if AAdd <> '' then
        begin
          L.Add(AAdd);
          Changed := True;
        end;
        if ADel <> '' then
        begin
          I := L.IndexOf(ADel);
          if I >= 0 then
          begin
            L.Delete(I);
            Changed := True;
          end;
        end;
        if AClean then
          for I := L.Count - 1 downto 0 do
            if not IsOurs(L[I]) or not FileExists(L[I]) or DeleteFile(PChar(L[I])) then
            begin
              { Disco removido: fica na lista ate' voltar. }
              if IsOurs(L[I]) and not DirectoryExists(ExtractFilePath(L[I])) then Continue;
              L.Delete(I);
              Changed := True;
            end;
        if not Changed then Exit;
        if L.Count = 0 then
          DeleteFile(PChar(F))
        else
        begin
          EnsureFastFileTempDir;
          L.SaveToFile(F, TEncoding.UTF8);
        end;
      except
        on E: Exception do TAppLog.Silent('uSaveUndo.UpdateList', E);
      end;
    finally
      L.Free;
      ReleaseMutex(M);
    end;
  finally
    CloseHandle(M);
  end;
end;

procedure KeptCleanup;
begin
  UpdateList('', '', True);
end;

{ TKeptFile }

constructor TKeptFile.Create(const APath: string; AOwn: Boolean);
begin
  inherited Create;
  FH := INVALID_HANDLE_VALUE;
  FPath := APath;
  FOwn := AOwn;
  Hold;
  if FOwn then UpdateList(FPath, '', False);
end;

destructor TKeptFile.Destroy;
begin
  Release;
  if FOwn and (FPath <> '') then
  begin
    { Se nao der para apagar agora, continua na lista para a proxima vez. }
    if DeleteFile(PChar(FPath)) or not FileExists(FPath) then UpdateList('', FPath, False);
  end;
  inherited;
end;

procedure TKeptFile.Hold;
begin
  { A copia de seguranca e' do usuario: ele pode querer mexer nela. }
  if FOwn and (FH = INVALID_HANDLE_VALUE) then
    FH := CreateFile(PChar(FPath), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
end;

procedure TKeptFile.Release;
begin
  if FH <> INVALID_HANDLE_VALUE then CloseHandle(FH);
  FH := INVALID_HANDLE_VALUE;
end;

procedure TKeptFile.Gone;
begin
  Release;
  if FOwn then UpdateList('', FPath, False);
  FPath := '';
end;

end.
