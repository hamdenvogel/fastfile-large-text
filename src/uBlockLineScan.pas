unit uBlockLineScan;

{
  Parallel block reader for giant files.

  The file is read in fixed-size blocks by several threads. Each thread finds the
  line breaks of its block and hands over all the whole lines at once, without
  copying them. The line that crosses a block border is put together once, in file
  order. Results are merged in file order, so line numbers are exact.

  Lines are split on one byte (10, or 13 in old Mac files), exactly as
  FastFileForEachRawLine does, also in UTF-16. A line above the cap is cut, the rest
  of that line is skipped and the scan goes on.

  Totals (uBlockTotals): a scanner that gives a TotalsKey can start from the totals saved in
  an earlier scan. They always end right after a line break, so a last line without its
  break is scanned again every time and may grow.

  No UI here. Progress and cancel are polled on the thread that called Execute.
}

interface

uses
  Windows, SysUtils, Classes, SyncObjs;

const
  BLOCK_SCAN_BYTES = 2 * 1024 * 1024;
  BLOCK_SCAN_MAX_THREADS = 8;

type
  TBlockScanProgress = procedure(APercent: Integer; var ACancel: Boolean) of object;

  { What one stretch of lines produced. }
  TBlockPart = class
  public
    Lines: Int64;
    { It holds the first line of the file and nothing else. }
    AtStart: Boolean;
    { The one line that crossed a block border. It is scanned in file order. }
    Carry: Boolean;
    { Lines before this part. Set before ScanLines only when the scanner is Numbered. }
    BaseLine: Int64;
    { Where the first byte given to ScanLines is in the file. }
    BaseOfs: Int64;
  private
    FIndex: Int64;
    FHead: RawByteString;
    FHeadDone: Boolean;
  end;

  TBlockSlot = record
    Ready: Boolean;
    HasTerm: Boolean;
    Head, Tail: RawByteString;
    Bytes: Integer;
    Part: TBlockPart;
  end;

  { Totals of one stretch of the file. It starts where the previous row stops. }
  TBlockTotalsRow = record
    Stop: Int64;
    { Lines that ended inside it, and what they added to each counter. }
    Lines: Int64;
    Counters: TArray<Int64>;
    { Of samples of its bytes. Filled by uBlockTotals. }
    Hash: UInt64;
  end;

  TBlockLineScanner = class
  private
    FPath: string;
    { Where the scan starts, and the lines before that. }
    FStartOfs, FStartLines: Int64;
    FCarryOfs: Int64;
    FKeepState: Boolean;
    FRows: TArray<TBlockTotalsRow>;
    FFirstNewRow: Integer;
    { What was already counted where the open row starts. }
    FRowFrom, FRowLines: Int64;
    FRowCounters: TArray<Int64>;
    FStateOfs, FStateLines: Int64;
    FState: TBytes;
    FTerm: Byte;
    FMaxLine: Integer;
    FBlockBytes: Integer;
    FThreadCount: Integer;
    FSize: Int64;
    FBlockCount: Int64;
    FNext: Int64;
    FMerged: Int64;
    FMergedBytes: Int64;
    FLines: Int64;
    FSlots: array of TBlockSlot;
    FLock: TCriticalSection;
    FCarry: RawByteString;
    FCarryLen: Integer;
    FCarryCut: Boolean;
    FCutLineNo: Int64;
    FCutCount: Integer;
    FAbort: Boolean;
    FFailed: Boolean;
    FNumbered: Boolean;
    { Numbered: line breaks of each block read, and the lines before each block. }
    FTerms, FBases: array of Int64;
    FTermsAt: Int64;
    FTermsSum: Int64;
    function BlockBase(AIdx: Int64; ATerms: Integer): Int64;
    procedure AddCarry(P: PAnsiChar; ALen: Integer);
    function CloseCarry(ATerminated: Boolean): Boolean;
    procedure MergeSlot(var ASlot: TBlockSlot);
    procedure CloseRow(const AStop: Int64);
    procedure TakeState;
    procedure Work;
    function MergedPercent: Integer;
  protected
    { Called on the worker threads, several at a time. }
    function NewPart: TBlockPart; virtual; abstract;
    { P holds whole lines, each one ended by Term. Only the last line of the file may
      come without it. APart.Lines is already set. }
    procedure ScanLines(P: PAnsiChar; ALen: Integer; APart: TBlockPart); virtual; abstract;
    { One call at a time, in file order. ABaseLine: lines before this part. }
    procedure MergePart(APart: TBlockPart; ABaseLine: Int64); virtual; abstract;
    { Ends the scan: Execute gives False, with Failed = False. }
    procedure StopScan;
    { Called from ScanLines. Waits until everything before APart was merged, so that the
      caller may merge what it has so far, empty APart and go on. False: aborted. }
    function WaitTurn(APart: TBlockPart): Boolean;
    { Counters that add up block by block, always in the same order. }
    function TotalCounters: TArray<Int64>; virtual;
    { The rest of the result so far: numbers and file positions only, never text, because the
      text may be personal data. }
    procedure SaveState(AOut: TStream); virtual;
    property Aborted: Boolean read FAbort;
    { Set before Execute: ScanLines gets APart.BaseLine. }
    property Numbered: Boolean read FNumbered write FNumbered;
  public
    constructor Create;
    destructor Destroy; override;
    { False when cancelled, or when the file could not be read to the end. What was merged
      until then is a contiguous stretch from the start of the file. }
    function Execute(const APath: string; ATerm: Byte; AMaxLine: Integer;
      AOnProgress: TBlockScanProgress): Boolean;
    { What is counted and with which options. Empty: totals are never kept. Change it when the
      rules of the count change. }
    function TotalsKey: string; virtual;
    { Undoes SaveState; texts are read again from AFile. ALines and AStop: what the totals
      cover. False or an exception: they do not fit, and the scanner did not change. }
    function LoadState(AIn, AFile: TStream; const ACounters: TArray<Int64>;
      const ALines, AStop: Int64): Boolean; virtual;
    { After LoadState: Execute reads only from the end of the last row on. }
    procedure Resume(const ARows: TArray<TBlockTotalsRow>);
    { Set before Execute: Rows and State are kept for the next scan. }
    property KeepState: Boolean read FKeepState write FKeepState;
    property Rows: TArray<TBlockTotalsRow> read FRows;
    { The rows before this one came from Resume. }
    property FirstNewRow: Integer read FFirstNewRow;
    { Right after the last line break of the file. 0: there is nothing to keep. }
    property StateOfs: Int64 read FStateOfs;
    property StateLines: Int64 read FStateLines;
    property State: TBytes read FState;
    property StartOfs: Int64 read FStartOfs;
    property Term: Byte read FTerm;
    property Lines: Int64 read FLines;
    { Execute gave False because of the file, not because it was asked to stop. }
    property Failed: Boolean read FFailed;
    { Bytes the file had when the scan started; only those are read. }
    property ScannedSize: Int64 read FSize;
    property CutLineNo: Int64 read FCutLineNo;
    property CutCount: Integer read FCutCount;
    { For tests: smaller blocks and a fixed number of threads. 0 = default. }
    property BlockBytes: Integer read FBlockBytes write FBlockBytes;
    property ThreadCount: Integer read FThreadCount write FThreadCount;
  end;

  { ASCII case-insensitive byte search (Horspool). }
  TFoldedBytes = record
  private
    FBytes: RawByteString;
    FLen: Integer;
    FShift: array[0..255] of Integer;
  public
    procedure Init(const ABytes: RawByteString);
    function Find(P: PAnsiChar; AFrom, ALen: Integer): Integer;
    property Len: Integer read FLen;
  end;

  TBlockHitLine = record
    LineNo: Int64;
    Text: string;
    { The line in the file. }
    Ofs: Int64;
    Len: Integer;
  end;

  TNeedlePart = class(TBlockPart)
  public
    Hits: array of Int64;
    Nos: array of Int64;
    NoCount: Integer;
    Samples: array of TBlockHitLine;
    SampleCount: Integer;
  end;

  TBlockNeedle = record
    Text: string;
    { Bytes that every matching line holds. Empty: every line is tested. }
    Probe: TFoldedBytes;
    { The probe alone decides; LineMatches is not called. }
    ProbeDecides: Boolean;
    { Cannot be in any line. }
    Impossible: Boolean;
  end;

  { Counts the lines that contain each needle. Line numbers and samples: first needle only. }
  TNeedleScanner = class(TBlockLineScanner)
  private
    procedure ScanNeedle(AIdx: Integer; P: PAnsiChar; ALen: Integer; APart: TNeedlePart);
  protected
    FEnc: string;
    FNeedles: array of TBlockNeedle;
    FHits: array of Int64;
    FNos: array of Int64;
    FNoCount: Integer;
    FSamples: array of TBlockHitLine;
    FSampleCount: Integer;
    FMaxNos, FMaxSamples: Integer;
    FTested: Boolean;
    function TotalCounters: TArray<Int64>; override;
    procedure SaveState(AOut: TStream); override;
    function NewPart: TBlockPart; override;
    procedure ScanLines(P: PAnsiChar; ALen: Integer; APart: TBlockPart); override;
    procedure MergePart(APart: TBlockPart; ABaseLine: Int64); override;
    { ALine: one line without its terminator, trailing CR kept. Runs on worker threads. }
    function LineMatches(const ALine: AnsiString; AIdx: Integer): Boolean; virtual;
    function SampleText(const ALine: AnsiString; out AText: string): Boolean; virtual;
  public
    constructor Create(const AEnc: string);
    { Same rule as the sequential count: case-insensitive substring of the raw line. }
    procedure AddContains(const ANeedles: array of string);
    { LineMatches decides; only lines that may match reach it. }
    procedure AddTested(const ANeedle: string; ACaseSensitive: Boolean);
    { Empty with AddTested: only the class that decides knows its options. }
    function TotalsKey: string; override;
    function LoadState(AIn, AFile: TStream; const ACounters: TArray<Int64>;
      const ALines, AStop: Int64): Boolean; override;
    function HitCount(AIdx: Integer): Int64;
    property MaxLineNos: Integer read FMaxNos write FMaxNos;
    property MaxSamples: Integer read FMaxSamples write FMaxSamples;
    property LineNoCount: Integer read FNoCount;
    function LineNo(AIdx: Integer): Int64;
    property SampleCount: Integer read FSampleCount;
    function Sample(AIdx: Integer): TBlockHitLine;
  end;

