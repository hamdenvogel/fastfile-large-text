program AiServerTest;

{ AI server set in Preferences: address parsing, request body and real round trips against a
  mock server on this PC. The address is never blank here, so the FastFile gateway is not called. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, IdHTTPServer, IdContext, IdCustomHTTPServer,
  IdSocketHandle, IdGlobal, uUserPrefs, uAppLog, uFastFileAIClient;

type
  TMock = class
    Server: TIdHTTPServer;
    Hits, RedirectedHits: Integer;
    LastBody: string;
    constructor Create;
    destructor Destroy; override;
    procedure Handle(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
      AResponse: TIdHTTPResponseInfo);
  end;

const
  PORT = 18434;
  BASE = 'http://127.0.0.1:18434';

var
  Checks, Fails: Integer;
  Mock: TMock;

procedure Check(const Name: string; Value: Boolean);
begin
  Inc(Checks);
  if not Value then
  begin
    Inc(Fails);
    Writeln('FAIL: ', Name);
  end;
end;

constructor TMock.Create;
begin
  Server := TIdHTTPServer.Create(nil);
  Server.OnCommandGet := Handle;
  with Server.Bindings.Add do
  begin
    IP := '127.0.0.1';
    Port := AiServerTest.PORT;
  end;
  Server.Active := True;
end;

destructor TMock.Destroy;
begin
  Server.Active := False;
  Server.Free;
  inherited;
end;

procedure TMock.Handle(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
  AResponse: TIdHTTPResponseInfo);
var
  Reader: TStreamReader;
begin
  Inc(Hits);
  LastBody := '';
  if ARequest.PostStream <> nil then
  begin
    ARequest.PostStream.Position := 0;
    Reader := TStreamReader.Create(ARequest.PostStream, TEncoding.UTF8);
    try
      LastBody := Reader.ReadToEnd;
    finally
      Reader.Free;
    end;
  end;
  AResponse.ContentType := 'application/json';
  AResponse.CharSet := 'utf-8';
  if ARequest.Document = '/contract' then
    AResponse.ContentText := '{"resposta":"ol'#$00E1'"}'
  else if ARequest.Document = '/api/generate' then
    AResponse.ContentText := '{"model":"m","created_at":"x","response":"{\"tool\":\"list\"}","done":true}'
  else if ARequest.Document = '/redirect' then
    AResponse.Redirect(BASE + '/elsewhere')
  else if ARequest.Document = '/elsewhere' then
  begin
    Inc(RedirectedHits);
    AResponse.ContentText := '{"resposta":"wrong host"}';
  end
  else
  begin
    AResponse.ResponseNo := 404;
    AResponse.ContentText := '{"error":"model not found"}';
  end;
end;

procedure Good(const AUrl, AHost: string; APort: Word; const APath: string; ASecure, ALoop: Boolean);
var
  S: TFastFileAIServer;
begin
  Check('accepts ' + AUrl, FastFileAIParseServerUrl(AUrl, S) and S.Custom and
    (S.Host = AHost) and (S.Port = APort) and (S.Path = APath) and
    (S.Secure = ASecure) and (S.Loopback = ALoop));
end;

procedure Bad(const AUrl: string);
var
  S: TFastFileAIServer;
begin
  Check('rejects "' + AUrl + '"', not FastFileAIParseServerUrl(AUrl, S));
end;

procedure UseServer(const AUrl, AModel: string);
var
  V: TUserPrefValues;
begin
  V := GetUserPrefValues;
  V.AiServerUrl := AUrl;
  V.AiServerModel := AModel;
  SetUserPrefValues(V);
end;

procedure PayloadChecks;
var
  J: TJSONObject;
  Prompt: string;
  C: Char;
  T0: UInt64;

  function Context(ALen: Integer): Integer;
  var
    O: TJSONObject;
  begin
    O := TJSONObject.ParseJSONValue(string(UTF8String(
      FastFileAIBuildPayload(StringOfChar('a', ALen), 'm')))) as TJSONObject;
    try
      Result := O.GetValue<Integer>('options.num_ctx');
    finally
      O.Free;
    end;
  end;

begin
  Check('gateway body unchanged', FastFileAIBuildPayload('a"b', '') = '{"prompt":"a\"b"}');
  Prompt := 'a"b\c'#13#10#9 + #$00E7#$65E5;
  J := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(
    BytesOf(FastFileAIBuildPayload(Prompt, 'llama3.1')))) as TJSONObject;
  try
    Check('ollama body is JSON', J <> nil);
    if J <> nil then
    begin
      Check('model', J.GetValue<string>('model') = 'llama3.1');
      Check('stream off', not J.GetValue<Boolean>('stream'));
      Check('prompt', J.GetValue<string>('prompt') = Prompt);
    end;
  finally
    J.Free;
  end;
  { Every control character, next to each other and at both ends. }
  Prompt := '';
  for C := #1 to #40 do Prompt := Prompt + C + C + 'x' + C;
  J := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(
    BytesOf(FastFileAIBuildPayload(Prompt, 'm')))) as TJSONObject;
  try
    Check('control characters', (J <> nil) and (J.GetValue<string>('prompt') = Prompt));
  finally
    J.Free;
  end;
  { Took minutes when each character copied the whole text again. }
  T0 := GetTickCount64;
  FastFileAIBuildPayload(StringOfChar('a', 500000), 'm');
  Check('long text is quick', GetTickCount64 - T0 < 3000);
  Check('small context', Context(100) = 8192);
  Check('medium context', Context(30000) = 16384);
  Check('context cap', Context(500000) = 32768);
