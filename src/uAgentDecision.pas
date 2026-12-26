unit uAgentDecision;

{ Time to accept or reject the proposed edits of the AI agent, without any UI.
  The clock only counts and reports that the time is up. It never accepts, rejects or writes:
  while paused it reports nothing at all, and the proposals wait for the user. }

interface

uses
  Windows, Classes;

type
  TAgentClockTick = (actIdle, actWaiting, actCounting, actExpired);

  TAgentDecisionClock = class
  private
    FRunning: Boolean;
    FPaused: Boolean;
    FExpired: Boolean;
    FLeftMs: Integer;
    FTotalMs: Integer;
    FTick: Cardinal;
    FHold: Integer;
  public
    { Full time again. A pause stays on: the user is still reading the remaining proposals. }
    procedure Start(ATotalMs: Integer; ANow: Cardinal);
    { No proposals waiting any more; also ends the pause and forgets "time is up". }
    procedure Stop;
    { A confirmation is open (calls can nest): the time left is kept. }
    procedure Hold;
    procedure Release;
    { Pause / resume by the user. Ignored while nothing is waiting for a decision. }
    function SetPaused(APaused: Boolean; ANow: Cardinal): Boolean;
    { ABusy: edits are being written. actExpired is returned once. }
    function Tick(ANow: Cardinal; ABusy: Boolean): TAgentClockTick;
    { Seconds left, rounded up. }
    function SecondsLeft: Integer;
    { Part of the time still left, 0..1. }
    function Fraction: Double;
    property Running: Boolean read FRunning;
    property Paused: Boolean read FPaused;
    property Expired: Boolean read FExpired;
    property LeftMs: Integer read FLeftMs;
  end;

  { File versions seen when the proposals arrived. A line proposal points at line numbers, so a
    file changed by something else since then may have other text there. }
  TAgentFileVersions = class
  private
    FItems: TStringList;
    function Find(const APath: string): Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    { Keeps the first version seen for each path. }
    procedure Remember(const APath: string);
    function Changed(const APath: string): Boolean;
    { Around a write made by the agent itself, which must not count as an outside change.
      A change that was already there before the write is still reported afterwards. }
    procedure BeforeWrite(const APath: string);
    procedure AfterWrite(const APath: string);
  end;

{ Size and last write time; '' when the file cannot be read. }
function AgentFileVersion(const APath: string): string;

implementation

uses
  SysUtils;

{ TAgentDecisionClock }

procedure TAgentDecisionClock.Start(ATotalMs: Integer; ANow: Cardinal);
begin
  if ATotalMs < 1 then
    ATotalMs := 1;
  FExpired := False;
  FTotalMs := ATotalMs;
  FLeftMs := ATotalMs;
  FTick := ANow;
  FRunning := True;
end;

procedure TAgentDecisionClock.Stop;
begin
  FRunning := False;
  FPaused := False;
  FExpired := False;
  FLeftMs := 0;
end;

procedure TAgentDecisionClock.Hold;
begin
  Inc(FHold);
end;

procedure TAgentDecisionClock.Release;
begin
  if FHold > 0 then
    Dec(FHold);
end;

function TAgentDecisionClock.SetPaused(APaused: Boolean; ANow: Cardinal): Boolean;
begin
  Result := FRunning and (FPaused <> APaused);
  if not Result then Exit;
  FPaused := APaused;
  { The paused time must not be charged on the next tick. }
  FTick := ANow;
end;

function TAgentDecisionClock.Tick(ANow: Cardinal; ABusy: Boolean): TAgentClockTick;
var
  Delta: Int64;
begin
  if not FRunning then Exit(actIdle);
  Delta := Int64(ANow) - Int64(FTick);
  { GetTickCount wraps to zero every 49.7 days. }
  if Delta < 0 then
    Inc(Delta, Int64(1) shl 32);
  FTick := ANow;
  if FPaused or ABusy or (FHold > 0) then Exit(actWaiting);
  if Delta >= FLeftMs then
  begin
    FLeftMs := 0;
    FRunning := False;
    FExpired := True;
    Exit(actExpired);
  end;
  Dec(FLeftMs, Integer(Delta));
  Result := actCounting;
end;

function TAgentDecisionClock.SecondsLeft: Integer;
begin
  Result := (FLeftMs + 999) div 1000;
end;

function TAgentDecisionClock.Fraction: Double;
begin
  if FTotalMs <= 0 then Exit(0);
  Result := FLeftMs / FTotalMs;
end;

{ TAgentFileVersions }

const
  FV_CHANGED = 1;

function AgentFileVersion(const APath: string): string;
var
  D: TWin32FileAttributeData;
begin
  Result := '';
  if (APath <> '') and GetFileAttributesEx(PChar(APath), GetFileExInfoStandard, @D) then
    Result := Format('%.8x%.8x-%.8x%.8x', [D.nFileSizeHigh, D.nFileSizeLow,
      D.ftLastWriteTime.dwHighDateTime, D.ftLastWriteTime.dwLowDateTime]);
end;

constructor TAgentFileVersions.Create;
begin
  inherited Create;
  FItems := TStringList.Create;
end;

destructor TAgentFileVersions.Destroy;
begin
  FItems.Free;
  inherited;
end;

{ Items are 'path|version'; '|' cannot be part of a Windows path. }
function TAgentFileVersions.Find(const APath: string): Integer;
var
  I: Integer;
begin
  for I := 0 to FItems.Count - 1 do
    if SameText(Copy(FItems[I], 1, LastDelimiter('|', FItems[I]) - 1), APath) then
      Exit(I);
  Result := -1;
end;

procedure TAgentFileVersions.Clear;
begin
  FItems.Clear;
end;

procedure TAgentFileVersions.Remember(const APath: string);
begin
  if (APath <> '') and (Find(APath) < 0) then
    FItems.Add(APath + '|' + AgentFileVersion(APath));
end;

function TAgentFileVersions.Changed(const APath: string): Boolean;
var
  I: Integer;
begin
  I := Find(APath);
  Result := (I >= 0) and ((NativeInt(FItems.Objects[I]) = FV_CHANGED) or
    not SameText(FItems[I], FItems[I].Substring(0, LastDelimiter('|', FItems[I])) + AgentFileVersion(APath)));
end;

procedure TAgentFileVersions.BeforeWrite(const APath: string);
var
  I: Integer;
begin
  I := Find(APath);
  if (I >= 0) and Changed(APath) then
    FItems.Objects[I] := TObject(FV_CHANGED);
end;

procedure TAgentFileVersions.AfterWrite(const APath: string);
var
  I: Integer;
begin
  I := Find(APath);
  if I >= 0 then
    FItems[I] := APath + '|' + AgentFileVersion(APath);
end;

end.
