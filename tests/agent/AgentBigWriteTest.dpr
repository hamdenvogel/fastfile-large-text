program AgentBigWriteTest;

{ Accepted agent edits on files above the fast-edit limit (32 MB) and below it.
  Every written file is compared with a plain model of the same edits, and the line
  index left on disk is compared with one built from scratch.

  AgentBigWriteTest            the checks
  AgentBigWriteTest bench MB   times on a generated log of MB megabytes }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, Math, Generics.Collections, Generics.Defaults, ActiveX, PsAPI,
  UnConsts, UnUtils, uFastFilePaths, uFastLineEdit, uFileSessionHistory, uAgentTools, uAgentPatch;

type
  TLines = TArray<RawByteString>;

var
  Dir, Path: string;
  Checks, Failures: Integer;
  CancelNow: Boolean;
  LastApply: TAgentApplyResult;
  Interrupts: array[0..2] of Integer;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  Writeln('FAIL ', AName, '  ', AInfo);
end;

procedure SaveBytes(const AFile: string; const S: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AFile, fmCreate);
  try
    if S <> '' then F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

function LoadBytes(const AFile: string): RawByteString;
var
  F: TFileStream;
begin
  F := TFileStream.Create(AFile, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Result <> '' then F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ Line starts, 1-based offsets, as the reader indexes them: one more than the terminators. }
function LineStarts(const S: RawByteString): TArray<Int64>;
var
  I, N: Integer;
begin
  SetLength(Result, 1024);
  Result[0] := 1;
  N := 1;
  for I := 1 to Length(S) do
    if S[I] = #10 then
    begin
      if N = Length(Result) then SetLength(Result, N * 2);
      Result[N] := I + 1;
      Inc(N);
    end;
  SetLength(Result, N);
end;

procedure DropIndex;
begin
  SysUtils.DeleteFile(FastFileExeDirPath(TEMP_CKPT_FILE));
  SysUtils.DeleteFile(FastFileExeDirPath(TEMPFILE));
  SysUtils.DeleteFile(LineIndexCachePath);
end;

procedure WriteIndex(const AStarts: TArray<Int64>; AShift: Int64 = 0);
var
  S: AnsiString;
  I: Integer;
  Sz: Int64;
  Wt: TFileTime;
begin
  S := '';
  I := 0;
  while I <= High(AStarts) do
  begin
    S := S + AnsiString(Format('%18d', [AStarts[I] + IfThen(I > 0, AShift, 0)])) + #13#10;
    Inc(I, CKPT_INTERVAL);
  end;
  SaveBytes(FastFileExeDirPath(TEMP_CKPT_FILE), S);
  GetFileSizeAndWriteTime(Path, Sz, Wt);
  SaveLineIndexCache(Path, Sz, Length(AStarts), Wt);
end;

procedure CheckIndex(const AName: string; const AContent: RawByteString);
var
  Starts: TArray<Int64>;
  Raw: RawByteString;
  Sz, Lines: Int64;
  Wt: TFileTime;
  K: Integer;
begin
  Starts := LineStarts(AContent);
  GetFileSizeAndWriteTime(Path, Sz, Wt);
  Check(AName + ': index meta', ReadLineIndexMetaFile(LineIndexCachePath, Path, Sz, Wt, Lines));
  Check(AName + ': index lines', Lines = Length(Starts), Format('%d <> %d', [Lines, Length(Starts)]));
  Raw := LoadBytes(FastFileExeDirPath(TEMP_CKPT_FILE));
  Check(AName + ': index size', Length(Raw) = (1 + High(Starts) div CKPT_INTERVAL) * 20);
  for K := 0 to Length(Raw) div 20 - 1 do
    if StrToInt64Def(Trim(string(Copy(Raw, K * 20 + 1, 18))), -1) <> Starts[K * CKPT_INTERVAL] then
    begin
      Check(AName + ': index record ' + IntToStr(K), False);
      Exit;
    end;
end;

{ Content of ALines with LF, the last one with or without it. }
function Join(const ALines: TLines; AFinalEol: Boolean): RawByteString;
var
  I, Len, P: Integer;
