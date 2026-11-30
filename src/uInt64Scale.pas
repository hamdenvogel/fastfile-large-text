unit uInt64Scale;

interface

{ Exact floor(AValue * AMultiplier / ADivisor), without overflowing the
  intermediate product. AValue must be between zero and ADivisor. }
function ScaleInt64Ratio(const AValue, AMultiplier, ADivisor: Int64): Int64;

implementation

uses
  SysUtils;

function ScaleInt64Ratio(const AValue, AMultiplier, ADivisor: Int64): Int64;
var
  I: Integer;
  Remainder: Int64;
begin
  if (ADivisor <= 0) or (AValue < 0) or (AValue > ADivisor) or
     (AMultiplier < 0) then
    raise EArgumentOutOfRangeException.Create('Invalid scaling ratio');
  if (AValue = 0) or (AMultiplier = 0) then Exit(0);
  if AValue <= High(Int64) div AMultiplier then
    Exit((AValue * AMultiplier) div ADivisor);

  Result := 0;
  Remainder := 0;
  { Accumulate the product one multiplier bit at a time, keeping only the
    quotient and remainder so neither the product nor doubled remainder overflows. }
  for I := 62 downto 0 do
  begin
    Result := Result * 2;
    if Remainder >= ADivisor - Remainder then
    begin
      Remainder := Remainder - (ADivisor - Remainder);
      Inc(Result);
    end
    else
      Remainder := Remainder + Remainder;
    if (AMultiplier and (Int64(1) shl I)) <> 0 then
    begin
      if Remainder >= ADivisor - AValue then
      begin
        Remainder := Remainder - (ADivisor - AValue);
        Inc(Result);
      end
      else
        Remainder := Remainder + AValue;
    end;
  end;
end;

end.
