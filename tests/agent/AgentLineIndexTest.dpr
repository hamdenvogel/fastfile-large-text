program AgentLineIndexTest;

{ One routine finds every line (uLineLocator): the dense index (temp.txt), the sparse one
  (temp_ckpt.txt, the only one above 2 GB), or no index at all. Everything is compared with a
  plain sequential split of the same bytes. The export threads run for real; an index of another
  file, size or date is never used.

  AgentLineIndexTest            the checks, with a file above 2 GB
  AgentLineIndexTest bench MB   times on a generated log of MB megabytes }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, Math, ActiveX, Forms, Messages,
  UnConsts, UnUtils, uFastFilePaths, uTextEncoding, uLineLocator, uProgressiveLineIndex, uSmoothLoading,
  uExportDialog, MainUnit;

type
  TStarts = TArray<Int64>;
  TIndexKinds = (ikNone, ikDense, ikSparse, ikBoth);

  { Stops the search after some calls. }
  TStopper = class
    Calls, Limit: Integer;
    function Poll(const ADone, ATotal: Int64): Boolean;
  end;

  TMainOpen = class helper for TfrmMain
    function StartOf(const APath: string; ALine: Int64; out AOfs: Int64): Boolean;
  end;

var
  Dir, Path, OutPath: string;
  Lines: Int64;
  Checks, Failures: Integer;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  Writeln('FAIL ', AName, '  ', AInfo);
  Flush(Output);
end;

function TMainOpen.StartOf(const APath: string; ALine: Int64; out AOfs: Int64): Boolean;
begin
  with Self do Result := TryGetLineStartOffset(APath, ALine, AOfs);
end;

function TStopper.Poll(const ADone, ATotal: Int64): Boolean;
begin
  Inc(Calls);
  Result := Calls >= Limit;
end;

procedure SaveBytes(const AFile: string; const S: RawByteString; AAppend: Boolean = False);
var
  F: TFileStream;
begin
  if AAppend then
  begin
    F := TFileStream.Create(AFile, fmOpenReadWrite or fmShareDenyNone);
    F.Seek(Int64(0), soEnd);
  end
  else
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

procedure DropIndex;
begin
  SysUtils.DeleteFile(FastFileExeDirPath(TEMP_CKPT_FILE));
  SysUtils.DeleteFile(FastFileExeDirPath(TEMPFILE));
  SysUtils.DeleteFile(LineIndexCachePath);
end;

{ --- the plain model -------------------------------------------------------- }

type
  TForm8 = (fLF, fCRLF, fCR, f16LE, f16BE);

const
  FORM_NAMES: array[TForm8] of string = ('LF', 'CRLF', 'CR', 'UTF-16 LE', 'UTF-16 BE');

function Wide(const S: AnsiString; ABig: Boolean): RawByteString;
var
  I: Integer;
begin
  SetLength(Result, Length(S) * 2);
  for I := 1 to Length(S) do
  begin
    Result[I * 2 - 1 + Ord(ABig)] := S[I];
    Result[I * 2 - Ord(ABig)] := #0;
  end;
end;

function Encode(const S: AnsiString; AForm: TForm8): RawByteString;
begin
  case AForm of
    f16LE: Result := Wide(S, False);
    f16BE: Result := Wide(S, True);
  else
    Result := S;
  end;
end;

