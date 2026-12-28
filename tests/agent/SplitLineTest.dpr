program SplitLineTest;

{ Uma linha editada que vira varias: gravacao pelo indice progressivo, desfazer e
  refazer com TEditFileThread, e o que fica no historico. CRLF, LF, UTF-8 e UTF-16. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils,
  uFastLineEdit, uProgressiveLineIndex, uProgressiveTextEdit, uTextEncoding,
  uFileSessionHistory, uLineEditor, uSmoothLoading;

const
  OLD2 = 'two';
  NEW3 = 'first'#10#10'third';

var
  Checks, Fails: Integer;
  Dir: string;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

procedure Put(const AFile: string; const B: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AFile, fmCreate);
  try
    if B <> '' then F.WriteBuffer(B[1], Length(B));
  finally
    F.Free;
  end;
end;

function Get(const AFile: string): RawByteString;
var
  B: TBytes;
begin
  B := TFile.ReadAllBytes(AFile);
  SetString(Result, PAnsiChar(@B[0]), Length(B));
end;

procedure Split(const AFile, AEnc, AEol: string);
var
  Idx: TProgressiveLineIndex;
  Edits: TProgressiveTextEdits;
  Ranges: TFastByteRanges;
  Id: TByHandleFileInformation;
  Res: TFastEditResult;
begin
  Idx := TProgressiveLineIndex.Create(AFile, AFile + '.idx', EncodedLineScanKindOf(AEnc));
  try
    while Idx.Snapshot.Status = pisRunning do Sleep(5);
    SetLength(Edits, 1);
    Edits[0].Line0 := 1;
    Edits[0].Text := EditTextWithEol(NEW3, AEol);
    Ranges := PrepareProgressiveTextEdits(Idx, AEnc, Edits, Id);
  finally
    Idx.Free;
  end;
  FastEditByteRanges(AFile, Ranges, Id, Res, nil, nil);
end;

procedure Edit(const AFile, AText: string; ASpan: Integer);
var
  T: TEditFileThread;
begin
  T := TEditFileThread.Create(AFile, otEdit, 2, AText, True, False, False, True, False, nil, ASpan);
  try
    T.WaitFor;
  finally
    T.Free;
  end;
end;

procedure Run(const AName, AEnc, AEol: string; ABom: Boolean);
var
  F, J: string;
  Orig, Want: RawByteString;

  function Enc(const S: string): RawByteString;
  begin
    if ABom then
      Result := UnicodeTextToFileBytes(#$FEFF + S, AEnc)
    else
      Result := UnicodeTextToFileBytes(S, AEnc);
  end;

begin
  F := Dir + AName + '.txt';
  Orig := Enc('one' + AEol + OLD2 + AEol + 'three' + AEol + 'four' + AEol);
  Want := Enc('one' + AEol + 'first' + AEol + AEol + 'third' + AEol + 'three' + AEol + 'four' + AEol);
  Put(F, Orig);
  Split(F, AEnc, AEol);
  Check(AName + ': split', Get(F) = Want);
  Edit(F, OLD2, EditTextLineCount(NEW3));
  Check(AName + ': undo', Get(F) = Orig);
  Edit(F, NEW3, 1);
  Check(AName + ': redo', Get(F) = Want);
  Edit(F, OLD2, EditTextLineCount(NEW3));
  Check(AName + ': undo again', Get(F) = Orig);
  J := FFHistoryJournalPath(F);
  Check(AName + ': history', FileExists(J));
  if FileExists(J) then
  begin
    J := TFile.ReadAllText(J);
    Check(AName + ': history EDT', Pos('|EDT|2|two|first', J) > 0);
    Check(AName + ': history BINS', Pos('|BINS|3|2|', J) > 0);
    Check(AName + ': history BDEL', Pos('|BDEL|3|2', J) > 0);
    System.SysUtils.DeleteFile(FFHistoryJournalPath(F));
  end;
end;

begin
  Dir := ExtractFilePath(ParamStr(0)) + 'split_test\';
  if TDirectory.Exists(Dir) then TDirectory.Delete(Dir, True);
  ForceDirectories(Dir);
  try
    Check('count: one', EditTextLineCount('a') = 1);
    Check('count: empty', EditTextLineCount('') = 1);
    Check('count: final break', EditTextLineCount('a'#10) = 1);
    Check('count: blank inside', EditTextLineCount(NEW3) = 3);
    Run('crlf', 'ANSI', #13#10, False);
    Run('lf', 'ANSI', #10, False);
    Run('utf8', 'UTF-8', #13#10, True);
    Run('utf16le', 'UTF-16 LE', #13#10, True);
    Run('utf16be', 'UTF-16 BE', #10, True);
  except
    on E: Exception do
    begin
      Inc(Fails);
      Writeln('EXC ', E.ClassName, ' ', E.Message);
    end;
  end;
  TDirectory.Delete(Dir, True);
  Writeln(Format('SplitLineTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
