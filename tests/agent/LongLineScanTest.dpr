program LongLineScanTest;

{ G4: a single line longer than 1 GB must not hang or exhaust memory.
  The common reader (FastFileForEachRawLine / FastFileCountLineContains) is
  used by text count, SQL, log scan and privacy scan.

  LongLineScanTest              checks (normal lines, then one line above 1 GB)
  LongLineScanTest huge         only the line above 1 GB
  LongLineScanTest bench MB     times FastFileForEachRawLine on a generated log }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, Types, uFastFilePaths, uAgentTools, uAgentLogScan,
  uAgentPrivacyScan, uAgentSql;

const
  { 1 GB + 1 MB: past the Integer doubling overflow of EnsureLineCap. }
  HUGE_LINE_BYTES = Int64(1024) * 1024 * 1024 + 1024 * 1024;

var
  Dir, NormalPath, HugePath, BenchPath: string;
  Checks, Failures: Integer;
  SeenLines: Int64;
  SeenLastLen, SeenMaxLen: Integer;
  SeenLastText: AnsiString;
  SeenStop: Boolean;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  Writeln('FAIL ', AName, '  ', AInfo);
  Flush(Output);
end;

procedure Visit(ALine: PAnsiChar; ALen: Integer; ALineNo: Int64;
  var AStop: Boolean; AUser: Pointer);
begin
  Inc(SeenLines);
  SeenLastLen := ALen;
  if ALen > SeenMaxLen then
    SeenMaxLen := ALen;
  if (ALine <> nil) and (ALen > 0) then
    SetString(SeenLastText, ALine, ALen)
  else
    SeenLastText := '';
  if SeenStop then
    AStop := True;
end;

procedure ResetSeen;
begin
  SeenLines := 0;
  SeenLastLen := 0;
  SeenMaxLen := 0;
  SeenLastText := '';
  SeenStop := False;
end;

procedure WriteNormal(const AFile: string);
var
  F: TFileStream;
  S: RawByteString;
begin
  S := 'alpha ERROR one'#10 +
       'beta WARN two'#10 +
       'gamma plain three'#10 +
       'delta ERROR four';
  F := TFileStream.Create(AFile, fmCreate);
  try
    F.WriteBuffer(S[1], Length(S));
  finally
    F.Free;
  end;
end;

procedure WriteHuge(const AFile: string; ABytes: Int64);
var
  F: TFileStream;
  Buf: TBytes;
  Left: Int64;
  N: Integer;
  Tail: RawByteString;
begin
  SetLength(Buf, 1024 * 1024);
  FillChar(Buf[0], Length(Buf), Ord('A'));
  F := TFileStream.Create(AFile, fmCreate);
  try
    Left := ABytes;
    while Left > 0 do
    begin
      if Left > Length(Buf) then
        N := Length(Buf)
      else
        N := Integer(Left);
      F.WriteBuffer(Buf[0], N);
      Dec(Left, N);
    end;
    Tail := #10'ERROR after huge line'#10;
    F.WriteBuffer(Tail[1], Length(Tail));
  finally
    F.Free;
  end;
end;

procedure WriteBench(const AFile: string; AMB: Integer);
var
  F: TFileStream;
  S: RawByteString;
  I, N: Integer;
  Target: Int64;
