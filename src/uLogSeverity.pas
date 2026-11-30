unit uLogSeverity;

interface

type
  TLogSeverity = (lsNone, lsWarning, lsError);

function DetectLogSeverity(const S: string): TLogSeverity;

implementation

const
  MAX_SEVERITY_SCAN_CHARS = 4096;

function IsWordChar(C: Char): Boolean;
begin
  Result := ((C >= 'A') and (C <= 'Z')) or
    ((C >= 'a') and (C <= 'z')) or ((C >= '0') and (C <= '9')) or
    (C = '_') or (Ord(C) > 127);
end;

function TokenEquals(const S: string; AStart, ALen: Integer;
  const AToken: string): Boolean;
var
  I: Integer;
  C: Char;
begin
  Result := False;
  if ALen <> Length(AToken) then Exit;
  for I := 1 to ALen do
  begin
    C := S[AStart + I - 1];
    if (C >= 'a') and (C <= 'z') then
      C := Chr(Ord(C) - Ord('a') + Ord('A'));
    if C <> AToken[I] then Exit;
  end;
  Result := True;
end;

function DetectLogSeverity(const S: string): TLogSeverity;
var
  I, Start, Limit, TokenLen: Integer;
begin
  Result := lsNone;
  Limit := Length(S);
  if Limit > MAX_SEVERITY_SCAN_CHARS then
    Limit := MAX_SEVERITY_SCAN_CHARS;
  I := 1;
  while I <= Limit do
  begin
    if not IsWordChar(S[I]) then
    begin
      Inc(I);
      Continue;
    end;
    Start := I;
    while (I <= Limit) and IsWordChar(S[I]) do
      Inc(I);
    if (I > Limit) and (Limit < Length(S)) and IsWordChar(S[Limit + 1]) then
      Break;
    TokenLen := I - Start;
    if TokenEquals(S, Start, TokenLen, 'ERROR') or
       TokenEquals(S, Start, TokenLen, 'FATAL') then
      Exit(lsError);
    if TokenEquals(S, Start, TokenLen, 'WARN') or
       TokenEquals(S, Start, TokenLen, 'WARNING') then
      Result := lsWarning;
  end;
end;

end.
