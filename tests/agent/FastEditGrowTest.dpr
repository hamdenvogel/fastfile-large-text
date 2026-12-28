program FastEditGrowTest;

{ Main-editor growth edits (uFastLineEdit.TryFastLineEdit / FastEditByteRanges).
  A failure, a cancel or a crash in the middle must put the original bytes back.
  Line positions come from uLineLocator, never from reading temp.txt / temp_ckpt.txt.

  FastEditGrowTest                 the checks
  FastEditGrowTest bench MB        times on a generated log of MB megabytes
  FastEditGrowTest crash ...       child: edit and ExitProcess in the middle }

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, Math, uLineLocator,
  UnConsts, UnUtils, uFastFilePaths, uFastLineEdit;

var
  Dir, Path, OrigPath: string;
  Checks, Failures: Integer;
  FileBytes: Int64;
  LineBytes: Integer;
  FailAtGrow, CancelAtGrow, CrashAtGrow: Boolean;
  OrigSize: Int64;
  ProgressHits, InterruptAfter: Integer;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  Writeln('FAIL ', AName, '  ', AInfo);
  Flush(Output);
end;

function FileSizeOf(const AFile: string): Int64;
var
  H: THandle;
  Info: TByHandleFileInformation;
begin
  Result := -1;
  H := CreateFile(PChar(AFile), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    if GetFileInformationByHandle(H, Info) then
      Result := (Int64(Info.nFileSizeHigh) shl 32) or Info.nFileSizeLow;
  finally
    CloseHandle(H);
  end;
end;

function FilesEqual(const A, B: string; out ADiff: Int64): Boolean;
var
  FA, FB: TFileStream;
  BA, BB: TBytes;
  NA, NB, I, N: Integer;
  Pos: Int64;
begin
  ADiff := 0;
  Result := False;
  if FileSizeOf(A) <> FileSizeOf(B) then
  begin
    ADiff := Abs(FileSizeOf(A) - FileSizeOf(B));
    Exit;
  end;
  FA := TFileStream.Create(A, fmOpenRead or fmShareDenyNone);
  FB := TFileStream.Create(B, fmOpenRead or fmShareDenyNone);
  try
    SetLength(BA, 1024 * 1024);
    SetLength(BB, 1024 * 1024);
    Pos := 0;
    while Pos < FA.Size do
    begin
      N := Integer(Min(Int64(Length(BA)), FA.Size - Pos));
      NA := FA.Read(BA[0], N);
      NB := FB.Read(BB[0], N);
      if (NA <> N) or (NB <> N) then
      begin
        ADiff := FA.Size - Pos;
        Exit;
      end;
      for I := 0 to N - 1 do
        if BA[I] <> BB[I] then
          Inc(ADiff);
      Inc(Pos, N);
    end;
    Result := ADiff = 0;
  finally
    FA.Free;
    FB.Free;
  end;
end;

procedure CopyFileBytes(const ASrc, ADst: string);
begin
  if not CopyFile(PChar(ASrc), PChar(ADst), False) then
    RaiseLastOSError;
end;

procedure DropIndex;
begin
  SysUtils.DeleteFile(FastFileExeDirPath(TEMP_CKPT_FILE));
  SysUtils.DeleteFile(FastFileExeDirPath(TEMPFILE));
  SysUtils.DeleteFile(LineIndexCachePath);
end;

procedure AssertIndexed(const AFile: string);
var
  L: TLineLocator;
  Start: Int64;
begin
  L := TLineLocator.Create(AFile);
  try
    if not L.Indexed then
      raise Exception.Create('sparse index was not accepted for ' + AFile);
    if not L.Locate(2, Start) then
      raise Exception.Create('line 2 not found');
  finally
    L.Free;
  end;
end;

procedure WriteSparseIndex(const AFile: string);
var
  F, Idx: TFileStream;
  Buf: TBytes;
  Rec: AnsiString;
  Lines, Ofs, N, I, Sz: Int64;
  Wt: TFileTime;
begin
  DropIndex;
  F := TFileStream.Create(AFile, fmOpenRead or fmShareDenyNone);
  Idx := TFileStream.Create(FastFileExeDirPath(TEMP_CKPT_FILE), fmCreate);
  SetLength(Buf, 1024 * 1024);
  Lines := 0;
  Ofs := 1;
  try
    while F.Position < F.Size do
    begin
      N := F.Read(Buf[0], Length(Buf));
      for I := 0 to N - 1 do
        if Buf[I] = 10 then
        begin
          Inc(Lines);
          if (Lines - 1) mod CKPT_INTERVAL = 0 then
          begin
            Rec := AnsiString(Format('%18d', [Ofs])) + #13#10;
            Idx.WriteBuffer(Rec[1], 20);
          end;
          Ofs := F.Position - N + I + 2;
        end;
    end;
    Rec := AnsiString(Format('%18d', [F.Size + 1])) + #13#10;
    if (Lines mod CKPT_INTERVAL) = 0 then
      Idx.WriteBuffer(Rec[1], 20);
    Sz := F.Size;
  finally
    Idx.Free;
    F.Free;
  end;
  GetFileSizeAndWriteTime(AFile, Sz, Wt);
  SaveLineIndexCache(AFile, Sz, Lines + 1, Wt);
  AssertIndexed(AFile);
end;

procedure MakeLog(const AFile: string; ABytes: Int64);
var
  F: TFileStream;
  Line: RawByteString;
  Written: Int64;
  I: Integer;
begin
  LineBytes := 80;
  SetLength(Line, LineBytes);
  F := TFileStream.Create(AFile, fmCreate);
  try
    Written := 0;
    I := 0;
    ABytes := ABytes - (ABytes mod LineBytes);
    if ABytes < FAST_EDIT_MIN_BYTES then
      ABytes := FAST_EDIT_MIN_BYTES;
    while Written + LineBytes <= ABytes do
    begin
      FillChar(Line[1], LineBytes - 1, Ord('a') + (I mod 26));
      Line[LineBytes] := #10;
      Move(PAnsiChar(AnsiString(Format('%.8d;', [I + 1])))^, Line[1], 9);
      F.WriteBuffer(Line[1], LineBytes);
      Inc(Written, LineBytes);
      Inc(I);
    end;
  finally
    F.Free;
  end;
  FileBytes := FileSizeOf(AFile);
end;

function LineCountOf(const AFile: string): Int64;
begin
  { Reader semantics: one more than the terminators. Every generated line ends in LF. }
  Result := FileSizeOf(AFile) div LineBytes + 1;
end;

function LocateOrFail(const AFile: string; ALine: Int64): Int64;
var
  L: TLineLocator;
  Start: Int64;
begin
  L := TLineLocator.Create(AFile);
  try
    L.IndexOnly := True;
    if not L.Indexed then
      raise Exception.Create('index missing for locate');
    if not L.Locate(ALine, Start) then
      Result := FileSizeOf(AFile)
    else
      Result := Start;
  finally
    L.Free;
  end;
end;

function FileId(const AFile: string): TByHandleFileInformation;
var
  H: THandle;
begin
  H := CreateFile(PChar(AFile), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, nil,
    OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    if not GetFileInformationByHandle(H, Result) then RaiseLastOSError;
  finally
    CloseHandle(H);
  end;
end;

function Grew: Boolean;
begin
  Result := FileSizeOf(Path) > OrigSize;
end;

function InterruptNow: Boolean;
begin
  Result := (ProgressHits >= InterruptAfter) or Grew;
end;

function StopNow: Boolean;
begin
  Result := CancelAtGrow and InterruptNow;
end;

procedure ProgressGrow(const ADone, ATotal: Int64);
begin
  Inc(ProgressHits);
  if CrashAtGrow and InterruptNow then
    ExitProcess(99);
  if FailAtGrow and InterruptNow then
    raise EInOutError.Create('simulated failure');
end;

function ApplyInsert(ALine: Int64; const APayload: RawByteString): TFastEditResult;
var
  Req: TFastEditRequest;
begin
  Req := Default(TFastEditRequest);
  Req.FileName := Path;
  Req.Kind := fekInsert;
  Req.TargetLine := ALine;
  Req.Payload := APayload;
  Req.TermByte := 10;
  if not TryFastLineEdit(Req, Result, StopNow, ProgressGrow) then
    raise Exception.Create('fast edit not applicable');
end;

function ApplyReplace(ALine: Int64; const APayload: RawByteString;
  ASpan: Int64 = 1): TFastEditResult;
var
  Req: TFastEditRequest;
begin
  Req := Default(TFastEditRequest);
  Req.FileName := Path;
  Req.Kind := fekReplace;
  Req.TargetLine := ALine;
  Req.SpanLines := ASpan;
  Req.Payload := APayload;
  Req.TermByte := 10;
  if not TryFastLineEdit(Req, Result, StopNow, ProgressGrow) then
    raise Exception.Create('fast edit not applicable');
end;

procedure ApplyByteInsert(AStart0: Int64; const APayload: RawByteString);
var
  Rng: TFastByteRanges;
  Res: TFastEditResult;
begin
  SetLength(Rng, 1);
  Rng[0].Start0 := AStart0;
  Rng[0].End0 := AStart0;
  Rng[0].Payload := APayload;
  FastEditByteRanges(Path, Rng, FileId(Path), Res, StopNow, ProgressGrow);
end;

function PayloadLonger: RawByteString;
begin
  Result := RawByteString(StringOfChar('Z', 120) + #10);
end;

procedure ResetFile;
begin
  FailAtGrow := False;
  CancelAtGrow := False;
  CrashAtGrow := False;
  ProgressHits := 0;
  InterruptAfter := 2;
  CopyFileBytes(OrigPath, Path);
  WriteSparseIndex(Path);
  OrigSize := FileSizeOf(Path);
end;

procedure ExpectOriginal(const AName: string);
var
  Diff: Int64;
begin
  Check(AName, FilesEqual(Path, OrigPath, Diff), Format('diffBytes=%d size=%d orig=%d',
    [Diff, FileSizeOf(Path), FileSizeOf(OrigPath)]));
end;

{ Uma linha vira tres e volta (desfazer): bytes e indice iguais aos do original. }
procedure SplitAndBack;
var
  Lines, L: Int64;
  I: Integer;
  F: TFileStream;
  Old: RawByteString;
  R: TFastEditResult;
begin
  ResetFile;
  Lines := OrigSize div LineBytes;
  for I := 0 to 2 do
  begin
    case I of
      0: L := 2;
      1: L := Lines div 2;
    else
      L := Lines - 5;
    end;
    SetLength(Old, LineBytes);
    F := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
    try
      F.Position := (L - 1) * LineBytes;
      F.ReadBuffer(Old[1], LineBytes);
    finally
      F.Free;
    end;
    R := ApplyReplace(L, 'aa'#10#10'cccc'#10);
    Check(Format('split %d: lines', [I]), R.IndexReady and (R.LineCountAfter = Lines + 3));
    Check(Format('split %d: next line', [I]),
      LocateOrFail(Path, L + 3) = (L - 1) * LineBytes + 9);
    R := ApplyReplace(L, Old, 3);
    Check(Format('split %d: lines after undo', [I]), R.IndexReady and (R.LineCountAfter = Lines + 1));
    Check(Format('split %d: next line after undo', [I]), LocateOrFail(Path, L + 1) = L * LineBytes);
    ExpectOriginal(Format('split %d: bytes after undo', [I]));
  end;
end;

procedure Interrupted;
var
  Lines, NearEnd, Start0: Int64;
  Raised: Boolean;
  Diff: Int64;
begin
  ResetFile;
  Lines := LineCountOf(Path);
  NearEnd := Max(Int64(2), Lines - 1000);
  Start0 := LocateOrFail(Path, 2);

  { Successful growth, then restore the original copy for the failure cases. }
  ResetFile;
  ApplyInsert(2, PayloadLonger);
  Check('insert at line 2 grows', FileSizeOf(Path) = OrigSize + Length(PayloadLonger));
  Check('insert at line 2 writes the new line', LocateOrFail(Path, 2) = Start0);
  ResetFile;
  ApplyInsert(NearEnd, PayloadLonger);
  Check('insert near the end grows', FileSizeOf(Path) = OrigSize + Length(PayloadLonger));
  ResetFile;
  ApplyReplace(2, PayloadLonger);
  Check('replace line 2 grows', FileSizeOf(Path) > OrigSize);
  ResetFile;
  ApplyByteInsert(Start0, PayloadLonger);
  Check('byte-range insert grows', FileSizeOf(Path) = OrigSize + Length(PayloadLonger));

  { Failure after the suffix has started to move. }
  ResetFile;
  FailAtGrow := True;
  Raised := False;
  try
    ApplyInsert(2, PayloadLonger);
  except
    Raised := True;
  end;
  Check('fail insert line 2 raised', Raised);
  ExpectOriginal('fail insert line 2 restores bytes');

  ResetFile;
  FailAtGrow := True;
  Raised := False;
  try
    ApplyInsert(NearEnd, PayloadLonger);
  except
    Raised := True;
  end;
  Check('fail insert near end raised', Raised);
  ExpectOriginal('fail insert near end restores bytes');

  ResetFile;
  FailAtGrow := True;
  Raised := False;
  try
    ApplyReplace(2, PayloadLonger);
  except
    Raised := True;
  end;
  Check('fail replace line 2 raised', Raised);
  ExpectOriginal('fail replace line 2 restores bytes');

  ResetFile;
  FailAtGrow := True;
  Raised := False;
  try
    ApplyByteInsert(Start0, PayloadLonger);
  except
    Raised := True;
  end;
  Check('fail byte-range insert raised', Raised);
  ExpectOriginal('fail byte-range insert restores bytes');

  ResetFile;
  FailAtGrow := True;
  Raised := False;
  try
    ApplyByteInsert(LocateOrFail(Path, NearEnd), PayloadLonger);
  except
    Raised := True;
  end;
  Check('fail byte-range near end raised', Raised);
  ExpectOriginal('fail byte-range near end restores bytes');

  { Cancel after the suffix has started to move. }
  ResetFile;
  CancelAtGrow := True;
  Raised := False;
  try
    ApplyInsert(2, PayloadLonger);
  except
    on E: EFastEditCancelled do
      Raised := True;
    on E: Exception do
      Raised := True;
  end;
  Check('cancel insert line 2 stopped', Raised or FilesEqual(Path, OrigPath, Diff));
  ExpectOriginal('cancel insert line 2 restores bytes');

  ResetFile;
  CancelAtGrow := True;
  try
    ApplyInsert(NearEnd, PayloadLonger);
  except
  end;
  ExpectOriginal('cancel insert near end restores bytes');

  ResetFile;
  CancelAtGrow := True;
  try
    ApplyByteInsert(Start0, PayloadLonger);
  except
  end;
  ExpectOriginal('cancel byte-range insert restores bytes');
end;

function RunChild(const ACmd: string): DWORD;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Cmd: string;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  FillChar(PI, SizeOf(PI), 0);
  Cmd := ACmd;
  UniqueString(Cmd);
  if not CreateProcess(nil, PChar(Cmd), nil, nil, False, 0, nil, nil, SI, PI) then
    RaiseLastOSError;
  try
    WaitForSingleObject(PI.hProcess, INFINITE);
    GetExitCodeProcess(PI.hProcess, Result);
  finally
    CloseHandle(PI.hThread);
    CloseHandle(PI.hProcess);
  end;
end;

procedure CrashAndRecover;
var
  Code: DWORD;
  Cmd: string;
  N: Integer;
begin
  ResetFile;
  Cmd := Format('"%s" crash "%s" insert 2', [ParamStr(0), Path]);
  Code := RunChild(Cmd);
  Check('crash child exited in the middle', Code = 99, IntToStr(Code));
  N := RecoverInterruptedFastEdits;
  Check('recover after crash finished', N >= 0, IntToStr(N));
  ExpectOriginal('crash insert line 2 restores bytes');

  ResetFile;
  Cmd := Format('"%s" crash "%s" insert %d', [ParamStr(0), Path, Max(Int64(2), LineCountOf(Path) - 1000)]);
  Code := RunChild(Cmd);
  Check('crash child near end exited', Code = 99, IntToStr(Code));
  N := RecoverInterruptedFastEdits;
  Check('recover near end ran', N >= 1, IntToStr(N));
  ExpectOriginal('crash insert near end restores bytes');

  ResetFile;
  Cmd := Format('"%s" crash "%s" bytes 2', [ParamStr(0), Path]);
  Code := RunChild(Cmd);
  Check('crash byte-range child exited', Code = 99, IntToStr(Code));
  N := RecoverInterruptedFastEdits;
  Check('recover byte-range finished', N >= 0, IntToStr(N));
  ExpectOriginal('crash byte-range restores bytes');
end;

procedure CrashMain;
var
  Kind: string;
  Line: Int64;
begin
  Path := ParamStr(2);
  Kind := ParamStr(3);
  Line := StrToInt64Def(ParamStr(4), 2);
  OrigSize := FileSizeOf(Path);
  CrashAtGrow := True;
  ProgressHits := 0;
  if Line > 2 then
    InterruptAfter := MaxInt
  else
    InterruptAfter := 2;
  if Kind = 'bytes' then
    ApplyByteInsert(LocateOrFail(Path, Line), PayloadLonger)
  else
    ApplyInsert(Line, PayloadLonger);
  Halt(0);
end;

procedure Bench(AMB: Integer);
var
  T: UInt64;
  Lines, NearEnd: Int64;
begin
  MakeLog(Path, Int64(AMB) * 1048576);
  WriteSparseIndex(Path);
  OrigSize := FileSizeOf(Path);
  Lines := LineCountOf(Path);
  NearEnd := Max(Int64(2), Lines - 1000);
  Writeln(Format('%d MB, %d lines', [OrigSize div 1048576, Lines]));
  Flush(Output);

  CopyFileBytes(Path, OrigPath);

  T := GetTickCount64;
  ApplyInsert(2, PayloadLonger);
  Writeln(Format('%-40s %8d ms  size %d', ['insert line 2', GetTickCount64 - T, FileSizeOf(Path)]));
  Flush(Output);
  CopyFileBytes(OrigPath, Path);
  WriteSparseIndex(Path);

  T := GetTickCount64;
  ApplyInsert(NearEnd, PayloadLonger);
  Writeln(Format('%-40s %8d ms  size %d', ['insert 1000 lines before end', GetTickCount64 - T, FileSizeOf(Path)]));
  Flush(Output);
  CopyFileBytes(OrigPath, Path);
  WriteSparseIndex(Path);

  T := GetTickCount64;
  ApplyReplace(2, PayloadLonger);
  Writeln(Format('%-40s %8d ms  size %d', ['replace line 2 longer', GetTickCount64 - T, FileSizeOf(Path)]));
  Flush(Output);
  CopyFileBytes(OrigPath, Path);
  WriteSparseIndex(Path);

  T := GetTickCount64;
  ApplyReplace(NearEnd, PayloadLonger);
  Writeln(Format('%-40s %8d ms  size %d', ['replace near end longer', GetTickCount64 - T, FileSizeOf(Path)]));
  Flush(Output);
end;

begin
  Dir := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0)) + 'g2edit');
  ForceDirectories(Dir);
  Path := Dir + 'data.log';
  OrigPath := Dir + 'orig.log';
  try
    try
      if ParamStr(1) = 'crash' then
        CrashMain
      else if ParamStr(1) = 'bench' then
        Bench(StrToIntDef(ParamStr(2), 512))
      else
      begin
        MakeLog(Path, Int64(96) * 1048576);
        CopyFileBytes(Path, OrigPath);
        WriteSparseIndex(Path);
        SplitAndBack;
        Interrupted;
        CrashAndRecover;
        Writeln(Format('FastEditGrowTest: %d checks, %d failures', [Checks, Failures]));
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
    SysUtils.DeleteFile(OrigPath);
  end;
  if Failures > 0 then
    Halt(1);
end.
