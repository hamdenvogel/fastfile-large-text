unit uTextEncoding;

{
  Texto Unicode no FastFile (Delphi 10.4: string = UTF-16).
  Disco continua em octetos; toda operacao de utilizador (ver, procurar,
  filtrar, substituir, editar) passa por FileBytes <-> WideString no encoding
  do ficheiro — nunca por truncagem silenciosa CP_ACP.
}

interface

uses
  uPosBMH,
  Windows, SysUtils, Classes;

function Utf8AnsiToWideString(const Utf8: AnsiString): WideString;
function WideStringToAnsiACP(const W: WideString): AnsiString;

function DisplayTextFromFileBytes(const Raw: AnsiString; const DisplayEncoding: string): string;
function DisplayStringToFileBytes(const S: string; const DisplayEncoding: string): AnsiString;

{ Alias explicitos: texto Unicode da UI <-> octetos do ficheiro. }
function FileBytesToUnicodeText(const Raw: AnsiString; const Enc: string): string;
function UnicodeTextToFileBytes(const S: string; const Enc: string): AnsiString;
function FileBytesToWideString(const Raw: AnsiString; const Enc: string): WideString;
function WideStringToFileBytes(const W: WideString; const Enc: string): AnsiString;
{ UTF-16 line split on the byte 0A: drops the BOM, the 00 left from the line break
  (LE: leading, BE: trailing) and the CR unit. AHadCR tells whether the break was CR LF.
  Other encodings: returned unchanged, AHadCR = False. }
function Utf16LineBytes(const Raw: AnsiString; const Enc: string; out AHadCR: Boolean): AnsiString;
{ CR LF or LF in the given UTF-16 byte order. }
function Utf16LineBreakBytes(const Enc: string; ACR: Boolean): AnsiString;
{ EOL octets to append when rewriting a UTF-16 file (Windows / Unix / Mac). }
function Utf16OutputEolBytes(const Enc: string; AWindowsCRLF: Boolean;
  AMacCR: Boolean = False): AnsiString;
{ EOL for any detected encoding (byte / UTF-16 / UTF-32). }
function EncodedOutputEolBytes(const Enc: string; AWindowsCRLF: Boolean;
  AMacCR: Boolean = False): AnsiString;
type
  { How line terminators / word units are laid out on disk. }
  TEncodedLineScanKind = (
    elskByte,     { ANSI / UTF-8 / SBCS: one Term byte }
    elskUtf16LE,  { Term,00 on even offset }
    elskUtf16BE,  { 00,Term with Term on odd offset }
    elskUtf32LE,  { Term,00,00,00 on offset mod 4 = 0 }
    elskUtf32BE   { 00,00,00,Term with Term on offset mod 4 = 3 }
  );

function EncodedLineScanKindOf(const Enc: string): TEncodedLineScanKind;
function EncodedLineUnitBytes(AKind: TEncodedLineScanKind): Integer;
{ Line-terminator test for byte scanners. ATerm = 10 (LF) or 13 (CR/Mac).
  Returns False when the unit is incomplete in the current buffer. }
function IsEncodedLineTermAt(ABase: PByte; ARel: Integer; AFileOfs: Int64;
  AAvail: Integer; AKind: TEncodedLineScanKind; ATerm: Byte;
  out ATermLen: Integer): Boolean;
{ 1-based start offset of the line that follows a terminator at 0-based ATermPos0. }
function EncodedNextLineStart1Based(ATermPos0: Int64; ATermLen: Integer): Int64;
{ Whole-word: True if the code unit before/after a match is a "word" character.
  APos0 = 0-based file/buffer offset of the first byte of the unit to test. }
function IsEncodedWordUnitAt(ABase: PByte; APos0: Integer; AAvail: Integer;
  AKind: TEncodedLineScanKind): Boolean;
{ Wide LE terminator started at buffer end but trailing 00.. not in this view. }
function IsEncodedPartialTermAtEnd(ABase: PByte; ARel, AAvail: Integer;
  AFileOfs: Int64; AKind: TEncodedLineScanKind; ATerm: Byte;
  AMoreFileFollows: Boolean): Boolean;

function ResolveTextEncoding(const AFileName: string; const AHint: string = ''): string;
function IsUtf8Encoding(const Enc: string): Boolean;
function IsUtf16LEEncoding(const Enc: string): Boolean;
function IsUtf16BEEncoding(const Enc: string): Boolean;
function IsUtf32LEEncoding(const Enc: string): Boolean;
function IsUtf32BEEncoding(const Enc: string): Boolean;
function IsUnicodeFileEncoding(const Enc: string): Boolean;
{ Mesma família (UTF-16 LE, UTF-8, ANSI, …), ignorando sufixos BOM / "no BOM". }
function SameTextEncodingFamily(const A, B: string): Boolean;
{ Explicit Windows / ISO / OEM code page (e.g. CP1252, Windows-1250, ISO-8859-1). }
function TryGetCodePageFromEncoding(const Enc: string; out CodePage: UINT): Boolean;
function IsCodePageEncoding(const Enc: string): Boolean;
function NormalizeCodePageEncodingId(CodePage: UINT): string;
function CodePageBytesToWideString(const Raw: AnsiString; CodePage: UINT): WideString;
function WideStringToCodePageBytes(const W: WideString; CodePage: UINT): AnsiString;
{ Bytes at the end of Buf that start a character cut by the block (0 for SBCS). Buf must start on
  a character boundary. Trail bytes overlap lead bytes in DBCS / GB18030, so the end alone cannot
  tell: the walk goes forward from the last byte that is never a trail byte. }
function MbcsIncompleteTrailingBytes(const Buf: AnsiString; CodePage: UINT): Integer;
function MbcsTrailingBytes(P: PByte; N: NativeInt; CodePage: UINT): Integer;
{ Bytes of the character at P, never more than AAvail; 1 when it is not a lead byte. }
function MbcsCharBytes(P: PByte; AAvail: NativeInt; CodePage: UINT): Integer;
{ BOM found at the start of the file ('' = none). }
function FileBomBytes(const AFileName: string): RawByteString;
{ BOM a new file in this encoding starts with ('' for UTF-8 without BOM and code pages). }
function EncodingBomBytes(const Enc: string): RawByteString;
{ Encoding chosen by the user for a file whose bytes cannot tell it: empty, ASCII only, or a code
  page. Lasts for the session. The bytes win when they are clearly Unicode. }
procedure DeclareFileEncoding(const AFileName, Enc: string);
{ Encoding for existing files that have only ASCII ('' = ANSI, as always). }
procedure SetAsciiFilesEncoding(const Enc: string);
function IsAsciiOnlyText(const S: string): Boolean;
{ True se ignore-case precisa de comparar em Unicode (needle nao-ASCII + UTF). }
function EncodingNeedsWideCompare(const Enc, Needle: string): Boolean;

