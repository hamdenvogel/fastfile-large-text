unit uLogJsonPreview;

interface

const
  LOG_JSON_MAX_LINE_BYTES = 64 * 1024;
  LOG_JSON_MAX_DEPTH = 64;

function FormatLogJson(const S: string; out AFormatted, AError: string): Boolean;

implementation

uses
  SysUtils, System.JSON, uSourceValidators, uI18n;

function FormatLogJson(const S: string; out AFormatted, AError: string): Boolean;
var
  I, Depth: Integer;
  InString, Escaped: Boolean;
  Value: TJSONValue;
begin
  Result := False;
  AFormatted := '';
  AError := '';
  if Length(S) > LOG_JSON_MAX_LINE_BYTES then
  begin
    AError := TrText('Open.MaxGbLimit.TooLarge');
    Exit;
  end;
  Depth := 0;
  InString := False;
  Escaped := False;
  for I := 1 to Length(S) do
  begin
    if InString then
    begin
      if Escaped then
        Escaped := False
      else if S[I] = '\' then
        Escaped := True
      else if S[I] = '"' then
        InString := False;
    end
    else if S[I] = '"' then
      InString := True
    else if (S[I] = '{') or (S[I] = '[') then
    begin
      Inc(Depth);
      if Depth > LOG_JSON_MAX_DEPTH then
      begin
        AError := TrText('SrcVal.Json.TooDeep');
        Exit;
      end;
    end
    else if (S[I] = '}') or (S[I] = ']') then
      Dec(Depth);
  end;
  if not CheckJson(S, AError) then Exit;
  Value := TJSONObject.ParseJSONValue(Trim(S));
  if Value = nil then
  begin
    AError := TrText('FileFormat.Error.Failed');
    Exit;
  end;
  try
    AFormatted := Value.Format(2);
    Result := True;
  finally
    Value.Free;
  end;
end;

end.
