unit uAgentTools;

{
  Local tools for the ask-files agent: expand folders, list, read a line
  window, search, count. Content is never loaded whole.

  Line N is located by uLineLocator. The working index is used only when it
  describes this file (path, size and date). A log that only grew may still
  use the indexed prefix, after that prefix is checked. Otherwise the file is
  read from the start. The position is never guessed.
}

interface

uses
  Classes, uAgentPrefs,
  uPosBMH;

type
  TAgentRootKind = (arkFile, arkFolder);

  TAgentRoot = class
  public
    Kind: TAgentRootKind;
    Path: string;
  end;

  TAgentScanNotify = procedure(AListed: Integer; var ACancel: Boolean) of object;

  TAgentRawLine = record
    LineNo: Int64;
    Ofs: Int64;
    Raw: AnsiString;
  end;
  TAgentRawLines = TArray<TAgentRawLine>;

{ Arquivos cujo conteudo esta' so' na nuvem vao para AOnline, e nao para AFiles; AKeepOnline: para quem so'
  usa nomes e tamanhos, todos vao para AFiles. }
function AgentExpandRoots(ARoots: TStrings; const APrefs: TAgentPrefs;
  AFiles: TStrings; AOnProgress: TAgentScanNotify; AStrictErrors: Boolean = False;
  AOnline: TStrings = nil; AKeepOnline: Boolean = False): Boolean;
function AgentFileAllowed(const APath: string; AFiles: TStrings): Boolean;
function AgentToolList(AFiles: TStrings; AMaxChars: Integer): string;
{ AIndexPath: working line index of APath, or '' when APath is not the open file.
  AStart < 0 reads the last ACount lines. }
function AgentToolReadLines(const APath: string; AStart: Int64; ACount: Integer;
  ACancelFlag: PInteger; const AIndexPath: string = ''): string;
{ AWholeWord: the needle must not touch a letter, digit or "_" on either side ("allyne" no longer hits "Kallyne").
  Whole-word searches also list every matching line number (line_numbers=), for export_lines. }
function AgentToolSearch(const APath, ANeedle: string; ALimit: Integer;
  ACancelFlag: PInteger; ACaseSensitive: Boolean = False; AWholeWord: Boolean = False): string;
{ hits= is the real total. shown= is only a sample. }
function AgentToolCount(AFiles: TStrings; const ANeedle: string; ASample: Integer;
  ACancelFlag: PInteger; ACaseSensitive: Boolean = False; AWholeWord: Boolean = False): string;
{ Lines of APath that contain ANeedle. False when the file is missing or the scan was stopped. }
function AgentCountMatchingLines(const APath, ANeedle: string; ACancelFlag: PInteger;
  ACaseSensitive: Boolean; out AHits: Int64): Boolean;
{ 0-based byte offset of the first byte of line ALine (1-based). Past EOF: file size, False. }
function AgentLineOffset(const APath: string; ALine: Int64; const AIndexPath: string;
  ACancelFlag: PInteger; out AOfs: Int64): Boolean;
{ Raw bytes of up to ACount lines from AStart (terminator and trailing CR removed). }
function AgentReadRawLines(const APath: string; AStart: Int64; ACount: Integer;
  const AIndexPath: string; ACancelFlag: PInteger): TAgentRawLines;
function AgentIndexPathFor(const APrefs: TAgentPrefs; const APath: string): string;
{ Last ACount lines as text, without counting the lines of the file: ALastLineNo is the number of the last line
  when FastFile already knows the line count, otherwise 0. }
function AgentReadTailTexts(const APath: string; ACount: Integer; out ALastLineNo: Int64): TArray<string>;
{ A line from FastFileForEachRawLine with the UTF-16 BOM, stray 00 and CR units removed. }
function AlignWideLine(const ARaw: AnsiString; const AEnc: string): AnsiString;

implementation

uses
  Windows, SysUtils, Math, Masks, Types, Character, Generics.Collections, UnConsts, uFastFilePaths, uTextEncoding, uEolPolicy,
  uLineLocator, uBlockLineScan, uCloudFiles;

const
  READ_BUF = 1024 * 1024;
  SHOW_CHARS = 400;
  { Tool output is clipped near 14000 chars; this many line numbers still fit. }
  MAX_LINE_NUMBERS = 1500;
  { The most samples a tool may ask for. }
  KEPT_SAMPLES = 50;

type
  TAgentCancelProbe = class
  public
    Flag: PInteger;
    procedure Tick(APercent: Integer; var ACancel: Boolean);
    function Poll(const ADone, ATotal: Int64): Boolean;
  end;

procedure TAgentCancelProbe.Tick(APercent: Integer; var ACancel: Boolean);
begin
  ACancel := Assigned(Flag) and (Flag^ <> 0);
end;

function TAgentCancelProbe.Poll(const ADone, ATotal: Int64): Boolean;
begin
  Result := Assigned(Flag) and (Flag^ <> 0);
end;

function NormPath(const APath: string): string;
begin
  Result := ExpandFileName(Trim(APath));