end;

procedure RoundTrips;
var
  Ans: WideString;
  Err: string;
begin
  UseServer(BASE + '/contract', '');
  Check('contract reply', FastFileAIInvokePrompt('oi', Ans, Err) and (Ans = 'ol'#$00E1));
  Check('contract body', Mock.LastBody = '{"prompt":"oi"}');

  UseServer(BASE + '/api/generate', 'm');
  Check('ollama reply', FastFileAIInvokePrompt('oi', Ans, Err) and (Ans = '{"tool":"list"}'));
  Check('ollama body', Pos('"model":"m"', Mock.LastBody) > 0);

  UseServer('http://localhost:18434/contract', '');
  Check('localhost', FastFileAIInvokePrompt('oi', Ans, Err));

  UseServer(BASE + '/missing', '');
  Check('404 fails', not FastFileAIInvokePrompt('oi', Ans, Err));
  { Na tela, a frase padronizada e o servidor; o motivo fica no log. }
  Check('404 explains', (Pos('404', Err) = 0) and (Pos('[127.0.0.1:18434]', Err) > 0) and
    (Pos('404', TAppLog.Text) > 0) and (Pos('model not found', TAppLog.Text) > 0));

  UseServer(BASE + '/redirect', '');
  Check('redirect refused', not FastFileAIInvokePrompt('oi', Ans, Err) and
    (Mock.RedirectedHits = 0));

  Mock.Hits := 0;
  UseServer('localhost:18434/contract', '');
  Check('bad address refused', not FastFileAIInvokePrompt('oi', Ans, Err) and (Mock.Hits = 0) and
    (Pos('localhost:18434/contract', Err) > 0));

  UseServer('http://127.0.0.1:18435/contract', '');
  Check('server down fails', not FastFileAIInvokePrompt('oi', Ans, Err) and
    (Pos('[127.0.0.1:18435]', Err) > 0));
end;

procedure PrefChecks;
var
  Ini, Url, Model: string;
begin
  Ini := ChangeFileExt(ParamStr(0), '.ini');
  try
    UseServer('  https://ia.empresa.local/fastfile ', ' m ');
    SaveUserPrefs(Ini);
    UseServer('http://127.0.0.1:1/', '');
    LoadUserPrefs(Ini);
    PrefAiServer(Url, Model);
    Check('INI round trip', (Url = 'https://ia.empresa.local/fastfile') and (Model = 'm'));
    ResetUserPrefsToDefaults;
    PrefAiServer(Url, Model);
    Check('default is blank', (Url = '') and (Model = ''));
  finally
    System.SysUtils.DeleteFile(Ini);
  end;
end;

begin
  try
    Good('http://localhost:11434/api/generate', 'localhost', 11434, '/api/generate', False, True);
    Good(' HTTPS://IA.Empresa.local/fastfile?k=1#x ', 'ia.empresa.local', 443, '/fastfile?k=1', True, False);
    Good('http://10.0.0.5', '10.0.0.5', 80, '/', False, False);
    Good('http://ia:8080?x=1', 'ia', 8080, '/?x=1', False, False);
    Good('http://[::1]:11434/a', '[::1]', 11434, '/a', False, True);
    Good('http://127.0.0.1/', '127.0.0.1', 80, '/', False, True);
    Good('http://127.example.com/', '127.example.com', 80, '/', False, False);
    Bad('');
    Bad('localhost:11434');
    Bad('ftp://host/');
    Bad('http://');
    Bad('http:///x');
    Bad('http://user:pass@host/');
    Bad('http://host:0/');
    Bad('http://host:70000/');
    Bad('http://host:$50/');
    Bad('http://host:/');
    Bad('http://ho st/');
    Bad('http://host/a b');
    PayloadChecks;
    Mock := TMock.Create;
    try
      RoundTrips;
    finally
      Mock.Free;
    end;
    PrefChecks;
  except
    on E: Exception do
      Check(E.ClassName + ': ' + E.Message, False);
  end;
  Writeln(Format('AiServerTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
