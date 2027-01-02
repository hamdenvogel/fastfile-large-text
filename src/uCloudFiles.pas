unit uCloudFiles;

{ Pastas do OneDrive, do Dropbox e do Google Drive sincronizadas neste computador, e arquivos "somente
  online": o nome esta' na pasta, mas o conteudo so' chega quando alguem le. Sem telas; pode ser usado
  em qualquer thread. As perguntas ao usuario ficam em uCloudUi.

  OneDrive e Dropbox marcam o arquivo com um atributo do Windows; consultar o atributo nao baixa nada.
  O disco virtual do Google Drive nao marca: la' nao ha' como saber se o conteudo ja' esta' aqui. }

interface

uses
  Winapi.Windows, System.SysUtils, uFileFormatConvert;

type
  TCloudFolder = record
    Name: string;
    Path: string;
  end;

  { csMaybe: no disco virtual do Google Drive, ainda nao lido nesta sessao. }
  TCloudState = (csLocal, csOnline, csMaybe);

  TCloudItem = record
    Path: string;
    Size: Int64;
    State: TCloudState;
  end;
  TCloudItems = TArray<TCloudItem>;

function FindCloudFolders: TArray<TCloudFolder>;
{ O caminho do Dropbox fica em um JSON dele: todos os "path" que existem. }
function DropboxPathsOf(const AJson: string): TArray<string>;

