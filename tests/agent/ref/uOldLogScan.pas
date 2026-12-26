unit uOldLogScan;

{
  REFERENCE COPY of the scan before G6, for BlockScanTest only. Do not change.

  ERROR/WARN count of the log files in a diagnosis, made by the host and not by the AI.
  One streaming pass per file with the same detector the file list uses to colour lines
  (uLogSeverity). Memory does not grow with the file: counters plus a ring of
  LOG_PEAK_WINDOW entries. The AI receives only LogScanBrief (numbers and line ranges).
}

interface

uses
  Classes, SysUtils, Generics.Collections;

const
  { The peak is the LOG_PEAK_WINDOW consecutive lines with the most occurrences. }
  LOG_PEAK_WINDOW = 100;
  { Whole scan, all files. What was not read is reported, never estimated. }
  LOG_SCAN_MAX_MS = 120000;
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
  end;

  TLogFileStat = class
  public
    Path: string;
    Lines: Int64;
    Errors: TLogLevelStat;
    { Lines with WARN/WARNING and no ERROR/FATAL. }
    Warnings: TLogLevelStat;
    { Stopped at the time limit: the numbers cover the first Lines lines. }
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
    { Log files that could not be opened or were left out by the time limit. }
    NotRead: Integer;
    TotalErrors: Int64;
    TotalWarnings: Int64;
    constructor Create;
    destructor Destroy; override;
  end;

  TLogScanProgress = reference to procedure(const APath: string; AIndex, ATotal: Integer);

{ app.log, app.log.1, app.log.2026-12-24, catalina.out, syslog... Not app.log.gz. }
function IsLogFileName(const APath: string): Boolean;
function LogScanHasLogName(AFiles: TStrings): Boolean;

{ Reads the log files in AFiles: by name, plus .txt / no extension whose first lines look
  like a log. False only when cancelled. AMaxMs = 0: no time limit. }
function AgentLogScan(AFiles: TStrings; ACancel: PInteger; AResult: TLogScanResult;
  AOnProgress: TLogScanProgress = nil; AMaxMs: Cardinal = LOG_SCAN_MAX_MS): Boolean;

{ UTF-16 or UTF-32. }
function IsWideEncoding(const AEnc: string): Boolean;
{ A zero byte in the first 4 KB of a file that is not UTF-16/32. }
function LooksBinary(const APath, AEnc: string): Boolean;

function LogLineRange(AFrom, ATo: Int64): string;
{ Numbers for the content specialist (English, not shown in the UI). }
function LogScanBrief(AResult: TLogScanResult; AMaxFiles: Integer = 30): string;

implementation

uses
  Windows, Generics.Defaults, uFastFilePaths, uTextEncoding, uLogSeverity, uAgentTools;

const
  { DetectLogSeverity looks at 4096 characters; 4 bytes each, plus one to tell the cut. }
  MAX_LINE_BYTES = 4097 * 4;
  EXCERPT_CHARS = 200;
  SAMPLE_LINES = 200;

type
  TPeakRing = record
    Nos: array[0..LOG_PEAK_WINDOW - 1] of Int64;
    Texts: array[0..LOG_PEAK_WINDOW - 1] of string;
    Head, Count: Integer;
    procedure Add(ALineNo: Int64; const AText: string; var AStat: TLogLevelStat);
  end;

  TScanState = class
  public
    Enc: string;
    Wide: Boolean;
    Cancel: PInteger;
    Tick0, MaxMs: Cardinal;
    Stat: TLogFileStat;
    ErrRing, WarnRing: TPeakRing;
    { Sample mode }
    Sampling: Boolean;
    SampleHits: Integer;
    { The last piece had only zero bytes: what is left of a wide LE break at end of file. }
    LoneZeros: Boolean;
    function TimeUp: Boolean;
    function Decode(ALine: PAnsiChar; ALen: Integer): string;
  end;

function Cancelled(AFlag: PInteger): Boolean;
begin
  Result := (AFlag <> nil) and (AFlag^ <> 0);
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

procedure TPeakRing.Add(ALineNo: Int64; const AText: string; var AStat: TLogLevelStat);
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
  Inc(Count);
  if Count > AStat.PeakCount then
  begin
    AStat.PeakCount := Count;
    AStat.PeakFrom := Nos[Head];
    AStat.PeakTo := ALineNo;
    AStat.PeakText := Texts[Head];
  end;
end;

{ TScanState }

function TScanState.TimeUp: Boolean;
begin
  Result := (MaxMs > 0) and (GetTickCount - Tick0 >= MaxMs);
end;

function TScanState.Decode(ALine: PAnsiChar; ALen: Integer): string;
var
  Raw: AnsiString;