var
  { Block size used when BlockBytes is not set. Only tests change it. }
  BlockScanDefaultBytes: Integer = BLOCK_SCAN_BYTES;
  { Bytes in one row of totals. Only tests change it. }
  BlockTotalsRowBytes: Int64 = 64 * 1024 * 1024;

function BlockCountByte(P: PAnsiChar; ALen: Integer; AByte: Byte): Integer;
{ 0-based position from AFrom on, or -1. }
function BlockFindByte(P: PAnsiChar; AFrom, ALen: Integer; AByte: Byte): Integer;

{ For SaveState and LoadState. The readers raise when the value is not there or is out of range. }
procedure TotalsPut(AOut: TStream; const AValue: Int64);
function TotalsGet(AIn: TStream; const AMin, AMax: Int64): Int64;
function TotalsFileBytes(AFile: TStream; const AOfs: Int64; ALen: Integer): RawByteString;

implementation

uses
  Math, uTextEncoding;

{$Q-}{$R-}

const
  BYTES_01 = UInt64($0101010101010101);
  BYTES_7F = UInt64($7F7F7F7F7F7F7F7F);

type
  PWord64 = ^UInt64;

  TBlockWorker = class(TThread)
  private
    FScanner: TBlockLineScanner;
  protected
    procedure Execute; override;
  public
    constructor Create(AScanner: TBlockLineScanner);
  end;