function UnicodeUpperCaseW(const S: string): string;
function UnicodeContainsText(const Haystack, Needle: string; ACaseSensitive: Boolean): Boolean;
function UnicodeStartsWithText(const Haystack, Needle: string; ACaseSensitive: Boolean): Boolean;
function UnicodeLineMatches(const LineRaw: AnsiString; const Needle, Enc: string;
  ACaseSensitive, APrefix: Boolean): Boolean;

procedure ClipboardSetUnicodeText(const W: WideString);
function IsProbablyUtf8(const S: AnsiString): Boolean;
function Utf8HeuristicToDisplayString(const S: string): string;
function RawBytesToDisplayString(const Raw: AnsiString): string;
function DetectTextEncodingFromBytes(const Sample: AnsiString): string;
function DetectTextFileEncoding(const AFileName: string): string;

implementation

uses
  Forms, SyncObjs, Generics.Collections,
  ClipBrd;

var
  GDeclaredLock: TCriticalSection;
  GDeclared: TDictionary<string, string>;
  GAsciiFilesEnc: string;

function EncUpper(const Enc: string): string;
begin
  Result := UpperCase(Trim(Enc));
end;

function IsUtf8Encoding(const Enc: string): Boolean;
var
  U: string;
begin
  U := EncUpper(Enc);
  Result := (PosBMH('UTF-8', U) > 0) or (PosBMH('UTF8', U) > 0);
end;

function IsUtf16LEEncoding(const Enc: string): Boolean;
var
  U: string;
begin
  U := EncUpper(Enc);
  Result := (PosBMH('UTF-16', U) > 0) and (PosBMH('BE', U) = 0) and (PosBMH('UTF-32', U) = 0);
end;

function IsUtf16BEEncoding(const Enc: string): Boolean;
var
  U: string;
begin
  U := EncUpper(Enc);
  Result := (PosBMH('UTF-16 BE', U) > 0) or (PosBMH('UTF16 BE', U) > 0);
end;

function IsUtf32LEEncoding(const Enc: string): Boolean;
var
  U: string;
begin
  U := EncUpper(Enc);
  Result := (PosBMH('UTF-32', U) > 0) and (PosBMH('BE', U) = 0);
end;

function IsUtf32BEEncoding(const Enc: string): Boolean;
var
  U: string;
begin
  U := EncUpper(Enc);
  Result := (PosBMH('UTF-32 BE', U) > 0) or (PosBMH('UTF32 BE', U) > 0);
end;

function IsUnicodeFileEncoding(const Enc: string): Boolean;
begin
  Result := IsUtf8Encoding(Enc) or IsUtf16LEEncoding(Enc) or IsUtf16BEEncoding(Enc) or
    IsUtf32LEEncoding(Enc) or IsUtf32BEEncoding(Enc);
end;

function SameTextEncodingFamily(const A, B: string): Boolean;
begin
  if IsUtf16BEEncoding(A) or IsUtf16BEEncoding(B) then
    Result := IsUtf16BEEncoding(A) and IsUtf16BEEncoding(B)
  else if IsUtf16LEEncoding(A) or IsUtf16LEEncoding(B) then
    Result := IsUtf16LEEncoding(A) and IsUtf16LEEncoding(B)
  else if IsUtf32BEEncoding(A) or IsUtf32BEEncoding(B) then
    Result := IsUtf32BEEncoding(A) and IsUtf32BEEncoding(B)
  else if IsUtf32LEEncoding(A) or IsUtf32LEEncoding(B) then
    Result := IsUtf32LEEncoding(A) and IsUtf32LEEncoding(B)
  else if IsUtf8Encoding(A) or IsUtf8Encoding(B) then
    Result := IsUtf8Encoding(A) and IsUtf8Encoding(B)
  else
    Result := SameText(Trim(A), Trim(B));
end;

function NormalizeCodePageEncodingId(CodePage: UINT): string;
begin
  if CodePage = 0 then
    Result := 'ANSI'
  else
    Result := 'CP' + IntToStr(CodePage);
end;

function TryGetCodePageFromEncoding(const Enc: string; out CodePage: UINT): Boolean;
var
  U, Digits: string;
  I: Integer;
  N: Integer;
begin
  Result := False;
  CodePage := 0;
  U := EncUpper(Enc);
  if (U = '') or (U = 'ANSI') or (U = 'SYSTEM') or (U = 'ACP') then
  begin
    CodePage := CP_ACP;
    Result := True;
    Exit;
  end;
  if IsUnicodeFileEncoding(U) then Exit;

  { CP1252 / CP-1252 / WINDOWS-1252 / WIN1252 }
  if (Copy(U, 1, 2) = 'CP') then
  begin
    Digits := '';
    I := 3;
    if (I <= Length(U)) and (U[I] = '-') then Inc(I);
    while (I <= Length(U)) and (U[I] >= '0') and (U[I] <= '9') do
    begin
      Digits := Digits + U[I];
      Inc(I);
    end;
    if Digits <> '' then
    begin
      N := StrToIntDef(Digits, -1);
      if (N > 0) and (N <> Integer(CP_UTF8)) then
      begin
        CodePage := UINT(N);
        Result := True;
        Exit;
      end;
    end;
  end;

  if PosBMH('WINDOWS-', U) = 1 then
  begin
    N := StrToIntDef(Copy(U, 9, MaxInt), -1);
    if N > 0 then
    begin
      CodePage := UINT(N);
      Result := True;
      Exit;
    end;
  end;
  if PosBMH('WIN', U) = 1 then
  begin
    Digits := '';
    I := 4;
    while (I <= Length(U)) and (not ((U[I] >= '0') and (U[I] <= '9'))) do Inc(I);
    while (I <= Length(U)) and (U[I] >= '0') and (U[I] <= '9') do
    begin
      Digits := Digits + U[I];
      Inc(I);
    end;
    if Digits <> '' then
    begin
      N := StrToIntDef(Digits, -1);
      if N > 0 then
      begin
        CodePage := UINT(N);
        Result := True;
        Exit;
      end;
    end;
  end;

  { ISO-8859-n }
  if PosBMH('ISO-8859-', U) > 0 then
  begin
    I := PosBMH('ISO-8859-', U) + Length('ISO-8859-');
    Digits := '';
    while (I <= Length(U)) and (U[I] >= '0') and (U[I] <= '9') do
    begin
      Digits := Digits + U[I];
      Inc(I);
    end;
    case StrToIntDef(Digits, -1) of
      1: begin CodePage := 28591; Result := True; end;
      2: begin CodePage := 28592; Result := True; end;
      3: begin CodePage := 28593; Result := True; end;
      4: begin CodePage := 28594; Result := True; end;
      5: begin CodePage := 28595; Result := True; end;
      6: begin CodePage := 28596; Result := True; end;
      7: begin CodePage := 28597; Result := True; end;
      8: begin CodePage := 28598; Result := True; end;
      9: begin CodePage := 28599; Result := True; end;
      13: begin CodePage := 28603; Result := True; end;
      15: begin CodePage := 28605; Result := True; end;
    end;
    if Result then Exit;
  end;

  if (PosBMH('KOI8-R', U) > 0) or (U = 'KOI8R') then
  begin CodePage := 20866; Result := True; Exit; end;
  if (PosBMH('KOI8-U', U) > 0) or (U = 'KOI8U') then
  begin CodePage := 21866; Result := True; Exit; end;
  if (PosBMH('SHIFT-JIS', U) > 0) or (PosBMH('SHIFT_JIS', U) > 0) or
     (PosBMH('SJIS', U) > 0) then
  begin CodePage := 932; Result := True; Exit; end;
  if (PosBMH('GB18030', U) > 0) then
  begin CodePage := 54936; Result := True; Exit; end;
  if (PosBMH('GBK', U) > 0) or (PosBMH('GB2312', U) > 0) then
  begin CodePage := 936; Result := True; Exit; end;
  if (PosBMH('BIG5', U) > 0) or (PosBMH('BIG-5', U) > 0) then
  begin CodePage := 950; Result := True; Exit; end;
  if (PosBMH('EUC-KR', U) > 0) or (PosBMH('EUCKR', U) > 0) then
  begin CodePage := 949; Result := True; Exit; end;
  if (PosBMH('OEM-US', U) > 0) or (PosBMH('CP437', U) > 0) or (U = 'IBM437') then
  begin CodePage := 437; Result := True; Exit; end;
  if (PosBMH('OEM 850', U) > 0) or (PosBMH('OEM-850', U) > 0) or
     (PosBMH('CP850', U) > 0) or (U = 'IBM850') then
  begin CodePage := 850; Result := True; Exit; end;
  if (PosBMH('OEM 866', U) > 0) or (PosBMH('OEM-866', U) > 0) or
     (PosBMH('CP866', U) > 0) or (U = 'IBM866') then
  begin CodePage := 866; Result := True; Exit; end;
  if (PosBMH('OEM 852', U) > 0) or (PosBMH('CP852', U) > 0) then
  begin CodePage := 852; Result := True; Exit; end;
  if (PosBMH('MACINTOSH', U) > 0) or (PosBMH('MAC ROMAN', U) > 0) or
     (PosBMH('MAC-ROMAN', U) > 0) then
  begin CodePage := 10000; Result := True; Exit; end;
