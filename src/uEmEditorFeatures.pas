unit uEmEditorFeatures;

{
  EmEditor-inspired tools: Character Code Value, Extract Frequent Strings,
  Delete Duplicate Lines. Streaming via MMF + external sort for GB-scale files.
}

interface

uses
  Classes, SysUtils,
  uPosBMH;

procedure ShowCharacterCodeValueDialog(AOwner: TComponent;
  const ALine1Based: Int64; const ALineText: string;
  const ALineByteOffset1: Int64; const AInitialCharIndex1: Integer;
  const ASourcePath, ADisplayEncoding: string);

function RunExtractFrequentStringsDialog(AOwner: TComponent;
  const ASourcePath: string; const ACsvMode: Boolean;
  const ACsvDelimiter: Char; const ACsvColumnCount: Integer): Boolean;

function RunDeleteDuplicateLinesDialog(AOwner: TComponent;
  const ASourcePath: string; const ACsvMode: Boolean;
  const ACsvDelimiter: Char; const ACsvColumnCount: Integer): Boolean;

implementation

uses uFastFileMsgDlg, uLineStats, uAppErrors,
  Windows, Forms, Controls, StdCtrls, ExtCtrls, Dialogs, ComCtrls, Math,
  uI18n, uMMF, uSmoothLoading, UnBufferedTextWriter, UnUtils, uFastFilePaths, UnConsts,
  uTextEncoding, uDiskSpaceCheck, uEolPolicy, uFileFormatConvert, MainUnit;

function EmNewFastFileTemp(const Tag: string): string; forward;
const
  MAX_STATS_LINE = 2 * 1024 * 1024;
  PROGRESS_INTERVAL_MS = 120;
  PROGRESS_MIN_ELAPSED_MS = 1500;
  PROGRESS_MIN_BYTES_FOR_ETA = 8 * 1024 * 1024;

var
  G_ProgressStartTick: DWORD;
  G_ProgressLastTick: DWORD;
  G_ProgressFileSize: Int64;

procedure ResetEmEditorProgress(AFileSize: Int64);
begin
  G_ProgressStartTick := GetTickCount;
  G_ProgressLastTick := G_ProgressStartTick;
  G_ProgressFileSize := AFileSize;
end;

function FormatEtaSeconds(ASec: Int64): string;
var
  H, M, S: Integer;
begin
  if ASec < 0 then
    ASec := 0;
  H := ASec div 3600;
  M := (ASec mod 3600) div 60;
  S := ASec mod 60;
  if H > 0 then
    Result := Format('%.2d:%.2d:%.2d', [H, M, S])
  else
    Result := Format('%.2d:%.2d', [M, S]);
end;

function CalcScanSpeedMBps(CurPos: Int64): Double;
var
  ElapsedMs: DWORD;
begin
  Result := 0;
  ElapsedMs := GetTickCount - G_ProgressStartTick;
  if (ElapsedMs < 400) or (CurPos <= 0) then
    Exit;
  Result := (CurPos / (1024 * 1024)) / (ElapsedMs / 1000);
end;

function CalcScanEtaText(CurPos, FileSize: Int64): string;
var
  ElapsedMs: DWORD;
  SpeedBps, RemainSec: Double;
begin
  Result := TrText('EmEditor.Progress.EtaCalc');
  if (FileSize <= 0) or (CurPos >= FileSize) then
  begin
    Result := TrText('EmEditor.Progress.EtaSoon');
    Exit;
  end;
  ElapsedMs := GetTickCount - G_ProgressStartTick;
  if (ElapsedMs < PROGRESS_MIN_ELAPSED_MS) or
    (CurPos < PROGRESS_MIN_BYTES_FOR_ETA) then
    Exit;
  SpeedBps := CurPos / (ElapsedMs / 1000);
  if SpeedBps <= 0 then
    Exit;
  RemainSec := (FileSize - CurPos) / SpeedBps;
  if RemainSec >= 86400 then
    Result := TrText('EmEditor.Progress.EtaLong')
  else
    Result := FormatEtaSeconds(Round(RemainSec));
end;

function FormatStatProgressDetail(CurPos, FileSize: Int64; const APhaseResId: string): string;
var
  CurGB, TotGB, Speed: Double;
