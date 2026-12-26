program HubContinueTest;

{ "Continue in AI agent": which request a finding gets, and the origin ids kept in the
  run history. Writes to AgentHistory beside this exe and removes it at the end. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, uAgentPrefs, uAgentHubModel, uAgentRunHistory;

var
  Checks, Fails: Integer;

procedure Check(const Name: string; Value: Boolean);
begin
  Inc(Checks);
  if not Value then
  begin
    Inc(Fails);
    Writeln('FAIL: ', Name);
  end;
end;

procedure Ask(ARole: THubRole; const ACategory, ATitle: string; AExpected: THubAskKind);
var
  F: THubFinding;
begin
  F := THubFinding.Create;
  try
    F.Role := ARole;
    F.Category := ACategory;
    F.Title := ATitle;
    Check('ask kind: ' + ATitle, HubFindingAskKind(F) = AExpected);
  finally
    F.Free;
  end;
end;

{ Text before the first [section]. }
function HeaderOf(const AText: string): string;
var
  P: Integer;
begin
  P := Pos(#10'[', AText);
  if P = 0 then P := Length(AText);
  Result := #10 + StringReplace(Copy(AText, 1, P), #13, '', [rfReplaceAll]);
end;

procedure HistoryChecks;
var
  Roots: TStringList;
  Id, Plain, Text, Header: string;
begin
  Roots := TStringList.Create;
  try
    Roots.Add('D|C:\logs');
    Id := AgentRunHistoryBegin(arhAgent, 'Finding PRIV-1: e-mails', Roots, DefaultAgentPrefs);
    Check('run id', Id <> '');
    AgentRunHistorySetOrigin(Id, 'hub-run-7', 'PRIV-1');
    AgentRunHistoryAddEvent(Id, 'event line');
    AgentRunHistoryAddProposal(Id, 'proposal line');
    AgentRunHistoryAddDecision(Id, 'accept', 'decision line');
    AgentRunHistorySetAnswer(Id, 'answer line', 'error line');
    AgentRunHistoryFinish(Id, arsDone);

    Text := AgentRunHistoryLoad(Id);
    Header := HeaderOf(Text);
    Check('origin_run in header', Pos(#10'origin_run=hub-run-7'#10, Header) > 0);
    Check('origin_finding in header', Pos(#10'origin_finding=PRIV-1'#10, Header) > 0);
    Check('error in header', Pos(#10'error=error line'#10, Header) > 0);
    Check('event kept', Pos('event line', Text) > 0);
    Check('proposal kept', Pos('proposal line', Text) > 0);
    Check('decision kept', Pos('decision line', Text) > 0);
    Check('answer kept', Pos('answer line', Text) > 0);
    Check('prompt restored', Trim(AgentRunHistoryPrompt(Id)) = 'Finding PRIV-1: e-mails');
    Roots.Clear;
    AgentRunHistoryRoots(Id, Roots);
    Check('roots restored', (Roots.Count = 1) and (Roots[0] = 'D|C:\logs'));

    Plain := AgentRunHistoryBegin(arhAgent, 'typed by hand', Roots, DefaultAgentPrefs);
    AgentRunHistorySetAnswer(Plain, 'answer line', '');
    AgentRunHistoryFinish(Plain, arsDone);
    Check('no origin on a plain run', Pos('origin_', AgentRunHistoryLoad(Plain)) = 0);
  finally
    Roots.Free;
  end;
end;

begin
  try
    Ask(hrPrivacy, 'privacy', 'E-mail addresses in log', hakEmails);
    Ask(hrPrivacy, 'pii', 'Emails de clientes expostos', hakEmails);
    Ask(hrPrivacy, 'pii', 'E-mail e CPF em texto claro', hakPrivacy);
    Ask(hrPrivacy, 'pii', 'Emails and phone numbers', hakPrivacy);
    Ask(hrPrivacy, 'pii', 'CPF em texto claro', hakPrivacy);
    Ask(hrContent, 'LGPD', 'E-mails no arquivo', hakEmails);
    Ask(hrContent, 'errors', 'Mail server timeout', hakFix);
    Ask(hrSql, '', 'Duplicated key', hakFix);
    Check('nil finding', HubFindingAskKind(nil) = hakFix);

    { Never touch a history that was already there. }
    if DirectoryExists(AgentRunHistoryDir) then
      Check('AgentHistory must not exist beside the test exe', False)
    else
    try
      HistoryChecks;
    finally
      AgentRunHistoryClear;
      RemoveDir(ExcludeTrailingPathDelimiter(AgentRunHistoryDir));
    end;
  except
    on E: Exception do
      Check(E.ClassName + ': ' + E.Message, False);
  end;
  Writeln(Format('HubContinueTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