var
  GFold: array[0..255] of Byte;

procedure InitFold;
var
  I: Integer;
begin
  for I := 0 to 255 do
    if (I >= 65) and (I <= 90) then
      GFold[I] := I + 32
    else
      GFold[I] := I;
end;

{ Eight bytes at a time: a zero byte of X marks AByte. }
function BlockCountByte(P: PAnsiChar; ALen: Integer; AByte: Byte): Integer;
var
  Q, E: PAnsiChar;
  Pat, X, Acc: UInt64;
  N: Integer;
begin
  Result := 0;
  if ALen <= 0 then Exit;
  Q := P;
  E := P + ALen;
  Pat := BYTES_01 * AByte;
  while E - Q >= 8 do
  begin
    Acc := 0;
    N := (E - Q) div 8;
    if N > 255 then
      N := 255;
    while N > 0 do
    begin
      X := PWord64(Q)^ xor Pat;
      X := not (((X and BYTES_7F) + BYTES_7F) or X or BYTES_7F);
      Inc(Acc, X shr 7);
      Inc(Q, 8);
      Dec(N);
    end;
    Acc := (Acc and UInt64($00FF00FF00FF00FF)) + ((Acc shr 8) and UInt64($00FF00FF00FF00FF));
    Inc(Result, Integer((Acc * UInt64($0001000100010001)) shr 48));
  end;
  while Q < E do
  begin
    if Byte(Q^) = AByte then
      Inc(Result);
    Inc(Q);
  end;
end;

function BlockFindByte(P: PAnsiChar; AFrom, ALen: Integer; AByte: Byte): Integer;
var
  Q, E: PAnsiChar;
  Pat, X: UInt64;
begin
  Result := -1;
  if AFrom >= ALen then Exit;
  Q := P + AFrom;
  E := P + ALen;
  Pat := BYTES_01 * AByte;
  while E - Q >= 8 do
  begin
    X := PWord64(Q)^ xor Pat;
    if ((X - BYTES_01) and not X and (BYTES_01 shl 7)) <> 0 then
      Break;
    Inc(Q, 8);
  end;
  while Q < E do
  begin
    if Byte(Q^) = AByte then
      Exit(Integer(Q - P));
    Inc(Q);
  end;
end;

procedure TotalsPut(AOut: TStream; const AValue: Int64);
begin
  AOut.WriteBuffer(AValue, SizeOf(AValue));
end;

function TotalsGet(AIn: TStream; const AMin, AMax: Int64): Int64;
begin
  AIn.ReadBuffer(Result, SizeOf(Result));
  if (Result < AMin) or (Result > AMax) then
    raise EReadError.Create('Saved totals out of range');
end;

function TotalsFileBytes(AFile: TStream; const AOfs: Int64; ALen: Integer): RawByteString;
begin
  SetLength(Result, ALen);
  if ALen = 0 then Exit;
  AFile.Position := AOfs;
  AFile.ReadBuffer(Result[1], ALen);
end;

{ TFoldedBytes }

procedure TFoldedBytes.Init(const ABytes: RawByteString);
var
  I, S: Integer;
  B: Byte;
begin
  FLen := Length(ABytes);
  FBytes := ABytes;
  UniqueString(AnsiString(FBytes));
  for I := 1 to FLen do
    FBytes[I] := AnsiChar(GFold[Byte(FBytes[I])]);
  for I := 0 to 255 do
    FShift[I] := FLen;
  for I := 1 to FLen - 1 do
  begin
    B := Byte(FBytes[I]);
    S := FLen - I;
    FShift[B] := S;
    if (B >= 97) and (B <= 122) then
      FShift[B - 32] := S;
  end;
end;

function TFoldedBytes.Find(P: PAnsiChar; AFrom, ALen: Integer): Integer;
var
  N: PAnsiChar;
  At, Lim, J, L: Integer;
  B, LastB: Byte;
begin
  Result := -1;
  L := FLen - 1;
  if L < 0 then Exit;
  N := PAnsiChar(FBytes);
  LastB := Byte(N[L]);
  At := AFrom;
  Lim := ALen - FLen;
  while At <= Lim do
  begin
    B := Byte(P[At + L]);
    if GFold[B] = LastB then
    begin
      J := 0;
      while (J < L) and (GFold[Byte(P[At + J])] = Byte(N[J])) do
        Inc(J);
      if J >= L then
        Exit(At);
    end;
    Inc(At, FShift[B]);
  end;
end;

{ TBlockWorker }

constructor TBlockWorker.Create(AScanner: TBlockLineScanner);
begin
  FScanner := AScanner;
  inherited Create(False);
end;

procedure TBlockWorker.Execute;
begin
  FScanner.Work;
end;

{ TBlockLineScanner }

constructor TBlockLineScanner.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor TBlockLineScanner.Destroy;
begin
  FLock.Free;
  inherited;
end;

function TBlockLineScanner.MergedPercent: Integer;
var
  Done: Int64;
begin
  FLock.Enter;
  try
    Done := FMergedBytes;
  finally
    FLock.Leave;
  end;
  if FSize > FStartOfs then
    Result := Integer((Done * 100) div (FSize - FStartOfs))
  else
    Result := 100;
