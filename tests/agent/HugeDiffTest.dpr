program HugeDiffTest;

{ Whole-file diff and merge engine (uHugeDiff).

  HugeDiffTest [part]          the checks, or one part (options, far, repeated, texts, export, undo1..undo4,
                               merges1..merges4)
  HugeDiffTest bench MB [dir]  times on two generated files of MB megabytes }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, StrUtils, Classes, Math, uFastFilePaths, uHugeDiff, uSaveUndo, uDiffExport;

var
  Dir, LPath, RPath: string;
  Checks, Failures: Integer;
  Cur: THugeDiff;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  if Failures < 40 then Writeln('FAIL ', AName, '  ', AInfo);
  Flush(Output);
end;

procedure PutFile(const APath: string; const AData: RawByteString);
var
  F: TFileStream;
begin
  if Assigned(Cur) then Cur.CloseViews;
  F := TFileStream.Create(APath, fmCreate);
  try
    if AData <> '' then F.WriteBuffer(AData[1], Length(AData));
  finally
    F.Free;
  end;
end;

function GetFile(const APath: string): RawByteString;
var
  F: TFileStream;
begin
  F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, F.Size);
    if Result <> '' then F.ReadBuffer(Result[1], Length(Result));
  finally
    F.Free;
  end;
end;

{ Lines with their break. }
function SplitRaw(const S: RawByteString): TArray<RawByteString>;
var
  I, A, N: Integer;
