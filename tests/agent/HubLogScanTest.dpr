program HubLogScanTest;

{ Log diagnosis: ERROR/WARN counts, line ranges, peak and suggested filter, all made by the
  host. The last part runs a whole diagnosis against a mock AI server on this PC and checks
  what is sent. Writes sample files to a folder in %TEMP% and removes it at the end. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.Variants, System.Win.ComObj, Winapi.Windows, Winapi.ActiveX,
  IdHTTPServer, IdContext, IdCustomHTTPServer, IdSocketHandle, System.JSON,
  uLogSeverity, uAgentLogScan, uAgentPrefs, uAgentHubModel, uAgentHub, uUserPrefs, uI18n;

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

  { The tab: asks for the partial count as soon as the counting starts. }
  TPartialTab = class
    State: Integer;
    SawRunning: Boolean;
    procedure OnStatus(APhase: THubPhase; const ADetail: string);
  end;

var
  Checks, Fails: Integer;
  Dir: string;

procedure TPartialTab.OnStatus(APhase: THubPhase; const ADetail: string);
begin
  if InterlockedCompareExchange(State, SCAN_STATE_STOP, SCAN_STATE_RUNNING) = SCAN_STATE_RUNNING then
    SawRunning := True;
end;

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

{ ALines lines of INFO; the numbers in AErr / AWarn get that level. }
function LogText(ALines: Integer; const AErr, AWarn: array of Integer; const AEol: string): string;
var
  SB: TStringBuilder;
  I, J: Integer;
  S: string;
begin
  SB := TStringBuilder.Create;
  try
    for I := 1 to ALines do
    begin
      S := 'INFO step ' + IntToStr(I);
      for J := Low(AWarn) to High(AWarn) do
        if AWarn[J] = I then S := 'WARN slow ' + IntToStr(I);
      for J := Low(AErr) to High(AErr) do
        if AErr[J] = I then S := 'ERROR code ' + IntToStr(I);
      SB.Append(S).Append(AEol);
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

procedure Scan(const APaths: array of string; AResult: TLogScanResult);
var
  L: TStringList;
  I: Integer;
begin
  L := TStringList.Create;
  try
    for I := Low(APaths) to High(APaths) do L.Add(APaths[I]);
    Check('scan finished', AgentLogScan(L, nil, AResult));
  finally
    L.Free;
  end;
end;

procedure NameChecks;
begin
  Check('app.log', IsLogFileName('C:\x\app.log'));
  Check('APP.LOG.12', IsLogFileName('APP.LOG.12'));
  Check('dated', IsLogFileName('app.log.2026-12-24'));
  Check('app.log.old', IsLogFileName('app.log.old'));
  Check('catalina.out', IsLogFileName('catalina.out'));
  Check('syslog', IsLogFileName('syslog'));
  Check('error_log', IsLogFileName('error_log'));
  Check('gz is not read', not IsLogFileName('app.log.gz'));
  Check('csv', not IsLogFileName('sales.csv'));
  Check('catalog', not IsLogFileName('catalog'));
  Check('dot number only', not IsLogFileName('report.1'));
end;

procedure CountChecks;
var
  R: TLogScanResult;
  S: TLogFileStat;
  P: string;
begin
  R := TLogScanResult.Create;
  try
    P := Put('a.log', LogText(1000, [10, 500, 510, 560, 990], [1, 700], #13#10));
    Scan([P], R);
    CheckInt('files', R.Files.Count, 1);
    S := R.Files[0];
    CheckInt('lines', S.Lines, 1000);
    CheckInt('errors', S.Errors.Count, 5);
    CheckInt('first error', S.Errors.FirstLine, 10);
    CheckInt('last error', S.Errors.LastLine, 990);
    CheckInt('peak count', S.Errors.PeakCount, 3);
    CheckInt('peak from', S.Errors.PeakFrom, 500);
    CheckInt('peak to', S.Errors.PeakTo, 560);
    Check('peak text', S.Errors.PeakText = 'ERROR code 500');
    CheckInt('warnings', S.Warnings.Count, 2);
    Check('error filter', S.SuggestedFilter = LOG_FILTER_ERROR);
    Check('brief has range', Pos('peak 3 in lines 500-560', LogScanBrief(R)) > 0);
    Check('brief has no log text', Pos('ERROR code', LogScanBrief(R)) = 0);

    { Whole words, any case, error wins; no line break at the end. }
    P := Put('b.log', 'NO_ERROR'#10'errors=0'#10'warnings: none'#10'[error] x'#10 +
      'Warning: then Fatal'#10'warn'#10#10'terror');
    Scan([P], R);
    CheckInt('word errors', R.TotalErrors, 2);
    CheckInt('word warnings', R.TotalWarnings, 1);
    CheckInt('lines without final break', R.Files[0].Lines, 8);

    P := Put('warn.log', LogText(50, [], [7], #10));
    Scan([P], R);
    Check('warning filter', R.Files[0].SuggestedFilter = LOG_FILTER_WARN);
    Check('one-line range', LogLineRange(R.Files[0].MainLevel.PeakFrom,
      R.Files[0].MainLevel.PeakTo) = '7');

    { A window never holds more than LOG_PEAK_WINDOW lines. }
    P := Put('full.log', StringReplace(StringOfChar('x', 1000), 'x', 'ERROR'#10, [rfReplaceAll]));
    Scan([P], R);
    CheckInt('dense errors', R.TotalErrors, 1000);
    CheckInt('dense peak', R.Files[0].Errors.PeakCount, LOG_PEAK_WINDOW);
    Check('dense range', LogLineRange(R.Files[0].Errors.PeakFrom, R.Files[0].Errors.PeakTo) = '1-100');

    { The detector reads the first 4096 characters, as the file list does. }
    P := Put('long.log', StringOfChar('-', 5000) + ' ERROR'#10 + StringOfChar('-', 4000) + ' ERROR'#10);
    Scan([P], R);
    CheckInt('level beyond 4096 characters', R.TotalErrors, 1);

    P := Put('empty.log', '');
    Scan([P], R);
    CheckInt('empty file read', R.Files.Count, 1);
    Check('empty file has no hits', not R.Files[0].HasHits and (R.Files[0].SuggestedFilter = ''));
  finally
    R.Free;
  end;
end;

procedure EncodingChecks;
var
  R: TLogScanResult;
  Txt: string;

  procedure One(const AName: string; AEnc: TEncoding);
  begin
    Scan([Put(AName, Txt, AEnc)], R);
    if R.Files.Count <> 1 then
    begin
      Check(AName + ' read', False);
      Exit;
    end;
    CheckInt(AName + ' lines', R.Files[0].Lines, 300);
    CheckInt(AName + ' errors', R.Files[0].Errors.Count, 2);
    CheckInt(AName + ' warnings', R.Files[0].Warnings.Count, 1);
    CheckInt(AName + ' peak from', R.Files[0].Errors.PeakFrom, 200);
    Check(AName + ' text', R.Files[0].Errors.PeakText = 'ERROR code 200');
  end;

begin
  R := TLogScanResult.Create;
  try
    Txt := LogText(300, [200, 201], [5], #13#10);
    One('utf8.log', TEncoding.UTF8);
    One('utf16le.log', TEncoding.Unicode);
    One('utf16be.log', TEncoding.BigEndianUnicode);
    Txt := LogText(300, [200, 201], [5], #13);
    One('mac.log', nil);
  finally
    R.Free;
  end;
end;

procedure SelectionChecks;
var
  R: TLogScanResult;
  L: TStringList;
  Flag, State, I: Integer;
  Plain, LogTxt, Bin, Big, Few: string;
  Lock: TFileStream;
begin
  R := TLogScanResult.Create;
  L := TStringList.Create;
  try
    Plain := Put('notes.txt', 'an ERROR in the text'#10'second'#10'third'#10);
    LogTxt := Put('service.txt', LogText(500, [400], [], #10));
    Bin := Put('data.log', 'ERROR'#0#0'ERROR'#10);
    Few := Put('few.log', 'ERROR'#10);
    Big := Put('most.log', LogText(100, [1, 2, 3], [], #10));
    Scan([Plain, LogTxt, Bin, Few, Big, Put('sales.csv', 'ERROR'#10)], R);
    CheckInt('only logs are read', R.Files.Count, 3);
    Check('most errors first', SameText(R.Files[0].Path, Big));

    Lock := TFileStream.Create(Few, fmOpenReadWrite or fmShareExclusive);
    try
      Scan([Few, Big, Dir + 'missing.log'], R);
      CheckInt('locked and missing files are reported', R.NotRead, 2);
      CheckInt('the others are read', R.Files.Count, 1);
    finally
      Lock.Free;
    end;

    L.Add(Big);
    Flag := 1;
    Check('cancelled before', not AgentLogScan(L, @Flag, R));
    Flag := 0;
    Check('cancelled while reading', not AgentLogScan(L, @Flag, R,
      procedure(const APath: string; AIndex, ATotal, APercent: Integer)
      begin
        Flag := 1;
      end));

    { The user stops when the first file was just read: it is complete, the second is left out.
      A stop in the middle of a file is in BlockScanTest. }
    L.Clear;
    L.Add(Put('slow.log', LogText(5000, [1, 4999], [], #10)));
    L.Add(Few);
    State := SCAN_STATE_RUNNING;
    Check('partial count is not a cancel', AgentLogScan(L, nil, R,
      procedure(const APath: string; AIndex, ATotal, APercent: Integer)
      begin
        if APercent = 100 then
          State := SCAN_STATE_STOP;
      end, @State));
    CheckInt('first file kept', R.Files.Count, 1);
    Check('and complete', (R.Files.Count = 1) and not R.Files[0].Partial);
    CheckInt('left out after the stop', R.NotRead, 1);

    L.Clear;
    for I := 1 to 3 do L.Add('C:\x\f' + IntToStr(I) + '.csv');
    Check('no log name', not LogScanHasLogName(L));
    L.Add('C:\x\f.log');
    Check('has log name', LogScanHasLogName(L));
  finally
    L.Free;
    R.Free;
  end;
end;

{ Read File runs regex filters in VBScript.RegExp: the suggested filter must select the same
  lines that were counted. }
procedure FilterChecks;
const
  LINES: array[0..10] of string = ('ERROR x', 'an error.', '[Fatal]', 'NO_ERROR', 'errors',
    'WARN', 'warning: y', 'WARNINGS', 'prewarn', 'INFO', 'error=1');
var
  Re: OleVariant;
  I: Integer;
begin
  Check('no parentheses', Pos('(', LOG_FILTER_ERROR + LOG_FILTER_WARN) = 0);
  Check('lower case', (LowerCase(LOG_FILTER_ERROR) = LOG_FILTER_ERROR) and
    (LowerCase(LOG_FILTER_WARN) = LOG_FILTER_WARN));
  Re := CreateOleObject('VBScript.RegExp');
  Re.IgnoreCase := True;
  for I := Low(LINES) to High(LINES) do
  begin
    Re.Pattern := LOG_FILTER_ERROR;
    Check('error filter on ' + LINES[I],
      Boolean(Re.Test(LINES[I])) = (DetectLogSeverity(LINES[I]) = lsError));
    Re.Pattern := LOG_FILTER_WARN;
    Check('warning filter on ' + LINES[I],
      Boolean(Re.Test(LINES[I])) = (DetectLogSeverity(LINES[I]) = lsWarning));
  end;
  Re := Unassigned;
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
    Port := 18436;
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
    A := '{"objective":"o","tasks":[{"agent":"inventory","focus":"f"},' +
      '{"agent":"content","focus":"f","dependsOn":"inventory"}]}'
  else if Pos('Report Synthesizer', P) > 0 then
    A := '{"executiveSummary":"done"}'
  else if Pos('specialist "content"', P) > 0 then
    A := '{"summary":"s","confidence":0.9,"findings":[{"title":"timeout","severity":"LOW",' +
      '"evidence":{"file":"x.log","lines":"3"}},' +
      '{"title":"retry","severity":"LOW","evidence":{"file":"x.log","lines":"9"}}]}'
  else
    A := '{"summary":"s","confidence":0.9,"findings":[]}';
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

procedure DiagnosisChecks;
var
  Mock: TMock;
  Roots: TStringList;
  Rep: THubReport;
  Tab: TPartialTab;
  Opt: THubRunOptions;
  V: TUserPrefValues;
  Flag, I: Integer;
  P, Sub: string;
begin
  Sub := Dir;
  Dir := Sub + 'run\';
  ForceDirectories(Dir);
  Mock := TMock.Create;
  Roots := TStringList.Create;
  Rep := THubReport.Create;
  try
    V := GetUserPrefValues;
    V.AiServerUrl := 'http://127.0.0.1:18436/x';
    V.AiServerModel := '';
    SetUserPrefValues(V);
    for I := 1 to 11 do
      Put(Format('w%.2d.log', [I]), LogText(50, [], [7], #10));
    P := Put('top.log', StringReplace(LogText(200, [20, 25], [30], #10), 'ERROR code 20',
      'ERROR SECRETTEXT ana@example.com', []));
    Roots.Add(Dir);
    Opt := DefaultHubRunOptions;
    Opt.Prefs := DefaultAgentPrefs;
    Opt.Request := 'what fails here?';
    Flag := 0;
    Check('diagnosis runs', AgentHubRun(Roots, Opt, @Flag, nil, Rep));
    CheckInt('ten log findings and the two from the AI', Rep.Findings.Count, 12);
    if Rep.Findings.Count = 12 then
    begin
      Check('log finding first', Rep.Findings[0].Id = 'LOG-001');
      Check('title', Rep.Findings[0].Title = Format(TrText('Hub.Log.Title'), ['top.log', 2, 1]));
      Check('range', Rep.Findings[0].Evidence.Lines = '20-25');
      Check('path', SameText(Rep.Findings[0].Evidence.FilePath, P));
      Check('filter', Rep.Findings[0].FilterText = LOG_FILTER_ERROR);
      Check('filter in the report', Pos(LOG_FILTER_ERROR, Rep.Markdown) > 0);
      Check('excerpt masked', (Pos('SECRETTEXT', Rep.Findings[0].Evidence.Excerpt) > 0) and
        (Pos('ana@example.com', Rep.Markdown) = 0));
      Check('AI findings last', (Rep.Findings[10].Id = 'CNT-001') and
        (Rep.Findings[11].Id = 'CNT-002') and (Rep.Findings[11].FilterText = ''));
    end;
    Check('totals', Pos(Format(TrText('Hub.Log.Total'), [12, 2, 12]), Rep.Markdown) > 0);
    Check('cut list is told', Pos(Format(TrText('Hub.Log.More'), [10, 12]), Rep.Markdown) > 0);
    Check('planner knows about logs', Pos('has log files', Mock.PromptWith('Planner of')) > 0);
    Check('content gets the numbers',
      Pos('peak 2 in lines 20-25', Mock.PromptWith('specialist "content"')) > 0);
    Check('others do not', Pos('peak 2', Mock.PromptWith('specialist "inventory"')) = 0);
    Check('log text is not sent', Mock.PromptWith('SECRETTEXT') = '');

    Tab := TPartialTab.Create;
    try
      Check('partial count goes on to the report',
        AgentHubRun(Roots, Opt, @Flag, Tab.OnStatus, Rep, nil, nil, @Tab.State));
      Check('the tab saw the count running', Tab.SawRunning);
      CheckInt('state is idle at the end', Tab.State, SCAN_STATE_IDLE);
      Check('the report says what was left out',
        Pos(Format(TrText('Hub.Log.NotRead'), [12]), Rep.Markdown) > 0);
    finally
      Tab.Free;
    end;

    Opt.ForcedRoles := 'inventory,structure';
    Check('run without content', AgentHubRun(Roots, Opt, @Flag, nil, Rep));
    Check('no count without the content specialist', (Rep.LogSection = '') and
      (Rep.Findings.Count = 0));
  finally
    Rep.Free;
    Roots.Free;
    Mock.Free;
    RemoveSamples;
    Dir := Sub;
  end;
end;

begin
  CoInitialize(nil);
  try
    Dir := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) +
      'ff_logscan_' + IntToStr(GetCurrentProcessId) + '\';
    ForceDirectories(Dir);
    try
      NameChecks;
      CountChecks;
      EncodingChecks;
      SelectionChecks;
      FilterChecks;
      DiagnosisChecks;
    finally
      RemoveSamples;
    end;
  except
    on E: Exception do
      Check(E.ClassName + ': ' + E.Message, False);
  end;
  CoUninitialize;
  Writeln(Format('HubLogScanTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