end;

procedure TBlockLineScanner.AddCarry(P: PAnsiChar; ALen: Integer);
var
  Cap: Int64;
begin
  if ALen <= 0 then Exit;
  if ALen > FMaxLine - FCarryLen then
  begin
    ALen := FMaxLine - FCarryLen;
    FCarryCut := True;
  end;
  if ALen <= 0 then Exit;
  { One spare byte for the terminator. }
  if FCarryLen + ALen + 1 > Length(FCarry) then
  begin
    Cap := Length(FCarry);
    if Cap < 8192 then
      Cap := 8192;
    while Cap < Int64(FCarryLen) + ALen + 1 do
      Cap := Cap * 2;
    if Cap > Int64(FMaxLine) + 1 then
      Cap := Int64(FMaxLine) + 1;
    SetLength(FCarry, Integer(Cap));
  end;
  Move(P^, FCarry[FCarryLen + 1], ALen);
  Inc(FCarryLen, ALen);
end;

{ The line that crossed one or more block borders is complete. False: the scan was told to
  stop meanwhile, so the line may be half scanned and nothing from it on is merged. }
function TBlockLineScanner.CloseCarry(ATerminated: Boolean): Boolean;
var
  Part: TBlockPart;
begin
  Result := False;
  if FCarryCut then
  begin
    if FCutCount = 0 then
      FCutLineNo := FLines + 1;
    Inc(FCutCount);
  end;
  if ATerminated then
  begin
    if Length(FCarry) < FCarryLen + 1 then
      SetLength(FCarry, 8192);
    Inc(FCarryLen);
    FCarry[FCarryLen] := AnsiChar(FTerm);
  end;
  Part := NewPart;
  try
    Part.Carry := True;
    Part.BaseLine := FLines;
    Part.BaseOfs := FCarryOfs;
    Part.Lines := 1;
    Part.AtStart := FLines = 0;
    ScanLines(PAnsiChar(FCarry), FCarryLen, Part);
    if FAbort then Exit;
    MergePart(Part, FLines);
  finally
    Part.Free;
  end;
  Inc(FLines);
  FCarryLen := 0;
  FCarryCut := False;
  Result := True;
end;

function TBlockLineScanner.TotalsKey: string;
begin
  Result := '';
end;

function TBlockLineScanner.TotalCounters: TArray<Int64>;
begin
  Result := nil;
end;

procedure TBlockLineScanner.SaveState(AOut: TStream);
begin
end;

function TBlockLineScanner.LoadState(AIn, AFile: TStream; const ACounters: TArray<Int64>;
  const ALines, AStop: Int64): Boolean;
begin
  Result := False;
end;

procedure TBlockLineScanner.Resume(const ARows: TArray<TBlockTotalsRow>);
var
  I, K, N: Integer;
begin
  N := Length(ARows);
  if N = 0 then Exit;
  FRows := Copy(ARows);
  FStartOfs := ARows[N - 1].Stop;
  { A short last row is counted on, or a log read every minute would get a row each time. }
  FRowFrom := 0;
  if N > 1 then
    FRowFrom := ARows[N - 2].Stop;
  if FStartOfs - FRowFrom < BlockTotalsRowBytes then
    SetLength(FRows, N - 1)
  else
    FRowFrom := FStartOfs;
  FFirstNewRow := Length(FRows);
  FStartLines := 0;
  FRowLines := 0;
  SetLength(FRowCounters, Length(ARows[0].Counters));
  for I := 0 to N - 1 do
  begin
    Inc(FStartLines, ARows[I].Lines);
    if I >= Length(FRows) then Continue;
    Inc(FRowLines, ARows[I].Lines);
    for K := 0 to High(FRowCounters) do
      Inc(FRowCounters[K], ARows[I].Counters[K]);
  end;
end;

{ In file order: everything before AStop was merged, except a line that is still open. }
procedure TBlockLineScanner.CloseRow(const AStop: Int64);
var
  Row: TBlockTotalsRow;
  Now: TArray<Int64>;
  I: Integer;
begin
  Now := TotalCounters;
  if Length(FRowCounters) < Length(Now) then
    SetLength(FRowCounters, Length(Now));
  Row.Stop := AStop;
  Row.Lines := FLines - FRowLines;
  Row.Hash := 0;
  SetLength(Row.Counters, Length(Now));
  for I := 0 to High(Now) do
    Row.Counters[I] := Now[I] - FRowCounters[I];
  FRows := FRows + [Row];
  FRowFrom := AStop;
  FRowLines := FLines;
  FRowCounters := Now;
end;

{ Everything was merged but the last line, when it has no line break. }
procedure TBlockLineScanner.TakeState;
var
  Mem: TBytesStream;
  N: Integer;
begin
  FStateOfs := FSize - FCarryLen;
  FStateLines := FLines;
  { Rows that end inside the open line: no line ended after its start. }
  N := Length(FRows);
  while (N > 1) and (FRows[N - 2].Stop >= FStateOfs) do
    Dec(N);
  if (N = 1) and (FStateOfs = 0) then
    N := 0;
  SetLength(FRows, N);
  if FStateOfs = 0 then Exit;
  if (N > 0) and (FRows[N - 1].Stop >= FStateOfs) then
    FRows[N - 1].Stop := FStateOfs
  else
    CloseRow(FStateOfs);
  Mem := TBytesStream.Create;
  try
    SaveState(Mem);
    FState := Copy(Mem.Bytes, 0, Mem.Size);
  finally
    Mem.Free;
  end;
end;

