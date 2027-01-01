unit uHintCard;

{ The explanation card of the recent list (uMruIconTip) for the hints of every other control.
  Application.OnShowHint calls ShowHintAsCard: the text comes from the hint and the caption the
  control already has, so a form only needs the usual Hint. A hint that says nothing beyond what
  is already on the control opens nothing. }

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, uMruIconTip;

type
  THintCard = class(TMruIconTip)
  public
    function CalcHintRect(MaxWidth: Integer; const AHint: string; AData: TCustomData): TRect; override;
    procedure ActivateHintData(Rect: TRect; const AHint: string; AData: TCustomData); override;
  end;

  THintCardText = record
    Title: string;
    Body: string;
    Shortcut: string;
  end;

{ ACaption = text on the control ('' when it has only an icon). False = nothing new to say. }
function SplitHintText(const ACaption, AHint: string; ACaptionFits: Boolean;
  out AText: THintCardText): Boolean;
{ Takes a shortcut at the end, as in "Find (Ctrl+F)", out of the text. }
function CutShortcut(var AText: string): string;
procedure ShowHintAsCard(var HintStr: string; var CanShow: Boolean; var HintInfo: Controls.THintInfo);
function HintCardFont: string;

implementation

uses
  Types, Math, StrUtils, Character, TypInfo, Forms, StdCtrls, Buttons, ImgList, Menus,
  UnConsts, uI18n, uFastFileScale;

const
  { Above this height the control is a list or a text box: the card goes near the pointer. }
  TALL_CONTROL = 100;
  TITLE_MAX = 46;
  GLYPH_BLUE = $00C07020;

type
  TCardData = record
    Info: TMruIconTipInfo;
    Anchor: TRect;
  end;
  PCardData = ^TCardData;

var
  GData: TCardData;
  GPicture: TBitmap;

function HintCardFont: string;
begin
  if Screen.Fonts.IndexOf(FONT_SEGOE_UI) >= 0 then
    Result := FONT_SEGOE_UI
  else
    Result := FONT_TAHOMA;
end;

{ THintCard }

function THintCard.CalcHintRect(MaxWidth: Integer; const AHint: string; AData: TCustomData): TRect;
begin
  { ShowFor measures and places the card. }
  Result := Rect(0, 0, 1, 1);
end;

procedure THintCard.ActivateHintData(Rect: TRect; const AHint: string; AData: TCustomData);
begin
  if AData = nil then Exit;
  { The VCL copies the direction of the control; the card mirrors itself. }
  BiDiMode := bdLeftToRight;
  with PCardData(AData)^ do
    ShowFor(Info, Anchor, HintCardFont, FfPx(96));
end;

{ Text }

function IsShortcutText(const S: string): Boolean;
const
  MODS: array[0..7] of string = ('ctrl', 'shift', 'alt', 'strg', 'umschalt', 'maj', 'win', 'ctl');
  KEYS: array[0..7] of string = ('esc', 'enter', 'del', 'ins', 'home', 'end', 'tab', 'backspace');
var
  P: TArray<string>;
  K: string;
  N: Integer;
begin
  Result := False;
  if (S = '') or (Length(S) > 40) then Exit;
  P := LowerCase(S).Split(['+']);
  K := Trim(P[0]);
  if Length(P) > 1 then
    Exit(MatchStr(K, MODS));
  Result := MatchStr(K, KEYS) or
    ((K[1] = 'f') and TryStrToInt(Copy(K, 2, 2), N) and (N in [1..12]) and (Length(K) <= 3));
end;

function CutShortcut(var AText: string): string;
var
  P, N: Integer;
  S: string;
