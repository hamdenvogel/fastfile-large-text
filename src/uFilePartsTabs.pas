unit uFilePartsTabs;

{ Abas "Dividir arquivo em partes" e "Mesclar arquivos". O trabalho com bytes esta' em
  uFileParts; a tela aqui so' recolhe as opcoes, resume e mostra a previa. }

interface

uses
  System.SysUtils, System.Classes, System.IniFiles, Vcl.Controls, Vcl.StdCtrls, sTooledit, sSpinEdit,
  sMemo, sCheckbox, sRadioButton, uFileParts, uToolTabUi;

type
  TSplitPartsTab = class(TToolTabForm)
  private
    FSource: TsFilenameEdit;
    FOutDir: TsDirectoryEdit;
    FRule: array[TPartRule] of TsRadioButton;
    FParts, FSize, FLines: TsSpinEdit;
    FUnit: TComboBox;
    FQuick: array[0..5] of TButton;
    FRepeat, FExact: TsCheckBox;
    FHead, FFoot: TsMemo;
    FCards: array[0..3] of TToolCard;
    LSource, LInfo, LParts, LQuick, LCut, LDir, LDirHint, LHead, LFoot, LDrop: TLabel;
    function Rule: TPartRule;
    procedure QuickClick(Sender: TObject);
    function GetSource: string;
    procedure SetSource(const AValue: string);
  protected
    procedure Build; override;
    procedure ApplyTexts; override;
    procedure UpdateState; override;
    procedure UpdateFacts; override;
    procedure ResetOptions; override;
    procedure LoadPrefs(AIni: TCustomIniFile); override;
    procedure SavePrefs(AIni: TCustomIniFile); override;
    procedure DropPaths(const APaths: TArray<string>); override;
    function PreviewWork: TToolPreviewWork; override;
    function GuideText: string; override;
  public
    function Options: TPartOptions;
    property SourcePath: string read GetSource write SetSource;
  end;

  TMergeFilesTab = class(TToolTabForm)
  private
    FDest, FSource, FOutput: TsFilenameEdit;
    FSelf, FRange, FSkipFirst, FFixBreaks, FNewFile: TsCheckBox;
    FFrom, FTo: TEdit;
    FMode: array[0..2] of TsRadioButton;
    FLine: TsSpinEdit;
    FSwap: TButton;
    FCards: array[0..4] of TToolCard;
    LDestInfo, LSourceInfo, LJoin, LFrom, LTo, LRange, LDrop: TLabel;
    procedure SwapClick(Sender: TObject);
    procedure DigitsOnly(Sender: TObject; var Key: Char);
    function GetDest: string;
    procedure SetDest(const AValue: string);
    function GetSource: string;
    procedure SetSource(const AValue: string);
    function GetMode: Integer;
    procedure SetMode(AValue: Integer);
    function GetAfterLine: Int64;
    procedure SetAfterLine(const AValue: Int64);
    function GetOutput: string;
  protected
    procedure Build; override;
    procedure ApplyTexts; override;
    procedure UpdateState; override;
    procedure UpdateFacts; override;
    procedure ResetOptions; override;
    procedure LoadPrefs(AIni: TCustomIniFile); override;
    procedure SavePrefs(AIni: TCustomIniFile); override;
    procedure DropPaths(const APaths: TArray<string>); override;
    function PreviewWork: TToolPreviewWork; override;
    function GuideText: string; override;
  public
    { Origem = nome.partNNN: junta todas as partes em vez de inserir uma. }
    function JoinWhole: string;
    { 0 e 0: a origem inteira. '' quando esta' certo; senao a mensagem. }
    function LineRange(out AFrom, ATo: Int64): string;
    function RangeText: string;
    function SelfMerge: Boolean;
    function SkipFirst: Boolean;
    function FixBreaks: Boolean;
    function SaveToNew: Boolean;
    property DestPath: string read GetDest write SetDest;
    { Vazio ao gravar: o proprio destino. }
    property SourcePath: string read GetSource write SetSource;
    { 0: no comeco; 1: depois da linha; 2: no fim. }
    property InsertMode: Integer read GetMode write SetMode;
    property AfterLine: Int64 read GetAfterLine write SetAfterLine;
    property OutputPath: string read GetOutput;
  end;

{ Espaco livre no disco do caminho; -1 quando nao da' para saber. }
function FreeSpaceFor(const APath: string): Int64;

implementation

uses
  Winapi.Windows, System.Math, System.StrUtils, uI18n, UnConsts, uUserPrefs, uDiskSpaceCheck,
  uFastFilePaths, uTextEncoding, uBidiLayout, UnUtils;

const
  MB = Int64(1024 * 1024);
  GB = 1024 * MB;
  QUICK_PARTS: array[0..5] of Int64 = (2, 4, 5, 10, 20, 50);
  QUICK_SIZE: array[0..5] of Int64 = (50 * MB, 100 * MB, 500 * MB, 1 * GB, 2 * GB, 4 * GB);
  QUICK_LINES: array[0..5] of Int64 = (10000, 50000, 100000, 500000, 1000000, 5000000);

function FreeSpaceFor(const APath: string): Int64;
var
  A, T: Int64;
begin
  if (APath = '') or
     not GetDiskFreeSpaceEx(PChar(ExtractFilePath(ExpandFileName(APath))), A, T, nil) then
    A := -1;
  Result := A;
end;

function SizeOrDash(const ABytes: Int64): string;
begin
  if ABytes < 0 then Result := '' else Result := FormatByteSize(ABytes);
end;

function Pad(const S: string; ALen: Integer): string;
begin
  Result := S + StringOfChar(' ', Max(1, ALen - Length(S)));
end;

function NoColon(const S: string): string;
begin
  Result := S.TrimRight([':', #$FF1A, ' ', #$00A0, #$202F]);
end;

procedure NoLimit(E: TsFilenameEdit);
begin
  { O padrao do componente corta em 255 caracteres. }
  E.MaxLength := 0;
  E.BoundLabel.Active := False;
  BidiKeepLtr(E);
end;

{ TSplitPartsTab }

procedure TSplitPartsTab.Build;
var
  R: TPartRule;
  I: Integer;

  function Spin(ACard: TToolCard; const AMin, AMax: Int64; AWidth: Integer): TsSpinEdit;
  begin
    Result := TsSpinEdit.Create(Self);
    Result.Parent := ACard;
    Result.MinValue := AMin;
    Result.MaxValue := AMax;
    Result.OnChange := Changed;
    ACard.Add(Result, [], AWidth);
  end;

begin
  FCards[0] := NewCard(1);
  FCards[1] := NewCard(2);
  FCards[2] := NewCard(1);
  FCards[3] := NewCard(2);

  LSource := NewLabel(FCards[0]);
  FCards[0].Add(LSource);
  FSource := TsFilenameEdit.Create(Self);
  FSource.Parent := FCards[0];
  NoLimit(FSource);
  FSource.OnChange := Changed;
  FCards[0].Add(FSource, [cfNewLine, cfFill], 160);
  LInfo := NewLabel(FCards[0], True);
  FCards[0].Add(LInfo, [cfWrap]);
  LDrop := NewLabel(FCards[0], True);
  FCards[0].Add(LDrop, [cfWrap]);

  LDir := NewLabel(FCards[1]);
  FCards[1].Add(LDir);
  FOutDir := TsDirectoryEdit.Create(Self);
  FOutDir.Parent := FCards[1];
  FOutDir.MaxLength := 0;
  FOutDir.BoundLabel.Active := False;
  FOutDir.OnChange := Changed;
  BidiKeepLtr(FOutDir);
  FCards[1].Add(FOutDir, [cfNewLine, cfFill], 160);
  LDirHint := NewLabel(FCards[1], True);
  FCards[1].Add(LDirHint, [cfWrap]);

  for R := Low(TPartRule) to High(TPartRule) do
  begin
    FRule[R] := TsRadioButton.Create(Self);
    FRule[R].Parent := FCards[2];
    FRule[R].OnClick := Changed;
    FCards[2].Add(FRule[R], [cfNewLine]);
    case R of
      prEqualSize:
        begin
          { Vale para as duas divisoes em partes iguais. }
          LParts := NewLabel(FCards[2]);
          FCards[2].Add(LParts, [cfNewLine]);
          FParts := Spin(FCards[2], SPLIT_PARTS_MIN, PrefSplitPartsMax, 90);
        end;
      prMaxSize:
        begin
          FSize := Spin(FCards[2], 1, 999999, 90);
          FUnit := TComboBox.Create(Self);
          FUnit.Parent := FCards[2];
          FUnit.Style := csDropDownList;
          FUnit.OnChange := Changed;
          FCards[2].Add(FUnit, [], 70);
        end;
      prMaxLines: FLines := Spin(FCards[2], 1, Int64(999999999999), 130);
    end;
  end;
  LQuick := NewLabel(FCards[2], True);
  FCards[2].Add(LQuick, [cfNewLine]);
  for I := 0 to High(FQuick) do
  begin
    FQuick[I] := NewButton(FCards[2], QuickClick);
    FQuick[I].Tag := I;
    FCards[2].Add(FQuick[I], [], 40);
  end;
  FRepeat := TsCheckBox.Create(Self);
  FRepeat.Parent := FCards[2];
  FRepeat.OnClick := Changed;
  FCards[2].Add(FRepeat, [cfNewLine]);
  FExact := TsCheckBox.Create(Self);
  FExact.Parent := FCards[2];
  FExact.OnClick := Changed;
  FCards[2].Add(FExact, [cfNewLine]);
  LCut := NewLabel(FCards[2], True);
  FCards[2].Add(LCut, [cfWrap]);

  LHead := NewLabel(FCards[3]);
  FCards[3].Add(LHead);
  FHead := TsMemo.Create(Self);
  FHead.Parent := FCards[3];
  FHead.ScrollBars := ssVertical;
  AttachEditMenu(FHead);
  FCards[3].Add(FHead, [cfNewLine, cfFill], 160, 56);
  LFoot := NewLabel(FCards[3]);
  FCards[3].Add(LFoot, [cfNewLine]);
  FFoot := TsMemo.Create(Self);
  FFoot.Parent := FCards[3];
  FFoot.ScrollBars := ssVertical;
  AttachEditMenu(FFoot);
  FCards[3].Add(FFoot, [cfNewLine, cfFill, cfGrow], 160, 56);
end;

function TSplitPartsTab.GuideText: string;
begin
  Result := TrText('SplitEqualParts.Guide');
end;

procedure TSplitPartsTab.ApplyTexts;
var
  I: Integer;
begin
  Caption := TrText('Split file into equal parts');
  inherited;
  FCards[0].Title := TrText('MergeFiles.Sec.Files');
  FCards[1].Title := TrText('ToolTab.WhereToSave');
  FCards[2].Title := TrText('Split.HowTo');
  FCards[3].Title := TrText('SplitEqualParts.Sec.Inject');
  LSource.Caption := TrText('Source file to split (path or picker):');
  LDrop.Caption := TrText('You can drag and drop the source file into this window.');
  FSource.Filter := TrText('All files (*.*)|*.*');
  LDir.Caption := TrText('ToolTab.OutFolder');
  LDirHint.Caption := TrText('ToolTab.SameFolder');
  FRule[prEqualLines].Caption := TrText('Split.RuleEqualLines');
  FRule[prEqualSize].Caption := TrText('Split.RuleEqualSize');
  FRule[prMaxSize].Caption := TrText('Split.RuleMaxSize');
  FRule[prMaxLines].Caption := TrText('Split.RuleMaxLines');
  I := FUnit.ItemIndex;
  FUnit.Items.Text := TrText('DiskSpace.Unit.MB') + #13#10 + TrText('DiskSpace.Unit.GB');
  FUnit.ItemIndex := Max(0, I);
  LParts.Caption := TrText('Number of parts:');
  LQuick.Caption := TrText('ToolTab.Quick');
  FRepeat.Caption := TrText('Split.RepeatFirst');
  FExact.Caption := TrText('Split.Exact');
  LCut.Caption := TrText('Split.NeverCut');
  LHead.Caption := TrText('Header (optional):');
  LFoot.Caption := TrText('Footer (optional):');
end;

function TSplitPartsTab.Rule: TPartRule;
begin
  for Result := Low(TPartRule) to High(TPartRule) do
    if FRule[Result].Checked then Exit;
  Result := prEqualLines;
end;

procedure TSplitPartsTab.UpdateState;
var
  I: Integer;
  R: TPartRule;
  S: string;
begin
  R := Rule;
  FParts.Enabled := R in [prEqualLines, prEqualSize];
  LParts.Enabled := FParts.Enabled;
  FSize.Enabled := R = prMaxSize;
  FUnit.Enabled := R = prMaxSize;
  FLines.Enabled := R = prMaxLines;
  for I := 0 to High(FQuick) do
  begin
    case R of
      prMaxSize: S := ReplaceStr(FormatByteSize(QUICK_SIZE[I]), FormatSettings.DecimalSeparator +
        IfThen(QUICK_SIZE[I] >= GB, '00', '0'), '');
      prMaxLines: S := FormatNumber(QUICK_LINES[I]);
    else
      S := FormatNumber(QUICK_PARTS[I]);
    end;
    FQuick[I].Caption := S;
  end;
  FRepeat.Enabled := not FExact.Checked;
  FHead.Enabled := not FExact.Checked;
  FFoot.Enabled := not FExact.Checked;
  LHead.Enabled := not FExact.Checked;
  LFoot.Enabled := not FExact.Checked;
end;

procedure TSplitPartsTab.QuickClick(Sender: TObject);
var
  I: Integer;
begin
  I := TButton(Sender).Tag;
  case Rule of
    prMaxSize:
      if QUICK_SIZE[I] >= GB then
      begin
        FUnit.ItemIndex := 1;
        FSize.Value := QUICK_SIZE[I] div GB;
      end
      else
      begin
        FUnit.ItemIndex := 0;
        FSize.Value := QUICK_SIZE[I] div MB;
      end;
    prMaxLines: FLines.Value := QUICK_LINES[I];
  else
    FParts.Value := Min(QUICK_PARTS[I], Int64(PrefSplitPartsMax));
  end;
  Changed(nil);
end;

function TSplitPartsTab.Options: TPartOptions;
begin
  Result := TPartOptions.Default(FParts.Value);
  Result.Rule := Rule;
  Result.MaxBytes := FSize.Value * IfThen(FUnit.ItemIndex = 1, GB, MB);
  Result.MaxLines := FLines.Value;
  Result.MaxParts := PrefSplitPartsMax;
  Result.OutDir := Trim(FOutDir.Text);
  Result.Exact := FExact.Checked;
  if not Result.Exact then
  begin
    Result.Header := FHead.Text;
    Result.Footer := FFoot.Text;
    Result.RepeatFirstLine := FRepeat.Checked;
  end;
end;

procedure TSplitPartsTab.UpdateFacts;
var
  Src, Note, Each: string;
  O: TPartOptions;
  Size, Known, N, Free: Int64;
  Old: Integer;
  Tone: TToolTone;
begin
  Src := SourcePath;
  Known := 0;
  if (Src <> '') and FileExists(Src) then
    Known := FastFileKnownLineCount(Src);
  LInfo.Caption := FileFacts(Src, Known);
  LInfo.Visible := LInfo.Caption <> '';
  LDrop.Visible := LInfo.Caption = '';
  if LInfo.Caption = '' then
  begin
    if Src = '' then
      SetFacts([], TrText('Source file is required.'))
    else
      SetFacts([], TrText('Source file not found.'), ttError);
    Exit;
  end;
  O := Options;
  Size := UnUtils.GetFileSize(Src);
  Note := '';
  Tone := ttInfo;
  N := 0;
  case O.Rule of
    prMaxSize: N := (Size + O.MaxBytes - 1) div O.MaxBytes;
    prMaxLines:
      if Known > 0 then
        N := (Known + O.MaxLines - 1) div O.MaxLines
      else
        Note := TrText('Split.CountLater');
  else
    N := O.Parts;
  end;
  Each := '';
  if N > 0 then
    Each := FormatByteSize(Size div N);
  Free := FreeSpaceFor(IncludeTrailingPathDelimiter(IfThen(O.OutDir <> '', O.OutDir, ExtractFilePath(Src))));
  Old := Length(ExistingParts(Src, O.OutDir));
  if Old > 0 then
  begin
    Note := Format(TrText('Split.ReplaceParts'), [Old]);
    Tone := ttWarn;
  end;
  if Size = 0 then
  begin
    Note := TrText('Source file is empty.');
    Tone := ttError;
  end
  else if N > O.MaxParts then
  begin
    Note := Format(TrText('Split.TooManyParts'), [N, Int64(O.MaxParts)]);
    Tone := ttError;
  end
  else if (Free >= 0) and (Free < Size) then
  begin
    Note := Format(TrText('Not enough disk space: need %s, free %s.'),
      [FormatByteSize(Size), FormatByteSize(Free)]);
    Tone := ttError;
  end;
  SetFacts([
    TrText('Assistant.Offer.FileInfo.Size'), FormatByteSize(Size),
    TrText('Number of parts:'), IfThen(N > 0, FormatNumber(N), ''),
    TrText('Split.EachPart'), Each,
    TrText('ExportDone.FolderLabel'), ExcludeTrailingPathDelimiter(ExtractFilePath(PartFileName(Src, O.OutDir, 1))),
    TrText('ToolTab.FreeSpace'), SizeOrDash(Free)], Note, Tone);
end;

procedure TSplitPartsTab.ResetOptions;
begin
  FRule[prEqualLines].Checked := True;
  FParts.Value := 2;
  FSize.Value := 100;
  FUnit.ItemIndex := 0;
  FLines.Value := 100000;
  FRepeat.Checked := False;
  FExact.Checked := False;
  FOutDir.Text := '';
end;

procedure TSplitPartsTab.LoadPrefs(AIni: TCustomIniFile);
begin
  FRule[TPartRule(EnsureRange(AIni.ReadInteger('Split', 'Rule', 0), 0, Ord(High(TPartRule))))].Checked := True;
  FParts.Value := EnsureRange(AIni.ReadInteger('Split', 'Parts', 2), SPLIT_PARTS_MIN, PrefSplitPartsMax);
  FSize.Value := EnsureRange(AIni.ReadInteger('Split', 'Size', 100), 1, 999999);
  FUnit.Items.Text := 'MB'#13#10'GB';
  FUnit.ItemIndex := EnsureRange(AIni.ReadInteger('Split', 'Unit', 0), 0, 1);
  FLines.Value := Max(1, StrToInt64Def(AIni.ReadString('Split', 'Lines', ''), 100000));
  FRepeat.Checked := AIni.ReadBool('Split', 'RepeatFirst', False);
  FExact.Checked := AIni.ReadBool('Split', 'Exact', False);
end;

procedure TSplitPartsTab.SavePrefs(AIni: TCustomIniFile);
begin
  AIni.WriteInteger('Split', 'Rule', Ord(Rule));
  AIni.WriteInteger('Split', 'Parts', FParts.Value);
  AIni.WriteInteger('Split', 'Size', FSize.Value);
  AIni.WriteInteger('Split', 'Unit', FUnit.ItemIndex);
  AIni.WriteString('Split', 'Lines', IntToStr(FLines.Value));
  AIni.WriteBool('Split', 'RepeatFirst', FRepeat.Checked);
  AIni.WriteBool('Split', 'Exact', FExact.Checked);
end;

procedure TSplitPartsTab.DropPaths(const APaths: TArray<string>);
begin
  SourcePath := APaths[0];
end;

function TSplitPartsTab.GetSource: string;
begin
  Result := Trim(FSource.Text);
end;

procedure TSplitPartsTab.SetSource(const AValue: string);
begin
  FSource.Text := AValue;
end;

function TSplitPartsTab.PreviewWork: TToolPreviewWork;
var
  Src, ColLines, ColSize: string;
  O: TPartOptions;
begin
  Src := SourcePath;
  O := Options;
  ColLines := TrText('Assistant.Offer.FileInfo.Lines');
  ColSize := TrText('Assistant.Offer.FileInfo.Size');
  Result := function(const AProgress: TPartProgress; const ACancel: TPartCancel): string
    var
      P: TPartPlan;
      B: TStringBuilder;
      I, W, WL: Integer;
      From: Int64;
      Range: string;
    begin
      if not FileExists(Src) then
        Exit(TrText('Source file not found.'));
      P := PlanParts(Src, O, AProgress, ACancel);
      W := Length(ExtractFileName(PartFileName(Src, O.OutDir, P.Count))) + 3;
      WL := 0;
      if P.Lines > 0 then
        WL := 2 * Length(FormatNumber(P.Lines)) + 6;
      B := TStringBuilder.Create;
      try
        B.AppendLine(ExtractFilePath(PartFileName(Src, O.OutDir, 1)));
        B.AppendLine;
        B.Append(Pad('', W));
        if P.Lines > 0 then B.Append(Pad(ColLines, WL));
        B.AppendLine(ColSize);
        From := 1;
        for I := 0 to P.Count - 1 do
        begin
          B.Append(Pad(ExtractFileName(PartFileName(Src, O.OutDir, I + 1)), W));
          if P.Lines > 0 then
          begin
            Range := FormatNumber(From) + ' - ' + FormatNumber(P.LastLines[I]);
            From := P.LastLines[I] + 1;
            B.Append(Pad(Range, WL));
          end;
          B.AppendLine(FormatByteSize(P.PartBytes(I)));
        end;
        Result := B.ToString;
      finally
        B.Free;
      end;
    end;
end;

{ TMergeFilesTab }

procedure TMergeFilesTab.Build;
var
  I: Integer;

  function PathEdit(ACard: TToolCard; AKind: TFileDialogKind): TsFilenameEdit;
  begin
    Result := TsFilenameEdit.Create(Self);
    Result.Parent := ACard;
    Result.DialogKind := AKind;
    NoLimit(Result);
    Result.OnChange := Changed;
    ACard.Add(Result, [cfNewLine, cfFill], 160);
  end;

  function Check(ACard: TToolCard; AFlags: TCellFlags = [cfNewLine]): TsCheckBox;
  begin
    Result := TsCheckBox.Create(Self);
    Result.Parent := ACard;
    Result.OnClick := Changed;
    ACard.Add(Result, AFlags);
  end;

  function Num(ACard: TToolCard): TEdit;
  begin
    Result := TEdit.Create(Self);
    Result.Parent := ACard;
    Result.MaxLength := 15;
    Result.OnKeyPress := DigitsOnly;
    Result.OnChange := Changed;
    ACard.Add(Result, [], 110);
  end;

begin
  FCards[0] := NewCard(1);
  FCards[4] := NewCard(2);
  FCards[1] := NewCard(1);
  FCards[2] := NewCard(2);
  FCards[3] := NewCard(0);

  FDest := PathEdit(FCards[0], dkOpen);
  LDestInfo := NewLabel(FCards[0], True);
  FCards[0].Add(LDestInfo, [cfWrap]);
  FSwap := NewButton(FCards[0], SwapClick);
  FCards[0].Add(FSwap, [cfNewLine]);
  FSelf := Check(FCards[0], []);

  FSource := PathEdit(FCards[4], dkOpen);
  LSourceInfo := NewLabel(FCards[4], True);
  FCards[4].Add(LSourceInfo, [cfWrap]);
  LDrop := NewLabel(FCards[4], True);
  FCards[4].Add(LDrop, [cfWrap]);
  LJoin := NewLabel(FCards[4], True);
  FCards[4].Add(LJoin, [cfWrap]);

  FRange := Check(FCards[1]);
  LFrom := NewLabel(FCards[1]);
  FCards[1].Add(LFrom, [cfNewLine]);
  FFrom := Num(FCards[1]);
  LTo := NewLabel(FCards[1]);
  FCards[1].Add(LTo);
  FTo := Num(FCards[1]);
  LRange := NewLabel(FCards[1], True);
  FCards[1].Add(LRange, [cfWrap]);
  FSkipFirst := Check(FCards[1]);

  for I := 0 to 2 do
  begin
    FMode[I] := TsRadioButton.Create(Self);
    FMode[I].Parent := FCards[2];
    FMode[I].OnClick := Changed;
    FCards[2].Add(FMode[I], [cfNewLine]);
    if I = 1 then
    begin
      FLine := TsSpinEdit.Create(Self);
      FLine.Parent := FCards[2];
      FLine.MinValue := 1;
      FLine.MaxValue := Int64(999999999999);
      FLine.OnChange := Changed;
      FCards[2].Add(FLine, [], 130);
    end;
  end;
  FFixBreaks := Check(FCards[2]);

  FNewFile := Check(FCards[3]);
  FOutput := PathEdit(FCards[3], dkSave);
end;

function TMergeFilesTab.GuideText: string;
begin
  Result := TrText('MergeFiles.Guide');
end;

procedure TMergeFilesTab.ApplyTexts;
begin
  Caption := TrText('Merge files');
  inherited;
  FCards[0].Title := NoColon(TrText('Destination file:'));
  FCards[4].Title := NoColon(TrText('Source file:'));
  FCards[1].Title := TrText('MergeFiles.Sec.Copy');
  FCards[2].Title := TrText('MergeFiles.Sec.Insert');
  FCards[3].Title := TrText('ToolTab.WhereToSave');
  FDest.Filter := TrText('All files (*.*)|*.*');
  FSource.Filter := FDest.Filter;
  FOutput.Filter := FDest.Filter;
  FSwap.Caption := TrText('DiffX.Swap');
  FSelf.Caption := TrText('Merge the file into itself');
  LJoin.Caption := TrText('MergeFiles.Hint.JoinParts');
  LDrop.Caption := TrText('You can drag and drop the source file into this window.');
  FRange.Caption := TrText('Copy only a specific range of lines from source');
  LFrom.Caption := TrText('From line:');
  LTo.Caption := TrText('To line:');
  LRange.Caption := TrText('MergeFiles.Hint.LineRange');
  FSkipFirst.Caption := TrText('MergeFiles.SkipFirst');
  FMode[0].Caption := TrText('Insert source at beginning (first line).');
  FMode[1].Caption := TrText('Insert source after destination line.');
  FMode[2].Caption := TrText('Insert source at end of destination file.');
  FFixBreaks.Caption := TrText('MergeFiles.FixBreaks');
  FNewFile.Caption := TrText('ToolTab.SaveToNew');
end;

function TMergeFilesTab.JoinWhole: string;
var
  N: Integer;
begin
  if FSelf.Checked or not ParsePartPath(SourcePath, Result, N) then
    Result := '';
end;

procedure TMergeFilesTab.UpdateState;
var
  Join: Boolean;
begin
  if FSelf.Checked then
  begin
    if FSource.Text <> FDest.Text then FSource.Text := FDest.Text;
  end;
  FSource.Enabled := not FSelf.Checked;
  FSwap.Enabled := not FSelf.Checked;
  Join := JoinWhole <> '';
  { Juntar partes: o destino e' o arquivo novo, e entram todas as linhas, na ordem. }
  FRange.Enabled := not Join;
  LFrom.Visible := FRange.Checked and not Join;
  FFrom.Visible := LFrom.Visible;
  LTo.Visible := LFrom.Visible;
  FTo.Visible := LFrom.Visible;
  LRange.Visible := LFrom.Visible;
  FMode[0].Enabled := not Join;
  FMode[1].Enabled := not Join;
  FMode[2].Enabled := not Join;
  FLine.Enabled := FMode[1].Checked and not Join;
  FFixBreaks.Enabled := not Join;
  FNewFile.Enabled := not Join;
  FOutput.Visible := FNewFile.Checked and not Join;
end;

procedure TMergeFilesTab.UpdateFacts;
var
  D, S, Whole, Note: string;
  DSize, SSize, KD, KS, Free, F, T, Need: Int64;
  Parts: TArray<string>;
  P: string;
  Tone: TToolTone;

  procedure Info(ALabel: TLabel; const APath: string; out AKnown: Int64);
  begin
    AKnown := 0;
    if (APath <> '') and FileExists(APath) then
      AKnown := FastFileKnownLineCount(APath);
    ALabel.Caption := FileFacts(APath, AKnown);
    ALabel.Visible := ALabel.Caption <> '';
  end;

  procedure Fail(const AMsg: string; ATone: TToolTone);
  begin
    if ATone >= Tone then
    begin
      Note := AMsg;
      Tone := ATone;
    end;
  end;

begin
  D := DestPath;
  S := SourcePath;
  Info(LDestInfo, D, KD);
  Info(LSourceInfo, S, KS);
  if FSelf.Checked then LSourceInfo.Visible := False;
  LJoin.Visible := not FSelf.Checked;
  LDrop.Visible := not LSourceInfo.Visible and not FSelf.Checked;
  Note := '';
  Tone := ttInfo;
  Whole := JoinWhole;
  if Whole <> '' then
  begin
    Parts := ExistingParts(Whole, '');
    SSize := 0;
    for P in Parts do Inc(SSize, UnUtils.GetFileSize(P));
    Free := FreeSpaceFor(IfThen(D <> '', D, Whole));
    if Length(Parts) = 0 then
      Fail(TrText('MergeFiles.Join.NoPartsFound'), ttError)
    else if (Free >= 0) and (Free < SSize) then
      Fail(Format(TrText('Not enough disk space: need %s, free %s.'),
        [FormatByteSize(SSize), FormatByteSize(Free)]), ttError)
    else if (D <> '') and FileExists(D) then
      Fail(Trim(ReplaceStr(ReplaceStr(Format(TrText('MergeFiles.Join.OverwriteConfirm'), [D]), #13#10#13#10, '  '),
        #13#10, ' ')), ttWarn);
    SetFacts([
      TrText('Number of parts:'), FormatNumber(Length(Parts)),
      TrText('ToolTab.ResultSize'), FormatByteSize(SSize),
      TrText('ExportDone.FileLabel'), IfThen(D <> '', D, JoinedPath(Whole)),
      TrText('ToolTab.FreeSpace'), SizeOrDash(Free)], Note, Tone);
    Exit;
  end;
  if D = '' then
  begin
    SetFacts([], TrText('Please select/read the destination file first.'));
    Exit;
  end;
  if S = '' then
  begin
    SetFacts([], TrText('Source file is required.'));
    Exit;
  end;
  if not FileExists(D) then
  begin
    SetFacts([], TrText('Destination file not found.'), ttError);
    Exit;
  end;
  if not FileExists(S) then
  begin
    SetFacts([], TrText('Source file not found.'), ttError);
    Exit;
  end;
  DSize := UnUtils.GetFileSize(D);
  SSize := UnUtils.GetFileSize(S);
  P := LineRange(F, T);
  if P <> '' then Fail(P, ttWarn);
  if not SameTextEncodingFamily(TextLayoutOf(D).Enc, TextLayoutOf(S).Enc) then
    Fail(Format(TrText('MergeFiles.EncDiffers'), [TextLayoutOf(D).Enc, TextLayoutOf(S).Enc]), ttWarn);
  if not FSelf.Checked and SameText(ExpandFileName(D), ExpandFileName(S)) then
    Fail(TrText('Source and destination files must be different.'), ttError);
  if SaveToNew and (OutputPath = '') then
    Fail(TrText('Please specify an output filename.'), ttWarn);
  Free := FreeSpaceFor(IfThen(SaveToNew and (OutputPath <> ''), OutputPath, D));
  { No fim do proprio destino so' se acrescenta; o resto passa por uma copia completa. }
  Need := SSize;
  if FMode[0].Checked or FMode[1].Checked or SaveToNew then Inc(Need, DSize);
  if (F = 0) and (Free >= 0) and (Free < Need) then
    Fail(Format(TrText('Not enough disk space: need %s, free %s.'),
      [FormatByteSize(Need), FormatByteSize(Free)]), ttError);
  SetFacts([
    TrText('MergeFiles.Sec.Copy'), RangeText,
    TrText('ToolTab.ResultSize'), IfThen(F = 0, FormatByteSize(DSize + SSize), ''),
    TrText('ToolTab.ResultLines'), IfThen((KD > 0) and ((KS > 0) or (F > 0)),
      FormatNumber(KD + IfThen(F > 0, T - F + 1, KS)), ''),
    TrText('ExportDone.FileLabel'), IfThen(SaveToNew, OutputPath, D),
    TrText('ToolTab.FreeSpace'), SizeOrDash(Free)], Note, Tone);
end;

function TMergeFilesTab.LineRange(out AFrom, ATo: Int64): string;
begin
  Result := '';
  AFrom := 0;
  ATo := 0;
  if not FRange.Checked then Exit;
  if Trim(FFrom.Text) = '' then
    Result := TrText('Error: "From line" cannot be empty.')
  else if Trim(FTo.Text) = '' then
    Result := TrText('Error: "To line" cannot be empty.')
  else if not TryStrToInt64(Trim(FFrom.Text), AFrom) then
    Result := TrText('Error: "From line" must be a valid number.')
  else if not TryStrToInt64(Trim(FTo.Text), ATo) then
    Result := TrText('Error: "To line" must be a valid number.')
  else if AFrom < 1 then
    Result := TrText('Error: "From line" must be at least 1.')
  else if ATo < 1 then
    Result := TrText('Error: "To line" must be at least 1.')
  else if AFrom > ATo then
    Result := Format(TrText('Error: "From line" (%d) cannot be greater than "To line" (%d).'), [AFrom, ATo]);
  if Result <> '' then
  begin
    AFrom := 0;
    ATo := 0;
  end;
end;

function TMergeFilesTab.RangeText: string;
var
  F, T: Int64;
begin
  LineRange(F, T);
  if FRange.Checked then
    Result := Trim(FFrom.Text) + '..' + Trim(FTo.Text)
  else
    Result := TrText('AI.Context.AllSourceLines');
end;

function TMergeFilesTab.SelfMerge: Boolean;
begin
  Result := FSelf.Checked;
end;

function TMergeFilesTab.SkipFirst: Boolean;
begin
  Result := FSkipFirst.Checked;
end;

function TMergeFilesTab.FixBreaks: Boolean;
begin
  Result := FFixBreaks.Checked;
end;

function TMergeFilesTab.SaveToNew: Boolean;
begin
  Result := FNewFile.Checked and (JoinWhole = '');
end;

procedure TMergeFilesTab.ResetOptions;
begin
  FRange.Checked := False;
  FFrom.Text := '1';
  FTo.Text := '1';
  FMode[0].Checked := True;
  FLine.Value := 1;
  FSkipFirst.Checked := False;
  FFixBreaks.Checked := True;
  FNewFile.Checked := False;
end;

procedure TMergeFilesTab.LoadPrefs(AIni: TCustomIniFile);
begin
  { So' o que nao muda o resultado sem aviso ao trocar de arquivo; posicao e linhas nao. }
  FFixBreaks.Checked := AIni.ReadBool('MergeFiles', 'FixBreaks', True);
  FNewFile.Checked := AIni.ReadBool('MergeFiles', 'NewFile', False);
end;

procedure TMergeFilesTab.SavePrefs(AIni: TCustomIniFile);
begin
  AIni.WriteBool('MergeFiles', 'FixBreaks', FFixBreaks.Checked);
  AIni.WriteBool('MergeFiles', 'NewFile', FNewFile.Checked);
end;

procedure TMergeFilesTab.DropPaths(const APaths: TArray<string>);
begin
  { Dois de uma vez: destino e origem. }
  if Length(APaths) > 1 then
  begin
    DestPath := APaths[0];
    SourcePath := APaths[1];
  end
  else
    SourcePath := APaths[0];
end;

procedure TMergeFilesTab.SwapClick(Sender: TObject);
var
  S: string;
begin
  S := FDest.Text;
  FDest.Text := FSource.Text;
  FSource.Text := S;
end;

procedure TMergeFilesTab.DigitsOnly(Sender: TObject; var Key: Char);
begin
  if (Key >= ' ') and not CharInSet(Key, ['0'..'9']) then
    Key := #0;
end;

function TMergeFilesTab.GetDest: string;
begin
  Result := Trim(FDest.Text);
end;

procedure TMergeFilesTab.SetDest(const AValue: string);
begin
  FDest.Text := AValue;
end;

function TMergeFilesTab.GetSource: string;
begin
  if FSelf.Checked then
    Result := DestPath
  else
    Result := Trim(FSource.Text);
end;

procedure TMergeFilesTab.SetSource(const AValue: string);
begin
  FSelf.Checked := AValue = '';
  if AValue <> '' then
    FSource.Text := AValue;
  Changed(nil);
end;

function TMergeFilesTab.GetMode: Integer;
begin
  if FMode[2].Checked then Result := 2
  else Result := Ord(FMode[1].Checked);
end;

procedure TMergeFilesTab.SetMode(AValue: Integer);
begin
  FMode[EnsureRange(AValue, 0, 2)].Checked := True;
  Changed(nil);
end;

function TMergeFilesTab.GetAfterLine: Int64;
begin
  Result := FLine.Value;
end;

procedure TMergeFilesTab.SetAfterLine(const AValue: Int64);
begin
  FLine.Value := Max(1, AValue);
end;

function TMergeFilesTab.GetOutput: string;
begin
  Result := Trim(FOutput.Text);
end;

{ Primeiras e ultimas linhas de um trecho, ja' decodificadas. }
procedure AppendSample(B: TStringBuilder; const L: TTextLayout; AFrom, ATo: Int64; AHead, ATail: Integer);
const
  WINDOW = 32 * 1024;
  MAX_COL = 400;
var
  F: TFileStream;

  function ReadText(const AOfs: Int64; ALen: Integer): TArray<string>;
  var
    Raw: AnsiString;
    S: string;
  begin
    SetLength(Raw, ALen);
    F.Position := AOfs;
    SetLength(Raw, F.Read(Pointer(Raw)^, ALen));
    S := AdjustLineBreaks(FileBytesToUnicodeText(Raw, L.Enc), tlbsLF);
    if EndsStr(#10, S) then SetLength(S, Length(S) - 1);
    Result := S.Split([#10]);
  end;

  procedure Put(const S: string);
  begin
    B.AppendLine('    ' + ReplaceStr(Copy(S, 1, MAX_COL), #0, ' '));
  end;

var
  A: TArray<string>;
  I, N: Integer;
  Start: Int64;
begin
  if AFrom = 0 then AFrom := Min(Int64(Length(L.Bom)), ATo);
  if ATo <= AFrom then Exit;
  F := TFileStream.Create(L.Path, fmOpenRead or fmShareDenyNone);
  try
    if ATo - AFrom <= WINDOW then
    begin
      A := ReadText(AFrom, Integer(ATo - AFrom));
      for I := 0 to High(A) do
        if (I < AHead) or (I > High(A) - ATail) then
          Put(A[I])
        else if I = AHead then
          B.AppendLine('    ...');
      Exit;
    end;
    A := ReadText(AFrom, WINDOW);
    for I := 0 to Min(AHead, Length(A)) - 1 do Put(A[I]);
    B.AppendLine('    ...');
    Start := ATo - WINDOW;
    Dec(Start, Start mod Max(1, L.UnitBytes));
    A := ReadText(Start, Integer(ATo - Start));
    { A primeira pode estar cortada no meio. }
    N := Min(ATail, Length(A) - 1);
    for I := Length(A) - Max(1, N) to High(A) do
      if ATail > 0 then Put(A[I]);
  finally
    F.Free;
  end;
end;

function TMergeFilesTab.PreviewWork: TToolPreviewWork;
var
  D, S, Whole, Err: string;
  F, T, After: Int64;
  Mode: Integer;
  Skip, Fix: Boolean;
begin
  D := DestPath;
  S := SourcePath;
  Whole := JoinWhole;
  Err := LineRange(F, T);
  Mode := InsertMode;
  After := AfterLine;
  Skip := SkipFirst;
  Fix := FixBreaks;
  Result := function(const AProgress: TPartProgress; const ACancel: TPartCancel): string
    var
      B: TStringBuilder;
      LD, LS: TTextLayout;
      At, A, Z: Int64;
      P: TMergePieces;
      I: Integer;
      Name: string;
    begin
      B := TStringBuilder.Create;
      try
        if Whole <> '' then
        begin
          B.AppendLine(IfThen(D <> '', D, JoinedPath(Whole)));
          B.AppendLine;
          for Name in ExistingParts(Whole, '') do
          begin
            B.AppendLine('+ ' + ExtractFileName(Name) + '   ' + FormatByteSize(UnUtils.GetFileSize(Name)));
            LS := TextLayoutOf(Name);
            AppendSample(B, LS, 0, LS.Size, 2, 2);
            B.AppendLine;
            if ACancel() then Abort;
          end;
          Exit(B.ToString);
        end;
        if Err <> '' then Exit(Err);
        if not FileExists(D) then Exit(TrText('Destination file not found.'));
        if not FileExists(S) then Exit(TrText('Source file not found.'));
        LD := TextLayoutOf(D);
        LS := TextLayoutOf(S);
        case Mode of
          1:
            begin
              At := LineStart(LD, After + 1, ACancel);
              if At < 0 then At := LD.Size;
            end;
          2: At := LD.Size;
        else
          At := 0;
        end;
        A := 0;
        Z := LS.Size;
        if F > 0 then
        begin
          A := LineStart(LS, F, ACancel);
          if (A < 0) or (A >= LS.Size) then
            Exit(Format(TrText('MergeFiles.Error.FromLineMissing'), [F]));
          Z := LineStart(LS, T + 1, ACancel);
          if Z < 0 then Z := LS.Size;
        end;
        P := PlanMerge(D, S, At, A, Z, Skip, Fix);
        for I := 0 to High(P) do
          case P[I].Kind of
            mpDest:
              if P[I].Ofs + P[I].Len > Length(LD.Bom) then
              begin
                B.AppendLine('  ' + ExtractFileName(D) + '   ' + FormatByteSize(P[I].Len));
                AppendSample(B, LD, P[I].Ofs, P[I].Ofs + P[I].Len, IfThen(I = 0, 2, 4), IfThen(I = 0, 4, 2));
                B.AppendLine;
              end;
            mpSource:
              begin
                B.AppendLine('+ ' + ExtractFileName(S) + '   ' + FormatByteSize(P[I].Len));
                AppendSample(B, LS, P[I].Ofs, P[I].Ofs + P[I].Len, 4, 4);
                B.AppendLine;
              end;
          end;
        Result := B.ToString;
      finally
        B.Free;
      end;
    end;
end;

end.