procedure TBlockLineScanner.StopScan;
begin
  FAbort := True;
end;

{ The line breaks of each block are counted right after it is read, long before its lines
  are scanned, so this wait is short. }
function TBlockLineScanner.BlockBase(AIdx: Int64; ATerms: Integer): Int64;
var
  N, Spins: Integer;
begin
  N := Length(FTerms);
  FLock.Enter;
  try
    FTerms[AIdx mod N] := ATerms;
    while FTerms[FTermsAt mod N] >= 0 do
    begin
      FBases[FTermsAt mod N] := FTermsSum;
      Inc(FTermsSum, FTerms[FTermsAt mod N]);
      FTerms[FTermsAt mod N] := -1;
      TInterlocked.Increment(FTermsAt);
    end;
  finally
    FLock.Leave;
  end;
  Spins := 0;
  while (not FAbort) and (TInterlocked.Read(FTermsAt) <= AIdx) do
  begin
    if Spins < 200 then
      Sleep(0)
    else
      Sleep(1);
    Inc(Spins);
  end;
  Result := FBases[AIdx mod N];
end;

function TBlockLineScanner.WaitTurn(APart: TBlockPart): Boolean;
var
  Spins: Integer;
begin
  if APart.Carry or APart.FHeadDone then
    Exit(not FAbort);
  Spins := 0;
  while (not FAbort) and (TInterlocked.Read(FMerged) < APart.FIndex) do
  begin
    if Spins < 200 then
      Sleep(0)
    else
      Sleep(1);
    Inc(Spins);
  end;
  if FAbort then
    Exit(False);
  FLock.Enter;
  try
    AddCarry(PAnsiChar(APart.FHead), Length(APart.FHead));
    Result := CloseCarry(True) and not FAbort;
    APart.FHeadDone := True;
  finally
    FLock.Leave;
  end;
end;

{ Inside FLock, in file order. }
procedure TBlockLineScanner.MergeSlot(var ASlot: TBlockSlot);
var
  HeadDone: Boolean;
  Stop: Int64;
begin
  Stop := FStartOfs + FMergedBytes + ASlot.Bytes;
  HeadDone := (ASlot.Part <> nil) and ASlot.Part.FHeadDone;
  if not HeadDone then
    AddCarry(PAnsiChar(ASlot.Head), Length(ASlot.Head));
  if ASlot.HasTerm then
  begin
    if not HeadDone and not CloseCarry(True) then Exit;
    if ASlot.Part <> nil then
    begin
      MergePart(ASlot.Part, FLines);
      Inc(FLines, ASlot.Part.Lines);
    end;
    FCarryOfs := Stop - Length(ASlot.Tail);
    AddCarry(PAnsiChar(ASlot.Tail), Length(ASlot.Tail));
  end;
  Inc(FMergedBytes, ASlot.Bytes);
  if FKeepState and (Stop - FRowFrom >= BlockTotalsRowBytes) then
    CloseRow(Stop);
  FreeAndNil(ASlot.Part);
  ASlot.Head := '';
  ASlot.Tail := '';
  ASlot.Ready := False;
end;

procedure TBlockLineScanner.Work;
var
  F: TFileStream;
  Buf: PAnsiChar;
  Idx, Ofs: Int64;
  Want, Got, N, First, Last, Spins: Integer;
  Base: Int64;
  Slot: TBlockSlot;
begin
  F := nil;
  Buf := nil;
  Slot.Part := nil;
  try
    try
      GetMem(Buf, FBlockBytes);
      F := TFileStream.Create(FPath, fmOpenRead or fmShareDenyNone);
      while not FAbort do
      begin
        Idx := TInterlocked.Increment(FNext) - 1;
        if Idx >= FBlockCount then Break;
        Spins := 0;
        { Do not run far ahead of a slow block: its slot would still be in use. }
        while (not FAbort) and (Idx - TInterlocked.Read(FMerged) >= Length(FSlots)) do
        begin
          { Sleep(1) can take 15 ms; give the processor away first. }
          if Spins < 200 then
            Sleep(0)
          else
            Sleep(1);
          Inc(Spins);
        end;
        if FAbort then Break;

        Ofs := FStartOfs + Idx * FBlockBytes;
        Want := FBlockBytes;
        if FSize - Ofs < Want then
          Want := Integer(FSize - Ofs);
        F.Position := Ofs;
        Got := 0;
        while Got < Want do
        begin
          N := F.Read(Buf[Got], Want - Got);
          if N <= 0 then
            raise EReadError.Create('The file changed while it was being read');
          Inc(Got, N);
        end;

        Slot.Bytes := Got;
        Slot.Head := '';
        Slot.Tail := '';
        First := BlockFindByte(Buf, 0, Got, FTerm);
        Slot.HasTerm := First >= 0;
        Base := 0;
        if FNumbered then
        begin
          if First < 0 then
            BlockBase(Idx, 0)
          else
            Base := BlockBase(Idx, BlockCountByte(Buf + First, Got - First, FTerm));
          if FAbort then Break;
        end;
        if First < 0 then
          SetString(Slot.Head, Buf, Got)
        else
        begin
          SetString(Slot.Head, Buf, First);
          Last := Got - 1;
          while Byte(Buf[Last]) <> FTerm do
            Dec(Last);
          SetString(Slot.Tail, Buf + Last + 1, Got - Last - 1);
          if Last > First then
          begin
            Slot.Part := NewPart;
            Slot.Part.FIndex := Idx;
            Slot.Part.FHead := Slot.Head;
            Slot.Part.BaseLine := Base + 1;
            Slot.Part.BaseOfs := Ofs + First + 1;
            Slot.Part.Lines := BlockCountByte(Buf + First + 1, Last - First, FTerm);
            ScanLines(Buf + First + 1, Last - First, Slot.Part);
          end;
        end;

        { A part left half done by an abort must not be merged. }
        if FAbort then Break;
        FLock.Enter;
        try
          Slot.Ready := True;
          FSlots[Idx mod Length(FSlots)] := Slot;
          Slot.Part := nil;
          while (not FAbort) and (FMerged < FBlockCount) and
            FSlots[FMerged mod Length(FSlots)].Ready do
          begin
            MergeSlot(FSlots[FMerged mod Length(FSlots)]);
            TInterlocked.Increment(FMerged);
          end;
        finally
          FLock.Leave;
        end;
      end;
    except
      FFailed := True;
      FAbort := True;
    end;
  finally
    Slot.Part.Free;
    F.Free;
    if Buf <> nil then
      FreeMem(Buf);
  end;
