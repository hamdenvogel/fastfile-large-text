unit uAgentHub;

{
  Hub-and-spoke orchestrator for folder/file diagnosis:
  Discovery → Plan → Delegate → Evaluate → Aggregate → Synthesize.
  Uses the FastFile AI gateway (FastFileAIInvokePrompt), not Anthropic keys.
}

interface

uses
  Classes, SysUtils, Generics.Collections, uAgentPrefs, uAgentHubModel, uAgentDiscovery,
  uAgentLogScan, uAgentPrivacyScan, uPosBMH;

type
  THubStatusEvent = procedure(APhase: THubPhase; const ADetail: string) of object;

  THubRunOptions = record
    Request: string;
    Prefs: TAgentPrefs;
    { Empty = Planner chooses. Otherwise comma-separated role ids. }
    ForcedRoles: string;
    MaxTurnsPerAgent: Integer;
    MaxToolCallsPerAgent: Integer;
    { Run journal id; empty = do not record tools. }
    HistoryId: string;
    { Side-by-side folder inventory. No AI. }
    CompareFolders: Boolean;
  end;

  { What a diagnosis already has: request, file list, plan, host counts and the result of
    each specialist. AgentHubRun fills it; when CanResume, the next AgentHubRun with the same
    object runs only what is missing. Memory only: results here are not masked. }
  THubCheckpoint = class
  private
    FOptions: THubRunOptions;
    FDiscovery: THubDiscovery;
    FPlan: THubPlan;
    FResults: TObjectList<THubAgentResult>;
    FLogScan: TLogScanResult;
    FPrivScan: TPrivacyScanResult;
    FPlanned, FLogScanned, FPrivScanned, FFinished: Boolean;
    { Ord of the specialist that was interrupted; -1 = none. }
    FStoppedRole: Integer;
    FElapsedMs: Int64;
    procedure Release;
    procedure Reset;
    function ResultOf(ARole: THubRole): THubAgentResult;
    procedure Store(AResult: THubAgentResult);
  public
    constructor Create;
    destructor Destroy; override;
    function CanResume: Boolean;
    { Specialists without a valid result, the interrupted one first. }
    function PendingRoles: TArray<THubRole>;
    { The same, translated; only the summary is missing = name of that phase. }
    function PendingText: string;
    property Options: THubRunOptions read FOptions;
  end;

function DefaultHubRunOptions: THubRunOptions;
function HubRunSearchCommand(ARole: THubRole; const ACommand: string;
  AFiles: TStrings; ACancel: PInteger): string;

{ Owns nothing passed in. AReport must be created by the caller; cleared then filled.
  ARoots: TStrings of paths or TAgentRoot objects (same as AgentExpandRoots).
  ACheckpoint: when it can be resumed, ARoots and AOptions are ignored, except HistoryId:
  the request, the options and the file list are the ones of the first part.
  AOnScan: percentage of the file being counted, for the status line only (AOnStatus lines
  also go to the run history). AScanState: SCAN_STATE_*; see uAgentLogScan. }
function AgentHubRun(ARoots: TStrings; const AOptions: THubRunOptions;
  ACancel: PInteger; AOnStatus: THubStatusEvent; AReport: THubReport;
  ACheckpoint: THubCheckpoint = nil; AOnScan: THubStatusEvent = nil;
  AScanState: PInteger = nil): Boolean;

implementation

uses
  Windows, StrUtils, uFastFileAIClient, uAgentProtocol,
  uAgentTools, uAgentDescribe, uAgentSql, uSearchCommands, uAgentRunHistory,
  uAgentFolderCompare, uI18n, uFastFilePaths;

const
  HUB_MAX_TOOL_CHARS = 12000;
  HUB_MAX_PLAN_CHARS = 8000;
  { One finding per log file, most errors first; the totals cover every file read. }
  HUB_MAX_LOG_FINDINGS = 10;
  { The same for personal data, most occurrences first. }
  HUB_MAX_PRIVACY_FINDINGS = 10;

type
  THubDiscoverBridge = class
  public
    OnStatus: THubStatusEvent;
    procedure Progress(AListed: Integer);
  end;

function DefaultHubRunOptions: THubRunOptions;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.Prefs := DefaultAgentPrefs;
  Result.MaxTurnsPerAgent := 6;
  Result.MaxToolCallsPerAgent := 12;
  Result.HistoryId := '';
  Result.CompareFolders := False;
end;

constructor THubCheckpoint.Create;
begin
  inherited Create;
  Reset;
end;

destructor THubCheckpoint.Destroy;
begin
  Release;
  inherited;
end;

procedure THubCheckpoint.Release;
begin
  FreeAndNil(FDiscovery);
  FreeAndNil(FPlan);
  FreeAndNil(FResults);
  FreeAndNil(FLogScan);
  FreeAndNil(FPrivScan);
end;

procedure THubCheckpoint.Reset;
begin
  Release;
  FDiscovery := THubDiscovery.Create;
  FPlan := THubPlan.Create;
  FResults := TObjectList<THubAgentResult>.Create(True);
  FLogScan := TLogScanResult.Create;
  FPrivScan := TPrivacyScanResult.Create;
  FPlanned := False;
  FLogScanned := False;
  FPrivScanned := False;
  FFinished := False;
  FStoppedRole := -1;
  FElapsedMs := 0;
end;

function THubCheckpoint.ResultOf(ARole: THubRole): THubAgentResult;
var
  I: Integer;
begin
  for I := 0 to FResults.Count - 1 do
    if FResults[I].Role = ARole then
      Exit(FResults[I]);
  Result := nil;
end;

{ Takes ownership. A new failure with no findings does not erase findings of an earlier try. }
procedure THubCheckpoint.Store(AResult: THubAgentResult);
var
  Old: THubAgentResult;
begin
  if FStoppedRole = Ord(AResult.Role) then
    FStoppedRole := -1;
  Old := ResultOf(AResult.Role);
  if Old = nil then
    FResults.Add(AResult)
  else if AResult.StatusOk or (AResult.Findings.Count > 0) or (Old.Findings.Count = 0) then
    FResults[FResults.IndexOf(Old)] := AResult
  else
    AResult.Free;
end;

function THubCheckpoint.PendingRoles: TArray<THubRole>;
var
  I: Integer;
  Role: THubRole;
  AR: THubAgentResult;
  Seen: set of THubRole;

  procedure Add(ARole: THubRole);
  begin
    if ARole in Seen then Exit;
    Include(Seen, ARole);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := ARole;
  end;

begin
  SetLength(Result, 0);
  Seen := [];
  if FStoppedRole >= 0 then
    Add(THubRole(FStoppedRole));
  for I := 0 to FPlan.Tasks.Count - 1 do
  begin
    Role := FPlan.Tasks[I].Role;
    AR := ResultOf(Role);
    if (AR = nil) or not AR.StatusOk then
      Add(Role);
  end;
end;

function THubCheckpoint.CanResume: Boolean;
begin
  Result := FPlanned and (not FFinished or (Length(PendingRoles) > 0));
end;

function THubCheckpoint.PendingText: string;
var
  Role: THubRole;
begin
  Result := '';
  for Role in PendingRoles do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + TrText(HubRoleCaptionKey(Role));
  end;
  if Result = '' then
    Result := TrText('Hub.Phase.synthesize');
end;

function Stopped(ACancel: PInteger): Boolean;
begin
  Result := Assigned(ACancel) and (ACancel^ <> 0);
end;

function HubRunSearchCommand(ARole: THubRole; const ACommand: string;
  AFiles: TStrings; ACancel: PInteger): string;
var
  C: TSearchCommand;
begin
  try
    C := ParseSearchCommand(ACommand);
    if C.Mark or C.BookmarksOnly then
      Exit('error=diagnosis is read-only and has no bookmark state; use the main window grep modal for bookmarks');
    if (ARole = hrInventory) and (C.Kind <> sckGlob) then
      Exit('error=inventory can use glob paths only, not grep content');
    Result := SearchCommandTool(ACommand, AFiles, ACancel, HUB_MAX_TOOL_CHARS);
  except
    on E: ESearchCommand do Result := 'error=' + E.Message;
  end;
end;

procedure Status(AOnStatus: THubStatusEvent; APhase: THubPhase; const ADetail: string);
begin
  if Assigned(AOnStatus) then
    AOnStatus(APhase, ADetail);
end;

