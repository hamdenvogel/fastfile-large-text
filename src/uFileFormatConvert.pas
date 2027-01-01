unit uFileFormatConvert;
{ Line-ending and text-encoding detect + streaming convert (Notepad++-style).
  The conversion reads the file in blocks, converts the pieces of each block on all cores and
  writes them in order: memory does not grow with the file. The source is never changed. }

interface

uses
  SysUtils, Classes, Windows;

type
  TLineEndingKind = (lekUnknown, lekWindows, lekUnix, lekMac, lekMixed);

function DetectLineEndingFromFile(const AFileName: string): TLineEndingKind;
function DetectLineEndingFromBytes(const Sample: AnsiString): TLineEndingKind;
{ Looks at 16 places of the file, not only at the start: finds mixed line breaks that begin
  later. Reads at most 1 MB, whatever the size. }
function SampleLineEnding(const AFileName, AEnc: string): TLineEndingKind;
function LineEndingKindCaption(AKind: TLineEndingKind): string;
function LineEndingKindShort(AKind: TLineEndingKind): string;
function LineEndingBytesForKind(AKind: TLineEndingKind): AnsiString;
function DefaultEolKindFromName(const AName: string): TLineEndingKind;
function DefaultEolKindToName(AKind: TLineEndingKind): string;

function EncodingWantsBom(const Enc: string): Boolean;
function EncodingIdForConvert(const Enc: string; AWithBom: Boolean): string;
function EncodingDisplayCaption(const Enc: string): string;

type
  { A line that would lose something: what and where. }
  TConvertIssue = record
    Line: Int64;
    Bad: Boolean;                { False: characters without equivalent; True: invalid bytes }
    Chars: string;
    Text: string;                { the line around the first one }
  end;
  TConvertStats = record
    BytesIn, BytesOut: Int64;
    { Characters the target encoding does not have (written as a similar one or "?"). }
    Lost: Int64;
    FirstLostLine: Int64;
    { Byte sequences that are not valid in the source encoding. }
    Bad: Int64;
    FirstBadLine: Int64;
    { Line breaks found in the source. }
    Crlf, Lf, Cr: Int64;
    { The result has other bytes than the source. }
    Changed: Boolean;
    { The first lines with problems, at most cMaxConvertIssues. }
    Issues: TArray<TConvertIssue>;
    Cancelled: Boolean;
    function LineEnding: TLineEndingKind;
  end;
  TConvertProgress = reference to procedure(const ADone, ATotal: Int64);
  TConvertCancel = reference to function: Boolean;

const
  cMaxConvertIssues = 200;

{ ADstEnc = '' keeps the encoding; AEol = lekUnknown keeps the line breaks.
  ADstPath = '' only reads: the same counts and issues, nothing is written. }
function ConvertTextFile(const ASrcPath, ADstPath, ASrcEnc, ADstEnc: string;
  AEol: TLineEndingKind; out AStats: TConvertStats; out AError: string;
  const AProgress: TConvertProgress = nil; const ACancel: TConvertCancel = nil): Boolean;
{ Most bytes the converted file can take: for the free space check. }
function ConvertedSizeLimit(const ASize: Int64; const ASrcEnc, ADstEnc: string;
  AEol: TLineEndingKind): Int64;
{ First character of S that Enc cannot store ('' = all fit). }
function FirstCharNotInEncoding(const S, Enc: string): string;
{ Same item in an encoding menu: BOM and byte order count, names of one code page do not. }
function SameEncodingChoice(const A, B: string): Boolean;
{ "ANSI (Windows-1252)": the code page ANSI means in this Windows. }
function AnsiDisplayCaption: string;

function ConvertTextFileLineEndings(const ASrcPath, ADstPath: string;
  ATarget: TLineEndingKind; const AEncoding: string; out AError: string): Boolean;
function ConvertTextFileEncoding(const ASrcPath, ADstPath: string;
  const ASrcEnc, ADstEnc: string; out AError: string): Boolean;

{ Notepad++-style character-set groups (encode-in / convert-to). }
function FileFormatCharsetGroupCount: Integer;
function FileFormatCharsetGroupCaptionKey(AGroup: Integer): string;
function FileFormatCharsetCount(AGroup: Integer): Integer;
function FileFormatCharsetId(AGroup, AIndex: Integer): string;
function FileFormatCharsetCaption(AGroup, AIndex: Integer): string;

implementation

uses uAppLog, uAppErrors,
  uTextEncoding, uI18n, uPosBMH, System.Threading, System.Math;

const
  WC_NO_BEST_FIT_CHARS = $00000400;

type
  TCharsetEntry = record
    Id: string;
    Caption: string;
  end;
  TCharsetGroupDef = record
    CaptionKey: string;
    Items: array of TCharsetEntry;
  end;

var
  GCharsetGroups: array of TCharsetGroupDef;
  GCharsetReady: Boolean = False;

procedure EnsureCharsetCatalog;
  procedure AddGroup(const CapKey: string);
  var
    G: Integer;
  begin
    G := Length(GCharsetGroups);
    SetLength(GCharsetGroups, G + 1);
    GCharsetGroups[G].CaptionKey := CapKey;
    SetLength(GCharsetGroups[G].Items, 0);
  end;
  procedure AddItem(const AId, ACap: string);
  var
    G, N: Integer;
  begin
    G := High(GCharsetGroups);
    if G < 0 then Exit;
    N := Length(GCharsetGroups[G].Items);
    SetLength(GCharsetGroups[G].Items, N + 1);
    GCharsetGroups[G].Items[N].Id := AId;
    GCharsetGroups[G].Items[N].Caption := ACap;
  end;