end;

function TBlockLineScanner.Execute(const APath: string; ATerm: Byte; AMaxLine: Integer;
  AOnProgress: TBlockScanProgress): Boolean;
var
  F: TFileStream;
  Workers: array of TBlockWorker;
  Handles: array of THandle;
  I, N: Integer;
  Cancel: Boolean;

  procedure Poll(APercent: Integer);
  begin
    if Cancel or not Assigned(AOnProgress) then Exit;
    AOnProgress(APercent, Cancel);
    if Cancel then
      FAbort := True;
  end;

begin
  FPath := APath;
  FTerm := ATerm;
  FMaxLine := AMaxLine;
  if FBlockBytes <= 0 then
    FBlockBytes := BlockScanDefaultBytes;
  FNext := 0;
  FMerged := 0;
  FMergedBytes := 0;
  FLines := FStartLines;
  FCarryOfs := FStartOfs;
  FStateOfs := 0;
  FStateLines := 0;
  FState := nil;
  FCarry := '';
  FCarryLen := 0;
  FCarryCut := False;
  FCutLineNo := 0;
  FCutCount := 0;
  FAbort := False;
  FFailed := False;
  Cancel := False;
  try
    F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
    try
      FSize := F.Size;
    finally
      F.Free;
    end;
  except
    FSize := 0;
    FFailed := True;
    Exit(False);
  end;
  if FSize < FStartOfs then
  begin
    FFailed := True;
    Exit(False);
  end;
  FBlockCount := (FSize - FStartOfs + FBlockBytes - 1) div FBlockBytes;

  N := FThreadCount;
  if N <= 0 then
    N := CPUCount;
  if N > BLOCK_SCAN_MAX_THREADS then
    N := BLOCK_SCAN_MAX_THREADS;
  if N > FBlockCount then
    N := Integer(FBlockCount);
  if N < 1 then
    N := 1;
  SetLength(FSlots, N * 2);
  FTermsAt := 0;
  FTermsSum := FStartLines;
  SetLength(FTerms, N * 2 + 1);
  SetLength(FBases, N * 2 + 1);
  for I := 0 to High(FTerms) do
    FTerms[I] := -1;
  try
    Poll(0);
    if not FAbort then
    begin
      { More than one block always runs apart, so that progress and cancel are polled. }
      if FBlockCount <= 1 then
        Work
      else
      begin
        SetLength(Workers, N);
        SetLength(Handles, N);
        try
          try
            for I := 0 to N - 1 do
            begin
              Workers[I] := TBlockWorker.Create(Self);
              Handles[I] := Workers[I].Handle;
            end;
            while WaitForMultipleObjects(N, @Handles[0], True, 50) = WAIT_TIMEOUT do
              Poll(MergedPercent);
          except
            { Never leave with a thread still using this object. }
            FAbort := True;
            raise;
          end;
        finally
          for I := 0 to N - 1 do
            if Workers[I] <> nil then
            begin
              WaitForSingleObject(Workers[I].Handle, INFINITE);
              Workers[I].Free;
            end;
        end;
      end;
    end;
    if FKeepState and (not FAbort) and (FCutCount = 0) and not FCarryCut then
      TakeState;
    if (not FAbort) and (FCarryLen > 0) then
      CloseCarry(False);
    if not FAbort then
      Poll(100);
    Result := not (FAbort or FFailed);
  finally
    for I := 0 to High(FSlots) do
      FreeAndNil(FSlots[I].Part);
    FSlots := nil;
    FCarry := '';
  end;
end;

{ TNeedleScanner }

constructor TNeedleScanner.Create(const AEnc: string);
begin
  inherited Create;
  FEnc := AEnc;
end;

{ Longest ASCII run of the needle, in file bytes. Every line that matches holds these bytes
  (ASCII case aside). Without case, I, K and S are left out: the letters U+0131, U+212A and
  U+017F also fold to them. UTF-32 is not worth a probe. }
function ProbeBytes(const ANeedle, AEnc: string; ACaseSensitive: Boolean): RawByteString;
var
  I, Start, Best, BestLen: Integer;

  function Usable(C: Char): Boolean;
  begin
    Result := (Ord(C) >= 32) and (Ord(C) < 127);
    if Result and not ACaseSensitive then
      Result := not CharInSet(C, ['i', 'I', 'k', 'K', 's', 'S']);
  end;

begin
  Result := '';
  if IsUtf32LEEncoding(AEnc) or IsUtf32BEEncoding(AEnc) then Exit;
  Best := 0;
  BestLen := 0;
  I := 1;
  while I <= Length(ANeedle) do
  begin
    Start := I;
    while (I <= Length(ANeedle)) and Usable(ANeedle[I]) do
      Inc(I);
    if I - Start > BestLen then
    begin
      Best := Start;
      BestLen := I - Start;
    end;
    Inc(I);
  end;
  if BestLen > 0 then
    Result := UnicodeTextToFileBytes(Copy(ANeedle, Best, BestLen), AEnc);