begin
  SetLength(Result, 16);
  N := 0;
  A := 1;
  for I := 1 to Length(S) do
    if (S[I] = #10) or (I = Length(S)) then
    begin
      if N >= Length(Result) then SetLength(Result, N * 2);
      Result[N] := Copy(S, A, I - A + 1);
      Inc(N);
      A := I + 1;
    end;
  SetLength(Result, N);
end;

procedure Compare(D: THugeDiff; const AOpt: THdOptions);
begin
  Cur := D;
  D.Start(LPath, RPath, AOpt);
  D.WaitDone;
end;

{ Blocks cover every difference, in order, and what lies between them is identical. }
procedure CheckModel(const AName: string; D: THugeDiff; AExact: Boolean = True);
var
  L, R: RawByteString;
  LL, RL: TArray<RawByteString>;
  I: Integer;
  K, A, B: Int64;
  Q: THdBlock;
  Ok: Boolean;
  T: TArray<RawByteString>;

  function Bytes(const X: TArray<RawByteString>; AFrom, ACount: Int64): Int64;
  var
    J: Integer;
  begin
    Result := 0;
    for J := 0 to ACount - 1 do Inc(Result, Length(X[AFrom - 1 + J]));
  end;

begin
  Check(AName + ' state', D.State = hsDone, D.Error);
  L := GetFile(LPath);
  R := GetFile(RPath);
  LL := SplitRaw(L);
  RL := SplitRaw(R);
  A := 1;
  B := 1;
  Ok := True;
  for I := 0 to D.Count do
  begin
    if I < D.Count then
      Q := D.Blocks[I]
    else
    begin
      Q := Default(THdBlock);
      Q.Line[hdLeft] := Length(LL) + 1;
      Q.Line[hdRight] := Length(RL) + 1;
      Q.Ofs[hdLeft] := Length(L);
      Q.Ofs[hdRight] := Length(R);
    end;
    if (Q.Line[hdLeft] - A <> Q.Line[hdRight] - B) or (Q.Line[hdLeft] < A) then
    begin
      Check(AName + ' gap', False, Format('block %d of %d: %d-%d / %d-%d', [I, D.Count,
        A, Q.Line[hdLeft], B, Q.Line[hdRight]]));
      Exit;
    end;
    if AExact then
      for K := 0 to Q.Line[hdLeft] - A - 1 do
        if TrimRight(string(LL[A - 1 + K])) <> TrimRight(string(RL[B - 1 + K])) then Ok := False;
    if I = D.Count then Break;
    if (Bytes(LL, 1, Q.Line[hdLeft] - 1) <> Q.Ofs[hdLeft]) or
       (Bytes(RL, 1, Q.Line[hdRight] - 1) <> Q.Ofs[hdRight]) or
       (Bytes(LL, Q.Line[hdLeft], Q.Count[hdLeft]) <> Q.Len[hdLeft]) or
       (Bytes(RL, Q.Line[hdRight], Q.Count[hdRight]) <> Q.Len[hdRight]) then
    begin
      Check(AName + ' offsets', False, IntToStr(I));
      Exit;
    end;
    A := Q.Line[hdLeft] + Q.Count[hdLeft];
    B := Q.Line[hdRight] + Q.Count[hdRight];
  end;
  Check(AName + ' equal lines', Ok);
  Check(AName + ' end line', (D.EndLine(hdLeft) = Length(LL)) and (D.EndLine(hdRight) = Length(RL)),
    Format('%d/%d %d/%d', [D.EndLine(hdLeft), Length(LL), D.EndLine(hdRight), Length(RL)]));
  if Length(LL) > 0 then
  begin
    K := 1 + Random(Length(LL));
    T := D.ReadLines(hdLeft, K, 3, 1000);
    Check(AName + ' read', (Length(T) >= 1) and
      (string(T[0]) = TrimRight(string(LL[K - 1]))), IntToStr(K));
  end;
end;

function RandomLine(AVar: Integer): RawByteString;
begin
  Result := RawByteString('v' + IntToStr(Random(AVar)) + StringOfChar('x', Random(6)));
end;

procedure MakePair(ALines, AVar, AEdits, AIns: Integer; const AEol: RawByteString; ANoLast: Boolean);
var
  A, B: TStringList;
  I, K, J: Integer;

  function Join(X: TStringList; ANo: Boolean): RawByteString;
  var
    Q: Integer;
  begin
    Result := '';
    for Q := 0 to X.Count - 1 do
      if (Q = X.Count - 1) and ANo then
        Result := Result + RawByteString(X[Q])
      else
        Result := Result + RawByteString(X[Q]) + AEol;
  end;

begin
  A := TStringList.Create;
  B := TStringList.Create;
  try
    for I := 1 to ALines do A.Add(string(RandomLine(AVar)));
    B.Assign(A);
    for I := 1 to AEdits do
    begin
      K := Random(B.Count + 1);
      case Random(3) of
        0: if K < B.Count then B[K] := string(RandomLine(AVar));
        1: for J := 1 to 1 + Random(AIns) do B.Insert(K, string(RandomLine(AVar)));
        2: for J := 1 to 1 + Random(AIns) do if K < B.Count then B.Delete(K);
      end;
    end;
    PutFile(LPath, Join(A, ANoLast and (Random(2) = 0)));
    PutFile(RPath, Join(B, ANoLast and (Random(2) = 0)));
  finally
    A.Free;
    B.Free;
  end;
end;

{ Applies the pending decisions of the model by hand. }
function Expected(D: THugeDiff; S: THdSide): RawByteString;
var
  Own, Other: RawByteString;
  I: Integer;
  Pos: Int64;
  B: THdBlock;
  P: RawByteString;
begin
  if S = hdLeft then
  begin
    Own := GetFile(LPath);
    Other := GetFile(RPath);
  end
  else
  begin
    Own := GetFile(RPath);
    Other := GetFile(LPath);
  end;
  Result := '';
  Pos := 0;
  for I := 0 to D.Count - 1 do
  begin
    B := D.Blocks[I];
    if (B.Take = htNone) or (B.Take = HdTakeOf(S)) then Continue;
    Result := Result + Copy(Own, Pos + 1, B.Ofs[S] - Pos);
    P := Copy(Other, B.Ofs[HdOther(S)] + 1, B.Len[HdOther(S)]);
    Pos := B.Ofs[S] + B.Len[S];
    if (P <> '') and (Result <> '') and (Result[Length(Result)] <> #10) then Result := Result + #10;
    if (P <> '') and (P[Length(P)] <> #10) and (Pos < Length(Own)) then P := P + #10;
    Result := Result + P;
  end;
  Result := Result + Copy(Own, Pos + 1, MaxInt);
end;

procedure RandomMerges(AFrom, ATo: Integer);
var
  D: THugeDiff;
  Opt: THdOptions;
  T, I, F, E: Integer;
  Exp, Orig: RawByteString;
  S: THdSide;
  Path: string;
  R: THdSaveResult;
  Cnt: Integer;
  Bk: Boolean;
begin
  Opt := THdOptions.Default;
  D := THugeDiff.Create;
  try
    for T := AFrom to ATo do
    begin
      RandSeed := T;
      MakePair(1 + Random(300), 2 + Random(500), Random(20), 1 + Random(40), #10, True);
      { Tiny limits exercise growing windows, look-ahead and grouping. }
      case T mod 4 of
        1: begin D.MaxWindowLines := 8; D.MaxBlocks := 4000000; end;
        2: begin D.MaxWindowLines := 40; D.MaxBlocks := 6; end;
        3: begin D.MaxWindowLines := 1000000; D.MaxBlocks := 4; end;
      else
        D.MaxWindowLines := 1000000;
        D.MaxBlocks := 4000000;
      end;
      Opt.IgnoreEol := Odd(T);
      Compare(D, Opt);
      CheckModel('rnd ' + IntToStr(T), D, D.MaxBlocks > 100);
      Cnt := D.Count;
      if Cnt = 0 then
      begin
        if not Opt.IgnoreEol then
          Check('equal ' + IntToStr(T), GetFile(LPath) = GetFile(RPath));
        Continue;
      end;
      if Odd(T div 2) then S := hdLeft else S := hdRight;
      if S = hdLeft then Path := LPath else Path := RPath;
      { Whole copy or random rows. }
      if T mod 5 = 0 then
        D.TakeBlocks(0, D.Count - 1, HdTakeOf(HdOther(S)))
      else
        for I := 1 to 4 do
        begin
          F := Random(D.Count);
          E := Min(D.Count - 1, F + Random(3));
          if F = E then
            D.TakeRows(F, D.Blocks[F].Rows div 2, E, D.Blocks[F].Rows div 2, HdTakeOf(HdOther(S)))
          else
            D.TakeRows(F, Random(D.Blocks[F].Rows), E, Random(D.Blocks[E].Rows),
              HdTakeOf(HdOther(S)));
        end;
      { Undo everything and redo gives the same blocks. }
      Exp := Expected(D, S);
      I := 0;
      while D.CanUndo do
      begin
        D.Undo;
        Inc(I);
      end;
      Check('undo ' + IntToStr(T), (D.Count = Cnt) and (D.PendingCount(S) = 0));
      while I > 0 do
      begin
        D.Redo;
        Dec(I);
      end;
      Check('redo ' + IntToStr(T), Expected(D, S) = Exp);
      Orig := GetFile(Path);
      Bk := T mod 3 = 0;
      R := D.Save(S, '', Bk, nil, nil, nil);
      Check('save ' + IntToStr(T), GetFile(Path) = Exp,
        Format('size %d, expected %d', [Length(GetFile(Path)), Length(Exp)]));
      if Bk and R.Changed then
      begin
        Check('backup ' + IntToStr(T), GetFile(R.BackupPath) = Orig);
        SysUtils.DeleteFile(R.BackupPath);
      end;
      if not D.NeedRecompare then
        CheckModel('patched ' + IntToStr(T), D, D.MaxBlocks > 100);
    end;
  finally
    Cur := nil;
    D.Free;
  end;
end;

{ Everything the screen shows of the comparison. }
function Dump(D: THugeDiff): string;
var
  I: Integer;
  B: THdBlock;
begin
  Result := Format('%d %d %d|', [D.Count, D.DiffTotal, D.DiffLines]);
  for I := 0 to D.Count - 1 do
  begin
    B := D.Blocks[I];
    Result := Result + Format('%d,%d,%d,%d,%d,%d,%d,%d,%d,%d,%d;', [B.Line[hdLeft], B.Line[hdRight],
      B.Count[hdLeft], B.Count[hdRight], B.Ofs[hdLeft], B.Ofs[hdRight], B.Len[hdLeft], B.Len[hdRight],
      B.Edit[hdLeft], B.Edit[hdRight], Ord(B.Take)]);
  end;
end;

{ Several saves in a row, taken back and done again: files byte by byte and the comparison. }
procedure SaveUndo(AFrom, ATo: Integer);
type
  TState = record
    L, R, M: RawByteString;
    Dec: Integer;
  end;
var
  D: THugeDiff;
  Opt: THdOptions;
  T, I, N, X: Integer;
  S: THdSide;
  St: array of TState;    { St[2i]: before save i, St[2i+1]: after }
  R: THdSaveResult;
  Baks: TStringList;
  Again: Boolean;
  Raised: string;

  function Now: TState;
  begin
    Result.L := GetFile(LPath);
    Result.R := GetFile(RPath);
    Result.M := RawByteString(Dump(D));
  end;

  procedure Same(const AName: string; const A: TState; AModel: Boolean);
  var
    B: TState;
  begin
    B := Now;
    Check(AName + ' ' + IntToStr(T) + ' files', (A.L = B.L) and (A.R = B.R));
    if AModel then Check(AName + ' ' + IntToStr(T) + ' model', A.M = B.M);
  end;

  function Held: Integer;
  var
    F: TSearchRec;
  begin
    Result := 0;
    if FindFirst(Dir + 'ff_undo_*', faAnyFile, F) = 0 then
      repeat
        Inc(Result);
      until FindNext(F) <> 0;
    SysUtils.FindClose(F);
  end;

var
  Keep, Dead: TKeptFile;
  Path: string;
begin
  Opt := THdOptions.Default;
  { What a session that ended badly left goes away; what is in use, or has another name, stays. }
  KeptCleanup;
  Check('old sessions', Held = 0);
  Path := KeptNewPath(LPath);
  PutFile(Path, 'in use');
  Keep := TKeptFile.Create(Path, True);
  PutFile(Dir + 'mine.bak', 'x');
  Dead := TKeptFile.Create(Dir + 'mine.bak', True);
  Dead.Release;
  KeptCleanup;
  Check('in use stays', (Held = 1) and FileExists(Dir + 'mine.bak'));
  Keep.Release;
  KeptCleanup;
  Check('left over goes', Held = 0);
  Keep.Free;
  Dead.Free;
  Baks := TStringList.Create;
  try
    for T := AFrom to ATo do
    begin
      RandSeed := T;
      D := THugeDiff.Create;
      try
        D.KeepUndo := True;
        { Small: the previous file is kept. Large: only the replaced bytes. }
        if Odd(T) then D.UndoBytes := 0;
        MakePair(1 + Random(200), 2 + Random(400), 2 + Random(20), 1 + Random(20), #10, T mod 7 = 0);
        Compare(D, Opt);
        St := nil;
        N := 0;
        Again := False;
        while (N < 4) and (D.Count > 0) do
        begin
          if Random(2) = 0 then S := hdLeft else S := hdRight;
          for I := 1 to 1 + Random(3) do
          begin
            X := Random(D.Count);
            D.TakeRows(X, Random(D.Blocks[X].Rows), X, D.Blocks[X].Rows - 1, HdTakeOf(HdOther(S)));
          end;
          X := Random(D.Count);
          if D.Blocks[X].Count[S] > 0 then D.EditLine(S, X, 0, 0, 0, 'edited ' + IntToStr(N));
          if D.PendingCount(S) = 0 then Break;
          SetLength(St, 2 * N + 2);
          St[2 * N] := Now;
          Check('keeps', (D.SaveKeeps(S, False) > 0) = (D.SaveKeeps(S, False) = D.Info(S).Size) );
          R := D.Save(S, '', T mod 5 = 0, nil, nil, nil);
          if R.BackupPath <> '' then Baks.Add(R.BackupPath);
          Check('changed', R.Changed);
          if D.NeedRecompare or (Random(6) = 0) then
          begin
            Compare(D, Opt);
            Again := True;
          end;
          St[2 * N + 1] := Now;
          Inc(N);
          { Backup names have one second of resolution. }
          if T mod 5 = 0 then Break;
        end;
        { Decisions first, then the save. }
        if (N > 0) and (D.Count > 0) then
        begin
          D.TakeBlocks(0, 0, htLeft);
          Check('order', D.CanUndo and not D.CanUndoSave);
          D.Undo;
          Check('order 2', not D.CanUndo and D.CanUndoSave and D.CanRedo);
        end;
        for I := N - 1 downto 0 do
        begin
          while D.CanUndo do D.Undo;
          { Cancelled: nothing changes. }
          Raised := '';
          try
            D.UndoSave(function: Boolean begin Result := True; end, nil, nil);
          except
            on E: Exception do Raised := E.ClassName;
          end;
          Check('cancel', Raised = 'EHdCancelled', Raised);
          Check('cancel path', D.UndoSavePath(True) <> '');
          D.UndoSave(nil, nil, nil);
          if D.NeedRecompare then Compare(D, Opt);
          Same('undo', St[2 * I], not Again);
          if not Again then Check('pending again', D.CanUndo);
        end;
        Check('no more', not D.CanUndoSave);
        for I := 0 to N - 1 do
        begin
          while D.CanUndo and (Random(2) = 0) do D.Undo;
          while D.CanRedo do D.Redo;
          Check('can redo', D.CanRedoSave);
          D.RedoSave(nil, nil, nil);
          if D.NeedRecompare then Compare(D, Opt);
          Same('redo', St[2 * I + 1], not Again);
          if T mod 5 = 0 then Check('backup back', FileExists(Baks[Baks.Count - 1]));
        end;
        if N > 0 then
        begin
          { Changed by somebody else: refuses, and a new comparison forgets it. }
          PutFile(LPath, GetFile(LPath) + 'outside'#10);
          Raised := '';
          try
            D.UndoSave(nil, nil, nil);
          except
            on E: Exception do Raised := E.ClassName;
          end;
          Check('outside change', Raised = 'EHdChanged', Raised);
          Compare(D, Opt);
          Check('forgotten', not D.CanUndoSave and not D.CanRedoSave);
          Check('nothing held', Held = 0);
          { A new decision drops the redo and its file. }
          if (D.Count > 0) and (D.Blocks[0].Count[hdLeft] > 0) then
          begin
            D.TakeBlocks(0, 0, htLeft);
            D.Save(hdRight, '', False, nil, nil, nil);
            if D.NeedRecompare then Compare(D, Opt);
            while D.CanUndo do D.Undo;
            D.UndoSave(nil, nil, nil);
            if D.NeedRecompare then Compare(D, Opt);
            D.TakeBlocks(0, 0, htRight);
            Check('redo dropped', not D.CanRedoSave and (Held = 0));
          end;
        end;
      finally
        Cur := nil;
        D.Free;
      end;
      Check('left behind', Held = 0);
    end;
    for I := 0 to Baks.Count - 1 do SysUtils.DeleteFile(Baks[I]);
  finally
    Baks.Free;
  end;
end;

procedure OptionChecks;
var
  D: THugeDiff;
  O: THdOptions;
  U: string;
  R: THdSaveResult;
  L: Int64;

  procedure Pair(const A, B: RawByteString);
  begin
    PutFile(LPath, A);
    PutFile(RPath, B);
  end;

  function Diffs: Int64;
  begin
    Compare(D, O);
    Check('opt state', D.State = hsDone, D.Error);
    Result := D.DiffTotal;
  end;

  function Wide(const S: string): RawByteString;
  begin
    SetLength(Result, Length(S) * 2 + 2);
    Result[1] := #$FF;
    Result[2] := #$FE;
    if S <> '' then Move(S[1], Result[3], Length(S) * 2);
  end;

begin
  D := THugeDiff.Create;
  try
    O := THdOptions.Default;
    Pair('a'#13#10'b'#13#10, 'a'#10'b'#10);
    Check('eol ignored', Diffs = 0);
    O.IgnoreEol := False;
    Check('eol compared', Diffs = 1);
    O.IgnoreEol := True;

    Pair('Abc  d'#10'x'#10, 'abC d'#10'x'#10);
    Check('case+white differ', Diffs = 1);
    O.IgnoreCase := True;
    Check('white differs', Diffs = 1);
    O.White := hwChanges;
    Check('changes ignored', Diffs = 0);
    Pair('ab c'#10, 'abc'#10);
    Check('changes: ab c <> abc', Diffs = 1);
    O.White := hwAll;
    Check('all white ignored', Diffs = 0);
    O := THdOptions.Default;

    O.IgnoreNumbers := True;
    Pair('t=10 ok'#10, 't=999 ok'#10);
    Check('numbers ignored', Diffs = 0);
    O := THdOptions.Default;

    O.IgnoreBlank := True;
    Pair('a'#10#10#10'b'#10, 'a'#10'b'#10);
    Check('blank ignored', (Diffs = 0) and (D.Count = 1));
    O := THdOptions.Default;
    O.Filter := '^#';
    Pair('# one'#10'b'#10'c'#10, '# two'#10'b'#10'd'#10);
    Check('filter', (Diffs = 1) and (D.Count = 2));
    O := THdOptions.Default;

    U := 'linha '#$00E9#$00E7#$00E3'o'#13#10'fim'#13#10;
    Pair(#$EF#$BB#$BF + UTF8Encode(U), Wide(U));
    Check('utf-8 x utf-16 equal', Diffs = 0);
    Pair(#$EF#$BB#$BF + UTF8Encode(U + 'novo '#$00E1#13#10), Wide(U));
    Check('utf-8 x utf-16 differ', Diffs = 1);
    D.TakeBlocks(0, 0, htLeft);
    R := D.Save(hdRight, '', False, nil, nil, nil);
    Check('converted copy', GetFile(RPath) = Wide(U + 'novo '#$00E1#13#10));
    Check('converted patch', D.Count = 0);
    O.IgnoreCase := True;
    Pair(Wide(#$00C9'x'#13#10), Wide(#$00E9'X'#13#10));
    Check('utf-16 case', Diffs = 0);
    O := THdOptions.Default;

    { Accents only far from the start: bytes are copied as they are. }
    Pair(StringOfChar('x', 70000) + #10 + UTF8Encode(#$00E9) + #10, StringOfChar('x', 90000) + #10'y'#10);
    Diffs;
    D.TakeBlocks(0, D.Count - 1, htLeft);
    D.Save(hdRight, '', False, nil, nil, nil);
    Check('late accents', GetFile(RPath) = GetFile(LPath));
    { Empty target takes the encoding and the breaks of the source. }
    Pair(Wide('a'#10'b'#10), '');
    Diffs;
    D.TakeBlocks(0, D.Count - 1, htLeft);
    D.Save(hdRight, '', False, nil, nil, nil);
    Check('empty target', GetFile(RPath) = Wide('a'#10'b'#10));

    { Edited line. }
    Pair('a'#13#10'b'#13#10'c'#13#10, 'a'#13#10'b'#13#10'd'#13#10);
    Check('edit base', Diffs = 1);
    Check('edit equal line', D.EditLine(hdLeft, -1, 0, 2, 2, 'B2'));
    Check('edit blocks', D.Count = 2);
    D.TakeBlocks(1, 1, htRight);
    R := D.Save(hdLeft, '', False, nil, nil, nil);
    Check('edit saved', GetFile(LPath) = 'a'#13#10'B2'#13#10'd'#13#10, string(GetFile(LPath)));
    Check('edit patched', D.Count = 1);
    Check('edit back to equal', D.EditLine(hdLeft, 0, 0, 0, 0, 'b'));
    D.Save(hdLeft, '', False, nil, nil, nil);
    Check('edit equal again', D.Count = 0);
    { Edited on the left and copied to the right before saving either. }
    D.EditLine(hdLeft, -1, 0, 1, 1, 'new');
    D.TakeBlocks(0, 0, htLeft);
    D.Save(hdRight, '', False, nil, nil, nil);
    Check('edited source copied', GetFile(RPath) = 'new'#13#10'b'#13#10'd'#13#10);
    D.Save(hdLeft, '', False, nil, nil, nil);
    Check('both saved', (GetFile(LPath) = GetFile(RPath)) and (D.Count = 0));

    { A change made by another program is never overwritten. }
    Pair('a'#10'b'#10, 'a'#10'c'#10);
    Diffs;
    D.TakeBlocks(0, 0, htLeft);
    PutFile(RPath, 'a'#10'other program'#10);
    try
      D.Save(hdRight, '', False, nil, nil, nil);
      Check('external change', False);
    except
      on EHdChanged do Check('external change', GetFile(RPath) = 'a'#10'other program'#10);
    end;

    Pair('', 'x'#10'y'#10);
    Check('empty left', (Diffs = 1) and (D.Blocks[0].Count[hdRight] = 2));
    Pair('', '');
    Check('both empty', Diffs = 0);

    Pair('um'#10'dois'#10'a'#$E7#$E3'o'#10, 'um'#10'dois'#10'fim'#10);
    Diffs;
    Check('find', D.FindText(hdLeft, 'DOIS', False, 1, True, L, nil) and (L = 2));
    Check('find case', not D.FindText(hdLeft, 'DOIS', True, 1, True, L, nil));
    Check('find wrap down', D.FindText(hdLeft, 'um', False, 2, True, L, nil, True) and (L = 1));
    Check('find no wrap', not D.FindText(hdLeft, 'um', False, 2, True, L, nil));
    Check('find wrap up', D.FindText(hdLeft, 'dois', False, 1, False, L, nil, True) and (L = 2));
    Check('find up', D.FindText(hdLeft, 'um', False, 3, False, L, nil) and (L = 1));

    D.ExportDiff(Dir + 'out.patch', False, nil, nil);
    Check('patch', Pos(RawByteString('@@ -1,3 +1,3 @@'), GetFile(Dir + 'out.patch')) > 0);
    D.ExportDiff(Dir + 'out.html', True, nil, nil);
    Check('html', Pos(RawByteString('</html>'), GetFile(Dir + 'out.html')) > 0);
    D.SwapSides;
    Check('swap', (D.Info(hdLeft).Path = RPath) and (D.Count = 1));
  finally
    Cur := nil;
    D.Free;
  end;
end;

{ A large block inserted on one side must not turn the rest into differences. }
procedure FarResync;
var
  D: THugeDiff;
  A, B: TStringList;
  I: Integer;
begin
  A := TStringList.Create;
  B := TStringList.Create;
  D := THugeDiff.Create;
  try
    for I := 1 to 20000 do
    begin
      A.Add('line ' + IntToStr(I));
      B.Add('line ' + IntToStr(I));
      if I = 5000 then
        for var K := 1 to 60000 do B.Add('inserted ' + IntToStr(K));
    end;
    B[70000] := 'changed';
    A.SaveToFile(LPath);
    B.SaveToFile(RPath);
    D.MaxWindowLines := 4096;
    Compare(D, THdOptions.Default);
    CheckModel('far', D);
    Check('far blocks', D.Count = 2, IntToStr(D.Count));
    Check('far size', (D.Count > 0) and (D.Blocks[0].Count[hdRight] = 60000));
  finally
    A.Free;
    B.Free;
    Cur := nil;
    D.Free;
  end;
end;

function BlockList(D: THugeDiff): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to D.Count - 1 do
    with D.Blocks[I] do
      Result := Result + Format(' %d+%d/%d+%d', [Line[hdLeft], Count[hdLeft], Line[hdRight], Count[hdRight]]);
  Result := Trim(Result);
end;

{ ref\winmerge_pairs.txt: "left|right|differences", as WinMerge 2.16 reports them. Each number is
  a line, "7*3" the same line three times. }
procedure WinMergePairs;
var
  D: THugeDiff;
  Ref: TStringList;
  F, Got: string;
  P: TArray<string>;
  I, Bad: Integer;

  function Lines(const S: string): RawByteString;
  var
    X: string;
    Q: TArray<string>;
    K: Integer;
    B: TStringBuilder;
  begin
    B := TStringBuilder.Create;
    try
      for X in S.Split([' ']) do
      begin
        Q := X.Split(['*']);
        if Length(Q) = 1 then Q := Q + ['1'];
        for K := 1 to StrToInt(Q[1]) do B.Append('line ').Append(Q[0]).Append(#13#10);
      end;
      Result := RawByteString(B.ToString);
    finally
      B.Free;
    end;
  end;

begin
  F := '..\agent\ref\winmerge_pairs.txt';
  if not FileExists(F) then F := ExtractFilePath(ParamStr(0)) + F;
  Check('winmerge reference', FileExists(F), F);
  if not FileExists(F) then Exit;
  Ref := TStringList.Create;
  D := THugeDiff.Create;
  try
    Ref.LoadFromFile(F);
    Bad := 0;
    for I := 0 to Ref.Count - 1 do
    begin
      P := Ref[I].Split(['|']);
      D.CloseViews;
      PutFile(LPath, Lines(P[0]));
      PutFile(RPath, Lines(P[1]));
      Compare(D, THdOptions.Default);
      CheckModel('winmerge ' + IntToStr(I + 1), D);
      Got := BlockList(D);
      if Got = P[2] then Continue;
      Inc(Bad);
      if Bad <= 3 then Writeln(I + 1, ' expected ', Copy(P[2], 1, 200), #13#10'  got ', Copy(Got, 1, 200));
    end;
    Check('same as WinMerge', (Bad = 0) and (Ref.Count > 80), Format('%d of %d', [Bad, Ref.Count]));
  finally
    Ref.Free;
    Cur := nil;
    D.Free;
  end;
end;

{ Edited lines among identical lines. }
procedure RepeatedLines;
var
  D: THugeDiff;
  A, B: TStringList;
  T, I, K, N, Edits, Bad: Integer;
  Sum: Int64;
  Marked: TArray<Boolean>;

  procedure Run(const AName: string);
  begin
    D.CloseViews;
    A.SaveToFile(LPath);
    B.SaveToFile(RPath);
    Compare(D, THdOptions.Default);
    CheckModel(AName, D);
  end;

  procedure Dump(const AName: string);
  var
    I: Integer;
  begin
    Write(AName, ' of ', A.Count, ':');
    for I := 0 to Min(D.Count, 12) - 1 do
      with D.Blocks[I] do
        Write(Format(' %d+%d/%d+%d', [Line[hdLeft], Count[hdLeft], Line[hdRight], Count[hdRight]]));
    Writeln;
  end;

  { Every block has the same lines on both sides and only edited ones. }
  function InPlace: Boolean;
  var
    I: Integer;
    J, Sum: Int64;
    Q: THdBlock;
  begin
    Result := True;
    Sum := 0;
    for I := 0 to D.Count - 1 do
    begin
      Q := D.Blocks[I];
      if (Q.Line[hdLeft] <> Q.Line[hdRight]) or (Q.Count[hdLeft] <> Q.Count[hdRight]) then Exit(False);
      Inc(Sum, Q.Count[hdLeft]);
      for J := 0 to Q.Count[hdLeft] - 1 do
        if not Marked[Q.Line[hdLeft] + J] then Exit(False);
    end;
    Result := Sum = Edits;
  end;

begin
  A := TStringList.Create;
  B := TStringList.Create;
  D := THugeDiff.Create;
  try
    { The reported case: lines 4 to 9 are the same, 4 and 14 changed. }
    for I := 1 to 40 do
      if (I >= 4) and (I <= 9) then A.Add('same') else A.Add('line ' + IntToStr(I));
    B.Assign(A);
    A[3] := 'edited 4';
    A[13] := 'edited 14';
    Edits := 2;
    SetLength(Marked, 41);
    Marked[4] := True;
    Marked[14] := True;
    Run('repeated');
    Check('repeated in place', InPlace and (D.DiffTotal = 2) and (D.DiffLines = 2), IntToStr(D.DiffTotal));

    Bad := 0;
    for T := 1 to 600 do
    begin
      RandSeed := T;
      A.Clear;
      N := 20 + Random(400);
      if T mod 20 = 0 then N := 5000 + Random(20000);   { runs longer than the first window }
      while A.Count < N do
      begin
        K := 1 + Random(12);
        if T mod 20 = 0 then K := 1 + Random(6000);
        for I := 1 to K do
          if T mod 3 = 0 then A.Add('pair ' + IntToStr(I and 1)) else A.Add('run ' + IntToStr(T));
        if T mod 5 <> 0 then A.Add('unique ' + IntToStr(A.Count));
      end;
      B.Assign(A);
      Marked := nil;
      SetLength(Marked, A.Count + 1);
      Edits := 0;
      for I := 1 to 1 + Random(6) do
      begin
        K := Random(A.Count);
        if Marked[K + 1] then Continue;
        Marked[K + 1] := True;
        Inc(Edits);
        { One file edited, as a copy that was changed. }
        if Odd(T div 2) then A[K] := 'left ' + IntToStr(K) else B[K] := 'right ' + IntToStr(K);
      end;
      Run('runs ' + IntToStr(T));
      { Where each one appears is WinMerge's choice (WinMergePairs); never more lines than edited. }
      Sum := 0;
      for I := 0 to D.Count - 1 do Inc(Sum, D.Blocks[I].Count[hdLeft] + D.Blocks[I].Count[hdRight]);
      if Sum > 2 * Edits then
      begin
        Inc(Bad);
        if Bad <= 5 then Dump(IntToStr(T) + ' edits ' + IntToStr(Edits));
      end;
    end;
    Check('runs only edited lines', Bad = 0, Format('%d of 600', [Bad]));

    { A line really inserted before a long run stays one inserted line. }
    A.Clear;
    for I := 1 to 9000 do A.Add('same');
    A.Add('end');
    B.Assign(A);
    B.Insert(0, 'new');
    Run('inserted before run');
    if D.Count <> 1 then Dump('inserted before run');
    Check('inserted before run', (D.Count = 1) and (D.Blocks[0].Count[hdLeft] = 0) and
      (D.Blocks[0].Count[hdRight] = 1) and (D.Blocks[0].Line[hdRight] = 1), IntToStr(D.Count));
  finally
    A.Free;
    B.Free;
    Cur := nil;
    D.Free;
  end;
end;

procedure Bench(AMb: Integer);
var
  F1, F2: TFileStream;
  Buf1, Buf2: TStringBuilder;
  N, I: Int64;
  D: THugeDiff;
  T: Cardinal;
  A: RawByteString;
  Ln: string;

  procedure Flush1;
  begin
    A := RawByteString(Buf1.ToString);
    F1.WriteBuffer(A[1], Length(A));
    Buf1.Clear;
    A := RawByteString(Buf2.ToString);
    F2.WriteBuffer(A[1], Length(A));
    Buf2.Clear;
  end;

begin
  if not FileExists(LPath) or not FileExists(RPath) then
  begin
    F1 := TFileStream.Create(LPath, fmCreate);
    F2 := TFileStream.Create(RPath, fmCreate);
    Buf1 := TStringBuilder.Create;
    Buf2 := TStringBuilder.Create;
    I := 0;
    N := Int64(AMb) * 1024 * 1024;
    while F1.Size < N do
    begin
      Inc(I);
      Ln := Format('2026-12-27 10:%.2d:%.2d.%.3d INFO worker-%d request %d finished in %d ms',
        [I div 60000 mod 60, I div 1000 mod 60, I mod 1000, I mod 16, I, I * 7 mod 900]);
      Buf1.Append(Ln).Append(#13#10);
      if I mod 20000 = 0 then Ln := Ln + ' changed';
      if I mod 70000 <> 0 then Buf2.Append(Ln).Append(#13#10);
      if I mod 90000 = 0 then Buf2.Append('extra line').Append(#13#10);
      if I and $FFFF = 0 then Flush1;
    end;
    Flush1;
    F1.Free;
    F2.Free;
    Buf1.Free;
    Buf2.Free;
  end;
  D := THugeDiff.Create;
  try
    T := GetTickCount;
    Compare(D, THdOptions.Default);
    T := Max(1, GetTickCount - T);
    Writeln(Format('compare: %d MB + %d MB in %d ms (%.0f MB/s, both sides), %d differences, state %d %s',
      [D.Info(hdLeft).Size shr 20, D.Info(hdRight).Size shr 20, T,
       D.BytesTotal / 1048576 / T * 1000, D.DiffTotal, Ord(D.State), D.Error]));
    T := GetTickCount;
    D.ReadLines(hdLeft, D.EndLine(hdLeft) div 2, 60, 4096);
    Writeln('middle page: ', GetTickCount - T, ' ms');
    { So' a ultima diferenca, no fim do arquivo. }
    D.TakeBlocks(D.Count - 1, D.Count - 1, htLeft);
    T := GetTickCount;
    D.Save(hdRight, '', False, nil, nil, nil);
    Writeln('save last block: ', GetTickCount - T, ' ms, left: ', D.Count);
    D.TakeBlocks(0, D.Count - 1, htLeft);
    T := GetTickCount;
    D.Save(hdRight, '', True, nil, nil, nil);
    Writeln('save all (new file + backup): ', GetTickCount - T, ' ms, left: ', D.Count);
  finally
    Cur := nil;
    D.Free;
  end;
  Writeln('peak MB: ', GetHeapStatus.TotalCommitted shr 20);
end;

{ A procura contra uma referencia simples, linha a linha: codificacoes, letras que mudam de
  tamanho entre maiuscula e minuscula, ocorrencias na borda dos blocos lidos. }
procedure FindChecks;
const
  cAlpha: array[0..11] of string = ('a', 'A', 'b', 'B', 'c', ' ', #$E7, #$C7, #$E3, 'x', '1', ';');
type
  TEncKind = (ekAnsi, ekUtf8, ekU16LE, ekU16BE);
var
  D: THugeDiff;
  Lines: TArray<string>;
  K: TEncKind;
  Round, I, J, Tests: Integer;
  T: string;
  Raw: RawByteString;
  Case_, Down, Wrap, Ok: Boolean;
  From, L, Want: Int64;

  procedure Pair(const A, B: RawByteString);
  begin
    PutFile(LPath, A);
    PutFile(RPath, B);
  end;

  function Enc(const S: string): RawByteString;
  var
    B: TBytes;
    E: TEncoding;
  begin
    case K of
      ekUtf8: E := TEncoding.UTF8;
      ekU16LE: E := TEncoding.Unicode;
      ekU16BE: E := TEncoding.BigEndianUnicode;
    else
      E := TEncoding.ANSI;
    end;
    B := E.GetBytes(S);
    if K <> ekAnsi then B := E.GetPreamble + B;
    SetLength(Result, Length(B));
    if B <> nil then Move(B[0], Result[1], Length(B));
  end;

  function Rand(AMax: Integer): string;
  begin
    Result := '';
    for var Q := 1 to Random(AMax) do Result := Result + cAlpha[Random(Length(cAlpha))];
  end;

  function Has(const ALine: Int64): Boolean;
  begin
    if Case_ then Result := Pos(T, Lines[ALine - 1]) > 0
    else Result := Pos(AnsiLowerCase(T), AnsiLowerCase(Lines[ALine - 1])) > 0;
  end;

  function Reference: Int64;
  var
    N, C: Int64;
  begin
    N := Length(Lines);
    if Down then
    begin
      C := From;
      while C <= N do if Has(C) then Exit(C) else Inc(C);
      if Wrap then
      begin
        C := 1;
        while C < From do if Has(C) then Exit(C) else Inc(C);
      end;
    end
    else
    begin
      C := From;
      while C >= 1 do if Has(C) then Exit(C) else Dec(C);
      if Wrap then
      begin
        C := N;
        while C > From do if Has(C) then Exit(C) else Dec(C);
      end;
    end;
    Result := 0;
  end;

begin
  D := THugeDiff.Create;
  try
    for K := Low(TEncKind) to High(TEncKind) do
      for Round := 1 to 12 do
      begin
        SetLength(Lines, 1 + Random(400));
        { Primeira linha acentuada e longa: a codificacao fica clara para a deteccao. }
        for I := 0 to High(Lines) do Lines[I] := Rand(60);
        Lines[0] := 'cora'#$E7#$E3'o do arquivo, primeira linha';
        T := '';
        for I := 0 to High(Lines) do
          T := T + Lines[I] + IfThen((I < High(Lines)) or (Round and 1 = 0), #13#10);
        if (Round and 1 = 1) and (Lines[High(Lines)] = '') then Lines[High(Lines)] := 'fim';
        if (Round and 1 = 1) and T.EndsWith(#13#10) then T := T + 'fim';
        Raw := Enc(T);
        Pair(Raw, Raw + Raw);
        Compare(D, THdOptions.Default);
        Ok := D.EndLine(hdLeft) = Length(Lines);
        Check('find lines', Ok, Format('%d <> %d', [D.EndLine(hdLeft), Length(Lines)]));
        if not Ok then Continue;
        for Tests := 1 to 120 do
        begin
          J := Random(Length(Lines));
          if (Random(3) > 0) and (Lines[J] <> '') then
            T := Copy(Lines[J], 1 + Random(Length(Lines[J])), 1 + Random(9))
          else
            T := Rand(6) + cAlpha[Random(Length(cAlpha))];
          if Random(2) = 0 then T := AnsiUpperCase(T);
          Case_ := Random(3) = 0;
          Down := Random(2) = 0;
          Wrap := Random(2) = 0;
          From := 1 + Random(Length(Lines));
          Want := Reference;
          D.FindText(hdLeft, T, Case_, From, Down, L, nil, Wrap);
          Check('find random', L = Want, Format('enc %d "%s" case %d down %d wrap %d from %d: %d <> %d',
            [Ord(K), T, Ord(Case_), Ord(Down), Ord(Wrap), From, L, Want]));
        end;
      end;

    { Uma ocorrencia por vez em volta da borda de 8 MB, com linhas curtas e com uma linha so'. }
    for J := 0 to 1 do
      for I := -14 to 3 do
      begin
        SetLength(Raw, 20 * 1024 * 1024);
        FillChar(Raw[1], Length(Raw), 'n');
        if J = 0 then
          for var Q := 1 to Length(Raw) div 64 do Raw[Q * 64] := #10;
        Want := 8 * 1024 * 1024 + 40 + I * 5;
        if J = 0 then Want := Want div 64 * 64 + 2 + (I + 14) mod 40;
        if I >= -1 then Want := Int64(I + 1) * 4 * 1024 * 1024 + 20;
        if I = 3 then Want := Length(Raw) - 10;
        Move(PAnsiChar('Needle nn')^, Raw[Want], 9);
        Pair(Raw, Raw);
        Compare(D, THdOptions.Default);
        if J = 0 then Want := (Want - 1) div 64 + 1 else Want := 1;
        Check('find edge down', D.FindText(hdLeft, 'NEEDLE NN', False, 1, True, L, nil) and (L = Want),
          Format('%d %d: %d <> %d', [J, I, L, Want]));
        Check('find edge up', D.FindText(hdLeft, 'needle nn', False, D.EndLine(hdLeft), False, L, nil) and
          (L = Want), Format('%d %d: %d <> %d', [J, I, L, Want]));
        Check('find edge none', not D.FindText(hdLeft, 'needle nnz', False, 1, True, L, nil, True));
      end;
  finally
    Cur := nil;
    D.Free;
  end;
end;

{ Velocidade da procura: arquivo ja' em ALeft, comparado consigo mesmo. }
procedure BenchFind(const APath, AText: string);
var
  D: THugeDiff;
  L: Int64;
  T: Cardinal;
  K: Integer;
begin
  LPath := APath;
  RPath := APath + '.copy';
  D := THugeDiff.Create;
  try
    Compare(D, THdOptions.Default);
    for K := 0 to 3 do
    begin
      { Abrir sem buffer faz o Windows descartar o cache: mede a leitura do disco. }
      if ParamStr(4) = 'cold' then
        CloseHandle(CreateFile(PChar(APath), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil,
          OPEN_EXISTING, FILE_FLAG_NO_BUFFERING, 0));
      T := GetTickCount;
      if K < 3 then
        D.FindText(hdLeft, AText, False, 1, True, L, nil, True)
      else
        D.FindText(hdLeft, AText, False, D.EndLine(hdLeft), False, L, nil, True);
      T := Max(1, GetTickCount - T);
      Writeln(Format('find "%s" up=%d: line %d, %d ms, %.0f MB/s', [AText, Ord(K = 3), L, T,
        D.Info(hdLeft).Size / 1048576 / T * 1000]));
    end;
  finally
    Cur := nil;
    D.Free;
  end;
end;

{ What the export should write, line by line, from the blocks and the two files. }
function ExportOracle(D: THugeDiff; const O: TDxOptions; ASides: TDxSides; out ALines: Int64): RawByteString;
var
  X: array[THdSide] of TArray<RawByteString>;
  I: Integer;
  Row: Int64;
  B: THdBlock;
  S: THdSide;
  K: THdKind;
  T, Line: RawByteString;
  Some: Boolean;
begin
  X[hdLeft] := SplitRaw(GetFile(LPath));
  X[hdRight] := SplitRaw(GetFile(RPath));
  Result := '';
  ALines := 0;
  if O.Format <> dfPlain then Result := #$EF#$BB#$BF;
  if O.Format = dfCsv then
  begin
    Result := Result + '"kind"';
    for S in ASides do Result := Result + ';"n' + RawByteString(IntToStr(Ord(S))) + '";"t' + RawByteString(IntToStr(Ord(S))) + '"';
    Result := Result + #13#10;
  end;
  for I := 0 to D.Count - 1 do
  begin
    B := D.Blocks[I];
    B.Take := htNone;
    for Row := 0 to B.Rows - 1 do
    begin
      K := B.Kind;
      if K = hkChanged then
        if Row >= B.Count[hdLeft] then K := hkOnlyRight
        else if Row >= B.Count[hdRight] then K := hkOnlyLeft;
      if not (K in O.Kinds) then Continue;
      Line := '"' + RawByteString(O.KindNames[K]) + '"';
      Some := False;
      for S in ASides do
      begin
        if Row >= B.Count[S] then
        begin
          Line := Line + ';;';
          Continue;
        end;
        Some := True;
        Inc(ALines);
        T := X[S][B.Line[S] - 1 + Row];
        while (T <> '') and (T[Length(T)] in [#10, #13]) do SetLength(T, Length(T) - 1);
        case O.Format of
          dfPlain: Result := Result + T + #13#10;
          dfMarked: Result := Result + '[' + RawByteString(O.KindNames[K]) + '] ' + RawByteString(IfThen(S = hdLeft, '-', '+')) +
            ' ' + RawByteString(IntToStr(B.Line[S] + Row)) + ': ' + T + #13#10;
        else
          Line := Line + ';' + RawByteString(IntToStr(B.Line[S] + Row)) + ';"' +
            RawByteString(StringReplace(string(T), '"', '""', [rfReplaceAll])) + '"';
        end;
      end;
      if (O.Format = dfCsv) and Some then Result := Result + Line + #13#10;
    end;
  end;
end;

procedure ExportChecks;
var
  D: THugeDiff;
  O: TDxOptions;
  I, J: Integer;
  K: THdKind;
  S: THdSide;
  N, M: Int64;
  Want: RawByteString;
  Out1: string;
  L, R: RawByteString;

  function U16(const T: string): RawByteString;
  begin
    SetString(Result, PAnsiChar(PChar(T)), Length(T) * 2);
  end;

  function Left(const AMask: string): Integer;
  var
    F: TSearchRec;
  begin
    Result := 0;
    if FindFirst(Dir + AMask, faAnyFile, F) <> 0 then Exit;
    repeat Inc(Result) until FindNext(F) <> 0;
    FindClose(F);
  end;

begin
  Out1 := Dir + 'exp.txt';
  D := THugeDiff.Create;
  try
    O := TDxOptions.Default;
    for K := Low(THdKind) to High(THdKind) do O.KindNames[K] := 'k' + IntToStr(Ord(K));
    O.HeadKind := 'kind';
    for S := hdLeft to hdRight do
    begin
      O.HeadLine[S] := 'n' + IntToStr(Ord(S));
      O.HeadText[S] := 't' + IntToStr(Ord(S));
    end;
    for I := 1 to 60 do
    begin
      RandSeed := I;
      MakePair(200 + Random(2000), 50 + Random(100000), Random(60), Random(12), #13#10, Random(3) = 0);
      Compare(D, THdOptions.Default);
      { A decision does not change what is exported. }
      if (I mod 4 = 0) and (D.Count > 0) then D.TakeBlocks(0, D.Count div 2, htLeft);
      for J := 1 to 12 do
      begin
        O.Format := TDxFormat(J mod 3);
        O.Split := Random(4) = 0;
        case Random(3) of
          0: O.Sides := [hdLeft];
          1: O.Sides := [hdRight];
        else
          O.Sides := [hdLeft, hdRight];
        end;
        O.Kinds := [];
        for K := hkChanged to hkMoved do
          if Random(3) > 0 then Include(O.Kinds, K);
        N := DxExport(D, Out1, O, nil, nil);
        Check(Format('count %d %d', [I, J]), N = DxTotal(DxCount(D), O.Kinds, O.Sides));
        if O.Split and (O.Sides = [hdLeft, hdRight]) then
        begin
          M := 0;
          for S := hdLeft to hdRight do
          begin
            Want := ExportOracle(D, O, [S], N);
            Inc(M, N);
            Check(Format('split %d %d', [I, J]), GetFile(DxSplitPath(Out1, S)) = Want);
          end;
          Check(Format('split lines %d %d', [I, J]), M = DxTotal(DxCount(D), O.Kinds, O.Sides));
        end
        else
        begin
          Want := ExportOracle(D, O, O.Sides, M);
          Check(Format('export %d %d', [I, J]), (GetFile(Out1) = Want) and (M = N),
            Format('fmt %d, %d bytes, expected %d', [Ord(O.Format), Length(GetFile(Out1)), Length(Want)]));
        end;
      end;
    end;

    { Quotes, semicolons, ANSI accents and a file without the last break. }
    PutFile(LPath, 'a'#10'x "q";y '#$E9#10'z'#10'last');
    PutFile(RPath, 'a'#10'X'#10'z'#10'other'#10'more'#10);
    Compare(D, THdOptions.Default);
    O := TDxOptions.Default;
    O.KindNames[hkChanged] := 'C';
    O.KindNames[hkOnlyRight] := 'R';
    O.Format := dfCsv;
    N := DxExport(D, Out1, O, nil, nil);
    Check('csv text', (N = 5) and (GetFile(Out1) = #$EF#$BB#$BF'"";"";"";"";""'#13#10 +
      '"C";2;"x ""q"";y '#$C3#$A9'";2;"X"'#13#10'"C";4;"last";4;"other"'#13#10'"R";;;5;"more"'#13#10), string(GetFile(Out1)));
    O.Format := dfPlain;
    O.Sides := [hdLeft];
    DxExport(D, Out1, O, nil, nil);
    Check('plain keeps the bytes', GetFile(Out1) = 'x "q";y '#$E9#10'last'#10);

    { UTF-16 on one side: same bytes alone, UTF-8 when both go to one file. }
    L := #$FF#$FE + U16('a'#13#10'caf'#$E9' '#$4E2D#13#10'z'#13#10);
    R := #$EF#$BB#$BF'a'#13#10'tea'#13#10'z'#13#10;
    PutFile(LPath, L);
    PutFile(RPath, R);
    Compare(D, THdOptions.Default);
    Check('utf-16 blocks', D.Count = 1);
    DxExport(D, Out1, O, nil, nil);
    Check('utf-16 alone', GetFile(Out1) = #$FF#$FE + U16('caf'#$E9' '#$4E2D#13#10));
    O.Sides := [hdLeft, hdRight];
    DxExport(D, Out1, O, nil, nil);
    Check('mixed goes to utf-8', GetFile(Out1) = #$EF#$BB#$BF'caf'#$C3#$A9' '#$E4#$B8#$AD#13#10'tea'#13#10);

    { Too many differences: blocks swallow equal lines, which must not come out. }
    L := '';
    R := '';
    for I := 1 to 4000 do
    begin
      L := L + 'same ' + RawByteString(IntToStr(I)) + #10;
      R := R + 'same ' + RawByteString(IntToStr(I)) + #10;
      L := L + 'old ' + RawByteString(IntToStr(I)) + #10;
      R := R + 'new ' + RawByteString(IntToStr(I)) + #10;
    end;
    PutFile(LPath, L);
    PutFile(RPath, R);
    D.MaxBlocks := 100;
    Compare(D, THdOptions.Default);
    Check('grouped', D.Grouped);
    O.Sides := [hdRight];
    N := DxExport(D, Out1, O, nil, nil);
    Check('grouped exports only differences', (N = 4000) and (Pos('same', string(GetFile(Out1))) = 0), IntToStr(N));
    D.MaxBlocks := 4000000;

    { Cancelled or changed outside: the file that was there stays, and nothing is left behind. }
    L := '';
    for I := 1 to 400000 do L := L + 'line of the left side ' + RawByteString(IntToStr(I)) + #10;
    PutFile(LPath, L);
    PutFile(RPath, 'one'#10);
    Compare(D, THdOptions.Default);
    PutFile(Out1, 'precious');
    O.Sides := [hdLeft];
    M := 0;
    try
      DxExport(D, Out1, O, function: Boolean begin Result := M > 0 end,
        procedure(const ADone, ATotal: Int64) begin M := ADone end);
      Check('should be cancelled', False);
    except
      on EHdCancelled do Check('cancelled half way', M > 0);
    end;
    Check('cancel keeps the old file', (GetFile(Out1) = 'precious') and (Left('ff_*') = 0));
    PutFile(LPath, L + 'x');
    try
      DxExport(D, Out1, O, nil, nil);
      Check('should be refused', False);
    except
      on EHdChanged do Check('changed file refused', GetFile(Out1) = 'precious');
    end;

    { Cleared: as if just created, files free, and usable again. }
    D.Clear;
    Check('clear', (D.State = hsIdle) and (D.Count = 0) and (D.DiffTotal = 0) and (D.Info(hdLeft).Path = '') and
      (D.EndLine(hdLeft) = -1) and not D.CanUndo and not D.CanUndoSave and (D.KindCounts[hkOnlyLeft] = 0) and
      (D.BytesDone = 0));
    Check('files are free', SysUtils.DeleteFile(LPath) and SysUtils.DeleteFile(RPath));
    PutFile(LPath, 'a'#10'b'#10);
    PutFile(RPath, 'a'#10'c'#10);
    Compare(D, THdOptions.Default);
    Check('compares again', (D.State = hsDone) and (D.Count = 1));
    { Clear in the middle of a comparison. }
    PutFile(LPath, L + L + L + L);
    PutFile(RPath, L + L + L + 'z' + L);
    for I := 1 to 10 do
    begin
      D.Start(LPath, RPath, THdOptions.Default);
      Sleep(I);
      D.Clear;
      Check('clear while running', (D.State = hsIdle) and (D.Count = 0));
    end;
  finally
    Cur := nil;
    D.Free;
    SysUtils.DeleteFile(Out1);
    for S := hdLeft to hdRight do SysUtils.DeleteFile(DxSplitPath(Out1, S));
  end;
end;

{ No parameter: all of them. Each part has its own folder, so parts can run at the same time. }
function Part(const AName: string): Boolean;
begin
  Result := (ParamCount = 0) or SameText(ParamStr(1), AName);
end;

var
  K: Integer;

begin
  Dir := IncludeTrailingPathDelimiter(EnsureFastFileTempSubDir('hugediff_test' + ParamStr(1)));
  LPath := Dir + 'left.txt';
  RPath := Dir + 'right.txt';
  try
    if ParamStr(1) = 'bench' then
    begin
      if ParamCount > 2 then
      begin
        LPath := IncludeTrailingPathDelimiter(ParamStr(3)) + 'left.log';
        RPath := IncludeTrailingPathDelimiter(ParamStr(3)) + 'right.log';
      end;
      Bench(StrToInt(ParamStr(2)));
      Exit;
    end;
    { Lists the differences of two files, which are only read. }
    if ParamStr(1) = 'diff' then
    begin
      { Not in LPath/RPath: those are deleted at the end. }
      Cur := THugeDiff.Create;
      Cur.Start(ParamStr(2), ParamStr(3), THdOptions.Default);
      Cur.WaitDone;
      Writeln('state ', Ord(Cur.State), ' ', Cur.Error, ', differences ', Cur.DiffTotal, ', lines ', Cur.DiffLines);
      for var I := 0 to Min(Cur.Count, 20) - 1 do
        with Cur.Blocks[I] do
          Writeln(Format('left %d +%d   right %d +%d', [Line[hdLeft], Count[hdLeft], Line[hdRight], Count[hdRight]]));
      FreeAndNil(Cur);
      Exit;
    end;
    { All pairs <n>a.txt / <n>b.txt of a folder, one line for each, to compare with other programs. }
    if ParamStr(1) = 'pairs' then
    begin
      Cur := THugeDiff.Create;
      K := 0;
      while FileExists(IncludeTrailingPathDelimiter(ParamStr(2)) + IntToStr(K) + 'a.txt') do
      begin
        Cur.Start(IncludeTrailingPathDelimiter(ParamStr(2)) + IntToStr(K) + 'a.txt',
          IncludeTrailingPathDelimiter(ParamStr(2)) + IntToStr(K) + 'b.txt', THdOptions.Default);
        Cur.WaitDone;
        Writeln(BlockList(Cur));
        Inc(K);
      end;
      FreeAndNil(Cur);
      Exit;
    end;
    if ParamStr(1) = 'find' then
    begin
      BenchFind(ParamStr(2), ParamStr(3));
      Exit;
    end;
    if Part('options') then OptionChecks;
    if Part('far') then FarResync;
    if Part('repeated') then RepeatedLines;
    if Part('winmerge') then WinMergePairs;
    if Part('texts') then FindChecks;
    if Part('export') then ExportChecks;
    if Part('undo1') then SaveUndo(1000, 1024);
    if Part('undo2') then SaveUndo(2000, 2024);
    if Part('undo3') then SaveUndo(3000, 3024);
    if Part('undo4') then SaveUndo(4000, 4024);
    if Part('merges1') then RandomMerges(1, 100);
    if Part('merges2') then RandomMerges(101, 200);
    if Part('merges3') then RandomMerges(201, 300);
    if Part('merges4') then RandomMerges(301, 400);
  except
    on E: Exception do
    begin
      Inc(Failures);
      Writeln('EXCEPTION ', E.ClassName, ': ', E.Message);
    end;
  end;
  SysUtils.DeleteFile(LPath);
  SysUtils.DeleteFile(RPath);
  SysUtils.DeleteFile(Dir + 'out.patch');
  SysUtils.DeleteFile(Dir + 'out.html');
  Writeln('HugeDiffTest: ', Checks, ' checks, ', Failures, ' failures');
  if Failures > 0 then Halt(1);
end.