begin
  if FileSize <= 0 then
    TotGB := 0
  else
    TotGB := FileSize / (1024 * 1024 * 1024);
  CurGB := CurPos / (1024 * 1024 * 1024);
  Speed := CalcScanSpeedMBps(CurPos);
  Result := Format(TrText('EmEditor.Progress.ScanDetail'),
    [TrText(APhaseResId), CurGB, TotGB, Speed, CalcScanEtaText(CurPos, FileSize)]);
end;

procedure PostScanProgress(CurPos, FileSize: Int64; const APhaseResId: string);
var
  T: DWORD;
  Pct: Integer;
begin
  T := GetTickCount;
  if (CurPos < FileSize) and (T - G_ProgressLastTick < PROGRESS_INTERVAL_MS) then Exit;
  G_ProgressLastTick := T;
  if FileSize <= 0 then
    Pct := 0
  else
    Pct := Integer((CurPos * 88) div FileSize);
  if Pct > 88 then Pct := 88;
  TfrmSmoothLoading.PostProgressWithDetailFromWorker(Pct,
    FormatStatProgressDetail(CurPos, FileSize, APhaseResId));
end;

function EmNewFastFileTemp(const Tag: string): string;
begin
  Result := FastFileScratchTempPath(Tag);
end;

function GeneralCategoryName(const W: WideChar): string;
var
  C: Word;
begin
  C := Word(W);
  if C = 0 then Result := TrText('CharCode.Category.Null')
  else if (C >= $30) and (C <= $39) then Result := TrText('CharCode.Category.Number')
  else if ((C >= $41) and (C <= $5A)) or ((C >= $61) and (C <= $7A)) then
    Result := TrText('CharCode.Category.Letter')
  else if (C >= $3400) and (C <= $4DBF) then Result := TrText('CharCode.Category.Ideograph')
  else if (C = $09) or (C = $0A) or (C = $0D) or (C = $20) then
    Result := TrText('CharCode.Category.Separator')
  else if (C < $20) or (C = $7F) then Result := TrText('CharCode.Category.Control')
  else Result := TrText('CharCode.Category.Other');
end;

function Utf8CharAt(const S: AnsiString; ACharIndex1: Integer;
  out ACharUtf8: AnsiString; out ACodePoint: Cardinal; out ACharByteLen: Integer): Boolean;
var
  I, L, Need: Integer;
  B0: Byte;
begin
  Result := False;
  ACharUtf8 := '';
  ACodePoint := 0;
  ACharByteLen := 0;
  if ACharIndex1 < 1 then Exit;
  L := Length(S);
  I := 1;
  while (I <= L) and (ACharIndex1 > 1) do
  begin
    B0 := Byte(S[I]);
    if B0 < $80 then Need := 1
    else if (B0 and $E0) = $C0 then Need := 2
    else if (B0 and $F0) = $E0 then Need := 3
    else if (B0 and $F8) = $F0 then Need := 4
    else Need := 1;
    if I + Need - 1 > L then Need := 1;
    Inc(I, Need);
    Dec(ACharIndex1);
  end;
  if I > L then Exit;
  B0 := Byte(S[I]);
  if B0 < $80 then
  begin
    Need := 1;
    ACodePoint := B0;
  end
  else if (B0 and $E0) = $C0 then
  begin
    Need := 2;
    if I + 1 <= L then
      ACodePoint := ((B0 and $1F) shl 6) or (Byte(S[I + 1]) and $3F)
    else
      ACodePoint := B0;
  end
  else if (B0 and $F0) = $E0 then
  begin
    Need := 3;
    if I + 2 <= L then
      ACodePoint := ((B0 and $0F) shl 12) or ((Byte(S[I + 1]) and $3F) shl 6) or
        (Byte(S[I + 2]) and $3F)
    else
      ACodePoint := B0;
  end
  else if (B0 and $F8) = $F0 then
  begin
    Need := 4;
    if I + 3 <= L then
      ACodePoint := ((B0 and $07) shl 18) or ((Byte(S[I + 1]) and $3F) shl 12) or
        ((Byte(S[I + 2]) and $3F) shl 6) or (Byte(S[I + 3]) and $3F)
    else
      ACodePoint := B0;
  end
  else
  begin
    Need := 1;
    ACodePoint := B0;
  end;
  if I + Need - 1 > L then Need := L - I + 1;
  SetString(ACharUtf8, PChar(@S[I]), Need);
  ACharByteLen := Need;
  Result := True;