end;

function IsCodePageEncoding(const Enc: string): Boolean;
var
  CP: UINT;
begin
  Result := TryGetCodePageFromEncoding(Enc, CP);
end;

function CodePageBytesToWideString(const Raw: AnsiString; CodePage: UINT): WideString;
var
  Len: Integer;
  CP: UINT;
begin
  Result := '';
  if Raw = '' then Exit;
  CP := CodePage;
  if CP = 0 then CP := CP_ACP;
  Len := MultiByteToWideChar(CP, 0, PAnsiChar(Raw), Length(Raw), nil, 0);
  if Len <= 0 then
  begin
    if CP = CP_ACP then
      Result := WideString(string(Raw));
    Exit;
  end;
  SetLength(Result, Len);
  MultiByteToWideChar(CP, 0, PAnsiChar(Raw), Length(Raw), PWideChar(Result), Len);
end;

function WideStringToCodePageBytes(const W: WideString; CodePage: UINT): AnsiString;
var
  Len: Integer;
  CP: UINT;
begin
  Result := '';
  if W = '' then Exit;
  CP := CodePage;
  if CP = 0 then CP := CP_ACP;
  Len := WideCharToMultiByte(CP, 0, PWideChar(W), Length(W), nil, 0, nil, nil);
  if Len <= 0 then Exit;
  SetLength(Result, Len);
  WideCharToMultiByte(CP, 0, PWideChar(W), Length(W), PAnsiChar(Result), Len, nil, nil);
end;

function MbcsCharBytes(P: PByte; AAvail: NativeInt; CodePage: UINT): Integer;
begin
  Result := 1;
  if (AAvail < 2) or (P^ < $80) then Exit;
  if CodePage = 54936 then
  begin
    if (P^ < $81) or (P^ > $FE) then Exit;
    if (P[1] >= $30) and (P[1] <= $39) then
      Result := 4
    else
      Result := 2;
  end
  else if IsDBCSLeadByteEx(CodePage, P^) then
    Result := 2;
  if Result > AAvail then Result := Integer(AAvail);
end;

function MbcsTrailingBytes(P: PByte; N: NativeInt; CodePage: UINT): Integer;
var
  CP: UINT;
  Info: TCPInfo;
  I: NativeInt;
  L: Integer;
  Lead: array[Byte] of Boolean;
  B: Integer;
begin
  Result := 0;
  if N <= 0 then Exit;
  CP := CodePage;
  if CP = CP_ACP then CP := GetACP;
  if CP = CP_UTF8 then Exit;
  if (CP <> 54936) and ((not GetCPInfo(CP, Info)) or (Info.MaxCharSize < 2)) then Exit;
  { 30..39 is a trail byte only in GB18030; below 30 never is, in any of them. }
  I := N;
  while (I > 0) and (P[I - 1] >= $30) do Dec(I);
  for B := 0 to 255 do
    if CP = 54936 then
      Lead[B] := (B >= $81) and (B <= $FE)
    else
      Lead[B] := IsDBCSLeadByteEx(CP, Byte(B));
  while I < N do
  begin
    L := 1;
    if Lead[P[I]] then
    begin
      L := 2;
      if I + 1 >= N then Exit(1);
      if (CP = 54936) and (P[I + 1] >= $30) and (P[I + 1] <= $39) then L := 4;
    end;
    if I + L > N then Exit(Integer(N - I));
    Inc(I, L);
  end;
end;

function MbcsIncompleteTrailingBytes(const Buf: AnsiString; CodePage: UINT): Integer;
begin
  Result := MbcsTrailingBytes(PByte(PAnsiChar(Buf)), Length(Buf), CodePage);
end;

function EncodingBomBytes(const Enc: string): RawByteString;

  { Byte by byte: a literal would pass through the code page of this Windows. }
  procedure Put(const B: array of Byte);
  begin
    SetLength(Result, Length(B));
    Move(B[0], Result[1], Length(B));
  end;

begin
  Result := '';
  if IsUtf8Encoding(Enc) then
  begin
    if (PosBMH('BOM', EncUpper(Enc)) > 0) and (PosBMH('NO BOM', EncUpper(Enc)) = 0) then
      Put([$EF, $BB, $BF]);
  end
  else if IsUtf32BEEncoding(Enc) then
    Put([$00, $00, $FE, $FF])
  else if IsUtf32LEEncoding(Enc) then
    Put([$FF, $FE, $00, $00])
  else if IsUtf16BEEncoding(Enc) then
    Put([$FE, $FF])
  else if IsUtf16LEEncoding(Enc) then
    Put([$FF, $FE]);
end;

function FileBomBytes(const AFileName: string): RawByteString;
var
  F: TFileStream;
  B: array[0..3] of Byte;
  N: Integer;