end;

procedure TNeedleScanner.AddContains(const ANeedles: array of string);
var
  I, N: Integer;
  Wide: Boolean;
  Raw: RawByteString;
begin
  { One needle that needs a Unicode compare makes all of them use it, as before. }
  Wide := False;
  for I := 0 to High(ANeedles) do
    if EncodingNeedsWideCompare(FEnc, ANeedles[I]) then
      Wide := True;
  N := Length(FNeedles);
  SetLength(FNeedles, N + Length(ANeedles));
  SetLength(FHits, Length(FNeedles));
  for I := 0 to High(ANeedles) do
    with FNeedles[N + I] do
    begin
      Text := ANeedles[I];
      Raw := UnicodeTextToFileBytes(ANeedles[I], FEnc);
      ProbeDecides := not Wide;
      Impossible := Raw = '';
      if Wide then
        Raw := ProbeBytes(ANeedles[I], FEnc, False);
      Probe.Init(Raw);
    end;
end;

procedure TNeedleScanner.AddTested(const ANeedle: string; ACaseSensitive: Boolean);
var
  N: Integer;
begin
  FTested := True;
  N := Length(FNeedles);
  SetLength(FNeedles, N + 1);
  SetLength(FHits, N + 1);
  FNeedles[N].Text := ANeedle;
  FNeedles[N].ProbeDecides := False;
  FNeedles[N].Impossible := ANeedle = '';
  FNeedles[N].Probe.Init(ProbeBytes(ANeedle, FEnc, ACaseSensitive));
end;

function TNeedleScanner.TotalsKey: string;
var
  I: Integer;
begin
  if FTested or (Length(FNeedles) = 0) then Exit('');
  { One needle may change how all of them are compared: the whole list is one count. }
  Result := 'text1|' + FEnc;
  for I := 0 to High(FNeedles) do
    Result := Result + '|' + IntToStr(Length(FNeedles[I].Text)) + ':' + FNeedles[I].Text;
end;

function TNeedleScanner.TotalCounters: TArray<Int64>;
var
  I: Integer;
begin
  SetLength(Result, Length(FHits));
  for I := 0 to High(FHits) do
    Result[I] := FHits[I];
end;

procedure TNeedleScanner.SaveState(AOut: TStream);
var
  I: Integer;
begin
  TotalsPut(AOut, FMaxNos);
  TotalsPut(AOut, FNoCount);
  for I := 0 to FNoCount - 1 do
    TotalsPut(AOut, FNos[I]);
  TotalsPut(AOut, FMaxSamples);
  TotalsPut(AOut, FSampleCount);
  for I := 0 to FSampleCount - 1 do
  begin
    TotalsPut(AOut, FSamples[I].LineNo);
    TotalsPut(AOut, FSamples[I].Ofs);
    TotalsPut(AOut, FSamples[I].Len);
  end;
end;

function TNeedleScanner.LoadState(AIn, AFile: TStream; const ACounters: TArray<Int64>;
  const ALines, AStop: Int64): Boolean;
const
  MAX_KEPT = 100000;
  MAX_TEXT = 64 * 1024 * 1024;
var
  I, NoMax, NoCount, SampleMax, SampleCount: Integer;
  Nos: array of Int64;
  Samples: array of TBlockHitLine;
  Total: Int64;

  { The list saved has what is asked now: it did not fill up, or it is long enough. }
  function Serves(ACount, AMax, AWanted: Integer): Boolean;
  begin
    Result := (AMax >= AWanted) or (ACount < AMax) or (ACounters[0] = 0);
  end;

begin
  Result := False;
  if (Length(ACounters) <> Length(FHits)) or (Length(FHits) = 0) then Exit;
  NoMax := TotalsGet(AIn, 0, MAX_KEPT);
  NoCount := TotalsGet(AIn, 0, NoMax);
  if not Serves(NoCount, NoMax, FMaxNos) then Exit;
  SetLength(Nos, Max(NoMax, FMaxNos));
  for I := 0 to NoCount - 1 do
    Nos[I] := TotalsGet(AIn, 1, ALines);
  SampleMax := TotalsGet(AIn, 0, MAX_KEPT);
  SampleCount := TotalsGet(AIn, 0, SampleMax);
  if not Serves(SampleCount, SampleMax, FMaxSamples) then Exit;
  SetLength(Samples, Max(SampleMax, FMaxSamples));
  Total := 0;
  for I := 0 to SampleCount - 1 do
  begin
    Samples[I].LineNo := TotalsGet(AIn, 1, ALines);
    Samples[I].Ofs := TotalsGet(AIn, 0, AStop);
    Samples[I].Len := TotalsGet(AIn, 0, AStop - Samples[I].Ofs);
    Inc(Total, Samples[I].Len);
    if Total > MAX_TEXT then Exit;
    if not SampleText(TotalsFileBytes(AFile, Samples[I].Ofs, Samples[I].Len), Samples[I].Text) then
      Exit;
  end;
  for I := 0 to High(FHits) do
    FHits[I] := ACounters[I];
  FMaxNos := Length(Nos);
  FNoCount := NoCount;
  SetLength(FNos, FMaxNos);
  for I := 0 to NoCount - 1 do
    FNos[I] := Nos[I];
  FMaxSamples := Length(Samples);
  FSampleCount := SampleCount;
  SetLength(FSamples, FMaxSamples);
  for I := 0 to SampleCount - 1 do
    FSamples[I] := Samples[I];
  Result := True;
end;