function RoleAllowed(ARole: THubRole; ATool: TAgentToolKind): Boolean;
begin
  case ARole of
    hrInventory:
      Result := ATool in [atkList, atkDescribe, atkCommand];
    hrStructure:
      Result := ATool in [atkList, atkDescribe, atkRead, atkCommand];
    hrContent:
      Result := ATool in [atkList, atkDescribe, atkRead, atkSearch, atkCount, atkCommand];
    hrSql:
      Result := ATool in [atkList, atkDescribe, atkRead, atkSql, atkCommand];
    hrPrivacy:
      Result := ATool in [atkList, atkDescribe, atkRead, atkSearch, atkCount, atkCommand];
    hrActions:
      Result := ATool in [atkList, atkDescribe, atkRead, atkSearch, atkCount, atkCommand];
  else
    Result := False;
  end;
end;

function RoleToolsHint(ARole: THubRole): string;
begin
  case ARole of
    hrInventory: Result := 'list_files, describe_files';
    hrStructure: Result := 'list_files, describe_files, read_lines';
    hrContent: Result := 'list_files, describe_files, read_lines, search, count';
    hrSql: Result := 'list_files, describe_files, read_lines, sql';
    hrPrivacy: Result := 'list_files, describe_files, read_lines, search, count';
    else Result := 'list_files, describe_files, read_lines, search, count';
  end;
  Result := Result + ', search_command';
end;

function RoleFocusHint(ARole: THubRole): string;
begin
  case ARole of
    hrInventory:
      Result := 'Map folders, extensions, sizes, naming patterns; do not deep-read file bodies.';
    hrStructure:
      Result := 'Encoding, EOL, delimiter, columns, binary vs text; sample with describe_files/read_lines.';
    hrContent:
      Result := 'Content patterns, errors, empty fields, purpose of files; use search/count with evidence.';
    hrSql:
      Result := 'Delimited/tabular files: columns, SQL checks, inconsistencies; SELECT only. Keys missing between ' +
        'two files: SELECT ... FROM a x LEFT JOIN b y ON x.key = y.key WHERE y.key IS NULL.';
    hrPrivacy:
      Result := 'PII candidates (emails, phones, CPF/CNPJ-like, names, cards); evidence required.';
    else
      Result := 'Suggest safe next actions for the FastFile AI agent (edits/anonymize); do not invent writes.';
  end;
end;

procedure AddTaskUnique(APlan: THubPlan; ARole: THubRole; const AFocus: string);
var
  I: Integer;
  T: THubTask;
begin
  for I := 0 to APlan.Tasks.Count - 1 do
    if APlan.Tasks[I].Role = ARole then
      Exit;
  T := THubTask.Create;
  T.Role := ARole;
  T.Focus := AFocus;
  T.DependsOn := '';
  if ARole <> hrInventory then
    T.DependsOn := 'inventory';
  APlan.Tasks.Add(T);
end;

procedure BuildFallbackPlan(const ARequest: string; const AForced: string; APlan: THubPlan);
var
  R: string;
  Role: THubRole;
  Parts: TStringList;
  I: Integer;
begin
  APlan.Tasks.Clear;
  APlan.FromFallback := True;
  APlan.Objective := Trim(ARequest);
  if APlan.Objective = '' then
    APlan.Objective := 'Diagnose selected folders and files';
  APlan.Rationale := 'rule-based plan';

  if Trim(AForced) <> '' then
  begin
    Parts := TStringList.Create;
    try
      Parts.StrictDelimiter := True;
      Parts.Delimiter := ',';
      Parts.DelimitedText := LowerCase(AForced);
      AddTaskUnique(APlan, hrInventory, RoleFocusHint(hrInventory));
      for I := 0 to Parts.Count - 1 do
        if HubRoleFromId(Trim(Parts[I]), Role) and (Role <> hrInventory) then
          AddTaskUnique(APlan, Role, RoleFocusHint(Role));
    finally
      Parts.Free;
    end;
    if APlan.Tasks.Count > 0 then Exit;
  end;

  R := LowerCase(ARequest);
  AddTaskUnique(APlan, hrInventory, RoleFocusHint(hrInventory));
  AddTaskUnique(APlan, hrStructure, RoleFocusHint(hrStructure));
  if (PosBMH('sql', R) > 0) or (PosBMH('csv', R) > 0) or (PosBMH('coluna', R) > 0) or
     (PosBMH('column', R) > 0) or (PosBMH('delimit', R) > 0) or (PosBMH('tabular', R) > 0) then
    AddTaskUnique(APlan, hrSql, RoleFocusHint(hrSql))
  else
    AddTaskUnique(APlan, hrContent, RoleFocusHint(hrContent));
  if (PosBMH('priv', R) > 0) or (PosBMH('pii', R) > 0) or (PosBMH('anonim', R) > 0) or
     (PosBMH('anonym', R) > 0) or (PosBMH('lgpd', R) > 0) or (PosBMH('gdpr', R) > 0) or
     (PosBMH('email', R) > 0) or (PosBMH('cpf', R) > 0) then
    AddTaskUnique(APlan, hrPrivacy, RoleFocusHint(hrPrivacy));
  if (PosBMH('edit', R) > 0) or (PosBMH('corrig', R) > 0) or (PosBMH('fix', R) > 0) or
     (PosBMH('alter', R) > 0) or (PosBMH('substitu', R) > 0) then
    AddTaskUnique(APlan, hrActions, RoleFocusHint(hrActions));
end;

function InvokePlain(const APrompt: string; ACancel: PInteger; out ARaw, AErr: string): Boolean;
var
  WideAns: WideString;
  Attempt: Integer;
  Prompt: string;
begin
  Result := False;
  ARaw := '';
  AErr := '';
  Prompt := APrompt;
  for Attempt := 1 to 3 do
  begin
    if Stopped(ACancel) then
    begin
      AErr := 'stopped';
      Exit;
    end;
    Result := FastFileAIInvokePrompt(WideString(Prompt), WideAns, AErr, nil);
    ARaw := HubDisplayText(Trim(string(WideAns)));
    if Result and (ARaw <> '') then
      Exit;
    Result := False;
    if Stopped(ACancel) then
    begin
      AErr := 'stopped';
      Exit;
    end;
    Prompt := APrompt + #13#10#13#10 +
      'Your previous reply was empty or invalid. Return one JSON object as plain text only.';
  end;
end;

function PlanWithLlm(const ARequest: string; ADiscovery: THubDiscovery;
  ACancel: PInteger; APlan: THubPlan): Boolean;
var
  Prompt, Raw, Err, LogRule: string;
begin
  Result := False;
  LogRule := '';
  if LogScanHasLogName(ADiscovery.Files) then
    LogRule := ' The selection has log files: include content, unless the request is only about ' +
      'names, sizes or layout; the host counts ERROR/WARN lines for it.';
  Prompt :=
    'You are the Planner of FastFile folder diagnosis hub.'#13#10 +
    'Return ONLY one JSON object:'#13#10 +
    '{"objective":"...","rationale":"...","tasks":[{"agent":"inventory|structure|content|sql|privacy|actions",' +
    '"focus":"...","dependsOn":"inventory"}]}'#13#10 +
    'Rules: always include inventory first; pick 2..5 agents; specialists never talk to each other; ' +
    'focus on large files / folders / data quality, not source-code architecture. ' +
    'Read-only search_command is available: glob matches selected paths (inventory), grep searches contents ' +
    '(content/privacy). The UI has bare grep/glob launchers and AI suggestions; never plan bookmark changes ' +
    'or app actions in diagnosis. Preserve user patterns and selected-source scope.' + LogRule + #13#10#13#10 +
    'User request:'#13#10 + ARequest + #13#10#13#10 +
    'Discovery brief:'#13#10 + Copy(ADiscovery.BriefText(60), 1, HUB_MAX_PLAN_CHARS);
  if not InvokePlain(Prompt, ACancel, Raw, Err) then
    Exit;
  Result := HubParsePlan(Raw, APlan);
  if Result then
    APlan.FromFallback := False;
end;

function Clip(const S: string; AMax: Integer): string;
begin
  if Length(S) > AMax then
    Result := Copy(S, 1, AMax) + #13#10 + '...[truncated]'
  else
    Result := S;
end;

function RunTool(ARole: THubRole; const P: TAgentTurn; AFiles: TStrings;
  const APrefs: TAgentPrefs; ACancel: PInteger; var AToolCalls: Integer): string;
var
  Count, Limit: Integer;
  SqlRes: TAgentSqlResult;
  SqlPath, JoinPath, SqlErr: string;
  Sample: TStringList;
  I, N: Integer;