end;

function BytesToHexSpaced(const Buf: AnsiString): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(Buf) do
  begin
    if Result <> '' then Result := Result + ' ';
    Result := Result + IntToHex(Byte(Buf[I]), 2);
  end;
end;

function ReadRawLineBytesAtOffset(const ASourcePath: string;
  const ALineByteOffset1: Int64; const ACharIndex1: Integer; out ALineRaw: AnsiString): Boolean;
var
  FS: TFileStream;
  FileSize, Pos0, End0, ReadN: Int64;
  Buf: array of Byte;
  I: Integer;
  TermB: Byte;
begin
  Result := False;
  ALineRaw := '';
  if not FileExists(ASourcePath) then Exit;
  FS := TFileStream.Create(ASourcePath, fmOpenRead or fmShareDenyNone);
  try
    FileSize := FS.Size;
    if ALineByteOffset1 < 1 then Exit;
    Pos0 := ALineByteOffset1 - 1;
    if Pos0 >= FileSize then Exit;
    SetLength(Buf, Max(4096, Min(Int64(MAX_STATS_LINE), FileSize - Pos0)));
    FileStreamSeek64(FS, Pos0, soFromBeginning);
    ReadN := FS.Read(Buf[0], Length(Buf));
    if ReadN <= 0 then Exit;
    End0 := ReadN;
    TermB := LineTermByteForFile(ASourcePath);
    for I := 0 to ReadN - 1 do
      if Buf[I] = TermB then
      begin
        End0 := I;
        Break;
      end;
    SetString(ALineRaw, PChar(@Buf[0]), End0);
    while (Length(ALineRaw) > 0) and (ALineRaw[Length(ALineRaw)] in [#10, #13]) do
      SetLength(ALineRaw, Length(ALineRaw) - 1);
    Result := True;
  finally
    FS.Free;
  end;
end;

type
  TCharacterCodeForm = class(TForm)
  private
    EdCharIdx: TEdit;
    Memo: TMemo;
    FLine1Based: Int64;
    FLineByteOffset1: Int64;
    FLineRaw: AnsiString;
    procedure EdCharIdxChange(Sender: TObject);
    procedure RefreshInfo;
  end;

procedure TCharacterCodeForm.EdCharIdxChange(Sender: TObject);
begin
  RefreshInfo;
end;

procedure TCharacterCodeForm.RefreshInfo;
var
  CharIdx, CharByteLen, I, BytePosInLine: Integer;
  CharUtf8: AnsiString;
  CodePoint: Cardinal;
  W: WideString;
  DisplayChar, Info: string;
  CharByteOffset1: Int64;
begin
  CharIdx := StrToIntDef(Trim(EdCharIdx.Text), 1);
  if CharIdx < 1 then CharIdx := 1;
  if not Utf8CharAt(FLineRaw, CharIdx, CharUtf8, CodePoint, CharByteLen) then
  begin
    Memo.Lines.Text := TrText('CharCode.InvalidIndex');
    Exit;
  end;
  BytePosInLine := 0;
  I := 1;
  while I < CharIdx do
  begin
    if not Utf8CharAt(FLineRaw, I, CharUtf8, CodePoint, CharByteLen) then Break;
    Inc(BytePosInLine, CharByteLen);
    Inc(I);
  end;
  CharByteOffset1 := FLineByteOffset1 + BytePosInLine;
  if Length(CharUtf8) = 1 then
    DisplayChar := string(CharUtf8)
  else
  begin
    W := Utf8AnsiToWideString(CharUtf8);
    DisplayChar := string(W);
  end;
  if DisplayChar = '' then
    DisplayChar := TrText('CharCode.NonPrintable');
  Info :=
    Format(TrText('CharCode.Line'), [FLine1Based]) + #13#10 +
    Format(TrText('CharCode.CharIndex'), [CharIdx]) + #13#10 +
    Format(TrText('CharCode.DisplayChar'), [DisplayChar]) + #13#10 +
    Format(TrText('CharCode.CodePoint'), [CodePoint]) + #13#10 +
    Format(TrText('CharCode.Decimal'), [CodePoint]) + #13#10 +
    Format(TrText('CharCode.Utf8Bytes'), [BytesToHexSpaced(CharUtf8)]) + #13#10 +
    Format(TrText('CharCode.ByteOffset'), [CharByteOffset1]) + #13#10 +
    Format(TrText('CharCode.Category'), [GeneralCategoryName(WideChar(CodePoint))]) + #13#10 +
    Format(TrText('CharCode.LineByteOffset'), [FLineByteOffset1]);
  Memo.Lines.Text := Info;
end;

procedure ShowCharacterCodeValueDialog(AOwner: TComponent;
  const ALine1Based: Int64; const ALineText: string;
  const ALineByteOffset1: Int64; const AInitialCharIndex1: Integer;
  const ASourcePath, ADisplayEncoding: string);
var
  Dlg: TCharacterCodeForm;
  BtnClose: TButton;
  LineRaw: AnsiString;
begin
  LineRaw := DisplayStringToFileBytes(ALineText, ADisplayEncoding);
  if (Length(LineRaw) = 0) and (ALineByteOffset1 > 0) then
    ReadRawLineBytesAtOffset(ASourcePath, ALineByteOffset1, AInitialCharIndex1, LineRaw);
  if Length(LineRaw) = 0 then
    LineRaw := AnsiString(ALineText);

  Dlg := TCharacterCodeForm.Create(AOwner);
  try
    Dlg.Caption := TrText('Character Code Value...');
    Dlg.BorderStyle := bsDialog;
    Dlg.Position := poOwnerFormCenter;
    Dlg.Width := 520;
    Dlg.Height := 420;
    Dlg.FLine1Based := ALine1Based;
    Dlg.FLineByteOffset1 := ALineByteOffset1;
    Dlg.FLineRaw := LineRaw;

    with TLabel.Create(Dlg) do
    begin
      Parent := Dlg;
      Left := 12;
      Top := 12;
      Caption := TrText('CharCode.CharIndexLabel');
    end;
    Dlg.EdCharIdx := TEdit.Create(Dlg);
    Dlg.EdCharIdx.Parent := Dlg;
    Dlg.EdCharIdx.Left := 160;
    Dlg.EdCharIdx.Top := 10;
    Dlg.EdCharIdx.Width := 80;
    Dlg.EdCharIdx.Text := IntToStr(Max(1, AInitialCharIndex1));
    Dlg.EdCharIdx.OnChange := Dlg.EdCharIdxChange;

    Dlg.Memo := TMemo.Create(Dlg);
    Dlg.Memo.Parent := Dlg;
    Dlg.Memo.Left := 12;
    Dlg.Memo.Top := 40;
    Dlg.Memo.Width := Dlg.ClientWidth - 24;
    Dlg.Memo.Height := Dlg.ClientHeight - 90;
    Dlg.Memo.Anchors := [akLeft, akTop, akRight, akBottom];
    Dlg.Memo.ReadOnly := True;
    Dlg.Memo.ScrollBars := ssVertical;
    Dlg.Memo.WordWrap := False;

    BtnClose := TButton.Create(Dlg);
    BtnClose.Parent := Dlg;
    BtnClose.Caption := TrText('Close');
    BtnClose.ModalResult := mrCancel;
    BtnClose.Cancel := True;
    BtnClose.Left := Dlg.ClientWidth - BtnClose.Width - 16;
    BtnClose.Top := Dlg.ClientHeight - BtnClose.Height - 12;
    BtnClose.Anchors := [akRight, akBottom];

    Dlg.RefreshInfo;
    Dlg.ShowModal;
  finally
    Dlg.Free;
  end;
end;

type
  TEmEditorStatsThread = class(TThread)
  private
    FSourcePath, FOutputPath: string;
    FMode: TFrequentStringsMode;
    FDedup: Boolean;
    FKeyMode: TDedupKeyMode;
    FCsvDelimiter: Char;
    FCsvColumn1: Integer;
    FMinCount: Integer;
    FSuccess, FCancelled: Boolean;
    FErrorMsg: string;
    FResultCount: Int64;
    FLoadingMsg: string;
    procedure SyncShow;
    procedure SyncHide;
    procedure SyncError;
    procedure SyncFinish;
  protected
    procedure Execute; override;
  public
    constructor Create(const ASource, AOutput: string; AMode: TFrequentStringsMode;
      ADedup: Boolean; AKeyMode: TDedupKeyMode; ACsvDel: Char; ACsvCol1, AMinCount: Integer);
  end;

constructor TEmEditorStatsThread.Create(const ASource, AOutput: string;
  AMode: TFrequentStringsMode; ADedup: Boolean; AKeyMode: TDedupKeyMode;
  ACsvDel: Char; ACsvCol1, AMinCount: Integer);
begin
  inherited Create(True);
  FreeOnTerminate := True;
  FSourcePath := ASource;
  FOutputPath := AOutput;
  FMode := AMode;
  FDedup := ADedup;
  FKeyMode := AKeyMode;
  FCsvDelimiter := ACsvDel;
  FCsvColumn1 := ACsvCol1;
  FMinCount := AMinCount;
  if FDedup then
    FLoadingMsg := TrText('Deleting duplicate lines...')
  else
    FLoadingMsg := TrText('Extracting frequent strings...');
  Synchronize(SyncShow);
  Resume;
end;

procedure TEmEditorStatsThread.SyncShow;
begin
  TfrmSmoothLoading.ShowLoading(FLoadingMsg);
  TfrmSmoothLoading.UpdateProgress(0);
  ResetEmEditorProgress(UnUtils.GetFileSize(FSourcePath));
end;

procedure TEmEditorStatsThread.SyncHide;
begin
  TfrmSmoothLoading.HideLoading;
end;

procedure TEmEditorStatsThread.SyncError;
begin
  SyncHide;
  MessageDlg(TrText('EmEditor.ErrorPrefix') + FErrorMsg, mtError, [mbOK], 0);
end;

procedure TEmEditorStatsThread.SyncFinish;
begin
  SyncHide;
  { O arquivo nao mudou, mas foi fechado para a tarefa: a lista volta a ler dele. }
  if FDedup and not FSuccess and Assigned(frmMain) then
    frmMain.ApplyMetadataOnlyPostEdit(0);
  if FCancelled then
    FastFileMsgInfo(TrText('Operation cancelled.'))
  else if FSuccess then
  begin
    if FDedup then
    begin
      if Assigned(frmMain) then
      begin
        frmMain.CloseFileStreams;
        frmMain.BeginReadSilent;
        MessageDlg(Format(TrText('EmEditor.DedupDone'), [FResultCount]),
          mtInformation, [mbOK], 0);
        frmMain.AssistantOfferAfterActivity('dedupe',
          Format(TrText('EmEditor.DedupDone'), [FResultCount]));
      end;
    end
    else
      MessageDlg(Format(TrText('EmEditor.FreqDone'), [FOutputPath, FResultCount]),
        mtInformation, [mbOK], 0);
  end
  else if FErrorMsg <> '' then
    SyncError;
end;

procedure TEmEditorStatsThread.Execute;
var
  ScanProgress: TLineStatsProgress;
  ScanStop: TLineStatsStop;
begin
  ScanProgress := procedure(const ADone, ATotal: Int64)
    begin
      PostScanProgress(ADone, ATotal, 'EmEditor.Progress.Scanning');
    end;
  ScanStop := function: Boolean
    begin
      Result := TfrmSmoothLoading.CancelRequested;
    end;
  FSuccess := False;
  FErrorMsg := '';
  try
    try
      if not FDedup then
        FResultCount := ExtractFrequentStrings(FSourcePath, FOutputPath,
          TrText('EmEditor.FreqOutputHeader'), FMode, FCsvDelimiter, FMinCount, ScanProgress, ScanStop)
      else
        FResultCount := DeleteDuplicateLines(FSourcePath, FOutputPath, FKeyMode, FCsvDelimiter,
          FCsvColumn1, ScanProgress, ScanStop);
      if FResultCount < 0 then
      begin
        FCancelled := True;
        UnUtils.TryDeleteFileWithRetry(FOutputPath, 8, 60);
        Exit;
      end;
      if not FDedup then
      begin
        FSuccess := True;
        Exit;
      end;
      TfrmSmoothLoading.PostProgressWithDetailFromWorker(96,
        TrText('EmEditor.Progress.Finalizing'));
      if not UnUtils.TryRenameTempOverTarget(FOutputPath, FSourcePath, FErrorMsg) then
        Exit;
      TfrmSmoothLoading.PostProgressFromWorker(100);
      FSuccess := True;
    except
      on E: Exception do
      begin
        FErrorMsg := UserErrorText(E, 'EmEditorStats');
        UnUtils.TryDeleteFileWithRetry(FOutputPath, 8, 60);
      end;
    end;
  finally
    TfrmSmoothLoading.ResetCancel;
    Synchronize(SyncFinish);
  end;
end;

function PromptSavePath(const ATitle, ADefaultName: string): string;
var
  Dlg: TSaveDialog;
begin
  Result := '';
  Dlg := TSaveDialog.Create(nil);
  try
    Dlg.Title := ATitle;
    Dlg.FileName := ADefaultName;
    Dlg.Filter := TrText('EmEditor.SaveFilter');
    Dlg.DefaultExt := 'csv';
    if Dlg.Execute then
      Result := Dlg.FileName;
  finally
    Dlg.Free;
  end;
end;

function RunExtractFrequentStringsDialog(AOwner: TComponent;
  const ASourcePath: string; const ACsvMode: Boolean;
  const ACsvDelimiter: Char; const ACsvColumnCount: Integer): Boolean;
var
  Dlg: TForm;
  RgMode: TRadioGroup;
  EdMin: TEdit;
  BtnOk, BtnCancel: TButton;
  Mode: TFrequentStringsMode;
  OutPath: string;
  MinCount: Integer;
begin
  Result := False;
  Dlg := TForm.Create(AOwner);
  try
    Dlg.Caption := TrText('Extract Frequent Strings...');
    Dlg.BorderStyle := bsDialog;
    Dlg.Position := poOwnerFormCenter;
    Dlg.Width := 440;
    Dlg.Height := 280;

    RgMode := TRadioGroup.Create(Dlg);
    RgMode.Parent := Dlg;
    RgMode.Left := 12;
    RgMode.Top := 12;
    RgMode.Width := Dlg.ClientWidth - 24;
    RgMode.Height := 120;
    RgMode.Caption := TrText('EmEditor.FreqModeGroup');
    RgMode.Items.Add(TrText('EmEditor.FreqModeLines'));
    RgMode.Items.Add(TrText('EmEditor.FreqModeWords'));
    RgMode.Items.Add(TrText('EmEditor.FreqModeCells'));
    RgMode.ItemIndex := 0;
    if not ACsvMode then
      RgMode.Items.Strings[2] := RgMode.Items.Strings[2] + ' (' + TrText('EmEditor.CsvNotActive') + ')';

    with TLabel.Create(Dlg) do
    begin
      Parent := Dlg;
      Left := 12;
      Top := 140;
      Caption := TrText('EmEditor.MinCountLabel');
    end;
    EdMin := TEdit.Create(Dlg);
    EdMin.Parent := Dlg;
    EdMin.Left := 200;
    EdMin.Top := 138;
    EdMin.Width := 80;
    EdMin.Text := '1';

    BtnOk := TButton.Create(Dlg);
    BtnOk.Parent := Dlg;
    BtnOk.Caption := TrText('OK');
    BtnOk.ModalResult := mrOk;
    BtnOk.Left := Dlg.ClientWidth - 180;
    BtnOk.Top := Dlg.ClientHeight - 36;

    BtnCancel := TButton.Create(Dlg);
    BtnCancel.Parent := Dlg;
    BtnCancel.Caption := TrText('Cancel');
    BtnCancel.ModalResult := mrCancel;
    BtnCancel.Cancel := True;
    BtnCancel.Left := Dlg.ClientWidth - 90;
    BtnCancel.Top := BtnOk.Top;

    if Dlg.ShowModal <> mrOk then Exit;
    case RgMode.ItemIndex of
      1: Mode := fsmWords;
      2: if ACsvMode then Mode := fsmCsvCells else Mode := fsmLines;
    else Mode := fsmLines;
    end;
    MinCount := StrToIntDef(Trim(EdMin.Text), 1);
    if MinCount < 1 then MinCount := 1;
    OutPath := PromptSavePath(TrText('Extract Frequent Strings...'),
      ChangeFileExt(ExtractFileName(ASourcePath), '_frequent.csv'));
    if OutPath = '' then Exit;
    TEmEditorStatsThread.Create(ASourcePath, OutPath, Mode, False, dkmWholeLine,
      ACsvDelimiter, 1, MinCount);
    Result := True;
  finally
    Dlg.Free;
  end;
end;

function RunDeleteDuplicateLinesDialog(AOwner: TComponent;
  const ASourcePath: string; const ACsvMode: Boolean;
  const ACsvDelimiter: Char; const ACsvColumnCount: Integer): Boolean;
var
  Dlg: TForm;
  RgKey: TRadioGroup;
  EdCol: TEdit;
  BtnOk, BtnCancel: TButton;
  KeyMode: TDedupKeyMode;
  Col1: Integer;
  TempOut: string;
begin
  Result := False;
  if not ConfirmDiskSpaceForPaths(TrText('Delete Duplicate Lines...'),
    ASourcePath, UnUtils.GetFileSize(ASourcePath)) then
    Exit;

  Dlg := TForm.Create(AOwner);
  try
    Dlg.Caption := TrText('Delete Duplicate Lines...');
    Dlg.BorderStyle := bsDialog;
    Dlg.Position := poOwnerFormCenter;
    Dlg.Width := 440;
    Dlg.Height := 260;

    RgKey := TRadioGroup.Create(Dlg);
    RgKey.Parent := Dlg;
    RgKey.Left := 12;
    RgKey.Top := 12;
    RgKey.Width := Dlg.ClientWidth - 24;
    RgKey.Height := 100;
    RgKey.Caption := TrText('EmEditor.DedupKeyGroup');
    RgKey.Items.Add(TrText('EmEditor.DedupWholeLine'));
    RgKey.Items.Add(TrText('EmEditor.DedupCsvColumn'));
    RgKey.ItemIndex := 0;

    with TLabel.Create(Dlg) do
    begin
      Parent := Dlg;
      Left := 12;
      Top := 120;
      Caption := TrText('EmEditor.DedupColumnLabel');
    end;
    EdCol := TEdit.Create(Dlg);
    EdCol.Parent := Dlg;
    EdCol.Left := 200;
    EdCol.Top := 118;
    EdCol.Width := 60;
    EdCol.Text := '1';
    EdCol.Enabled := ACsvMode;

    BtnOk := TButton.Create(Dlg);
    BtnOk.Parent := Dlg;
    BtnOk.Caption := TrText('OK');
    BtnOk.ModalResult := mrOk;
    BtnOk.Left := Dlg.ClientWidth - 180;
    BtnOk.Top := Dlg.ClientHeight - 36;

    BtnCancel := TButton.Create(Dlg);
    BtnCancel.Parent := Dlg;
    BtnCancel.Caption := TrText('Cancel');
    BtnCancel.ModalResult := mrCancel;
    BtnCancel.Cancel := True;
    BtnCancel.Left := Dlg.ClientWidth - 90;
    BtnCancel.Top := BtnOk.Top;

    if Dlg.ShowModal <> mrOk then Exit;
    if RgKey.ItemIndex = 1 then
    begin
      if not ACsvMode then
      begin
        MessageDlg(TrText('EmEditor.DedupNeedCsv'), mtWarning, [mbOK], 0);
        Exit;
      end;
      KeyMode := dkmCsvColumn;
    end
    else
      KeyMode := dkmWholeLine;
    Col1 := StrToIntDef(Trim(EdCol.Text), 1);
    if Col1 < 1 then Col1 := 1;

    TempOut := EmNewFastFileTemp('emdedup');
    UnUtils.TryDeleteFileWithRetry(TempOut, 8, 60);
    TEmEditorStatsThread.Create(ASourcePath, TempOut, fsmLines, True, KeyMode,
      ACsvDelimiter, Col1, 1);
    Result := True;
  finally
    Dlg.Free;
  end;
end;

end.