begin
  if GCharsetReady then Exit;
  GCharsetReady := True;
  SetLength(GCharsetGroups, 0);
  AddGroup('FileFormat.CS.Western');
  AddItem('CP1252', 'Western European (Windows-1252)');
  AddItem('ISO-8859-1', 'Western European (ISO-8859-1)');
  AddItem('ISO-8859-15', 'Western European (ISO-8859-15)');
  AddItem('CP850', 'Western European (OEM 850)');
  AddItem('CP437', 'OEM-US');
  AddItem('MAC-ROMAN', 'Macintosh Roman');
  AddGroup('FileFormat.CS.Central');
  AddItem('CP1250', 'Central European (Windows-1250)');
  AddItem('ISO-8859-2', 'Central European (ISO-8859-2)');
  AddItem('CP852', 'Central European (OEM 852)');
  AddGroup('FileFormat.CS.Baltic');
  AddItem('CP1257', 'Baltic (Windows-1257)');
  AddItem('ISO-8859-13', 'Baltic (ISO-8859-13)');
  AddGroup('FileFormat.CS.Cyrillic');
  AddItem('CP1251', 'Cyrillic (Windows-1251)');
  AddItem('KOI8-R', 'Cyrillic (KOI8-R)');
  AddItem('KOI8-U', 'Cyrillic (KOI8-U)');
  AddItem('ISO-8859-5', 'Cyrillic (ISO-8859-5)');
  AddItem('CP866', 'Cyrillic (OEM 866)');
  AddGroup('FileFormat.CS.Greek');
  AddItem('CP1253', 'Greek (Windows-1253)');
  AddItem('ISO-8859-7', 'Greek (ISO-8859-7)');
  AddGroup('FileFormat.CS.Turkish');
  AddItem('CP1254', 'Turkish (Windows-1254)');
  AddItem('ISO-8859-9', 'Turkish (ISO-8859-9)');
  AddGroup('FileFormat.CS.Hebrew');
  AddItem('CP1255', 'Hebrew (Windows-1255)');
  AddItem('ISO-8859-8', 'Hebrew (ISO-8859-8)');
  AddGroup('FileFormat.CS.Arabic');
  AddItem('CP1256', 'Arabic (Windows-1256)');
  AddItem('ISO-8859-6', 'Arabic (ISO-8859-6)');
  AddGroup('FileFormat.CS.Vietnamese');
  AddItem('CP1258', 'Vietnamese (Windows-1258)');
  AddGroup('FileFormat.CS.Thai');
  AddItem('CP874', 'Thai (Windows-874)');
  AddGroup('FileFormat.CS.CJK');
  AddItem('CP932', 'Japanese (Shift-JIS)');
  AddItem('CP936', 'Chinese Simplified (GBK)');
  AddItem('GB18030', 'Chinese Simplified (GB18030)');
  AddItem('CP949', 'Korean (EUC-KR)');
  AddItem('CP950', 'Chinese Traditional (Big5)');
end;

function FileFormatCharsetGroupCount: Integer;
begin
  EnsureCharsetCatalog;
  Result := Length(GCharsetGroups);
end;

function FileFormatCharsetGroupCaptionKey(AGroup: Integer): string;
begin
  EnsureCharsetCatalog;
  if (AGroup < 0) or (AGroup >= Length(GCharsetGroups)) then
    Result := ''
  else
    Result := GCharsetGroups[AGroup].CaptionKey;
end;

function FileFormatCharsetCount(AGroup: Integer): Integer;
begin
  EnsureCharsetCatalog;
  if (AGroup < 0) or (AGroup >= Length(GCharsetGroups)) then
    Result := 0
  else
    Result := Length(GCharsetGroups[AGroup].Items);
end;

function FileFormatCharsetId(AGroup, AIndex: Integer): string;
begin
  EnsureCharsetCatalog;
  Result := '';
  if (AGroup < 0) or (AGroup >= Length(GCharsetGroups)) then Exit;
  if (AIndex < 0) or (AIndex >= Length(GCharsetGroups[AGroup].Items)) then Exit;
  Result := GCharsetGroups[AGroup].Items[AIndex].Id;
end;

function FileFormatCharsetCaption(AGroup, AIndex: Integer): string;
var
  P: Integer;
  Id, Key: string;
begin
  EnsureCharsetCatalog;
  Result := '';
  if (AGroup < 0) or (AGroup >= Length(GCharsetGroups)) then Exit;
  if (AIndex < 0) or (AIndex >= Length(GCharsetGroups[AGroup].Items)) then Exit;
  Result := GCharsetGroups[AGroup].Items[AIndex].Caption;
  { "Cyrillic (KOI8-R)": the name in the UI language, the code as it is. }
  P := Pos(' (', Result);
  if P = 0 then Exit;
  Id := GCharsetGroups[AGroup].Items[AIndex].Id;
  Key := FileFormatCharsetGroupCaptionKey(AGroup);
  if Id = 'CP932' then Key := 'FileFormat.CS.Japanese'
  else if (Id = 'CP936') or (Id = 'GB18030') then Key := 'FileFormat.CS.ChineseSimplified'
  else if Id = 'CP949' then Key := 'FileFormat.CS.Korean'
  else if Id = 'CP950' then Key := 'FileFormat.CS.ChineseTraditional';
  Result := TrText(Key) + Copy(Result, P, MaxInt);
end;

function EncodingWantsBom(const Enc: string): Boolean;
begin
  { "UTF-8 (no BOM)" also has the word BOM. }
  Result := (PosBMH('BOM', UpperCase(Enc)) > 0) and (PosBMH('NO BOM', UpperCase(Enc)) = 0);
end;

function EncodingIdForConvert(const Enc: string; AWithBom: Boolean): string;
var
  U: string;
  CP: UINT;
begin
  U := UpperCase(Trim(Enc));
  if IsUtf8Encoding(U) then
  begin
    if AWithBom then
      Result := 'UTF-8 (BOM)'
    else
      Result := 'UTF-8 (no BOM)';
  end
  else if IsUtf16BEEncoding(U) then
    Result := 'UTF-16 BE'
  else if IsUtf16LEEncoding(U) or (PosBMH('UTF-16', U) > 0) or (PosBMH('UCS-2', U) > 0) then
    Result := 'UTF-16 LE'
  else if IsUtf32BEEncoding(U) then
    Result := 'UTF-32 BE'
  else if IsUtf32LEEncoding(U) then
    Result := 'UTF-32 LE'
  else if TryGetCodePageFromEncoding(U, CP) then
  begin
    if CP = CP_ACP then
      Result := 'ANSI'
    else
      Result := NormalizeCodePageEncodingId(CP);
  end
  else
    Result := 'ANSI';
end;

function EncodingDisplayCaption(const Enc: string): string;
var
  U: string;
  CP: UINT;
  G, I: Integer;
begin
  U := UpperCase(Trim(Enc));
  if U = '' then
    Result := 'ANSI'
  else if PosBMH('UTF-8', U) > 0 then
  begin
    if EncodingWantsBom(U) then
      Result := 'UTF-8 BOM'
    else
      Result := 'UTF-8';
  end
  else if IsUtf16BEEncoding(U) then
    Result := 'UTF-16 BE'
  else if IsUtf16LEEncoding(U) or (PosBMH('UTF-16', U) > 0) then
    Result := 'UTF-16 LE'
  else if IsUtf32BEEncoding(U) then
    Result := 'UTF-32 BE'
  else if IsUtf32LEEncoding(U) then
    Result := 'UTF-32 LE'
  else if TryGetCodePageFromEncoding(U, CP) and (CP <> CP_ACP) then
  begin
    { "ISO-8859-1" says more than "CP28591". }
    for G := 0 to FileFormatCharsetGroupCount - 1 do
      for I := 0 to FileFormatCharsetCount(G) - 1 do
        if SameEncodingChoice(FileFormatCharsetId(G, I), U) then
          Exit(FileFormatCharsetId(G, I));
    Result := NormalizeCodePageEncodingId(CP);
  end
  else
    Result := Trim(Enc);
end;

