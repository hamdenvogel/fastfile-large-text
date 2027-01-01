unit uTailMacro;

{ TTailMacroOnNewLinesThread — Tail macro via LINE (poucas linhas) ou RUNFILE (mmap, GB+). }

interface

uses
  Classes, Windows, SysUtils;

const
  TAIL_MACRO_PIPE_MAX_LINES = 32;

type
  TTailMacroOnNewLinesThread = class(TThread)
  private
    FOwner: TObject;
    FScriptB64: string;
    FSendScript: Boolean;
    FUseRunFile: Boolean;
    FFromLine1, FToLine1, FFileTotalLines: Int64;
    FSourceFileName: string;
    FIndexedSize: Int64;
    FDisplayEncoding: string;
    FSilentOutFile: string;
    FErrorText: string;
    procedure SyncBegin;
    procedure SyncEnd;
    procedure SyncEndEarly;
    function EncodeUtf8Base64(const S: string): string;
    function ExecuteRunFilePath: Boolean;
    function ExecuteLinePipePath: Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create(AOwner: TObject; const AScriptB64: string; ASendScript: Boolean;
      AUseRunFile: Boolean; AFromLine1, AToLine1, AFileTotalLines: Int64;
      const ASourceFileName: string; const AIndexedSize: Int64;
      const ADisplayEncoding, ASilentOutFile: string);
  end;

implementation

uses uAppErrors,
  MainUnit, uI18n, uSmoothLoading, uTextEncoding, uLineLocator;

function TailMacroOwnerForm(AOwner: TObject): TfrmMain;
begin
  Result := TfrmMain(AOwner);
end;

const
  MAX_LINE_LEN_DISPLAY = 2 * 1024 * 1024;

constructor TTailMacroOnNewLinesThread.Create(AOwner: TObject;
  const AScriptB64: string; ASendScript: Boolean; AUseRunFile: Boolean;
  AFromLine1, AToLine1, AFileTotalLines: Int64; const ASourceFileName: string;
  const AIndexedSize: Int64; const ADisplayEncoding, ASilentOutFile: string);
begin
  inherited Create(False);
  FreeOnTerminate := True;
  FOwner := AOwner;
  FScriptB64 := AScriptB64;
  FSendScript := ASendScript;
  FUseRunFile := AUseRunFile;
  FFromLine1 := AFromLine1;
  FToLine1 := AToLine1;
  FFileTotalLines := AFileTotalLines;
  FSourceFileName := ASourceFileName;
  FIndexedSize := AIndexedSize;
  FDisplayEncoding := ADisplayEncoding;
  FSilentOutFile := ASilentOutFile;
  FErrorText := '';
end;

procedure TTailMacroOnNewLinesThread.SyncBegin;
begin
  if Assigned(FOwner) then
    TailMacroOwnerForm(FOwner).BeginTailMacroBatch(Self);
end;

procedure TTailMacroOnNewLinesThread.SyncEnd;
begin
  if Assigned(FOwner) then
    TailMacroOwnerForm(FOwner).EndTailMacroSendPhase(FErrorText);
end;

procedure TTailMacroOnNewLinesThread.SyncEndEarly;
begin
  if Assigned(FOwner) and (FErrorText <> '') then
    TailMacroOwnerForm(FOwner).UpdateTailMacroStatus(FErrorText);
end;

function TTailMacroOnNewLinesThread.EncodeUtf8Base64(const S: string): string;
const
  B64Chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
var
  SrcBytes: AnsiString;
  N, I2: Integer;
  B1, B2, B3: Byte;
begin
  SrcBytes := UTF8Encode(S);
  N := Length(SrcBytes);
  Result := '';
  I2 := 1;
  while I2 <= N do
  begin
    B1 := Ord(SrcBytes[I2]); Inc(I2);
    if I2 <= N then begin B2 := Ord(SrcBytes[I2]); Inc(I2); end else B2 := 0;
    if I2 <= N then begin B3 := Ord(SrcBytes[I2]); Inc(I2); end else B3 := 0;
    Result := Result +
      B64Chars[((B1 shr 2) and $3F) + 1] +
      B64Chars[(((B1 and $03) shl 4) or ((B2 shr 4) and $0F)) + 1] +
      B64Chars[(((B2 and $0F) shl 2) or ((B3 shr 6) and $03)) + 1] +
      B64Chars[(B3 and $3F) + 1];
  end;
  case N mod 3 of
    1: begin Result[Length(Result) - 1] := '='; Result[Length(Result)] := '='; end;
    2: Result[Length(Result)] := '=';
  end;
end;

function TTailMacroOnNewLinesThread.ExecuteRunFilePath: Boolean;
var
  PayloadText, IndexPath: string;
  Sparse: Boolean;