begin
  if not RoleAllowed(ARole, P.Tool) then
    Exit('error=tool not allowed for this specialist. Allowed: ' + RoleToolsHint(ARole));
  Inc(AToolCalls);
  case P.Tool of
    atkCommand:
      Result := HubRunSearchCommand(ARole, P.Command, AFiles, ACancel);
    atkList:
      Result := AgentToolList(AFiles, HUB_MAX_TOOL_CHARS);
    atkDescribe:
      begin
        Sample := TStringList.Create;
        try
          N := AFiles.Count;
          if N > 12 then N := 12;
          if P.Path <> '' then
          begin
            if AgentFileAllowed(P.Path, AFiles) then
              Sample.Add(P.Path)
            else
              Exit('error=path outside selection');
          end
          else
            for I := 0 to N - 1 do
              Sample.Add(AFiles[I]);
          Result := Clip(AgentToolDescribe(Sample, ACancel, HUB_MAX_TOOL_CHARS, 8), HUB_MAX_TOOL_CHARS);
        finally
          Sample.Free;
        end;
      end;
    atkRead:
      if not AgentFileAllowed(P.Path, AFiles) then
        Result := 'error=path outside selection'
      else
      begin
        Count := P.Count;
        if Count <= 0 then Count := 40;
        if Count > APrefs.MaxReadLines then Count := APrefs.MaxReadLines;
        Result := Clip(AgentToolReadLines(P.Path, P.StartLine, Count, ACancel,
          AgentIndexPathFor(APrefs, P.Path)), HUB_MAX_TOOL_CHARS);
      end;
    atkSearch:
      if not AgentFileAllowed(P.Path, AFiles) then
        Result := 'error=path outside selection'
      else
      begin
        Limit := P.Limit;
        if Limit <= 0 then Limit := 40;
        if Limit > APrefs.MaxSearchHits then Limit := APrefs.MaxSearchHits;
        Result := Clip(AgentToolSearch(P.Path, P.Needle, Limit, ACancel,
          P.CaseSensitive = 1, P.WholeWord = 1), HUB_MAX_TOOL_CHARS);
      end;
    atkCount:
      Result := Clip(AgentToolCount(AFiles, P.Needle, 8, ACancel,
        P.CaseSensitive = 1, P.WholeWord = 1), HUB_MAX_TOOL_CHARS);
    atkSql:
      begin
        SqlPath := P.Path;
        if not AgentSqlPaths(P.Sql, AFiles, SqlPath, JoinPath, SqlErr) then
          Result := 'error=' + SqlErr
        else if (SqlPath = '') or not AgentFileAllowed(SqlPath, AFiles) then
          Result := 'error=sql needs a path inside the selection'
        else
        begin
          SqlRes := AgentToolSql(SqlPath, P.Sql, P.AnonDelimiter, P.SqlHeader, 80, ACancel, JoinPath);
          Result := Clip(SqlRes.Text, HUB_MAX_TOOL_CHARS);
        end;
      end;
  else
    Result := 'error=unknown or blocked tool';
  end;
end;

function BuildSpecialistOpening(ARole: THubRole; const ARequest, AFocus: string;
  ADiscovery: THubDiscovery; const ADepContext, AHostBrief: string): string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Add('You are the FastFile hub specialist "' + HubRoleId(ARole) + '".');
    SL.Add(RoleFocusHint(ARole));
    if AFocus <> '' then
      SL.Add('Task focus: ' + AFocus);
    SL.Add('User request: ' + ARequest);
    SL.Add('Read-only analysis of large files/folders. Never invent paths or line numbers.');
    SL.Add('Tools (one JSON object per reply): ' + RoleToolsHint(ARole));
    SL.Add('Examples: {"tool":"list_files"}  {"tool":"describe_files"}  ' +
      '{"tool":"read_lines","path":"...","start":1,"count":40}  ' +
      '{"tool":"search","path":"...","needle":"...","limit":40}  ' +
      '{"tool":"count","needle":"..."}  {"tool":"sql","path":"...","sql":"SELECT ..."}');
    SL.Add('When finished, return ONLY:');
    SL.Add('{"summary":"...","confidence":0.0-1.0,"findings":[{"title":"...","description":"...",' +
      '"severity":"CRITICAL|HIGH|MEDIUM|LOW|INFO","category":"...","evidence":{"file":"...","lines":"12-20",' +
      '"excerpt":"..."},"recommendation":"..."}],"recommendations":["..."]}');
    SL.Add('Every important finding MUST include evidence.file (and lines when possible).');
    SL.Add('Discovery brief:');
    SL.Add(Copy(ADiscovery.BriefText(50), 1, 6000));
    if (ARole = hrContent) and (AHostBrief <> '') then
    begin
      SL.Add('Log levels already counted by the host over the files below (exact unless marked partial):');
      SL.Add(Copy(AHostBrief, 1, 5000));
      SL.Add('The report already has one finding per file with these numbers. Do not count them again and ' +
        'do not repeat them as findings. Use read_lines on the peak ranges to find which messages repeat, ' +
        'the likely cause and the order of events, and cite those lines as evidence.');
    end;
    if ARole = hrPrivacy then
    begin
      if AHostBrief <> '' then
      begin
        SL.Add('Personal data already counted by the host over the files below (exact unless marked partial):');
        SL.Add(Copy(AHostBrief, 1, 5000));
        SL.Add('The report already has one finding per file with these numbers. Do not count them again and ' +
          'do not repeat them as findings. Look for what the host cannot count: names, addresses, birth dates, ' +
          'health data, passwords or keys, documents of other countries, and columns that identify a person.');
      end;
      SL.Add('Never copy a full personal value into any field of your answer. Cite the file and the lines, and ' +
        'write values only in masked form, such as a***@***.com or ***.***.***-25.');
    end;
    if Trim(ADepContext) <> '' then
    begin
      SL.Add('Context from dependency agents:');
      SL.Add(Copy(ADepContext, 1, 4000));
    end;
    SL.Add('search_command is available read-only, e.g. {"tool":"search_command","command":"glob \"*.csv\""} ' +
      'or {"tool":"search_command","command":"grep -i -F \"error\" --glob \"*.log\" --limit 200"}. ' +
      'Inventory may use glob only. glob matches paths (* ? **), grep matches content, literal and case-sensitive ' +
      'by default. -i ignores case, -E PCRE regex, -v inverse, -w whole words, -F literal. ' +
      '--limit 1..10000 is a global hit cap, default 200. partial=True is not an exact total. ' +
      'Use only discovered files; ** does not enable recursion. No shell or external paths. ' +
      'An optional single file operand after the pattern narrows the discovered list only; ' +
      'it cannot open new files or grant access outside that list. No file operand is required. ' +
      'The tool streams GB files in blocks, stops immediately at its hit cap and reports partial results. ' +
      'Lines over 16,777,216 decoded characters fail explicitly, never silently truncate. ' +
      'Translate multilingual intent but preserve user patterns. Never use --mark or --bookmarks in diagnosis. ' +
      'Recommend the main window for bookmark operations. Bare grep/glob opens the interactive modal when ' +
      'typed by the user; the read-only tool returns help instead. Find, Filter and Bookmarks have grep/glob ' +
      'buttons; their modal offers AI suggestions that require explicit Run command. ' +
      'Named groups (?<name>...) or (?P<name>...) with -E become result-table columns.');
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

function RunSpecialist(ARole: THubRole; const ARequest, AFocus: string;
  ADiscovery: THubDiscovery; AFiles: TStrings; const APrefs: TAgentPrefs;
  const ADepContext, AHostBrief: string; ACancel: PInteger; AMaxTurns, AMaxTools: Integer;
  AOnStatus: THubStatusEvent; AResult: THubAgentResult;
  const AHistoryId: string): Boolean;
var
  Opening, Prompt, Transcript, Raw, Err, ToolOut: string;
  Turn: Integer;
  Parsed: TAgentTurn;
  Finished: Boolean;
