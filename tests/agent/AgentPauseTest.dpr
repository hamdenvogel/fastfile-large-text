program AgentPauseTest;

{ Time to accept the proposed edits of the AI agent: the clock alone, then the real agent tab with
  proposals from a typed UPDATE (no AI is called). A pause must keep the proposals and never write.
  Sample files go to %TEMP%; what the tab saves beside this exe is removed at the end.
  "AgentPauseTest shot <folder> <alGerman>..." saves pictures of the paused buttons instead. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.IOUtils, System.TypInfo, Winapi.Windows, Winapi.ActiveX, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics, Vcl.Imaging.pngimage,
  uAgentDecision, uAgentPatch, uAgentWorkspace, uAgentRunHistory, uUserPrefs, uI18n;

const
  CUSTOMERS = 'id;nome;cidade'#13#10'1;Ana;Recife'#13#10'2;Bruno;Natal'#13#10'3;Carla;Recife'#13#10;
  CHANGED = 'id;nome;cidade'#13#10'1;Ana;Olinda'#13#10'2;Bruno;Natal'#13#10'3;Carla;Olinda'#13#10;
  REQUEST = 'UPDATE clientes SET cidade = ''Olinda'' WHERE cidade = ''Recife''';
  SECONDS = 5;

type
  { Answers the modal windows opened by the tab. }
  TAnswerer = class
    Timer: TTimer;
    Answer: TModalResult;
    Asked: Integer;
    Text: string;
    ZoomSteps: Integer;
    ZoomTitle, ZoomPaused, ZoomResumed: string;
    WasPaused, WasRunning: Boolean;
    constructor Create;
    destructor Destroy; override;
    procedure Tick(Sender: TObject);
  end;

var
  Checks, Fails: Integer;
  Dir, Sample: string;
  Host: TForm;
  Tab: TfrmAgentWorkspace;
  Auto: TAnswerer;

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

{ --- clock and file versions ------------------------------------------------- }

procedure ClockChecks;
var
  C: TAgentDecisionClock;
  I: Integer;
begin
  C := TAgentDecisionClock.Create;
  try
    Check('idle before start', C.Tick(1000, False) = actIdle);
    Check('no pause while idle', not C.SetPaused(True, 1000) and not C.Paused);

    C.Start(20000, 1000);
    CheckInt('full time', C.SecondsLeft, 20);
    Check('counts', C.Tick(6000, False) = actCounting);
    CheckInt('15 s left', C.SecondsLeft, 15);

    Check('pause', C.SetPaused(True, 6000) and C.Paused);
    Check('pausing twice changes nothing', not C.SetPaused(True, 6000));
    for I := 1 to 1000 do
      if C.Tick(6000 + Cardinal(I) * 60000, False) <> actWaiting then
        Check('a paused clock only waits', False);
    CheckInt('time kept through a long pause', C.LeftMs, 15000);
    Check('resume', C.SetPaused(False, 70000000) and not C.Paused);
    Check('the pause is not charged', C.Tick(70001000, False) = actCounting);
    CheckInt('14 s left', C.LeftMs, 14000);

    Check('writing keeps the time', C.Tick(70005000, True) = actWaiting);
    C.Hold;
    C.Hold;
    C.Release;
    Check('nested confirmations keep the time', C.Tick(70050000, False) = actWaiting);
    C.Release;
    C.Release;
    CheckInt('still 14 s', C.LeftMs, 14000);

    C.SetPaused(True, 70050000);
    C.Hold;
    C.Release;
    Check('a closed confirmation does not end the pause', C.Tick(70090000, False) = actWaiting);
    C.Start(20000, 70090000);
    Check('the pause survives a restart', C.Paused);
    CheckInt('with the full time', C.SecondsLeft, 20);

    C.SetPaused(False, 70090000);
    Check('time is up', C.Tick(70110000, False) = actExpired);
    Check('told once', C.Tick(70130000, False) = actIdle);
    Check('expired, not running', C.Expired and not C.Running);
    Check('too late to pause', not C.SetPaused(True, 70130000));
    C.Start(20000, 70130000);
    Check('start clears expired', not C.Expired and not C.Paused);
    C.SetPaused(True, 70130000);
    C.Stop;
    Check('stop ends the pause', not C.Paused and not C.Running);

    { GetTickCount wraps to zero }
    C.Start(20000, High(Cardinal) - 999);
    Check('wrap', C.Tick(1000, False) = actCounting);
    CheckInt('2 s charged over the wrap', C.LeftMs, 18000);
  finally
    C.Free;
  end;
end;

procedure VersionChecks;
var
  V: TAgentFileVersions;
  P: string;
begin
  P := Dir + 'version.txt';
  TFile.WriteAllText(P, 'one');
  V := TAgentFileVersions.Create;
  try
    Check('unknown file', not V.Changed(P));
    V.Remember(P);
    Check('same version', not V.Changed(UpperCase(P)));
    TFile.AppendAllText(P, ' two');
    Check('outside change', V.Changed(P));
    V.Remember(P);
    Check('the first version counts', V.Changed(P));
    V.Clear;
    V.Remember(P);
    V.BeforeWrite(P);
    TFile.AppendAllText(P, ' three');
    V.AfterWrite(P);
    Check('own write', not V.Changed(P));
    TFile.AppendAllText(P, ' four');
    V.BeforeWrite(P);
    TFile.AppendAllText(P, ' five');
    V.AfterWrite(P);
    Check('own write does not hide an outside change', V.Changed(P));
    V.Clear;
    V.Remember(P);
    TFile.Delete(P);
    Check('deleted file', V.Changed(P));
  finally
    V.Free;
  end;
end;

{ --- the agent tab ----------------------------------------------------------- }

constructor TAnswerer.Create;
begin
  inherited Create;
  Answer := mrNo;
  Timer := TTimer.Create(nil);
  Timer.Interval := 60;
  Timer.OnTimer := Tick;
end;

destructor TAnswerer.Destroy;
begin
  Timer.Free;
  inherited;
end;

procedure TAnswerer.Tick(Sender: TObject);
var
  I, K: Integer;
  F: TForm;
begin
  for I := 0 to Screen.FormCount - 1 do
  begin
    F := Screen.Forms[I];
    if not (fsModal in F.FormState) or (F.ModalResult <> 0) then Continue;
    if F.FindComponent('lstZoom') <> nil then
    begin
      Inc(ZoomSteps);
      case ZoomSteps of
        1: begin
             ZoomTitle := F.Caption;
             ZoomPaused := Tab.FZoomPause.Caption;
             Tab.FZoomPause.Click;
           end;
        2: begin
             WasRunning := Tab.FClock.Running and not Tab.FClock.Paused;
             ZoomResumed := Tab.FZoomPause.Caption;
             Tab.FZoomPause.Click;
           end;
        3: begin
             WasPaused := Tab.FClock.Paused;
             F.ModalResult := mrCancel;
           end;
      end;
    end
    else if F.ClassName = 'TFfMsgForm' then
    begin
      Text := '';
      for K := 0 to F.ComponentCount - 1 do
        if F.Components[K] is TLabel then
          Text := Text + TLabel(F.Components[K]).Caption + #10;
      Inc(Asked);
      F.ModalResult := Answer;
    end;
    Exit;
  end;
end;

procedure Pump(AMs: Cardinal);
var
  T0: Cardinal;
begin
  T0 := GetTickCount;
  repeat
    Application.ProcessMessages;
    CheckSynchronize(10);
  until GetTickCount - T0 >= AMs;
end;

function FileText: string;
begin
  Result := TFile.ReadAllText(Sample);
end;

procedure OpenTab;
begin
  Host := TForm.CreateNew(nil);
  Host.Position := poDesigned;
  Host.SetBounds(-4000, 0, 1500, 900);
  Tab := TfrmAgentWorkspace.ExecuteEmbedded(Host, Host);
  Tab.Visible := True;
  Host.Show;
  Pump(100);
end;

procedure CloseTab;
begin
  Tab := nil;
  FreeAndNil(Host);
end;

{ Sends the request and waits for its two proposals. }
procedure Propose;
var
  Why: string;
  T0: Cardinal;
begin
  Check('request accepted', Tab.RunExternal(REQUEST, Sample, Why));
  T0 := GetTickCount;
  while (Tab.FBusy or (Tab.FEdits.Count = 0)) and (GetTickCount - T0 < 30000) do
    Pump(20);
  CheckInt('two proposals', Tab.FEdits.Count, 2);
  Check('counting', Tab.FClock.Running and not Tab.FClock.Paused);
end;

procedure WaitIdle;
var
  T0: Cardinal;
begin
  Pump(50);
  T0 := GetTickCount;
  while Tab.FBusy and (GetTickCount - T0 < 30000) do
    Pump(20);
end;

{ The dialog may break long lines: compare without spaces. }
function Warned: Boolean;

  function Plain(const S: string): string;
  begin
    Result := S.Replace(' ', '').Replace(#13, '').Replace(#10, '');
  end;

begin
  Result := Pos(Plain(Format(TrText('Agent.ChangedSince'), [ExtractFileName(Sample)])), Plain(Auto.Text)) > 0;
end;

procedure TabChecks;
var
  T0: Cardinal;
begin
  TFile.WriteAllText(Sample, CUSTOMERS);
  OpenTab;
  Check('no pause button without proposals', not Tab.btnPause.Visible);
  Propose;
  Check('pause button', Tab.btnPause.Visible and (Pos(TrText('Agent.PauseTime'), Tab.btnPause.Caption) > 0));
  Check('button inside the bar', Tab.btnPause.Left + Tab.btnPause.Width <= Tab.pbExpire.Left);

  Tab.btnPause.Click;
  Check('paused', Tab.FClock.Paused and (Pos(TrText('Agent.ResumeTime'), Tab.btnPause.Caption) > 0));
  Check('badge', Tab.FExpireText = Format(TrText('Agent.PausedLeft'), [Tab.FClock.SecondsLeft]));
  Pump((SECONDS + 2) * 1000);
  CheckInt('proposals kept past the time limit', Tab.FEdits.Count, 2);
  Check('nothing written while paused', FileText = CUSTOMERS);
  CheckInt('nothing asked while paused', Auto.Asked, 0);
  Check('history', Pos('time-paused', AgentRunHistoryLoad(Tab.FRunId)) > 0);

  { Enlarged preview: same pause, own button. }
  Tab.lstEdits.OnDblClick(Tab.lstEdits);
  Check('title tells the pause', Pos(Tab.FExpireText, Auto.ZoomTitle) > 0);
  Check('resume in the preview', Pos(TrText('Agent.ResumeTime'), Auto.ZoomPaused) > 0);
  Check('resumed there', Auto.WasRunning and (Pos(TrText('Agent.PauseTime'), Auto.ZoomResumed) > 0));
  Check('paused again there', Auto.WasPaused and Tab.FClock.Paused);
  Check('closed without deciding', (Tab.FEdits.Count = 2) and (FileText = CUSTOMERS));

  { Rejecting one keeps reading time for the other. }
  Auto.Answer := mrYes;
  Tab.btnReject.Click;
  CheckInt('one left', Tab.FEdits.Count, 1);
  Check('still paused', Tab.FClock.Paused);
  CheckInt('full time for the rest', Tab.FClock.SecondsLeft, SECONDS);

  { The file changes while the time is paused. }
  Check('no warning before', not Warned);
  TFile.AppendAllText(Sample, '4;Davi;Natal'#13#10);
  Auto.Answer := mrNo;
  Auto.Asked := 0;
  Tab.btnAccept.Click;
  CheckInt('confirmation asked', Auto.Asked, 1);
  Check('warned about the change', Warned);
  Check('answered No: nothing written', FileText = CUSTOMERS + '4;Davi;Natal'#13#10);
  CheckInt('proposal kept', Tab.FEdits.Count, 1);

  { Resume and let the time run out. }
  Tab.btnPause.Click;
  T0 := GetTickCount;
  while (Tab.FEdits.Count > 0) and (GetTickCount - T0 < (SECONDS + 5) * 1000) do
    Pump(50);
  CheckInt('discarded', Tab.FEdits.Count, 0);
  Check('not before the time', GetTickCount - T0 >= (SECONDS - 1) * 1000);
  Check('expired', Tab.FClock.Expired and not Tab.btnPause.Visible and Tab.pbExpire.Visible);
  Check('nothing written at the end', FileText = CUSTOMERS + '4;Davi;Natal'#13#10);

  { A new request starts without the pause of the previous one. }
  TFile.WriteAllText(Sample, CUSTOMERS);
  Propose;
  Tab.btnPause.Click;
  Propose;

  { Accept while paused, one at a time: the agent's own write is not an outside change. }
  Tab.btnPause.Click;
  Auto.Answer := mrYes;
  Auto.Text := '';
  Tab.lstEdits.ItemIndex := 0;
  Tab.btnAccept.Click;
  WaitIdle;
  CheckInt('one accepted', Tab.FEdits.Count, 1);
  Check('still paused after Accept', Tab.FClock.Paused);
  Tab.btnAccept.Click;
  WaitIdle;
  CheckInt('all accepted', Tab.FEdits.Count, 0);
  Check('no false warning', (Auto.Text <> '') and not Warned);
  Check('written after Accept', FileText = CHANGED);
  Check('pause ends with the proposals', not Tab.FClock.Paused and not Tab.btnPause.Visible);

  { Closing the tab while paused discards the proposals. }
  TFile.WriteAllText(Sample, CUSTOMERS);
  Propose;
  Tab.btnPause.Click;
  CloseTab;
  Pump(200);
  Check('closed while paused: nothing written', FileText = CUSTOMERS);
end;

procedure Shots(const AFolder: string);
var
  I: Integer;
  B: TBitmap;
  P: TPngImage;
begin
  ForceDirectories(AFolder);
  for I := 3 to ParamCount do
  begin
    SetCurrentLanguage(TAppLanguage(GetEnumValue(TypeInfo(TAppLanguage), ParamStr(I))));
    TFile.WriteAllText(Sample, CUSTOMERS);
    OpenTab;
    Tab.ApplyLanguage;
    Propose;
    Tab.btnPause.Click;
    Pump(300);
    B := TBitmap.Create;
    P := TPngImage.Create;
    try
      B.SetSize(Host.ClientWidth, Host.ClientHeight);
      Host.PaintTo(B.Canvas, 0, 0);
      P.Assign(B);
      P.SaveToFile(IncludeTrailingPathDelimiter(AFolder) + 'pause_' + ParamStr(I) + '.png');
    finally
      P.Free;
      B.Free;
    end;
    CloseTab;
  end;
end;

var
  V: TUserPrefValues;
  Exe: string;
  Before: TStringList;
  Name: string;
begin
  CoInitialize(nil);
  Application.Initialize;
  Dir := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) +
    'ff_pause_' + IntToStr(GetCurrentProcessId) + '\';
  Sample := Dir + 'clientes.csv';
  ForceDirectories(Dir);
  Exe := ExtractFilePath(ParamStr(0));
  Before := TStringList.Create;
  try
    for Name in TDirectory.GetFileSystemEntries(Exe) do
      Before.Add(Name);
    try
      V := GetUserPrefValues;
      V.AgentDecisionSeconds := SECONDS;
      { Nobody listens there: a call to the AI would fail instead of leaving this PC. }
      V.AiServerUrl := 'http://127.0.0.1:18441/x';
      V.AiServerModel := '';
      SetUserPrefValues(V);
      Auto := TAnswerer.Create;
      try
        if ParamStr(1) = 'shot' then
          Shots(ParamStr(2))
        else
        begin
          ClockChecks;
          VersionChecks;
          TabChecks;
        end;
      finally
        Auto.Free;
      end;
    except
      on E: Exception do
        Check(E.ClassName + ': ' + E.Message, False);
    end;
    FreeAndNil(Host);
    for Name in TDirectory.GetFileSystemEntries(Exe) do
      if Before.IndexOf(Name) < 0 then
      begin
        Writeln('removed: ', ExtractFileName(Name));
        if TDirectory.Exists(Name) then
          TDirectory.Delete(Name, True)
        else
          TFile.Delete(Name);
      end;
    TDirectory.Delete(ExcludeTrailingPathDelimiter(Dir), True);
  finally
    Before.Free;
    CoUninitialize;
  end;
  Writeln(Format('AgentPauseTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