begin
  Result := '';
  AText := Trim(AText);
  S := TrText('Shortcut: ');
  if StartsText(S, AText) and IsShortcutText(Trim(Copy(AText, Length(S) + 1, MaxInt))) then
  begin
    Result := Trim(Copy(AText, Length(S) + 1, MaxInt));
    AText := '';
    Exit;
  end;
  S := TrimRight(AText.TrimRight(['.', #$3002]));
  N := Length(S);
  if (N > 3) and ((S[N] = ')') or (S[N] = #$FF09)) then
  begin
    P := N - 1;
    while (P > 0) and (S[P] <> '(') and (S[P] <> #$FF08) do Dec(P);
    if (P > 0) and IsShortcutText(Trim(Copy(S, P + 1, N - P - 1))) then
    begin
      Result := Trim(Copy(S, P + 1, N - P - 1));
      AText := TrimRight(Copy(S, 1, P - 1));
    end;
  end;
end;

{ The caption in one line, without the access key, the "..." and a second line with the shortcut. }
function CleanCaption(const S: string; out AShortcut: string): string;
var
  L: TStringList;
  Part: string;
  I: Integer;
begin
  Result := '';
  AShortcut := '';
  L := TStringList.Create;
  try
    L.Text := StripHotkey(S);
    for I := 0 to L.Count - 1 do
    begin
      Part := Trim(L[I]);
      if (I > 0) and (I = L.Count - 1) and IsShortcutText(Part) then
        AShortcut := Part
      else if Part <> '' then
        Result := Trim(Result + ' ' + Part);
    end;
  finally
    L.Free;
  end;
  if AShortcut = '' then
    AShortcut := CutShortcut(Result);
  Result := TrimRight(Result.TrimRight(['.', #$2026, ':']));
end;

function IsPathText(const S: string): Boolean;
begin
  Result := (Length(S) > 3) and (Pos(#10, S) = 0) and
    (((S[2] = ':') and (S[3] = '\')) or StartsStr('\\', S));
end;

function SameWords(const A, B: string): Boolean;
begin
  Result := AnsiSameText(TrimRight(A.TrimRight(['.', #$2026, ':', #$3002])),
    TrimRight(B.TrimRight(['.', #$2026, ':', #$3002])));
end;

function SplitHintText(const ACaption, AHint: string; ACaptionFits: Boolean;
  out AText: THintCardText): Boolean;
var
  Cap, CapKey, S, Line: string;
  P: Integer;
begin
  AText := Default(THintCardText);
  Cap := CleanCaption(ACaption, CapKey);
  S := Trim(AdjustLineBreaks(AHint, tlbsLF));
  { Two lines with a shortcut each: both stay where they are. }
  P := Pos(#10, S);
  Line := Copy(S, 1, P - 1);
  if (P = 0) or (CutShortcut(Line) = '') then
    AText.Shortcut := CutShortcut(S);
  { Also "Word wrap" on a box named "Word wrap (ON)". }
  if (Cap <> '') and (S <> '') and (SameWords(S, Cap) or StartsText(S + ' (', Cap)) then S := '';
  { Nothing beyond what the control itself shows. }
  if (S = '') and ((AText.Shortcut = '') or SameText(AText.Shortcut, CapKey)) and
     ((Cap = '') or ACaptionFits) then
    Exit(False);
  if AText.Shortcut = '' then AText.Shortcut := CapKey;
  Result := True;
  AText.Title := Cap;
  AText.Body := S;
  if Cap <> '' then
  begin
    { A hint that starts with the name of the button does not repeat it. }
    P := Pos(#10, S);
    if (P > 0) and SameWords(Copy(S, 1, P - 1), Cap) then
      AText.Body := Trim(Copy(S, P + 1, MaxInt));
  end
  else if IsPathText(S) then
    AText.Title := ExtractFileName(ExcludeTrailingPathDelimiter(S))
  else
  begin
    P := Pos(#10, S);
    if (P > 0) and (P <= TITLE_MAX) then
    begin
      AText.Title := Trim(Copy(S, 1, P - 1));
      AText.Body := Trim(Copy(S, P + 1, MaxInt));
    end
    else if (P = 0) and (Length(S) <= TITLE_MAX) then
    begin
      AText.Title := S;
      AText.Body := '';
    end;
  end;
end;

{ Control }

function ObjProp(C: TControl; const AName: string): TObject;
var
  PI: PPropInfo;
begin
  Result := nil;
  PI := GetPropInfo(C, AName);
  if (PI <> nil) and (PI^.PropType^^.Kind = tkClass) then
    Result := GetObjectProp(C, PI);
end;

function IntProp(C: TControl; const AName: string; ADefault: Integer): Integer;
var
  PI: PPropInfo;
begin
  PI := GetPropInfo(C, AName);
  if (PI <> nil) and (PI^.PropType^^.Kind in [tkInteger, tkEnumeration]) then
    Result := GetOrdProp(C, PI)
  else
    Result := ADefault;
end;

function StrProp(C: TControl; const AName: string): string;
var
  PI: PPropInfo;
begin
  PI := GetPropInfo(C, AName);
  if (PI <> nil) and (PI^.PropType^^.Kind in [tkString, tkLString, tkWString, tkUString]) then
    Result := GetStrProp(C, PI)
  else
    Result := '';
end;

{ "X", an arrow or a symbol of an icon font is not a name. }
function HasWord(const S: string): Boolean;
var
  Ch: Char;
  N: Integer;
begin
  N := 0;
  for Ch in S do
    if Ch.IsLetter then
      if Ch >= #$2E80 then Exit(True)
      else Inc(N);
  Result := N >= 2;
end;

{ The whole caption is visible. Lines are only estimated, for labels that wrap. }
function CaptionFits(C: TControl; const ACaption: string): Boolean;
var
  B: TBitmap;
  F, Imgs: TObject;
  Cols, Need, H: Integer;
  Part: string;
begin
  F := ObjProp(C, 'Font');
  if not (F is TFont) then Exit(True);
  Cols := C.Width;
  if not (C is TCustomLabel) then
  begin
    Dec(Cols, FfPx(8));
    Imgs := ObjProp(C, 'Images');
    if (Imgs is TCustomImageList) and (IntProp(C, 'ImageIndex', -1) >= 0) and
       not (IntProp(C, 'Layout', 0) in [Ord(blGlyphTop), Ord(blGlyphBottom)]) then
      Dec(Cols, TCustomImageList(Imgs).Width);
  end;
  Cols := Max(1, Cols);
  B := TBitmap.Create;
  try
    B.Canvas.Font.Assign(TFont(F));
    H := Max(1, B.Canvas.TextHeight('Wg'));
    Need := 0;
    for Part in AdjustLineBreaks(StripHotkey(ACaption), tlbsLF).Split([#10]) do
      Inc(Need, Max(1, Ceil(B.Canvas.TextWidth(Part) / Cols)));
    Result := (Need <= 1) or (Need * H <= C.Height + 2);
  finally
    B.Free;
  end;
end;

function HasAlpha(B: TBitmap): Boolean;
var
  X, Y: Integer;
  P: PRGBQuad;
begin
  for Y := 0 to B.Height - 1 do
  begin
    P := B.ScanLine[Y];
    for X := 0 to B.Width - 1 do
    begin
      if P^.rgbReserved <> 0 then Exit(True);
      Inc(P);
    end;
  end;
  Result := False;
end;

{ The picture of the control, over the color of the tile. nil = it has none. }
function PictureOf(C: TControl): TBitmap;
var
  Imgs, G: TObject;
  Idx, W, H, Side: Integer;
  Src, Small: TBitmap;
begin
  Result := nil;
  Idx := IntProp(C, 'ImageIndex', -1);
  Imgs := ObjProp(C, 'Images');
  G := ObjProp(C, 'Glyph');
  if not ((Imgs is TCustomImageList) and (Idx >= 0) and (Idx < TCustomImageList(Imgs).Count)) then
    Imgs := nil;
  if Imgs <> nil then
  begin
    W := TCustomImageList(Imgs).Width;
    H := TCustomImageList(Imgs).Height;
  end
  else if (G is TBitmap) and not TBitmap(G).Empty then
  begin
    W := TBitmap(G).Width div Max(1, IntProp(C, 'NumGlyphs', 1));
    H := TBitmap(G).Height;
  end
  else
    Exit;
  if (W < 1) or (H < 1) or (W > 512) or (H > 512) then Exit;
  if GPicture = nil then GPicture := TBitmap.Create;
  GPicture.PixelFormat := pf24bit;
  GPicture.SetSize(W, H);
  GPicture.Canvas.Brush.Color := TIP_TILE_BACK;
  GPicture.Canvas.FillRect(Rect(0, 0, W, H));
  if Imgs <> nil then
    TCustomImageList(Imgs).Draw(GPicture.Canvas, 0, 0, Idx, True)
  else
  begin
    Src := TBitmap.Create;
    try
      Src.Assign(TBitmap(G));
      if (Src.PixelFormat = pf32bit) and HasAlpha(Src) then
        Src.AlphaFormat := afDefined
      else
        Src.Transparent := True;
      GPicture.Canvas.Draw(0, 0, Src);
    finally
      Src.Free;
    end;
  end;
  Side := FfPx(TIP_TILE - 8);
  if (W > Side) or (H > Side) then
  begin
    Small := TBitmap.Create;
    try
      Small.PixelFormat := pf24bit;
      Small.SetSize(Max(1, Round(W * Min(Side / W, Side / H))), Max(1, Round(H * Min(Side / W, Side / H))));
      SetStretchBltMode(Small.Canvas.Handle, HALFTONE);
      SetBrushOrgEx(Small.Canvas.Handle, 0, 0, nil);
      StretchBlt(Small.Canvas.Handle, 0, 0, Small.Width, Small.Height,
        GPicture.Canvas.Handle, 0, 0, W, H, SRCCOPY);
      GPicture.Assign(Small);
    finally
      Small.Free;
    end;
  end;
  Result := GPicture;
end;

procedure SetGlyph(C: TControl; const ACaption: string; var AInfo: TMruIconTipInfo);
var
  F: TObject;
begin
  AInfo.GlyphColor := GLYPH_BLUE;
  AInfo.Picture := PictureOf(C);
  if Assigned(AInfo.Picture) then Exit;
  AInfo.GlyphFont := 'Segoe UI Symbol';
  F := ObjProp(C, 'Font');
  if (Length(ACaption) = 1) and not ACaption[1].IsWhiteSpace and (F is TFont) then
  begin
    { A button drawn with one character, as in the icon fonts. }
    AInfo.Glyph := ACaption[1];
    AInfo.GlyphFont := TFont(F).Name;
  end
  else if C is TCustomCheckBox then
    AInfo.Glyph := #$2713
  else if (C is TCustomCombo) or (Pos('Combo', C.ClassName) > 0) or
     (Pos('SkinSelector', C.ClassName) > 0) then
    AInfo.Glyph := #$25BE
  else if C is TCustomEdit then
    AInfo.Glyph := #$270E
  else
  begin
    AInfo.Glyph := 'i';
    AInfo.GlyphFont := 'Georgia';
  end;
end;

procedure ShowHintAsCard(var HintStr: string; var CanShow: Boolean; var HintInfo: Controls.THintInfo);
var
  C: TControl;
  Cap: string;
  T: THintCardText;
  Pt: TPoint;
  Fits: Boolean;
begin
  C := HintInfo.HintControl;
  if not CanShow or (C = nil) or (Trim(HintStr) = '') then
  begin
    CanShow := False;
    Exit;
  end;
  Cap := '';
  if not (C is TCustomEdit) and not (C is TCustomForm) then
    Cap := StrProp(C, 'Caption');
  Fits := True;
  { A label or a box whose hint is its own text: only useful when the text is cut. }
  if (C is TCustomEdit) and AnsiSameText(Trim(StrProp(C, 'Text')), Trim(HintStr)) then
  begin
    if CaptionFits(C, HintStr) then
    begin
      CanShow := False;
      Exit;
    end;
  end
  else if HasWord(Cap) then
    Fits := CaptionFits(C, Cap);
  if (C is TCustomLabel) or not HasWord(Cap) then
  begin
    if HasWord(Cap) and SameWords(Trim(Cap), Trim(HintStr)) and Fits then
    begin
      CanShow := False;
      Exit;
    end;
    CanShow := SplitHintText('', HintStr, True, T);
  end
  else
    CanShow := SplitHintText(Cap, HintStr, Fits, T);
  if not CanShow then Exit;

  GData.Info := Default(TMruIconTipInfo);
  GData.Info.Title := T.Title;
  GData.Info.Body := T.Body;
  GData.Info.Subject := T.Shortcut;
  SetGlyph(C, Cap, GData.Info);
  if C.Height > FfPx(TALL_CONTROL) then
  begin
    Pt := C.ClientToScreen(HintInfo.CursorPos);
    GData.Anchor := Rect(Pt.X - FfPx(8), Pt.Y - FfPx(8), Pt.X + FfPx(8), Pt.Y + FfPx(8));
  end
  else
  begin
    Pt := C.ClientToScreen(Point(0, 0));
    GData.Anchor := Rect(Pt.X, Pt.Y, Pt.X + C.Width, Pt.Y + C.Height);
    { A wide bar: start at the pointer, not at its far left edge. }
    if C.Width > FfPx(300) then
      GData.Anchor.Left := Max(Pt.X, Pt.X + HintInfo.CursorPos.X - FfPx(8));
    if C.Width > FfPx(300) then
      GData.Anchor.Right := Min(Pt.X + C.Width, GData.Anchor.Left + FfPx(16));
  end;
  HintInfo.HintWindowClass := THintCard;
  HintInfo.HintData := @GData;
  { Time to read it. }
  HintInfo.HideTimeout := EnsureRange(4000 + 60 * Length(HintStr), 6000, 20000);
end;

initialization

finalization
  FreeAndNil(GPicture);

end.