begin
  Result := '';
  if not FileExists(AFileName) then Exit;
  F := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    N := F.Read(B, 4);
  finally
    F.Free;
  end;
  if (N >= 3) and (B[0] = $EF) and (B[1] = $BB) and (B[2] = $BF) then
    N := 3
  else if (N = 4) and (((B[0] = $FF) and (B[1] = $FE) and (B[2] = 0) and (B[3] = 0)) or
    ((B[0] = 0) and (B[1] = 0) and (B[2] = $FE) and (B[3] = $FF))) then
    N := 4
  else if (N >= 2) and (((B[0] = $FF) and (B[1] = $FE)) or ((B[0] = $FE) and (B[1] = $FF))) then
    N := 2
  else
    Exit;
  SetString(Result, PAnsiChar(@B[0]), N);
end;

function DeclaredKey(const AFileName: string): string;
begin
  Result := AnsiUpperCase(ExpandFileName(AFileName));
end;

procedure DeclareFileEncoding(const AFileName, Enc: string);
begin
  if AFileName = '' then Exit;
  GDeclaredLock.Enter;
  try
    { UTF-16/32 start with a BOM: the file itself tells. }
    if (Enc = '') or (EncodedLineScanKindOf(Enc) <> elskByte) or (EncodingBomBytes(Enc) <> '') then
      GDeclared.Remove(DeclaredKey(AFileName))
    else
      GDeclared.AddOrSetValue(DeclaredKey(AFileName), Enc);
  finally
    GDeclaredLock.Leave;
  end;
end;

procedure SetAsciiFilesEncoding(const Enc: string);
begin
  GDeclaredLock.Enter;
  try
    if (Enc = '') or (EncodedLineScanKindOf(Enc) <> elskByte) then
      GAsciiFilesEnc := ''
    else if IsUtf8Encoding(Enc) then
      GAsciiFilesEnc := 'UTF-8 (no BOM)'
    else
      GAsciiFilesEnc := Enc;
  finally
    GDeclaredLock.Leave;
  end;
end;

{ The bytes only say "ANSI": what the user chose for this file or for ASCII files. }
function EncodingWhenBytesCannotTell(const AFileName: string; AAsciiOnly: Boolean): string;
begin
  GDeclaredLock.Enter;
  try
    if GDeclared.TryGetValue(DeclaredKey(AFileName), Result) then
    begin
      { High bytes that are not UTF-8 deny a declared UTF-8, but not a code page. }
      if (not AAsciiOnly) and IsUtf8Encoding(Result) then Result := '';
    end
    else if AAsciiOnly then
      Result := GAsciiFilesEnc
    else
      Result := '';
  finally
    GDeclaredLock.Leave;
  end;
  if Result = '' then Result := 'ANSI';
end;

function IsAsciiOnlyText(const S: string): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(S) do
    if Ord(S[I]) > 127 then
    begin
      Result := False;
      Exit;
    end;
end;

function EncodingNeedsWideCompare(const Enc, Needle: string): Boolean;
begin
  Result := (not IsAsciiOnlyText(Needle)) and
    (IsUnicodeFileEncoding(Enc) or IsCodePageEncoding(Enc));
end;

function ResolveTextEncoding(const AFileName: string; const AHint: string): string;
begin
  Result := Trim(AHint);
  if Result = '' then
    Result := DetectTextFileEncoding(AFileName);
  if Result = '' then
    Result := 'ANSI';
end;

function Utf8AnsiToWideString(const Utf8: AnsiString): WideString;
var
  Len: Integer;
begin
  Result := '';
  if Utf8 = '' then Exit;
  Len := MultiByteToWideChar(CP_UTF8, 0, PAnsiChar(Utf8), Length(Utf8), nil, 0);
  if Len <= 0 then Exit;
  SetLength(Result, Len);
  MultiByteToWideChar(CP_UTF8, 0, PAnsiChar(Utf8), Length(Utf8), PWideChar(Result), Len);
end;

function WideStringToAnsiACP(const W: WideString): AnsiString;
var
  Len: Integer;
begin
  Result := '';
  if W = '' then Exit;
  Len := WideCharToMultiByte(CP_ACP, 0, PWideChar(W), Length(W), nil, 0, nil, nil);
  if Len <= 0 then Exit;
  SetLength(Result, Len);
  WideCharToMultiByte(CP_ACP, 0, PWideChar(W), Length(W), PAnsiChar(Result), Len, nil, nil);
end;

function WideStringToUtf8Bytes(const W: WideString): AnsiString;
var
  Len: Integer;
begin
  Result := '';
  if W = '' then Exit;
  Len := WideCharToMultiByte(CP_UTF8, 0, PWideChar(W), Length(W), nil, 0, nil, nil);
  if Len <= 0 then Exit;
  SetLength(Result, Len);
  WideCharToMultiByte(CP_UTF8, 0, PWideChar(W), Length(W), PAnsiChar(Result), Len, nil, nil);
end;

function AcpBytesToWideString(const Raw: AnsiString): WideString;
var
  Len: Integer;
begin
  Result := '';
  if Raw = '' then Exit;
  Len := MultiByteToWideChar(CP_ACP, 0, PAnsiChar(Raw), Length(Raw), nil, 0);
  if Len <= 0 then
  begin
    Result := WideString(string(Raw));
    Exit;
  end;
  SetLength(Result, Len);
  MultiByteToWideChar(CP_ACP, 0, PAnsiChar(Raw), Length(Raw), PWideChar(Result), Len);
end;

{ Lines are split on the byte 0A, so in UTF-16 LE every line after the first starts with
  the 00 left over from the previous line break (odd length): skip it to stay aligned. }
function Utf16LEToWideString(const Raw: AnsiString): WideString;
var
  n, i, Ofs: Integer;
