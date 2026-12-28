unit uProgressiveTextEdit;

interface

uses
  Windows, SysUtils, Classes, uFastLineEdit, uProgressiveLineIndex;

type
  TProgressiveTextEdit = record
    Line0: Int64;
    Text: string;
  end;
  TProgressiveTextEdits = TArray<TProgressiveTextEdit>;

{ Prepares edits against a completed index. AEncoding must be the actual source
  encoding. The index must be closed before passing the result to FastEditByteRanges. }
function PrepareProgressiveTextEdits(const AIndex: TProgressiveLineIndex;
  const AEncoding: string; const AEdits: TProgressiveTextEdits;
  out AIdentity: TByHandleFileInformation): TFastByteRanges;

{ Content + line terminator (BOM kept on line 0). Empty Payload deletes the line. }
function PrepareProgressiveDeleteRanges(const AIndex: TProgressiveLineIndex;
  const AEncoding: string; const ALine0List: TArray<Int64>;
  out AIdentity: TByHandleFileInformation): TFastByteRanges;

{ Linhas que o editor grava para S (CR, LF ou CRLF separam; quebra no fim nao conta).
  Mesma regra de TEditFileThread, para gravar e desfazer com a mesma contagem. }
function EditTextLineCount(const S: string): Integer;
function EditTextWithEol(const S, AEol: string): string;

implementation

uses
  uTextEncoding;

function EditTextLineCount(const S: string): Integer;
var
  L: TStringList;
begin
  if (Pos(#10, S) = 0) and (Pos(#13, S) = 0) then Exit(1);
  L := TStringList.Create;
  try
    L.Text := S;
    Result := L.Count;
    if Result < 1 then Result := 1;
  finally
    L.Free;
  end;
end;

function EditTextWithEol(const S, AEol: string): string;
var
  L: TStringList;
  I: Integer;
begin
  if (Pos(#10, S) = 0) and (Pos(#13, S) = 0) then Exit(S);
  Result := '';
  L := TStringList.Create;
  try
    L.Text := S;
    for I := 0 to L.Count - 1 do
    begin
      if I > 0 then Result := Result + AEol;
      Result := Result + L[I];
    end;
  finally
    L.Free;
  end;
end;

function SameSource(const A, B: TByHandleFileInformation): Boolean;
begin
  Result := (A.dwVolumeSerialNumber = B.dwVolumeSerialNumber) and
    (A.nFileIndexHigh = B.nFileIndexHigh) and
    (A.nFileIndexLow = B.nFileIndexLow) and
    (A.nFileSizeHigh = B.nFileSizeHigh) and
    (A.nFileSizeLow = B.nFileSizeLow) and
    (A.ftLastWriteTime.dwHighDateTime = B.ftLastWriteTime.dwHighDateTime) and
    (A.ftLastWriteTime.dwLowDateTime = B.ftLastWriteTime.dwLowDateTime);
end;

function PrepareProgressiveTextEdits(const AIndex: TProgressiveLineIndex;
  const AEncoding: string; const AEdits: TProgressiveTextEdits;
  out AIdentity: TByHandleFileInformation): TFastByteRanges;
var
  I: Integer;
  CodePage: UINT;
  CurrentIdentity: TByHandleFileInformation;
begin
  FillChar(AIdentity, SizeOf(AIdentity), 0);
  if not Assigned(AIndex) then
    raise EArgumentNilException.Create('A progressive index is required');
  if Length(AEdits) = 0 then
    raise EArgumentException.Create('At least one edit is required');
  if (Trim(AEncoding) = '') or
     ((not IsUnicodeFileEncoding(AEncoding)) and
      (not TryGetCodePageFromEncoding(AEncoding, CodePage))) then
    raise EArgumentException.Create('A recognized source encoding is required');
  if not IsUnicodeFileEncoding(AEncoding) then
    if (CodePage <> CP_ACP) and not IsValidCodePage(CodePage) then
      raise EArgumentException.Create('The source code page is not available');
  SetLength(Result, Length(AEdits));
  for I := 0 to High(AEdits) do
  begin
    if AEdits[I].Line0 < 0 then
      raise EArgumentException.Create('Edited line numbers must be ordered and unique');
    if I > 0 then
      if AEdits[I].Line0 <= AEdits[I - 1].Line0 then
        raise EArgumentException.Create('Edited line numbers must be ordered and unique');
    if not AIndex.TryGetEditableLineBounds(AEdits[I].Line0, AEncoding,
      Result[I].Start0, Result[I].End0, CurrentIdentity) then
      raise EArgumentOutOfRangeException.Create('Edited line does not exist');
    if I = 0 then
      AIdentity := CurrentIdentity
    else if not SameSource(AIdentity, CurrentIdentity) then
      raise EReadError.Create('The source file changed while preparing edits');
    Result[I].Payload := UnicodeTextToFileBytes(AEdits[I].Text, AEncoding);
    if FileBytesToUnicodeText(Result[I].Payload, AEncoding) <> AEdits[I].Text then
      raise EConvertError.Create('The edited text cannot be represented in the source encoding');
  end;
end;

function PrepareProgressiveDeleteRanges(const AIndex: TProgressiveLineIndex;
  const AEncoding: string; const ALine0List: TArray<Int64>;
  out AIdentity: TByHandleFileInformation): TFastByteRanges;
var
  I: Integer;
  StartEdit, EndEdit, StartRaw, EndRaw: Int64;
  CurrentIdentity: TByHandleFileInformation;
begin
  FillChar(AIdentity, SizeOf(AIdentity), 0);
  if not Assigned(AIndex) then
    raise EArgumentNilException.Create('A progressive index is required');
  if Length(ALine0List) = 0 then
    raise EArgumentException.Create('At least one line is required');
  if Trim(AEncoding) = '' then
    raise EArgumentException.Create('A recognized source encoding is required');
  SetLength(Result, Length(ALine0List));
  for I := 0 to High(ALine0List) do
  begin
    if ALine0List[I] < 0 then
      raise EArgumentException.Create('Deleted line numbers must be ordered and unique');
    if I > 0 then
      if ALine0List[I] <= ALine0List[I - 1] then
        raise EArgumentException.Create('Deleted line numbers must be ordered and unique');
    { Raw bounds include terminator; editable start skips BOM on line 0. }
    if not AIndex.TryGetLineBounds(ALine0List[I], StartRaw, EndRaw) then
      raise EArgumentOutOfRangeException.Create('Deleted line does not exist');
    if not AIndex.TryGetEditableLineBounds(ALine0List[I], AEncoding,
      StartEdit, EndEdit, CurrentIdentity) then
      raise EArgumentOutOfRangeException.Create('Deleted line does not exist');
    if I = 0 then
      AIdentity := CurrentIdentity
    else if not SameSource(AIdentity, CurrentIdentity) then
      raise EReadError.Create('The source file changed while preparing deletes');
    Result[I].Start0 := StartEdit;
    Result[I].End0 := EndRaw;
    if Result[I].End0 < Result[I].Start0 then
      raise EArgumentOutOfRangeException.Create('Invalid delete byte range');
    Result[I].Payload := '';
  end;
end;

end.
