unit uWrapRows;

{ Pixel word wrap for the main file list. A file line is split into visual
  rows, so the list can give each line exactly the rows its text needs.
  Every character of the line belongs to one row: indexes keep matching the
  file text (find highlight, whitespace marks, block copy). }

interface

uses
  Winapi.Windows, System.SysUtils, Vcl.Graphics;

type
  TWrapGlyphFunc = reference to function(const C: Char): string;

  TWrapSeg = record
    Start: Integer; { 1-based index in the line }
    Len: Integer;
  end;
  TWrapSegs = TArray<TWrapSeg>;

{ Same length as S; control characters become blanks. }
function WrapDisplayText(const S: string): string;

{ Splits AText in rows of at most AWidth pixels, at most AMaxRows rows. An
  empty line has one empty row. AGlyph: how each character is drawn when the
  whitespace marks are on (nil = plain text). ATruncated: text was left out
  because of AMaxRows. }
function WrapLineSegments(ACanvas: TCanvas; const AText: string;
  AWidth, AMaxRows: Integer; const AGlyph: TWrapGlyphFunc;
  out ATruncated: Boolean): TWrapSegs;

implementation

function WrapDisplayText(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(S) do
    if S[I] < ' ' then
      Result[I] := ' ';
end;

{ ACum[i] = pixels used by the first i characters. }
procedure MeasureText(ACanvas: TCanvas; const S: string; var ACum: TArray<Integer>);
const
  CChunk = 4096;
var
  Pos0, N, I, Base: Integer;
  Dx: TArray<Integer>;
  Sz: TSize;
begin
  SetLength(ACum, Length(S) + 1);
  ACum[0] := 0;
  SetLength(Dx, CChunk);
  Pos0 := 0;
  while Pos0 < Length(S) do
  begin
    N := Length(S) - Pos0;
    if N > CChunk then N := CChunk;
    Base := ACum[Pos0];
    if not GetTextExtentExPoint(ACanvas.Handle, PChar(S) + Pos0, N, 0, nil,
      @Dx[0], Sz) then
      for I := 0 to N - 1 do
        Dx[I] := (I + 1) * 8;
    for I := 0 to N - 1 do
      ACum[Pos0 + I + 1] := Base + Dx[I];
    Inc(Pos0, N);
  end;
end;

function IsBlankChar(const C: Char): Boolean; inline;
begin
  Result := (C = ' ') or (C = #9);
end;

function WrapLineSegments(ACanvas: TCanvas; const AText: string;
  AWidth, AMaxRows: Integer; const AGlyph: TWrapGlyphFunc;
  out ATruncated: Boolean): TWrapSegs;
var
  Txt, D: string;
  Cum, GCum: TArray<Integer>;
  SB: TStringBuilder;
  L, Cap, P, E, B, I, Rows, GLen: Integer;
  AllBlank: Boolean;
begin
  ATruncated := False;
  if AMaxRows < 1 then AMaxRows := 1;
  if AWidth < 8 then AWidth := 8;
  SetLength(Result, 1);
  Result[0].Start := 1;
  Result[0].Len := 0;
  if AText = '' then Exit;

  { A huge line only needs the part that can fit in AMaxRows rows. }
  L := Length(AText);
  if Int64(AMaxRows) * (AWidth div 2 + 2) < L then
  begin
    Cap := AMaxRows * (AWidth div 2 + 2);
    Txt := Copy(AText, 1, Cap);
    L := Cap;
  end
  else
    Txt := AText;

  if Assigned(AGlyph) then
  begin
    SetLength(Cum, L + 1);
    SB := TStringBuilder.Create;
    try
      Cum[0] := 0;
      for I := 1 to L do
      begin
        SB.Append(AGlyph(Txt[I]));
        Cum[I] := SB.Length;
      end;
      D := SB.ToString;
    finally
      SB.Free;
    end;
    MeasureText(ACanvas, D, GCum);
    for I := 1 to L do
    begin
      GLen := Cum[I];
      Cum[I] := GCum[GLen];
    end;
  end
  else
    MeasureText(ACanvas, WrapDisplayText(Txt), Cum);

  Rows := 0;
  P := 0;
  while (P < L) and (Rows < AMaxRows) do
  begin
    E := P;
    while (E < L) and (Cum[E + 1] - Cum[P] <= AWidth) do
      Inc(E);
    if E = P then
      E := P + 1;
    if E < L then
    begin
      if IsBlankChar(Txt[E + 1]) then
      begin
        { Blanks at the break stay at the end of the row (not drawn beyond it).
          With the marks on every blank must be seen: it goes to the next row. }
        if not Assigned(AGlyph) then
          while (E < L) and IsBlankChar(Txt[E + 1]) do
            Inc(E);
      end
      else
      begin
        B := E;
        while (B > P) and (not IsBlankChar(Txt[B])) do
          Dec(B);
        if B > P then
        begin
          { An indent alone is not a place to break. }
          AllBlank := True;
          for I := P + 1 to B do
            if not IsBlankChar(Txt[I]) then
            begin
              AllBlank := False;
              Break;
            end;
          if not AllBlank then
            E := B;
        end;
        { Never split a surrogate pair. }
        if (E < L) and (E > P + 1) and (Txt[E + 1] >= #$DC00) and
           (Txt[E + 1] <= #$DFFF) and (Txt[E] >= #$D800) and (Txt[E] <= #$DBFF) then
          Dec(E);
      end;
    end;
    if Rows >= Length(Result) then
      SetLength(Result, Rows * 2);
    Result[Rows].Start := P + 1;
    Result[Rows].Len := E - P;
    Inc(Rows);
    P := E;
  end;
  SetLength(Result, Rows);
  ATruncated := P < Length(AText);
end;

end.
