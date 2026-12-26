unit uAgentRunHistory;

{
  Append-only run journal for the AI agent and AI diagnosis tabs.
  One UTF-8 text file per run, plus an index, under AgentHistory beside the exe.
  File contents are never stored: tool output, answers and excerpts are clipped
  and emails, CPF, CNPJ, cards, phones and long digit runs are masked.
}

interface

uses
  Classes, SysUtils, uAgentPrefs;

type
  TAgentRunKind = (arhAgent, arhHub);
  TAgentRunStatus = (arsRunning, arsDone, arsStopped, arsFailed, arsCancelled);

  TAgentRunInfo = record
    Id: string;
    Kind: TAgentRunKind;
    Status: TAgentRunStatus;
    Started: TDateTime;
    DurationMs: Int64;
    FilesListed: Integer;
    PromptClip: string;
  end;

function AgentRunHistoryDir: string;
function AgentRunKindId(AKind: TAgentRunKind): string;
function AgentRunStatusId(AStatus: TAgentRunStatus): string;
function AgentRunMaskText(const S: string): string;
function AgentRunClip(const S: string; AMax: Integer): string;

{ Starts a run and returns its id. ARoots: 'F|path' or 'D|path'. }
function AgentRunHistoryBegin(AKind: TAgentRunKind; const APrompt: string;
  ARoots: TStrings; const APrefs: TAgentPrefs): string;
{ Agent run started from a diagnosis finding: keeps the diagnosis run id and the finding id. }
procedure AgentRunHistorySetOrigin(const AId, AOriginRun, AOriginFinding: string);
{ Diagnosis that continues an earlier one: keeps the id of the run it came from. }
procedure AgentRunHistorySetResumed(const AId, AFromRun: string);
procedure AgentRunHistorySetFiles(const AId: string; AFiles: TStrings; ACapped: Boolean);
procedure AgentRunHistoryAddEvent(const AId, ALine: string);
procedure AgentRunHistoryAddProposal(const AId, ACaption: string);
procedure AgentRunHistoryAddDecision(const AId, ADecision, ADetail: string);
procedure AgentRunHistorySetAnswer(const AId, AAnswer, AErr: string);
procedure AgentRunHistoryFinish(const AId: string; AStatus: TAgentRunStatus);

procedure AgentRunHistoryList(AOut: TStrings);
function AgentRunHistoryLoad(const AId: string): string;
function AgentRunHistoryPrompt(const AId: string): string;
procedure AgentRunHistoryRoots(const AId: string; AOut: TStrings);
function AgentRunHistoryKindOf(const AId: string; out AKind: TAgentRunKind): Boolean;
procedure AgentRunHistoryClear;
function AgentRunHistoryCount: Integer;

const
  AGENT_RUN_HISTORY_MAX = 80;
  AGENT_RUN_CLIP_PROMPT = 4000;
  AGENT_RUN_CLIP_ANSWER = 8000;
  AGENT_RUN_CLIP_TOOL = 400;
  AGENT_RUN_CLIP_EVENT = 500;

implementation

uses
  Windows, SyncObjs, uFastFilePaths, uAgentPrivacyScan;

var
  GLock: TCriticalSection;

function AgentRunHistoryDir: string;
begin
  Result := IncludeTrailingPathDelimiter(FastFileExeDirPath('AgentHistory'));
end;

function IndexPath: string;
begin
  Result := AgentRunHistoryDir + 'runs.idx';
end;

function DetailPath(const AId: string): string;
begin
  Result := AgentRunHistoryDir + 'run_' + AId + '.txt';
end;

function AgentRunKindId(AKind: TAgentRunKind): string;
begin
  if AKind = arhHub then
    Result := 'hub'
  else
    Result := 'agent';
end;

function AgentRunStatusId(AStatus: TAgentRunStatus): string;
begin
  case AStatus of
    arsRunning: Result := 'running';
    arsStopped: Result := 'stopped';
    arsFailed: Result := 'failed';
    arsCancelled: Result := 'cancelled';
  else
    Result := 'done';
  end;
end;

function KindFromId(const S: string): TAgentRunKind;
begin
  if SameText(S, 'hub') then
    Result := arhHub
  else
    Result := arhAgent;