begin
  { The cut keeps whole UTF-16/32 units; the loose bytes of the break go first. }
  if Wide and (ALen mod 4 <> 0) and IsUtf32LEEncoding(Enc) then
  begin
    Inc(ALine, ALen mod 4);
    Dec(ALen, ALen mod 4);
  end;
  if ALen > MAX_LINE_BYTES then
  begin
    if Wide and Odd(ALen) and IsUtf16LEEncoding(Enc) and (ALine^ = #0) then
      Inc(ALine);
    ALen := MAX_LINE_BYTES;
  end;
  SetString(Raw, ALine, ALen);
  if Wide then
    Raw := AlignWideLine(Raw, Enc);
  Result := FileBytesToUnicodeText(Raw, Enc);
end;

{ Cheap byte test before decoding: is there "error", "fatal" or "warn" in any case?
  Only for encodings where ASCII letters are single bytes. }
function MayHaveSeverity(P: PAnsiChar; ALen: Integer): Boolean;

  function At(AOfs: Integer; const AWord: AnsiString): Boolean;
  var
    J: Integer;
  begin
    Result := False;
    if AOfs + Length(AWord) > ALen then Exit;
    for J := 1 to Length(AWord) do
      if (Byte(P[AOfs + J - 1]) or $20) <> Byte(AWord[J]) then Exit;
    Result := True;
  end;

var
  I: Integer;
begin
  if ALen > MAX_LINE_BYTES then
    ALen := MAX_LINE_BYTES;
  for I := 0 to ALen - 4 do
    case Byte(P[I]) or $20 of
      Ord('e'): if At(I, 'error') then Exit(True);
      Ord('f'): if At(I, 'fatal') then Exit(True);
      Ord('w'): if At(I, 'warn') then Exit(True);
    end;
  Result := False;
end;

procedure ScanVisit(ALine: PAnsiChar; ALen: Integer; ALineNo: Int64;
  var AStop: Boolean; AUser: Pointer);
var
  St: TScanState;
  Txt: string;
  Sev: TLogSeverity;
begin
  St := TScanState(AUser);
  if Cancelled(St.Cancel) then
  begin
    AStop := True;
    Exit;
  end;
  if St.Sampling then
  begin
    if (ALine <> nil) and (ALen > 0) then
    begin
      Txt := St.Decode(ALine, ALen);
      if (DetectLogSeverity(Txt) <> lsNone) or (Pos('INFO', Txt) > 0) or
         (Pos('DEBUG', Txt) > 0) then
        Inc(St.SampleHits);
    end;
    St.Stat.Lines := ALineNo;
    AStop := ALineNo >= SAMPLE_LINES;
    Exit;
  end;
  if ((ALineNo and $3FF) = 0) and St.TimeUp then
  begin
    St.Stat.Partial := True;
    AStop := True;
    Exit;
  end;
  St.Stat.Lines := ALineNo;
  St.LoneZeros := False;
  if (ALine = nil) or (ALen <= 0) then Exit;
  if St.Wide and (ALen <= 3) then
    St.LoneZeros := (ALine[0] = #0) and (ALine[ALen - 1] = #0);
  if not St.Wide and not MayHaveSeverity(ALine, ALen) then Exit;
  Txt := St.Decode(ALine, ALen);
  Sev := DetectLogSeverity(Txt);
  if Sev = lsNone then Exit;
  Txt := Trim(Copy(Txt, 1, EXCERPT_CHARS));
  if Sev = lsError then
    St.ErrRing.Add(ALineNo, Txt, St.Stat.Errors)
  else
    St.WarnRing.Add(ALineNo, Txt, St.Stat.Warnings);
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
  St: TScanState;
begin
  St := TScanState.Create;
  try
    St.Stat := TLogFileStat.Create;
    try
      St.Enc := AEnc;
      St.Wide := IsWideEncoding(AEnc);
      St.Cancel := ACancel;
      St.Sampling := True;
      Result := FastFileForEachRawLine(APath, ScanVisit, St) and
        (St.SampleHits >= 3) and (Int64(St.SampleHits) * 5 >= St.Stat.Lines);
    finally
      St.Stat.Free;
    end;
  finally
    St.Free;
  end;
end;

function AgentLogScan(AFiles: TStrings; ACancel: PInteger; AResult: TLogScanResult;
  AOnProgress: TLogScanProgress; AMaxMs: Cardinal): Boolean;
var
  I: Integer;
  Tick0: Cardinal;
  Path, Enc: string;
  ByName, Ok: Boolean;
  St: TScanState;
  Stat: TLogFileStat;
begin
  AResult.Files.Clear;
  AResult.NotRead := 0;
  AResult.TotalErrors := 0;
  AResult.TotalWarnings := 0;
  Result := not Cancelled(ACancel);
  if AFiles = nil then Exit;
  Tick0 := GetTickCount;
  for I := 0 to AFiles.Count - 1 do
  begin
    if Cancelled(ACancel) then Exit(False);
    Path := AFiles[I];
    ByName := IsLogFileName(Path);
    if not ByName and not MayBeLogText(Path) then Continue;
    if (AMaxMs > 0) and (GetTickCount - Tick0 >= AMaxMs) then
    begin
      { A .txt left out is not known to be a log: only names count here. }
      if ByName then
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
          if not ByName and not SampleLooksLikeLog(Path, Enc, ACancel) then Continue;
          if Assigned(AOnProgress) then
            AOnProgress(Path, I + 1, AFiles.Count);
          St := TScanState.Create;
          try
            St.Enc := Enc;
            St.Wide := IsWideEncoding(Enc);
            St.Cancel := ACancel;
            St.Tick0 := Tick0;
            St.MaxMs := AMaxMs;
            St.Stat := Stat;
            Ok := FastFileForEachRawLine(Path, ScanVisit, St);
            Stat.LongLine := FastFileScanLineWasCut;
            if St.LoneZeros and not Stat.Partial and (Stat.Lines > 1) and
               (IsUtf16LEEncoding(Enc) or IsUtf32LEEncoding(Enc)) then
              Dec(Stat.Lines);
          finally
            St.Free;
          end;
        end;
      except
        { Locked or unreadable file: reported in NotRead. }
        on E: Exception do Ok := False;
      end;
      if Cancelled(ACancel) then Exit(False);
      if not Ok then
      begin
        if ByName then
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
        S := S + ' (partial, stopped at the time limit)';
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

end.