begin
  Result := False;
  AResult.Role := ARole;
  AResult.ToolCalls := 0;
  AResult.StatusOk := False;
  Opening := BuildSpecialistOpening(ARole, ARequest, AFocus, ADiscovery, ADepContext, AHostBrief);
  Transcript := '';
  Finished := False;
  for Turn := 1 to AMaxTurns do
  begin
    if Stopped(ACancel) then
    begin
      AResult.StatusNote := 'stopped';
      Exit;
    end;
    Status(AOnStatus, hpDelegate, HubRoleId(ARole) + ' turn ' + IntToStr(Turn));
    if Transcript = '' then
      Prompt := Opening
    else
      Prompt := Opening + #13#10#13#10 + 'Transcript so far:'#13#10 + Copy(Transcript, 1, 10000) +
        #13#10#13#10 + 'Continue: one tool JSON, or the final AgentAnalysis JSON.';
    if not InvokePlain(Prompt, ACancel, Raw, Err) then
    begin
      AResult.StatusNote := Err;
      Exit;
    end;
    if HubParseAgentAnalysis(Raw, AResult) and (PosBMH('"tool"', LowerCase(HubExtractJsonObject(Raw))) = 0) then
    begin
      Finished := True;
      Break;
    end;
    Parsed := ParseAgentTurn(Raw);
    if Parsed.Tool = atkNone then
    begin
      if HubParseAgentAnalysis(Raw, AResult) then
      begin
        Finished := True;
        Break;
      end;
      Transcript := Transcript + #13#10 + 'MODEL ' + Clip(Raw, 500) + #13#10 +
        'HOST error=expected a tool or AgentAnalysis JSON';
      Continue;
    end;
    if AResult.ToolCalls >= AMaxTools then
    begin
      Transcript := Transcript + #13#10 + 'HOST error=tool budget exhausted; return AgentAnalysis JSON now';
      Continue;
    end;
    ToolOut := RunTool(ARole, Parsed, AFiles, APrefs, ACancel, AResult.ToolCalls);
    if AHistoryId <> '' then
      AgentRunHistoryAddEvent(AHistoryId, HubRoleId(ARole) + ' ' + Parsed.RawTool +
        ': ' + AgentRunClip(ToolOut, AGENT_RUN_CLIP_TOOL));
    Transcript := Transcript + #13#10 + 'TOOL ' + Parsed.RawTool + ' => ' + ToolOut;
  end;
  if not Finished then
  begin
    { Last chance: ask for analysis only. }
    Prompt := Opening + #13#10#13#10 + 'Transcript:'#13#10 + Copy(Transcript, 1, 10000) + #13#10#13#10 +
      'Stop using tools. Return the AgentAnalysis JSON object now.';
    if InvokePlain(Prompt, ACancel, Raw, Err) then
      Finished := HubParseAgentAnalysis(Raw, AResult);
  end;
  AResult.StatusOk := Finished and ((AResult.Findings.Count > 0) or (Trim(AResult.Summary) <> ''));
  if not AResult.StatusOk and (AResult.StatusNote = '') then
    AResult.StatusNote := 'insufficient analysis';
  Result := AResult.StatusOk;
end;

function EvaluateResult(AResult: THubAgentResult): Boolean;
var
  WithEv, I: Integer;
begin
  if not AResult.StatusOk then
    Exit(False);
  if AResult.Confidence < 0.35 then
    Exit(False);
  if AResult.Findings.Count = 0 then
    Exit(Trim(AResult.Summary) <> '');
  WithEv := 0;
  for I := 0 to AResult.Findings.Count - 1 do
    if Trim(AResult.Findings[I].Evidence.FilePath) <> '' then
      Inc(WithEv);
  Result := (WithEv * 2 >= AResult.Findings.Count) or (AResult.Findings.Count <= 1);
end;

function DepContextFor(APlan: THubPlan; ATask: THubTask;
  ADone: TObjectDictionary<THubRole, THubAgentResult>): string;
var
  Parts: TStringList;
  I: Integer;
  Role: THubRole;
  AR: THubAgentResult;
  S: string;
begin
  Result := '';
  if Trim(ATask.DependsOn) = '' then Exit;
  Parts := TStringList.Create;
  try
    Parts.StrictDelimiter := True;
    Parts.Delimiter := ',';
    Parts.DelimitedText := LowerCase(ATask.DependsOn);
    S := '';
    for I := 0 to Parts.Count - 1 do
      if HubRoleFromId(Trim(Parts[I]), Role) and ADone.TryGetValue(Role, AR) then
        S := S + HubRoleId(Role) + ': ' + AR.Summary + #13#10;
    Result := S;
  finally
    Parts.Free;
  end;
end;

function RoleReady(ATask: THubTask; ADone: TObjectDictionary<THubRole, THubAgentResult>): Boolean;
var
  Parts: TStringList;
  I: Integer;
  Role: THubRole;
begin
  Result := True;
  if Trim(ATask.DependsOn) = '' then Exit;
  Parts := TStringList.Create;
  try
    Parts.StrictDelimiter := True;
    Parts.Delimiter := ',';
    Parts.DelimitedText := LowerCase(ATask.DependsOn);
    for I := 0 to Parts.Count - 1 do
      if HubRoleFromId(Trim(Parts[I]), Role) and not ADone.ContainsKey(Role) then
        Exit(False);
  finally
    Parts.Free;
  end;
end;

procedure Aggregate(AReport: THubReport; AResults: TObjectList<THubAgentResult>);
var
  I, J, Seq: Integer;
  AR: THubAgentResult;
  F, CopyF: THubFinding;
  Pref: string;
begin
  AReport.Findings.Clear;
  for I := 0 to AResults.Count - 1 do
  begin
    AR := AResults[I];
    Pref := HubFindingPrefix(AR.Role);
    Seq := 0;
    for J := 0 to AR.Findings.Count - 1 do
    begin
      F := AR.Findings[J];
      Inc(Seq);
      CopyF := THubFinding.Create;
      CopyF.Id := Format('%s-%.3d', [Pref, Seq]);
      CopyF.Role := F.Role;
      CopyF.Title := F.Title;
      CopyF.Description := F.Description;
      CopyF.Severity := F.Severity;
      CopyF.Category := F.Category;
      CopyF.Evidence := F.Evidence;
      CopyF.Recommendation := F.Recommendation;
      CopyF.FilterText := F.FilterText;
      AReport.Findings.Add(CopyF);
    end;
  end;
end;

function PlanHasRole(APlan: THubPlan; ARole: THubRole): Boolean;
var
  I: Integer;
begin
  for I := 0 to APlan.Tasks.Count - 1 do
    if APlan.Tasks[I].Role = ARole then Exit(True);
  Result := False;
end;

{ Host findings, before the ones from the AI: same numbers as the file, in the UI language. }
procedure AddLogFindings(AReport: THubReport; AScan: TLogScanResult);
var
  I, Shown, WithHits: Integer;
  Stat: TLogFileStat;
  Level: TLogLevelStat;
  F: THubFinding;
  SL: TStringList;
begin
  if (AScan.Files.Count = 0) and (AScan.NotRead = 0) then Exit;
  Shown := 0;
  WithHits := 0;
  SL := TStringList.Create;
  try
    for I := 0 to AScan.Files.Count - 1 do
    begin
      Stat := AScan.Files[I];
      if Stat.Partial then
        AReport.Limitations.Add(Format(TrText('Hub.Log.Partial'), [Stat.Path, Stat.Lines]));
      if Stat.LongLine then
        AReport.Limitations.Add(Format(TrText('Hub.Scan.LongLine'),
          [Stat.Path, FASTFILE_MAX_RAW_LINE_BYTES]));
      if not Stat.HasHits then Continue;
      Inc(WithHits);
      if Shown >= HUB_MAX_LOG_FINDINGS then Continue;
      Level := Stat.MainLevel;
      F := THubFinding.Create;
      F.Role := hrContent;
      F.Category := 'log';
      F.Id := Format('LOG-%.3d', [Shown + 1]);
      F.Title := Format(TrText('Hub.Log.Title'),
        [ExtractFileName(Stat.Path), Stat.Errors.Count, Stat.Warnings.Count]);
      if Stat.Errors.Count > 0 then
        F.Severity := hsMedium
      else
        F.Severity := hsLow;
      SL.Clear;
      if Stat.Errors.Count > 0 then
        SL.Add(Format(TrText('Hub.Log.Errors'),
          [Stat.Errors.Count, LogLineRange(Stat.Errors.FirstLine, Stat.Errors.LastLine)]));
      if Stat.Warnings.Count > 0 then
        SL.Add(Format(TrText('Hub.Log.Warnings'),
          [Stat.Warnings.Count, LogLineRange(Stat.Warnings.FirstLine, Stat.Warnings.LastLine)]));
      SL.Add(Format(TrText('Hub.Log.Peak'),
        [Level.PeakCount, LogLineRange(Level.PeakFrom, Level.PeakTo)]));
      F.Description := Trim(SL.Text);
      F.Evidence.FilePath := Stat.Path;
      F.Evidence.Lines := LogLineRange(Level.PeakFrom, Level.PeakTo);
      F.Evidence.Excerpt := AgentRunMaskText(Level.PeakText);
      F.FilterText := Stat.SuggestedFilter;
      F.Recommendation := Format(TrText('Hub.Log.Suggest'), [F.FilterText]);
      AReport.Findings.Insert(Shown, F);
      Inc(Shown);
    end;
    SL.Clear;
    SL.Add('### ' + TrText('Hub.Log.Heading'));
    SL.Add(Format(TrText('Hub.Log.Total'),
      [AScan.Files.Count, AScan.TotalErrors, AScan.TotalWarnings]));
    if WithHits > Shown then
      SL.Add(Format(TrText('Hub.Log.More'), [Shown, WithHits]));
    AReport.LogSection := Trim(SL.Text);
  finally
    SL.Free;
  end;
  if AScan.NotRead > 0 then
    AReport.Limitations.Add(Format(TrText('Hub.Log.NotRead'), [AScan.NotRead]));
