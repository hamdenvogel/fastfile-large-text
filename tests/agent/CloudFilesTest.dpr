program CloudFilesTest;

{ Pastas da nuvem e arquivos "somente online" (uCloudFiles, uCloudUi). O proprio teste faz o papel do
  OneDrive: registra uma pasta temporaria como raiz de sincronizacao (Cloud Files API do Windows) e cria
  nela arquivos sem conteudo, entregues so' quando alguem le. Nenhum arquivo do usuario e' tocado. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.UITypes, System.IOUtils, System.StrUtils,
  System.Math, System.SyncObjs, Winapi.ShellAPI, Vcl.Forms,
  uI18n, uAppErrors, uUserPrefs, uFileFormatConvert, uConvertBatch, uAgentPrefs, uAgentTools, uSmoothLoading,
  uConvertTab, uCloudFiles, uCloudUi;

{ --- Cloud Files API ---------------------------------------------------------------- }

type
  TCfRegistration = record
    StructSize: Cardinal;
    ProviderName, ProviderVersion: PWideChar;
    Identity: Pointer;
    IdentityLength: DWORD;
    FileIdentity: Pointer;
    FileIdentityLength: DWORD;
    ProviderId: TGUID;
  end;

  TCfPolicies = record
    StructSize: Cardinal;
    Hydration, HydrationModifier, Population, PopulationModifier: Word;
    InSync, HardLink, Management: DWORD;
  end;

  TCfInfo = record
    StructSize: DWORD;
    ConnectionKey: Int64;
    Context: Pointer;
    VolumeGuid, VolumeDos: PWideChar;
    VolumeSerial: DWORD;
    RootFileId: Int64;
    RootIdentity: Pointer;
    RootIdentityLength: DWORD;
    FileId, FileSize: Int64;
    FileIdentity: Pointer;
    FileIdentityLength: DWORD;
    Path: PWideChar;
    TransferKey: Int64;
    Priority: Byte;
    Vector, Process: Pointer;
    RequestKey: Int64;
  end;
  PCfInfo = ^TCfInfo;

  TCfFetch = record
    ParamSize: Cardinal;
    Pad: Cardinal;
    Flags: Int64;
    Offset, Length, OptOffset, OptLength: Int64;
  end;
  PCfFetch = ^TCfFetch;

  TCfCallback = record
    Kind: Integer;
    Proc: Pointer;
  end;

  TCfOperation = record
    StructSize: Cardinal;
    Kind: Integer;
    ConnectionKey, TransferKey: Int64;
    Vector, Status: Pointer;
    RequestKey: Int64;
  end;

  TCfTransfer = record
    ParamSize, Pad: Cardinal;
    Flags: DWORD;
    Status: Integer;
    Buffer: Pointer;
    Offset, Length: Int64;
  end;

  TCfPlaceholder = record
    Name: PWideChar;
    Created, Accessed, Written, Changed: Int64;
    Attributes, Pad: DWORD;
    Size: Int64;
    Identity: Pointer;
    IdentityLength, Flags: DWORD;
    Result: HRESULT;
    Usn: Int64;
  end;

function CfRegisterSyncRoot(APath: PWideChar; const AReg: TCfRegistration; const APol: TCfPolicies; AFlags: DWORD): HRESULT;
  stdcall; external 'cldapi.dll' delayed;
function CfUnregisterSyncRoot(APath: PWideChar): HRESULT; stdcall; external 'cldapi.dll' delayed;
function CfConnectSyncRoot(APath: PWideChar; ATable, AContext: Pointer; AFlags: DWORD; out AKey: Int64): HRESULT; stdcall;
  external 'cldapi.dll' delayed;
function CfDisconnectSyncRoot(AKey: Int64): HRESULT; stdcall; external 'cldapi.dll' delayed;
function CfCreatePlaceholders(ABase: PWideChar; var AInfo: TCfPlaceholder; ACount, AFlags: DWORD; out ADone: DWORD): HRESULT;
  stdcall; external 'cldapi.dll' delayed;
function CfExecute(const AOp: TCfOperation; var AParams: TCfTransfer): HRESULT; stdcall; external 'cldapi.dll' delayed;

type
  TServe = (svOk, svStuck, svFail);
  TAnswer = (anNone, anYes, anNo, anCancel);

var
  Checks, Fails, Calls, Asked: Integer;
  Serve: TServe;
  Answer: TAnswer;
  LastText: string;
  Root: string;
  Key: Int64;
  StopWaiting: TEvent;

procedure Check(AOk: Boolean; const AName: string);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

{ O byte de cada posicao: nunca igual entre blocos trocados de lugar. }
function ByteAt(const APos: Int64): Byte;
begin
  Result := Byte((APos * 7 + APos shr 12 + APos shr 20) mod 251);
end;

procedure OnFetch(AInfo: PCfInfo; AFetch: PCfFetch); stdcall;
var
  Op: TCfOperation;
  T: TCfTransfer;
  Buf: TBytes;
  Pos, Stop: Int64;
  I, N: Integer;
begin
  TInterlocked.Increment(Calls);
  Op := Default(TCfOperation);
  Op.StructSize := SizeOf(Op);
  Op.ConnectionKey := AInfo.ConnectionKey;
  Op.TransferKey := AInfo.TransferKey;
  Op.RequestKey := AInfo.RequestKey;
  T := Default(TCfTransfer);
  T.ParamSize := SizeOf(T);
  if Serve = svStuck then StopWaiting.WaitFor(20000);
  if Serve <> svOk then
  begin
    T.Status := Integer($C000CF0A);     { STATUS_CLOUD_FILE_NETWORK_UNAVAILABLE }
    T.Offset := AFetch.Offset;
    T.Length := AFetch.Length;
    CfExecute(Op, T);
    Exit;
  end;
  Pos := AFetch.Offset;
  Stop := Min(AInfo.FileSize, AFetch.Offset + AFetch.Length);
  while Pos < Stop do
  begin
    N := Min(4 * 1024 * 1024, Stop - Pos);
    SetLength(Buf, N);
    for I := 0 to N - 1 do Buf[I] := ByteAt(Pos + I);
    T.Status := 0;
    T.Buffer := @Buf[0];
    T.Offset := Pos;
    T.Length := N;
    if Failed(CfExecute(Op, T)) then Exit;
    Inc(Pos, N);
  end;
end;

function Connect: Boolean;
var
  Reg: TCfRegistration;
  Pol: TCfPolicies;
  Table: array[0..1] of TCfCallback;
  R: HRESULT;
const
  ID: AnsiString = 'fastfile-test';
begin
  Reg := Default(TCfRegistration);
  Reg.StructSize := SizeOf(Reg);
  Reg.ProviderName := 'FastFileTest';
  Reg.ProviderVersion := '1';
  Reg.Identity := PAnsiChar(ID);
  Reg.IdentityLength := Length(ID);
  Reg.ProviderId := StringToGUID('{6B1C4D0E-4A0C-4C0B-9B0B-5E2C0C1F7A11}');
  Pol := Default(TCfPolicies);
  Pol.StructSize := SizeOf(Pol);
  Pol.Hydration := 1;        { progressiva, como o OneDrive }
  Pol.Population := 2;
  R := CfRegisterSyncRoot(PChar(Root), Reg, Pol, 2);
  if Failed(R) then Writeln('CfRegisterSyncRoot ', IntToHex(R, 8));
  Result := Succeeded(R);
  if not Result then Exit;
  Table[0].Kind := 0;
  Table[0].Proc := @OnFetch;
  Table[1].Kind := -1;
  Table[1].Proc := nil;
  R := CfConnectSyncRoot(PChar(Root), @Table, nil, 0, Key);
  if Failed(R) then Writeln('CfConnectSyncRoot ', IntToHex(R, 8));
  Result := Succeeded(R);
end;

function Online(const AName: string; const ASize: Int64): string;
var
  P: TCfPlaceholder;
  Done: DWORD;
  R: HRESULT;
  T: TFileTime;
begin
  GetSystemTimeAsFileTime(T);
  P := Default(TCfPlaceholder);
  P.Name := PChar(AName);
  P.Written := Int64(T);
  P.Created := P.Written;
  P.Accessed := P.Written;
  P.Changed := P.Written;
  P.Attributes := FILE_ATTRIBUTE_NORMAL;
  P.Size := ASize;
  P.Identity := PChar(AName);
  P.IdentityLength := Length(AName) * 2;
  P.Flags := 2;
  R := CfCreatePlaceholders(PChar(Root), P, 1, 0, Done);
  Check(Succeeded(R) and (Done = 1), 'criar ' + AName + ' ' + IntToHex(R, 8));
  Result := Root + '\' + AName;
end;

{ --- apoio -------------------------------------------------------------------------- }

function SameContent(const APath: string; const ASize: Int64): Boolean;
var
  B: TBytes;
  I: Integer;
begin
  B := TFile.ReadAllBytes(APath);
  if Length(B) <> ASize then Exit(False);
  for I := 0 to High(B) do
    if B[I] <> ByteAt(I) then Exit(False);
  Result := True;
end;

function Reply(const AText: string; AMany: Boolean): Integer;
begin
  Inc(Asked);
  LastText := AText;
  case Answer of
    anYes: Result := mrYes;
    anCancel: Result := mrCancel;
  else
    Result := mrNo;
  end;
end;

procedure Expect(AAnswer: TAnswer);
begin
  Answer := AAnswer;
  Asked := 0;
  Calls := 0;
  LastText := '';
end;

{ --- testes ------------------------------------------------------------------------- }

procedure TestFolders;
var
  P: TArray<string>;
  F: TCloudFolder;
  Before: Integer;
begin
  P := DropboxPathsOf('{"personal": {"path": "C:\\Users\\Jos\u00e9\\Dropbox", "host": 1}, ' +
    '"business": {"path": "D:\\Dropbox (Empresa)", "is_team": true}}');
  Check((Length(P) = 2) and (P[0] = 'C:\Users\José\Dropbox') and (P[1] = 'D:\Dropbox (Empresa)'), 'Dropbox: caminhos');
  Check(DropboxPathsOf('{"personal": {"host": 1}, "x": 3}') = nil, 'Dropbox: sem caminho');
  Check((DropboxPathsOf('') = nil) and (DropboxPathsOf('{"per') = nil) and (DropboxPathsOf('[1]') = nil), 'Dropbox: JSON ruim');
  { Uma conta do OneDrive pelo ambiente; repetida, entra uma vez; sem pasta, nao entra. }
  ForceDirectories(Root + ' OD\OneDrive - Empresa');
  SetEnvironmentVariable('OneDriveCommercial', PChar(Root + ' OD\OneDrive - Empresa\'));
  SetEnvironmentVariable('OneDriveConsumer', PChar(Root + ' nao existe'));
  Before := 0;
  for F in FindCloudFolders do
  begin
    Check(DirectoryExists(F.Path) and (F.Name <> ''), 'pasta ' + F.Path);
    if SameText(F.Path, Root + ' OD\OneDrive - Empresa') then
    begin
      Inc(Before);
      Check(F.Name = 'OneDrive - Empresa', 'nome da conta: ' + F.Name);
    end;
  end;
  Check(Before = 1, 'OneDrive da empresa aparece uma vez');
  RemoveDir(Root + ' OD\OneDrive - Empresa');
  RemoveDir(Root + ' OD');
end;

procedure TestListing(const ASmall, ABig: string);
var
  Prefs: TAgentPrefs;
  Roots, Files, Online: TStringList;
  S: TSearchRec;
begin
  Calls := 0;
  Check((CloudStateOf(ASmall) = csOnline) and (CloudStateOf(ABig) = csOnline), 'somente online');
  Check(CloudStateOf(Root + '\local.txt') = csLocal, 'arquivo comum');
  Check(CloudStateOf(Root + '\nao existe') = csLocal, 'arquivo que nao existe');
  Check(FindFirst(ASmall, faAnyFile, S) = 0, 'FindFirst');
  Check(CloudAttrOnline(S.FindData.dwFileAttributes), 'atributo na listagem');
  Check(not IsLinkEntry(S), 'arquivo da nuvem nao e'' atalho');
  FindClose(S);
  ShellExecute(0, nil, 'cmd.exe', PChar('/c mklink /J "' + Root + ' J" "' + Root + '"'), nil, SW_HIDE);
  while not DirectoryExists(Root + ' J') do Sleep(10);
  Check((FindFirst(Root + ' J', faAnyFile, S) = 0) and IsLinkEntry(S), 'juncao e'' atalho');
  FindClose(S);
  RemoveDir(Root + ' J');

  Prefs := DefaultAgentPrefs;
  Prefs.Mask := '*';
  Roots := TStringList.Create;
  Files := TStringList.Create;
  Online := TStringList.Create;
  try
    Roots.Add('D|' + Root);
    AgentExpandRoots(Roots, Prefs, Files, nil, False, Online);
    Check((Files.Count = 1) and SameText(ExtractFileName(Files[0]), 'local.txt'), 'pasta: so'' o local');
    Check(Online.Count = 2, 'pasta: os da nuvem a parte ' + IntToStr(Online.Count));
    Files.Clear;
    AgentExpandRoots(Roots, Prefs, Files, nil, False, nil, True);
    Check(Files.Count = 3, 'so'' nomes: todos ' + IntToStr(Files.Count));
    Files.Clear;
    Online.Clear;
    Roots.Text := 'F|' + ASmall;
    AgentExpandRoots(Roots, Prefs, Files, nil, False, Online);
    Check((Files.Count = 0) and (Online.Count = 1), 'arquivo escolhido um a um');
  finally
    Online.Free;
    Files.Free;
    Roots.Free;
  end;
  Check(Length(FindFilesToConvert(Root, '', True, nil)) = 3, 'converter: lista');
  Check(Calls = 0, 'listar e consultar nao baixa');
end;

procedure TestStuck(const APath: string);
var
  T: UInt64;
  Stopped: Boolean;
begin
  Serve := svStuck;
  StopWaiting.ResetEvent;
  Stopped := False;
  T := GetTickCount64;
  try
    CloudFetch([CloudItemOf(APath)], nil,
      function: Boolean
      begin
        Result := GetTickCount64 - T > 300;
      end);
  except
    on EAbort do Stopped := True;
  end;
  Check(Stopped, 'cancelar com a rede parada');
  Check(GetTickCount64 - T < 1800, 'cancelar responde logo: ' + IntToStr(GetTickCount64 - T) + ' ms');
  StopWaiting.SetEvent;
  Check(CloudStateOf(APath) = csOnline, 'cancelado continua na nuvem');

  Serve := svFail;
  Stopped := False;
  try
    CloudFetch([CloudItemOf(APath)], nil, nil);
  except
    on E: EOSError do
    begin
      Stopped := True;
      Check(StartsStr(TrText('Err.Cloud'), UserErrorText(E, 'teste')), 'mensagem de erro: ' + IntToStr(E.ErrorCode));
    end;
  end;
  Check(Stopped, 'erro do servico');
  Serve := svOk;
end;

procedure TestReady(const ASmall, ABig: string; const ABigSize: Int64);
var
  V: TUserPrefValues;
  Prefs: TAgentPrefs;
  Roots: TStringList;
  Last: Int64;
  Ordered: Boolean;
  Third: string;
begin
  CloudTestAnswer := Reply;
  Expect(anNo);
  Check(CloudReady(['', Root + '\local.txt', Root + '\nao existe']) and (Asked = 0), 'comuns: sem pergunta');
  Check(not CloudReady([ABig]) and (Asked = 1) and (Calls = 0), 'recusar nao baixa');
  Check((Pos(ExtractFileName(ABig), LastText) > 0) and (Pos('%', LastText) = 0), 'pergunta diz o arquivo');
  Expect(anNo);
  Check(CloudReady([ASmall]) and (Asked = 0), 'pequeno: baixa sem perguntar');
  Check((CloudStateOf(ASmall) = csLocal) and SameContent(ASmall, 3001), 'pequeno: conteudo');

  { Pastas: recusar segue sem eles e nao repete a pergunta; escolhido um a um, repete. }
  Prefs := DefaultAgentPrefs;
  Prefs.Mask := '*';
  Roots := TStringList.Create;
  try
    Roots.Add('D|' + Root);
    Expect(anCancel);
    Check(not CloudPrepareRoots(Roots, Prefs) and (Asked = 1), 'pasta: cancelar');
    Expect(anNo);
    Check(CloudPrepareRoots(Roots, Prefs) and (Asked = 1), 'pasta: seguir sem eles');
    Check(CloudPrepareRoots(Roots, Prefs) and (Asked = 1), 'pasta: nao pergunta de novo');
    Roots.Text := 'F|' + ABig;
    Check(CloudPrepareRoots(Roots, Prefs) and (Asked = 2) and (Calls = 0), 'arquivo: pergunta de novo');
  finally
    Roots.Free;
  end;

  Serve := svFail;
  Expect(anYes);
  Check(not CloudReady([ABig]) and (Asked = 2) and StartsStr(TrText('Err.Cloud'), LastText), 'falha avisada: ' + LastText);
  Serve := svOk;

  { O conteudo inteiro, com progresso que so' cresce. }
  Last := -1;
  Ordered := True;
  CloudFetch([CloudItemOf(ABig)],
    procedure(const ADone, ATotal: Int64)
    begin
      Ordered := Ordered and (ADone >= Last) and (ADone <= ATotal) and (ATotal = ABigSize);
      Last := ADone;
    end, nil);
  Check(Ordered and (Last = ABigSize), 'progresso');
  Check((CloudStateOf(ABig) = csLocal) and SameContent(ABig, ABigSize), 'grande: conteudo');
  Expect(anNo);
  Check(CloudReady([ABig]) and (Asked = 0) and (Calls = 0), 'ja'' baixado: sem pergunta');

  { Preferencia desligada: baixa sem perguntar. }
  Third := Online('terceiro.bin', 11 * 1024 * 1024);
  V := GetUserPrefValues;
  V.AskCloudDownload := False;
  SetUserPrefValues(V);
  Expect(anNo);
  Check(CloudReady([Third]) and (Asked = 0) and (CloudStateOf(Third) = csLocal), 'preferencia: sempre baixar');
  V.AskCloudDownload := True;
  SetUserPrefValues(V);
  CloudTestAnswer := nil;
end;

{ Converter: a pasta inteira, com uma pergunta so'; recusados saem da lista, baixados entram examinados. }
procedure TestConvert;
var
  Host: TForm;
  Tab: TConvertTab;
  Before, I: Integer;
  A, B: string;
  Good: Boolean;
begin
  { A aba comeca so' com os tipos de texto: local.txt e pequeno.txt. }
  Before := Length(FindFilesToConvert(Root, '*.txt', True, nil));
  Check(Before = 2, 'converter: arquivos locais');
  A := Online('a_primeiro.txt', 5000);
  B := Online('z_ultimo.txt', 7001);
  CloudTestAnswer := Reply;
  Host := TForm.CreateNew(nil);
  try
    Tab := TConvertTab.CreateTool(Host);
    Tab.Parent := Host;
    Expect(anNo);
    Tab.AddPaths([Root]);
    Check((Asked = 1) and (Calls = 0) and (Length(Tab.Items) = Before), 'converter: recusados fora da lista ' + IntToStr(Asked) + ' ' + IntToStr(Calls) + ' ' + IntToStr(Length(Tab.Items)));
    Expect(anYes);
    Tab.AddPaths([Root]);
    Check((Asked = 1) and (Length(Tab.Items) = Before + 2), 'converter: baixados na lista');
    Good := True;
    for I := 0 to High(Tab.Items) do Good := Good and (Tab.Items[I].Size > 0) and (Tab.Items[I].Enc <> '');
    Check(Good and Tab.Contains(A) and Tab.Contains(B), 'converter: todos examinados');
    Check(SameContent(A, 5000) and SameContent(B, 7001), 'converter: conteudo');
  finally
    Host.Free;
    CloudTestAnswer := nil;
  end;
end;

{ Disco virtual do Google Drive: sem atributo. Arquivo esparso de 5 GB: posicoes acima de 4 GB. }
procedure TestVirtual;
const
  SIZE = Int64(5) * 1024 * 1024 * 1024 + 77;
var
  F: TFileStream;
  P: string;
  N: DWORD;
  Last: Int64;
  Steps: Integer;
  T: UInt64;
begin
  P := Root + ' V\virtual.bin';
  ForceDirectories(ExtractFilePath(P));
  F := TFileStream.Create(P, fmCreate);
  try
    Check(DeviceIoControl(F.Handle, $900C4, nil, 0, nil, 0, N, nil), 'esparso');
    F.Size := SIZE;
  finally
    F.Free;
  end;
  CloudTestVirtualRoot := ExtractFilePath(P);
  Check(CloudStateOf(P) = csMaybe, 'disco virtual: talvez');
  Last := 0;
  Steps := 0;
  T := GetTickCount64;
  CloudFetch([CloudItemOf(P)],
    procedure(const ADone, ATotal: Int64)
    begin
      if ADone < Last then Steps := -1000;
      Last := ADone;
      Inc(Steps);
    end, nil);
  Writeln('5 GB lidos em ', GetTickCount64 - T, ' ms');
  Check((Last = SIZE) and (Steps > 1), 'mais de 4 GB');
  Check(CloudStateOf(P) = csLocal, 'disco virtual: lido nesta sessao');
  CloudTestVirtualRoot := '';
  DeleteFile(P);
  RemoveDir(ExtractFilePath(P));
end;

procedure TestPrefs;
var
  V: TUserPrefValues;
  Ini: string;
begin
  Ini := Root + ' prefs.ini';
  LoadUserPrefs(Ini);
  Check(PrefAskCloudDownload, 'padrao: perguntar');
  V := GetUserPrefValues;
  V.AskCloudDownload := False;
  SetUserPrefValues(V);
  SaveUserPrefs(Ini);
  V.AskCloudDownload := True;
  SetUserPrefValues(V);
  LoadUserPrefs(Ini);
  Check(not PrefAskCloudDownload, 'gravada e lida');
  DeleteFile(Ini);
  LoadUserPrefs(Ini);
  Check(PrefAskCloudDownload, 'sem o arquivo: padrao');
  DeleteFile(Ini);
end;

procedure TestLanguages;
const
  KEYS: array[0..11] of string = ('Cloud.Menu', 'Cloud.None', 'Cloud.Title', 'Cloud.AskOnline: %s', 'Cloud.AskMaybe: %s',
    'Cloud.AskMany: %s %s', 'Cloud.Always', 'Cloud.Loading', 'Prefs.AskCloudDownload', 'Err.Cloud', 'Cloud.Help',
    'Tip.CloudFolders');
var
  L, Old: TAppLanguage;
  I: Integer;
  V, E: string;
begin
  Old := GetCurrentLanguage;
  for L := Low(TAppLanguage) to High(TAppLanguage) do
    for I := 0 to High(KEYS) do
    begin
      SetCurrentLanguage(alEnglish);
      E := TrText(KEYS[I]);
      SetCurrentLanguage(L);
      V := TrText(KEYS[I]);
      Check((V <> '') and (V <> KEYS[I]) and ((L = alEnglish) or (V <> E)) and (Pos('??', V) = 0) and (Pos(#$FFFD, V) = 0),
        AppLanguageCode(L) + ': ' + KEYS[I] + ' = ' + V);
      Check(Length(SplitString(V, '%')) = Length(SplitString(KEYS[I], '%')), AppLanguageCode(L) + ': %s em ' + KEYS[I]);
    end;
  SetCurrentLanguage(Old);
end;

const
  BIG = 25 * 1024 * 1024 + 123;
var
  Small, Large, F: string;
begin
  Application.Initialize;
  StopWaiting := TEvent.Create(nil, True, False, '');
  Root := TPath.Combine(TPath.GetTempPath, 'fastfile_cloud_test_' + IntToStr(GetCurrentProcessId));
  ForceDirectories(Root);
  try
    try
      TestPrefs;
      TestLanguages;
      TestFolders;
      TestVirtual;
      if not Connect then
        Check(False, 'provedor de teste')
      else
      try
        TFile.WriteAllText(Root + '\local.txt', 'abc');
        Small := Online('pequeno.txt', 3001);
        Large := Online('grande.bin', BIG);
        TestListing(Small, Large);
        TestStuck(Large);
        TestReady(Small, Large, BIG);
        TestConvert;
      finally
        StopWaiting.SetEvent;
        CfDisconnectSyncRoot(Key);
      end;
    except
      on E: Exception do
      begin
        Inc(Fails);
        Writeln('FAIL ', E.ClassName, ': ', E.Message);
      end;
    end;
  finally
    CfUnregisterSyncRoot(PChar(Root));
    for F in TDirectory.GetFiles(Root) do DeleteFile(F);
    RemoveDir(Root);
    Check(not DirectoryExists(Root), 'nada sobrou');
  end;
  Writeln(Format('CloudFilesTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
