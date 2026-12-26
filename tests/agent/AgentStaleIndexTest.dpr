program AgentStaleIndexTest;

{ Agent reads must not use a stale line index. Another program that changes the
  file must never make the agent return the wrong line. A log that only grew
  may still use the indexed prefix, after that prefix is checked.

  AgentStaleIndexTest            the checks
  AgentStaleIndexTest bench MB   times on a generated log of MB megabytes }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, Math, UnConsts, UnUtils, uFastFilePaths, uAgentTools;

const
  { Prefix A: 10 lines of 30 chars + LF = 310 bytes.
    Prefix B: 20 lines of 14 chars + LF = 300, plus one 9-char line + LF = 310.
    Same prefix size, more lines: old offsets in the suffix still fall on a
    line start, but on a different line number. }
  PREFIX_BYTES = 310;

var
  Dir, Path, OtherPath: string;
  Checks, Failures: Integer;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  Writeln('FAIL ', AName, '  ', AInfo);
  Flush(Output);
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

function LineText(I: Integer): AnsiString;
begin
  Result := AnsiString(Format('L%.4d-', [I])) + AnsiString(StringOfChar('x', 24));
end;

function PrefixA: RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to 10 do
    Result := Result + AnsiString('A' + Format('%.2d', [I]) + StringOfChar('-', 27)) + #10;
end;

function PrefixB: RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to 20 do
    Result := Result + AnsiString('B' + Format('%.2d', [I]) + StringOfChar('=', 11)) + #10;
  Result := Result + 'B-EXTRA!!' + #10;
end;

function Suffix(AFrom, ATo: Integer): RawByteString;
var
  I: Integer;
begin
  Result := '';
  for I := AFrom to ATo do
    Result := Result + LineText(I) + #10;
end;

function ComposeOriginal(ALast: Integer): RawByteString;
begin
  Result := PrefixA + Suffix(11, ALast);
end;

function ComposeRewritten(ALast: Integer): RawByteString;
begin
  Result := PrefixB + Suffix(11, ALast);
end;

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

function ModelLine(const S: RawByteString; ALine: Int64): AnsiString;
var
  St: TArray<Int64>;
  A, B: Int64;