end;

function StatusFromId(const S: string): TAgentRunStatus;
begin
  if SameText(S, 'running') then
    Result := arsRunning
  else if SameText(S, 'stopped') then
    Result := arsStopped
  else if SameText(S, 'failed') then
    Result := arsFailed
  else if SameText(S, 'cancelled') then
    Result := arsCancelled
  else
    Result := arsDone;
end;

function AgentRunClip(const S: string; AMax: Integer): string;
begin
  if Length(S) > AMax then
    Result := Copy(S, 1, AMax) + ' ...[truncated]'
  else
    Result := S;
end;

function MaskEmails(const S: string): string;
var
  I, At, Start, Stop: Integer;
begin
  Result := S;
  I := 1;
  while I <= Length(Result) do
  begin
    { Already masked by PrivacyMaskText: keep the same sample the report shows. }
    if (Result[I] = '@') and (I > 1) and (I < Length(Result)) and
      (Result[I - 1] = '*') and (Result[I + 1] = '*') then
    begin
      Inc(I);
      Continue;
    end;
    if Result[I] = '@' then
    begin
      At := I;
      Start := At;
      while (Start > 1) and (Result[Start - 1] > ' ') and (Result[Start - 1] <> '<') and
        (Result[Start - 1] <> '"') and (Result[Start - 1] <> '''') do
        Dec(Start);
      Stop := At;
      while (Stop < Length(Result)) and (Result[Stop + 1] > ' ') and (Result[Stop + 1] <> '>') and
        (Result[Stop + 1] <> '"') and (Result[Stop + 1] <> '''') do
        Inc(Stop);
      if (At > Start) and (Stop > At) then
      begin
        Result := Copy(Result, 1, Start - 1) + '***@***' + Copy(Result, Stop + 1, MaxInt);
        I := Start + 6;
        Continue;
      end;
    end;
    Inc(I);
  end;
end;

function MaskLongDigits(const S: string): string;
var
  I, Start, N: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if CharInSet(S[I], ['0'..'9']) then
    begin
      Start := I;
      while (I <= Length(S)) and CharInSet(S[I], ['0'..'9']) do
        Inc(I);
      N := I - Start;
      if N >= 8 then
        Result := Result + '****'
      else
        Result := Result + Copy(S, Start, N);
    end
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function AgentRunMaskText(const S: string): string;
begin
  Result := MaskLongDigits(MaskEmails(PrivacyMaskText(S)));
end;

function OneLine(const S: string): string;
begin
  Result := StringReplace(S, #13#10, ' ', [rfReplaceAll]);
  Result := StringReplace(Result, #10, ' ', [rfReplaceAll]);
  Result := StringReplace(Result, #13, ' ', [rfReplaceAll]);
  Result := StringReplace(Result, '|', '/', [rfReplaceAll]);
end;

procedure EnsureDir;
begin
  ForceDirectories(AgentRunHistoryDir);
end;

procedure LoadUtf8(const APath: string; AList: TStrings);
begin
  AList.Clear;
  if FileExists(APath) then
    AList.LoadFromFile(APath, TEncoding.UTF8);
end;

procedure SaveUtf8(const APath: string; AList: TStrings);
begin
  EnsureDir;
  AList.SaveToFile(APath, TEncoding.UTF8);
end;

function FieldOf(AList: TStrings; const AKey: string): string;
var
  I, P: Integer;
  Line: string;
begin
  Result := '';
  for I := 0 to AList.Count - 1 do
  begin
    Line := AList[I];
    P := Pos('=', Line);
    if (P > 0) and SameText(Copy(Line, 1, P - 1), AKey) then
    begin
      Result := Copy(Line, P + 1, MaxInt);
      Exit;
    end;
  end;
end;

{ Header fields only: a new field goes before the first [section]. Appended at the
  end it would land inside [answer], which ReplaceSection rewrites. }
procedure SetField(AList: TStrings; const AKey, AValue: string);
var
  I, P: Integer;
  Line: string;
begin
  I := 0;
  while (I < AList.Count) and ((AList[I] = '') or (AList[I][1] <> '[')) do
  begin
    Line := AList[I];
    P := Pos('=', Line);
    if (P > 0) and SameText(Copy(Line, 1, P - 1), AKey) then
    begin
      AList[I] := AKey + '=' + AValue;
      Exit;
    end;
    Inc(I);
  end;
  AList.Insert(I, AKey + '=' + AValue);
end;

function SectionStart(AList: TStrings; const AName: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to AList.Count - 1 do
    if SameText(AList[I], '[' + AName + ']') then
    begin
      Result := I;
      Exit;
    end;
end;

procedure AppendToSection(AList: TStrings; const AName, ALine: string);
var
  I, At: Integer;
begin
  At := SectionStart(AList, AName);
  if At < 0 then
  begin
    AList.Add('[' + AName + ']');
    AList.Add(ALine);
    Exit;
  end;
  I := At + 1;
  while (I < AList.Count) and ((AList[I] = '') or (AList[I][1] <> '[')) do
    Inc(I);
  AList.Insert(I, ALine);
end;

procedure ReplaceSection(AList: TStrings; const AName, ABody: string);
var
  I, At: Integer;
  Body: TStringList;
begin
  At := SectionStart(AList, AName);
  if At >= 0 then
  begin
    I := At + 1;
    while (I < AList.Count) and ((AList[I] = '') or (AList[I][1] <> '[')) do
      AList.Delete(I);
  end
  else
  begin
    AList.Add('[' + AName + ']');
    At := AList.Count - 1;
  end;
  Body := TStringList.Create;
  try
    Body.Text := ABody;
    for I := Body.Count - 1 downto 0 do
      AList.Insert(At + 1, Body[I]);
  finally
    Body.Free;
  end;
end;

function ParseStarted(const S: string): TDateTime; forward;
function StartedStamp(AStarted: TDateTime): string; forward;

function ParseIndexLine(const ALine: string; out AInfo: TAgentRunInfo): Boolean;
var
  P: TStringList;
begin
  Result := False;
  AInfo.Id := '';
  AInfo.Kind := arhAgent;
  AInfo.Status := arsDone;
  AInfo.Started := 0;
  AInfo.DurationMs := 0;
  AInfo.FilesListed := 0;
  AInfo.PromptClip := '';
  if Trim(ALine) = '' then Exit;
  P := TStringList.Create;
  try
    P.StrictDelimiter := True;
    P.Delimiter := '|';
    P.DelimitedText := ALine;
    if P.Count < 6 then Exit;
    AInfo.Id := P[0];
    AInfo.Kind := KindFromId(P[1]);
    AInfo.Status := StatusFromId(P[2]);
    AInfo.Started := ParseStarted(P[3]);
    AInfo.DurationMs := StrToInt64Def(P[4], 0);
    AInfo.FilesListed := StrToIntDef(P[5], 0);
    if P.Count > 6 then
      AInfo.PromptClip := P[6];
    Result := AInfo.Id <> '';
  finally
    P.Free;
  end;
end;

function StartedStamp(AStarted: TDateTime): string;
begin
  Result := FormatDateTime('yyyy-mm-dd hh:nn:ss', AStarted);
end;

function ParseStarted(const S: string): TDateTime;
var
  Y, M, D, H, N, Sec: Integer;
begin
  Result := 0;
  if Length(S) < 19 then Exit;
  Y := StrToIntDef(Copy(S, 1, 4), 0);
  M := StrToIntDef(Copy(S, 6, 2), 0);
  D := StrToIntDef(Copy(S, 9, 2), 0);
  H := StrToIntDef(Copy(S, 12, 2), 0);
  N := StrToIntDef(Copy(S, 15, 2), 0);
  Sec := StrToIntDef(Copy(S, 18, 2), 0);
  if (Y < 2000) or (M < 1) or (D < 1) then Exit;
  try
    Result := EncodeDate(Y, M, D) + EncodeTime(H, N, Sec, 0);
  except
    Result := 0;
  end;
end;

function FormatIndexLine(const AInfo: TAgentRunInfo): string;
begin
  Result := AInfo.Id + '|' + AgentRunKindId(AInfo.Kind) + '|' +
    AgentRunStatusId(AInfo.Status) + '|' + StartedStamp(AInfo.Started) + '|' +
    IntToStr(AInfo.DurationMs) + '|' + IntToStr(AInfo.FilesListed) + '|' +
    OneLine(AInfo.PromptClip);
end;

procedure RewriteIndexLine(const AInfo: TAgentRunInfo);
var
  SL: TStringList;
  I: Integer;
  Info: TAgentRunInfo;
  Found: Boolean;
begin
  SL := TStringList.Create;
  try
    LoadUtf8(IndexPath, SL);
    Found := False;
    for I := 0 to SL.Count - 1 do
      if ParseIndexLine(SL[I], Info) and SameText(Info.Id, AInfo.Id) then
      begin
        SL[I] := FormatIndexLine(AInfo);
        Found := True;
        Break;
      end;
    if not Found then
      SL.Insert(0, FormatIndexLine(AInfo));
    SaveUtf8(IndexPath, SL);
  finally
    SL.Free;
  end;
end;

procedure PruneOldRuns;
var
  SL: TStringList;
  I: Integer;
  Info: TAgentRunInfo;
begin
  SL := TStringList.Create;
  try
    LoadUtf8(IndexPath, SL);
    while SL.Count > AGENT_RUN_HISTORY_MAX do
    begin
      if ParseIndexLine(SL[SL.Count - 1], Info) then
        DeleteFile(PChar(DetailPath(Info.Id)));
      SL.Delete(SL.Count - 1);
    end;
    { Drop blank lines left by a previous crash. }
    for I := SL.Count - 1 downto 0 do
      if Trim(SL[I]) = '' then
        SL.Delete(I);
    SaveUtf8(IndexPath, SL);
  finally
    SL.Free;
  end;
end;

function LoadDetail(const AId: string; AList: TStrings): Boolean;
begin
  LoadUtf8(DetailPath(AId), AList);
  Result := AList.Count > 0;
end;

procedure SaveDetail(const AId: string; AList: TStrings);
begin
  SaveUtf8(DetailPath(AId), AList);
end;

function AgentRunHistoryBegin(AKind: TAgentRunKind; const APrompt: string;
  ARoots: TStrings; const APrefs: TAgentPrefs): string;
var
  SL: TStringList;
  I: Integer;
  Info: TAgentRunInfo;
  Tick: string;
begin
  Result := '';
  GLock.Enter;
  try
    EnsureDir;
    Tick := FormatDateTime('yyyymmddhhnnsszzz', Now);
    Result := Tick + '_' + AgentRunKindId(AKind);
    I := 1;
    while FileExists(DetailPath(Result)) do
    begin
      Result := Tick + '_' + AgentRunKindId(AKind) + '_' + IntToStr(I);
      Inc(I);
    end;
    SL := TStringList.Create;
    try
      SL.Add('id=' + Result);
      SL.Add('kind=' + AgentRunKindId(AKind));
      SL.Add('status=running');
      SL.Add('started=' + StartedStamp(Now));
      SL.Add('tick=' + IntToStr(GetTickCount));
      SL.Add('max_files=' + IntToStr(APrefs.MaxFiles));
      SL.Add('max_read_lines=' + IntToStr(APrefs.MaxReadLines));
      SL.Add('max_search_hits=' + IntToStr(APrefs.MaxSearchHits));
      SL.Add('mask=' + APrefs.Mask);
      SL.Add('files_listed=0');
      SL.Add('files_capped=0');
      SL.Add('[prompt]');
      SL.Add(AgentRunClip(Trim(APrompt), AGENT_RUN_CLIP_PROMPT));
      SL.Add('[roots]');
      if ARoots <> nil then
        for I := 0 to ARoots.Count - 1 do
          SL.Add(ARoots[I]);
      SL.Add('[files]');
      SL.Add('[events]');
      SL.Add('[proposals]');
      SL.Add('[decisions]');
      SL.Add('[answer]');
      SaveDetail(Result, SL);
    finally
      SL.Free;
    end;
    Info.Id := Result;
    Info.Kind := AKind;
    Info.Status := arsRunning;
    Info.Started := Now;
    Info.DurationMs := 0;
    Info.FilesListed := 0;
    Info.PromptClip := AgentRunClip(OneLine(Trim(APrompt)), 120);
    RewriteIndexLine(Info);
    PruneOldRuns;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistorySetOrigin(const AId, AOriginRun, AOriginFinding: string);
var
  SL: TStringList;
begin
  if (AId = '') or (Trim(AOriginFinding) = '') then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      if Trim(AOriginRun) <> '' then
        SetField(SL, 'origin_run', OneLine(AOriginRun));
      SetField(SL, 'origin_finding', OneLine(AOriginFinding));
      SaveDetail(AId, SL);
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistorySetResumed(const AId, AFromRun: string);
var
  SL: TStringList;
begin
  if (AId = '') or (Trim(AFromRun) = '') then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      SetField(SL, 'resumed_from', OneLine(AFromRun));
      SaveDetail(AId, SL);
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistorySetFiles(const AId: string; AFiles: TStrings; ACapped: Boolean);
var
  SL: TStringList;
  I, N: Integer;
  Info: TAgentRunInfo;
  Idx: TStringList;
begin
  if AId = '' then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    Idx := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      if AFiles <> nil then
        N := AFiles.Count
      else
        N := 0;
      SetField(SL, 'files_listed', IntToStr(N));
      if ACapped then
        SetField(SL, 'files_capped', '1')
      else
        SetField(SL, 'files_capped', '0');
      I := SectionStart(SL, 'files');
      if I >= 0 then
      begin
        Inc(I);
        while (I < SL.Count) and ((SL[I] = '') or (SL[I][1] <> '[')) do
          SL.Delete(I);
      end;
      if AFiles <> nil then
      begin
        N := AFiles.Count;
        if N > 80 then
          N := 80;
        for I := 0 to N - 1 do
          AppendToSection(SL, 'files', AFiles[I]);
        if AFiles.Count > 80 then
          AppendToSection(SL, 'files', '... ' + IntToStr(AFiles.Count - 80) + ' more');
      end;
      SaveDetail(AId, SL);
      LoadUtf8(IndexPath, Idx);
      for I := 0 to Idx.Count - 1 do
        if ParseIndexLine(Idx[I], Info) and SameText(Info.Id, AId) then
        begin
          if AFiles <> nil then
            Info.FilesListed := AFiles.Count
          else
            Info.FilesListed := 0;
          RewriteIndexLine(Info);
          Break;
        end;
    finally
      Idx.Free;
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistoryAddEvent(const AId, ALine: string);
var
  SL: TStringList;
begin
  if (AId = '') or (Trim(ALine) = '') then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      AppendToSection(SL, 'events', FormatDateTime('hh:nn:ss', Now) + '  ' +
        AgentRunClip(AgentRunMaskText(OneLine(ALine)), AGENT_RUN_CLIP_EVENT));
      SaveDetail(AId, SL);
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistoryAddProposal(const AId, ACaption: string);
var
  SL: TStringList;
begin
  if (AId = '') or (Trim(ACaption) = '') then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      AppendToSection(SL, 'proposals', AgentRunClip(AgentRunMaskText(OneLine(ACaption)), 300));
      SaveDetail(AId, SL);
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistoryAddDecision(const AId, ADecision, ADetail: string);
var
  SL: TStringList;
  Line: string;
begin
  if AId = '' then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      Line := FormatDateTime('hh:nn:ss', Now) + '  ' + ADecision;
      if Trim(ADetail) <> '' then
        Line := Line + '  ' + AgentRunClip(AgentRunMaskText(OneLine(ADetail)), 240);
      AppendToSection(SL, 'decisions', Line);
      SaveDetail(AId, SL);
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistorySetAnswer(const AId, AAnswer, AErr: string);
var
  SL: TStringList;
  Body: string;
begin
  if AId = '' then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      if Trim(AErr) <> '' then
        SetField(SL, 'error', OneLine(AErr));
      Body := AgentRunClip(AgentRunMaskText(AAnswer), AGENT_RUN_CLIP_ANSWER);
      ReplaceSection(SL, 'answer', Body);
      SaveDetail(AId, SL);
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistoryFinish(const AId: string; AStatus: TAgentRunStatus);
var
  SL, Idx: TStringList;
  I: Integer;
  Info: TAgentRunInfo;
  StartedTick: Cardinal;
  Dur: Int64;
begin
  if AId = '' then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    Idx := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      StartedTick := StrToIntDef(FieldOf(SL, 'tick'), GetTickCount);
      Dur := Int64(GetTickCount - StartedTick);
      SetField(SL, 'status', AgentRunStatusId(AStatus));
      SetField(SL, 'finished', FormatDateTime('yyyy-mm-dd hh:nn:ss', Now));
      SetField(SL, 'duration_ms', IntToStr(Dur));
      SaveDetail(AId, SL);
      LoadUtf8(IndexPath, Idx);
      for I := 0 to Idx.Count - 1 do
        if ParseIndexLine(Idx[I], Info) and SameText(Info.Id, AId) then
        begin
          Info.Status := AStatus;
          Info.DurationMs := Dur;
          Info.FilesListed := StrToIntDef(FieldOf(SL, 'files_listed'), Info.FilesListed);
          RewriteIndexLine(Info);
          Break;
        end;
    finally
      Idx.Free;
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistoryList(AOut: TStrings);
var
  SL: TStringList;
  I: Integer;
  Info: TAgentRunInfo;
begin
  if AOut = nil then Exit;
  AOut.Clear;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      LoadUtf8(IndexPath, SL);
      for I := 0 to SL.Count - 1 do
        if ParseIndexLine(SL[I], Info) then
          AOut.AddObject(FormatIndexLine(Info), TObject(I));
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

function AgentRunHistoryLoad(const AId: string): string;
var
  SL: TStringList;
begin
  Result := '';
  if AId = '' then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if LoadDetail(AId, SL) then
        Result := SL.Text;
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

function SectionBody(AList: TStrings; const AName: string): string;
var
  I, At: Integer;
  SL: TStringList;
begin
  Result := '';
  At := SectionStart(AList, AName);
  if At < 0 then Exit;
  SL := TStringList.Create;
  try
    I := At + 1;
    while (I < AList.Count) and ((AList[I] = '') or (AList[I][1] <> '[')) do
    begin
      SL.Add(AList[I]);
      Inc(I);
    end;
    Result := Trim(SL.Text);
  finally
    SL.Free;
  end;
end;

function AgentRunHistoryPrompt(const AId: string): string;
var
  SL: TStringList;
begin
  Result := '';
  if AId = '' then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if LoadDetail(AId, SL) then
        Result := SectionBody(SL, 'prompt');
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistoryRoots(const AId: string; AOut: TStrings);
var
  SL: TStringList;
  I, At: Integer;
begin
  if AOut = nil then Exit;
  AOut.Clear;
  if AId = '' then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      At := SectionStart(SL, 'roots');
      if At < 0 then Exit;
      I := At + 1;
      while (I < SL.Count) and ((SL[I] = '') or (SL[I][1] <> '[')) do
      begin
        if Trim(SL[I]) <> '' then
          AOut.Add(SL[I]);
        Inc(I);
      end;
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

function AgentRunHistoryKindOf(const AId: string; out AKind: TAgentRunKind): Boolean;
var
  SL: TStringList;
begin
  Result := False;
  AKind := arhAgent;
  if AId = '' then Exit;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      if not LoadDetail(AId, SL) then Exit;
      AKind := KindFromId(FieldOf(SL, 'kind'));
      Result := True;
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure AgentRunHistoryClear;
var
  SL: TStringList;
  I: Integer;
  Info: TAgentRunInfo;
begin
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      LoadUtf8(IndexPath, SL);
      for I := 0 to SL.Count - 1 do
        if ParseIndexLine(SL[I], Info) then
          DeleteFile(PChar(DetailPath(Info.Id)));
    finally
      SL.Free;
    end;
    DeleteFile(PChar(IndexPath));
  finally
    GLock.Leave;
  end;
end;

function AgentRunHistoryCount: Integer;
var
  SL: TStringList;
begin
  Result := 0;
  GLock.Enter;
  try
    SL := TStringList.Create;
    try
      LoadUtf8(IndexPath, SL);
      Result := SL.Count;
    finally
      SL.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock := TCriticalSection.Create;

finalization
  GLock.Free;

end.
