program HubResumeTest;

{ Resume of an AI diagnosis: only the specialists without a valid result run again.
  Runs whole diagnoses against a mock AI server on this PC that can stop the run or fail at
  a chosen specialist. Writes sample files to a folder in %TEMP% and removes it at the end. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.JSON, Winapi.Windows, Winapi.ActiveX,
  IdHTTPServer, IdContext, IdCustomHTTPServer, IdSocketHandle,
  uAgentRunHistory, uAgentPrefs, uAgentHubModel, uAgentHub, uUserPrefs, uI18n;

type
  TMock = class
    Server: TIdHTTPServer;
    { One line per request: plan, summary or the specialist id. }
    Calls: TStringList;
    LastContent: string;
    { Same names as in Calls. }
    StopAt, FailAt, WeakAt: string;
    constructor Create;
    destructor Destroy; override;
    procedure Handle(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
      AResponse: TIdHTTPResponseInfo);
    procedure Expect(const AStop, AFail, AWeak: string);
    function Asked(const AName: string): Boolean;
  end;

var
  Checks, Fails, Flag: Integer;
  Dir: string;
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

procedure CheckInt(const Name: string; Got, Expected: Int64);
begin
  Check(Format('%s: got %d, expected %d', [Name, Got, Expected]), Got = Expected);
end;

procedure Put(const AName, AText: string);
var
  B: TBytes;
  F: TFileStream;
begin
  B := TEncoding.ASCII.GetBytes(AText);
  F := TFileStream.Create(Dir + AName, fmCreate);
  try
    F.WriteBuffer(B[0], Length(B));
  finally
    F.Free;
  end;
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
  Calls := TStringList.Create;
  Server := TIdHTTPServer.Create(nil);
  Server.OnCommandGet := Handle;
  with Server.Bindings.Add do
  begin
    IP := '127.0.0.1';
    Port := 18438;
  end;
  Server.Active := True;
end;

destructor TMock.Destroy;
begin
  Server.Active := False;
  Server.Free;
  Calls.Free;
  inherited;
end;

procedure TMock.Expect(const AStop, AFail, AWeak: string);
begin
  Calls.Clear;
  StopAt := AStop;
  FailAt := AFail;
  WeakAt := AWeak;
  Flag := 0;
end;

function TMock.Asked(const AName: string): Boolean;
begin
  Result := Calls.IndexOf(AName) >= 0;
end;

procedure TMock.Handle(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
  AResponse: TIdHTTPResponseInfo);
const
  ROLES: array[0..5] of string = ('inventory', 'structure', 'content', 'sql', 'privacy', 'actions');
var
  Reader: TStreamReader;
  J: TJSONObject;
  P, A, Name, R: string;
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
  Name := '?';
  if Pos('Planner of FastFile', P) > 0 then
    Name := 'plan'
  else if Pos('Report Synthesizer', P) > 0 then
    Name := 'summary'
  else
    for R in ROLES do
      if Pos('specialist "' + R + '"', P) > 0 then Name := R;
  Calls.Add(Name);
  if Name = 'content' then
    LastContent := P;

  if Name = 'plan' then
    A := '{"objective":"o","tasks":[{"agent":"inventory","focus":"f"},' +
      '{"agent":"structure","focus":"f","dependsOn":"inventory"},' +
      '{"agent":"content","focus":"f","dependsOn":"inventory"}]}'
  else if Name = 'summary' then
    A := '{"executiveSummary":"summary text"}'
  else
    A := '{"summary":"sum-' + Name + ' ana@example.com","confidence":0.9,"findings":[{"title":"title-' +
      Name + '","severity":"LOW","evidence":{"file":"x.log","lines":"3"}}]}';
  if Name = WeakAt then
    A := StringReplace(StringReplace(A, '0.9', '0.1', []), 'title-', 'weak-', []);
  if Name = StopAt then
  begin
    { The specialist asks for a tool and the user stops before the next turn. }
    Flag := 1;
    A := '{"tool":"list_files"}';
  end;
  if Name = FailAt then
    A := '';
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

function HasFinding(AReport: THubReport; const ATitle: string): Boolean;
var
  F: THubFinding;
begin
  for F in AReport.Findings do
    if F.Title = ATitle then Exit(True);
  Result := False;
end;

function Run(ACheckpoint: THubCheckpoint; AReport: THubReport;
  const AHistoryId: string = ''): Boolean;
var
  Roots: TStringList;
  Opt: THubRunOptions;
begin
  Roots := TStringList.Create;
  try
    Opt := DefaultHubRunOptions;
    Opt.HistoryId := AHistoryId;
    if not ACheckpoint.CanResume then
    begin
      Roots.Add(Dir);
      Opt.Prefs := DefaultAgentPrefs;
      Opt.Request := 'what fails here?';
    end;
    Result := AgentHubRun(Roots, Opt, @Flag, nil, AReport, ACheckpoint);
  finally
    Roots.Free;
  end;
end;

procedure StopChecks;
var
  CP: THubCheckpoint;
  Rep: THubReport;
  Id: string;
begin
  CP := THubCheckpoint.Create;
  Rep := THubReport.Create;
  try
    Check('new checkpoint has nothing to resume', not CP.CanResume);
    Mock.Expect('structure', '', '');
    Check('stopped run is not finished', not Run(CP, Rep));
    Check('content ran before the stop', Mock.Asked('content'));
    Check('no summary after a stop', not Mock.Asked('summary'));
    Check('can resume', CP.CanResume);
    CheckInt('one specialist is missing', Length(CP.PendingRoles), 1);
    if Length(CP.PendingRoles) = 1 then
      Check('it is the interrupted one', CP.PendingRoles[0] = hrStructure);
    Check('translated name', CP.PendingText = TrText('Hub.Role.structure'));

    { The file list and the counts are the ones of the first part. }
    Put('later.log', 'ERROR new'#10);
    Mock.Expect('', '', '');
    Id := AgentRunHistoryBegin(arhHub, 'resume test', nil, DefaultAgentPrefs);
    AgentRunHistorySetResumed(Id, 'first-run');
    Check('resumed run finishes', Run(CP, Rep, Id));
    Check('only the missing specialist and the summary', (Mock.Calls.Count = 2) and
      (Mock.Calls[0] = 'structure') and (Mock.Calls[1] = 'summary'));
    Check('findings of both parts', HasFinding(Rep, 'title-inventory') and
      HasFinding(Rep, 'title-content') and HasFinding(Rep, 'title-structure'));
    CheckInt('notes of the three specialists', Rep.AgentResults.Count, 3);
    Check('log counts kept', Pos(Format(TrText('Hub.Log.Total'), [1, 1, 0]), Rep.Markdown) > 0);
    Check('new file is not in the list', Pos('later.log', Rep.Markdown) = 0);
    Check('request kept', Rep.Request = 'what fails here?');
    Check('the report tells', Pos(Format(TrText('Hub.Resume.Note'),
      [TrText('Hub.Role.structure')]), Rep.Markdown) > 0);
    Check('texts of the first part are masked too', Pos('ana@example.com', Rep.Markdown) = 0);
    Check('nothing left', not CP.CanResume);
    Check('history: origin', Pos('resumed_from=first-run', AgentRunHistoryLoad(Id)) > 0);
    Check('history: what ran', Pos('resume run=[structure] kept=[inventory,content]',
      AgentRunHistoryLoad(Id)) > 0);

    { Finished: the same object starts a new diagnosis. }
    Mock.Expect('', '', '');
    Check('new run', Run(CP, Rep));
    Check('starts from the plan', Mock.Asked('plan') and Mock.Asked('inventory'));
    Check('no note in a new run', Pos(Copy(TrText('Hub.Resume.Note'), 1, 12), Rep.Markdown) = 0);

    { Stopped in the first specialist: the two that never started are missing too. }
    Mock.Expect('inventory', '', '');
    Check('stopped at the first', not Run(CP, Rep));
    CheckInt('three are missing', Length(CP.PendingRoles), 3);
    if Length(CP.PendingRoles) = 3 then
      Check('interrupted one first', CP.PendingRoles[0] = hrInventory);
    Mock.Expect('structure', '', '');
    Check('stopped again', not Run(CP, Rep));
    Check('no new plan', not Mock.Asked('plan'));
    CheckInt('one is missing now', Length(CP.PendingRoles), 1);
    Mock.Expect('', '', '');
    Check('third part finishes', Run(CP, Rep));
    CheckInt('two requests', Mock.Calls.Count, 2);

    Mock.Expect('plan', '', '');
    Check('stopped while planning', not Run(CP, Rep));
    Check('nothing to resume before the plan', not CP.CanResume);

    Mock.Expect('summary', '', '');
    Check('stopped in the summary', not Run(CP, Rep));
    Check('only the summary is missing', CP.CanResume and (Length(CP.PendingRoles) = 0) and
      (CP.PendingText = TrText('Hub.Phase.synthesize')));
    Mock.Expect('', '', '');
    Check('summary part finishes', Run(CP, Rep));
    Check('only the summary ran', (Mock.Calls.Count = 1) and Mock.Asked('summary'));
    Check('summary in the report', Rep.ExecutiveSummary = 'summary text');
  finally
    Rep.Free;
    CP.Free;
  end;
end;

procedure FailureChecks;
var
  CP: THubCheckpoint;
  Rep: THubReport;
begin
  CP := THubCheckpoint.Create;
  Rep := THubReport.Create;
  try
    Mock.Expect('', 'content', '');
    Check('a failed specialist does not end the run', Run(CP, Rep));
    Check('the others are in the report', HasFinding(Rep, 'title-structure') and
      not HasFinding(Rep, 'title-content'));
    Check('failure told', Pos('- content: ', Rep.Markdown) > 0);
    Check('failed one can be resumed', CP.CanResume and (Length(CP.PendingRoles) = 1) and
      (CP.PendingRoles[0] = hrContent));

    { Low confidence: rejected by the evaluation, but its findings are shown. }
    Mock.Expect('', '', 'content');
    Check('weak answer', Run(CP, Rep));
    Check('structure did not run again', not Mock.Asked('structure'));
    Check('log counts are sent again', Pos('peak 1 in lines', Mock.LastContent) > 0);
    Check('weak finding shown', HasFinding(Rep, 'weak-content'));
    Check('still missing', CP.CanResume);

    Mock.Expect('', 'content', '');
    Check('fails again', Run(CP, Rep));
    Check('earlier finding is not lost', HasFinding(Rep, 'weak-content'));

    Mock.Expect('content', '', '');
    Check('stopped while retrying', not Run(CP, Rep));
    Check('still resumable', CP.CanResume and (Length(CP.PendingRoles) = 1));

    Mock.Expect('', '', '');
    Check('works at last', Run(CP, Rep));
    Check('new finding replaces the weak one', HasFinding(Rep, 'title-content') and
      not HasFinding(Rep, 'weak-content'));
    Check('no failure left in the report', Pos('- content: ', Rep.Markdown) = 0);
    Check('nothing left', not CP.CanResume);
  finally
    Rep.Free;
    CP.Free;
  end;
end;

procedure OtherModeChecks;
var
  CP: THubCheckpoint;
  Rep: THubReport;
  Roots: TStringList;
  Opt: THubRunOptions;
begin
  CP := THubCheckpoint.Create;
  Rep := THubReport.Create;
  Roots := TStringList.Create;
  try
    Roots.Add(Dir);
    Opt := DefaultHubRunOptions;
    Opt.Prefs := DefaultAgentPrefs;
    Opt.Request := 'grep -F "ERROR"';
    Mock.Expect('', '', '');
    AgentHubRun(Roots, Opt, @Flag, nil, Rep, CP);
    Check('search command has nothing to resume', not CP.CanResume);
    Opt.Request := '';
    Opt.CompareFolders := True;
    AgentHubRun(Roots, Opt, @Flag, nil, Rep, CP);
    Check('folder comparison has nothing to resume', not CP.CanResume);
    CheckInt('no AI in both', Mock.Calls.Count, 0);
  finally
    Roots.Free;
    Rep.Free;
    CP.Free;
  end;
end;

var
  V: TUserPrefValues;
begin
  CoInitialize(nil);
  try
    Dir := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) +
      'ff_resume_' + IntToStr(GetCurrentProcessId) + '\';
    ForceDirectories(Dir);
    Mock := TMock.Create;
    try
      V := GetUserPrefValues;
      V.AiServerUrl := 'http://127.0.0.1:18438/x';
      V.AiServerModel := '';
      SetUserPrefValues(V);
      Put('app.log', 'INFO a'#10'ERROR b'#10'INFO c'#10);
      { Never touch a history that was already there. }
      if DirectoryExists(AgentRunHistoryDir) then
        Check('AgentHistory must not exist beside the test exe', False)
      else
      try
        StopChecks;
      finally
        AgentRunHistoryClear;
        RemoveDir(ExcludeTrailingPathDelimiter(AgentRunHistoryDir));
      end;
      FailureChecks;
      OtherModeChecks;
    finally
      Mock.Free;
      RemoveSamples;
    end;
  except
    on E: Exception do
      Check(E.ClassName + ': ' + E.Message, False);
  end;
  CoUninitialize;
  Writeln(Format('HubResumeTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