end;

function PrivacyKindLabel(AKind: TPrivacyKind): string;
begin
  case AKind of
    pkEmail: Result := TrText('Hub.Priv.Email');
    pkCpf: Result := 'CPF';
    pkCnpj: Result := 'CNPJ';
    pkCard: Result := TrText('Hub.Priv.Card');
  else
    Result := TrText('Hub.Priv.Phone');
  end;
end;

{ Host findings, one per file: counts and masked samples, in the UI language. }
procedure AddPrivacyFindings(AReport: THubReport; AScan: TPrivacyScanResult);

  procedure AddCount(var AText: string; AKind: TPrivacyKind; ACount: Int64);
  begin
    if ACount = 0 then Exit;
    if AText <> '' then
      AText := AText + ', ';
    AText := AText + PrivacyKindLabel(AKind) + ' ' + IntToStr(ACount);
  end;

  { In backquotes: asterisks are formatting marks in an exported .md file. }
  function SampleText(const AStat: TPrivacyStat): string;
  var
    I: Integer;
  begin
    Result := '';
    for I := 0 to High(AStat.Samples) do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + '`' + AStat.Samples[I] + '`';
    end;
  end;

var
  I, Shown, WithHits: Integer;
  Stat: TPrivacyFileStat;
  K: TPrivacyKind;
  F: THubFinding;
  Counts: string;
  SL: TStringList;
begin
  if (AScan.Files.Count = 0) and (AScan.NotRead = 0) then Exit;
  Shown := 0;
  WithHits := AScan.FilesWithHits;
  SL := TStringList.Create;
  try
    for I := 0 to AScan.Files.Count - 1 do
    begin
      Stat := AScan.Files[I];
      if Stat.Partial then
        AReport.Limitations.Add(Format(TrText('Hub.Log.Partial'), [Stat.Path, Stat.Lines]));
      if Stat.LongLine then
        AReport.Limitations.Add(Format(TrText('Hub.Scan.LongLine'),
          [Stat.Path, FASTFILE_MAX_RAW_LINE_BYTES]));
      if (Stat.Total = 0) or (Shown >= HUB_MAX_PRIVACY_FINDINGS) then Continue;
      F := THubFinding.Create;
      F.Role := hrPrivacy;
      F.Category := 'privacy';
      F.Id := Format('PII-%.3d', [Shown + 1]);
      Counts := '';
      SL.Clear;
      for K := Low(TPrivacyKind) to High(TPrivacyKind) do
      begin
        if Stat.Kinds[K].Count = 0 then Continue;
        AddCount(Counts, K, Stat.Kinds[K].Count);
        SL.Add(Format(TrText('Hub.Priv.Item'), [PrivacyKindLabel(K), Stat.Kinds[K].Count,
          LogLineRange(Stat.Kinds[K].FirstLine, Stat.Kinds[K].LastLine), SampleText(Stat.Kinds[K])]));
      end;
      F.Title := Format(TrText('Hub.Priv.Title'), [ExtractFileName(Stat.Path), Counts]);
      F.Description := Trim(SL.Text);
      if (Stat.Kinds[pkCpf].Count > 0) or (Stat.Kinds[pkCard].Count > 0) then
        F.Severity := hsHigh
      else if Stat.Kinds[pkCnpj].Count = Stat.Total then
        F.Severity := hsLow
      else
        F.Severity := hsMedium;
      F.Evidence.FilePath := Stat.Path;
      F.Evidence.Lines := IntToStr(Stat.Kinds[Stat.MainKind].FirstLine);
      F.Recommendation := TrText('Hub.Priv.Advice');
      F.HostAsk := True;
      if Stat.Kinds[pkEmail].Count = Stat.Total then
        F.HostAskKind := hakEmails
      else
        F.HostAskKind := hakPrivacy;
      AReport.Findings.Insert(Shown, F);
      Inc(Shown);
    end;
    SL.Clear;
    SL.Add('### ' + TrText('Hub.Priv.Heading'));
    if WithHits = 0 then
      SL.Add(Format(TrText('Hub.Priv.None'), [AScan.Files.Count]))
    else
    begin
      Counts := '';
      for K := Low(TPrivacyKind) to High(TPrivacyKind) do
        AddCount(Counts, K, AScan.Totals[K]);
      SL.Add(Format(TrText('Hub.Priv.Total'), [AScan.Files.Count, WithHits, Counts]));
      if WithHits > Shown then
        SL.Add(Format(TrText('Hub.Priv.More'), [Shown, WithHits]));
    end;
    SL.Add(TrText('Hub.Priv.Rule'));
    AReport.PrivacySection := Trim(SL.Text);
  finally
    SL.Free;
  end;
  if AScan.NotRead > 0 then
    AReport.Limitations.Add(Format(TrText('Hub.Priv.NotRead'), [AScan.NotRead]));
end;

{ The report is shown, exported and kept in the history: no personal value written by the AI
  stays whole. In a privacy finding the quote may hold a name or an address, which no detector
  recognizes, so only the first letter of each word is kept. File paths are not changed. }
procedure MaskAiTexts(AReport: THubReport; AResults: TObjectList<THubAgentResult>);
var
  I, J: Integer;
  F: THubFinding;
  AR: THubAgentResult;
  Strict: Boolean;