begin
  Len := 0;
  for I := 0 to High(ALines) do Inc(Len, Length(ALines[I]) + 1);
  if not AFinalEol and (Len > 0) then Dec(Len);
  SetLength(Result, Len);
  P := 1;
  for I := 0 to High(ALines) do
  begin
    if ALines[I] <> '' then Move(ALines[I][1], Result[P], Length(ALines[I]));
    Inc(P, Length(ALines[I]));
    if P <= Len then
    begin
      Result[P] := #10;
      Inc(P);
    end;
  end;
end;

{ The edits applied line by line, in memory. An edit never adds the missing final line break;
  an insert always writes complete lines, past the end in the order of the lines asked for.
  A line that does not exist counts once, however many edits name it. }
function Model(const ALines: TLines; AFinalEol: Boolean; AEdits: TList<TAgentEdit>;
  out AApplied, AMissing: Int64): RawByteString;
var
  Ins, Rep: TDictionary<Int64, RawByteString>;
  Del: TDictionary<Int64, Boolean>;
  B: TBytesStream;
  E: TAgentEdit;
  SL: TStringList;
  I, K, Old, N: Int64;
  Pending: Boolean;
  T, One: RawByteString;
  Late: TArray<Int64>;
  Gone: TList<TPair<Int64, Int64>>;
  G: TPair<Int64, Int64>;

  procedure Put(const S: RawByteString);
  begin
    if S <> '' then B.WriteBuffer(S[1], Length(S));
  end;

  procedure AddIns(ALine: Int64; const S: RawByteString);
  var
    Prev: RawByteString;
  begin
    if not Ins.TryGetValue(ALine, Prev) then Prev := '';
    Ins.AddOrSetValue(ALine, Prev + S + #10);
  end;

  procedure Miss(AFrom, ATo: Int64);
  begin
    AFrom := Max(AFrom, N + 1);
    if ATo >= AFrom then Gone.Add(TPair<Int64, Int64>.Create(AFrom, ATo));
  end;

begin
  N := Length(ALines);
  AApplied := 0;
  AMissing := 0;
  Ins := TDictionary<Int64, RawByteString>.Create;
  Rep := TDictionary<Int64, RawByteString>.Create;
  Del := TDictionary<Int64, Boolean>.Create;
  B := TBytesStream.Create;
  Gone := TList<TPair<Int64, Int64>>.Create;
  try
    for E in AEdits do
    begin
      if E.Kind = aekDelete then
      begin
        for I := E.LineStart to Min(E.LineEnd, N) do Del.AddOrSetValue(I, True);
        Miss(E.LineStart, E.LineEnd);
        Continue;
      end;
      SL := AgentSplitLines(E.NewText);
      try
        if SL.Count = 0 then SL.Add('');
        if E.Kind = aekInsert then
        begin
          for K := 0 to SL.Count - 1 do AddIns(E.LineStart, RawByteString(SL[K]));
          Inc(AApplied, SL.Count);
          Continue;
        end;
        Old := E.LineEnd - E.LineStart + 1;
        for K := 0 to Max(Old, Int64(SL.Count)) - 1 do
          if K >= Old then
          begin
            AddIns(E.LineEnd + 1, RawByteString(SL[K]));
            Inc(AApplied);
          end
          else if E.LineStart + K > N then
            Miss(E.LineStart + K, E.LineStart + K)
          else if K < SL.Count then
          begin
            Rep.AddOrSetValue(E.LineStart + K, RawByteString(SL[K]));
            Inc(AApplied);
          end
          else
            Del.AddOrSetValue(E.LineStart + K, True);
      finally
        SL.Free;
      end;
    end;
    Inc(AApplied, Del.Count);
    Gone.Sort(TComparer<TPair<Int64, Int64>>.Construct(
      function(const L, R: TPair<Int64, Int64>): Integer
      begin
        Result := CompareValue(L.Key, R.Key);
      end));
    Old := 0;
    for G in Gone do
    begin
      Inc(AMissing, Max(Int64(0), G.Value - Max(Old, G.Key - 1)));
      Old := Max(Old, G.Value);
    end;
    { Inserts past the end, joined in line order at the line after the last one. }
    Late := Ins.Keys.ToArray;
    TArray.Sort<Int64>(Late);
    T := '';
    for I in Late do
      if I > N then
      begin
        T := T + Ins[I];
        Ins.Remove(I);
      end;
    if T <> '' then Ins.Add(N + 1, T);
    Pending := False;
    for I := 1 to N + 1 do
    begin
      if Ins.TryGetValue(I, T) then
      begin
        if Pending then Put(#10);
        Pending := False;
        Put(T);
      end;
      if (I > N) or Del.ContainsKey(I) then Continue;
      if not Rep.TryGetValue(I, One) then One := ALines[I - 1];
      Put(One);
      if (I = N) and not AFinalEol then Pending := True else Put(#10);
    end;
    SetLength(Result, B.Size);
    if B.Size > 0 then Move(B.Bytes[0], Result[1], B.Size);
  finally
    Gone.Free; B.Free; Del.Free; Rep.Free; Ins.Free;
  end;
end;

function Edit(AKind: TAgentEditKind; AFrom, ATo: Int64; const AText: string = ''): TAgentEdit;
begin
  Result := TAgentEdit.Create;
  Result.Kind := AKind;
  Result.Path := Path;
  Result.LineStart := AFrom;
  Result.LineEnd := ATo;
  Result.NewText := AText;
end;

function Apply(AEdits: TList<TAgentEdit>): Boolean;
begin
  Result := AgentApplyFileEdits(Path, ResolveWorkingLineIndexPath, AEdits, 0, 0,
    function: Boolean
    begin
      Result := CancelNow;
    end, LastApply);
end;

procedure FreeEdits(AEdits: TList<TAgentEdit>);
var
  E: TAgentEdit;
begin
  for E in AEdits do E.Free;
  AEdits.Clear;
end;

function BigLines(ACount, ALen: Integer): TLines;
var
  I: Integer;
begin
  SetLength(Result, ACount);
  for I := 0 to ACount - 1 do
  begin
    SetLength(Result[I], ALen + I mod 7);
    FillChar(Result[I][1], Length(Result[I]), Ord('a') + I mod 26);
    Move(PAnsiChar(AnsiString(Format('%.8d;', [I + 1])))^, Result[I][1], 9);
  end;
end;

procedure Explain(const ALines: TLines; AFinalEol: Boolean; AEdits: TList<TAgentEdit>);
const
  NAMES: array[TAgentEditKind] of string = ('replace', 'insert', 'delete', '', '');
var
  E: TAgentEdit;
begin
  Writeln(Format('  %d lines, final break %s', [Length(ALines), BoolToStr(AFinalEol, True)]));
  for E in AEdits do
    Writeln(Format('  %s %d..%d  %d chars "%s"', [NAMES[E.Kind], E.LineStart, E.LineEnd, Length(E.NewText),
      StringReplace(Copy(E.NewText, 1, 12), #10, '|', [rfReplaceAll])]));
end;

type
  TIndexState = (isNone, isGood, isWrongRecords, isOld);

procedure RunCase(const AName: string; const ALines: TLines; AFinalEol: Boolean;
  AEdits: TList<TAgentEdit>; AIndex: TIndexState; ABig: Boolean);
var
  Src, Want, Got: RawByteString;
  Applied, Missing: Int64;
  Ok: Boolean;
  SR: TSearchRec;
begin
  Src := Join(ALines, AFinalEol);
  Want := Model(ALines, AFinalEol, AEdits, Applied, Missing);
  SaveBytes(Path, Src);
  DropIndex;
  case AIndex of
    isGood: WriteIndex(LineStarts(Src));
    isWrongRecords: WriteIndex(LineStarts(Src), 3);
    isOld:
      begin
        WriteIndex(LineStarts(Src), Length(ALines[0]) + 1);
        SaveBytes(Path, Src + 'x');
        Sleep(20);
        SaveBytes(Path, Src);
      end;
  end;
  Ok := Apply(AEdits);
  Got := LoadBytes(Path);
  Check(AName + ': result', Ok or (LastApply.Applied = 0), LastApply.Err);
  Check(AName + ': content', Got = Want, Format('%d <> %d bytes  %s', [Length(Got), Length(Want), LastApply.Mode]));
  Check(AName + ': applied', LastApply.Applied = Applied, Format('%d <> %d', [LastApply.Applied, Applied]));
  Check(AName + ': missing', LastApply.Missing = Missing, Format('%d <> %d', [LastApply.Missing, Missing]));
  if (AIndex = isGood) and ABig and (Applied > 0) and LastApply.IndexReady then
    CheckIndex(AName, Got);
  if (AIndex = isGood) and ABig and (Applied > 0) then
    Check(AName + ': index kept', LastApply.IndexReady, LastApply.Mode);
  if (Got <> Want) or (LastApply.Missing <> Missing) then
    Explain(ALines, AFinalEol, AEdits);
  Check(AName + ': no temporary left', FindFirst(Dir + '~*.tmp', faAnyFile, SR) <> 0);
  SysUtils.FindClose(SR);
  Check(AName + ': no scratch left', FindFirst(Dir + 'ff_*.tmp', faAnyFile, SR) <> 0);
  SysUtils.FindClose(SR);
end;

procedure Fuzz(ABig: Boolean; ARounds: Integer);
var
  L: TLines;
  Edits: TList<TAgentEdit>;
  R, K, N, Cnt: Integer;
  A, B, Prev: Int64;
  Txt: string;
  St: TIndexState;
begin
  Edits := TList<TAgentEdit>.Create;
  try
    for R := 1 to ARounds do
    begin
      if ABig then
        L := BigLines(4000 + Random(2500), 8800)
      else
        L := BigLines(1 + Random(3000), 9 + Random(60));
      N := Length(L);
      Cnt := 1 + Random(6);
      Prev := 0;
      for K := 1 to Cnt do
      begin
        A := Prev + 1 + Random(Max(1, (N + 3) div Cnt));
        case Random(6) of
          0: Txt := StringOfChar('N', Random(40));
          1: Txt := 'one'#10'two'#10'three';
          2: Txt := '';
        else
          Txt := StringOfChar('Z', Random(9000));
        end;
        case Random(4) of
          0: begin Edits.Add(Edit(aekInsert, A, A, Txt)); B := A; end;
          1: begin B := A + Random(Max(1, N div Cnt)); Edits.Add(Edit(aekDelete, A, B)); end;
          2: begin B := A + Random(5); Edits.Add(Edit(aekReplace, A, B, Txt)); end;
        else
          { Same length: written in place. }
          B := A;
          if A <= N then Txt := StringOfChar('q', Length(L[A - 1]));
          Edits.Add(Edit(aekReplace, A, B, Txt));
        end;
        Prev := B;
        if Random(3) = 0 then Prev := Min(Prev + Random(N), N + 2);
      end;
      St := isGood;
      if R mod 4 = 0 then St := TIndexState(Random(4));
      RunCase(Format('fuzz big=%d round=%d', [Ord(ABig), R]), L, Random(3) > 0, Edits, St, ABig);
      FreeEdits(Edits);
    end;
  finally
    Edits.Free;
  end;
end;

procedure FixedCases;
var
  L: TLines;
  Edits: TList<TAgentEdit>;
  Src: RawByteString;
  Hist: string;
begin
  L := BigLines(6000, 8800);
  Edits := TList<TAgentEdit>.Create;
  try
    Edits.Add(Edit(aekDelete, 1500, 5500));
    Edits.Add(Edit(aekInsert, 3000, 3000, 'inside the deleted range'));
    RunCase('insert inside a deleted range', L, True, Edits, isGood, True);
    FreeEdits(Edits);

    Edits.Add(Edit(aekDelete, 2, 2000000000));
    RunCase('delete far past the end', L, True, Edits, isGood, True);
    Check('two billion lines in one operation', LastApply.Missing = 2000000000 - 6000);
    FreeEdits(Edits);

    Edits.Add(Edit(aekDelete, 1, 6000));
    RunCase('delete everything', L, True, Edits, isGood, False);
    FreeEdits(Edits);

    Edits.Add(Edit(aekReplace, 5990, 5990, 'short'));
    RunCase('near the end, good index', L, True, Edits, isGood, True);
    Check('only the end is written', Pos('fast-shift', LastApply.Mode) > 0, LastApply.Mode);
    RunCase('near the end, wrong records', L, True, Edits, isWrongRecords, True);
    RunCase('near the end, index of an older file', L, True, Edits, isOld, True);
    RunCase('near the end, no index', L, True, Edits, isNone, True);
    FreeEdits(Edits);

    Edits.Add(Edit(aekReplace, 2, 2, 'short'));
    RunCase('near the start', L, True, Edits, isGood, True);
    Check('temporary and swap', Pos('fast-rewrite', LastApply.Mode) > 0, LastApply.Mode);

    { Cancelled before anything is written. }
    Src := Join(L, True);
    SaveBytes(Path, Src);
    WriteIndex(LineStarts(Src));
    CancelNow := True;
    Check('cancelled', not Apply(Edits) and LastApply.Cancelled);
    CancelNow := False;
    Check('cancelled: file intact', LoadBytes(Path) = Src);
    CheckIndex('cancelled', Src);
    FreeEdits(Edits);

    Edits.Add(Edit(aekDelete, 10, 12));
    Edits.Add(Edit(aekDelete, 20, 20));
    SysUtils.DeleteFile(FFHistoryJournalPath(Path));
    RunCase('history', L, True, Edits, isGood, True);
    Hist := string(LoadBytes(FFHistoryJournalPath(Path)));
    Check('history: range', Pos('BDEL|10|3|', Hist) > 0);
    Check('history: single line keeps the text', Pos('DEL|20|00000020;', Hist) > 0);
    FreeEdits(Edits);
  finally
    Edits.Free;
  end;
end;

{ A failure or a cancel in the middle of the write: the file must come back whole. }
procedure Interrupted;
var
  Src: RawByteString;
  Id: TByHandleFileInformation;
  H: THandle;
  Mode, Way, At, Fired: Integer;
  Rng: TFastByteRanges;
  Res: TFastEditResult;
  Name: string;
  Raised: Boolean;
begin
  Src := Join(BigLines(20000, 8800), True);
  SetLength(Rng, 1);
  for Mode := 0 to 2 do
    for Way := 0 to 1 do
      for At := 1 to 3 do
      begin
        SaveBytes(Path, Src);
        WriteIndex(LineStarts(Src));
        case Mode of
          0: { same size } begin Rng[0].Start0 := 9; Rng[0].End0 := 109; Rng[0].Payload := StringOfChar(AnsiChar('k'), 100); end;
          1: { near the end } begin Rng[0].Start0 := Length(Src) * Int64(6) div 10; Rng[0].End0 := Rng[0].Start0; Rng[0].Payload := 'grow'; end;
        else
          Rng[0].Start0 := 9; Rng[0].End0 := 9; Rng[0].Payload := 'grow';
        end;
        H := CreateFile(PChar(Path), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
        GetFileInformationByHandle(H, Id);
        CloseHandle(H);
        Name := Format('interrupted mode=%d way=%d at=%d', [Mode, Way, At]);
        Fired := 0;
        Raised := False;
        try
          FastCommitRanges(Path, 10, Rng, 0, Id, Res,
            function: Boolean
            begin
              Result := (Way = 0) and (Fired >= At);
            end,
            procedure(const ADone, ATotal: Int64)
            begin
              Inc(Fired);
              if (Way = 1) and (Fired = At) then
                raise EInOutError.Create('simulated failure');
            end, nil);
        except
          Raised := True;
        end;
        if Raised then
          Check(Name, LoadBytes(Path) = Src)
        else
          Check(Name + ': written whole', Length(LoadBytes(Path)) = Res.SizeAfter);
        if Raised then Inc(Interrupts[Mode]);
      end;
  Check('failures were really simulated', (Interrupts[1] > 0) and (Interrupts[2] > 0),
    Format('%d %d %d', [Interrupts[0], Interrupts[1], Interrupts[2]]));
end;

procedure Bench(AMB: Integer);
var
  F: TFileStream;
  Idx: TFileStream;
  B: TStringBuilder;
  X: TBytes;
  I: Integer;
  Lines, Ofs, Sz: Int64;
  T: UInt64;
  Wt: TFileTime;
  Rec: AnsiString;
  Edits: TList<TAgentEdit>;

  procedure One(const AName: string; E: TAgentEdit; AKeepIndex: Boolean = True);
  var
    M: TProcessMemoryCounters;
  begin
    Edits.Add(E);
    if not AKeepIndex then DropIndex;
    T := GetTickCount64;
    Apply(Edits);
    T := GetTickCount64 - T;
    M.cb := SizeOf(M);
    GetProcessMemoryInfo(GetCurrentProcess, @M, SizeOf(M));
    Writeln(Format('%-44s %8d ms  index=%s  peak %d MB  %s %s', [AName, T,
      BoolToStr(LastApply.IndexReady, True), M.PeakWorkingSetSize div 1048576, LastApply.Mode, LastApply.Err]));
    Flush(Output);
    FreeEdits(Edits);
  end;

begin
  DropIndex;
  Edits := TList<TAgentEdit>.Create;
  B := TStringBuilder.Create;
  F := TFileStream.Create(Path, fmCreate);
  Idx := TFileStream.Create(FastFileExeDirPath(TEMP_CKPT_FILE), fmCreate);
  Lines := 0;
  Ofs := 1;
  try
    while F.Size < Int64(AMB) * 1048576 do
    begin
      for I := 1 to 64 * CKPT_INTERVAL do
      begin
        if Lines mod CKPT_INTERVAL = 0 then
        begin
          Rec := AnsiString(Format('%18d', [Ofs + B.Length])) + #13#10;
          Idx.WriteBuffer(Rec[1], 20);
        end;
        Inc(Lines);
        B.Append(Lines).Append(';2026-12-24 10:11:12;INFO;user').Append(Lines mod 9999)
          .Append(';processamento concluido no servidor principal'#10);
      end;
      X := TEncoding.ASCII.GetBytes(B.ToString);
      F.WriteBuffer(X[0], Length(X));
      Inc(Ofs, Length(X));
      B.Clear;
    end;
    { The start of the empty line after the last break is a checkpoint too. }
    Rec := AnsiString(Format('%18d', [Ofs])) + #13#10;
    Idx.WriteBuffer(Rec[1], 20);
  finally
    Idx.Free; F.Free; B.Free;
  end;
  GetFileSizeAndWriteTime(Path, Sz, Wt);
  SaveLineIndexCache(Path, Sz, Lines + 1, Wt);
  Writeln(Format('%d MB, %d lines', [Sz div 1048576, Lines]));
  try
    One('same length, last line', Edit(aekReplace, Lines, Lines, StringOfChar('x', Length(IntToStr(Lines)) +
      Length(';2026-12-24 10:11:12;INFO;user' + IntToStr(Lines mod 9999) + ';processamento concluido no servidor principal'))));
    One('longer, 1000 lines before the end', Edit(aekReplace, Lines - 1000, Lines - 1000, StringOfChar('y', 300)));
    One('insert, 1M lines before the end', Edit(aekInsert, Lines - 1000000, Lines - 1000000, 'new line'));
    One('delete 1/4 of the file, in the middle', Edit(aekDelete, Lines div 2, Lines div 2 + Lines div 4));
    One('longer, line 2', Edit(aekReplace, 2, 2, StringOfChar('y', 300)));
    One('longer, near the end, no index', Edit(aekReplace, Lines div 4 * 3 - 5000, Lines div 4 * 3 - 5000, StringOfChar('y', 300)), False);
  finally
    Edits.Free;
    SysUtils.DeleteFile(Path);
  end;
end;

begin
  CoInitialize(nil);
  RandSeed := 20261224;
  Dir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'bigwrite');
  ForceDirectories(Dir);
  Path := Dir + 'data.log';
  try
    try
      if ParamStr(1) = 'bench' then
        Bench(StrToIntDef(ParamStr(2), 4096))
      else
      begin
        FixedCases;
        Interrupted;
        Fuzz(False, 400);
        Fuzz(True, 40);
        Writeln(Format('AgentBigWriteTest: %d checks, %d failures', [Checks, Failures]));
      end;
    except
      on E: Exception do
      begin
        Inc(Failures);
        Writeln('EXC ', E.ClassName, ' ', E.Message);
      end;
    end;
  finally
    DropIndex;
    SysUtils.DeleteFile(Path);
    RemoveDir(ExcludeTrailingPathDelimiter(Dir));
  end;
  if Failures > 0 then Halt(1);
end.
