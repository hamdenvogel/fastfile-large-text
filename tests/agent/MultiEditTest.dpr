program MultiEditTest;

{ Editar varias linhas de uma vez: gravacao numa so' passada (indice progressivo e
  TMergeDeltaThread), desfazer, limite das preferencias, textos nos idiomas e a tela do
  editor. "MultiEditTest shots <pasta>" grava fotos. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.IOUtils,
  System.Types, System.UITypes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Graphics, Vcl.Imaging.pngimage,
  uFastLineEdit, uProgressiveLineIndex, uProgressiveTextEdit, uTextEncoding,
  uFileSessionHistory, uSmoothLoading, uLineEditor, uI18n, uUserPrefs, UnConsts;

function PrintWindow(Wnd: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external user32;

type
  TDriver = class
    Step: Integer;
    Started: Cardinal;
    Shot: string;
    SmallW, SmallH: Integer;
    CountOk, CountPlus, Layout, Mismatch, Preview: Boolean;
    procedure Tick(Sender: TObject);
  end;

var
  Checks, Fails: Integer;
  Dir, ShotDir: string;
  Driver: TDriver;
  Timer: TTimer;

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
  Result := '';
  if Length(B) > 0 then
    SetString(Result, PAnsiChar(@B[0]), Length(B));
end;

{ Como StartProgressiveLineBatch: um indice por gravacao e todas as linhas numa so'. }
procedure Batch(const AFile, AEnc: string; const ALines: array of Int64;
  const ATexts: array of string);
var
  Idx: TProgressiveLineIndex;
  Edits: TProgressiveTextEdits;
  P: TProgressiveEditParams;
  T: TEditFileThread;
  I: Integer;
begin
  Idx := TProgressiveLineIndex.Create(AFile, AFile + '.idx', EncodedLineScanKindOf(AEnc));
  try
    while Idx.Snapshot.Status = pisRunning do Sleep(2);
    SetLength(Edits, Length(ALines));
    for I := 0 to High(ALines) do
    begin
      Edits[I].Line0 := ALines[I] - 1;
      Edits[I].Text := ATexts[I];
    end;
    P.Ranges := PrepareProgressiveTextEdits(Idx, AEnc, Edits, P.Identity);
  finally
    Idx.Free;
  end;
  P.OldContent := '';
  P.Batch := True;
  T := TEditFileThread.Create(AFile, otEdit, ALines[0], '', True, False, False, True, False,
    nil, 1, 0, @P);
  try
    T.WaitFor;
  finally
    T.Free;
  end;
end;

{ Como no caminho sem indice progressivo. A thread se libera sozinha. }
procedure Delta(const AFile: string; const ALines: array of Int64; const ATexts: array of string);
var
  L: TStringList;
  T: TMergeDeltaThread;
  H: THandle;
  I: Integer;
  T0: Cardinal;
begin
  L := TStringList.Create;
  try
    for I := 0 to High(ALines) do
      L.Add(IntToStr(ALines[I]) + ': ' + ATexts[I]);
    L.SaveToFile(AFile + '.dlt', TEncoding.UTF8);
  finally
    L.Free;
  end;
  T := TMergeDeltaThread.Create(AFile, AFile + '.dlt', True, False);
  H := 0;
  DuplicateHandle(GetCurrentProcess, T.Handle, GetCurrentProcess, @H, SYNCHRONIZE, False, 0);
  T0 := GetTickCount;
  while (WaitForSingleObject(H, 5) = WAIT_TIMEOUT) and (GetTickCount - T0 < 15000) do
    CheckSynchronize;
  CheckSynchronize;
  Check(ExtractFileName(AFile) + ': delta finished', GetTickCount - T0 < 15000);
  CloseHandle(H);
end;

procedure Run(const AName, AEnc, AEol: string; ABom: Boolean);
const
  L3: array[0..2] of Int64 = (1, 3, 6);
  OLDS: array[0..2] of string = ('one', 'tr'#$EA's', 'six');
  NEWS: array[0..2] of string = ('a much longer first line, caf'#$E9, '', '6: x');
var
  F: string;
  Orig, Want: RawByteString;

  function Enc(const A, B, C: string): RawByteString;
  var
    S: string;
  begin
    S := A + AEol + 'two' + AEol + B + AEol + 'four' + AEol + 'five' + AEol + C + AEol +
      'seven' + AEol;
    if ABom then S := #$FEFF + S;
    Result := UnicodeTextToFileBytes(S, AEnc);
  end;

begin
  Orig := Enc(OLDS[0], OLDS[1], OLDS[2]);
  Want := Enc(NEWS[0], NEWS[1], NEWS[2]);
  F := Dir + AName + '_p.txt';
  Put(F, Orig);
  Batch(F, AEnc, L3, NEWS);
  Check(AName + ' progressive: saved', Get(F) = Want);
  Batch(F, AEnc, L3, OLDS);
  Check(AName + ' progressive: undone', Get(F) = Orig);
  Check(AName + ' progressive: history is written once, by the main form',
    not FileExists(FFHistoryJournalPath(F)));
  F := Dir + AName + '_d.txt';
  Put(F, Orig);
  Delta(F, L3, NEWS);
  Check(AName + ' delta: saved', Get(F) = Want);
  Delta(F, L3, OLDS);
  Check(AName + ' delta: undone', Get(F) = Orig);
end;

procedure SaveShot(AForm: TCustomForm; const AName: string);
var
  B: TBitmap;
  P: TPngImage;
begin
  B := TBitmap.Create;
  P := TPngImage.Create;
  try
    B.SetSize(AForm.Width, AForm.Height);
    PrintWindow(AForm.Handle, B.Canvas.Handle, 2);
    P.Assign(B);
    P.SaveToFile(IncludeTrailingPathDelimiter(ShotDir) + AName + '.png');
  finally
    P.Free;
    B.Free;
  end;
end;

procedure TDriver.Tick(Sender: TObject);
var
  Dlg: TCustomForm;
  E: TfrmLineEditor;
  G: TPaintBox;
  I: Integer;
begin
  if GetTickCount - Started > 20000 then
  begin
    Writeln('FAIL timeout, step ', Step);
    Halt(1);
  end;
  E := frmLineEditor;
  if (E = nil) or not E.Visible then Exit;
  Dlg := Screen.ActiveCustomForm;
  if (Dlg <> nil) and (Dlg <> E) then
  begin
    { A lista e o detalhe da previa ficam com a maior parte da janela, sem vao no alto. }
    if Step = 4 then
      for I := 0 to Dlg.ControlCount - 1 do
        if (Dlg.Controls[I] is TLabel) and (Dlg.Controls[I].Height > Dlg.ClientHeight div 6) then
        begin
          Check(Shot + ': preview labels', False);
          Break;
        end;
    if (fsModal in Dlg.FormState) and (Dlg.ModalResult = mrNone) then
      case Step of
        2: begin Mismatch := True; Step := 3; Dlg.ModalResult := mrOk; end;
        4:
          begin
            Preview := True;
            if ShotDir <> '' then SaveShot(Dlg, Shot + '_preview');
            Step := 5;
            Dlg.ModalResult := mrOk;
          end;
      end;
    Exit;
  end;
  case Step of
    0:
      begin
        if SmallW > 0 then E.SetBounds(0, 0, SmallW, SmallH);
        Step := 1;
      end;
    1:
      begin
        CountOk := Pos('3 / 3', E.Label3.Caption) > 0;
        G := nil;
        for I := 0 to E.ControlCount - 1 do
          if E.Controls[I] is TPaintBox then G := TPaintBox(E.Controls[I]);
        Layout := (G <> nil) and (G.Width > 0) and (G.Top = E.mmContent.Top) and
          (G.Height = E.mmContent.Height) and (E.mmContent.Height > 40) and
          ((G.Left + G.Width <= E.mmContent.Left) or
           (E.mmContent.Left + E.mmContent.Width <= G.Left)) and
          (G.Left >= 0) and (G.Left + G.Width <= E.ClientWidth) and
          (E.mmContent.Left >= 0) and (E.mmContent.Left + E.mmContent.Width <= E.ClientWidth);
        if ShotDir <> '' then SaveShot(E, Shot);
        E.mmContent.SelStart := 2;
        E.mmContent.SelText := #13#10;
        E.mmContent.Update;
        Step := 2;
        CountPlus := Pos('4 / 3', E.Label3.Caption) > 0;
        if ShotDir <> '' then
        begin
          E.Repaint;
          SaveShot(E, Shot + '_plus');
        end;
        E.btnConfirm.Click;
      end;
    3:
      begin
        Step := 4;
        E.mmContent.Text := 'one'#13#10'TWO'#13#10'three';
        E.btnConfirm.Click;
        if E.ModalResult = mrNone then E.ModalResult := mrCancel;
      end;
  end;
end;

procedure RunUi(ALang: TAppLanguage; const AShot: string; AW, AH: Integer);
var
  O, N: TStringList;
  Ok: Boolean;
begin
  SetCurrentLanguage(ALang);
  Driver.Step := 0;
  Driver.Shot := AShot;
  Driver.SmallW := AW;
  Driver.SmallH := AH;
  Driver.CountOk := False;
  Driver.CountPlus := False;
  Driver.Layout := False;
  Driver.Mismatch := False;
  Driver.Preview := False;
  Driver.Started := GetTickCount;
  O := TStringList.Create;
  N := TStringList.Create;
  try
    O.Add('one');
    O.Add('two');
    O.Add('three');
    Timer.Enabled := True;
    Ok := TfrmLineEditor.ExecuteMulti([40, 9200001, 9200043], O, N);
    Timer.Enabled := False;
    Check(AShot + ': confirmed', Ok);
    Check(AShot + ': count', Driver.CountOk);
    Check(AShot + ': extra row counted while typing', Driver.CountPlus);
    Check(AShot + ': extra row refused', Driver.Mismatch);
    Check(AShot + ': preview', Driver.Preview);
    Check(AShot + ': layout', Driver.Layout);
    Check(AShot + ': result', (N.Count = 3) and (N[0] = 'one') and (N[1] = 'TWO') and
      (N[2] = 'three'));
  finally
    N.Free;
    O.Free;
  end;
end;

procedure Texts;
const
  KEYS: array[0..51] of string = ('MultiEdit.Menu', 'MultiEdit.PrefMaxLines',
    'MultiEdit.PrefOtherActions', 'MultiEdit.OtherLimitsHint', 'MultiEdit.LineBlocked',
    'MultiEdit.TooBig', 'MultiEdit.UndoAsk', 'MultiEdit.RedoAsk',
    'FF_HELP.RecentFeaturesBlock16', 'FF_HELP.RecentFeaturesBlock17',
    'FF_HELP.RecentFeaturesBlock18', 'FMx.GoFirst', 'FMx.Deselect',
    'FF_HELP.RecentFeaturesBlock19', 'FMx.Prev', 'FMx.Next', 'FMx.CopyMore', 'FMx.CopyMoreHint',
    'FMx.NavHint', 'FMx.Modified', 'FMx.ModifiedHint: %s', 'FMx.PickDiff',
    'FF_HELP.RecentFeaturesBlock21',
    'FF_HELP.RecentFeaturesBlock20', 'FMx.DropCopy', 'FMx.MarkSeen', 'FMx.Review', 'FMx.RevSel: %s %s',
    'FMx.RevInfo', 'FMx.RevNone', 'FMx.RevToggle', 'FMx.Col.Before',
    'FMx.Col.After', 'FMx.RevAdded', 'FMx.RevRemoved', 'FMx.SesSave',
    'FMx.SesOpen', 'FMx.SesFilter', 'FMx.SesOpened: %s', 'FMx.SesChanged: %s',
    'FMx.SesBad', 'FMx.HideSeen', 'FMx.ClearSeen', 'FMx.SeenCount: %s %s',
    'FMx.Legend.Seen', 'FMx.SeenHidden: %s', 'FMx.SeenLost', 'FMx.DiskChanged: %s',
    'FMx.CompareAgain', 'FMx.Ignore', 'FMx.KeepLost: %s', 'FMx.SaveNow');
var
  L: TAppLanguage;
  K, En: string;
  I: Integer;
begin
  for I := 0 to High(KEYS) do
  begin
    SetCurrentLanguage(alEnglish);
    En := TrText(KEYS[I]);
    for L := Low(TAppLanguage) to High(TAppLanguage) do
    begin
      SetCurrentLanguage(L);
      K := TrText(KEYS[I]);
      Check(Format('text %s, language %d', [KEYS[I], Ord(L)]),
        (K <> '') and (K <> KEYS[I]) and ((L = alEnglish) or (K <> En)) and
        (Pos('?', StringReplace(K, '? ', '', [rfReplaceAll])) in [0, Length(K)]) and
        (Pos(#$FFFD, K) = 0));
    end;
  end;
  SetCurrentLanguage(alEnglish);
end;

begin
  Application.Initialize;
  Application.ShowMainForm := False;
  if (ParamCount >= 2) and (ParamStr(1) = 'shots') then
  begin
    ShotDir := ParamStr(2);
    ForceDirectories(ShotDir);
  end;
  Dir := ExtractFilePath(ParamStr(0)) + 'multiedit_test\';
  if TDirectory.Exists(Dir) then TDirectory.Delete(Dir, True);
  ForceDirectories(Dir);
  Driver := TDriver.Create;
  Timer := TTimer.Create(nil);
  Timer.Enabled := False;
  Timer.Interval := 30;
  Timer.OnTimer := Driver.Tick;
  try
    Check('default limit', PrefEditMaxLines = DEF_EDIT_MAX_LINES);
    Texts;
    Run('crlf', 'ANSI', #13#10, False);
    Run('lf', 'ANSI', #10, False);
    Run('utf8', 'UTF-8', #10, False);
    Run('utf8bom', 'UTF-8', #13#10, True);
    Run('utf16le', 'UTF-16 LE', #13#10, True);
    Run('utf16be', 'UTF-16 BE', #10, True);
    RunUi(alEnglish, 'en', 0, 0);
    RunUi(alPortuguese, 'pt_small', 784, 550);
    RunUi(alGerman, 'de_small', 784, 550);
    RunUi(alArabic, 'ar_small', 784, 550);
  except
    on E: Exception do
    begin
      Inc(Fails);
      Writeln('EXC ', E.ClassName, ' ', E.Message);
    end;
  end;
  TDirectory.Delete(Dir, True);
  Writeln(Format('MultiEditTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