begin
  Result := '';
  if Raw = '' then Exit;
  Ofs := 0;
  if Odd(Length(Raw)) and (Raw[1] = #0) then
    Ofs := 1;
  n := (Length(Raw) - Ofs) div 2;
  if n <= 0 then Exit;
  SetLength(Result, n);
  for i := 1 to n do
    Result[i] := WideChar(Word(Ord(Raw[Ofs + 2 * i - 1])) or (Word(Ord(Raw[Ofs + 2 * i])) shl 8));
end;

{ BE: the line break is 00 0A, so the stray 00 ends the previous line (dropped by div 2). }
function Utf16BEToWideString(const Raw: AnsiString): WideString;
var
  n, i: Integer;
begin
  Result := '';
  if Raw = '' then Exit;
  n := Length(Raw) div 2;
  if n <= 0 then Exit;
  SetLength(Result, n);
  for i := 1 to n do
    Result[i] := WideChar((Word(Ord(Raw[2 * i - 1])) shl 8) or Word(Ord(Raw[2 * i])));
end;

{ One pass, buffer allocated once: appending to a WideString copies it whole each time. }
function Utf32ToWideString(const Raw: AnsiString; ABigEndian: Boolean): WideString;
var
  I, N, O: Integer;
  Cp: LongWord;
  P: PByte;
  W: PWideChar;
begin
  Result := '';
  N := Length(Raw) div 4;
  if N <= 0 then Exit;
  SetLength(Result, N * 2);
  P := PByte(PAnsiChar(Raw));
  W := PWideChar(Result);
  O := 0;
  for I := 0 to N - 1 do
  begin
    if ABigEndian then
      Cp := (LongWord(P[0]) shl 24) or (LongWord(P[1]) shl 16) or (LongWord(P[2]) shl 8) or P[3]
    else
      Cp := PLongWord(P)^;
    Inc(P, 4);
    if (Cp > $10FFFF) or ((Cp >= $D800) and (Cp <= $DFFF)) then Cp := $FFFD;
    if Cp > $FFFF then
    begin
      W[O] := WideChar($D800 + ((Cp - $10000) shr 10));
      W[O + 1] := WideChar($DC00 + ((Cp - $10000) and $3FF));
      Inc(O, 2);
    end
    else
    begin
      W[O] := WideChar(Cp);
      Inc(O);
    end;
  end;
  SetLength(Result, O);
end;

function WideToDisplayString(const W: WideString): string;
begin
  {$IFDEF UNICODE}
  Result := string(W);
  {$ELSE}
  Result := string(WideStringToAnsiACP(W));
  {$ENDIF}
end;

function FileBytesToWideString(const Raw: AnsiString; const Enc: string): WideString;
var
  U: string;
  CP: UINT;
begin
  Result := '';
  if Raw = '' then Exit;
  U := EncUpper(Enc);
  if IsUtf32BEEncoding(U) then
  begin
    Result := Utf32ToWideString(Raw, True);
    Exit;
  end;
  if IsUtf32LEEncoding(U) then
  begin
    Result := Utf32ToWideString(Raw, False);
    Exit;
  end;
  if IsUtf16BEEncoding(U) then
  begin
    Result := Utf16BEToWideString(Raw);
    Exit;
  end;
  if (PosBMH('UTF-16', U) > 0) or (PosBMH('UTF16', U) > 0) then
  begin
    Result := Utf16LEToWideString(Raw);
    Exit;
  end;
  if IsUtf8Encoding(U) then
  begin
    Result := Utf8AnsiToWideString(Raw);
    Exit;
  end;
  if TryGetCodePageFromEncoding(U, CP) then
  begin
    Result := CodePageBytesToWideString(Raw, CP);
    Exit;
  end;
  Result := AcpBytesToWideString(Raw);
end;

function Utf16LineBytes(const Raw: AnsiString; const Enc: string; out AHadCR: Boolean): AnsiString;
begin
  Result := Raw;
  AHadCR := False;
  if IsUtf16BEEncoding(Enc) then
  begin
    if (Length(Result) >= 2) and (Result[1] = #$FE) and (Result[2] = #$FF) then
      Delete(Result, 1, 2);
    if Odd(Length(Result)) and (Result[Length(Result)] = #0) then
      SetLength(Result, Length(Result) - 1);
    if (Length(Result) >= 2) and (Result[Length(Result) - 1] = #0) and (Result[Length(Result)] = #13) then
    begin
      SetLength(Result, Length(Result) - 2);
      AHadCR := True;
    end;
  end
  else if IsUtf16LEEncoding(Enc) then
  begin
    if (Length(Result) >= 2) and (Result[1] = #$FF) and (Result[2] = #$FE) then
      Delete(Result, 1, 2);
    if Odd(Length(Result)) and (Result[1] = #0) then
      Delete(Result, 1, 1);
    if (Length(Result) >= 2) and (Result[Length(Result) - 1] = #13) and (Result[Length(Result)] = #0) then
    begin
      SetLength(Result, Length(Result) - 2);
      AHadCR := True;
    end;
  end;
end;

function Utf16LineBreakBytes(const Enc: string; ACR: Boolean): AnsiString;
begin
  if IsUtf16BEEncoding(Enc) then
  begin
    if ACR then
      Result := #0#13#0#10
    else
      Result := #0#10;
  end
  else if ACR then
    Result := #13#0#10#0
  else
    Result := #10#0;
end;

function Utf16OutputEolBytes(const Enc: string; AWindowsCRLF: Boolean;
  AMacCR: Boolean): AnsiString;
begin
  if AMacCR then
  begin
    if IsUtf16BEEncoding(Enc) then
      Result := #0#13
    else
      Result := #13#0;
  end
  else
    Result := Utf16LineBreakBytes(Enc, AWindowsCRLF);
end;

function EncodedOutputEolBytes(const Enc: string; AWindowsCRLF: Boolean;
  AMacCR: Boolean): AnsiString;
  function U32LE(B: Byte): AnsiString;
  begin
    Result := AnsiChar(B) + #0#0#0;
  end;
  function U32BE(B: Byte): AnsiString;
  begin
    Result := #0#0#0 + AnsiChar(B);
  end;
begin
  case EncodedLineScanKindOf(Enc) of
    elskUtf16LE, elskUtf16BE:
      Result := Utf16OutputEolBytes(Enc, AWindowsCRLF, AMacCR);
    elskUtf32LE:
      if AMacCR then
        Result := U32LE(13)
      else if AWindowsCRLF then
        Result := U32LE(13) + U32LE(10)
      else
        Result := U32LE(10);
    elskUtf32BE:
      if AMacCR then
        Result := U32BE(13)
      else if AWindowsCRLF then
        Result := U32BE(13) + U32BE(10)
      else
        Result := U32BE(10);
  else
    if AMacCR then
      Result := #13
    else if AWindowsCRLF then
      Result := #13#10
    else
      Result := #10;
  end;
end;

function EncodedLineScanKindOf(const Enc: string): TEncodedLineScanKind;
begin
  if IsUtf32BEEncoding(Enc) then
    Result := elskUtf32BE
  else if IsUtf32LEEncoding(Enc) then
    Result := elskUtf32LE
  else if IsUtf16BEEncoding(Enc) then
    Result := elskUtf16BE
  else if IsUtf16LEEncoding(Enc) then
    Result := elskUtf16LE
  else
    Result := elskByte;
end;

function EncodedLineUnitBytes(AKind: TEncodedLineScanKind): Integer;
begin
  case AKind of
    elskUtf16LE, elskUtf16BE: Result := 2;
    elskUtf32LE, elskUtf32BE: Result := 4;
  else
    Result := 1;
  end;
end;

function EncodedNextLineStart1Based(ATermPos0: Int64; ATermLen: Integer): Int64;
begin
  { 0-based next = ATermPos0 + ATermLen; 1-based = that + 1. }
  if ATermLen < 1 then ATermLen := 1;
  Result := ATermPos0 + ATermLen + 1;
end;

function IsEncodedLineTermAt(ABase: PByte; ARel: Integer; AFileOfs: Int64;
  AAvail: Integer; AKind: TEncodedLineScanKind; ATerm: Byte;
  out ATermLen: Integer): Boolean;
begin
  Result := False;
  ATermLen := 1;
  if (ABase = nil) or (ARel < 0) or (ARel >= AAvail) then Exit;
  if ABase[ARel] <> ATerm then Exit;
  case AKind of
    elskUtf16LE:
      begin
        if Odd(AFileOfs) then Exit;
        if ARel + 1 >= AAvail then Exit;
        if ABase[ARel + 1] <> 0 then Exit;
        ATermLen := 2;
        Result := True;
      end;
    elskUtf16BE:
      begin
        if not Odd(AFileOfs) then Exit;
        if ARel < 1 then Exit;
        if ABase[ARel - 1] <> 0 then Exit;
        ATermLen := 1;
        Result := True;
      end;
    elskUtf32LE:
      begin
        if (AFileOfs and 3) <> 0 then Exit;
        if ARel + 3 >= AAvail then Exit;
        if (ABase[ARel + 1] <> 0) or (ABase[ARel + 2] <> 0) or
           (ABase[ARel + 3] <> 0) then Exit;
        ATermLen := 4;
        Result := True;
      end;
    elskUtf32BE:
      begin
        if (AFileOfs and 3) <> 3 then Exit;
        if ARel < 3 then Exit;
        if (ABase[ARel - 3] <> 0) or (ABase[ARel - 2] <> 0) or
           (ABase[ARel - 1] <> 0) then Exit;
        ATermLen := 1;
        Result := True;
      end;
  else
    Result := True;
  end;
end;

function IsAsciiWordByte(B: Byte): Boolean;
begin
  Result := AnsiChar(B) in ['A'..'Z', 'a'..'z', '0'..'9', '_'];
end;

function IsEncodedWordUnitAt(ABase: PByte; APos0: Integer; AAvail: Integer;
  AKind: TEncodedLineScanKind): Boolean;
begin
  Result := False;
  if (ABase = nil) or (APos0 < 0) or (APos0 >= AAvail) then Exit;
  case AKind of
    elskUtf16LE:
      begin
        if (APos0 + 1 >= AAvail) or Odd(APos0) then Exit;
        { Non-ASCII BMP (hi <> 0): treat as word; ASCII: classic word chars. }
        if ABase[APos0 + 1] <> 0 then
          Result := True
        else
          Result := IsAsciiWordByte(ABase[APos0]);
      end;
    elskUtf16BE:
      begin
        if (APos0 + 1 >= AAvail) or Odd(APos0) then Exit;
        if ABase[APos0] <> 0 then
          Result := True
        else
          Result := IsAsciiWordByte(ABase[APos0 + 1]);
      end;
    elskUtf32LE:
      begin
        if (APos0 + 3 >= AAvail) or ((APos0 and 3) <> 0) then Exit;
        if (ABase[APos0 + 1] <> 0) or (ABase[APos0 + 2] <> 0) or
           (ABase[APos0 + 3] <> 0) then
          Result := True
        else
          Result := IsAsciiWordByte(ABase[APos0]);
      end;
    elskUtf32BE:
      begin
        if (APos0 + 3 >= AAvail) or ((APos0 and 3) <> 0) then Exit;
        if (ABase[APos0] <> 0) or (ABase[APos0 + 1] <> 0) or
           (ABase[APos0 + 2] <> 0) then
          Result := True
        else
          Result := IsAsciiWordByte(ABase[APos0 + 3]);
      end;
  else
    Result := IsAsciiWordByte(ABase[APos0]);
  end;
end;

function IsEncodedPartialTermAtEnd(ABase: PByte; ARel, AAvail: Integer;
  AFileOfs: Int64; AKind: TEncodedLineScanKind; ATerm: Byte;
  AMoreFileFollows: Boolean): Boolean;
begin
  Result := False;
  if (not AMoreFileFollows) or (ABase = nil) or (ARel < 0) or (ARel >= AAvail) then
    Exit;
  case AKind of
    elskUtf16LE:
      { Term started (0A) but trailing 00 not in this view. }
      Result := (ABase[ARel] = ATerm) and (not Odd(AFileOfs)) and (ARel = AAvail - 1);
    elskUtf16BE:
      { Leading 00 of 00,Term at view end — Term byte is in the next map. }
      Result := (ABase[ARel] = 0) and (not Odd(AFileOfs)) and (ARel = AAvail - 1);
    elskUtf32LE:
      Result := (ABase[ARel] = ATerm) and ((AFileOfs and 3) = 0) and (ARel + 3 >= AAvail);
    elskUtf32BE:
      { Incomplete 00,00,00,Term unit at view end (Term not yet visible). }
      Result := ((AFileOfs and 3) = 0) and (ARel + 3 >= AAvail) and
        (ABase[ARel] = 0);
  else
    Result := False;
  end;
end;

function FileBytesToUnicodeText(const Raw: AnsiString; const Enc: string): string;
begin
  Result := WideToDisplayString(FileBytesToWideString(Raw, Enc));
end;

function DisplayTextFromFileBytes(const Raw: AnsiString; const DisplayEncoding: string): string;
var
  W: WideString;
  U: string;
  CP: UINT;
begin
  if Raw = '' then
  begin
    Result := '';
    Exit;
  end;
  U := EncUpper(DisplayEncoding);
  if IsUnicodeFileEncoding(U) then
  begin
    W := FileBytesToWideString(Raw, U);
    if W <> '' then
      Result := WideToDisplayString(W)
    else
      Result := string(Raw);
    Exit;
  end;
  if TryGetCodePageFromEncoding(U, CP) and (CP <> CP_ACP) then
  begin
    W := CodePageBytesToWideString(Raw, CP);
    Result := WideToDisplayString(W);
    Exit;
  end;
  { ANSI / ACP: octetos via code page do sistema (D10.4: string(Raw) ja e Unicode). }
  Result := string(Raw);
end;

function WideStringToUtf16LEBytes(const W: WideString): AnsiString;
var
  I, N: Integer;
  C: Word;
begin
  Result := '';
  N := Length(W);
  if N <= 0 then Exit;
  SetLength(Result, N * 2);
  for I := 1 to N do
  begin
    C := Word(W[I]);
    Result[2 * I - 1] := AnsiChar(Byte(C and $FF));
    Result[2 * I] := AnsiChar(Byte(C shr 8));
  end;
end;

function WideStringToUtf16BEBytes(const W: WideString): AnsiString;
var
  I, N: Integer;
  C: Word;
begin
  Result := '';
  N := Length(W);
  if N <= 0 then Exit;
  SetLength(Result, N * 2);
  for I := 1 to N do
  begin
    C := Word(W[I]);
    Result[2 * I - 1] := AnsiChar(Byte(C shr 8));
    Result[2 * I] := AnsiChar(Byte(C and $FF));
  end;
end;

function WideToUtf32Codes(const W: WideString; Be: Boolean): AnsiString;
var
  I, N, O: Integer;
  C, C2: Word;
  Cp: LongWord;
  P: PByte;
begin
  Result := '';
  N := Length(W);
  if N = 0 then Exit;
  SetLength(Result, N * 4);
  P := PByte(PAnsiChar(Result));
  O := 0;
  I := 1;
  while I <= N do
  begin
    C := Word(W[I]);
    Cp := C;
    if (C >= $D800) and (C <= $DBFF) and (I < N) then
    begin
      C2 := Word(W[I + 1]);
      if (C2 >= $DC00) and (C2 <= $DFFF) then
      begin
        Cp := $10000 + (LongWord(C - $D800) shl 10) + LongWord(C2 - $DC00);
        Inc(I);
      end;
    end;
    if Be then
    begin
      P[O] := Byte(Cp shr 24);
      P[O + 1] := Byte(Cp shr 16);
      P[O + 2] := Byte(Cp shr 8);
      P[O + 3] := Byte(Cp);
    end
    else
      PLongWord(P + O)^ := Cp;
    Inc(O, 4);
    Inc(I);
  end;
  SetLength(Result, O);
end;

function WideStringToFileBytes(const W: WideString; const Enc: string): AnsiString;
var
  U: string;
  CP: UINT;
begin
  Result := '';
  if W = '' then Exit;
  U := EncUpper(Enc);
  if IsUtf8Encoding(U) then
  begin
    Result := WideStringToUtf8Bytes(W);
    Exit;
  end;
  if IsUtf16BEEncoding(U) then
  begin
    Result := WideStringToUtf16BEBytes(W);
    Exit;
  end;
  if (PosBMH('UTF-16', U) > 0) or (PosBMH('UTF16', U) > 0) then
  begin
    Result := WideStringToUtf16LEBytes(W);
    Exit;
  end;
  if IsUtf32BEEncoding(U) then
  begin
    Result := WideToUtf32Codes(W, True);
    Exit;
  end;
  if IsUtf32LEEncoding(U) then
  begin
    Result := WideToUtf32Codes(W, False);
    Exit;
  end;
  if TryGetCodePageFromEncoding(U, CP) then
  begin
    Result := WideStringToCodePageBytes(W, CP);
    Exit;
  end;
  Result := WideStringToAnsiACP(W);
end;

function UnicodeTextToFileBytes(const S: string; const Enc: string): AnsiString;
begin
  Result := WideStringToFileBytes(WideString(S), Enc);
end;

function DisplayStringToFileBytes(const S: string; const DisplayEncoding: string): AnsiString;
begin
  Result := UnicodeTextToFileBytes(S, DisplayEncoding);
end;

procedure ClipboardSetUnicodeText(const W: WideString);
var
  hMem: HGLOBAL;
  P: Pointer;
  N: Integer;
  HWin: HWND;
  Ok: Boolean;
begin
  N := (Length(W) + 1) * SizeOf(WideChar);
  if N < Integer(SizeOf(WideChar)) then Exit;
  hMem := GlobalAlloc(GMEM_MOVEABLE or GMEM_DDESHARE, N);
  if hMem = 0 then Exit;
  P := GlobalLock(hMem);
  if P = nil then
  begin
    GlobalFree(hMem);
    Exit;
  end;
  try
    FillChar(P^, N, 0);
    if Length(W) > 0 then
      Move(PWideChar(W)^, P^, Length(W) * SizeOf(WideChar));
  finally
    GlobalUnlock(hMem);
  end;

  HWin := 0;
  if Assigned(Application) and (Application.Handle <> 0) then
    HWin := Application.Handle;

  Ok := OpenClipboard(HWin);
  if not Ok then
    Ok := OpenClipboard(0);

  if not Ok then
  begin
    GlobalFree(hMem);
    try
      Clipboard.AsText := string(W);
    except
    end;
    Exit;
  end;
  try
    EmptyClipboard;
    if SetClipboardData(CF_UNICODETEXT, hMem) <> 0 then
      hMem := 0
    else
    begin
      GlobalFree(hMem);
      try
        Clipboard.AsText := string(W);
      except
      end;
    end;
  finally
    CloseClipboard;
  end;
end;

function IsProbablyUtf8(const S: AnsiString): Boolean;
var
  i, L, b: Integer;
  Need: Integer;
begin
  Result := False;
  L := Length(S);
  i := 1;
  while i <= L do
  begin
    b := Ord(S[i]);
    if b < $80 then
    begin
      Inc(i);
      Continue;
    end;
    if (b and $E0) = $C0 then
    begin
      Need := 1;
      if (b and $FE) = $C0 then Exit;
    end
    else if (b and $F0) = $E0 then
      Need := 2
    else if (b and $F8) = $F0 then
      Need := 3
    else
      Exit;
    if i + Need > L then Exit;
    while Need > 0 do
    begin
      Inc(i);
      if (Ord(S[i]) and $C0) <> $80 then Exit;
      Dec(Need);
    end;
    Inc(i);
    Result := True;
  end;
end;

function Utf8HeuristicToDisplayString(const S: string): string;
var
  A: AnsiString;
  W: WideString;
  I: Integer;
begin
  if S = '' then
  begin
    Result := '';
    Exit;
  end;
  for I := 1 to Length(S) do
    if Ord(S[I]) > 255 then
    begin
      Result := S;
      Exit;
    end;
  A := AnsiString(S);
  if IsProbablyUtf8(A) then
  begin
    W := Utf8AnsiToWideString(A);
    if W <> '' then
      Result := WideToDisplayString(W)
    else
      Result := S;
  end
  else
    Result := S;
end;

function RawBytesToDisplayString(const Raw: AnsiString): string;
var
  W: WideString;
begin
  if Raw = '' then
  begin
    Result := '';
    Exit;
  end;
  if IsProbablyUtf8(Raw) then
  begin
    W := Utf8AnsiToWideString(Raw);
    if W <> '' then
    begin
      Result := WideToDisplayString(W);
      Exit;
    end;
  end;
  Result := string(Raw);
end;

function UnicodeUpperCaseW(const S: string): string;
var
  W: WideString;
begin
  Result := S;
  if S = '' then Exit;
  W := WideString(S);
  if Length(W) > 0 then
    CharUpperBuffW(PWideChar(W), Length(W));
  Result := string(W);
end;

function UnicodeContainsText(const Haystack, Needle: string; ACaseSensitive: Boolean): Boolean;
begin
  Result := False;
  if Needle = '' then Exit;
  if ACaseSensitive then
    Result := PosBMH(Needle, Haystack) > 0
  else
    Result := PosBMH(UnicodeUpperCaseW(Needle), UnicodeUpperCaseW(Haystack)) > 0;
end;

function UnicodeStartsWithText(const Haystack, Needle: string; ACaseSensitive: Boolean): Boolean;
var
  N: Integer;
begin
  Result := False;
  N := Length(Needle);
  if N = 0 then Exit;
  if Length(Haystack) < N then Exit;
  if ACaseSensitive then
    Result := CompareStr(Copy(Haystack, 1, N), Needle) = 0
  else
    Result := CompareStr(UnicodeUpperCaseW(Copy(Haystack, 1, N)), UnicodeUpperCaseW(Needle)) = 0;
end;

function UnicodeLineMatches(const LineRaw: AnsiString; const Needle, Enc: string;
  ACaseSensitive, APrefix: Boolean): Boolean;
var
  LineTxt: string;
begin
  Result := False;
  if Needle = '' then Exit;
  LineTxt := FileBytesToUnicodeText(LineRaw, Enc);
  if APrefix then
    Result := UnicodeStartsWithText(LineTxt, Needle, ACaseSensitive)
  else
    Result := UnicodeContainsText(LineTxt, Needle, ACaseSensitive);
end;

{ UTF-16 sem BOM: em metade dos caracteres, ou mais, o byte alto e' 00 (o segundo em LE, o
  primeiro em BE). Um caractere todo zerado nao indica nada: e' espaco reservado, como no fim de um
  log pre-alocado, e aparece igual em arquivos ANSI e UTF-8. }
function LooksLikeUtf16NoBom(const Sample: AnsiString; ABigEndian: Boolean): Boolean;
var
  I, Units, HighNull: Integer;
  Hi, Lo: AnsiChar;
begin
  HighNull := 0;
  Units := 0;
  I := 1;
  while I < Length(Sample) do
  begin
    if ABigEndian then
    begin
      Hi := Sample[I];
      Lo := Sample[I + 1];
    end
    else
    begin
      Lo := Sample[I];
      Hi := Sample[I + 1];
    end;
    if (Hi <> #0) or (Lo <> #0) then
    begin
      Inc(Units);
      if Hi = #0 then Inc(HighNull);
    end;
    Inc(I, 2);
  end;
  Result := (Units >= 8) and (HighNull * 2 >= Units);
end;

function DetectTextEncodingFromBytes(const Sample: AnsiString): string;
var
  N: Integer;
  B0, B1, B2, B3: Byte;
begin
  Result := 'ANSI';
  N := Length(Sample);
  if N < 2 then Exit;
  B0 := Ord(Sample[1]);
  B1 := Ord(Sample[2]);
  if N >= 3 then
    B2 := Ord(Sample[3])
  else
    B2 := 0;
  if N >= 4 then
    B3 := Ord(Sample[4])
  else
    B3 := 0;
  if (N >= 3) and (B0 = $EF) and (B1 = $BB) and (B2 = $BF) then
  begin
    Result := 'UTF-8 (BOM)';
    Exit;
  end;
  if (B0 = $FF) and (B1 = $FE) then
  begin
    if (N >= 4) and (B2 = $00) and (B3 = $00) then
      Result := 'UTF-32 LE'
    else
      Result := 'UTF-16 LE';
    Exit;
  end;
  if (B0 = $FE) and (B1 = $FF) then
  begin
    Result := 'UTF-16 BE';
    Exit;
  end;
  if (N >= 4) and (B0 = $00) and (B1 = $00) and (B2 = $FE) and (B3 = $FF) then
  begin
    Result := 'UTF-32 BE';
    Exit;
  end;
  { Sem BOM: muitos 00 nos bytes altos → UTF-16 LE (ASCII/latin). O inverso → BE. }
  if N >= 16 then
  begin
    if LooksLikeUtf16NoBom(Sample, False) then
    begin
      Result := 'UTF-16 LE';
      Exit;
    end;
    if LooksLikeUtf16NoBom(Sample, True) then
    begin
      Result := 'UTF-16 BE';
      Exit;
    end;
  end;
  if IsProbablyUtf8(Sample) then
    Result := 'UTF-8 (no BOM)'
  else
    Result := 'ANSI';
end;

{ A sample cut in the middle of the file: drop the character cut at each end. }
function TrimUtf8Sample(const S: AnsiString; AStart, AEnd: Boolean): AnsiString;
var
  A, B, K, Need: Integer;
begin
  A := 1;
  B := Length(S);
  if AStart then
    while (A <= B) and (A <= 3) and ((Ord(S[A]) and $C0) = $80) do Inc(A);
  if AEnd then
  begin
    K := B;
    while (K > A) and (K > B - 3) and ((Ord(S[K]) and $C0) = $80) do Dec(K);
    if K >= A then
    begin
      Need := 1;
      if (Ord(S[K]) and $E0) = $C0 then Need := 2
      else if (Ord(S[K]) and $F0) = $E0 then Need := 3
      else if (Ord(S[K]) and $F8) = $F0 then Need := 4;
      if B - K + 1 < Need then B := K - 1;
    end;
  end;
  Result := Copy(S, A, B - A + 1);
end;

function HasNonAscii(const S: AnsiString): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if S[I] > #127 then Exit(True);
  Result := False;
end;

function DetectTextFileEncoding(const AFileName: string): string;
const
  SAMPLE = 64 * 1024;
  SPOTS = 16;
var
  F: TFileStream;
  Buf, Part: AnsiString;
  Sz, Step, Pos0: Int64;
  I: Integer;
  Zeros: Boolean;

  procedure ReadAt(const AOfs: Int64);
  begin
    SetLength(Buf, SAMPLE);
    F.Position := AOfs;
    SetLength(Buf, F.Read(Pointer(Buf)^, SAMPLE));
  end;

begin
  Result := 'ANSI';
  if (AFileName = '') or (not FileExists(AFileName)) then Exit;
  try
    F := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      Sz := F.Size;
      ReadAt(0);
      Part := TrimUtf8Sample(Buf, False, Sz > Length(Buf));
      Result := DetectTextEncodingFromBytes(Part);
      if not SameText(Result, 'ANSI') then Exit;
      if HasNonAscii(Part) then
        Exit(EncodingWhenBytesCannotTell(AFileName, False));
      { Only ASCII so far: the first accent may be far from the start. A few spots spread over
        the file (all of it up to 1 MB) cost the same for any size. }
      if Sz > SAMPLE then
      begin
        Zeros := Part = StringOfChar(AnsiChar(#0), Length(Part));
        Step := ((Sz - SAMPLE) div SPOTS) and not Int64(3);
        if Step < SAMPLE then Step := SAMPLE;
        for I := 1 to SPOTS do
        begin
          Pos0 := Step * I;
          if Pos0 >= Sz then Break;
          ReadAt(Pos0);
          { O arquivo comeca com zeros: so' aqui aparece texto. }
          if Zeros then
          begin
            if LooksLikeUtf16NoBom(Buf, False) then Exit('UTF-16 LE');
            if LooksLikeUtf16NoBom(Buf, True) then Exit('UTF-16 BE');
          end;
          Part := TrimUtf8Sample(Buf, True, Pos0 + Length(Buf) < Sz);
          if not HasNonAscii(Part) then Continue;
          if IsProbablyUtf8(Part) then
            Exit('UTF-8 (no BOM)')
          else
            Exit(EncodingWhenBytesCannotTell(AFileName, False));
        end;
      end;
      Result := EncodingWhenBytesCannotTell(AFileName, True);
    finally
      F.Free;
    end;
  except
    Result := 'ANSI';
  end;
end;

initialization
  GDeclaredLock := TCriticalSection.Create;
  GDeclared := TDictionary<string, string>.Create;

finalization
  FreeAndNil(GDeclared);
  FreeAndNil(GDeclaredLock);

end.