begin
  AReport.Request := PrivacyMaskText(AReport.Request);
  AReport.Objective := PrivacyMaskText(AReport.Objective);
  for I := 0 to AReport.Findings.Count - 1 do
  begin
    F := AReport.Findings[I];
    Strict := HubIsPrivacyFinding(F);
    F.Title := PrivacyMaskText(F.Title, Strict);
    F.Description := PrivacyMaskText(F.Description, Strict);
    F.Recommendation := PrivacyMaskText(F.Recommendation, Strict);
    if Trim(F.Evidence.Excerpt) = '' then Continue;
    if Strict then
      F.Evidence.Excerpt := '`' + PrivacyMaskWords(StringReplace(
        StringReplace(HubDisplayText(Trim(F.Evidence.Excerpt)), #13#10, ' ', [rfReplaceAll]),
        '`', '', [rfReplaceAll])) + '`'
    else
      F.Evidence.Excerpt := PrivacyMaskText(F.Evidence.Excerpt);
  end;
  for I := 0 to AResults.Count - 1 do
  begin
    AR := AResults[I];
    Strict := AR.Role = hrPrivacy;
    AR.Summary := PrivacyMaskText(AR.Summary, Strict);
    for J := 0 to AR.Recommendations.Count - 1 do
      AR.Recommendations[J] := PrivacyMaskText(AR.Recommendations[J], Strict);
  end;
end;

function Synthesize(const ARequest: string; ADiscovery: THubDiscovery;
  AReport: THubReport; ACancel: PInteger): string;
var
  Prompt, Raw, Err, Draft: string;
  I: Integer;
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.Add('files=' + IntToStr(ADiscovery.Files.Count));
    SL.Add('bytes=' + IntToStr(ADiscovery.TotalBytes));
    SL.Add('ext=' + ADiscovery.ExtSummary(10));
    for I := 0 to AReport.Findings.Count - 1 do
      if I < 40 then
        SL.Add(AReport.Findings[I].Id + ' ' + HubSeverityId(AReport.Findings[I].Severity) +
          ' ' + AReport.Findings[I].Title);
    Draft := SL.Text;
  finally
    SL.Free;
  end;
  Prompt :=
    'You are the Report Synthesizer for FastFile folder diagnosis.'#13#10 +
    'Write a concise executive summary (5-10 sentences) in the same language as the user request.'#13#10 +
    'Return ONLY JSON: {"executiveSummary":"...","keyRecommendations":["..."]}'#13#10#13#10 +
    'User request: ' + ARequest + #13#10#13#10 +
    'Facts:'#13#10 + Draft;
  if InvokePlain(Prompt, ACancel, Raw, Err) then
  begin
    Result := HubJsonString(HubExtractJsonObject(Raw), 'executiveSummary');
    if Result = '' then
      Result := HubJsonString(HubExtractJsonObject(Raw), 'summary');
  end
  else
    Result := '';
  if Trim(Result) = '' then
    Result := Format('Diagnosis of %d file(s) (%d bytes). %d finding(s).',
      [ADiscovery.Files.Count, ADiscovery.TotalBytes, AReport.Findings.Count]);
end;

procedure THubDiscoverBridge.Progress(AListed: Integer);
begin
  Status(OnStatus, hpDiscovery, IntToStr(AListed));
end;

procedure AddCompareFinding(AReport: THubReport; AItem: TFolderCompareFile;
  AIndex: Integer);
var
  F: THubFinding;
begin
  F := THubFinding.Create;
  F.Role := hrInventory;
  F.Category := 'compare';
  F.HostAsk := True;
  F.HostAskKind := hakFix;
  F.Id := Format('CMP-%.3d', [AIndex]);
  F.Severity := hsInfo;
  case AItem.Kind of
    fcOnlyLeft:
      begin
        F.Title := Format(TrText('Hub.Compare.TitleLeft'), [AItem.RelPath]);
        F.Description := TrText('Hub.Compare.DescLeft');
        F.Evidence.FilePath := AItem.LeftPath;
      end;
    fcOnlyRight:
      begin
        F.Title := Format(TrText('Hub.Compare.TitleRight'), [AItem.RelPath]);
        F.Description := TrText('Hub.Compare.DescRight');
        F.Evidence.FilePath := AItem.RightPath;
      end;
  else
    F.Title := Format(TrText('Hub.Compare.TitleDiff'), [AItem.RelPath]);
    F.Description := Format(TrText('Hub.Compare.DescDiff'),
      [AItem.LeftBytes, AItem.RightBytes]);
    F.Evidence.FilePath := AItem.LeftPath;
    F.Severity := hsLow;
  end;
  F.Recommendation := TrText('Hub.Compare.Advice');
  AReport.Findings.Add(F);
end;

procedure AppendCompareList(ALines: TStrings; const ATitle: string;
  AList: TObjectList<TFolderCompareFile>; ADiff: Boolean);
var
  I, N: Integer;
  Item: TFolderCompareFile;
begin
  ALines.Add(ATitle + ':');
  if AList.Count = 0 then
  begin
    ALines.Add('  ' + TrText('Hub.Compare.None'));
    Exit;
  end;
  N := AList.Count;
  if N > CMP_MAX_LISTED then
    N := CMP_MAX_LISTED;
  for I := 0 to N - 1 do
  begin
    Item := AList[I];
    if ADiff then
      ALines.Add('  ' + Format(TrText('Hub.Compare.DiffLine'),
        [Item.RelPath, Item.LeftBytes, Item.RightBytes]))
    else
      ALines.Add('  ' + Item.RelPath);
  end;
  if AList.Count > N then
    ALines.Add('  ' + Format(TrText('Hub.Compare.More'), [N, AList.Count]));
end;

function RunFolderCompare(ARoots: TStrings; const AOptions: THubRunOptions;
  ACancel: PInteger; AOnStatus: THubStatusEvent; AReport: THubReport): Boolean;
var
  Cmp: TFolderCompareResult;
  WhyKey: string;
  SL: TStringList;
  I, Shown: Integer;
  Tick: Cardinal;
begin
  Result := False;
  Tick := GetTickCount;
  Cmp := TFolderCompareResult.Create;
  SL := TStringList.Create;
  try
    Status(AOnStatus, hpDiscovery, TrText('Hub.Compare.Mode'));
    if not AgentFolderCompare(ARoots, AOptions.Prefs, ACancel, Cmp,
      procedure(AListed: Integer)
      begin
        Status(AOnStatus, hpDiscovery, IntToStr(AListed));
      end, WhyKey) then
    begin
      if Stopped(ACancel) then
      begin
        Status(AOnStatus, hpCancelled, 'cancelled');
        Exit;
      end;
      if WhyKey <> '' then
      begin
        AReport.Limitations.Add(TrText(WhyKey));
        AReport.ExecutiveSummary := TrText(WhyKey);
        AReport.Objective := TrText('Hub.Compare.Mode');
        AReport.DurationMs := GetTickCount - Tick;
        AReport.Markdown := HubBuildReportMarkdown(AReport);
        Status(AOnStatus, hpFailed, WhyKey);
      end
      else
        Status(AOnStatus, hpFailed, 'compare');
      Exit;
    end;

    if AOptions.HistoryId <> '' then
    begin
      AgentRunHistorySetFiles(AOptions.HistoryId, Cmp.AllFiles,
        Cmp.LeftTruncated or Cmp.RightTruncated);
      AgentRunHistoryAddEvent(AOptions.HistoryId,
        Format('folder compare left=%d right=%d only_left=%d only_right=%d diff=%d same=%d',
          [Cmp.LeftFiles, Cmp.RightFiles, Cmp.OnlyLeft.Count, Cmp.OnlyRight.Count,
           Cmp.DiffSize.Count, Cmp.SameSize]));
    end;

    AReport.Objective := TrText('Hub.Compare.Mode');
    if (Trim(AOptions.Request) <> '') and
       not SameText(Trim(AOptions.Request), TrText('Hub.Compare.Mode')) then
      AReport.Objective := AReport.Objective + ' ' + #$2014 + ' ' + Trim(AOptions.Request);

    SL.Add(TrText('Hub.Compare.NoAI'));
    SL.Add(Format(TrText('Hub.Compare.Side'),
      [TrText('Hub.Compare.Left'), Cmp.LeftRoot, Cmp.LeftFiles, Cmp.LeftBytes]));
    SL.Add(Format(TrText('Hub.Compare.Side'),
      [TrText('Hub.Compare.Right'), Cmp.RightRoot, Cmp.RightFiles, Cmp.RightBytes]));
    SL.Add(Format(TrText('Hub.Compare.Totals'),
      [Cmp.OnlyLeft.Count, Cmp.OnlyRight.Count, Cmp.SameSize, Cmp.DiffSize.Count]));
    if Cmp.Identical then
      SL.Add(TrText('Hub.Compare.Same'));
    AReport.ExecutiveSummary := Trim(SL.Text);

    SL.Clear;
    SL.Add('### ' + TrText('Hub.Compare.Heading'));
    SL.Add(TrText('Hub.Compare.ExtHead'));
    for I := 0 to Cmp.Exts.Count - 1 do
      SL.Add(Format(TrText('Hub.Compare.ExtRow'),
        [Cmp.Exts[I].Ext, Cmp.Exts[I].LeftCount, Cmp.Exts[I].LeftBytes,
         Cmp.Exts[I].RightCount, Cmp.Exts[I].RightBytes]));
    SL.Add('');
    AppendCompareList(SL, TrText('Hub.Compare.OnlyLeft'), Cmp.OnlyLeft, False);
    SL.Add('');
    AppendCompareList(SL, TrText('Hub.Compare.OnlyRight'), Cmp.OnlyRight, False);
    SL.Add('');
    AppendCompareList(SL, TrText('Hub.Compare.DiffSize'), Cmp.DiffSize, True);
    AReport.CompareSection := Trim(SL.Text);
    AReport.InventorySection := AReport.CompareSection;

    Shown := 0;
    for I := 0 to Cmp.OnlyLeft.Count - 1 do
    begin
      if Shown >= CMP_MAX_FINDINGS then Break;
      Inc(Shown);
      AddCompareFinding(AReport, Cmp.OnlyLeft[I], Shown);
    end;
    Shown := 0;
    for I := 0 to Cmp.OnlyRight.Count - 1 do
    begin
      if Shown >= CMP_MAX_FINDINGS then Break;
      Inc(Shown);
      AddCompareFinding(AReport, Cmp.OnlyRight[I], AReport.Findings.Count + 1);
    end;
    Shown := 0;
    for I := 0 to Cmp.DiffSize.Count - 1 do
    begin
      if Shown >= CMP_MAX_FINDINGS then Break;
      Inc(Shown);
      AddCompareFinding(AReport, Cmp.DiffSize[I], AReport.Findings.Count + 1);
    end;

    if Cmp.LeftTruncated then
      AReport.Limitations.Add(Format(TrText('Hub.Compare.Truncated'),
        [Cmp.LeftRoot, AOptions.Prefs.MaxFiles]));
    if Cmp.RightTruncated then
      AReport.Limitations.Add(Format(TrText('Hub.Compare.Truncated'),
        [Cmp.RightRoot, AOptions.Prefs.MaxFiles]));
    if Cmp.LeftFiles = 0 then
      AReport.Limitations.Add(Format(TrText('Hub.Compare.Empty'), [Cmp.LeftRoot]));
    if Cmp.RightFiles = 0 then
      AReport.Limitations.Add(Format(TrText('Hub.Compare.Empty'), [Cmp.RightRoot]));

    AReport.DurationMs := GetTickCount - Tick;
    AReport.Markdown := HubBuildReportMarkdown(AReport);
    Status(AOnStatus, hpDone, IntToStr(AReport.Findings.Count));
    Result := True;
  finally
    SL.Free;
    Cmp.Free;
  end;
end;

function AgentHubRun(ARoots: TStrings; const AOptions: THubRunOptions;
  ACancel: PInteger; AOnStatus: THubStatusEvent; AReport: THubReport;
  ACheckpoint: THubCheckpoint; AOnScan: THubStatusEvent; AScanState: PInteger): Boolean;
var
  Opt: THubRunOptions;
  CP, OwnCP: THubCheckpoint;
  Resuming: Boolean;
  RanText, RanIds, KeptIds: string;
  Role: THubRole;
  Discovery: THubDiscovery;
  Plan: THubPlan;
  Prefs: TAgentPrefs;
  Tick: Cardinal;
  I, MaxTurns, MaxTools: Integer;
  AR: THubAgentResult;
  DoneMap: TObjectDictionary<THubRole, THubAgentResult>;
  Results: TObjectList<THubAgentResult>;
  Pending: TList<THubTask>;
  Task: THubTask;
  Ok: Boolean;
  Waves: Integer;
  Bridge: THubDiscoverBridge;
  LogBrief, PrivBrief: string;
  LogTick, ScanTick: Cardinal;

  procedure SetScanState(AValue: Integer);
  begin
    if AScanState <> nil then
      InterlockedExchange(AScanState^, AValue);
  end;

  { AOnStatus lines also go to the run history: at most one every 3 seconds, and only when a
    file starts. The percentage goes to AOnScan. }
  function ScanProgress(const AKey: string): TAgentScanProgress;
  begin
    Result :=
      procedure(const APath: string; AIndex, ATotal, APercent: Integer)
      var
        Line: string;
      begin
        Line := Format(TrText(AKey), [ExtractFileName(APath), AIndex, ATotal]);
        if (APercent = 0) and ((LogTick = 0) or (GetTickCount - LogTick >= 3000)) then
        begin
          LogTick := GetTickCount;
          ScanTick := LogTick;
          Status(AOnStatus, hpDelegate, Line);
        end
        else if (APercent > 0) and (GetTickCount - ScanTick >= 250) then
        begin
          ScanTick := GetTickCount;
          Status(AOnScan, hpDelegate, Format('%s %d%%', [Line, APercent]));
        end;
      end;
  end;

  function HostBrief(ARole: THubRole): string;
  begin
    case ARole of
      hrContent: Result := LogBrief;
      hrPrivacy: Result := PrivBrief;
    else
      Result := '';
    end;
  end;

  procedure Cancelled;
  begin
    Status(AOnStatus, hpCancelled, 'cancelled');
  end;

  procedure AddId(var AText: string; ARole: THubRole);
  begin
    if AText <> '' then
      AText := AText + ',';
    AText := AText + HubRoleId(ARole);
  end;

begin
  Result := False;
  if (ARoots = nil) or (AReport = nil) then Exit;
  Resuming := (ACheckpoint <> nil) and ACheckpoint.CanResume;
  Opt := AOptions;
  if Resuming then
  begin
    Opt := ACheckpoint.FOptions;
    Opt.HistoryId := AOptions.HistoryId;
  end
  else if ACheckpoint <> nil then
    ACheckpoint.Reset;
  Tick := GetTickCount;
  AReport.Request := Opt.Request;
  AReport.Findings.Clear;
  AReport.Limitations.Clear;
  AReport.AgentResults.Clear;
  AReport.Markdown := '';
  AReport.ExecutiveSummary := '';
  AReport.InventorySection := '';
  AReport.LogSection := '';
  AReport.PrivacySection := '';
  AReport.CompareSection := '';
  LogBrief := '';
  PrivBrief := '';
  LogTick := 0;
  ScanTick := 0;
  Prefs := Opt.Prefs;
  if Opt.CompareFolders then
  begin
    Result := RunFolderCompare(ARoots, Opt, ACancel, AOnStatus, AReport);
    Exit;
  end;
  MaxTurns := Opt.MaxTurnsPerAgent;
  if MaxTurns < 2 then MaxTurns := 2;
  if MaxTurns > 10 then MaxTurns := 10;
  MaxTools := Opt.MaxToolCallsPerAgent;
  if MaxTools < 3 then MaxTools := 3;
  if MaxTools > 25 then MaxTools := 25;

  OwnCP := nil;
  CP := ACheckpoint;
  if CP = nil then
  begin
    OwnCP := THubCheckpoint.Create;
    CP := OwnCP;
  end;
  CP.FOptions := Opt;
  CP.FFinished := False;
  Discovery := CP.FDiscovery;
  Plan := CP.FPlan;
  Results := TObjectList<THubAgentResult>.Create(True);
  DoneMap := TObjectDictionary<THubRole, THubAgentResult>.Create([]);
  Pending := TList<THubTask>.Create;
  Bridge := THubDiscoverBridge.Create;
  try
    Bridge.OnStatus := AOnStatus;
    if not Resuming then
    begin
      Status(AOnStatus, hpDiscovery, 'scanning');
      if not AgentHubDiscover(ARoots, Prefs, Discovery, ACancel, Bridge.Progress) then
      begin
        if Stopped(ACancel) then
          Cancelled
        else
          Status(AOnStatus, hpFailed, 'discovery');
        Exit;
      end;
    end;
    if (Discovery.Files.Count = 0) and not IsSearchCommand(Opt.Request) then
    begin
      if Opt.HistoryId <> '' then
        AgentRunHistorySetFiles(Opt.HistoryId, Discovery.Files, Discovery.Truncated);
      AReport.Limitations.Add('No files matched the current mask/depth limits.');
      AReport.ExecutiveSummary := 'No files found to diagnose.';
      AReport.InventorySection := Discovery.BriefText(20);
      AReport.Objective := Opt.Request;
      AReport.Markdown := HubBuildReportMarkdown(AReport);
      Status(AOnStatus, hpDone, 'empty');
      Result := True;
      Exit;
    end;
    AReport.InventorySection := Discovery.BriefText(100);
    if Opt.HistoryId <> '' then
    begin
      AgentRunHistorySetFiles(Opt.HistoryId, Discovery.Files, Discovery.Truncated);
      AgentRunHistoryAddEvent(Opt.HistoryId, Format('discovery files=%d bytes=%d truncated=%s',
        [Discovery.Files.Count, Discovery.TotalBytes, BoolToStr(Discovery.Truncated, True)]));
    end;
    if Discovery.Truncated then
      AReport.Limitations.Add(Format('File list truncated at MaxFiles=%d.', [Discovery.MaxFiles]));

    if IsSearchCommand(Opt.Request) then
    begin
      AReport.Objective := Opt.Request;
      AReport.ExecutiveSummary := HubRunSearchCommand(hrContent, Opt.Request,
        Discovery.Files, ACancel);
      AReport.DurationMs := GetTickCount - Tick;
      AReport.Markdown := HubBuildReportMarkdown(AReport);
      Result := not Stopped(ACancel) and
        not StartsText('error=', AReport.ExecutiveSummary);
      if Stopped(ACancel) then Status(AOnStatus, hpCancelled, 'cancelled')
      else if Result then Status(AOnStatus, hpDone, 'search_command')
      else Status(AOnStatus, hpFailed, 'search_command');
      Exit;
    end;

    if Resuming then
    begin
      RanText := CP.PendingText;
      for Role in CP.PendingRoles do
        AddId(RanIds, Role);
      for I := 0 to CP.FResults.Count - 1 do
        if CP.FResults[I].StatusOk then
          AddId(KeptIds, CP.FResults[I].Role);
      if Opt.HistoryId <> '' then
        AgentRunHistoryAddEvent(Opt.HistoryId,
          Format('resume run=[%s] kept=[%s]', [RanIds, KeptIds]));
    end
    else
    begin
      Status(AOnStatus, hpPlan, 'planning');
      if Stopped(ACancel) then
      begin
        Cancelled;
        Exit;
      end;
      if Trim(Opt.ForcedRoles) <> '' then
        BuildFallbackPlan(Opt.Request, Opt.ForcedRoles, Plan)
      else if not PlanWithLlm(Opt.Request, Discovery, ACancel, Plan) then
        BuildFallbackPlan(Opt.Request, '', Plan);
      { Stopped while planning: the rule-based plan is not what the user asked for. }
      if Stopped(ACancel) then
      begin
        Cancelled;
        Exit;
      end;
      CP.FPlanned := True;
    end;
    AReport.Objective := Plan.Objective;
    if Plan.FromFallback then
      AReport.Limitations.Add('Planner used rule-based fallback.');

    if Resuming then
      AReport.Limitations.Add(Format(TrText('Hub.Resume.Note'), [RanText]));

    if PlanHasRole(Plan, hrContent) and not CP.FLogScanned then
    begin
      SetScanState(SCAN_STATE_RUNNING);
      try
        Ok := AgentLogScan(Discovery.Files, ACancel, CP.FLogScan,
          ScanProgress('Hub.Log.Scanning'), AScanState);
      finally
        SetScanState(SCAN_STATE_IDLE);
      end;
      if not Ok then
      begin
        Cancelled;
        Exit;
      end;
      CP.FLogScanned := True;
      LogBrief := LogScanBrief(CP.FLogScan);
      if (LogBrief <> '') and (Opt.HistoryId <> '') then
        AgentRunHistoryAddEvent(Opt.HistoryId,
          Format('log scan files=%d not_read=%d errors=%d warnings=%d',
            [CP.FLogScan.Files.Count, CP.FLogScan.NotRead, CP.FLogScan.TotalErrors,
             CP.FLogScan.TotalWarnings]));
    end
    else if CP.FLogScanned then
      LogBrief := LogScanBrief(CP.FLogScan);

    if PlanHasRole(Plan, hrPrivacy) and not CP.FPrivScanned then
    begin
      SetScanState(SCAN_STATE_RUNNING);
      try
        Ok := AgentPrivacyScan(Discovery.Files, ACancel, CP.FPrivScan,
          ScanProgress('Hub.Priv.Scanning'), AScanState);
      finally
        SetScanState(SCAN_STATE_IDLE);
      end;
      if not Ok then
      begin
        Cancelled;
        Exit;
      end;
      CP.FPrivScanned := True;
      PrivBrief := PrivacyScanBrief(CP.FPrivScan);
      if (PrivBrief <> '') and (Opt.HistoryId <> '') then
        AgentRunHistoryAddEvent(Opt.HistoryId,
          Format('privacy scan files=%d not_read=%d email=%d cpf=%d cnpj=%d card=%d phone=%d',
            [CP.FPrivScan.Files.Count, CP.FPrivScan.NotRead, CP.FPrivScan.Totals[pkEmail],
             CP.FPrivScan.Totals[pkCpf], CP.FPrivScan.Totals[pkCnpj], CP.FPrivScan.Totals[pkCard],
             CP.FPrivScan.Totals[pkPhone]]));
    end
    else if CP.FPrivScanned then
      PrivBrief := PrivacyScanBrief(CP.FPrivScan);

    { What finished well stays; failed, interrupted and never started ones run. }
    for I := 0 to CP.FResults.Count - 1 do
      if CP.FResults[I].StatusOk then
        DoneMap.AddOrSetValue(CP.FResults[I].Role, CP.FResults[I]);
    for I := 0 to Plan.Tasks.Count - 1 do
      if not DoneMap.ContainsKey(Plan.Tasks[I].Role) then
        Pending.Add(Plan.Tasks[I]);

    Waves := 0;
    while Pending.Count > 0 do
    begin
      Inc(Waves);
      if Waves > 12 then Break;
      if Stopped(ACancel) then
      begin
        Cancelled;
        Exit;
      end;
      Ok := False;
      for I := Pending.Count - 1 downto 0 do
      begin
        Task := Pending[I];
        if not RoleReady(Task, DoneMap) then
          Continue;
        if DoneMap.ContainsKey(Task.Role) then
        begin
          Pending.Delete(I);
          Continue;
        end;
        CP.FStoppedRole := Ord(Task.Role);
        if Stopped(ACancel) then
        begin
          Cancelled;
          Exit;
        end;
        Status(AOnStatus, hpDelegate, HubRoleId(Task.Role));
        AR := THubAgentResult.Create(Task.Role);
        if not RunSpecialist(Task.Role, Opt.Request, Task.Focus, Discovery,
          Discovery.Files, Prefs, DepContextFor(Plan, Task, DoneMap), HostBrief(Task.Role), ACancel,
          MaxTurns, MaxTools, AOnStatus, AR, Opt.HistoryId) then
        begin
          AR.Free;
          if Stopped(ACancel) then
          begin
            Cancelled;
            Exit;
          end;
          { one re-delegate with feedback }
          Status(AOnStatus, hpEvaluate, 're-delegate ' + HubRoleId(Task.Role));
          AR := THubAgentResult.Create(Task.Role);
          RunSpecialist(Task.Role, Opt.Request,
            Task.Focus + ' Previous attempt lacked evidence or confidence. Be concrete.',
            Discovery, Discovery.Files, Prefs, DepContextFor(Plan, Task, DoneMap),
            HostBrief(Task.Role), ACancel, MaxTurns, MaxTools, AOnStatus, AR, Opt.HistoryId);
          if Stopped(ACancel) and not AR.StatusOk then
          begin
            AR.Free;
            Cancelled;
            Exit;
          end;
        end;
        Status(AOnStatus, hpEvaluate, HubRoleId(Task.Role));
        if not EvaluateResult(AR) then
        begin
          AR.StatusOk := False;
          if AR.StatusNote = '' then
            AR.StatusNote := 'evaluation failed';
        end;
        CP.Store(AR);
        DoneMap.AddOrSetValue(Task.Role, CP.ResultOf(Task.Role));
        Pending.Delete(I);
        Ok := True;
      end;
      if not Ok then
      begin
        { break dependency deadlock }
        if Pending.Count > 0 then
        begin
          Task := Pending[0];
          Task.DependsOn := '';
        end
        else
          Break;
      end;
    end;

    if Stopped(ACancel) then
    begin
      Cancelled;
      Exit;
    end;
    { The report gets masked copies; the checkpoint keeps the originals. }
    for I := 0 to CP.FResults.Count - 1 do
    begin
      AR := CP.FResults[I];
      if not AR.StatusOk then
        AReport.Limitations.Add(HubRoleId(AR.Role) + ': ' + AR.StatusNote);
      Results.Add(AR.Clone);
    end;
    Status(AOnStatus, hpAggregate, IntToStr(Results.Count));
    Aggregate(AReport, Results);
    MaskAiTexts(AReport, Results);
    AddPrivacyFindings(AReport, CP.FPrivScan);
    AddLogFindings(AReport, CP.FLogScan);
    for I := 0 to Results.Count - 1 do
      AReport.AgentResults.Add(Results[I]);
    Results.OwnsObjects := False;
    Results.Clear;

    Status(AOnStatus, hpSynthesize, 'summary');
    AReport.ExecutiveSummary := PrivacyMaskText(
      Synthesize(Opt.Request, Discovery, AReport, ACancel));
    if Stopped(ACancel) then
    begin
      Cancelled;
      Exit;
    end;
    CP.FFinished := True;
    AReport.DurationMs := CP.FElapsedMs + (GetTickCount - Tick);
    AReport.Markdown := HubBuildReportMarkdown(AReport);
    Status(AOnStatus, hpDone, IntToStr(AReport.Findings.Count));
    Result := True;
  finally
    CP.FElapsedMs := CP.FElapsedMs + (GetTickCount - Tick);
    Bridge.Free;
    Pending.Free;
    DoneMap.Free;
    Results.Free;
    OwnCP.Free;
  end;
end;

end.