function TNeedleScanner.HitCount(AIdx: Integer): Int64;
begin
  Result := FHits[AIdx];
end;

function TNeedleScanner.LineNo(AIdx: Integer): Int64;
begin
  Result := FNos[AIdx];
end;

function TNeedleScanner.Sample(AIdx: Integer): TBlockHitLine;
begin
  Result := FSamples[AIdx];
end;

function TNeedleScanner.LineMatches(const ALine: AnsiString; AIdx: Integer): Boolean;
begin
  Result := UnicodeLineMatches(ALine, FNeedles[AIdx].Text, FEnc, False, False);
end;

function TNeedleScanner.SampleText(const ALine: AnsiString; out AText: string): Boolean;
begin
  AText := FileBytesToUnicodeText(ALine, FEnc);
  Result := True;
end;

function TNeedleScanner.NewPart: TBlockPart;
begin
  Result := TNeedlePart.Create;
  SetLength(TNeedlePart(Result).Hits, Length(FNeedles));
end;

procedure TNeedleScanner.ScanLines(P: PAnsiChar; ALen: Integer; APart: TBlockPart);
var
  I: Integer;
begin
  for I := 0 to High(FNeedles) do
    if not FNeedles[I].Impossible then
      ScanNeedle(I, P, ALen, TNeedlePart(APart));
end;

procedure TNeedleScanner.ScanNeedle(AIdx: Integer; P: PAnsiChar; ALen: Integer;
  APart: TNeedlePart);
var
  At, LineStart, LineEnd, Hit, CountedTo: Integer;
  No, Found: Int64;
  Line: AnsiString;
  Txt: string;
  Decides, HasProbe, WantNos, WantSamples: Boolean;
begin
  Decides := FNeedles[AIdx].ProbeDecides;
  HasProbe := FNeedles[AIdx].Probe.Len > 0;
  { Earlier parts are merged first: once they filled a list, this one has nothing to add. }
  WantNos := (AIdx = 0) and (FNoCount < FMaxNos);
  WantSamples := (AIdx = 0) and (FSampleCount < FMaxSamples);
  Found := 0;
  No := 0;
  CountedTo := 0;
  At := 0;
  while (At < ALen) and not Aborted do
  begin
    { At is always the first byte of a line. }
    if HasProbe then
    begin
      Hit := FNeedles[AIdx].Probe.Find(P, At, ALen);
      if Hit < 0 then Break;
      LineEnd := BlockFindByte(P, Hit, ALen, FTerm);
      if Decides and (LineEnd >= 0) and (LineEnd < Hit + FNeedles[AIdx].Probe.Len) then
      begin
        { The needle itself holds a line break: no single line has it. }
        At := LineEnd + 1;
        Continue;
      end;
    end
    else
    begin
      Hit := At;
      LineEnd := BlockFindByte(P, At, ALen, FTerm);
    end;
    if LineEnd < 0 then
      LineEnd := ALen;
    if (not Decides) or WantNos or WantSamples then
    begin
      LineStart := Hit;
      while (LineStart > At) and (Byte(P[LineStart - 1]) <> FTerm) do
        Dec(LineStart);
      if (not Decides) or WantSamples then
        SetString(Line, P + LineStart, LineEnd - LineStart);
      if (not Decides) and ((Line = '') or not LineMatches(Line, AIdx)) then
      begin
        At := LineEnd + 1;
        Continue;
      end;
      if WantNos or WantSamples then
      begin
        Inc(No, BlockCountByte(P + CountedTo, LineStart - CountedTo, FTerm));
        CountedTo := LineStart;
        if WantNos then
        begin
          if APart.NoCount >= Length(APart.Nos) then
            SetLength(APart.Nos, APart.NoCount * 2 + 16);
          APart.Nos[APart.NoCount] := No + 1;
          Inc(APart.NoCount);
          WantNos := APart.NoCount < FMaxNos;
        end;
        if WantSamples and SampleText(Line, Txt) then
        begin
          if APart.SampleCount >= Length(APart.Samples) then
            SetLength(APart.Samples, APart.SampleCount * 2 + 8);
          APart.Samples[APart.SampleCount].LineNo := No + 1;
          APart.Samples[APart.SampleCount].Text := Txt;
          APart.Samples[APart.SampleCount].Ofs := APart.BaseOfs + LineStart;
          APart.Samples[APart.SampleCount].Len := LineEnd - LineStart;
          Inc(APart.SampleCount);
          WantSamples := APart.SampleCount < FMaxSamples;
        end;
      end;
    end;
    Inc(Found);
    At := LineEnd + 1;
  end;
  Inc(APart.Hits[AIdx], Found);
end;

procedure TNeedleScanner.MergePart(APart: TBlockPart; ABaseLine: Int64);
var
  Part: TNeedlePart;
  I: Integer;
begin
  Part := TNeedlePart(APart);
  for I := 0 to High(FHits) do
    Inc(FHits[I], Part.Hits[I]);
  if Length(FNos) < FMaxNos then
    SetLength(FNos, FMaxNos);
  if Length(FSamples) < FMaxSamples then
    SetLength(FSamples, FMaxSamples);
  I := 0;
  while (I < Part.NoCount) and (FNoCount < FMaxNos) do
  begin
    FNos[FNoCount] := ABaseLine + Part.Nos[I];
    Inc(FNoCount);
    Inc(I);
  end;
  I := 0;
  while (I < Part.SampleCount) and (FSampleCount < FMaxSamples) do
  begin
    FSamples[FSampleCount] := Part.Samples[I];
    Inc(FSamples[FSampleCount].LineNo, ABaseLine);
    Inc(FSampleCount);
    Inc(I);
  end;
end;

initialization
  InitFold;

end.
