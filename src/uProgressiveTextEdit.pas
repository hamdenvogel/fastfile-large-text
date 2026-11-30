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

implementation

uses
  uTextEncoding;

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

end.