end;

function Cancelled(ACancel: PInteger): Boolean;
begin
  Result := Assigned(ACancel) and (ACancel^ <> 0);
end;

function AgentIndexPathFor(const APrefs: TAgentPrefs; const APath: string): string;
begin
  Result := '';
  if (APrefs.OpenPath = '') or (APrefs.IndexPath = '') then Exit;
  if SameText(NormPath(APrefs.OpenPath), NormPath(APath)) then
    Result := APrefs.IndexPath;
end;

function AgentFileAllowed(const APath: string; AFiles: TStrings): Boolean;
var
  I: Integer;
  P: string;
begin
  Result := False;
  P := NormPath(APath);
  if (P = '') or (AFiles = nil) then Exit;
  for I := 0 to AFiles.Count - 1 do
    if SameText(NormPath(AFiles[I]), P) then
      Exit(True);
end;

function MaskAllows(const AFileName, AMask: string): Boolean;
var
  Rest, One: string;
  P: Integer;
begin
  Rest := Trim(AMask);
  if (Rest = '') or (Rest = '*') or (Rest = '*.*') then
    Exit(True);
  Result := False;
  while Rest <> '' do
  begin
    P := PosBMH(';', Rest);
    if P = 0 then
    begin
      One := Trim(Rest);
      Rest := '';
    end
    else
    begin
      One := Trim(Copy(Rest, 1, P - 1));
      Delete(Rest, 1, P);
    end;
    if (One <> '') and MatchesMask(AFileName, One) then
      Exit(True);
  end;
end;

function SkipDirName(const AName: string): Boolean;
var
  N: string;
begin
  N := LowerCase(AName);
  Result := (N = '.git') or (N = '.svn') or (N = 'node_modules') or (N = '__pycache__');
end;

function CapText(const S: string; AMax: Integer): string;
begin
  if (AMax > 0) and (Length(S) > AMax) then
    Result := Copy(S, 1, AMax) + #13#10 + '...[truncated]'
  else
    Result := S;
end;

function YesNo(AValue: Boolean): string;
begin
  if AValue then
    Result := 'yes'
  else
    Result := 'no';
end;

function AgentToolList(AFiles: TStrings; AMaxChars: Integer): string;
var
  I, N: Integer;
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    N := AFiles.Count;
    if N > 200 then
      N := 200;
    SL.Add('count=' + IntToStr(AFiles.Count));
    for I := 0 to N - 1 do
      SL.Add(AFiles[I]);
    if AFiles.Count > N then
      SL.Add('... ' + IntToStr(AFiles.Count - N) + ' more');
    Result := CapText(SL.Text, AMaxChars);
  finally
    SL.Free;
  end;
end;

{ --- line offsets ------------------------------------------------------------ }

function AgentLineOffset(const APath: string; ALine: Int64; const AIndexPath: string;
  ACancelFlag: PInteger; out AOfs: Int64): Boolean;
var
  Loc: TLineLocator;
  Probe: TAgentCancelProbe;
  IndexedSize, Start: Int64;
  Grown: Boolean;
begin
  Result := False;
  AOfs := 0;
  if (ALine < 1) or (not FileExists(APath)) then Exit;
  Probe := TAgentCancelProbe.Create;
  Loc := nil;
  try
    Probe.Flag := ACancelFlag;
    Grown := False;
    IndexedSize := -1;
    { AIndexPath names the working index of the open file. The locator still keeps
      that index only when the meta describes this file. }
    if AIndexPath <> '' then
      Grown := GrownLineIndexUsable(APath, IndexedSize);
    try
      if Grown then
        Loc := TLineLocator.Create(APath, IndexedSize)
      else
        Loc := TLineLocator.Create(APath);
    except
      Exit;
    end;
    Loc.OnPoll := Probe.Poll;
    if Grown then
      Result := Loc.LocateCurrent(ALine, Start)
    else
      Result := Loc.Locate(ALine, Start);
    if Loc.Cancelled or (not Result) or (Start < 0) or (Start >= Loc.FileSize) then
    begin
      if not Loc.Cancelled then
        AOfs := Loc.FileSize;
      Result := False;
      Exit;
    end;
    AOfs := Start;
    Result := True;
  finally
    Loc.Free;
    Probe.Free;
  end;
end;

function AgentReadRawLines(const APath: string; AStart: Int64; ACount: Integer;
  const AIndexPath: string; ACancelFlag: PInteger): TAgentRawLines;