function CloudAttrOnline(AAttr: DWORD): Boolean;
{ Ponto de reanalise que leva a outro lugar (atalho, juncao). Os da nuvem sao arquivos e pastas comuns. }
function IsLinkEntry(const ASearch: TSearchRec): Boolean;
{ Pelos atributos que a listagem da pasta ja' trouxe: nao abre nem consulta o arquivo. }
function CloudStateOf(const APath: string; AAttr: DWORD; const ASize: Int64): TCloudState; overload;
function CloudStateOf(const APath: string): TCloudState; overload;
function CloudItemOf(const APath: string): TCloudItem;
function CloudTotal(const AItems: TCloudItems): Int64;

{ Traz o conteudo inteiro para este computador, lendo em blocos. EAbort se cancelar; EOSError se falhar.
  Cancelar funciona mesmo com a leitura parada na rede. }
procedure CloudFetch(const AItems: TCloudItems; const AProgress: TConvertProgress; const ACancel: TConvertCancel);

var
  { Testes: uma pasta tratada como o disco virtual do Google Drive. }
  CloudTestVirtualRoot: string;

implementation

uses
  System.Classes, System.Math, System.StrUtils, System.SyncObjs, System.IOUtils, System.JSON,
  System.Win.Registry, System.Generics.Collections, uAppLog;

const
  ATTR_OFFLINE = $00001000;
  ATTR_RECALL_ON_OPEN = $00040000;
  ATTR_RECALL_ON_DATA = $00400000;
  THREAD_TERMINATE = 1;
  BLOCK = 1024 * 1024;
  { Por quanto tempo vale a resposta sobre as letras dos discos. }
  DRIVES_MS = 30000;
  GOOGLE_LABEL = 'Google Drive';

function OpenThreadHandle(AAccess: DWORD; AInherit: BOOL; AId: DWORD): THandle; stdcall;
  external 'kernel32.dll' name 'OpenThread';
function CancelSynchronousIo(AThread: THandle): BOOL; stdcall; external 'kernel32.dll';

var
  GLock: TCriticalSection;
  GRead: TDictionary<string, Boolean>;
  GVirtual: string;
  GVirtualAt: UInt64;

{ --- pastas ------------------------------------------------------------------------ }

{ As letras dos discos virtuais do Google Drive, como 'GH'. So' discos fixos: um disco de rede fora do
  ar demoraria a responder, e o do Google se apresenta como fixo. }
function GoogleLetters: string;
var
  Mask: DWORD;
  C: Char;
  Root: string;
  Name: array[0..MAX_PATH] of Char;
  N, F: DWORD;
begin
  GLock.Enter;
  try
    if (GVirtualAt <> 0) and (GetTickCount64 - GVirtualAt < DRIVES_MS) then Exit(GVirtual);
  finally
    GLock.Leave;
  end;
  Result := '';
  Mask := GetLogicalDrives;
  for C := 'A' to 'Z' do
  begin
    if Mask and (1 shl (Ord(C) - Ord('A'))) = 0 then Continue;
    Root := C + ':\';
    if GetDriveType(PChar(Root)) <> DRIVE_FIXED then Continue;
    Name[0] := #0;
    if GetVolumeInformation(PChar(Root), Name, MAX_PATH, nil, N, F, nil, 0) and
      StartsText(GOOGLE_LABEL, Name) then Result := Result + C;
  end;
  GLock.Enter;
  try
    GVirtual := Result;
    GVirtualAt := Max(GetTickCount64, 1);
  finally
    GLock.Leave;
  end;
end;

function DropboxPathsOf(const AJson: string): TArray<string>;
var
  V: TJSONValue;
  P: TJSONPair;
  S: string;
begin
  Result := nil;
  V := TJSONObject.ParseJSONValue(AJson);
  try
    if not (V is TJSONObject) then Exit;
    for P in TJSONObject(V) do
      if (P.JsonValue is TJSONObject) and TJSONObject(P.JsonValue).TryGetValue<string>('path', S) and (S <> '') then
        Result := Result + [S];
  finally
    V.Free;
  end;
end;

function FindCloudFolders: TArray<TCloudFolder>;
var
  Found: TArray<TCloudFolder>;
  K: Integer;

  procedure Add(const APath, AName: string);
  var
    F: TCloudFolder;
    Path: string;
  begin
    Path := Trim(APath);
    if Path = '' then Exit;
    if Length(Path) > 3 then Path := ExcludeTrailingPathDelimiter(Path);
    for F in Found do
      if SameText(F.Path, Path) then Exit;
    if not DirectoryExists(Path) then Exit;
    F.Path := Path;
    F.Name := AName;
    { "OneDrive - Empresa": a pasta ja' diz de qual conta e'. }
    if StartsText(AName, ExtractFileName(Path)) then F.Name := ExtractFileName(Path);
    Found := Found + [F];
  end;

  procedure OneDrive;
  var
    R: TRegistry;
    L: TStringList;
    S: string;
  begin
    R := TRegistry.Create(KEY_READ);
    L := TStringList.Create;
    try
      R.RootKey := HKEY_CURRENT_USER;
      if R.OpenKeyReadOnly('Software\Microsoft\OneDrive\Accounts') then
      begin
        R.GetKeyNames(L);
        R.CloseKey;
      end;
      for S in L do
        if R.OpenKeyReadOnly('Software\Microsoft\OneDrive\Accounts\' + S) then
        begin
          if R.ValueExists('UserFolder') then Add(R.ReadString('UserFolder'), 'OneDrive');
          R.CloseKey;
        end;
    finally
      L.Free;
      R.Free;
    end;
    for S in TArray<string>.Create('OneDrive', 'OneDriveConsumer', 'OneDriveCommercial') do
      Add(GetEnvironmentVariable(S), 'OneDrive');
  end;

  procedure Dropbox;
  var
    S, F, P: string;
  begin
    for S in TArray<string>.Create('LOCALAPPDATA', 'APPDATA') do
    begin
      F := GetEnvironmentVariable(S) + '\Dropbox\info.json';
      if FileExists(F) then
        for P in DropboxPathsOf(TFile.ReadAllText(F, TEncoding.UTF8)) do Add(P, 'Dropbox');
    end;
  end;

  procedure Google;
  var
    C: Char;
  begin
    for C in GoogleLetters do Add(C + ':\', GOOGLE_LABEL);
  end;

begin
  Found := nil;
  { Um servico com a configuracao estragada nao esconde os outros. }
  for K := 0 to 2 do
    try
      case K of
        0: OneDrive;
        1: Dropbox;
        2: Google;
      end;
    except
      on E: Exception do TAppLog.Silent('FindCloudFolders', E);
    end;
  Result := Found;
end;

{ --- situacao de um arquivo -------------------------------------------------------- }

function CloudAttrOnline(AAttr: DWORD): Boolean;
begin
  Result := (AAttr <> INVALID_FILE_ATTRIBUTES) and (AAttr and FILE_ATTRIBUTE_DIRECTORY = 0) and
    (AAttr and (ATTR_OFFLINE or ATTR_RECALL_ON_OPEN or ATTR_RECALL_ON_DATA) <> 0);
end;

function IsLinkEntry(const ASearch: TSearchRec): Boolean;
const
  TAG_CLOUD = $9000001A;       { 16 variantes, no quarto digito }
  TAG_ONEDRIVE = $80000021;
var
  Tag: DWORD;
begin
  Result := ASearch.FindData.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT <> 0;
  if not Result then Exit;
  Tag := ASearch.FindData.dwReserved0;
  Result := (Tag and $FFFF0FFF <> DWORD(TAG_CLOUD)) and (Tag <> DWORD(TAG_ONEDRIVE));
end;

{ Pasta de rede: quem guarda o arquivo e' o servidor, e ler nao ocupa este computador. }
function OnNetwork(const APath: string): Boolean;
begin
  Result := (StartsStr('\\', APath) and not StartsStr('\\?\', APath)) or
    (GetDriveType(PChar(Copy(APath, 1, 2) + '\')) = DRIVE_REMOTE);
end;

function OnVirtualDisk(const APath: string): Boolean;
begin
  if (CloudTestVirtualRoot <> '') and StartsText(CloudTestVirtualRoot, APath) then Exit(True);
  Result := (Length(APath) > 2) and (APath[2] = ':') and (Pos(UpCase(APath[1]), GoogleLetters) > 0);
end;

function WasRead(const APath: string): Boolean;
begin
  GLock.Enter;
  try
    Result := GRead.ContainsKey(AnsiUpperCase(APath));
  finally
    GLock.Leave;
  end;
end;

procedure MarkRead(const APath: string);
begin
  GLock.Enter;
  try
    GRead.AddOrSetValue(AnsiUpperCase(APath), True);
  finally
    GLock.Leave;
  end;
end;

function CloudStateOf(const APath: string; AAttr: DWORD; const ASize: Int64): TCloudState;
begin
  Result := csLocal;
  if (ASize <= 0) or (AAttr = INVALID_FILE_ATTRIBUTES) or (AAttr and FILE_ATTRIBUTE_DIRECTORY <> 0) then Exit;
  if CloudAttrOnline(AAttr) then
  begin
    if not WasRead(APath) and not OnNetwork(APath) then Result := csOnline;
  end
  else if OnVirtualDisk(APath) and not WasRead(APath) then Result := csMaybe;
end;

function CloudItemOf(const APath: string): TCloudItem;
var
  D: TWin32FileAttributeData;
begin
  Result := Default(TCloudItem);
  Result.Path := ExpandFileName(APath);
  if not GetFileAttributesEx(PChar(Result.Path), GetFileExInfoStandard, @D) then Exit;
  Result.Size := Int64(D.nFileSizeHigh) shl 32 or D.nFileSizeLow;
  Result.State := CloudStateOf(Result.Path, D.dwFileAttributes, Result.Size);
end;

function CloudStateOf(const APath: string): TCloudState;
begin
  Result := CloudItemOf(APath).State;
end;

function CloudTotal(const AItems: TCloudItems): Int64;
var
  I: TCloudItem;
begin
  Result := 0;
  for I in AItems do Inc(Result, I.Size);
end;

{ --- trazer o conteudo ------------------------------------------------------------- }

type
  { Dividido entre quem pediu e quem le: se a leitura nao voltar depois do Cancelar, quem pediu segue em
    frente e a thread termina sozinha quando o Windows responder. }
  IFetch = interface
    procedure Run;
    procedure Stop;
    function Wait(AMs: Cardinal): Boolean;
    function Position: Int64;
    function Error: DWORD;
  end;

  TFetch = class(TInterfacedObject, IFetch)
  private
    FPath: string;
    FDone: TEvent;
    FPos: Int64;
    FError: DWORD;
    FStop: Integer;
    { Int64: o identificador cabe em 32 e em 64 bits. }
    FThread: Int64;
    procedure Read;
  public
    constructor Create(const APath: string);
    destructor Destroy; override;
    procedure Run;
    procedure Stop;
    function Wait(AMs: Cardinal): Boolean;
    function Position: Int64;
    function Error: DWORD;
  end;

constructor TFetch.Create(const APath: string);
begin
  inherited Create;
  FPath := APath;
  FDone := TEvent.Create(nil, True, False, '');
end;

destructor TFetch.Destroy;
begin
  if FThread <> 0 then CloseHandle(THandle(FThread));
  FDone.Free;
  inherited;
end;

procedure TFetch.Run;
begin
  try
    { Para CancelSynchronousIo. }
    TInterlocked.Exchange(FThread, Int64(OpenThreadHandle(THREAD_TERMINATE, False, GetCurrentThreadId)));
    Read;
  except
    on Exception do FError := ERROR_READ_FAULT;
  end;
  FDone.SetEvent;
end;

procedure TFetch.Read;
var
  H: THandle;
  Buf: TBytes;
  Got: DWORD;
  Size: Int64;
  Path: string;
begin
  Path := FPath;
  if (Length(Path) >= MAX_PATH - 12) and not StartsStr('\\', Path) then Path := '\\?\' + Path;
  H := CreateFile(PChar(Path), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_FLAG_SEQUENTIAL_SCAN, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    FError := GetLastError;
    Exit;
  end;
  try
    SetLength(Buf, BLOCK);
    while FStop = 0 do
    begin
      if not ReadFile(H, Buf[0], BLOCK, Got, nil) then
      begin
        FError := GetLastError;
        if FError = ERROR_SUCCESS then FError := ERROR_READ_FAULT;
        Exit;
      end;
      if Got = 0 then Break;
      TInterlocked.Add(FPos, Int64(Got));
    end;
    { Acabou antes do fim: o conteudo nao veio inteiro. }
    if (FStop = 0) and GetFileSizeEx(H, Size) and (FPos < Size) then FError := ERROR_HANDLE_EOF;
  finally
    CloseHandle(H);
  end;
end;

procedure TFetch.Stop;
var
  H: THandle;
begin
  TInterlocked.Exchange(FStop, 1);
  H := THandle(TInterlocked.Read(FThread));
  if H <> 0 then CancelSynchronousIo(H);
end;

function TFetch.Wait(AMs: Cardinal): Boolean;
begin
  Result := FDone.WaitFor(AMs) = wrSignaled;
end;

function TFetch.Position: Int64;
begin
  Result := TInterlocked.Read(FPos);
end;

function TFetch.Error: DWORD;
begin
  Result := FError;
end;

procedure StartFetch(const AFetch: IFetch);
begin
  TThread.CreateAnonymousThread(
    procedure
    begin
      AFetch.Run;
    end).Start;
end;

{ Quanto do arquivo ja' ocupa espaco aqui: serve para mostrar o andamento quando o Windows so' entrega o
  primeiro bloco depois de baixar tudo. }
function BytesOnDisk(const APath: string): Int64;
var
  Hi, Lo: DWORD;
begin
  Hi := 0;
  SetLastError(ERROR_SUCCESS);
  Lo := GetCompressedFileSize(PChar(APath), @Hi);
  if (Lo = INVALID_FILE_SIZE) and (GetLastError <> ERROR_SUCCESS) then Exit(0);
  Result := Int64(Hi) shl 32 or Lo;
end;

procedure CloudFetch(const AItems: TCloudItems; const AProgress: TConvertProgress; const ACancel: TConvertCancel);
const
  GIVE_UP_MS = 2000;
var
  F: IFetch;
  I: TCloudItem;
  Total, Before, Here: Int64;
  E: EOSError;
  Since, Tick: UInt64;
begin
  Total := CloudTotal(AItems);
  Before := 0;
  for I in AItems do
  begin
    if Assigned(ACancel) and ACancel() then Abort;
    F := TFetch.Create(I.Path);
    StartFetch(F);
    Here := 0;
    Tick := 0;
    while not F.Wait(50) do
    begin
      if Assigned(ACancel) and ACancel() then
      begin
        Since := GetTickCount64;
        { De novo a cada volta: a leitura pode ter comecado logo depois do pedido. }
        repeat
          F.Stop;
        until F.Wait(50) or (GetTickCount64 - Since > GIVE_UP_MS);
        Abort;
      end;
      if GetTickCount64 - Tick >= 250 then
      begin
        Tick := GetTickCount64;
        Here := Max(Here, F.Position);
        if I.State = csOnline then Here := Max(Here, BytesOnDisk(I.Path));
        if Assigned(AProgress) then AProgress(Before + Min(Here, I.Size), Total);
      end;
    end;
    if F.Error <> 0 then
    begin
      E := EOSError.Create(I.Path + ': ' + SysErrorMessage(F.Error));
      E.ErrorCode := F.Error;
      raise E;
    end;
    { O atributo saiu: dele se sabe se o arquivo voltar a ficar so' na nuvem. Nos outros, so' lembrando. }
    if CloudStateOf(I.Path) <> csLocal then MarkRead(I.Path);
    Inc(Before, I.Size);
    if Assigned(AProgress) then AProgress(Before, Total);
  end;
end;

initialization
  GLock := TCriticalSection.Create;
  GRead := TDictionary<string, Boolean>.Create;

end.