begin
  Result := '';
  St := LineStarts(S);
  if (ALine < 1) or (ALine > Length(St)) then Exit;
  A := St[ALine - 1];
  if ALine < Length(St) then
    B := St[ALine] - 1
  else
    B := Length(S) + 1;
  if (B > A) and (B - 1 <= Length(S)) and (S[B - 1] = #10) then Dec(B);
  if B > A then
    Result := Copy(S, A, B - A);
end;

procedure WriteIndex(const AFile: string; ADense, ASparse: Boolean);
var
  St: TArray<Int64>;
  S: RawByteString;
  Rec: AnsiString;
  I: Integer;
  Sz: Int64;
  Wt: TFileTime;
begin
  DropIndex;
  S := LoadBytes(AFile);
  St := LineStarts(S);
  if ADense then
  begin
    SetLength(S, Length(St) * 20);
    for I := 0 to High(St) do
    begin
      Rec := AnsiString(Format('%18d', [St[I]])) + #13#10;
      Move(Rec[1], S[I * 20 + 1], 20);
    end;
    SaveBytes(FastFileExeDirPath(TEMPFILE), S);
  end;
  if ASparse then
  begin
    S := '';
    I := 0;
    while I <= High(St) do
    begin
      S := S + AnsiString(Format('%18d', [St[I]])) + #13#10;
      Inc(I, CKPT_INTERVAL);
    end;
    SaveBytes(FastFileExeDirPath(TEMP_CKPT_FILE), S);
  end;
  GetFileSizeAndWriteTime(AFile, Sz, Wt);
  SaveLineIndexCache(AFile, Sz, Length(St), Wt);
end;

function AgentLine(const AFile: string; ALine: Int64; const AIndexPath: string): AnsiString;
var
  Raw: TAgentRawLines;
begin
  Result := '';
  Raw := AgentReadRawLines(AFile, ALine, 1, AIndexPath, nil);
  if Length(Raw) > 0 then
    Result := Raw[0].Raw;
end;

procedure ExpectLine(const AName, AFile: string; ALine: Int64; const AIndexPath: string);
var
  Want, Got: AnsiString;
  Body: RawByteString;
begin
  Body := LoadBytes(AFile);
  Want := ModelLine(Body, ALine);
  Got := AgentLine(AFile, ALine, AIndexPath);
  Check(AName, Got = Want, Format('line %d want [%s] got [%s]', [ALine, string(Want), string(Got)]));
end;

procedure ValidIndex;
var
  Idx: string;
begin
  SaveBytes(Path, ComposeOriginal(4000));
  WriteIndex(Path, True, True);
  Idx := FastFileExeDirPath(TEMPFILE);
  ExpectLine('dense valid, line 1', Path, 1, Idx);
  ExpectLine('dense valid, line 11', Path, 11, Idx);
  ExpectLine('dense valid, line 2000', Path, 2000, Idx);
  WriteIndex(Path, False, True);
  Idx := FastFileExeDirPath(TEMP_CKPT_FILE);
  ExpectLine('sparse valid, line 11', Path, 11, Idx);
  ExpectLine('sparse valid, line 2000', Path, 2000, Idx);
end;

{ Same prefix size, more lines: the old suffix offset is still a line start. }
procedure PrefixRewritten;
var
  Idx: string;
begin
  Check('prefix sizes match', Length(PrefixA) = PREFIX_BYTES);
  Check('prefix B size', Length(PrefixB) = PREFIX_BYTES);
  SaveBytes(Path, ComposeOriginal(4000));
  WriteIndex(Path, True, False);
  Idx := FastFileExeDirPath(TEMPFILE);
  ExpectLine('before rewrite, line 11', Path, 11, Idx);
  SaveBytes(Path, ComposeRewritten(4000));
  ExpectLine('dense after prefix rewrite, line 11', Path, 11, Idx);
  ExpectLine('dense after prefix rewrite, line 22', Path, 22, Idx);
  ExpectLine('dense after prefix rewrite, line 2000', Path, 2000, Idx);
  SaveBytes(Path, ComposeOriginal(4000));
  WriteIndex(Path, False, True);
  SaveBytes(Path, ComposeRewritten(4000));
  Idx := FastFileExeDirPath(TEMP_CKPT_FILE);
  ExpectLine('sparse after prefix rewrite, line 11', Path, 11, Idx);
  ExpectLine('sparse after prefix rewrite, line 2000', Path, 2000, Idx);
end;

procedure EarlyLineGrew;
var
  Idx: string;
  Body: RawByteString;
begin
  SaveBytes(Path, ComposeOriginal(4000));
  WriteIndex(Path, True, True);
  Idx := FastFileExeDirPath(TEMPFILE);
  Body := LoadBytes(Path);
  SaveBytes(Path, Copy(Body, 1, 31) + 'CHANGED-LENGTH-LINE-2-XXXXXXX'#10 + Copy(Body, 63, MaxInt));
  ExpectLine('after line 2 grew, line 11', Path, 11, Idx);
  ExpectLine('after line 2 grew, line 2000', Path, 2000, Idx);
end;

procedure RewrittenWhole;
var
  Idx: string;
begin
  SaveBytes(Path, ComposeOriginal(4000));
  WriteIndex(Path, True, True);
  Idx := FastFileExeDirPath(TEMPFILE);
  SaveBytes(Path, Suffix(9000, 12000));
  ExpectLine('after rewrite, line 10', Path, 10, Idx);
  ExpectLine('after rewrite, line 2000', Path, 2000, Idx);
end;

procedure OtherFileIndex;
var
  Idx: string;
begin
  SaveBytes(OtherPath, ComposeOriginal(500));
  SaveBytes(Path, Suffix(7000, 9000));
  WriteIndex(OtherPath, True, True);
  Idx := FastFileExeDirPath(TEMPFILE);
  ExpectLine('index of another file, line 10', Path, 10, Idx);
  ExpectLine('index of another file, line 400', Path, 400, Idx);
end;

procedure GrownLog;
var
  Idx: string;
begin
  SaveBytes(Path, ComposeOriginal(4000));
  WriteIndex(Path, True, True);
  Idx := FastFileExeDirPath(TEMPFILE);
  SaveBytes(Path, Suffix(4001, 4100), True);
  ExpectLine('grown log, old line 11', Path, 11, Idx);
  ExpectLine('grown log, old line 2000', Path, 2000, Idx);
  ExpectLine('grown log, new line 4050', Path, 4050, Idx);
  SaveBytes(Path, ComposeOriginal(4000));
  WriteIndex(Path, False, True);
  SaveBytes(Path, ComposeRewritten(4000) + Suffix(4001, 4050));
  Idx := FastFileExeDirPath(TEMP_CKPT_FILE);
  ExpectLine('grown and prefix rewritten, line 11', Path, 11, Idx);
  ExpectLine('grown and prefix rewritten, line 2000', Path, 2000, Idx);
  ExpectLine('grown and prefix rewritten, line 4050', Path, 4050, Idx);
end;

procedure NoIndex;
begin
  SaveBytes(Path, ComposeOriginal(1500));
  DropIndex;
  ExpectLine('no index, line 800', Path, 800, '');
end;

procedure Bench(AMB: Integer);
var
  F: TFileStream;
  Idx: TFileStream;
  B: TStringBuilder;
  X: TBytes;
  I: Integer;
  Lines, Ofs, Sz, Deep: Int64;
  T: UInt64;
  Wt: TFileTime;
  Rec: AnsiString;
  Dense, Sparse: string;
  Raw: TAgentRawLines;
  Want: AnsiString;
  Body, Pref: RawByteString;

  function SequentialLine(ALine: Int64): AnsiString;
  var
    Fs: TFileStream;
    Buf: TBytes;
    N, I, K: Integer;
    Line: Int64;
    Pending, Chunk: AnsiString;
  begin
    Result := '';
    Fs := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Buf, 1024 * 1024);
      Line := 1;
      Pending := '';
      while True do
      begin
        N := Fs.Read(Buf[0], Length(Buf));
        if N <= 0 then
        begin
          if Line = ALine then Result := Pending;
          Exit;
        end;
        K := 0;
        for I := 0 to N - 1 do
          if Buf[I] = 10 then
          begin
            SetString(Chunk, PAnsiChar(@Buf[K]), I - K);
            if Line = ALine then
            begin
              Result := Pending + Chunk;
              Exit;
            end;
            Pending := '';
            Inc(Line);
            K := I + 1;
          end;
        if K < N then
        begin
          SetString(Chunk, PAnsiChar(@Buf[K]), N - K);
          Pending := Pending + Chunk;
        end;
      end;
    finally
      Fs.Free;
    end;
  end;

  procedure TimeRead(const AName: string; ALine: Int64; const AIndexPath: string);
  begin
    Want := SequentialLine(ALine);
    T := GetTickCount64;
    Raw := AgentReadRawLines(Path, ALine, 60, AIndexPath, nil);
    T := GetTickCount64 - T;
    if Length(Raw) > 0 then
      Writeln(Format('%-46s %8d ms  line %d  match=%s  got=[%s] want=[%s]',
        [AName, T, ALine, BoolToStr(Raw[0].Raw = Want, True),
         string(Copy(Raw[0].Raw, 1, 24)), string(Copy(Want, 1, 24))]))
    else
      Writeln(Format('%-46s %8d ms  line %d  empty  want=[%s]',
        [AName, T, ALine, string(Copy(Want, 1, 24))]));
    Flush(Output);
  end;

begin
  DropIndex;
  Pref := PrefixA;
  F := TFileStream.Create(Path, fmCreate);
  Idx := TFileStream.Create(FastFileExeDirPath(TEMPFILE), fmCreate);
  B := TStringBuilder.Create;
  try
    F.WriteBuffer(Pref[1], Length(Pref));
    Lines := 10;
    Ofs := PREFIX_BYTES + 1;
    Rec := AnsiString(Format('%18d', [1])) + #13#10;
    Idx.WriteBuffer(Rec[1], 20);
    for I := 2 to 10 do
    begin
      Rec := AnsiString(Format('%18d', [1 + (I - 1) * 31])) + #13#10;
      Idx.WriteBuffer(Rec[1], 20);
    end;
    while F.Size < Int64(AMB) * 1048576 do
    begin
      B.Clear;
      for I := 1 to 64 * CKPT_INTERVAL do
      begin
        Inc(Lines);
        Rec := AnsiString(Format('%18d', [Ofs + B.Length])) + #13#10;
        Idx.WriteBuffer(Rec[1], 20);
        B.Append(LineText(Integer(Lines))).Append(#10);
      end;
      X := TEncoding.ASCII.GetBytes(B.ToString);
      F.WriteBuffer(X[0], Length(X));
      Inc(Ofs, Length(X));
    end;
    Rec := AnsiString(Format('%18d', [Ofs])) + #13#10;
    Idx.WriteBuffer(Rec[1], 20);
  finally
    Idx.Free;
    F.Free;
    B.Free;
  end;
  GetFileSizeAndWriteTime(Path, Sz, Wt);
  SaveLineIndexCache(Path, Sz, Lines + 1, Wt);
  F := TFileStream.Create(FastFileExeDirPath(TEMPFILE), fmOpenRead or fmShareDenyNone);
  Idx := TFileStream.Create(FastFileExeDirPath(TEMP_CKPT_FILE), fmCreate);
  try
    I := 0;
    while Int64(I) * CKPT_INTERVAL * 20 < F.Size do
    begin
      F.Position := Int64(I) * CKPT_INTERVAL * 20;
      SetLength(Rec, 20);
      if F.Read(Rec[1], 20) <> 20 then Break;
      Idx.WriteBuffer(Rec[1], 20);
      Inc(I);
    end;
  finally
    Idx.Free;
    F.Free;
  end;
  Dense := FastFileExeDirPath(TEMPFILE);
  Sparse := FastFileExeDirPath(TEMP_CKPT_FILE);
  Deep := Lines div 2;
  Writeln(Format('%d MB, %d lines', [Sz div 1048576, Lines]));
  Flush(Output);
  try
    TimeRead('valid dense, middle 60 lines', Deep, Dense);
    SysUtils.DeleteFile(Dense);
    TimeRead('valid sparse, middle 60 lines', Deep, Sparse);
    DropIndex;
    TimeRead('no index, middle 60 lines', Deep, '');
    WriteIndex(Path, True, True);
    Body := LoadBytes(Path);
    SaveBytes(Path, PrefixB + Copy(Body, PREFIX_BYTES + 1, MaxInt));
    TimeRead('stale dense after prefix rewrite, middle', Deep, Dense);
    SysUtils.DeleteFile(Dense);
    TimeRead('stale sparse after prefix rewrite, middle', Deep, Sparse);
    SaveBytes(Path, PrefixA + Copy(LoadBytes(Path), PREFIX_BYTES + 1, MaxInt));
    WriteIndex(Path, True, True);
    SaveBytes(Path, Suffix(900000, 900020), True);
    TimeRead('grown log, old middle line', Deep, FastFileExeDirPath(TEMPFILE));
    TimeRead('grown log, old middle line again', Deep, FastFileExeDirPath(TEMPFILE));
  finally
    DropIndex;
    SysUtils.DeleteFile(Path);
  end;
end;

begin
  Dir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'g3stale');
  ForceDirectories(Dir);
  Path := Dir + 'data.log';
  OtherPath := Dir + 'other.log';
  try
    try
      if ParamStr(1) = 'bench' then
        Bench(StrToIntDef(ParamStr(2), 512))
      else
      begin
        ValidIndex;
        PrefixRewritten;
        EarlyLineGrew;
        RewrittenWhole;
        OtherFileIndex;
        GrownLog;
        NoIndex;
        Writeln(Format('AgentStaleIndexTest: %d checks, %d failures', [Checks, Failures]));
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
    SysUtils.DeleteFile(OtherPath);
    RemoveDir(ExcludeTrailingPathDelimiter(Dir));
  end;
  if Failures > 0 then Halt(1);
end.
