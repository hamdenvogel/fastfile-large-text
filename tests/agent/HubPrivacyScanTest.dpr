program HubPrivacyScanTest;

{ Personal data in the diagnosis: counts, lines and masked samples made by the host, and the
  mask over the texts of the AI. The last part runs a whole diagnosis against a mock AI server
  on this PC and checks that no full value is sent by the host or stays in the report.
  Every value below is a public test number. Writes sample files to a folder in %TEMP% and
  removes it at the end. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, Winapi.Windows, Winapi.ActiveX,
  IdHTTPServer, IdContext, IdCustomHTTPServer, IdSocketHandle, System.JSON,
  uAgentLogScan, uAgentPrivacyScan, uAgentRunHistory, uAgentPrefs, uAgentHubModel, uAgentHub, uUserPrefs, uI18n;

const
  CPF1 = '529.982.247-25';
  CPF2 = '111.444.777-35';
  CPF_BAD = '529.982.247-26';
  CNPJ1 = '11.222.333/0001-81';
  CNPJ_ALPHA = '12.ABC.345/01DE-35';
  CARD1 = '4111 1111 1111 1111';
  CARD_AMEX = '3782 822463 10005';
  MAIL1 = 'joana.silva@example.com';

type
  TMock = class
    Server: TIdHTTPServer;
    Prompts: TStringList;
    constructor Create;
    destructor Destroy; override;
    procedure Handle(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
      AResponse: TIdHTTPResponseInfo);
    function PromptWith(const AText: string): string;
  end;

var
  Checks, Fails: Integer;
  Dir: string;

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

procedure CheckText(const Name, Got, Expected: string);
begin
  Check(Format('%s: got "%s", expected "%s"', [Name, Got, Expected]), Got = Expected);
end;

function Put(const AName, AText: string; AEnc: TEncoding = nil): string;
var
  B: TBytes;
  F: TFileStream;
begin
  Result := Dir + AName;
  F := TFileStream.Create(Result, fmCreate);
  try
    if AEnc <> nil then
    begin
      B := AEnc.GetPreamble;
      if Length(B) > 0 then F.WriteBuffer(B[0], Length(B));
      B := AEnc.GetBytes(AText);
    end
    else
      B := TEncoding.ASCII.GetBytes(AText);
    if Length(B) > 0 then F.WriteBuffer(B[0], Length(B));
  finally
    F.Free;
  end;
end;

procedure Scan(const APaths: array of string; AResult: TPrivacyScanResult);
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    for I := Low(APaths) to High(APaths) do L.Add(APaths[I]);
    Check('scan finished', AgentPrivacyScan(L, nil, AResult));
  finally
    L.Free;
  end;
end;

{ Counts of one text, as email,cpf,cnpj,card,phone. }
procedure Counts(const AText, AExpected: string);
var
  R: TPrivacyScanResult;
  K: TPrivacyKind;
  S: string;
begin
  R := TPrivacyScanResult.Create;
  try
    Scan([Put('one.txt', AText)], R);
    S := '';
    for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    begin
      if S <> '' then S := S + ',';
      S := S + IntToStr(R.Totals[K]);
    end;
    CheckText('counts of "' + AText + '"', S, AExpected);
  finally
    R.Free;
  end;
end;

procedure DetectorChecks;
begin
  Counts(MAIL1, '1,0,0,0,0');
  Counts('<a.b+c@mail.example.org>;x@y.io', '2,0,0,0,0');
  Counts('a@b, @handle, user@localhost, logo@2x.png, a@b..com', '0,0,0,0,0');
  Counts(CPF1 + ';' + CPF2, '0,2,0,0,0');
  Counts(CPF_BAD + ';111.111.111-11', '0,0,0,0,0');
  Counts('"52998224725"', '0,1,0,0,0');
  Counts('529982247-25', '0,1,0,0,0');
  Counts(CNPJ1 + ' ' + CNPJ_ALPHA + ' 11222333000181', '0,0,3,0,0');
  Counts('11.222.333/0001-82', '0,0,0,0,0');
  Counts(CARD1 + ',5555555555554444,' + CARD_AMEX, '0,0,0,3,0');
  Counts('4111 1111 1111 1112', '0,0,0,0,0');
  Counts('+55 11 98765-4321 (11) 98765-4321 (11) 3333-4444', '0,0,0,0,3');
  Counts('11 98765-4321;415-555-0132', '0,0,0,0,2');
  { One number does not swallow the start of the next. }
  Counts('+55 11 98765-4321 11 98765-4321 +55 11 98765-4321', '0,0,0,0,3');
  Counts('+55 (11) 98765-4321;+33 1 23 45 67 89;+380 44 123 45 67', '0,0,0,0,3');
  Counts('+1 (415) 555-0132 +44 20 7946 0958', '0,0,0,0,2');
  { Dates, times, versions, addresses of the network, sums and longer numbers. }
  Counts('2026-12-24 10:20:30.123 v10.4.2.0 192.168.100.200 1.234.567,89', '0,0,0,0,0');
  Counts('id_52998224725 x52998224725 52998224725.1 1529.982.247-25', '0,0,0,0,0');
  Counts('', '0,0,0,0,0');
end;

procedure StatChecks;
var
  R: TPrivacyScanResult;
  S: TPrivacyFileStat;
  SB: TStringBuilder;
  P, Few, Clean, Brief: string;
  I: Integer;
begin
  R := TPrivacyScanResult.Create;
  SB := TStringBuilder.Create;
  try
    SB.Append('name;mail;cpf'#13#10);
    for I := 2 to 501 do
      SB.Append(Format('n%d;user%d@example.com;', [I, I])).Append(#13#10);
    SB.Append('x;;' + CPF1 + #13#10'y;;' + CPF2);
    P := Put('clients.csv', SB.ToString);
    Few := Put('few.txt', 'call (11) 98765-4321');
    Clean := Put('clean.txt', 'nothing here');
    Scan([Few, Clean, P], R);
    CheckInt('files', R.Files.Count, 3);
    CheckInt('files with hits', R.FilesWithHits, 2);
    S := R.Files[0];
    Check('most occurrences first', SameText(S.Path, P));
    CheckInt('lines', S.Lines, 503);
    CheckInt('e-mails', S.Kinds[pkEmail].Count, 500);
    CheckInt('first e-mail', S.Kinds[pkEmail].FirstLine, 2);
    CheckInt('last e-mail', S.Kinds[pkEmail].LastLine, 501);
    CheckInt('equal samples are kept once', Length(S.Kinds[pkEmail].Samples), 1);
    CheckText('e-mail sample', S.Kinds[pkEmail].Samples[0], 'u***@***.com');
    CheckInt('cpf', S.Kinds[pkCpf].Count, 2);
    CheckInt('cpf samples', Length(S.Kinds[pkCpf].Samples), 2);
    CheckText('cpf sample', S.Kinds[pkCpf].Samples[0], '***.***.***-25');
    Check('main kind', S.MainKind = pkEmail);
    CheckInt('total', S.Total, 502);
    Brief := PrivacyScanBrief(R);
    Check('brief has the numbers', Pos('email=500 (first line 2, last line 501)', Brief) > 0);
    Check('brief has no value and no sample', (Pos('@', Brief) = 0) and (Pos('***', Brief) = 0));

    { Bare numbers: a column of ids is not a column of CPF or of cards. }
    SB.Clear;
    for I := 1 to 2000 do
      SB.Append(IntToStr(Int64(20000000000) + I)).Append(#10);
    Scan([Put('ids.txt', SB.ToString)], R);
    CheckInt('ids of 11 digits', R.Totals[pkCpf], 0);
    SB.Append(CPF1);
    Scan([Put('ids2.txt', SB.ToString)], R);
    CheckInt('a formatted cpf among the ids', R.Totals[pkCpf], 1);
    SB.Clear;
    for I := 1 to 2000 do
      SB.Append(IntToStr(Int64(4000000000000000) + I)).Append(#10);
    Scan([Put('ids3.txt', SB.ToString)], R);
    CheckInt('ids of 16 digits', R.Totals[pkCard], 0);
    Scan([Put('bare.txt', '52998224725'#10'11144477735'#10'12345678909'#10'12345678901')], R);
    CheckInt('bare cpf column', R.Totals[pkCpf], 3);
  finally
    SB.Free;
    R.Free;
  end;
end;

procedure EncodingChecks;
var
  R: TPrivacyScanResult;
  Txt: string;

  procedure One(const AName: string; AEnc: TEncoding);
  begin
    Scan([Put(AName, Txt, AEnc)], R);
    if R.Files.Count <> 1 then
    begin
      Check(AName + ' read', False);
      Exit;
    end;
    CheckInt(AName + ' lines', R.Files[0].Lines, 3);
    CheckInt(AName + ' e-mails', R.Totals[pkEmail], 2);
    CheckInt(AName + ' cpf', R.Totals[pkCpf], 1);
    CheckInt(AName + ' last e-mail', R.Files[0].Kinds[pkEmail].LastLine, 3);
  end;

begin
  R := TPrivacyScanResult.Create;
  try
    Txt := 'ana@example.com'#13#10'Jos'#$00E9' ' + CPF1 + #13#10'bob@example.com';
    One('utf8.txt', TEncoding.UTF8);
    One('utf16le.txt', TEncoding.Unicode);
    One('utf16be.txt', TEncoding.BigEndianUnicode);
    Txt := 'ana@example.com'#13'Jose ' + CPF1 + #13'bob@example.com';
    One('mac.txt', nil);
  finally
    R.Free;
  end;
end;

procedure SelectionChecks;
var
  R: TPrivacyScanResult;
  L: TStringList;
  SB: TStringBuilder;
  Flag, State, I: Integer;
  Good, Bin, Held: string;
  Lock: TFileStream;
begin
  R := TPrivacyScanResult.Create;
  L := TStringList.Create;
  SB := TStringBuilder.Create;
  try
    Good := Put('good.txt', MAIL1);
    Bin := Put('data.bin', MAIL1 + #0#0#1#0 + MAIL1);
    Held := Put('held.txt', MAIL1);
    Lock := TFileStream.Create(Held, fmOpenReadWrite or fmShareExclusive);
    try
      Scan([Good, Bin, Held, Dir + 'missing.txt'], R);
      CheckInt('binary, locked and missing are reported', R.NotRead, 3);
      CheckInt('the other is read', R.Files.Count, 1);
    finally
      Lock.Free;
    end;

    L.Add(Good);
    Flag := 1;
    Check('cancelled before', not AgentPrivacyScan(L, @Flag, R));
    Flag := 0;
    Check('cancelled while reading', not AgentPrivacyScan(L, @Flag, R,
      procedure(const APath: string; AIndex, ATotal, APercent: Integer)
      begin
        Flag := 1;
      end));

    L.Clear;
    for I := 1 to 5000 do
      SB.Append(MAIL1).Append(#10);
    L.Add(Put('slow.txt', SB.ToString));
    L.Add(Good);
    State := SCAN_STATE_RUNNING;
    Check('partial count is not a cancel', AgentPrivacyScan(L, nil, R,
      procedure(const APath: string; AIndex, ATotal, APercent: Integer)
      begin
        if APercent = 100 then
          State := SCAN_STATE_STOP;
      end, @State));
    CheckInt('first file kept', R.Files.Count, 1);
    Check('and complete', (R.Files.Count = 1) and not R.Files[0].Partial);
    CheckInt('left out after the stop', R.NotRead, 1);
  finally
    SB.Free;
    L.Free;
    R.Free;
  end;
end;

procedure MaskChecks;

  procedure One(const AText, AExpected: string; AStrict: Boolean = False);
  begin
    CheckText('mask', PrivacyMaskText(AText, AStrict), AExpected);
    CheckText('mask twice', PrivacyMaskText(PrivacyMaskText(AText, AStrict), AStrict), AExpected);
  end;

begin
  One('mail ' + MAIL1 + ', ok', 'mail j***@***.com, ok');
  One('ab@example.com.br', '***@***.br');
  One(CPF1, '***.***.***-25');
  One('wrong ' + CPF_BAD, 'wrong ***.***.***-26');
  One(CNPJ1, '**.***.***/****-81');
  One(CARD1, '**** **** **** 1111');
  One('(11) 98765-4321', '(**) *****-**21');
  One('+380 44 123 45 67;+55 11 98765-4321 (11) 98765-4321',
    '+*** ** *** ** 67;+** ** *****-**21 (**) *****-**21');
  One('id 1234567890123 on 2026-12-24', 'id 1234567890123 on 2026-12-24');
  One('id 1234567890123 on 2026-12-24', 'id **** on 2026-12-24', True);
  One('Jos'#$00E9' '#$D83D#$DE00' ' + CPF1 + ' '#$00E7, 'Jos'#$00E9' '#$D83D#$DE00' ***.***.***-25 '#$00E7);
  One('', '');
  CheckText('words', PrivacyMaskWords('Maria Silva, Rua 25 de Maio'), 'M*** S***, R*** *** *** M***');
  CheckText('words twice', PrivacyMaskWords('M*** S***'), 'M*** S***');
  Check('history masks a formatted cpf', Pos('529', AgentRunMaskText('cpf ' + CPF1)) = 0);
  Check('history masks an e-mail', Pos('joana', AgentRunMaskText(MAIL1)) = 0);
end;

procedure RemoveSamples;
var
  SR: TSearchRec;
begin
  if FindFirst(Dir + '*', faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Attr and faDirectory) = 0 then
        System.SysUtils.DeleteFile(Dir + SR.Name);
    until FindNext(SR) <> 0;
  finally
    System.SysUtils.FindClose(SR);
  end;
  RemoveDir(ExcludeTrailingPathDelimiter(Dir));
end;

constructor TMock.Create;
begin
  Prompts := TStringList.Create;
  Server := TIdHTTPServer.Create(nil);
  Server.OnCommandGet := Handle;
  with Server.Bindings.Add do
  begin
    IP := '127.0.0.1';
    Port := 18437;
  end;
  Server.Active := True;
end;

destructor TMock.Destroy;
begin
  Server.Active := False;
  Server.Free;
  Prompts.Free;
  inherited;
end;

{ An AI that ignores the rule and repeats full values in every field. }
procedure TMock.Handle(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
  AResponse: TIdHTTPResponseInfo);
var
  Reader: TStreamReader;
  J: TJSONObject;
  P, A: string;
begin
  Reader := TStreamReader.Create(ARequest.PostStream, TEncoding.UTF8);
  try
    J := TJSONObject.ParseJSONValue(Reader.ReadToEnd) as TJSONObject;
    try
      P := J.GetValue<string>('prompt');
    finally
      J.Free;
    end;
  finally
    Reader.Free;
  end;
  Prompts.Add(P);
  if Pos('Planner of FastFile', P) > 0 then
    A := '{"objective":"check ' + CPF1 + '","tasks":[{"agent":"inventory","focus":"f"},' +
      '{"agent":"privacy","focus":"f","dependsOn":"inventory"}]}'
  else if Pos('Report Synthesizer', P) > 0 then
    A := '{"executiveSummary":"joana.silva@example.com and ' + CPF1 + ' are exposed"}'
  else if Pos('specialist "privacy"', P) > 0 then
    A := '{"summary":"cpf ' + CPF1 + '","confidence":0.9,"recommendations":["hide ' + CPF2 + '"],' +
      '"findings":[{"title":"Names of ' + MAIL1 + '","severity":"HIGH","description":"has ' + CPF1 +
      ' and 1234567890123","recommendation":"remove ' + CARD1 + '",' +
      '"evidence":{"file":"x.csv","lines":"3","excerpt":"Joana Silva;Rua Verde;' + CPF1 + '"}}]}'
  else
    A := '{"summary":"s","confidence":0.9,"findings":[{"title":"plain ' + CPF2 + '","severity":"LOW",' +
      '"evidence":{"file":"x.csv","lines":"4","excerpt":"kept text ' + CPF2 + '"}}]}';
  J := TJSONObject.Create;
  try
    J.AddPair('resposta', A);
    AResponse.ContentType := 'application/json';
    AResponse.CharSet := 'utf-8';
    AResponse.ContentText := J.ToJSON;
  finally
    J.Free;
  end;
end;

function TMock.PromptWith(const AText: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Prompts.Count - 1 do
    if Pos(AText, Prompts[I]) > 0 then Exit(Prompts[I]);
end;

procedure NoFullValue(const AWhere, AText: string);
const
  VALUES: array[0..8] of string = (CPF1, CPF2, CNPJ1, CARD1, 'joana.silva', 'user7@', 'Joana Silva',
    'Rua Verde', '1234567890123');
var
  I: Integer;
begin
  for I := Low(VALUES) to High(VALUES) do
    Check(AWhere + ' has ' + VALUES[I], Pos(VALUES[I], AText) = 0);
end;

procedure DiagnosisChecks;
var
  Mock: TMock;
  Roots: TStringList;
  Rep: THubReport;
  Opt: THubRunOptions;
  V: TUserPrefValues;
  F: THubFinding;
  Flag, I, AiPriv, AiOther: Integer;
  P, Sub, Priv: string;
begin
  Sub := Dir;
  Dir := Sub + 'run\';
  ForceDirectories(Dir);
  Mock := TMock.Create;
  Roots := TStringList.Create;
  Rep := THubReport.Create;
  try
    V := GetUserPrefValues;
    V.AiServerUrl := 'http://127.0.0.1:18437/x';
    V.AiServerModel := '';
    SetUserPrefValues(V);
    for I := 1 to 10 do
      Put(Format('m%.2d.txt', [I]), Format('user%d@example.com', [I]));
    Put('org.txt', CNPJ1 + #10 + CNPJ1);
    P := Put('top.txt', 'x'#10 + CPF1 + #10 + CPF2 + #10 + MAIL1 + #10 + CPF1);
    Roots.Add(Dir);
    Opt := DefaultHubRunOptions;
    Opt.Prefs := DefaultAgentPrefs;
    Opt.Request := 'who is ' + CPF1 + '?';
    Flag := 0;
    Check('diagnosis runs', AgentHubRun(Roots, Opt, @Flag, nil, Rep));
    CheckInt('ten host findings and the two from the AI', Rep.Findings.Count, 12);
    if Rep.Findings.Count = 12 then
    begin
      F := Rep.Findings[0];
      Check('host finding first', F.Id = 'PII-001');
      CheckText('title', F.Title, Format(TrText('Hub.Priv.Title'),
        ['top.txt', TrText('Hub.Priv.Email') + ' 1, CPF 3']));
      Check('path', SameText(F.Evidence.FilePath, P));
      CheckText('line of the main kind', F.Evidence.Lines, '2');
      Check('cpf is high', F.Severity = hsHigh);
      Check('masked samples', Pos('`***.***.***-25`, `***.***.***-35`', F.Description) > 0);
      Check('ask kind', HubFindingAskKind(F) = hakPrivacy);
      F := Rep.Findings[1];
      Check('cnpj only is low', (F.Severity = hsLow) and (Pos('org.txt', F.Title) > 0));
      F := Rep.Findings[2];
      Check('e-mail only is medium', F.Severity = hsMedium);
      Check('e-mail only asks for e-mails', HubFindingAskKind(F) = hakEmails);
      AiPriv := -1;
      AiOther := -1;
      for I := 10 to 11 do
        if Rep.Findings[I].Role = hrPrivacy then AiPriv := I else AiOther := I;
      Check('AI findings last', (AiPriv >= 0) and (AiOther >= 0));
      if (AiPriv >= 0) and (AiOther >= 0) then
      begin
        CheckText('quote of a privacy finding', Rep.Findings[AiPriv].Evidence.Excerpt,
          '`J*** S***;R*** V***;***.***.***-***`');
        CheckText('AI file kept', ExtractFileName(Rep.Findings[AiPriv].Evidence.FilePath), 'x.csv');
        CheckText('other quotes keep the text', Rep.Findings[AiOther].Evidence.Excerpt,
          'kept text ***.***.***-35');
      end;
    end;
    Check('totals', Pos(Format(TrText('Hub.Priv.Total'), [12, 12,
      TrText('Hub.Priv.Email') + ' 11, CPF 3, CNPJ 2']), Rep.Markdown) > 0);
    Check('cut list is told', Pos(Format(TrText('Hub.Priv.More'), [10, 12]), Rep.Markdown) > 0);
    Check('rule is told', Pos(TrText('Hub.Priv.Rule'), Rep.Markdown) > 0);
    Check('summary present', Pos('are exposed', Rep.Markdown) > 0);
    NoFullValue('report', Rep.Markdown);
    NoFullValue('summary', Rep.ExecutiveSummary);

    Priv := Mock.PromptWith('specialist "privacy"');
    Check('privacy gets the numbers', Pos('cpf=3 (first line 2, last line 5)', Priv) > 0);
    Check('privacy gets the rule', Pos('Never copy a full personal value', Priv) > 0);
    Check('file values are not sent', (Pos(CPF2, Priv) = 0) and (Pos('joana.silva', Priv) = 0) and
      (Pos(CNPJ1, Priv) = 0));
    Check('others do not get them',
      Pos('cpf=3', Mock.PromptWith('specialist "inventory"')) = 0);

    Opt.ForcedRoles := 'inventory,structure';
    Check('run without privacy', AgentHubRun(Roots, Opt, @Flag, nil, Rep));
    Check('no count without the privacy specialist', Rep.PrivacySection = '');
    NoFullValue('report without privacy', Rep.Markdown);
  finally
    Rep.Free;
    Roots.Free;
    Mock.Free;
    RemoveSamples;
    Dir := Sub;
  end;
end;

{ Every language has the new texts, with the parameters in the right place. }
procedure TextChecks;
var
  S: string;
begin
  S := Format(TrText('Hub.Priv.Item'), ['CPF', Int64(3), '2-5', 'x']);
  Check('item text', (Pos('CPF', S) > 0) and (Pos('2-5', S) > 0));
  Check('partial text', Format(TrText('Hub.Log.Partial'), ['a', Int64(3)]) <> '');
end;

begin
  CoInitialize(nil);
  try
    Dir := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) +
      'ff_privscan_' + IntToStr(GetCurrentProcessId) + '\';
    ForceDirectories(Dir);
    try
      DetectorChecks;
      StatChecks;
      EncodingChecks;
      SelectionChecks;
      MaskChecks;
      TextChecks;
      DiagnosisChecks;
    finally
      RemoveSamples;
    end;
  except
    on E: Exception do
      Check(E.ClassName + ': ' + E.Message, False);
  end;
  CoUninitialize;
  Writeln(Format('HubPrivacyScanTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