begin
  Result := False;
  { Acima de 2 GB so' ha' o indice esparso: o motor tem de saber qual dos dois recebe. }
  if not ValidLineIndexFor(FSourceFileName, FIndexedSize, FFromLine1, IndexPath, Sparse) then
  begin
    FErrorText := TrText('Tail macro: line index not found - read the file (F5) first.');
    Exit;
  end;
  PayloadText :=
    'SOURCE=' + FSourceFileName + #10 +
    LineIndexPayload(IndexPath, Sparse) + #10 +
    'ENC=' + FDisplayEncoding + #10 +
    'FROM_LINE=' + IntToStr(FFromLine1) + #10 +
    'TO_LINE=' + IntToStr(FToLine1) + #10 +
    'TOTAL=' + IntToStr(FFileTotalLines) + #10 +
    'MAX_LINE_LEN=' + IntToStr(MAX_LINE_LEN_DISPLAY);
  if FSilentOutFile <> '' then
    PayloadText := PayloadText + #10 +
      'OUTFILE=' + FSilentOutFile + #10 +
      'SILENT_OUT=1';
  Result := TailMacroOwnerForm(FOwner).ScriptEngineWriteLine(
    'RUNFILE:' + EncodeUtf8Base64(PayloadText));
end;

function TTailMacroOnNewLinesThread.ExecuteLinePipePath: Boolean;
var
  LineNum, Total: Int64;
  Raw: AnsiString;
  HadCR: Boolean;
  BatchStream: TMemoryStream;
  BatchLineCount: Integer;
  Loc: TLineLocator;
begin
  Result := True;
  BatchStream := nil;
  Loc := TLineLocator.Create(FSourceFileName, FIndexedSize);
  try
    Loc.IndexOnly := True;
    BatchStream := TMemoryStream.Create;
    BatchLineCount := 0;
    Total := FToLine1 - FFromLine1 + 1;
    if Total <= 0 then
    begin
      TailMacroOwnerForm(FOwner).ScriptEngineWriteLine('DONE');
      Exit;
    end;
    LineNum := FFromLine1;
    while (LineNum <= FToLine1) and (not Terminated) do
    begin
      if TfrmSmoothLoading.CancelRequested then
      begin
        FErrorText := TrText('Tail macro cancelled.');
        Result := False;
        Break;
      end;
      if not Loc.ReadLine(LineNum, MAX_LINE_LEN_DISPLAY, Raw, HadCR) then
      begin
        FErrorText := TrText('Tail macro: line index not found - read the file (F5) first.');
        Result := False;
        Break;
      end;
      if not TailMacroOwnerForm(FOwner).ScriptEngineQueueStdInLine(
        'LINE:' + IntToStr(LineNum) + ':' +
          DisplayTextFromFileBytes(Raw, FDisplayEncoding), BatchStream, BatchLineCount) then
      begin
        FErrorText := TrText('Broken pipe while sending lines.');
        Result := False;
        Break;
      end;
      Inc(LineNum);
    end;
    if Result then
      if not TailMacroOwnerForm(FOwner).ScriptEngineFlushStdInBatch(
        BatchStream, BatchLineCount) then
      begin
        FErrorText := TrText('Broken pipe while sending lines.');
        Result := False;
      end;
    if Result then
      if not TailMacroOwnerForm(FOwner).ScriptEngineWriteLine('DONE') then
      begin
        FErrorText := TrText('Broken pipe while sending lines.');
        Result := False;
      end;
  finally
    if Assigned(BatchStream) then FreeAndNil(BatchStream);
    Loc.Free;
  end;
end;

procedure TTailMacroOnNewLinesThread.Execute;
begin
  inherited;
  if (not Assigned(FOwner)) or
     (not TailMacroOwnerForm(FOwner).CanStartTailMacroBatch(Self)) then
  begin
    FErrorText := TrText('Another script or tail macro is already running.');
    Synchronize(SyncEndEarly);
    Exit;
  end;
  Synchronize(SyncBegin);
  try
    if not Assigned(FOwner) then Exit;
    if not TailMacroOwnerForm(FOwner).IsScriptEngineProcessRunning then
      TailMacroOwnerForm(FOwner).StartScriptEngineProcess;
    if (not Assigned(FOwner)) or
       (not TailMacroOwnerForm(FOwner).IsScriptEngineProcessRunning) then
    begin
      FErrorText := TrText('Script engine is not running.');
      Exit;
    end;
    if FSendScript then
      if not TailMacroOwnerForm(FOwner).ScriptEngineWriteLine('SCRIPT:' + FScriptB64) then
      begin
        FErrorText := TrText('Could not send script to engine.');
        Exit;
      end;
    if FUseRunFile then
    begin
      if (not ExecuteRunFilePath) and (FErrorText = '') then
        FErrorText := TrText('Could not start fast tail processing in script engine.');
    end
    else
    begin
      if not ExecuteLinePipePath then
        if FErrorText = '' then
          FErrorText := TrText('Broken pipe while sending lines.');
    end;
  except
    on E: Exception do
      FErrorText := UserErrorText(E, 'TailMacro');
  end;
  Synchronize(SyncEnd);
end;

end.