begin
  Target := Int64(AMB) * 1048576;
  F := TFileStream.Create(AFile, fmCreate);
  try
    I := 0;
    while F.Size < Target do
    begin
      S := '';
      for N := 1 to 2000 do
      begin
        Inc(I);
        S := S + RawByteString(Format('L%.8d ERROR sample line for bench'#10, [I]));
      end;
      F.WriteBuffer(S[1], Length(S));
    end;
  finally
    F.Free;
  end;
end;

function CountVisitLines(const APath: string; out AOk: Boolean; out AMs: Int64): Int64;
var
  T0: UInt64;
begin
  ResetSeen;
  T0 := GetTickCount64;
  AOk := FastFileForEachRawLine(APath, Visit, nil);
  AMs := Int64(GetTickCount64 - T0);
  Result := SeenLines;
end;

procedure NormalLines;
var
  Ok: Boolean;
  Ms: Int64;
  Lines, Hits: Int64;
  Counts: TInt64DynArray;
  Files: TStringList;
  Log: TLogScanResult;
  Priv: TPrivacyScanResult;
  Sql: TAgentSqlResult;
  CountOut: string;
begin
  WriteNormal(NormalPath);
  Lines := CountVisitLines(NormalPath, Ok, Ms);
  Check('normal reader ok', Ok, 'ok=' + BoolToStr(Ok, True));
  Check('normal reader lines', Lines = 4, 'lines=' + IntToStr(Lines));
  Check('normal last line', SeenLastText = 'delta ERROR four', string(SeenLastText));

  Hits := 0;
  Ok := FastFileCountLineContains(NormalPath, ['ERROR'], Counts, Hits);
  Check('normal contains ok', Ok);
  Check('normal contains lines', Hits = 4, 'lines=' + IntToStr(Hits));
  Check('normal contains hits', (Length(Counts) = 1) and (Counts[0] = 2),
    'hits=' + IntToStr(Counts[0]));

  Files := TStringList.Create;
  Log := TLogScanResult.Create;
  Priv := TPrivacyScanResult.Create;
  try
    Files.Add(NormalPath);
    CountOut := AgentToolCount(Files, 'ERROR', 4, nil, False, False);
    Check('normal count text', Pos('matching_lines=2', CountOut) > 0, CountOut);
    Check('normal count lines', Pos('total_lines=4', CountOut) > 0, CountOut);

    Ok := AgentLogScan(Files, nil, Log, nil, 0);
    Check('normal log ok', Ok);
    Check('normal log files', Log.Files.Count = 1, 'files=' + IntToStr(Log.Files.Count));
    if Log.Files.Count = 1 then
    begin
      Check('normal log errors', Log.Files[0].Errors.Count = 2,
        'errors=' + IntToStr(Log.Files[0].Errors.Count));
      Check('normal log warns', Log.Files[0].Warnings.Count = 1,
        'warns=' + IntToStr(Log.Files[0].Warnings.Count));
    end;

    Ok := AgentPrivacyScan(Files, nil, Priv, nil, 0);
    Check('normal privacy ok', Ok);
    Check('normal privacy files', Priv.Files.Count = 1,
      'files=' + IntToStr(Priv.Files.Count));

    Sql := AgentToolSql(NormalPath, 'SELECT COUNT(*) FROM normal', ',', 0, 20, nil);
    Check('normal sql ok', Sql.Ok, Sql.Text);
    Check('normal sql rows', Pos('rows_scanned=4', Sql.Text) > 0, Sql.Text);
  finally
    Priv.Free;
    Log.Free;
    Files.Free;
  end;
end;

procedure HugeLine;
var
  Ok: Boolean;
  Ms: Int64;
  Lines, Hits: Int64;
  Counts: TInt64DynArray;
  Files: TStringList;
  Log: TLogScanResult;
  Priv: TPrivacyScanResult;
  Sql: TAgentSqlResult;
  CountOut: string;
  Sz: Int64;
  F: TFileStream;
begin
  Writeln('writing huge line ', HUGE_LINE_BYTES, ' bytes...');
  Flush(Output);
  WriteHuge(HugePath, HUGE_LINE_BYTES);
  F := TFileStream.Create(HugePath, fmOpenRead or fmShareDenyNone);
  try
    Sz := F.Size;
  finally
    F.Free;
  end;
  Writeln('huge file size ', Sz);
  Flush(Output);
  Check('huge file above 1 GB', Sz > Int64(1024) * 1024 * 1024, 'size=' + IntToStr(Sz));

  Writeln('scanning huge line with FastFileForEachRawLine...');
  Flush(Output);
  Lines := CountVisitLines(HugePath, Ok, Ms);
  Writeln(Format('reader ok=%s lines=%d lastLen=%d ms=%d',
    [BoolToStr(Ok, True), Lines, SeenLastLen, Ms]));
  Flush(Output);
  Check('huge reader finished', Ok, 'ok=' + BoolToStr(Ok, True));
  Check('huge reader warned', FastFileScanLineWasCut,
    'cut=' + BoolToStr(FastFileScanLineWasCut, True));
  Check('huge reader cut line 1', FastFileScanCutLineNo = 1,
    'line=' + IntToStr(FastFileScanCutLineNo));
  Check('huge reader saw lines after the long one', Lines >= 2,
    'lines=' + IntToStr(Lines));
  Check('huge reader last line', SeenLastText = 'ERROR after huge line',
    string(SeenLastText));
  Check('huge reader kept the cap', SeenMaxLen <= FASTFILE_MAX_RAW_LINE_BYTES,
    'maxLen=' + IntToStr(SeenMaxLen));

  Writeln('scanning huge line with FastFileCountLineContains...');
  Flush(Output);
  Hits := 0;
  Ok := FastFileCountLineContains(HugePath, ['ERROR'], Counts, Hits);
  Writeln(Format('contains ok=%s lines=%d hits=%d',
    [BoolToStr(Ok, True), Hits, Counts[0]]));
  Flush(Output);
  Check('huge contains finished', Ok);
  Check('huge contains warned', FastFileScanLineWasCut);
  Check('huge contains hits on the short line', (Length(Counts) = 1) and (Counts[0] >= 1),
    'hits=' + IntToStr(Counts[0]));

  Files := TStringList.Create;
  Log := TLogScanResult.Create;
  Priv := TPrivacyScanResult.Create;
  try
    Files.Add(HugePath);
    CountOut := AgentToolCount(Files, 'ERROR', 4, nil, False, False);
    Writeln('count: ', StringReplace(CountOut, #13#10, ' | ', [rfReplaceAll]));
    Flush(Output);
    Check('huge count finished', Pos('matching_lines=', CountOut) > 0, CountOut);
    Check('huge count warned', Pos('warning=line ', CountOut) > 0, CountOut);

    Ok := AgentLogScan(Files, nil, Log, nil, 0);
    Writeln(Format('log ok=%s files=%d not_read=%d',
      [BoolToStr(Ok, True), Log.Files.Count, Log.NotRead]));
    Flush(Output);
    Check('huge log finished', Ok);
    Check('huge log warned', (Log.Files.Count = 1) and Log.Files[0].LongLine,
      'files=' + IntToStr(Log.Files.Count));

    Ok := AgentPrivacyScan(Files, nil, Priv, nil, 0);
    Writeln(Format('privacy ok=%s files=%d not_read=%d',
      [BoolToStr(Ok, True), Priv.Files.Count, Priv.NotRead]));
    Flush(Output);
    Check('huge privacy finished', Ok);
    Check('huge privacy warned', (Priv.Files.Count = 1) and Priv.Files[0].LongLine,
      'files=' + IntToStr(Priv.Files.Count));

    Sql := AgentToolSql(HugePath, 'SELECT COUNT(*) FROM huge', ',', 0, 20, nil);
    Writeln('sql: ', StringReplace(Sql.Text, #13#10, ' | ', [rfReplaceAll]));
    Flush(Output);
    Check('huge sql finished', Sql.Text <> '', Sql.Text);
    Check('huge sql warned', Sql.LongLineCut or (Pos('warning=a line longer', Sql.Text) > 0),
      Sql.Text);
  finally
    Priv.Free;
    Log.Free;
    Files.Free;
  end;
end;

procedure Bench(AMB: Integer);
var
  Ok: Boolean;
  Ms: Int64;
  Lines: Int64;
  F: TFileStream;
  Sz: Int64;
begin
  if AMB < 16 then AMB := 16;
  Writeln('writing bench ', AMB, ' MB...');
  Flush(Output);
  WriteBench(BenchPath, AMB);
  F := TFileStream.Create(BenchPath, fmOpenRead or fmShareDenyNone);
  try
    Sz := F.Size;
  finally
    F.Free;
  end;
  Lines := CountVisitLines(BenchPath, Ok, Ms);
  Writeln(Format('bench %d MB size=%d lines=%d ok=%s ms=%d',
    [AMB, Sz, Lines, BoolToStr(Ok, True), Ms]));
end;

begin
  Dir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'g4long');
  ForceDirectories(Dir);
  NormalPath := Dir + 'normal.log';
  HugePath := Dir + 'huge.log';
  BenchPath := Dir + 'bench.log';
  Checks := 0;
  Failures := 0;
  try
    try
      if ParamStr(1) = 'bench' then
        Bench(StrToIntDef(ParamStr(2), 256))
      else if ParamStr(1) = 'normal' then
      begin
        NormalLines;
        Writeln(Format('LongLineScanTest normal: %d checks, %d failures', [Checks, Failures]));
      end
      else if ParamStr(1) = 'huge' then
      begin
        HugeLine;
        Writeln(Format('LongLineScanTest huge: %d checks, %d failures', [Checks, Failures]));
      end
      else
      begin
        NormalLines;
        HugeLine;
        Writeln(Format('LongLineScanTest: %d checks, %d failures', [Checks, Failures]));
      end;
    except
      on E: Exception do
      begin
        Inc(Failures);
        Writeln('EXC ', E.ClassName, ' ', E.Message);
      end;
    end;
  finally
    SysUtils.DeleteFile(NormalPath);
    SysUtils.DeleteFile(HugePath);
    SysUtils.DeleteFile(BenchPath);
  end;
  if Failures > 0 then Halt(1);
end.
