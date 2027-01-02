unit uAppErrors;

{ Mensagens de erro para o usuario: curtas, padronizadas e traduzidas. O detalhe tecnico (classe,
  mensagem original, codigo do Windows) vai so' para o log. Pode ser usado em qualquer thread. }

interface

uses
  Winapi.Windows, System.SysUtils;

type
  { A mensagem ja' foi escrita para o usuario: aparece como esta'. }
  EUserError = class(Exception);

{ O texto para mostrar; registra o original no log. AContext: onde foi, so' para o log. }
function UserErrorText(E: Exception; const AContext: string): string;
{ Idem, a partir de um codigo do Windows (GetLastError). }
function UserOsErrorText(ACode: DWORD; const AContext: string): string;

{ O erro do servico de IA sem os detalhes do protocolo; o original ja' esta' no log. Os que o
  agente reconhece passam como estao. }
function UserAiErrorText(const ARaw: string): string;

implementation

uses
  System.StrUtils, uI18n, uAppLog;

{ '' = codigo sem frase propria. }
function KeyOfCode(ACode: DWORD): string;
begin
  case ACode of
    ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_INVALID_DRIVE, ERROR_INVALID_NAME, ERROR_DIRECTORY,
    ERROR_BAD_PATHNAME:
      Result := 'Err.NotFound';
    ERROR_ACCESS_DENIED, ERROR_WRITE_PROTECT, ERROR_PRIVILEGE_NOT_HELD, ERROR_NETWORK_ACCESS_DENIED:
      Result := 'Err.Denied';
    ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION, ERROR_BUSY, ERROR_USER_MAPPED_FILE:
      Result := 'Err.InUse';
    ERROR_DISK_FULL, ERROR_HANDLE_DISK_FULL, 1295 { cota }:
      Result := 'Err.DiskFull';
    ERROR_BAD_NETPATH, ERROR_NETNAME_DELETED, ERROR_BAD_NET_NAME, ERROR_NETWORK_UNREACHABLE,
    ERROR_UNEXP_NET_ERR, ERROR_DEV_NOT_EXIST, ERROR_REM_NOT_LIST, ERROR_SEM_TIMEOUT, ERROR_NO_NETWORK,
    ERROR_NETWORK_BUSY, ERROR_HOST_UNREACHABLE, ERROR_CONNECTION_ABORTED:
      Result := 'Err.Network';
    ERROR_NOT_ENOUGH_MEMORY, ERROR_OUTOFMEMORY, ERROR_COMMITMENT_LIMIT, ERROR_NO_SYSTEM_RESOURCES:
      Result := 'Err.Memory';
    ERROR_CRC, ERROR_READ_FAULT, ERROR_WRITE_FAULT, ERROR_GEN_FAILURE, ERROR_NOT_READY, ERROR_SEEK,
    ERROR_IO_DEVICE, ERROR_HANDLE_EOF, ERROR_FILE_INVALID, ERROR_FILE_CORRUPT, ERROR_DISK_CORRUPT:
      Result := 'Err.ReadWrite';
    { ERROR_CLOUD_FILE_*: o conteudo esta' so' na nuvem e nao pode vir. }
    358, 362..366, 374..383, 386..398, 404, 426, 475:
      Result := 'Err.Cloud';
  else
    Result := '';
  end;
end;

{ EFOpenError e EFCreateError trazem so' o texto do Windows, no idioma dele. }
function KeyOfMessage(const AMsg: string): string;
const
  cCodes: array[0..14] of DWORD = (ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION, ERROR_USER_MAPPED_FILE,
    ERROR_ACCESS_DENIED, ERROR_WRITE_PROTECT, ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_INVALID_NAME,
    ERROR_DISK_FULL, ERROR_BAD_NETPATH, ERROR_BAD_NET_NAME, ERROR_NETNAME_DELETED, ERROR_NOT_ENOUGH_MEMORY,
    ERROR_NOT_READY, ERROR_IO_DEVICE);
var
  I: Integer;
  S: string;
begin
  for I := 0 to High(cCodes) do
  begin
    S := Trim(SysErrorMessage(cCodes[I]));
    if (Length(S) > 8) and (Pos(S, AMsg) > 0) then Exit(KeyOfCode(cCodes[I]));
  end;
  Result := '';
end;

{ Onde ver o detalhe: os nomes reais do menu. }
function SeeLog: string;
begin
  Result := ' ' + Format(TrText('Err.SeeLog: %s %s'), [StringReplace(TrText('&Help'), '&', '', []),
    TrText('FMx.LogView')]);
end;

function KeyOfException(E: Exception): string;
begin
  Result := '';
  if E is EOSError then Result := KeyOfCode(EOSError(E).ErrorCode)
  else if (E is EInOutError) and (EInOutError(E).ErrorCode <> 0) then
    Result := KeyOfCode(EInOutError(E).ErrorCode)
  else if E is EOutOfMemory then Result := 'Err.Memory';
  { Classes de outras unidades, pelo nome, para nao depender delas aqui. }
  if (Result = '') and MatchStr(E.ClassName, ['EFastEditFileChanged', 'EHdChanged', 'EMaFileChanged',
    'EAnonMismatch']) then Result := 'Merge.FileChanged';
  if (Result = '') and ContainsText(E.Message, 'not enough free disk space') then Result := 'Err.DiskFull';
  if Result = '' then Result := KeyOfMessage(E.Message);
  if (Result = '') and ((E is EInOutError) or (E.ClassName = 'EFOpenError') or (E.ClassName = 'EFCreateError') or
    (E.ClassName = 'EReadError') or (E.ClassName = 'EWriteError') or (E.ClassName = 'EStreamError')) then
    Result := 'Err.ReadWrite';
  if Result = '' then Result := 'Err.Generic';
end;

function UserErrorText(E: Exception; const AContext: string): string;
begin
  if E = nil then Exit(TrText('Err.Generic'));
  if E is EUserError then
  begin
    TAppLog.Add('', AContext + ': ' + E.Message, allError);
    Exit(E.Message);
  end;
  TAppLog.Add('', AContext + ': ' + E.ClassName + ': ' + E.Message, allError);
  Result := TrText(KeyOfException(E)) + SeeLog;
end;

function UserOsErrorText(ACode: DWORD; const AContext: string): string;
begin
  TAppLog.Add('', AContext + ': Win32 ' + IntToStr(ACode) + ': ' + SysErrorMessage(ACode), allError);
  Result := KeyOfCode(ACode);
  if Result = '' then Result := 'Err.Generic';
  Result := TrText(Result) + SeeLog;
end;

function UserAiErrorText(const ARaw: string): string;
begin
  Result := ARaw;
  if ContainsText(ARaw, 'tool_use_failed') or ContainsText(ARaw, 'Tool choice is none') or
    ContainsText(ARaw, '"resposta"') then Exit;
  if StartsText('HTTP', ARaw) or StartsText('Internet', ARaw) or ContainsText(ARaw, 'gzip') or
    ContainsText(ARaw, 'UTF-8') then
    Result := TrText('Assistant.Error.Network') + SeeLog;
end;

end.
