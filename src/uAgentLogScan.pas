unit uAgentLogScan;

{
  ERROR/WARN count of the log files in a diagnosis, made by the host and not by the AI.
  One pass per file on the parallel block reader (uBlockLineScan), with the same detector
  the file list uses to colour lines (uLogSeverity). Memory does not grow with the file:
  counters plus rings of LOG_PEAK_WINDOW entries. The AI receives only LogScanBrief
  (numbers and line ranges). There is no time limit: the user may stop the count and keep
  what was read, which is then reported as partial.
}

interface

uses
  Classes, SysUtils, Generics.Collections;

const
  { The peak is the LOG_PEAK_WINDOW consecutive lines with the most occurrences. }
  LOG_PEAK_WINDOW = 100;
  { Values of the scan state shared with the tab. The hub sets idle and running; the tab
    turns running into stop when the user wants the partial count. }
  SCAN_STATE_IDLE = 0;
  SCAN_STATE_RUNNING = 1;
  SCAN_STATE_STOP = 2;
  { Read File filter. No parentheses: the assistant's filter path strips "(...)" as a hint.
    Lower case: the filter's automatic case rule turns upper case into case-sensitive. }
  LOG_FILTER_ERROR = '\berror\b|\bfatal\b';
  LOG_FILTER_WARN = '\bwarn\b|\bwarning\b';

type
  TLogLevelStat = record
    Count: Int64;
    FirstLine: Int64;
    LastLine: Int64;
    PeakCount: Integer;
    PeakFrom: Int64;
    PeakTo: Int64;
    { First line of the peak, cut. Goes to the local report only, not to the AI. }
    PeakText: string;
    { That line in the file, for the saved totals: they keep no text. }
    PeakOfs: Int64;
    PeakLen: Integer;
  end;

  TLogFileStat = class
  public
    Path: string;
    Lines: Int64;
    Errors: TLogLevelStat;
    { Lines with WARN/WARNING and no ERROR/FATAL. }
    Warnings: TLogLevelStat;
    { Stopped by the user: the numbers cover the first Lines lines. }
    Partial: Boolean;
    { A line longer than FASTFILE_MAX_RAW_LINE_BYTES was cut. }
    LongLine: Boolean;
    function HasHits: Boolean;
    { The level the finding is about: errors when there is any, else warnings. }
    function MainLevel: TLogLevelStat;
    function SuggestedFilter: string;
  end;

  TLogScanResult = class
  public
    { Files read, most errors first, then most warnings. }
    Files: TObjectList<TLogFileStat>;
    { Log files that could not be opened or were left out when the user stopped. }
    NotRead: Integer;
    TotalErrors: Int64;
    TotalWarnings: Int64;
    constructor Create;
    destructor Destroy; override;
  end;

  { Runs on the thread that called the scan: once before each file, with 0, then each time
    the percentage of that file changes. }
  TAgentScanProgress = reference to procedure(const APath: string;
    AIndex, ATotal, APercent: Integer);

  { Cancel, stop and progress of one file, polled by the block reader. }
  TAgentScanProbe = class
  private
    FCancel, FState: PInteger;
    FPath: string;
    FIndex, FTotal, FPercent: Integer;
    FOnProgress: TAgentScanProgress;
    FStopped: Boolean;
  public
    constructor Create(ACancel, AState: PInteger; const APath: string; AIndex, ATotal: Integer;
      AOnProgress: TAgentScanProgress);
    procedure Tick(APercent: Integer; var ACancel: Boolean);
    { The reader was told to stop because the user wants the partial count. }
    property Stopped: Boolean read FStopped;
  end;

function ScanStopWanted(AState: PInteger): Boolean;

{ app.log, app.log.1, app.log.2026-12-24, catalina.out, syslog... Not app.log.gz. }
function IsLogFileName(const APath: string): Boolean;
function LogScanHasLogName(AFiles: TStrings): Boolean;

{ Reads the log files in AFiles: by name, plus .txt / no extension whose first lines look
  like a log. False only when cancelled. AState^ = SCAN_STATE_STOP: ends here and keeps
  what was read. }
function AgentLogScan(AFiles: TStrings; ACancel: PInteger; AResult: TLogScanResult;
  AOnProgress: TAgentScanProgress = nil; AState: PInteger = nil): Boolean;

{ UTF-16 or UTF-32. }
function IsWideEncoding(const AEnc: string): Boolean;
{ A zero byte in the first 4 KB of a file that is not UTF-16/32. }
function LooksBinary(const APath, AEnc: string): Boolean;

function LogLineRange(AFrom, ATo: Int64): string;
{ Numbers for the content specialist (English, not shown in the UI). }
function LogScanBrief(AResult: TLogScanResult; AMaxFiles: Integer = 30): string;

implementation

uses
  Windows, Math, Generics.Defaults, uFastFilePaths, uTextEncoding, uLogSeverity, uAgentTools,
  uBlockLineScan;

const
  { DetectLogSeverity looks at 4096 characters; 4 bytes each, plus one to tell the cut. }
  MAX_LINE_BYTES = 4097 * 4;
  { The detector looks at this many characters, and at the next one to tell a cut word. }
  SEVERITY_CHARS = 4096;
  EXCERPT_CHARS = 200;
  SAMPLE_LINES = 200;

type
  { The last LOG_PEAK_WINDOW lines of one level, for the whole file. }
  TPeakRing = record
    Nos: array[0..LOG_PEAK_WINDOW - 1] of Int64;
    Texts: array[0..LOG_PEAK_WINDOW - 1] of string;
    Ofs: array[0..LOG_PEAK_WINDOW - 1] of Int64;
    Lens: array[0..LOG_PEAK_WINDOW - 1] of Integer;
    Head, Count: Integer;
    procedure Add(ALineNo: Int64; const AText: string; const AOfs: Int64; ALen: Integer;
      var AStat: TLogLevelStat);
  end;

  { A line of the level inside one part: number from 1, place in the block, and the text,
    taken only for the few lines that may be needed after the block is gone. }
  TLogHit = record
    No: Int64;
    Ofs, Len: Integer;
    Text: string;
  end;

  { One level in one part. The window of a line numbered LOG_PEAK_WINDOW or more lies inside
    the part, so its peak is settled here. The lines before that (Early) depend on the
    previous part and are settled in MergePart. }
  TLogLevelPart = record
    Count, FirstNo, LastNo: Int64;
    Early: array of TLogHit;
    EarlyCount: Integer;
    Ring: array of TLogHit;
    RingHead, RingCount: Integer;
    PeakCount: Integer;
    PeakTo: Int64;
    Peak: TLogHit;
    procedure Add(ANo: Int64; AOfs, ALen: Integer);
  end;

  TLogPart = class(TBlockPart)
  public
    Errors, Warnings: TLogLevelPart;
    LoneZeros: Boolean;
  end;

  TLogBlockScanner = class(TBlockLineScanner)
  private
    FEnc: string;
    FWide: Boolean;
    { Bytes from one letter to the next. }
    FStep: Integer;
    { Bytes 1 to 127 are the same characters: a line made of them needs no decoding. }
    FAsciiSame: Boolean;
    FErrRing, FWarnRing: TPeakRing;
    { The last line had only zero bytes: what is left of a wide LE break at end of file. }
    FLoneZeros: Boolean;
    function Severity(P: PAnsiChar; ALen: Integer): TLogSeverity;
    procedure TakeTexts(P: PAnsiChar; var ALevel: TLogLevelPart);
    procedure MergeLevel(const APart: TLogLevelPart; const ABaseLine, ABaseOfs: Int64;
      var ARing: TPeakRing; var AStat: TLogLevelStat);
  protected
    function TotalCounters: TArray<Int64>; override;
    procedure SaveState(AOut: TStream); override;
    function NewPart: TBlockPart; override;
    procedure ScanLines(P: PAnsiChar; ALen: Integer; APart: TBlockPart); override;
    procedure MergePart(APart: TBlockPart; ABaseLine: Int64); override;
  public
    Errors, Warnings: TLogLevelStat;
    constructor Create(const AEnc: string);
    function TotalsKey: string; override;
    function LoadState(AIn, AFile: TStream; const ACounters: TArray<Int64>;
      const ALines, AStop: Int64): Boolean; override;
    property LoneZeros: Boolean read FLoneZeros;
  end;

  { The first lines of a .txt, to tell whether it is a log. }
  TSampleState = class
  public
    Enc: string;
    Wide: Boolean;
    Cancel: PInteger;
    Lines: Int64;
    Hits: Integer;
  end;

var
  { First letters of ERROR, FATAL and WARN. }
  GLevelStart: array[AnsiChar] of Boolean;

procedure InitLevelStart;
var
  C: AnsiChar;
begin
  for C := Low(AnsiChar) to High(AnsiChar) do
    GLevelStart[C] := C in ['e', 'E', 'f', 'F', 'w', 'W'];
end;

function Cancelled(AFlag: PInteger): Boolean;
begin
  Result := (AFlag <> nil) and (AFlag^ <> 0);
end;

function ScanStopWanted(AState: PInteger): Boolean;
begin
  Result := (AState <> nil) and (AState^ = SCAN_STATE_STOP);
end;

{ TAgentScanProbe }

constructor TAgentScanProbe.Create(ACancel, AState: PInteger; const APath: string;
  AIndex, ATotal: Integer; AOnProgress: TAgentScanProgress);
begin
  inherited Create;
  FCancel := ACancel;
  FState := AState;
  FPath := APath;
  FIndex := AIndex;
  FTotal := ATotal;
  FOnProgress := AOnProgress;
  if Assigned(FOnProgress) then
    FOnProgress(FPath, FIndex, FTotal, 0);
end;

procedure TAgentScanProbe.Tick(APercent: Integer; var ACancel: Boolean);
begin
  if Cancelled(FCancel) then
  begin
    ACancel := True;
    Exit;
  end;
  { At 100 the whole file was read: nothing is partial any more. }
  if (APercent < 100) and ScanStopWanted(FState) then
  begin
    FStopped := True;
    ACancel := True;
    Exit;
  end;
  if APercent = FPercent then Exit;
  FPercent := APercent;
  if Assigned(FOnProgress) then
    FOnProgress(FPath, FIndex, FTotal, APercent);
end;

{ TLogFileStat }

function TLogFileStat.HasHits: Boolean;
begin
  Result := (Errors.Count > 0) or (Warnings.Count > 0);
end;

function TLogFileStat.MainLevel: TLogLevelStat;
begin
  if Errors.Count > 0 then
    Result := Errors
  else
    Result := Warnings;
end;

function TLogFileStat.SuggestedFilter: string;
begin
  if Errors.Count > 0 then
    Result := LOG_FILTER_ERROR
  else if Warnings.Count > 0 then
    Result := LOG_FILTER_WARN
  else
    Result := '';
end;

{ TLogScanResult }

constructor TLogScanResult.Create;
begin
  inherited Create;
  Files := TObjectList<TLogFileStat>.Create(True);
end;

destructor TLogScanResult.Destroy;
begin
  Files.Free;
  inherited;
end;

{ TPeakRing }

procedure TPeakRing.Add(ALineNo: Int64; const AText: string; const AOfs: Int64; ALen: Integer;
  var AStat: TLogLevelStat);
var
  Slot: Integer;
begin
  Inc(AStat.Count);
  if AStat.FirstLine = 0 then
    AStat.FirstLine := ALineNo;
  AStat.LastLine := ALineNo;
  while (Count > 0) and (Nos[Head] <= ALineNo - LOG_PEAK_WINDOW) do
  begin
    Head := (Head + 1) mod LOG_PEAK_WINDOW;
    Dec(Count);
  end;
  Slot := (Head + Count) mod LOG_PEAK_WINDOW;
  Nos[Slot] := ALineNo;
  Texts[Slot] := AText;
  Ofs[Slot] := AOfs;
  Lens[Slot] := ALen;
  Inc(Count);
  if Count > AStat.PeakCount then
  begin
    AStat.PeakCount := Count;
    AStat.PeakFrom := Nos[Head];
    AStat.PeakTo := ALineNo;
    AStat.PeakText := Texts[Head];
    AStat.PeakOfs := Ofs[Head];
    AStat.PeakLen := Lens[Head];
  end;
end;

{ TLogLevelPart }

procedure TLogLevelPart.Add(ANo: Int64; AOfs, ALen: Integer);
var
  Hit: TLogHit;
begin
  Hit.No := ANo;
  Hit.Ofs := AOfs;
  Hit.Len := ALen;
  Inc(Count);
  if FirstNo = 0 then
    FirstNo := ANo;
  LastNo := ANo;
  if Ring = nil then
    SetLength(Ring, LOG_PEAK_WINDOW);
  while (RingCount > 0) and (Ring[RingHead].No <= ANo - LOG_PEAK_WINDOW) do
  begin
    RingHead := (RingHead + 1) mod LOG_PEAK_WINDOW;
    Dec(RingCount);
  end;
  Ring[(RingHead + RingCount) mod LOG_PEAK_WINDOW] := Hit;
  Inc(RingCount);
  if ANo < LOG_PEAK_WINDOW then
  begin
    if EarlyCount >= Length(Early) then
      SetLength(Early, EarlyCount * 2 + 4);
    Early[EarlyCount] := Hit;
    Inc(EarlyCount);
  end
  else if RingCount > PeakCount then
  begin
    PeakCount := RingCount;
    PeakTo := ANo;
    Peak := Ring[RingHead];
  end;
end;

function DecodeLine(ALine: PAnsiChar; ALen: Integer; const AEnc: string; AWide: Boolean): string;
var
  Raw: AnsiString;
begin
  { The cut keeps whole UTF-16/32 units; the loose bytes of the break go first. }
  if AWide and (ALen mod 4 <> 0) and IsUtf32LEEncoding(AEnc) then
  begin
    Inc(ALine, ALen mod 4);
    Dec(ALen, ALen mod 4);
  end;
  if ALen > MAX_LINE_BYTES then
  begin
    if AWide and Odd(ALen) and IsUtf16LEEncoding(AEnc) and (ALine^ = #0) then
      Inc(ALine);
    ALen := MAX_LINE_BYTES;
  end;
  SetString(Raw, ALine, ALen);
  if AWide then
    Raw := AlignWideLine(Raw, AEnc);
  Result := FileBytesToUnicodeText(Raw, AEnc);
end;

{ Cheap byte test before decoding: does "error", "fatal" or "warn" start here, in any case?
  AStep: 1, or 2 and 4 in UTF-16 and UTF-32, where the bytes between the letters are zero. }
function SeverityAt(P: PAnsiChar; AOfs, ALen, AStep: Integer): Boolean;

  function Has(const AWord: AnsiString): Boolean;
  var
    J, K, At: Integer;
  begin
    Result := False;
    if AOfs + (Length(AWord) - 1) * AStep >= ALen then Exit;
    At := AOfs;
    for J := 2 to Length(AWord) do
    begin
      for K := 1 to AStep - 1 do
        if P[At + K] <> #0 then Exit;
      Inc(At, AStep);
      if (Byte(P[At]) or $20) <> Byte(AWord[J]) then Exit;
    end;
    Result := True;
  end;

begin
  case P[AOfs] of
    'e', 'E': Result := Has('error');
    'f', 'F': Result := Has('fatal');
    'w', 'W': Result := Has('warn');
  else
    Result := False;
  end;
end;

{ DetectLogSeverity on the bytes. False when a byte outside 1..127 may change the answer.
  Decoding allocates memory for each line, and the threads wait for each other there. }
function AsciiSeverity(P: PAnsiChar; ALen: Integer; out ASeverity: TLogSeverity): Boolean;

  function Same(AStart: Integer; const AWord: AnsiString): Boolean;
  var
    J: Integer;
  begin
    for J := 1 to Length(AWord) do
      if (Byte(P[AStart + J - 1]) or $20) <> Byte(AWord[J]) then Exit(False);
    Result := True;
  end;

const
  WORD_CHARS = ['0'..'9', 'A'..'Z', 'a'..'z', '_'];
var
  I, Start, Limit: Integer;
begin
  Result := False;
  ASeverity := lsNone;
  Limit := ALen;
  if Limit > SEVERITY_CHARS + 1 then
    Limit := SEVERITY_CHARS + 1;
  for I := 0 to Limit - 1 do
    if (P[I] = #0) or (P[I] > #127) then Exit;
  Result := True;
  if Limit > SEVERITY_CHARS then
    Limit := SEVERITY_CHARS;
  I := 0;
  while I < Limit do
  begin
    if not (P[I] in WORD_CHARS) then
    begin
      Inc(I);
      Continue;
    end;
    Start := I;
    while (I < Limit) and (P[I] in WORD_CHARS) do
      Inc(I);
    if (I = Limit) and (Limit < ALen) and (P[Limit] in WORD_CHARS) then Exit;
    case I - Start of
      4: if Same(Start, 'warn') then ASeverity := lsWarning;
      5:
        if Same(Start, 'error') or Same(Start, 'fatal') then
        begin
          ASeverity := lsError;
          Exit;
        end;
      7: if Same(Start, 'warning') then ASeverity := lsWarning;
    end;
  end;
end;

{ TLogBlockScanner }

constructor TLogBlockScanner.Create(const AEnc: string);
var
  I: Integer;
  Raw: AnsiString;
  Txt: string;
begin
  inherited Create;
  FEnc := AEnc;
  FWide := IsWideEncoding(AEnc);
  FStep := 1;
  if IsUtf16LEEncoding(AEnc) or IsUtf16BEEncoding(AEnc) then
    FStep := 2
  else if FWide then
    FStep := 4;
  if not FWide then
  begin
    SetLength(Raw, 127);
    for I := 1 to 127 do
      Raw[I] := AnsiChar(I);
    Txt := FileBytesToUnicodeText(Raw, AEnc);
    FAsciiSame := Length(Txt) = 127;
    for I := 1 to Length(Txt) do
      FAsciiSame := FAsciiSame and (Ord(Txt[I]) = I);
  end;
end;

function TLogBlockScanner.Severity(P: PAnsiChar; ALen: Integer): TLogSeverity;
begin
  if not (FAsciiSame and AsciiSeverity(P, ALen, Result)) then
    Result := DetectLogSeverity(DecodeLine(P, ALen, FEnc, FWide));
end;

function TLogBlockScanner.NewPart: TBlockPart;
begin
  Result := TLogPart.Create;
end;

procedure TLogBlockScanner.TakeTexts(P: PAnsiChar; var ALevel: TLogLevelPart);

  procedure Take(var AHit: TLogHit);
  begin
    AHit.Text := Trim(Copy(DecodeLine(P + AHit.Ofs, AHit.Len, FEnc, FWide), 1, EXCERPT_CHARS));
  end;

var
  I: Integer;
begin
  for I := 0 to ALevel.EarlyCount - 1 do
    Take(ALevel.Early[I]);
  { With early lines only, MergePart builds the ring from them. }
  if ALevel.LastNo < LOG_PEAK_WINDOW then Exit;
  for I := 0 to ALevel.RingCount - 1 do
    Take(ALevel.Ring[(ALevel.RingHead + I) mod LOG_PEAK_WINDOW]);
  Take(ALevel.Peak);
end;

procedure TLogBlockScanner.ScanLines(P: PAnsiChar; ALen: Integer; APart: TBlockPart);
var
  Part: TLogPart;
  I, From, LineStart, LineEnd, N, CountedTo: Integer;
  No: Int64;
begin
  Part := TLogPart(APart);
  No := 1;
  CountedTo := 0;
  From := 0;
  I := 0;
  while True do
  begin
    { Most of the time is spent here: a table, and nothing else in the loop. }
    while (I < ALen) and not GLevelStart[P[I]] do
      Inc(I);
    if I >= ALen then Break;
    if not SeverityAt(P, I, ALen, FStep) then
    begin
      Inc(I);
      Continue;
    end;
    if Aborted then Exit;
    LineStart := I;
    while (LineStart > From) and (Byte(P[LineStart - 1]) <> Term) do
      Dec(LineStart);
    LineEnd := BlockFindByte(P, I, ALen, Term);
    if LineEnd < 0 then
      LineEnd := ALen;
    { Past this point the detector does not look; DecodeLine may drop up to 3 bytes first. }
    if I - LineStart < MAX_LINE_BYTES + 4 then
    begin
      N := LineEnd - LineStart;
      if P[LineEnd - 1] = #13 then
        Dec(N);
      Inc(No, BlockCountByte(P + CountedTo, LineStart - CountedTo, Term));
      CountedTo := LineStart;
      case Severity(P + LineStart, N) of
        lsError: Part.Errors.Add(No, LineStart, N);
        lsWarning: Part.Warnings.Add(No, LineStart, N);
      end;
    end;
    From := LineEnd + 1;
    I := From;
  end;
  TakeTexts(P, Part.Errors);
  TakeTexts(P, Part.Warnings);

  if FWide and (ALen > 0) then
  begin
    LineEnd := ALen;
    if Byte(P[LineEnd - 1]) = Term then
      Dec(LineEnd);
    LineStart := LineEnd;
    while (LineStart > 0) and (LineEnd - LineStart <= 3) and (Byte(P[LineStart - 1]) <> Term) do
      Dec(LineStart);
    N := LineEnd - LineStart;
    Part.LoneZeros := (N in [1..3]) and (P[LineStart] = #0) and (P[LineEnd - 1] = #0);
  end;
end;

procedure TLogBlockScanner.MergeLevel(const APart: TLogLevelPart; const ABaseLine, ABaseOfs: Int64;
  var ARing: TPeakRing; var AStat: TLogLevelStat);
var
  I: Integer;
begin
  if APart.Count = 0 then Exit;
  for I := 0 to APart.EarlyCount - 1 do
    ARing.Add(ABaseLine + APart.Early[I].No, APart.Early[I].Text, ABaseOfs + APart.Early[I].Ofs,
      APart.Early[I].Len, AStat);
  if APart.Count = APart.EarlyCount then Exit;
  Inc(AStat.Count, APart.Count - APart.EarlyCount);
  if AStat.FirstLine = 0 then
    AStat.FirstLine := ABaseLine + APart.FirstNo;
  AStat.LastLine := ABaseLine + APart.LastNo;
  if APart.PeakCount > AStat.PeakCount then
  begin
    AStat.PeakCount := APart.PeakCount;
    AStat.PeakFrom := ABaseLine + APart.Peak.No;
    AStat.PeakTo := ABaseLine + APart.PeakTo;
    AStat.PeakText := APart.Peak.Text;
    AStat.PeakOfs := ABaseOfs + APart.Peak.Ofs;
    AStat.PeakLen := APart.Peak.Len;
  end;
  { Nothing before this part is in the window of its last line. }
  ARing.Head := 0;
  ARing.Count := APart.RingCount;
  for I := 0 to APart.RingCount - 1 do
    with APart.Ring[(APart.RingHead + I) mod LOG_PEAK_WINDOW] do
    begin
      ARing.Nos[I] := ABaseLine + No;
      ARing.Texts[I] := Text;
      ARing.Ofs[I] := ABaseOfs + Ofs;
      ARing.Lens[I] := Len;
    end;
end;

procedure TLogBlockScanner.MergePart(APart: TBlockPart; ABaseLine: Int64);
begin
  MergeLevel(TLogPart(APart).Errors, ABaseLine, APart.BaseOfs, FErrRing, Errors);
  MergeLevel(TLogPart(APart).Warnings, ABaseLine, APart.BaseOfs, FWarnRing, Warnings);
  FLoneZeros := TLogPart(APart).LoneZeros;
end;

function TLogBlockScanner.TotalsKey: string;
begin
  Result := 'log1|' + IntToStr(LOG_PEAK_WINDOW) + '|' + FEnc;
end;

function TLogBlockScanner.TotalCounters: TArray<Int64>;
begin
  Result := [Errors.Count, Warnings.Count];
end;

procedure TLogBlockScanner.SaveState(AOut: TStream);

  procedure PutLevel(const AStat: TLogLevelStat; const ARing: TPeakRing);
  var
    I, Slot: Integer;
  begin
    TotalsPut(AOut, AStat.FirstLine);
    TotalsPut(AOut, AStat.LastLine);
    TotalsPut(AOut, AStat.PeakCount);
    TotalsPut(AOut, AStat.PeakFrom);
    TotalsPut(AOut, AStat.PeakTo);
    TotalsPut(AOut, AStat.PeakOfs);
    TotalsPut(AOut, AStat.PeakLen);
    { The last lines of the level: the peak may go on in what the file gets next. }
    TotalsPut(AOut, ARing.Count);
    for I := 0 to ARing.Count - 1 do
    begin
      Slot := (ARing.Head + I) mod LOG_PEAK_WINDOW;
      TotalsPut(AOut, ARing.Nos[Slot]);
      TotalsPut(AOut, ARing.Ofs[Slot]);
      TotalsPut(AOut, ARing.Lens[Slot]);
    end;
  end;

begin
  PutLevel(Errors, FErrRing);
  PutLevel(Warnings, FWarnRing);
  TotalsPut(AOut, Ord(FLoneZeros));
end;

function TLogBlockScanner.LoadState(AIn, AFile: TStream; const ACounters: TArray<Int64>;
  const ALines, AStop: Int64): Boolean;

  { False when the line is not of the level any more: the file is not the one counted. }
  function LineText(ALevel: TLogSeverity; const AOfs: Int64; ALen: Integer;
    out AText: string): Boolean;
  var
    Raw: RawByteString;
  begin
    { DecodeLine may skip up to 3 bytes before the cut. }
    Raw := TotalsFileBytes(AFile, AOfs, Min(ALen, MAX_LINE_BYTES + 8));
    Result := (ALen > 0) and (Severity(PAnsiChar(Raw), ALen) = ALevel);
    if Result then
      AText := Trim(Copy(DecodeLine(PAnsiChar(Raw), ALen, FEnc, FWide), 1, EXCERPT_CHARS));
  end;

  function GetLevel(ALevel: TLogSeverity; const ACount: Int64; out AStat: TLogLevelStat;
    var ARing: TPeakRing): Boolean;
  var
    I: Integer;
  begin
    Result := False;
    AStat := Default(TLogLevelStat);
    AStat.Count := ACount;
    AStat.FirstLine := TotalsGet(AIn, 0, ALines);
    AStat.LastLine := TotalsGet(AIn, AStat.FirstLine, ALines);
    AStat.PeakCount := TotalsGet(AIn, 0, LOG_PEAK_WINDOW);
    AStat.PeakFrom := TotalsGet(AIn, 0, ALines);
    AStat.PeakTo := TotalsGet(AIn, AStat.PeakFrom, ALines);
    AStat.PeakOfs := TotalsGet(AIn, 0, AStop);
    AStat.PeakLen := TotalsGet(AIn, 0, AStop - AStat.PeakOfs);
    ARing.Head := 0;
    ARing.Count := TotalsGet(AIn, 0, LOG_PEAK_WINDOW);
    if (ACount > 0) <> (AStat.PeakCount > 0) then Exit;
    if (ACount > 0) and not LineText(ALevel, AStat.PeakOfs, AStat.PeakLen, AStat.PeakText) then Exit;
    for I := 0 to ARing.Count - 1 do
    begin
      ARing.Nos[I] := TotalsGet(AIn, 1, ALines);
      ARing.Ofs[I] := TotalsGet(AIn, 0, AStop);
      ARing.Lens[I] := TotalsGet(AIn, 0, AStop - ARing.Ofs[I]);
      if not LineText(ALevel, ARing.Ofs[I], ARing.Lens[I], ARing.Texts[I]) then Exit;
    end;
    Result := True;
  end;

var
  Err, Warn: TLogLevelStat;
  ErrRing, WarnRing: TPeakRing;
  Zeros: Boolean;
begin
  Result := (Length(ACounters) = 2) and GetLevel(lsError, ACounters[0], Err, ErrRing) and
    GetLevel(lsWarning, ACounters[1], Warn, WarnRing);
  if not Result then Exit;
  Zeros := TotalsGet(AIn, 0, 1) = 1;
  Errors := Err;
  Warnings := Warn;
  FErrRing := ErrRing;
  FWarnRing := WarnRing;
  FLoneZeros := Zeros;
end;

procedure SampleVisit(ALine: PAnsiChar; ALen: Integer; ALineNo: Int64;
  var AStop: Boolean; AUser: Pointer);
var
  St: TSampleState;
  Txt: string;
begin
  St := TSampleState(AUser);
  if Cancelled(St.Cancel) then
  begin
    AStop := True;
    Exit;
  end;
  if (ALine <> nil) and (ALen > 0) then
  begin
    Txt := DecodeLine(ALine, ALen, St.Enc, St.Wide);
    if (DetectLogSeverity(Txt) <> lsNone) or (Pos('INFO', Txt) > 0) or
       (Pos('DEBUG', Txt) > 0) then
      Inc(St.Hits);
  end;
  St.Lines := ALineNo;
  AStop := ALineNo >= SAMPLE_LINES;
end;

function IsWideEncoding(const AEnc: string): Boolean;
begin
  Result := IsUtf16LEEncoding(AEnc) or IsUtf16BEEncoding(AEnc) or
    IsUtf32LEEncoding(AEnc) or IsUtf32BEEncoding(AEnc);
end;

function LooksBinary(const APath, AEnc: string): Boolean;
var
  F: TFileStream;
  Buf: array[0..4095] of Byte;
  N, I: Integer;
begin
  Result := False;
  if IsWideEncoding(AEnc) then Exit;
  F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    N := F.Read(Buf, SizeOf(Buf));
  finally
    F.Free;
  end;
  for I := 0 to N - 1 do
    if Buf[I] = 0 then Exit(True);
end;

function IsLogFileName(const APath: string): Boolean;

  function RotationPart(const S: string): Boolean;
  var
    I: Integer;
  begin
    if (S = '.old') or (S = '.bak') or (S = '.prev') then Exit(True);
    Result := Length(S) > 1;
    for I := 2 to Length(S) do
      if not CharInSet(S[I], ['0'..'9', '-', '_']) then Exit(False);
  end;

var
  Name, Ext: string;
begin
  Name := LowerCase(ExtractFileName(APath));
  Ext := ExtractFileExt(Name);
  while (Ext <> '') and RotationPart(Ext) do
  begin
    SetLength(Name, Length(Name) - Length(Ext));
    Ext := ExtractFileExt(Name);
  end;
  if Ext = '' then
    Result := (Name = 'syslog') or (Name = 'messages') or
      (Copy(Name, Length(Name) - 3, 4) = '_log') or (Copy(Name, Length(Name) - 3, 4) = '-log')
  else
    Result := (Ext = '.log') or (Ext = '.err') or (Ext = '.out') or (Ext = '.trace');
end;

function LogScanHasLogName(AFiles: TStrings): Boolean;
var
  I: Integer;
begin
  Result := False;
  if AFiles = nil then Exit;
  for I := 0 to AFiles.Count - 1 do
    if IsLogFileName(AFiles[I]) then Exit(True);
end;

function MayBeLogText(const APath: string): Boolean;
var
  Ext: string;
begin
  Ext := LowerCase(ExtractFileExt(APath));
  Result := (Ext = '') or (Ext = '.txt');
end;

{ At least 3 of the first lines, and 1 in 5, carry a log level. }
function SampleLooksLikeLog(const APath, AEnc: string; ACancel: PInteger): Boolean;
var
  St: TSampleState;
begin
  St := TSampleState.Create;
  try
    St.Enc := AEnc;
    St.Wide := IsWideEncoding(AEnc);
    St.Cancel := ACancel;
    Result := FastFileForEachRawLine(APath, SampleVisit, St) and
      (St.Hits >= 3) and (Int64(St.Hits) * 5 >= St.Lines);
  finally
    St.Free;
  end;
end;

function AgentLogScan(AFiles: TStrings; ACancel: PInteger; AResult: TLogScanResult;
  AOnProgress: TAgentScanProgress; AState: PInteger): Boolean;
var
  I: Integer;
  Path, Enc: string;
  IsLog, Ok: Boolean;
  Scan: TLogBlockScanner;
  Probe: TAgentScanProbe;
  Stat: TLogFileStat;
begin
  AResult.Files.Clear;
  AResult.NotRead := 0;
  AResult.TotalErrors := 0;
  AResult.TotalWarnings := 0;
  Result := not Cancelled(ACancel);
  if AFiles = nil then Exit;
  for I := 0 to AFiles.Count - 1 do
  begin
    if Cancelled(ACancel) then Exit(False);
    Path := AFiles[I];
    IsLog := IsLogFileName(Path);
    if not IsLog and not MayBeLogText(Path) then Continue;
    if ScanStopWanted(AState) then
    begin
      { A .txt left out is not known to be a log: only names count here. }
      if IsLog then
        Inc(AResult.NotRead);
      Continue;
    end;
    Stat := TLogFileStat.Create;
    Ok := False;
    try
      Stat.Path := Path;
      try
        if FileExists(Path) then
        begin
          Enc := DetectTextFileEncoding(Path);
          if LooksBinary(Path, Enc) then Continue;
          if not IsLog and not SampleLooksLikeLog(Path, Enc, ACancel) then Continue;
          IsLog := True;
          Probe := nil;
          Scan := TLogBlockScanner.Create(Enc);
          try
            Probe := TAgentScanProbe.Create(ACancel, AState, Path, I + 1, AFiles.Count, AOnProgress);
            Ok := FastFileRunBlockScan(Path, Scan, Probe.Tick);
            if not Ok and Probe.Stopped and not Scan.Failed and (Scan.Lines > 0) then
            begin
              Ok := True;
              Stat.Partial := True;
            end;
            Stat.LongLine := FastFileScanLineWasCut;
            Stat.Lines := Scan.Lines;
            Stat.Errors := Scan.Errors;
            Stat.Warnings := Scan.Warnings;
            if Scan.LoneZeros and not Stat.Partial and (Stat.Lines > 1) and
               (IsUtf16LEEncoding(Enc) or IsUtf32LEEncoding(Enc)) then
              Dec(Stat.Lines);
          finally
            Probe.Free;
            Scan.Free;
          end;
        end;
      except
        { Locked or unreadable file: reported in NotRead. }
        on E: Exception do Ok := False;
      end;
      if Cancelled(ACancel) then Exit(False);
      if not Ok then
      begin
        if IsLog then
          Inc(AResult.NotRead);
        Continue;
      end;
      Inc(AResult.TotalErrors, Stat.Errors.Count);
      Inc(AResult.TotalWarnings, Stat.Warnings.Count);
      AResult.Files.Add(Stat);
      Stat := nil;
    finally
      Stat.Free;
    end;
  end;
  AResult.Files.Sort(TComparer<TLogFileStat>.Construct(
    function(const A, B: TLogFileStat): Integer
    begin
      if A.Errors.Count <> B.Errors.Count then
        if A.Errors.Count > B.Errors.Count then Result := -1 else Result := 1
      else if A.Warnings.Count <> B.Warnings.Count then
        if A.Warnings.Count > B.Warnings.Count then Result := -1 else Result := 1
      else
        Result := CompareText(A.Path, B.Path);
    end));
end;

function LogLineRange(AFrom, ATo: Int64): string;
begin
  Result := IntToStr(AFrom);
  if ATo > AFrom then
    Result := Result + '-' + IntToStr(ATo);
end;

function LogScanBrief(AResult: TLogScanResult; AMaxFiles: Integer): string;

  function LevelText(const AName: string; const S: TLogLevelStat): string;
  begin
    Result := Format(' %s=%d', [AName, S.Count]);
    if S.Count > 0 then
      Result := Result + Format(' (first line %d, last line %d, peak %d in lines %s)',
        [S.FirstLine, S.LastLine, S.PeakCount, LogLineRange(S.PeakFrom, S.PeakTo)]);
  end;

var
  SL: TStringList;
  I, Shown: Integer;
  F: TLogFileStat;
  S: string;
begin
  Result := '';
  if (AResult = nil) or ((AResult.Files.Count = 0) and (AResult.NotRead = 0)) then Exit;
  SL := TStringList.Create;
  try
    SL.Add(Format('log files read=%d not_read=%d errors=%d warnings=%d (whole words ERROR/FATAL ' +
      'and WARN/WARNING, any case; a line with both is an error)',
      [AResult.Files.Count, AResult.NotRead, AResult.TotalErrors, AResult.TotalWarnings]));
    Shown := 0;
    for I := 0 to AResult.Files.Count - 1 do
    begin
      F := AResult.Files[I];
      if not F.HasHits then Continue;
      if Shown >= AMaxFiles then
      begin
        SL.Add('... more files with fewer occurrences');
        Break;
      end;
      Inc(Shown);
      S := F.Path + ': lines=' + IntToStr(F.Lines);
      if F.Partial then
        S := S + ' (partial, stopped by the user)';
      if F.LongLine then
        S := S + ' (a line longer than ' + IntToStr(FASTFILE_MAX_RAW_LINE_BYTES) +
          ' bytes was cut)';
      SL.Add(S + LevelText('errors', F.Errors) + LevelText('warnings', F.Warnings));
    end;
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

initialization
  InitLevelStart;

end.
