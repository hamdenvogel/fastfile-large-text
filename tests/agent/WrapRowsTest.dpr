program WrapRowsTest;

{ Word wrap of the main list: how a file line is split into visual rows. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, Vcl.Graphics,
  uWrapRows in '..\..\src\uWrapRows.pas';

var
  Checks, Fails: Integer;
  Bmp: TBitmap;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if not AOk then
  begin
    Inc(Fails);
    Writeln('FAIL ', AName);
  end;
end;

{ Rows are in order, without holes, and none is wider than the column. }
procedure CheckShape(const AName, S: string; const Segs: TWrapSegs; W: Integer;
  ACut: Boolean);
var
  I, Next: Integer;
  T: string;
begin
  Next := 1;
  for I := 0 to High(Segs) do
  begin
    Check(AName + ' contiguous', Segs[I].Start = Next);
    Next := Segs[I].Start + Segs[I].Len;
    T := TrimRight(WrapDisplayText(Copy(S, Segs[I].Start, Segs[I].Len)));
    Check(AName + ' fits', (Bmp.Canvas.TextWidth(T) <= W) or (Length(T) = 1));
  end;
  if not ACut then
    Check(AName + ' whole line', Next = Length(S) + 1);
end;

function Wrap(const S: string; W, MaxRows: Integer; out ACut: Boolean): TWrapSegs;
begin
  Result := WrapLineSegments(Bmp.Canvas, S, W, MaxRows, nil, ACut);
end;

var
  Cut: Boolean;
  Segs: TWrapSegs;
  S, T: string;
  I, W, Full: Integer;
  Tick: Cardinal;
begin
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Name := 'Tahoma';
    Bmp.Canvas.Font.Size := 9;

    Segs := Wrap('', 300, 10, Cut);
    Check('empty line has one row', (Length(Segs) = 1) and (Segs[0].Len = 0) and not Cut);
    Segs := Wrap('short', 300, 10, Cut);
    Check('short line has one row', (Length(Segs) = 1) and (Segs[0].Len = 5) and not Cut);

    S := 'one two three four five six seven eight nine ten';
    Full := Bmp.Canvas.TextWidth(S);
    Segs := Wrap(S, Full, 10, Cut);
    Check('exact width has one row', Length(Segs) = 1);
    Segs := Wrap(S, Full - 1, 10, Cut);
    Check('one pixel less has two rows', Length(Segs) = 2);
    Check('breaks before the last word', Copy(S, Segs[1].Start, Segs[1].Len) = 'ten');
    for W := 20 to 330 do
    begin
      Segs := Wrap(S, W, 100, Cut);
      CheckShape('words ' + IntToStr(W), S, Segs, W, Cut);
      Check('not cut', not Cut);
    end;

    S := '    indented' + StringOfChar('x', 200);
    Segs := Wrap(S, 150, 100, Cut);
    Check('indent alone is not a row', Trim(Copy(S, Segs[0].Start, Segs[0].Len)) <> '');
    CheckShape('indent', S, Segs, 150, Cut);

    S := 'a' + StringOfChar(' ', 300) + 'b';
    Segs := Wrap(S, 100, 100, Cut);
    Check('blanks at the break do not add rows', Length(Segs) = 2);
    CheckShape('blanks', S, Segs, 100, Cut);

    S := StringOfChar('w', 500);
    Segs := Wrap(S, 200, 3, Cut);
    Check('row limit', (Length(Segs) = 3) and Cut);
    CheckShape('row limit', S, Segs, 200, Cut);

    S := '';
    for I := 1 to 60 do
      S := S + #$D83D#$DE00;
    for W := 30 to 90 do
    begin
      Segs := Wrap(S, W, 200, Cut);
      for I := 0 to High(Segs) do
        Check('surrogate pair kept', Odd(Segs[I].Start) and not Odd(Segs[I].Len));
    end;

    S := 'tab'#9'and'#13'control'#0'chars';
    Check('display keeps the length', Length(WrapDisplayText(S)) = Length(S));
    Check('display hides controls', WrapDisplayText(S) = 'tab and control chars');

    { Marks: wider glyphs, every blank on some row. }
    S := 'one'#9'two  three four'#13#10;
    Segs := WrapLineSegments(Bmp.Canvas, S, 60, 50,
      function(const C: Char): string
      begin
        if C = #9 then Result := #187' '
        else if C = ' ' then Result := #183
        else if C < ' ' then Result := #182
        else Result := C;
      end, Cut);
    I := Segs[High(Segs)].Start + Segs[High(Segs)].Len - 1;
    Check('marks reach the line end', (I = Length(S)) and not Cut);
    Check('marks wrap', Length(Segs) > 1);

    { A 20 million character line must not be measured whole. }
    T := StringOfChar('m', 20000000);
    Tick := GetTickCount;
    for I := 1 to 20 do
      Segs := Wrap(T, 1200, 40, Cut);
    Check('huge line is fast', GetTickCount - Tick < 2000);
    Check('huge line is cut', Cut and (Length(Segs) = 40));
  finally
    Bmp.Free;
  end;
  Writeln(Checks, ' checks, ', Fails, ' failures');
  if Fails > 0 then Halt(1);
end.