var
  F: TFileStream;
  Ofs, LineStart, Pos0: Int64;
  Term: Byte;
  Buf: TBytes;
  N, I, Got, K: Integer;
  Pending: AnsiString;
  Chunk: AnsiString;

  procedure Emit(const ARaw: AnsiString);
  var
    S: AnsiString;
  begin
    S := ARaw;
    if (Length(S) > 0) and (S[Length(S)] = #13) then
      SetLength(S, Length(S) - 1);
    if (Got = 0) and (Ofs = 0) and (Length(S) >= 3) and (S[1] = #$EF) and (S[2] = #$BB) and (S[3] = #$BF) then
      Delete(S, 1, 3);
    Result[Got].LineNo := AStart + Got;
    Result[Got].Ofs := LineStart;
    Result[Got].Raw := S;
    Inc(Got);
  end;

begin
  SetLength(Result, 0);
  if (ACount < 1) or (AStart < 1) then Exit;
  if not AgentLineOffset(APath, AStart, AIndexPath, ACancelFlag, Ofs) then Exit;
  SetLength(Result, ACount);
  Got := 0;
  Term := LineTermByteForFile(APath);
  F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Buf, READ_BUF);
    F.Position := Ofs;
    Pos0 := Ofs;
    LineStart := Ofs;
    Pending := '';
    while Got < ACount do
    begin
      if Cancelled(ACancelFlag) then Break;
      N := F.Read(Buf[0], READ_BUF);
      if N <= 0 then
      begin
        if Pending <> '' then
          Emit(Pending);
        Break;
      end;
      K := 0;
      for I := 0 to N - 1 do
        if Buf[I] = Term then
        begin
          SetString(Chunk, PAnsiChar(@Buf[K]), I - K);
          Emit(Pending + Chunk);
          Pending := '';
          K := I + 1;
          LineStart := Pos0 + K;
          if Got >= ACount then Break;
        end;
      if (Got < ACount) and (K < N) then
      begin
        SetString(Chunk, PAnsiChar(@Buf[K]), N - K);
        Pending := Pending + Chunk;
        { One very long line: keep only what can be shown. }
        if Length(Pending) > 64 * 1024 then
          SetLength(Pending, 64 * 1024);
      end;
      Inc(Pos0, N);
    end;
  finally
    F.Free;
  end;
  SetLength(Result, Got);
end;

{ Lines are split on the single byte 0A. In UTF-16 that leaves the other half of the line
  break on the neighbouring line (LE: a leading 00; BE: a trailing 00), plus BOM and CR units. }
function AlignWideLine(const ARaw: AnsiString; const AEnc: string): AnsiString;
begin
  Result := ARaw;
  if IsUtf16LEEncoding(AEnc) then
  begin
    if (Length(Result) >= 2) and (Result[1] = #$FF) and (Result[2] = #$FE) then
      Delete(Result, 1, 2);
    if Odd(Length(Result)) and (Length(Result) > 0) and (Result[1] = #0) then
      Delete(Result, 1, 1);
    if (Length(Result) >= 2) and (Result[Length(Result) - 1] = #13) and (Result[Length(Result)] = #0) then
      SetLength(Result, Length(Result) - 2);
  end
  else if IsUtf16BEEncoding(AEnc) then
  begin
    if (Length(Result) >= 2) and (Result[1] = #$FE) and (Result[2] = #$FF) then
      Delete(Result, 1, 2);
    if Odd(Length(Result)) and (Result[Length(Result)] = #0) then
      SetLength(Result, Length(Result) - 1);
    if (Length(Result) >= 2) and (Result[Length(Result) - 1] = #0) and (Result[Length(Result)] = #13) then
      SetLength(Result, Length(Result) - 2);
  end;
end;

{ Last ACount lines, scanning backwards from the end of the file: cost depends on the tail size,
  not on the file size. ALastLineNo is the number of the last line (0 when the file is empty). }
{ ACountLines=False: ALastLineNo is the known line count, or 0 (no full pass to count the lines). }
function ReadTailLines(const APath, AEnc: string; ACount: Integer; out ALastLineNo: Int64;
  ACountLines: Boolean = True): TArray<AnsiString>;
const
  CHUNK = 64 * 1024;
  MAX_TAIL = 8 * 1024 * 1024;
var
  F: TFileStream;
  Buf: TBytes;
  Size, Pos, EndOfs, StartOfs, ReadFrom, Abs: Int64;
  N, I, Found, Len, LineStart: Integer;
  LE, BE, EndsWithTerm, Term: Boolean;
  After, Before: Byte;
  Block, Line: AnsiString;
  List: TList<AnsiString>;

  function ByteAt(AOfs: Int64): Byte;
  begin
    Result := 0;
    if (AOfs < 0) or (AOfs >= Size) then Exit;
    F.Position := AOfs;
    F.ReadBuffer(Result, 1);
  end;

  function TermInBlock(AIdx: Integer): Boolean;
  begin
    if Block[AIdx] <> #10 then
      Exit(False);
    if LE then
      Result := (not Odd(ReadFrom + AIdx - 1)) and (AIdx < Len) and (Block[AIdx + 1] = #0)
    else if BE then
      Result := Odd(ReadFrom + AIdx - 1) and (AIdx > 1) and (Block[AIdx - 1] = #0)
    else
      Result := True;
  end;

begin
  SetLength(Result, 0);
  ALastLineNo := 0;
  LE := IsUtf16LEEncoding(AEnc);
  BE := IsUtf16BEEncoding(AEnc);
  F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    Size := F.Size;
    if Size = 0 then Exit;
    EndsWithTerm := False;
    EndOfs := Size;
    if LE or BE then
    begin
      if (Size >= 2) and ((LE and (ByteAt(Size - 2) = $0A) and (ByteAt(Size - 1) = 0)) or
         (BE and (ByteAt(Size - 2) = 0) and (ByteAt(Size - 1) = $0A))) then
      begin
        EndsWithTerm := True;
        EndOfs := Size - 2;
      end;
    end
    else if ByteAt(Size - 1) = $0A then
    begin
      EndsWithTerm := True;
      EndOfs := Size - 1;
    end;

    SetLength(Buf, CHUNK);
    Pos := EndOfs;
    After := ByteAt(Pos);
    Found := 0;
    StartOfs := 0;
    while (Pos > 0) and (Found < ACount) do
    begin
      N := CHUNK;
      if N > Pos then
        N := Integer(Pos);
      F.Position := Pos - N;
      F.ReadBuffer(Buf[0], N);
      for I := N - 1 downto 0 do
      begin
        Abs := Pos - N + I;
        Term := False;
        if Buf[I] = $0A then
        begin
          if LE then
            Term := (not Odd(Abs)) and (After = 0)
          else if BE then
          begin
            if I > 0 then
              Before := Buf[I - 1]
            else
              Before := ByteAt(Abs - 1);
            Term := Odd(Abs) and (Before = 0);
          end
          else
            Term := True;
        end;
        if Term then
        begin
          Inc(Found);
          if Found = ACount then
          begin
            if LE then
              StartOfs := Abs + 2
            else
              StartOfs := Abs + 1;
            Break;
          end;
        end;
        After := Buf[I];
      end;
      Pos := Pos - N;
    end;

    ReadFrom := StartOfs;
    if EndOfs - ReadFrom > MAX_TAIL then
    begin
      ReadFrom := EndOfs - MAX_TAIL;
      if (LE or BE) and Odd(ReadFrom) then
        Inc(ReadFrom);
    end;
    Len := Integer(EndOfs - ReadFrom);
    SetLength(Block, Len);
    if Len > 0 then
    begin
      F.Position := ReadFrom;
      F.ReadBuffer(Block[1], Len);
    end;
  finally
    F.Free;
  end;

  List := TList<AnsiString>.Create;
  try
    LineStart := 1;
    I := 1;
    while I <= Len do
    begin
      if TermInBlock(I) then
      begin
        if BE then
          Line := Copy(Block, LineStart, I - 1 - LineStart)
        else
          Line := Copy(Block, LineStart, I - LineStart);
        List.Add(Line);
        if LE then
          LineStart := I + 2
        else
          LineStart := I + 1;
        I := LineStart;
        Continue;
      end;
      Inc(I);
    end;
    List.Add(Copy(Block, LineStart, MaxInt));
    while List.Count > ACount do
      List.Delete(0);
    SetLength(Result, List.Count);
    for I := 0 to List.Count - 1 do
    begin
      Line := List[I];
      if LE or BE then
        Line := AlignWideLine(Line, AEnc)
      else if (Line <> '') and (Line[Length(Line)] = #13) then
        SetLength(Line, Length(Line) - 1);
      Result[I] := Line;
    end;
  finally
    List.Free;
  end;

  if not ACountLines then
  begin
    ALastLineNo := FastFileKnownLineCount(APath);
    Exit;
  end;
  // FastFileCountLines counts terminators (+1 when the last byte is not one). A UTF-16 LE file that ends
  // in 0A 00 ends on 00, so it is counted once more than its real lines.
  ALastLineNo := FastFileCountLines(APath);
  if LE and EndsWithTerm then
    Dec(ALastLineNo);
end;

function AgentReadTailTexts(const APath: string; ACount: Integer; out ALastLineNo: Int64): TArray<string>;
var
  Enc: string;
  Raw: TArray<AnsiString>;
  I: Integer;
begin
  Enc := DetectTextFileEncoding(APath);
  Raw := ReadTailLines(APath, Enc, ACount, ALastLineNo, False);
  SetLength(Result, Length(Raw));
  for I := 0 to High(Raw) do
    Result[I] := FileBytesToUnicodeText(Raw[I], Enc);
end;

function AgentToolReadLines(const APath: string; AStart: Int64; ACount: Integer;
  ACancelFlag: PInteger; const AIndexPath: string): string;
var
  Lines: TAgentRawLines;
  Enc, Txt: string;
  SL: TStringList;
  I: Integer;
  TailRaw: TArray<AnsiString>;
  LastNo: Int64;
begin
  if not FileExists(APath) then
    Exit('error=file not found');
  if ACount < 1 then
    ACount := 1;
  if ACount > 200 then
    ACount := 200;
  if AStart < 0 then
  begin
    Enc := DetectTextFileEncoding(APath);
    TailRaw := ReadTailLines(APath, Enc, ACount, LastNo);
    if Length(TailRaw) = 0 then
      Exit('lines=0' + #13#10 + 'note=the file is empty');
    SL := TStringList.Create;
    try
      for I := 0 to High(TailRaw) do
      begin
        Txt := FileBytesToUnicodeText(TailRaw[I], Enc);
        if Length(Txt) > SHOW_CHARS then
          Txt := Copy(Txt, 1, SHOW_CHARS) + ' ...[line cut]';
        SL.Add(IntToStr(LastNo - High(TailRaw) + I) + '|' + Txt);
      end;
      SL.Add('eof=yes');
      Result := SL.Text;
    finally
      SL.Free;
    end;
    Exit;
  end;
  if AStart < 1 then
    AStart := 1;
  // Near the end of a big file with no index, skipping from line 1 is a full pass; read the tail instead.
  LastNo := FastFileKnownLineCount(APath);
  if (AIndexPath = '') and (LastNo > 0) and (AStart > LastNo - 200) and (AStart <= LastNo) then
  begin
    SL := TStringList.Create;
    try
      SL.Text := AgentToolReadLines(APath, -1, Integer(LastNo - AStart + 2), ACancelFlag);
      for I := SL.Count - 1 downto 0 do
        if (StrToInt64Def(Copy(SL[I], 1, PosBMH('|', SL[I]) - 1), -1) < AStart) or
           (StrToInt64Def(Copy(SL[I], 1, PosBMH('|', SL[I]) - 1), -1) >= AStart + ACount) then
          if SL[I] <> 'eof=yes' then
            SL.Delete(I);
      if (SL.Count > 0) and (SL[0] <> 'eof=yes') then
      begin
        if (SL.Count - 1 >= ACount) then
          SL.Delete(SL.Count - 1);
        Exit(SL.Text);
      end;
    finally
      SL.Free;
    end;
  end;
  Lines := AgentReadRawLines(APath, AStart, ACount, AIndexPath, ACancelFlag);
  if Length(Lines) = 0 then
    Exit('lines=0' + #13#10 + 'note=line ' + IntToStr(AStart) + ' is past the end of the file');
  Enc := DetectTextFileEncoding(APath);
  SL := TStringList.Create;
  try
    for I := 0 to High(Lines) do
    begin
      Txt := FileBytesToUnicodeText(AlignWideLine(Lines[I].Raw, Enc), Enc);
      if (Txt = '') and (I = High(Lines)) and IsUnicodeFileEncoding(Enc) and (Lines[I].Raw <> '') then
        Continue;
      if Length(Txt) > SHOW_CHARS then
        Txt := Copy(Txt, 1, SHOW_CHARS) + ' ...[line cut]';
      SL.Add(IntToStr(Lines[I].LineNo) + '|' + Txt);
    end;
    if Length(Lines) < ACount then
      SL.Add('eof=yes');
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

{ --- count / search ------------------------------------------------------------ }

function IsWordChar(C: Char): Boolean;
begin
  Result := C.IsLetterOrDigit or (C = '_');
end;

function WordMatches(const AText, ANeedle: string; ACaseSensitive: Boolean): Boolean;
var
  T, N: string;
  P, E: Integer;
begin
  Result := False;
  if ACaseSensitive then
  begin
    T := AText;
    N := ANeedle;
  end
  else
  begin
    T := AnsiLowerCase(AText);
    N := AnsiLowerCase(ANeedle);
  end;
  if N = '' then Exit;
  P := PosBMH(N, T);
  while P > 0 do
  begin
    E := P + Length(N);
    if ((P = 1) or not IsWordChar(T[P - 1])) and ((E > Length(T)) or not IsWordChar(T[E])) then
      Exit(True);
    P := PosBMHFrom(N, T, P + 1);
  end;
end;

{ Raw is already aligned (AlignWideLine). The byte-level substring test runs first; the word test only on its hits. }
function LineHits(const Raw: AnsiString; const ANeedle, AEnc: string; ACaseSensitive, AWholeWord: Boolean): Boolean;
begin
  Result := UnicodeLineMatches(Raw, ANeedle, AEnc, ACaseSensitive, False);
  if Result and AWholeWord then
    Result := WordMatches(FileBytesToUnicodeText(Raw, AEnc), ANeedle, ACaseSensitive);
end;

type
  { The count of the agent on the parallel block reader. The first matching lines are kept
    in the same pass, so a rare text does not cost a second read of the file. }
  TAgentNeedleScanner = class(TNeedleScanner)
  private
    FNeedle: string;
    FCaseSens: Boolean;
    FWholeWord: Boolean;
  protected
    function LineMatches(const ALine: AnsiString; AIdx: Integer): Boolean; override;
    function SampleText(const ALine: AnsiString; out AText: string): Boolean; override;
  public
    constructor Create(const APath, ANeedle: string; ACaseSensitive, AWholeWord: Boolean);
    function TotalsKey: string; override;
    { "line|text" with the real 1-based line number. }
    function SamplesText(AMax: Integer): string;
    function LineNosText: string;
  end;

constructor TAgentNeedleScanner.Create(const APath, ANeedle: string;
  ACaseSensitive, AWholeWord: Boolean);
begin
  inherited Create(DetectTextFileEncoding(APath));
  FNeedle := ANeedle;
  FCaseSens := ACaseSensitive;
  FWholeWord := AWholeWord;
  if ACaseSensitive or AWholeWord then
    AddTested(ANeedle, ACaseSensitive)
  else
    AddContains([ANeedle]);
end;

function WithoutCR(const ALine: AnsiString): AnsiString;
begin
  Result := ALine;
  if (Result <> '') and (Result[Length(Result)] = #13) then
    SetLength(Result, Length(Result) - 1);
end;

function TAgentNeedleScanner.TotalsKey: string;
begin
  if FCaseSens or FWholeWord then
    Result := Format('text1|%s|case=%d word=%d|%s', [FEnc, Ord(FCaseSens), Ord(FWholeWord), FNeedle])
  else
    Result := inherited TotalsKey;
end;

function TAgentNeedleScanner.LineMatches(const ALine: AnsiString; AIdx: Integer): Boolean;
begin
  if FCaseSens or FWholeWord then
    Result := LineHits(AlignWideLine(WithoutCR(ALine), FEnc), FNeedle, FEnc, FCaseSens, FWholeWord)
  else
    Result := inherited LineMatches(ALine, AIdx);
end;

function TAgentNeedleScanner.SampleText(const ALine: AnsiString; out AText: string): Boolean;
var
  Raw: AnsiString;
begin
  Raw := AlignWideLine(WithoutCR(ALine), FEnc);
  Result := LineHits(Raw, FNeedle, FEnc, FCaseSens, FWholeWord);
  if not Result then Exit;
  AText := FileBytesToUnicodeText(Raw, FEnc);
  while (AText <> '') and CharInSet(AText[Length(AText)], [#10, #13]) do
    SetLength(AText, Length(AText) - 1);
  if Length(AText) > SHOW_CHARS then
    AText := Copy(AText, 1, SHOW_CHARS) + ' ...[line cut]';
end;

function TAgentNeedleScanner.SamplesText(AMax: Integer): string;
var
  SL: TStringList;
  I: Integer;
begin
  SL := TStringList.Create;
  try
    for I := 0 to Min(AMax, SampleCount) - 1 do
      SL.Add(IntToStr(Sample(I).LineNo) + '|' + Sample(I).Text);
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

function TAgentNeedleScanner.LineNosText: string;
var
  SB: TStringBuilder;
  I: Integer;
begin
  SB := TStringBuilder.Create;
  try
    for I := 0 to LineNoCount - 1 do
    begin
      if I > 0 then
        SB.Append(',');
      SB.Append(LineNo(I));
    end;
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

{ AMaxSamples: matching lines returned in ASamples. ANeedNos: the first matching line numbers in ALineNos. }
function CountInFile(const APath, ANeedle: string; ACancelFlag: PInteger;
  out AHits, ALines: Int64; ACaseSensitive, AWholeWord: Boolean;
  AMaxSamples: Integer; ANeedNos: Boolean; out ASamples, ALineNos: string): Boolean;
var
  Probe: TAgentCancelProbe;
  Scan: TAgentNeedleScanner;
begin
  Scan := nil;
  Probe := TAgentCancelProbe.Create;
  try
    Probe.Flag := ACancelFlag;
    Scan := TAgentNeedleScanner.Create(APath, ANeedle, ACaseSensitive, AWholeWord);
    { The totals kept for the next query serve any number of samples and both tools. }
    if AMaxSamples > 0 then
      Scan.MaxSamples := Max(AMaxSamples, KEPT_SAMPLES);
    if ANeedNos or AWholeWord then
      Scan.MaxLineNos := MAX_LINE_NUMBERS;
    Result := FastFileRunBlockScan(APath, Scan, Probe.Tick) and not Cancelled(ACancelFlag);
    AHits := Scan.HitCount(0);
    ALines := Scan.Lines;
    ASamples := Scan.SamplesText(AMaxSamples);
    ALineNos := '';
    if ANeedNos then
      ALineNos := Scan.LineNosText;
  finally
    Scan.Free;
    Probe.Free;
  end;
end;

function LongLineToolWarn: string;
begin
  Result := '';
  if FastFileScanLineWasCut then
    Result := 'warning=line ' + IntToStr(FastFileScanCutLineNo) +
      ' longer than ' + IntToStr(FASTFILE_MAX_RAW_LINE_BYTES) +
      ' bytes was cut; the rest of that line was not read';
end;

function MatchModeText(ACaseSensitive, AWholeWord: Boolean): string;
begin
  if ACaseSensitive then
    Result := 'match=case-sensitive'
  else
    Result := 'match=case-insensitive';
  if AWholeWord then
    Result := Result + ' whole word'
  else
    Result := Result + ' substring (also inside longer words)';
end;

function AgentToolSearch(const APath, ANeedle: string; ALimit: Integer;
  ACancelFlag: PInteger; ACaseSensitive: Boolean; AWholeWord: Boolean): string;
var
  Hits, Lines: Int64;
  Samples, CutWarn, Nos: string;
  Ok: Boolean;
begin
  if Trim(ANeedle) = '' then
    Exit('error=empty needle');
  if not FileExists(APath) then
    Exit('error=file not found');
  if ALimit < 1 then
    ALimit := 1;
  if ALimit > 50 then
    ALimit := 50;
  Ok := CountInFile(APath, ANeedle, ACancelFlag, Hits, Lines, ACaseSensitive, AWholeWord,
    ALimit, AWholeWord, Samples, Nos);
  CutWarn := LongLineToolWarn;
  if not Ok then
    Samples := '';
  Result := MatchModeText(ACaseSensitive, AWholeWord) + #13#10 + 'hits=' + IntToStr(Hits) + #13#10 +
    'total_lines=' + IntToStr(Lines) + #13#10 +
    'truncated=' + YesNo(Hits > ALimit) + #13#10 +
    'path=' + APath;
  if AWholeWord and (Hits > 0) then
  begin
    Result := Result + #13#10 + 'line_numbers=' + Nos;
    if Hits > MAX_LINE_NUMBERS then
      Result := Result + #13#10 + 'note=only the first ' + IntToStr(MAX_LINE_NUMBERS) +
        ' line numbers are listed; export_lines cannot take them all';
  end;
  if not Ok then
    Result := Result + #13#10 + 'stopped=yes';
  if CutWarn <> '' then
    Result := Result + #13#10 + CutWarn;
  if Samples <> '' then
    Result := Result + #13#10 + 'samples (line|text):' + #13#10 + Samples;
end;

function AgentCountMatchingLines(const APath, ANeedle: string; ACancelFlag: PInteger;
  ACaseSensitive: Boolean; out AHits: Int64): Boolean;
var
  Lines: Int64;
  Samples, Nos: string;
begin
  AHits := 0;
  Result := FileExists(APath) and (Trim(ANeedle) <> '') and
    CountInFile(APath, ANeedle, ACancelFlag, AHits, Lines, ACaseSensitive, False,
      0, False, Samples, Nos);
end;

function AgentToolCount(AFiles: TStrings; const ANeedle: string; ASample: Integer;
  ACancelFlag: PInteger; ACaseSensitive: Boolean; AWholeWord: Boolean): string;
var
  SL: TStringList;
  I: Integer;
  Hits, Lines, Total, AllLines: Int64;
  Stopped: Boolean;
  Samples, FileSamples, Nos, SamplePath, CutWarn: string;
  WantSamples: Integer;
begin
  if AFiles = nil then
    Exit('error=no files');
  if Trim(ANeedle) = '' then
    Exit('error=empty needle');
  if ASample < 1 then
    ASample := 1;
  if ASample > 20 then
    ASample := 20;
  SL := TStringList.Create;
  try
    Total := 0;
    AllLines := 0;
    Stopped := False;
    Samples := '';
    SamplePath := '';
    CutWarn := '';
    SL.Add('needle=' + ANeedle);
    SL.Add('files=' + IntToStr(AFiles.Count));
    for I := 0 to AFiles.Count - 1 do
    begin
      if Cancelled(ACancelFlag) then
      begin
        Stopped := True;
        Break;
      end;
      if not FileExists(AFiles[I]) then
      begin
        SL.Add('file missing path=' + AFiles[I]);
        Continue;
      end;
      CutWarn := '';
      WantSamples := 0;
      if Samples = '' then
        WantSamples := ASample;
      if not CountInFile(AFiles[I], ANeedle, ACancelFlag, Hits, Lines, ACaseSensitive, AWholeWord,
        WantSamples, False, FileSamples, Nos) then
        Stopped := True;
      CutWarn := LongLineToolWarn;
      Total := Total + Hits;
      AllLines := AllLines + Lines;
      SL.Add('file matching_lines=' + IntToStr(Hits) + ' total_lines=' + IntToStr(Lines) +
        ' path=' + AFiles[I]);
      if CutWarn <> '' then
        SL.Add(CutWarn + ' path=' + AFiles[I]);
      if (Samples = '') and (Hits > 0) and (not Stopped) then
      begin
        Samples := FileSamples;
        SamplePath := AFiles[I];
      end;
      if Stopped then
        Break;
    end;
    SL.Insert(2, 'matching_lines=' + IntToStr(Total));
    SL.Insert(3, 'total_lines=' + IntToStr(AllLines));
    if Stopped then
      SL.Add('stopped=yes');
    SL.Add(MatchModeText(ACaseSensitive, AWholeWord));
    SL.Add('note=matching_lines counts lines that contain the needle. ' +
      'It is not a count of distinct people or records. Quote that number.');
    if Samples <> '' then
    begin
      SL.Add('samples from ' + SamplePath + ' (line|text):');
      SL.Add(TrimRight(Samples));
    end;
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

{ --- folder expansion ------------------------------------------------------------ }

function AgentExpandRoots(ARoots: TStrings; const APrefs: TAgentPrefs;
  AFiles: TStrings; AOnProgress: TAgentScanNotify; AStrictErrors: Boolean; AOnline: TStrings;
  AKeepOnline: Boolean): Boolean;
var
  Listed, Visited: Integer;
  Truncated, EndCancel: Boolean;

  function WantStop: Boolean;
  var
    Cancel: Boolean;
  begin
    Cancel := False;
    Inc(Visited);
    if Assigned(AOnProgress) and ((Visited mod 25) = 1) then
      AOnProgress(Listed, Cancel);
    if Cancel then Truncated := True;
    Result := Truncated or (Listed >= APrefs.MaxFiles);
    if Listed >= APrefs.MaxFiles then
      Truncated := True;
  end;

  { AAttr e ASize: os da listagem, para nao consultar cada arquivo de novo. }
  procedure AddFile(const APath: string; AAttr: DWORD; const ASize: Int64);
  begin
    if Truncated or (Listed >= APrefs.MaxFiles) then
    begin
      Truncated := True;
      Exit;
    end;
    if not FileExists(APath) then Exit;
    if not AKeepOnline and (CloudStateOf(APath, AAttr, ASize) <> csLocal) then
    begin
      { Ler baixaria o arquivo sem o usuario saber. }
      if Assigned(AOnline) then AOnline.Add(NormPath(APath));
      Exit;
    end;
    AFiles.Add(NormPath(APath));
    Inc(Listed);
  end;

  procedure Walk(const ADir: string; ADepth: Integer);
  var
    SR: TSearchRec;
    Spec, Full, Name: string;
    Error: Integer;
    function NextEntry: Boolean;
    begin
      Error := FindNext(SR);
      if AStrictErrors and (Error <> 0) and (Error <> ERROR_NO_MORE_FILES) then
        raise EFOpenError.CreateFmt('%s: %s', [ADir, SysErrorMessage(Error)]);
      Result := Error <> 0;
    end;
  begin
    if Truncated or WantStop then Exit;
    Spec := IncludeTrailingPathDelimiter(ADir) + '*';
    Error := FindFirst(Spec, faAnyFile, SR);
    if Error <> 0 then
    begin
      if AStrictErrors and (Error <> ERROR_FILE_NOT_FOUND) and (Error <> ERROR_NO_MORE_FILES) then
        raise EFOpenError.CreateFmt('%s: %s', [ADir, SysErrorMessage(Error)]);
      Exit;
    end;
    try
      repeat
        if WantStop then Break;
        Name := SR.Name;
        if (Name = '.') or (Name = '..') then Continue;
        Full := IncludeTrailingPathDelimiter(ADir) + Name;
        if IsLinkEntry(SR) then Continue;
        if (SR.Attr and faDirectory) <> 0 then
        begin
          if SkipDirName(Name) then Continue;
          if APrefs.IncludeSubdirs and (ADepth < APrefs.MaxDepth) then
            Walk(Full, ADepth + 1);
        end
        else if MaskAllows(Name, APrefs.Mask) then
          AddFile(Full, SR.FindData.dwFileAttributes, SR.Size);
      until NextEntry;
    finally
      FindClose(SR);
    end;
  end;

var
  I: Integer;
  Kind, Path: string;
  Root: TAgentRoot;
  Item: TCloudItem;
begin
  Result := False;
  Listed := 0;
  Visited := 0;
  Truncated := False;
  if AFiles = nil then Exit;
  for I := 0 to ARoots.Count - 1 do
  begin
    if Truncated then Break;
    Kind := '';
    Path := '';
    if ARoots.Objects[I] is TAgentRoot then
    begin
      Root := TAgentRoot(ARoots.Objects[I]);
      Path := Root.Path;
      if Root.Kind = arkFolder then
        Kind := 'D'
      else
        Kind := 'F';
    end
    else
    begin
      Path := ARoots[I];
      if Copy(Path, 1, 2) = 'D|' then
      begin
        Kind := 'D';
        Delete(Path, 1, 2);
      end
      else if Copy(Path, 1, 2) = 'F|' then
      begin
        Kind := 'F';
        Delete(Path, 1, 2);
      end
      else if DirectoryExists(Path) then
        Kind := 'D'
      else
        Kind := 'F';
    end;
    Path := Trim(Path);
    if Path = '' then Continue;
    if Kind = 'D' then
    begin
      if DirectoryExists(Path) then
        Walk(Path, 0);
    end
    else
    begin
      Item := CloudItemOf(Path);
      if Item.State = csLocal then
        AddFile(Path, 0, 0)
      else
        AddFile(Path, GetFileAttributes(PChar(Path)), Item.Size);
    end;
    if WantStop then Break;
  end;
  EndCancel := False;
  if Assigned(AOnProgress) then
    AOnProgress(Listed, EndCancel);
  Result := not Truncated and not EndCancel;
end;

end.