function BreakOf(AForm: TForm8): RawByteString;
begin
  case AForm of
    fLF: Result := #10;
    fCR: Result := #13;
    fCRLF: Result := #13#10;
  else
    Result := Encode(#13#10, AForm);
  end;
end;

function BomOf(AForm: TForm8): RawByteString;
begin
  case AForm of
    f16LE: Result := #$FF#$FE;
    f16BE: Result := #$FE#$FF;
  else
    Result := '';
  end;
end;

{ Lines of very different sizes; some cross the 64 KB and 1 MB blocks of the reader. }
function ModelLine(I, ASeed: Integer): AnsiString;
begin
  Result := AnsiString(IntToStr(I)) + ';';
  case (I * 7 + ASeed) mod 997 of
    0: Result := '';
    1: Result := Result + StringOfChar(AnsiChar('L'), 70000 + I);
    2: if I mod 5 = 0 then Result := Result + StringOfChar(AnsiChar('M'), 1100000 + I);
  else
    Result := Result + StringOfChar(AnsiChar(Ord('a') + I mod 26), (I * 13 + ASeed) mod 90);
  end;
end;

{ 0-based starts, one more than the breaks, as the F5 reader counts them. }
function Compose(ACount, ASeed: Integer; AForm: TForm8; AFinal: Boolean; out AStarts: TStarts;
  out ATexts: TArray<AnsiString>): RawByteString;
var
  M: TMemoryStream;
  I: Integer;
  B: RawByteString;
begin
  M := TMemoryStream.Create;
  try
    B := BomOf(AForm);
    if B <> '' then M.WriteBuffer(B[1], Length(B));
    SetLength(AStarts, ACount + Ord(AFinal));
    SetLength(ATexts, ACount + Ord(AFinal));
    AStarts[0] := 0;
    for I := 1 to ACount do
    begin
      if I > 1 then AStarts[I - 1] := M.Position;
      ATexts[I - 1] := ModelLine(I, ASeed);
      B := Encode(ATexts[I - 1], AForm);
      if (I < ACount) or AFinal then B := B + BreakOf(AForm);
      if B <> '' then M.WriteBuffer(B[1], Length(B));
    end;
    if AFinal then AStarts[ACount] := M.Position;
    SetLength(Result, M.Position);
    if Result <> '' then Move(M.Memory^, Result[1], Length(Result));
  finally
    M.Free;
  end;
end;

function Records(const AStarts: TStarts; AStep: Integer; AShift: Int64 = 0): RawByteString;
var
  I, P: Integer;
  R: AnsiString;
begin
  SetLength(Result, (1 + High(AStarts) div AStep) * 20);
  I := 0; P := 1;
  while I <= High(AStarts) do
  begin
    R := AnsiString(Format('%18d', [AStarts[I] + 1 + IfThen(I > 0, AShift, 0)])) + #13#10;
    Move(R[1], Result[P], 20);
    Inc(P, 20);
    Inc(I, AStep);
  end;
end;

procedure WriteIndex(const AStarts: TStarts; AKinds: TIndexKinds; AShift: Int64 = 0);
var
  Sz: Int64;
  Wt: TFileTime;
begin
  DropIndex;
  if AKinds = ikNone then Exit;
  if AKinds in [ikDense, ikBoth] then
    SaveBytes(FastFileExeDirPath(TEMPFILE), Records(AStarts, 1, AShift));
  if AKinds in [ikSparse, ikBoth] then
    SaveBytes(FastFileExeDirPath(TEMP_CKPT_FILE), Records(AStarts, CKPT_INTERVAL, AShift));
  GetFileSizeAndWriteTime(Path, Sz, Wt);
  SaveLineIndexCache(Path, Sz, Length(AStarts), Wt);
end;

{ Text of the line, without the mark of the encoding in line 1. }
function Got(L: TLineLocator; ALine: Int64; AForm: TForm8; out AText: AnsiString): Boolean;
var
  CR: Boolean;
begin
  Result := L.ReadLine(ALine, 8 * 1024 * 1024, AText, CR);
  if (ALine = 1) and (BomOf(AForm) <> '') and (Copy(AText, 1, 2) = BomOf(AForm)) then
    Delete(AText, 1, 2);
end;

procedure ReadAll(const AName: string; const AStarts: TStarts; const ATexts: TArray<AnsiString>;
  AForm: TForm8; AWantIndex: Boolean);
var
  L: TLineLocator;
  I, N: Integer;
  T: AnsiString;
  Ofs: Int64;
begin
  N := Length(AStarts);
  L := TLineLocator.Create(Path);
  try
    Check(AName + ': index used', L.Indexed = AWantIndex);
    for I := 1 to N do
      if not Got(L, I, AForm, T) or (T <> Encode(ATexts[I - 1], AForm)) then
      begin
        Check(Format('%s: line %d in order', [AName, I]), False, Format('%d bytes', [Length(T)]));
        Break;
      end;
    Check(AName + ': past the end', not Got(L, N + 1, AForm, T));
    for I := 1 to 400 do
    begin
      Ofs := 1 + Random(N);
      if I mod 4 = 0 then Ofs := EnsureRange((1 + Random(N div 1024 + 1)) * 1024 - 1 + Random(4), 1, N);
      if not Got(L, Ofs, AForm, T) or (T <> Encode(ATexts[Ofs - 1], AForm)) then
      begin
        Check(Format('%s: line %d at random', [AName, Ofs]), False);
        Break;
      end;
      Ofs := 1 + Random(N);
      if not L.Locate(Ofs, Ofs) then Check(AName + ': locate', False);
    end;
    for I := 1 to N do
      if not L.Locate(I, Ofs) or (Ofs <> AStarts[I - 1]) then
      begin
        Check(Format('%s: start of line %d', [AName, I]), False, Format('%d <> %d', [Ofs, AStarts[I - 1]]));
        Break;
      end;
    Check(AName + ': index kept', L.Indexed = AWantIndex);
  finally
    L.Free;
  end;
end;

{ AFirst: the first line that needs a record other than the first one. Before it, the sparse
  index starts from the top of the file, so the answer may be given, but it must be right. }
procedure Refused(const AName: string; const AStarts: TStarts; const ATexts: TArray<AnsiString>;
  AFirst: Int64 = 0);
var
  L: TLineLocator;
  T: AnsiString;
  Ofs, Ln: Int64;
  I: Integer;
  P: string;
  Sparse: Boolean;
begin
  for I := 0 to 3 do
  begin
    Ln := EnsureRange(I * 1500 + 2, 1, High(AStarts));
    if Ln < AFirst then
    begin
      Check(Format('%s: merge at line %d', [AName, Ln]),
        TfrmMain(nil).StartOf(Path, Ln, Ofs) and (Ofs = AStarts[Ln - 1]));
      Continue;
    end;
    Check(Format('%s: merge refuses line %d', [AName, Ln]), not TfrmMain(nil).StartOf(Path, Ln, Ofs));
    Check(Format('%s: macro refuses line %d', [AName, Ln]), not ValidLineIndexFor(Path, -1, Ln, P, Sparse));
    L := TLineLocator.Create(Path);
    try
      Check(Format('%s: read from the start, line %d', [AName, Ln]), Got(L, Ln, fLF, T) and (T = ATexts[Ln - 1]),
        Copy(string(T), 1, 30));
      Check(AName + ': index dropped', not L.Indexed);
    finally
      L.Free;
    end;
  end;
end;

procedure SmallCases;
var
  F: TForm8;
  K: TIndexKinds;
  Fin: Boolean;
  St, St2: TStarts;
  Tx, Tx2: TArray<AnsiString>;
  S: RawByteString;
  Name, P: string;
  Ofs: Int64;
  Sparse: Boolean;
begin
  for F := Low(TForm8) to High(TForm8) do
    for Fin := False to True do
    begin
      S := Compose(5200, Ord(F) * 3 + Ord(Fin), F, Fin, St, Tx);
      SaveBytes(Path, S);
      for K := Low(TIndexKinds) to High(TIndexKinds) do
      begin
        WriteIndex(St, K);
        Name := Format('%s final=%d index=%d', [FORM_NAMES[F], Ord(Fin), Ord(K)]);
        ReadAll(Name, St, Tx, F, K <> ikNone);
        if K = ikNone then Continue;
        Check(Name + ': merge', TfrmMain(nil).StartOf(Path, 3000, Ofs) and (Ofs = St[2999]));
        Check(Name + ': index for the macro', ValidLineIndexFor(Path, -1, 3000, P, Sparse) and
          (Sparse = (K = ikSparse)) and
          ((Pos('CKPT=', LineIndexPayload(P, Sparse)) = 1) = Sparse));
      end;
    end;
  { Counts at the edge of a checkpoint. }
  for Ofs := 1022 to 1026 do
    for Fin := False to True do
    begin
      SaveBytes(Path, Compose(Ofs, 5, fLF, Fin, St, Tx));
      WriteIndex(St, ikSparse);
      ReadAll(Format('%d lines final=%d', [Ofs, Ord(Fin)]), St, Tx, fLF, True);
    end;
  SaveBytes(Path, 'x');
  SetLength(St, 1); SetLength(Tx, 1); St[0] := 0; Tx[0] := 'x';
  ReadAll('one byte', St, Tx, fLF, False);
  SaveBytes(Path, '');
  Tx[0] := '';
  ReadAll('empty file', St, Tx, fLF, False);

  { An index that does not describe the file. }
  S := Compose(6000, 1, fLF, True, St, Tx);
  for K := ikDense to ikBoth do
  begin
    Name := 'index=' + IntToStr(Ord(K)) + ' ';
    SaveBytes(Path, S);
    WriteIndex(St, K);
    Sleep(20);
    SaveBytes(Path, S);
    Refused(Name + 'same size, newer date', St, Tx);
    WriteIndex(St, K);
    SaveBytes(Path, 'one more line'#10, True);
    Refused(Name + 'file grew', St, Tx);
    SaveBytes(Path, S);
    WriteIndex(St, K, 3);
    Refused(Name + 'records off by 3', St, Tx, IfThen(K = ikSparse, CKPT_INTERVAL + 1, 0));
    if K = ikBoth then Continue;
    WriteIndex(St, K);
    P := FastFileExeDirPath(TEMP_CKPT_FILE);
    if K = ikDense then P := FastFileExeDirPath(TEMPFILE);
    SaveBytes(P, StringOfChar(AnsiChar(' '), 20), True);
    Refused(Name + 'one record too many', St, Tx);
  end;
  { The index of another file: the merge target is not always the open one. }
  WriteIndex(St, ikSparse);
  P := Path;
  Path := Dir + 'other.log';
  SaveBytes(Path, S);
  Refused('index of another file', St, Tx);
  SysUtils.DeleteFile(Path);
  Path := P;
  { The two indexes disagree: one was left behind by an edit. }
  WriteIndex(St, ikBoth);
  Compose(6000, 2, fLF, True, St2, Tx2);
  SaveBytes(FastFileExeDirPath(TEMPFILE), Records(St2, 1));
  Refused('indexes disagree', St, Tx);
end;

{ Instant Open (Zero Scan): no index on disk, only the progressive one. The Python macro takes
  the line starts from it. }
procedure InstantOpen;
var
  F: TForm8;
  Fin: Boolean;
  St: TStarts;
  Tx: TArray<AnsiString>;
  P: TProgressiveLineIndex;
  L: TLineLocator;
  H: TArray<TLineHint>;
  Name, Idx, Ck, Px: string;
  I, N: Integer;
  Ofs, E, Sz: Int64;
  T: AnsiString;
  Wt: TFileTime;
  G: TLineIndexGrowth;
  Sparse: Boolean;
begin
  Idx := Dir + 'progressive.tmp';
  Ck := Dir + 'macro.ckpt';
  for F := Low(TForm8) to High(TForm8) do
    for Fin := False to True do
    begin
      Name := Format('instant open %s final=%d', [FORM_NAMES[F], Ord(Fin)]);
      SaveBytes(Path, Compose(5200, 40 + Ord(F), F, Fin, St, Tx));
      DropIndex;
      SysUtils.DeleteFile(Idx);
      P := TProgressiveLineIndex.Create(Path, Idx, EncodedLineScanKindOf(DetectTextFileEncoding(Path)));
      try
        while P.Snapshot.Status = pisRunning do Sleep(5);
        Check(Name + ': complete', P.Snapshot.Status = pisComplete, P.Snapshot.ErrorText);
        P.SaveCheckpoints(Ck, CKPT_INTERVAL);
        Check(Name + ': checkpoints', LoadBytes(Ck) = Records(St, CKPT_INTERVAL));
        { Tail on an Instant Open: the index goes to disk and grows with the file. }
        SaveBytes(FastFileExeDirPath(TEMPFILE), 'index of another file');
        GetFileSizeAndWriteTime(Path, Sz, Wt);
        Check(Name + ': tail count', P.SaveAsWorkingIndex(Wt) = Length(St));
        Check(Name + ': tail sparse', LoadBytes(FastFileExeDirPath(TEMP_CKPT_FILE)) = Records(St, CKPT_INTERVAL));
        if F in [f16LE, f16BE] then
          Check(Name + ': tail dense', LoadBytes(FastFileExeDirPath(TEMPFILE)) = Records(St, 1))
        else
          Check(Name + ': old dense removed', not FileExists(FastFileExeDirPath(TEMPFILE)));
        ReadAll(Name + ' tail', St, Tx, F, True);
        SetLength(H, 5);
        for I := 0 to 4 do
        begin
          H[I].Line := I * CKPT_INTERVAL + 1;
          Check(Name + ': start', P.TryGetLineBounds(I * CKPT_INTERVAL, H[I].Ofs, E));
        end;
      finally
        P.Free;
      end;
      DropIndex;
      L := TLineLocator.Create(Path);
      try
        L.Hints := H;
        for I in TArray<Integer>.Create(5100, 15, 16, 17, 18, 1024, 1025, 4097, 4096, 5200, 1, 2049) do
          Check(Format('%s: line %d', [Name, I]), Got(L, I, F, T) and (T = Encode(Tx[I - 1], F)));
        Check(Name + ': past the end', not Got(L, Length(St) + 1, F, T));
      finally
        L.Free;
      end;
      { A start that is not one is ignored. }
      for I := 0 to High(H) do Inc(H[I].Ofs, 2);
      L := TLineLocator.Create(Path);
      try
        L.Hints := H;
        for I in TArray<Integer>.Create(5000, 3000, 18) do
          Check(Format('%s: wrong hint, line %d', [Name, I]), Got(L, I, F, T) and (T = Encode(Tx[I - 1], F)));
      finally
        L.Free;
      end;
    end;
  { Counts around a checkpoint, then growth: number and text of the new lines. }
  for N := 1022 to 1026 do
    for Fin := False to True do
    begin
      Name := Format('tail after instant open, %d lines final=%d', [N, Ord(Fin)]);
      DropIndex;
      SysUtils.DeleteFile(Idx);
      SaveBytes(Path, Compose(N, 9, fLF, Fin, St, Tx));
      P := TProgressiveLineIndex.Create(Path, Idx, elskByte);
      try
        while P.Snapshot.Status = pisRunning do Sleep(1);
        GetFileSizeAndWriteTime(Path, Sz, Wt);
        Ofs := P.SaveAsWorkingIndex(Wt);
      finally
        P.Free;
      end;
      Check(Name + ': count', Ofs = N + Ord(Fin));
      Check(Name + ': records', LoadBytes(FastFileExeDirPath(TEMP_CKPT_FILE)) = Records(St, CKPT_INTERVAL));
      if Fin then T := '' else T := #10;
      SaveBytes(Path, T + 'new 1'#10'new 2'#10, True);
      Check(Name + ': grew', GrowLineIndex(Path, Sz, Ofs, G) and G.Indexed and
        (G.FirstNew = N + 1) and (G.LastNew = N + 2));
      Check(Name + ': index for the tail macro',
        ValidLineIndexFor(Path, G.NewSize, G.FirstNew, Px, Sparse) and Sparse);
      L := TLineLocator.Create(Path, G.NewSize);
      try
        L.IndexOnly := True;
        Check(Name + ': new lines', Got(L, N + 1, fLF, T) and (T = 'new 1') and
          Got(L, N + 2, fLF, T) and (T = 'new 2') and Got(L, N, fLF, T) and (T = Tx[N - 1]));
      finally
        L.Free;
      end;
    end;
  DropIndex;
  SaveBytes(Path, Compose(5200, 44, fLF, True, St, Tx));
  L := TLineLocator.Create(Path);
  try
    SetLength(H, 1);
    H[0].Line := 1000001;
    H[0].Ofs := St[2048];
    L.Hints := H;
    Check('hint used', L.Locate(1000003, Ofs) and (Ofs = St[2050]));
  finally
    L.Free;
  end;
  SysUtils.DeleteFile(Ck);
end;

{ --- a log that grows -------------------------------------------------------- }

procedure CheckRecords(const AName, AFile: string; const AWant: RawByteString);
var
  S: RawByteString;
begin
  S := LoadBytes(FastFileExeDirPath(AFile));
  Check(AName + ': ' + AFile, S = AWant, Format('%d <> %d bytes', [Length(S), Length(AWant)]));
end;

procedure Growth;
var
  F: TForm8;
  K: TIndexKinds;
  Whole, Part: RawByteString;
  St: TStarts;
  Tx: TArray<AnsiString>;
  Cut, Size, Count, First, Last, I, U: Integer;
  G: TLineIndexGrowth;
  Name: string;
  L: TLineLocator;
  T: AnsiString;
  Ok: Boolean;
  P: string;
  Sparse: Boolean;

  { Lines that start before ASize, and the empty one after a final break. }
  function Upto(ASize: Integer): TStarts;
  var
    N: Integer;
  begin
    N := 0;
    while (N < Length(St)) and (St[N] <= ASize) do Inc(N);
    Result := Copy(St, 0, N);
  end;

begin
  for F := Low(TForm8) to High(TForm8) do
    for K := ikDense to ikBoth do
    begin
      Whole := Compose(5000, 11, F, True, St, Tx);
      U := 1 + Ord(F >= f16LE);
      Size := St[1020];
      SaveBytes(Path, Copy(Whole, 1, Size));
      WriteIndex(Upto(Size), K);
      Count := Length(Upto(Size));
      I := 0;
      while Size < Length(Whole) do
      begin
        Inc(I);
        case I mod 4 of
          0: Cut := Size + 1 + Random(40);
          1: Cut := St[Min(High(St), Count + Random(900))];
          2: Cut := Size + 1 + Random(200000);
        else
          Cut := Size + 1;
        end;
        Cut := EnsureRange(Cut, Size + 1, Length(Whole));
        Part := Copy(Whole, Size + 1, Cut - Size);
        SaveBytes(Path, Part, True);
        Name := Format('growth %s index=%d step=%d', [FORM_NAMES[F], Ord(K), I]);
        if not GrowLineIndex(Path, Size, Count, G) then
        begin
          { Half a character: wait for the rest. }
          Check(Name + ': waits', (U > 1) and (Cut - Size < U));
          Part := Copy(Whole, Cut + 1, 1);
          SaveBytes(Path, Part, True);
          Inc(Cut);
          Check(Name + ': grew', GrowLineIndex(Path, Size, Count, G));
        end;
        First := Count + Ord(St[Count - 1] < Size);
        Size := Cut - Cut mod U;
        Count := Length(Upto(Size));
        Last := Count - Ord(St[Count - 1] = Size);
        Ok := (G.NewSize = Size) and (G.LineCount = Count) and (G.FirstNew = First) and (G.LastNew = Last);
        Check(Name + ': counts', Ok, Format('%d/%d %d/%d %d/%d %d/%d', [G.NewSize, Size, G.LineCount, Count,
          G.FirstNew, First, G.LastNew, Last]));
        Check(Name + ': index still valid', G.Indexed);
        if not Ok then Break;
        if K in [ikDense, ikBoth] then CheckRecords(Name, TEMPFILE, Records(Upto(Size), 1));
        if K in [ikSparse, ikBoth] then
          CheckRecords(Name, TEMP_CKPT_FILE, Records(Upto(Size), CKPT_INTERVAL));
        { The log may have grown again: the lines already counted are still found. }
        L := TLineLocator.Create(Path, Size);
        try
          Check(Name + ': tail reads by the index', L.Indexed);
          for First := Max(1, Last - 3) to Last - 1 do
            Check(Name + ': tail line ' + IntToStr(First),
              Got(L, First, F, T) and (T = Encode(Tx[First - 1], F)));
        finally
          L.Free;
        end;
        if Cut mod U <> 0 then Size := Cut - Cut mod U;
        if Cut <> Size then
        begin
          { Complete the character so that the next step starts clean. }
          SaveBytes(Path, Copy(Whole, Cut + 1, 1), True);
          Check(Name + ': completes', GrowLineIndex(Path, Size, Count, G));
          Size := Cut + 1;
          Count := G.LineCount;
        end;
      end;
      ReadAll('growth, whole ' + FORM_NAMES[F], St, Tx, F, True);
    end;
  { Index of another date at the start: the records go on, the index is not declared valid. }
  Whole := Compose(3000, 4, fLF, True, St, Tx);
  Size := St[2000];
  SaveBytes(Path, Copy(Whole, 1, Size));
  WriteIndex(Upto(Size), ikSparse);
  SysUtils.DeleteFile(LineIndexCachePath);
  SaveBytes(Path, Copy(Whole, Size + 1, MaxInt), True);
  Check('growth without meta', GrowLineIndex(Path, Size, Length(Upto(Size)), G) and not G.Indexed);
  CheckRecords('growth without meta', TEMP_CKPT_FILE, Records(St, CKPT_INTERVAL));
  Check('growth without meta: macro refuses', not ValidLineIndexFor(Path, G.NewSize, 2001, P, Sparse));
  Check('no growth', not GrowLineIndex(Path, Length(Whole), Length(St), G));
end;

{ --- the big file ------------------------------------------------------------ }

function LineText(ALine: Int64): AnsiString;
begin
  Result := AnsiString(IntToStr(ALine) + ';2026-12-24 10:11:12;INFO;user' + IntToStr(ALine mod 9999) +
    ';processamento concluido no servidor principal');
end;

procedure Build(AMB: Integer);
var
  F, Idx: TFileStream;
  M: TMemoryStream;
  Ofs, Sz: Int64;
  Rec, S: AnsiString;
  Wt: TFileTime;
begin
  F := TFileStream.Create(Path, fmCreate);
  Idx := TFileStream.Create(FastFileExeDirPath(TEMP_CKPT_FILE), fmCreate);
  M := TMemoryStream.Create;
  Ofs := 1;
  Lines := 0;
  while Ofs < Int64(AMB) * 1048576 do
  begin
    M.Position := 0;
    while M.Position < 16 * 1048576 do
    begin
      if Lines mod CKPT_INTERVAL = 0 then
      begin
        Rec := AnsiString(Format('%18d', [Ofs + M.Position])) + #13#10;
        Idx.WriteBuffer(Rec[1], 20);
      end;
      Inc(Lines);
      S := LineText(Lines) + #10;
      M.WriteBuffer(S[1], Length(S));
    end;
    F.WriteBuffer(M.Memory^, M.Position);
    Inc(Ofs, M.Position);
  end;
  if Lines mod CKPT_INTERVAL = 0 then
  begin
    Rec := AnsiString(Format('%18d', [Ofs])) + #13#10;
    Idx.WriteBuffer(Rec[1], 20);
  end;
  M.Free; Idx.Free; F.Free;
  SysUtils.DeleteFile(FastFileExeDirPath(TEMPFILE));
  GetFileSizeAndWriteTime(Path, Sz, Wt);
  SaveLineIndexCache(Path, Sz, Lines + 1, Wt);
  Writeln(Format('%d MB, %d lines', [Sz div 1048576, Lines]));
  Flush(Output);
end;

{ The threads end in a dialog on the main thread: closed here, and its time is the end of the work. }
type
  TCloser = class(TThread)
  protected
    procedure Execute; override;
  end;

var
  SeenAt: UInt64;

function CloseOne(W: HWND; L: LPARAM): BOOL; stdcall;
begin
  if IsWindowVisible(W) then
  begin
    if SeenAt = 0 then SeenAt := GetTickCount64;
    PostMessage(W, WM_CLOSE, 0, 0);
  end;
  Result := True;
end;

procedure TCloser.Execute;
begin
  while not Terminated do
  begin
    EnumThreadWindows(MainThreadID, @CloseOne, 0);
    Sleep(10);
  end;
end;

function WaitOut(ATimeoutMs: Cardinal): Boolean;
var
  H: THandle;
  T: UInt64;
begin
  T := GetTickCount64;
  SeenAt := 0;
  repeat
    CheckSynchronize(5);
    Application.ProcessMessages;
    if SeenAt <> 0 then
    begin
      H := CreateFile(PChar(OutPath), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);
      if H <> INVALID_HANDLE_VALUE then
      begin
        CloseHandle(H);
        Sleep(300);
        Exit(True);
      end;
      { An error message and no output: there is nothing to wait for. }
      if (not FileExists(OutPath)) and (GetTickCount64 - SeenAt > 3000) then Exit(False);
    end;
  until GetTickCount64 - T > ATimeoutMs;
  Result := False;
end;


procedure RunExport(const AParams: string);
begin
  SysUtils.DeleteFile(OutPath);
  TExportFileThread.Create(AParams, True, OutPath, Path, Lines + 1, False, False);
end;

{ Waits for the export and compares it, line by line. }
procedure Compare(const AName: string; const AWanted: TArray<Int64>; ATimes: Boolean; T: UInt64);
var
  F: TextFile;
  S: AnsiString;
  N, Good: Integer;
begin
  if not WaitOut(600000) then
  begin
    Check(AName + ': finished', False);
    Exit;
  end;
  T := SeenAt - T;
  AssignFile(F, OutPath);
  FileMode := fmOpenRead;
  Reset(F);
  N := 0; Good := 0;
  while not Eof(F) do
  begin
    ReadLn(F, S);
    if (N <= High(AWanted)) and (S = LineText(AWanted[N])) then Inc(Good);
    Inc(N);
  end;
  CloseFile(F);
  Check(AName, (N = Length(AWanted)) and (Good = N), Format('asked %d, written %d, right %d',
    [Length(AWanted), N, Good]));
  if ATimes then
  begin
    Writeln(Format('%-40s %8d ms  asked %d, written %d, right %d', [AName, T, Length(AWanted), N, Good]));
    Flush(Output);
  end;
end;

procedure ExportLines(const AName, AParams: string; const AWanted: TArray<Int64>; ATimes: Boolean = False);
var
  T: UInt64;
begin
  T := GetTickCount64;
  RunExport(AParams);
  Compare(AName, AWanted, ATimes, T);
end;

function Span(AFrom, ATo: Int64): TArray<Int64>;
var
  I: Integer;
begin
  SetLength(Result, ATo - AFrom + 1);
  for I := 0 to High(Result) do Result[I] := AFrom + I;
end;

{ The output keeps the line break and the encoding of the source. }
procedure ExportFormats;
var
  F: TForm8;
  Fin: Boolean;
  St: TStarts;
  Tx: TArray<AnsiString>;
  S, Want, Have: RawByteString;
  I, J: Integer;
  Name: string;
begin
  for F := Low(TForm8) to High(TForm8) do
    for Fin := False to True do
      for J := 0 to 3 do
      begin
        S := Compose(3000, 6, F, Fin, St, Tx);
        SaveBytes(Path, S);
        Lines := Length(St);
        if J < 2 then WriteIndex(St, ikSparse) else DropIndex;
        Want := BomOf(F);
        for I := 1022 to 1500 do
          Want := Want + Encode(Tx[I - 1], F) + BreakOf(F);
        SysUtils.DeleteFile(OutPath);
        if Odd(J) then
          TTailExportThread.Create(1022, 1500, Lines, OutPath, Path, nil, False, False, False)
        else
          TExportFileThread.Create('1022-1500', True, OutPath, Path, Lines, False, False);
        Name := Format('export %s final=%d case=%d', [FORM_NAMES[F], Ord(Fin), J]);
        if not WaitOut(60000) then
        begin
          Check(Name + ': finished', False);
          Continue;
        end;
        Have := LoadBytes(OutPath);
        Check(Name, Have = Want, Format('%d <> %d bytes', [Length(Have), Length(Want)]));
      end;
end;

procedure ExportTail(const AName: string; AFrom, ATo, AIndexed: Int64; ATimes: Boolean = False);
var
  T: UInt64;
begin
  T := GetTickCount64;
  SysUtils.DeleteFile(OutPath);
  TTailExportThread.Create(AFrom, ATo, Lines + 1, OutPath, Path, nil, False, False, False, AIndexed);
  Compare(AName, Span(AFrom, ATo), ATimes, T);
end;

procedure BigFile(AMB: Integer);
var
  Stop: TStopper;
  L: TLineLocator;
  I: Integer;
  Ln, Ofs, N: Int64;
  T: AnsiString;
  CR, Sparse: Boolean;
  P: string;

  function StartText(ALine: Int64): Boolean;
  var
    F: TFileStream;
    B, W: AnsiString;
  begin
    Result := TfrmMain(nil).StartOf(Path, ALine, Ofs);
    if not Result then Exit;
    W := LineText(ALine) + #10;
    SetLength(B, Length(W) + 1);
    F := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
    try
      F.Position := Max(Int64(0), Ofs - 1);
      SetLength(B, F.Read(B[1], Length(B)));
    finally
      F.Free;
    end;
    if Ofs > 0 then
      Result := B = #10 + W
    else
      Result := Copy(B, 1, Length(W)) = W;
  end;

begin
  Build(AMB);
  N := Lines;
  L := TLineLocator.Create(Path);
  try
    Check('big: sparse index', L.Kind = likSparse);
    for I := 0 to 5000 do
    begin
      case I mod 5 of
        0: Ln := 1 + I div 5;
        1: Ln := N - I div 5;
        2: Ln := N div 2 + I div 5;
        3: Ln := Min(N, (1 + Int64(Random(MaxInt)) mod (N div 1024)) * 1024 - 1 + Random(4));
      else
        Ln := 1 + Int64(Random(MaxInt)) mod N;
      end;
      if not L.ReadLine(Ln, 4096, T, CR) or (T <> LineText(Ln)) then
      begin
        Check('big: line ' + IntToStr(Ln), False, Copy(string(T), 1, 40));
        Break;
      end;
      if I mod 25 < 5 then Check('big: merge at line ' + IntToStr(Ln), StartText(Ln));
    end;
  finally
    L.Free;
  end;
  { Without the index the search takes a while: it must stop when asked, and never answer. }
  L := TLineLocator.Create(Path);
  Stop := TStopper.Create;
  try
    Stop.Limit := 3;
    L.OnPoll := Stop.Poll;
    Check('big: with index the search is short', L.ReadLine(N, 4096, T, CR) and not L.Cancelled);
  finally
    L.Free;
    Stop.Free;
  end;
  RenameFile(LineIndexCachePath, LineIndexCachePath + '.off');
  L := TLineLocator.Create(Path);
  Stop := TStopper.Create;
  try
    Stop.Limit := 3;
    L.OnPoll := Stop.Poll;
    Check('big: cancelled', not L.ReadLine(N, 4096, T, CR) and L.Cancelled and (Stop.Calls = 3),
      Format('%d calls', [Stop.Calls]));
  finally
    L.Free;
    Stop.Free;
    RenameFile(LineIndexCachePath + '.off', LineIndexCachePath);
  end;
  Check('big: macro gets the sparse index', ValidLineIndexFor(Path, -1, N - 50, P, Sparse) and Sparse and
    (Pos('CKPT=', LineIndexPayload(P, Sparse)) = 1));
  ExportLines('big: lines 1-3', '1-3', Span(1, 3));
  ExportLines('big: around 1024', '1023-1026', Span(1023, 1026));
  ExportLines('big: middle', Format('%d-%d', [N div 2, N div 2 + 3000]), Span(N div 2, N div 2 + 3000));
  ExportLines('big: end', Format('%d-%d', [N - 2, N]), Span(N - 2, N));
  ExportLines('big: any order', Format('%d,5,%d,2048,2049,1', [N, N div 3]), [N, 5, N div 3, 2048, 2049, 1]);
  ExportTail('big: tail', N - 999, N, -1);
  { The log grows after the last count: the tail still reads by the index. }
  Ofs := UnUtils.GetFileSize(Path);
  SaveBytes(Path, 'half a line', True);
  ExportTail('big: tail of a log that grew', N - 999, N, Ofs);
  { Without a valid index: from the start. }
  ExportLines('big: old index, end', Format('%d-%d', [N - 2, N]), Span(N - 2, N));
  DropIndex;
  ExportTail('big: tail without index', N - 999, N, -1);
end;

procedure Bench(AMB: Integer);
var
  N, Ofs: Int64;
  T: UInt64;
  I: Integer;
  G: TLineIndexGrowth;
  L: TLineLocator;
  S: AnsiString;
  CR: Boolean;
begin
  Build(AMB);
  N := Lines;
  T := GetTickCount64;
  for I := 1 to 1000 do TfrmMain(nil).StartOf(Path, 1 + Int64(Random(MaxInt)) mod N, Ofs);
  Writeln(Format('%-40s %8d ms', ['merge position, 1000 random lines', GetTickCount64 - T]));
  ExportLines('lines 1-3', '1-3', Span(1, 3), True);
  ExportLines('last 3', Format('%d-%d', [N - 2, N]), Span(N - 2, N), True);
  { As many lines as the preferences allow. }
  Ofs := ExportLineLimitForDestination(True) - 1;
  ExportLines('max. lines, from the middle', Format('%d-%d', [N div 2, N div 2 + Ofs]),
    Span(N div 2, N div 2 + Ofs), True);
  ExportTail('tail, last 1000', N - 999, N, -1, True);
  T := GetTickCount64;
  L := TLineLocator.Create(Path);
  I := 0;
  while Int64(I) * 1000 + 1 <= N do
  begin
    L.ReadLine(Int64(I) * 1000 + 1, 4096, S, CR);
    Inc(I);
  end;
  L.Free;
  Writeln(Format('%-40s %8d ms', [Format('one line in 1000 (%d lines)', [I]), GetTickCount64 - T]));
  Ofs := UnUtils.GetFileSize(Path);
  S := '';
  for I := 1 to 10000 do S := S + LineText(N + I) + #10;
  SaveBytes(Path, S, True);
  T := GetTickCount64;
  GrowLineIndex(Path, Ofs, N + 1, G);
  Writeln(Format('%-40s %8d ms  index valid=%s', ['tail counts 10000 new lines', GetTickCount64 - T,
    BoolToStr(G.Indexed, True)]));
  DropIndex;
  Lines := N + 10000;
  ExportLines('no index, last 3', Format('%d-%d', [Lines - 2, Lines]), Span(Lines - 2, Lines), True);
  ExportTail('no index, tail, last 1000', Lines - 999, Lines, -1, True);
end;

begin
  CoInitialize(nil);
  RandSeed := 20261224;
  Dir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'lineindex');
  ForceDirectories(Dir);
  Path := Dir + 'data.log';
  OutPath := Dir + 'out.txt';
  TCloser.Create(False);
  try
    if ParamStr(1) = 'bench' then
      Bench(StrToIntDef(ParamStr(2), 3072))
    else
    begin
      SmallCases;
      InstantOpen;
      Growth;
      ExportFormats;
      BigFile(2100);
    end;
  except
    on E: Exception do
    begin
      Inc(Failures);
      Writeln('EXC ', E.ClassName, ' ', E.Message);
    end;
  end;
  Writeln(Format('AgentLineIndexTest: %d checks, %d failures', [Checks, Failures]));
  DropIndex;
  SysUtils.DeleteFile(Path);
  SysUtils.DeleteFile(OutPath);
  RemoveDir(ExcludeTrailingPathDelimiter(Dir));
  Flush(Output);
  TerminateProcess(GetCurrentProcess, Ord(Failures > 0));
end.