function LineEndingKindShort(AKind: TLineEndingKind): string;
begin
  case AKind of
    lekWindows: Result := 'CR LF';
    lekUnix: Result := 'LF';
    lekMac: Result := 'CR';
    lekMixed: Result := 'Mixed';
  else
    Result := '?';
  end;
end;

function LineEndingBytesForKind(AKind: TLineEndingKind): AnsiString;
begin
  case AKind of
    lekUnix: Result := AnsiChar(#10);
    lekMac: Result := AnsiChar(#13);
  else
    Result := AnsiString(#13#10);
  end;
end;

function DefaultEolKindFromName(const AName: string): TLineEndingKind;
var
  U: string;
begin
  U := UpperCase(Trim(AName));
  if (U = 'UNIX') or (U = 'LF') or (U = '1') then
    Result := lekUnix
  else if (U = 'MAC') or (U = 'MACINTOSH') or (U = 'CR') or (U = '2') then
    Result := lekMac
  else
    Result := lekWindows;
end;

function DefaultEolKindToName(AKind: TLineEndingKind): string;
begin
  case AKind of
    lekUnix: Result := 'Unix';
    lekMac: Result := 'Mac';
  else
    Result := 'Windows';
  end;
end;

function LineEndingKindCaption(AKind: TLineEndingKind): string;
begin
  case AKind of
    lekWindows:
      Result := TrText('FileFormat.EOL.Windows');
    lekUnix:
      Result := TrText('FileFormat.EOL.Unix');
    lekMac:
      Result := TrText('FileFormat.EOL.Mac');
    lekMixed:
      Result := TrText('FileFormat.EOL.Mixed');
  else
    Result := TrText('FileFormat.EOL.Unknown');
  end;
end;

function ClassifyLineEndingCounts(ACrlf, ACr, ALf: Integer): TLineEndingKind;
begin
  Result := lekUnknown;
  if (ACrlf = 0) and (ACr = 0) and (ALf = 0) then
    Exit;
  if (ACrlf > 0) and (ACr = 0) and (ALf = 0) then
    Result := lekWindows
  else if (ALf > 0) and (ACrlf = 0) and (ACr = 0) then
    Result := lekUnix
  else if (ACr > 0) and (ACrlf = 0) and (ALf = 0) then
    Result := lekMac
  else if (ACrlf >= ACr) and (ACrlf >= ALf) then
  begin
    if (ACr + ALf) > (ACrlf div 20 + 1) then
      Result := lekMixed
    else
      Result := lekWindows;
  end
  else if (ALf >= ACr) and (ALf >= ACrlf) then
  begin
    if (ACr + ACrlf) > (ALf div 20 + 1) then
      Result := lekMixed
    else
      Result := lekUnix;
  end
  else
  begin
    if (ALf + ACrlf) > (ACr div 20 + 1) then
      Result := lekMixed
    else
      Result := lekMac;
  end;
end;

function DetectLineEndingFromBytes(const Sample: AnsiString): TLineEndingKind;
var
  I, N: Integer;
  Crlf, Cr, Lf: Integer;
  B: Byte;
begin
  N := Length(Sample);
  if N = 0 then
  begin
    Result := lekUnknown;
    Exit;
  end;
  Crlf := 0;
  Cr := 0;
  Lf := 0;
  I := 1;
  while I <= N do
  begin
    B := Ord(Sample[I]);
    if B = 13 then
    begin
      if (I < N) and (Ord(Sample[I + 1]) = 10) then
      begin
        Inc(Crlf);
        Inc(I, 2);
        Continue;
      end;
      Inc(Cr);
    end
    else if B = 10 then
      Inc(Lf);
    Inc(I);
  end;
  Result := ClassifyLineEndingCounts(Crlf, Cr, Lf);
end;

{ CR/LF só na unidade de código (0D 00 / 0A 00). O par de bytes 0D 0A dentro de
  um caractere UTF-16 (U+0A0D) não é fim de linha. }
function WideUnitControl(const Sample: AnsiString; AIndex1: Integer;
  AKind: TEncodedLineScanKind): Integer;
var
  N, U: Integer;
begin
  Result := -1;
  N := Length(Sample);
  U := EncodedLineUnitBytes(AKind);
  if (AIndex1 < 1) or (AIndex1 + U - 1 > N) then Exit;
  case AKind of
    elskUtf16LE:
      if Sample[AIndex1 + 1] = #0 then
        Result := Ord(Sample[AIndex1]);
    elskUtf16BE:
      if Sample[AIndex1] = #0 then
        Result := Ord(Sample[AIndex1 + 1]);
    elskUtf32LE:
      if (Sample[AIndex1 + 1] = #0) and (Sample[AIndex1 + 2] = #0) and
         (Sample[AIndex1 + 3] = #0) then
        Result := Ord(Sample[AIndex1]);
    elskUtf32BE:
      if (Sample[AIndex1] = #0) and (Sample[AIndex1 + 1] = #0) and
         (Sample[AIndex1 + 2] = #0) then
        Result := Ord(Sample[AIndex1 + 3]);
  end;
end;

function DetectLineEndingFromWideUnits(const Sample: AnsiString;
  AKind: TEncodedLineScanKind): TLineEndingKind;
var
  I, N, U, B, NextB: Integer;
  Crlf, Cr, Lf: Integer;
begin
  N := Length(Sample);
  U := EncodedLineUnitBytes(AKind);
  Crlf := 0;
  Cr := 0;
  Lf := 0;
  I := 1;
  { BOM ocupa uma unidade (UTF-16: 2 bytes; UTF-32 LE: FF FE 00 00). }
  if (AKind in [elskUtf16LE, elskUtf32LE]) and (N >= 2) and
     (Sample[1] = #$FF) and (Sample[2] = #$FE) then
    I := U + 1
  else if (AKind = elskUtf16BE) and (N >= 2) and
          (Sample[1] = #$FE) and (Sample[2] = #$FF) then
    I := U + 1
  else if (AKind = elskUtf32BE) and (N >= 4) and
          (Sample[1] = #0) and (Sample[2] = #0) and
          (Sample[3] = #$FE) and (Sample[4] = #$FF) then
    I := U + 1;
  while I + U - 1 <= N do
  begin
    B := WideUnitControl(Sample, I, AKind);
    if B = 13 then
    begin
      NextB := WideUnitControl(Sample, I + U, AKind);
      if NextB = 10 then
      begin
        Inc(Crlf);
        Inc(I, U * 2);
        Continue;
      end;
      Inc(Cr);
    end
    else if B = 10 then
      Inc(Lf);
    Inc(I, U);
  end;
  Result := ClassifyLineEndingCounts(Crlf, Cr, Lf);
end;

function DetectLineEndingFromFile(const AFileName: string): TLineEndingKind;
var
  F: TFileStream;
  Sample: AnsiString;
  N: Integer;
  Sz: Int64;
  SampleLen: Integer;
  Enc: string;
  Kind: TEncodedLineScanKind;
begin
  Result := lekUnknown;
  if (AFileName = '') or (not FileExists(AFileName)) then Exit;
  try
    F := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      Sz := F.Size;
      if Sz <= 0 then Exit;
      if Sz > 65536 then SampleLen := 65536 else SampleLen := Integer(Sz);
      SetLength(Sample, SampleLen);
      N := F.Read(Pointer(Sample)^, SampleLen);
      SetLength(Sample, N);
      Enc := DetectTextEncodingFromBytes(Sample);
      Kind := EncodedLineScanKindOf(Enc);
      if Kind = elskByte then
      begin
        { Skip BOM for EOL scan on UTF-8 }
        if (N >= 3) and (Ord(Sample[1]) = $EF) and (Ord(Sample[2]) = $BB) and
           (Ord(Sample[3]) = $BF) then
          Sample := Copy(Sample, 4, MaxInt);
        Result := DetectLineEndingFromBytes(Sample);
      end
      else
        Result := DetectLineEndingFromWideUnits(Sample, Kind);
    finally
      F.Free;
    end;
  except
    Result := lekUnknown;
  end;
end;

{ ---------------------------------------------------------------------------- }
{ Conversion                                                                     }
{ ---------------------------------------------------------------------------- }

type
  { What the pieces share; read only while they run. }
  TConvertPlan = class
    SrcKind, DstKind: TEncodedLineScanKind;
    SrcCP, DstCP: UINT;          { byte encodings: 65001 or the code page }
    SrcUnit: Integer;
    SrcMbcs: Boolean;
    Encode: Boolean;             { False = same encoding, only the line breaks change }
    Eol: TLineEndingKind;        { lekUnknown = keep }
    { Per UTF-16 unit: 0 = not asked yet, 1 = exists in DstCP, 2 = does not. }
    Known: array[Word] of Byte;
    function Exists(C: PWideChar; ALen: Integer): Boolean;
  end;

  TConvertPiece = record
    P: PByte;
    Len: Integer;
    Tmp, Wide, WideEol, Buf: TBytes;
    Res: PByte;
    ResLen: Integer;
    Breaks, Crlf, Cr: Int64;
    Lost, Bad: Int64;
    LostAt, BadAt: Int64;        { line breaks before the first one }
    Issues: TArray<TConvertIssue>;   { Line = line breaks before it }
    procedure Run(APlan: TConvertPlan);
  end;

procedure Need(var B: TBytes; const ASize: Int64);
begin
  if ASize > MaxInt - 64 then raise EOutOfMemory.Create('Conversion block too large');
  if Length(B) < ASize then
  begin
    B := nil;                    { nothing to keep: do not copy }
    SetLength(B, ASize + ASize div 8);
  end;
end;

function ReadUnit(P: PByte; AKind: TEncodedLineScanKind): Cardinal; inline;
begin
  case AKind of
    elskUtf16LE: Result := PWord(P)^;
    elskUtf16BE: Result := (Cardinal(P[0]) shl 8) or P[1];
    elskUtf32LE: Result := PCardinal(P)^;
    elskUtf32BE: Result := (Cardinal(P[0]) shl 24) or (Cardinal(P[1]) shl 16) or
      (Cardinal(P[2]) shl 8) or P[3];
  else
    Result := P^;
  end;
end;

{ Line breaks in N bytes: CR LF, CR and LF count one each. ACr includes the CR of CR LF. }
function CountBreakKinds(P: PByte; N: Integer; AKind: TEncodedLineScanKind;
  out ACrlf, ACr: Int64): Int64;
var
  U, I: Integer;
  C: Cardinal;
  WasCr: Boolean;
  Lf: Int64;
begin
  ACrlf := 0;
  ACr := 0;
  Lf := 0;
  U := EncodedLineUnitBytes(AKind);
  WasCr := False;
  I := 0;
  if U = 1 then
    while I < N do
    begin
      if P[I] <= 13 then
      begin
        if P[I] = 13 then Inc(ACr)
        else if P[I] = 10 then
          if (I > 0) and (P[I - 1] = 13) then Inc(ACrlf) else Inc(Lf);
      end;
      Inc(I);
    end
  else
    while I + U <= N do
    begin
      C := ReadUnit(P + I, AKind);
      if C = 13 then Inc(ACr)
      else if C = 10 then
        if WasCr then Inc(ACrlf) else Inc(Lf);
      WasCr := C = 13;
      Inc(I, U);
    end;
  Result := ACr + Lf;
end;

function CountBreaks(P: PByte; N: Integer; AKind: TEncodedLineScanKind): Int64;
var
  A, B: Int64;
begin
  Result := CountBreakKinds(P, N, AKind, A, B);
end;

function TConvertStats.LineEnding: TLineEndingKind;
begin
  if Ord(Crlf > 0) + Ord(Lf > 0) + Ord(Cr > 0) > 1 then Result := lekMixed
  else if Crlf > 0 then Result := lekWindows
  else if Lf > 0 then Result := lekUnix
  else if Cr > 0 then Result := lekMac
  else Result := lekUnknown;
end;

function SampleLineEnding(const AFileName, AEnc: string): TLineEndingKind;
const
  cSample = 64 * 1024;
  cPlaces = 16;
var
  S: TFileStream;
  B: TBytes;
  K: TEncodedLineScanKind;
  U, I, N, First, Places: Integer;
  At, Size, A, C, Total: Int64;
  St: TConvertStats;
begin
  St := Default(TConvertStats);
  try
    K := EncodedLineScanKindOf(AEnc);
    U := EncodedLineUnitBytes(K);
    S := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      Size := S.Size;
      SetLength(B, cSample);
      Places := cPlaces;
      if Size <= Int64(cSample) * cPlaces then
        Places := Integer((Size + cSample - 1) div cSample);
      for I := 0 to Places - 1 do
      begin
        if Places < cPlaces then
          At := Int64(I) * cSample
        else
          At := (Size - cSample) div (cPlaces - 1) * I;
        Dec(At, At mod U);
        S.Position := At;
        N := S.Read(B[0], cSample);
        Dec(N, N mod U);
        if N < 2 * U then Continue;
        { A CR LF may be cut at both ends of the sample. }
        First := 0;
        if (At > 0) and (ReadUnit(PByte(B), K) = 10) then First := U;
        if (At + N < Size) and (ReadUnit(PByte(B) + N - U, K) = 13) then Dec(N, U);
        Total := CountBreakKinds(PByte(B) + First, N - First, K, A, C);
        Inc(St.Crlf, A);
        Inc(St.Cr, C - A);
        Inc(St.Lf, Total - C);
      end;
    finally
      S.Free;
    end;
  except
    { Preso por outro programa: vale a deteccao comum. }
    on E: Exception do TAppLog.Silent('uFileFormatConvert.SampleLineEnding', E);
  end;
  Result := St.LineEnding;
end;

{ Copies with every line break in the form asked. ABreaks: from CountBreaks. }
function CopyWithEol(P: PByte; N: Integer; AKind: TEncodedLineScanKind; AEol: TLineEndingKind;
  const ABreaks: Int64; var AOut: TBytes): Integer;
var
  U, I, Run, EolLen: Integer;
  C: Cardinal;
  E: array[0..7] of Byte;
  D: PByte;

  procedure AddUnit(B: Byte);
  begin
    FillChar(E[EolLen], U, 0);
    if AKind in [elskUtf16BE, elskUtf32BE] then
      E[EolLen + U - 1] := B
    else
      E[EolLen] := B;
    Inc(EolLen, U);
  end;

begin
  U := EncodedLineUnitBytes(AKind);
  EolLen := 0;
  if AEol <> lekUnix then AddUnit(13);
  if AEol <> lekMac then AddUnit(10);
  Need(AOut, Int64(N) + ABreaks * U);
  D := PByte(AOut);
  I := 0;
  Run := 0;
  while I + U <= N do
  begin
    if U = 1 then
      C := P[I]
    else
      C := ReadUnit(P + I, AKind);
    if (C <> 10) and (C <> 13) then
    begin
      Inc(I, U);
      Continue;
    end;
    if I > Run then
    begin
      Move(P[Run], D^, I - Run);
      Inc(D, I - Run);
    end;
    Move(E, D^, EolLen);
    Inc(D, EolLen);
    Inc(I, U);
    if (C = 13) and (I + U <= N) and (ReadUnit(P + I, AKind) = 10) then Inc(I, U);
    Run := I;
  end;
  if N > Run then
  begin
    Move(P[Run], D^, N - Run);
    Inc(D, N - Run);
  end;
  Result := Integer(D - PByte(AOut));
end;

function OnlyAscii(P: PByte; N: Integer): Boolean;
begin
  while N >= 8 do
  begin
    if (PUInt64(P)^ and UInt64($8080808080808080)) <> 0 then Exit(False);
    Inc(P, 8);
    Dec(N, 8);
  end;
  while N > 0 do
  begin
    if P^ >= $80 then Exit(False);
    Inc(P);
    Dec(N);
  end;
  Result := True;
end;

function CodePageTakesFlags(ACP: UINT): Boolean;
begin
  Result := (ACP <> CP_UTF8) and (ACP <> 54936);
end;

function TConvertPlan.Exists(C: PWideChar; ALen: Integer): Boolean;
var
  Used: BOOL;
  B: array[0..7] of AnsiChar;
begin
  if (ALen = 1) and (Known[Word(C^)] <> 0) then Exit(Known[Word(C^)] = 1);
  Used := False;
  Result := (WideCharToMultiByte(DstCP, WC_NO_BEST_FIT_CHARS, C, ALen, @B[0], SizeOf(B), nil,
    @Used) > 0) and not Used;
  { Two threads may store the same answer: harmless. }
  if ALen = 1 then Known[Word(C^)] := 2 - Ord(Result);
end;

procedure TConvertPiece.Run(APlan: TConvertPlan);
var
  W: PWideChar;
  WLen: Integer;
  C: Cardinal;
  I, L, O, Cap: Integer;
  Used: BOOL;
  Genuine, Ln: Int64;
  Pre: WideChar;

  { AFrom..: W around the character; ALine: line breaks before it. }
  procedure NoteIssue(ABad: Boolean; const ALine: Int64; APos, ALen: Integer);
  const
    cAround = 60;
  var
    N, A, Z: Integer;
    S: string;
  begin
    N := Length(Issues);
    SetString(S, W + APos, ALen);
    if (N > 0) and (Issues[N - 1].Line = ALine) and (Issues[N - 1].Bad = ABad) then
    begin
      if (Length(Issues[N - 1].Chars) < 24) and (Pos(S, Issues[N - 1].Chars) = 0) then
        Issues[N - 1].Chars := Issues[N - 1].Chars + S;
      Exit;
    end;
    if N >= cMaxConvertIssues then Exit;
    A := APos;
    while (A > 0) and (APos - A < cAround) and (W[A - 1] <> #10) and (W[A - 1] <> #13) do Dec(A);
    if (A < APos) and (W[A] >= #$DC00) and (W[A] <= #$DFFF) then Inc(A);
    Z := APos + ALen;
    while (Z < WLen) and (Z - APos < cAround) and (W[Z] <> #10) and (W[Z] <> #13) do Inc(Z);
    if (W[Z - 1] >= #$D800) and (W[Z - 1] <= #$DBFF) then Dec(Z);
    SetLength(Issues, N + 1);
    Issues[N].Line := ALine;
    Issues[N].Bad := ABad;
    Issues[N].Chars := S;
    SetString(Issues[N].Text, W + A, Z - A);
  end;

  { Bad characters became U+FFFD: finds their lines. }
  procedure NoteBadLines;
  var
    I: Integer;
    Ln: Int64;
  begin
    Ln := 0;
    for I := 0 to WLen - 1 do
      if W[I] <= #13 then
      begin
        if (W[I] = #13) or ((W[I] = #10) and not ((I > 0) and (W[I - 1] = #13))) then Inc(Ln);
      end
      else if (W[I] = #$FFFD) or ((W[I] >= #$D800) and (W[I] <= #$DFFF) and
        not ((W[I] <= #$DBFF) and (I + 1 < WLen) and (W[I + 1] >= #$DC00) and (W[I + 1] <= #$DFFF)) and
        not ((W[I] >= #$DC00) and (I > 0) and (W[I - 1] >= #$D800) and (W[I - 1] <= #$DBFF))) then
        NoteIssue(True, Ln, I, 1);
    if (Issues = nil) then
    begin
      SetLength(Issues, 1);
      Issues[0] := Default(TConvertIssue);
      Issues[0].Line := BadAt;
      Issues[0].Bad := True;
    end;
  end;

  procedure NoteBad(const ACount, AAt: Int64);
  begin
    if ACount <= 0 then Exit;
    if Bad = 0 then BadAt := AAt;
    Inc(Bad, ACount);
  end;

  procedure Decode;
  var
    I, U: Integer;
    D: PWideChar;
  begin
    if APlan.SrcKind = elskByte then
    begin
      Need(Wide, Int64(Len) * 2 + 2);
      W := PWideChar(PByte(Wide));
      WLen := MultiByteToWideChar(APlan.SrcCP, MB_ERR_INVALID_CHARS, PAnsiChar(P), Len, W, Len);
      if WLen > 0 then Exit;
      WLen := MultiByteToWideChar(APlan.SrcCP, 0, PAnsiChar(P), Len, W, Len);
      if WLen <= 0 then RaiseLastOSError;
      if APlan.SrcCP = CP_UTF8 then
      begin
        { U+FFFD that the file already had is not an error. }
        Genuine := 0;
        I := 0;
        while I + 2 < Len do
        begin
          if (P[I] = $EF) and (P[I + 1] = $BF) and (P[I + 2] = $BD) then Inc(Genuine);
          Inc(I);
        end;
        for I := 0 to WLen - 1 do
          if W[I] = #$FFFD then
          begin
            Dec(Genuine);
            if (Genuine < 0) or (Bad > 0) then
              NoteBad(1, CountBreaks(PByte(W), I * 2 * Ord(Bad = 0), elskUtf16LE));
          end;
        if Bad = 0 then NoteBad(1, 0);
      end
      else
      begin
        I := 0;
        while I < Len do
        begin
          U := MbcsCharBytes(P + I, Len - I, APlan.SrcCP);
          if (P[I] >= $80) and
            (MultiByteToWideChar(APlan.SrcCP, MB_ERR_INVALID_CHARS, PAnsiChar(P + I), U, nil, 0) = 0) then
            NoteBad(1, CountBreaks(P, I * Ord(Bad = 0), elskByte));
          Inc(I, U);
        end;
        if Bad = 0 then NoteBad(1, 0);
      end;
      Exit;
    end;
    U := APlan.SrcUnit;
    Need(Wide, Int64(Len) div U * 4 + 8);
    W := PWideChar(PByte(Wide));
    D := W;
    if APlan.SrcKind = elskUtf16LE then
    begin
      Move(P^, D^, Len and not 1);
      Inc(D, Len div 2);
    end
    else
    begin
      I := 0;
      while I + U <= Len do
      begin
        C := ReadUnit(P + I, APlan.SrcKind);
        if (U = 4) and ((C > $10FFFF) or ((C >= $D800) and (C <= $DFFF))) then
        begin
          C := $FFFD;
          NoteBad(1, CountBreaks(PByte(W), (PByte(D) - PByte(W)) * Ord(Bad = 0), elskUtf16LE));
        end;
        if C > $FFFF then
        begin
          D^ := WideChar($D800 + ((C - $10000) shr 10));
          Inc(D);
          C := $DC00 + ((C - $10000) and $3FF);
        end;
        D^ := WideChar(C);
        Inc(D);
        Inc(I, U);
      end;
    end;
    WLen := Integer(D - W);
    if U = 2 then
    begin
      I := 0;
      while I < WLen do
      begin
        if (W[I] >= #$D800) and (W[I] <= #$DFFF) then
        begin
          if (W[I] <= #$DBFF) and (I + 1 < WLen) and (W[I + 1] >= #$DC00) and (W[I + 1] <= #$DFFF) then
            Inc(I)
          else
            NoteBad(1, CountBreaks(PByte(W), I * 2 * Ord(Bad = 0), elskUtf16LE));
        end;
        Inc(I);
      end;
    end;
    if (Len mod U) <> 0 then
    begin
      W[WLen] := #$FFFD;
      Inc(WLen);
      NoteBad(1, CountBreaks(PByte(W), WLen * 2 * Ord(Bad = 0), elskUtf16LE));
    end;
  end;

begin
  Breaks := 0;
  Lost := 0;
  Bad := 0;
  LostAt := 0;
  BadAt := 0;
  Crlf := 0;
  Cr := 0;
  Issues := nil;
  Res := P;
  ResLen := Len;
  if Len = 0 then Exit;

  { Same bytes in both encodings, or only the line breaks change. }
  if (not APlan.Encode) or
    ((APlan.SrcKind = elskByte) and (APlan.DstKind = elskByte) and OnlyAscii(P, Len)) then
  begin
    Breaks := CountBreakKinds(P, Len, APlan.SrcKind, Crlf, Cr);
    if (APlan.Eol <> lekUnknown) and (Breaks > 0) then
    begin
      ResLen := CopyWithEol(P, Len, APlan.SrcKind, APlan.Eol, Breaks, Buf);
      Res := PByte(Buf);
    end;
    Exit;
  end;

  Decode;
  if Bad > 0 then NoteBadLines;
  Breaks := CountBreakKinds(PByte(W), WLen * 2, elskUtf16LE, Crlf, Cr);
  if (APlan.Eol <> lekUnknown) and (Breaks > 0) then
  begin
    WLen := CopyWithEol(PByte(W), WLen * 2, elskUtf16LE, APlan.Eol, Breaks, WideEol) div 2;
    W := PWideChar(PByte(WideEol));
  end;

  case APlan.DstKind of
    elskUtf16LE:
      begin
        Res := PByte(W);
        ResLen := WLen * 2;
      end;
    elskUtf16BE:
      begin
        for I := 0 to WLen - 1 do
          PWord(W + I)^ := Swap(PWord(W + I)^);
        Res := PByte(W);
        ResLen := WLen * 2;
      end;
    elskUtf32LE, elskUtf32BE:
      begin
        Need(Buf, Int64(WLen) * 4);
        Res := PByte(Buf);
        O := 0;
        I := 0;
        while I < WLen do
        begin
          C := Ord(W[I]);
          if (C >= $D800) and (C <= $DFFF) then
          begin
            if (C <= $DBFF) and (I + 1 < WLen) and (W[I + 1] >= #$DC00) and (W[I + 1] <= #$DFFF) then
            begin
              C := $10000 + ((C - $D800) shl 10) + (Cardinal(Ord(W[I + 1])) - $DC00);
              Inc(I);
            end
            else
              C := $FFFD;
          end;
          if APlan.DstKind = elskUtf32LE then
            PCardinal(Res + O)^ := C
          else
          begin
            Res[O] := 0;
            Res[O + 1] := Byte(C shr 16);
            Res[O + 2] := Byte(C shr 8);
            Res[O + 3] := Byte(C);
          end;
          Inc(O, 4);
          Inc(I);
        end;
        ResLen := O;
      end;
  else
    if APlan.DstCP = 54936 then L := 4 else if APlan.DstCP = CP_UTF8 then L := 3 else L := 2;
    Need(Buf, Int64(WLen) * L + 4);
    Res := PByte(Buf);
    Cap := Length(Buf);
    if not CodePageTakesFlags(APlan.DstCP) then
      ResLen := WideCharToMultiByte(APlan.DstCP, 0, W, WLen, PAnsiChar(Res), Cap, nil, nil)
    else
    begin
      Used := False;
      ResLen := WideCharToMultiByte(APlan.DstCP, WC_NO_BEST_FIT_CHARS, W, WLen, PAnsiChar(Res),
        Cap, nil, @Used);
      if (ResLen > 0) and Used then
      begin
        { A similar letter is better than "?", but it is a loss too: count both. }
        ResLen := WideCharToMultiByte(APlan.DstCP, 0, W, WLen, PAnsiChar(Res), Cap, nil, nil);
        I := 0;
        Ln := 0;
        Pre := #0;
        while I < WLen do
        begin
          if W[I] <= #127 then
          begin
            if (W[I] = #13) or ((W[I] = #10) and (Pre <> #13)) then Inc(Ln);
            Pre := W[I];
            Inc(I);
            Continue;
          end;
          Pre := #0;
          L := 1;
          if (W[I] >= #$D800) and (W[I] <= #$DBFF) and (I + 1 < WLen) then L := 2;
          if not APlan.Exists(W + I, L) then
          begin
            if Lost = 0 then LostAt := Ln;
            Inc(Lost);
            NoteIssue(False, Ln, I, L);
          end;
          Inc(I, L);
        end;
      end;
    end;
    if ResLen <= 0 then RaiseLastOSError;
  end;
end;

{ Largest cut <= AWant that splits neither a character nor a CR LF. The bytes after AWant (at
  least 4) are in the buffer. AFrom is a character boundary. }
function SafeCut(P: PByte; AFrom, AWant: Integer; APlan: TConvertPlan): Integer;
var
  U, K: Integer;
begin
  U := APlan.SrcUnit;
  Result := AWant - (AWant - AFrom) mod U;
  if U = 2 then
  begin
    if (Result - 2 >= AFrom) and
      (ReadUnit(P + Result - 2, APlan.SrcKind) and $FC00 = $D800) then Dec(Result, 2);
  end
  else if U = 1 then
  begin
    if APlan.SrcCP = CP_UTF8 then
    begin
      K := Result;
      while (K > AFrom) and (K > Result - 4) and ((P[K] and $C0) = $80) do Dec(K);
      { Four trail bytes in a row are not UTF-8: any cut serves. }
      if (P[K] and $C0) <> $80 then Result := K;
    end
    else if APlan.SrcMbcs then
      Dec(Result, MbcsTrailingBytes(P + AFrom, Result - AFrom, APlan.SrcCP));
  end;
  if (Result - U >= AFrom) and (ReadUnit(P + Result - U, APlan.SrcKind) = 13) and
    (ReadUnit(P + Result, APlan.SrcKind) = 10) then Dec(Result, U);
end;

function ByteCodePage(const AEnc: string): UINT;
begin
  if IsUtf8Encoding(AEnc) then Exit(CP_UTF8);
  if (not TryGetCodePageFromEncoding(AEnc, Result)) or (Result = CP_ACP) then Result := GetACP;
  if not IsValidCodePage(Result) then
    raise EConvertError.CreateFmt('%s: %s', [AEnc, SysErrorMessage(ERROR_INVALID_PARAMETER)]);
end;

function ConvertedSizeLimit(const ASize: Int64; const ASrcEnc, ADstEnc: string;
  AEol: TLineEndingKind): Int64;
var
  U, D: Integer;
begin
  U := EncodedLineUnitBytes(EncodedLineScanKindOf(ASrcEnc));
  Result := ASize;
  if (ADstEnc <> '') and not SameTextEncodingFamily(ASrcEnc, ADstEnc) then
  begin
    { Typical text, not the absolute limit: 3 bytes for each ASCII letter never happens. }
    D := EncodedLineUnitBytes(EncodedLineScanKindOf(ADstEnc));
    if D > U then
      Result := ASize * D div U
    else if (D = 1) and (U = 1) and IsUtf8Encoding(ADstEnc) then
      Result := ASize + ASize div 2
    else if (D = 1) and (U = 2) then
      Result := ASize + ASize div 2;
  end
  else if AEol = lekWindows then
    Result := ASize + ASize div 16;
end;

procedure RunPieces(const APieces: TArray<TConvertPiece>; ACount: Integer; APlan: TConvertPlan);
begin
  if ACount = 1 then
    APieces[0].Run(APlan)
  else if ACount > 1 then
    TParallel.For(0, ACount - 1,
      procedure(K: Integer)
      begin
        APieces[K].Run(APlan);
      end);
end;

function ConvertTextFile(const ASrcPath, ADstPath, ASrcEnc, ADstEnc: string;
  AEol: TLineEndingKind; out AStats: TConvertStats; out AError: string;
  const AProgress: TConvertProgress; const ACancel: TConvertCancel): Boolean;
const
  cPiece = 2 * 1024 * 1024;
  cMaxPieces = 16;
var
  Plan: TConvertPlan;
  Src, Dst: TFileStream;
  Pieces: TArray<TConvertPiece>;
  Buf: TBytes;
  Bom: RawByteString;
  Total, Done, LinesBefore: Int64;
  Have, Got, Limit, From, Cut, Count, I, K, Used: Integer;
  Eof: Boolean;
  SrcEnc, DstEnc: string;

begin
  Result := False;
  AError := '';
  AStats := Default(TConvertStats);
  if AEol = lekMixed then AEol := lekUnknown;
  SrcEnc := Trim(ASrcEnc);
  if SrcEnc = '' then SrcEnc := 'ANSI';
  DstEnc := Trim(ADstEnc);
  Plan := TConvertPlan.Create;
  try
    try
      Plan.SrcKind := EncodedLineScanKindOf(SrcEnc);
      Plan.SrcUnit := EncodedLineUnitBytes(Plan.SrcKind);
      if Plan.SrcKind = elskByte then
      begin
        Plan.SrcCP := ByteCodePage(SrcEnc);
        Plan.SrcMbcs := Plan.SrcCP <> CP_UTF8;
      end;
      Plan.Eol := AEol;
      Plan.Encode := DstEnc <> '';
      if Plan.Encode then
      begin
        Plan.DstKind := EncodedLineScanKindOf(DstEnc);
        if Plan.DstKind = elskByte then Plan.DstCP := ByteCodePage(DstEnc);
        if (Plan.DstKind = Plan.SrcKind) and
          ((Plan.SrcKind <> elskByte) or (Plan.SrcCP = Plan.DstCP)) then
          Plan.Encode := False;         { only the BOM may change }
      end;

      Src := TFileStream.Create(ASrcPath, fmOpenRead or fmShareDenyWrite);
      try
        Dst := nil;
        if ADstPath <> '' then Dst := TFileStream.Create(ADstPath, fmCreate);
        try
          Total := Src.Size;
          Bom := FileBomBytes(ASrcPath);
          { FF FE and FE FF are letters in a code page: skip them only in UTF-16/32. }
          if (Plan.SrcKind = elskByte) and (Length(Bom) <> 3) then Bom := '';
          Src.Position := Length(Bom);
          Done := Length(Bom);
          if DstEnc <> '' then
          begin
            AStats.Changed := Bom <> EncodingBomBytes(DstEnc);
            Bom := EncodingBomBytes(DstEnc);
          end;
          AStats.BytesOut := Length(Bom);
          if (Bom <> '') and (Dst <> nil) then Dst.WriteBuffer(Bom[1], Length(Bom));

          SetLength(Pieces, EnsureRange(TThread.ProcessorCount, 1, cMaxPieces));
          Limit := Length(Pieces) * cPiece;
          if Total < Limit then Limit := Max(4096, Integer(Total));
          SetLength(Buf, Limit + 16);
          Have := 0;
          LinesBefore := 0;
          repeat
            if Assigned(ACancel) and ACancel() then
            begin
              AStats.Cancelled := True;
              Exit;
            end;
            Eof := False;
            while Have < Limit + 8 do
            begin
              Got := Src.Read(Buf[Have], Limit + 8 - Have);
              if Got <= 0 then
              begin
                Eof := True;
                Break;
              end;
              Inc(Have, Got);
            end;
            { The last 8 bytes wait for the next block, so a cut always sees what follows. }
            if Eof then Used := Have else Used := SafeCut(PByte(Buf), 0, Have - 8, Plan);
            if Used = 0 then
            begin
              if Eof then Break;
              Used := Have - 8;
            end;
            Count := 0;
            From := 0;
            while From < Used do
            begin
              Cut := Used;
              if (Count < High(Pieces)) and (Used - From > cPiece + 16) then
              begin
                Cut := SafeCut(PByte(Buf), From, From + cPiece, Plan);
                if Cut <= From then Cut := From + cPiece;
              end;
              Pieces[Count].P := PByte(Buf) + From;
              Pieces[Count].Len := Cut - From;
              Inc(Count);
              From := Cut;
            end;
            RunPieces(Pieces, Count, Plan);
            for I := 0 to Count - 1 do
            begin
              if (Pieces[I].ResLen > 0) and (Dst <> nil) then
                Dst.WriteBuffer(Pieces[I].Res^, Pieces[I].ResLen);
              Inc(AStats.BytesOut, Pieces[I].ResLen);
              if not AStats.Changed then
                AStats.Changed := (Pieces[I].ResLen <> Pieces[I].Len) or
                  ((Pieces[I].Res <> Pieces[I].P) and
                   not CompareMem(Pieces[I].Res, Pieces[I].P, Pieces[I].Len));
              Inc(AStats.Crlf, Pieces[I].Crlf);
              Inc(AStats.Cr, Pieces[I].Cr - Pieces[I].Crlf);
              Inc(AStats.Lf, Pieces[I].Breaks - Pieces[I].Cr);
              for K := 0 to High(Pieces[I].Issues) do
              begin
                if Length(AStats.Issues) >= cMaxConvertIssues then Break;
                Pieces[I].Issues[K].Line := LinesBefore + Pieces[I].Issues[K].Line + 1;
                AStats.Issues := AStats.Issues + [Pieces[I].Issues[K]];
              end;
              if (AStats.Lost = 0) and (Pieces[I].Lost > 0) then
                AStats.FirstLostLine := LinesBefore + Pieces[I].LostAt + 1;
              if (AStats.Bad = 0) and (Pieces[I].Bad > 0) then
                AStats.FirstBadLine := LinesBefore + Pieces[I].BadAt + 1;
              Inc(AStats.Lost, Pieces[I].Lost);
              Inc(AStats.Bad, Pieces[I].Bad);
              Inc(LinesBefore, Pieces[I].Breaks);
            end;
            Inc(Done, Used);
            Dec(Have, Used);
            if Have > 0 then Move(Buf[Used], Buf[0], Have);
            if Assigned(AProgress) and (Total > 0) then AProgress(Done, Total);
          until Eof;
          { The original is replaced next: the new data must be on the disk by then. }
          if (Dst <> nil) and not FlushFileBuffers(Dst.Handle) then RaiseLastOSError;
          AStats.BytesIn := Total;
          Result := True;
        finally
          Dst.Free;
        end;
      finally
        Src.Free;
      end;
    except
      on E: EAggregateException do
      begin
        AError := UserErrorText(E, 'FileFormatConvert');
        if E.Count > 0 then AError := UserErrorText(E.InnerExceptions[0], 'FileFormatConvert');
        Result := False;
      end;
      on E: Exception do
      begin
        AError := UserErrorText(E, 'FileFormatConvert');
        Result := False;
      end;
    end;
  finally
    Plan.Free;
    if (not Result) and (ADstPath <> '') then SysUtils.DeleteFile(ADstPath);
  end;
end;

function ConvertTextFileLineEndings(const ASrcPath, ADstPath: string;
  ATarget: TLineEndingKind; const AEncoding: string; out AError: string): Boolean;
var
  Stats: TConvertStats;
begin
  if not (ATarget in [lekWindows, lekUnix, lekMac]) then ATarget := lekWindows;
  Result := ConvertTextFile(ASrcPath, ADstPath, AEncoding, '', ATarget, Stats, AError);
end;

function ConvertTextFileEncoding(const ASrcPath, ADstPath: string;
  const ASrcEnc, ADstEnc: string; out AError: string): Boolean;
var
  Stats: TConvertStats;
  Dst: string;
begin
  Dst := Trim(ADstEnc);
  if Dst = '' then Dst := 'ANSI';
  Result := ConvertTextFile(ASrcPath, ADstPath, ASrcEnc, Dst, lekUnknown, Stats, AError);
end;

function FirstCharNotInEncoding(const S, Enc: string): string;
var
  CP: UINT;
  I, L: Integer;
  Used: BOOL;
  B: array[0..7] of AnsiChar;
begin
  Result := '';
  if IsAsciiOnlyText(S) or IsUnicodeFileEncoding(Enc) then Exit;
  if (not TryGetCodePageFromEncoding(Enc, CP)) or (CP = CP_ACP) then CP := GetACP;
  if not CodePageTakesFlags(CP) then Exit;
  I := 1;
  while I <= Length(S) do
  begin
    L := 1;
    if (S[I] >= #$D800) and (S[I] <= #$DBFF) and (I < Length(S)) then L := 2;
    if S[I] > #127 then
    begin
      Used := False;
      if (WideCharToMultiByte(CP, WC_NO_BEST_FIT_CHARS, PChar(S) + I - 1, L, @B[0], SizeOf(B),
        nil, @Used) = 0) or Used then Exit(Copy(S, I, L));
    end;
    Inc(I, L);
  end;
end;

function SameEncodingChoice(const A, B: string): Boolean;
var
  CA, CB: UINT;
begin
  if IsUnicodeFileEncoding(A) or IsUnicodeFileEncoding(B) then
    Exit(SameTextEncodingFamily(A, B) and
      ((not IsUtf8Encoding(A)) or (EncodingWantsBom(A) = EncodingWantsBom(B))));
  if TryGetCodePageFromEncoding(A, CA) and TryGetCodePageFromEncoding(B, CB) then
    Result := CA = CB
  else
    Result := SameText(Trim(A), Trim(B));
end;

function AnsiDisplayCaption: string;
begin
  if GetACP = CP_UTF8 then
    Result := 'ANSI (UTF-8)'
  else
    Result := Format('ANSI (Windows-%d)', [GetACP]);
end;

end.
