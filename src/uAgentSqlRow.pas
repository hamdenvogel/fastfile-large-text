unit uAgentSqlRow;

{
  One line of a delimited file as columns, for the parallel SQL scan (uAgentSql).

  The columns stay as pieces of the bytes that were read; text is made only for the ones a
  statement really uses. Decoding every line allocates memory, and the threads wait for each
  other there. Lines that cannot be split as bytes (wide encodings, broken UTF-8, zero bytes)
  are decoded as before and written back as UTF-8, so there is one splitter only.

  It also knows the web server access log (Common and Combined, the default of Apache and
  nginx), whose columns get the names lnav uses.
}

interface

const
  WEB_COLUMNS: array[0..11] of string = ('c_ip', 'c_ident', 'cs_username', 'log_time', 'cs_method',
    'cs_uri_stem', 'cs_uri_query', 'cs_version', 'sc_status', 'sc_bytes', 'cs_referer', 'cs_user_agent');

type
  { A column: L bytes at P, without the blanks around it. L = 0 is NULL. }
  TRowField = record
    P: PAnsiChar;
    L: Integer;
  end;

  { How the bytes of a column become text. }
  TRowBytes = (rbAscii, rbUtf8, rbTable);

  { Keeps buffers: one reader per thread. }
  TSqlRowReader = class
  private
    FEnc: string;
    FDelim: Char;
    FWebLog: Boolean;
    FWant: Integer;
    { Bytes 1..127 are the same characters. }
    FAsciiSame: Boolean;
    FUtf8: Boolean;
    FUtf16: Boolean;
    FUtf16BE: Boolean;
    { One byte, one character. }
    FSingleByte: Boolean;
    FTable: array[0..255] of WideChar;
    { The line written as UTF-8, and pieces of quoted columns. }
    FLine, FScratch: array of AnsiChar;
    FScratchLen: Integer;
    procedure SetField(AIdx: Integer; P: PAnsiChar; L: Integer);
    procedure PutUnits(P: PWideChar; ACount: Integer; ASwap: Boolean);
    function LoadUtf16(P: PAnsiChar; ALen: Integer): Boolean;
    procedure Split;
    procedure SplitWeb;
    procedure Need(ABytes: Integer);
  public
    { The first AWant columns of the last line loaded; the missing ones are empty. }
    Fields: TArray<TRowField>;
    { The whole line. }
    Line: TRowField;
    Bytes: TRowBytes;
    { WEB log: the line is not in that format, so its columns are empty. }
    Missed: Boolean;
    constructor Create(const AEnc: string; ADelim: Char; AWebLog: Boolean; AWant: Integer);
    { ALine without its line break. False: a blank line. }
    function Load(ALine: PAnsiChar; ALen: Integer): Boolean;
    { S keeps its memory when it can. }
    procedure Text(const AField: TRowField; ABytes: TRowBytes; var S: string);
    { Characters (UTF-16 units) of a column. }
    function Units(const AField: TRowField; ABytes: TRowBytes): Integer;
    { The column as UTF-8, to keep after the line is gone. }
    function Utf8Of(const AField: TRowField; ABytes: TRowBytes): RawByteString;
  end;

  { Byte strings to numbers. Reading from several threads is safe while nobody adds. }
  TByteMap = class
  private
    FSlots: TArray<Integer>;
    FHashes: TArray<Cardinal>;
    FOfs: TArray<Int64>;
    FLens: TArray<Integer>;
    FData: TArray<AnsiChar>;
    FDataLen: Int64;
    procedure Grow;
  public
    Values: TArray<Integer>;
    Count: Integer;
    { Position in Values, or -1. }
    function Find(P: PAnsiChar; L: Integer; AHash: Cardinal): Integer;
    function Add(P: PAnsiChar; L: Integer; AHash: Cardinal; AValue: Integer): Integer;
    procedure Clear;
    property DataLen: Int64 read FDataLen;
  end;

  TNumRead = (nrNumber, nrText, nrUnsure);

function HashBytes(P: PAnsiChar; L: Integer): Cardinal;
{ Text as UTF-8, each UTF-16 unit by itself. }
function UnitsToBytes(const S: string): RawByteString;
{ Raw line as text, without the line break and the BOM. }
function DecodeSqlLine(ALine: PAnsiChar; ALen: Integer; const AEnc: string): string;
{ Plain numbers such as 12, -3.5 and 10,25, with the same result as the general parser.
  nrUnsure: ask the general parser. }
function ReadPlainNum(P: PAnsiChar; L: Integer; out D: Double): TNumRead;
{ A line of a web server access log. }
function IsWebLogLine(const S: string): Boolean;

implementation

uses
  SysUtils, uTextEncoding, uAgentTools;

{$Q-}{$R-}

const
  { A separator above 127 is written as this byte, which UTF-8 never uses. Compare it by Ord: the compiler
    reads the literal #128 as the euro sign. }
  DELIM_BYTE = #$FF;
  MONTHS: array[0..11] of AnsiString = ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep',
    'Oct', 'Nov', 'Dec');

type
  PWord64 = ^UInt64;

function DecodeSqlLine(ALine: PAnsiChar; ALen: Integer; const AEnc: string): string;
var
  Raw: AnsiString;
begin
  Result := '';
  if (ALine = nil) or (ALen <= 0) then Exit;
  SetString(Raw, ALine, ALen);
  Result := FileBytesToUnicodeText(AlignWideLine(Raw, AEnc), AEnc);
  while (Result <> '') and CharInSet(Result[Length(Result)], [#10, #13]) do
    SetLength(Result, Length(Result) - 1);
  if (Result <> '') and (Result[1] = #$FEFF) then
    Delete(Result, 1, 1);
end;

function HashBytes(P: PAnsiChar; L: Integer): Cardinal;
const
  M = UInt64($9E3779B97F4A7C15);
var
  H: UInt64;
begin
  H := UInt64(L) * M;
  while L >= 8 do
  begin
    H := (H xor PWord64(P)^) * M;
    H := H xor (H shr 32);
    Inc(P, 8);
    Dec(L, 8);
  end;
  while L > 0 do
  begin
    H := (H xor Byte(P^)) * M;
    H := H xor (H shr 32);
    Inc(P);
    Dec(L);
  end;
  Result := Cardinal(H xor (H shr 29));
end;

function ReadPlainNum(P: PAnsiChar; L: Integer; out D: Double): TNumRead;
var
  I, Digits, Dec: Integer;
  V: Int64;
  Neg: Boolean;
begin
  D := 0;
  if L <= 0 then
    Exit(nrText);
  if not (P[0] in ['0'..'9', '-', '+', '.', ',', '$', 'R', 'U']) and (Ord(P[0]) < 128) then
    Exit(nrText);
  Result := nrUnsure;
  Neg := P[0] = '-';
  I := Ord(Neg);
  V := 0;
  Digits := 0;
  Dec := -1;
  while I < L do
  begin
    case P[I] of
      '0'..'9':
        begin
          V := V * 10 + Ord(P[I]) - Ord('0');
          Inc(Digits);
          if Digits > 15 then Exit;
          if Dec >= 0 then
            Inc(Dec);
        end;
      '.', ',':
        begin
          if (Dec >= 0) or (Digits = 0) then Exit;
          Dec := 0;
        end;
    else
      Exit;
    end;
    Inc(I);
  end;
  if (Digits = 0) or (Dec = 0) then Exit;
  D := V;
  { what TryStrToFloat does with the same digits }
  if Dec > 0 then
    D := Power10(D, -Dec);
  if Neg then
    D := -D;
  Result := nrNumber;
end;

{ --- web log ------------------------------------------------------------------------- }

type
  TWebParts = array[0..11] of TRowField;

{ host ident user [time] "request" status bytes ["referer" "agent" ...] }
function ParseWeb(P: PAnsiChar; N: Integer; out W: TWebParts): Boolean;
var
  I: Integer;

  procedure Put(AIdx, AFrom, ATo: Integer);
  begin
    if (ATo - AFrom = 1) and (P[AFrom] = '-') then Exit;
    W[AIdx].P := P + AFrom;
    W[AIdx].L := ATo - AFrom;
  end;

  { up to the next space, which is skipped }
  function Token(AIdx: Integer): Boolean;
  var
    A: Integer;
  begin
    A := I;
    while (I < N) and (P[I] <> ' ') do
      Inc(I);
    Result := I > A;
    if Result and (AIdx >= 0) then
      Put(AIdx, A, I);
    if I < N then
      Inc(I);
  end;

  function Quoted(out A, B: Integer): Boolean;
  begin
    Result := False;
    if (I >= N) or (P[I] <> '"') then Exit;
    Inc(I);
    A := I;
    while (I < N) and (P[I] <> '"') do
      if (P[I] = '\') and (I + 1 < N) then
        Inc(I, 2)
      else
        Inc(I);
    if I >= N then Exit;
    B := I;
    Inc(I);
    if (I < N) and (P[I] = ' ') then
      Inc(I);
    Result := True;
  end;

  procedure Request(A, B: Integer);
  var
    S1, S2, Q, K: Integer;
  begin
    S1 := A;
    while (S1 < B) and (P[S1] in ['A'..'Z', 'a'..'z', '_', '-']) do
      Inc(S1);
    S2 := B - 1;
    while (S2 > S1) and (P[S2] <> ' ') do
      Dec(S2);
    { not a request line: all of it is the address }
    if (S1 = A) or (S1 >= B) or (P[S1] <> ' ') then
    begin
      Put(5, A, B);
      Exit;
    end;
    if (S2 > S1) and (B - S2 > 5) and (P[S2 + 1] = 'H') and (P[S2 + 2] = 'T') and (P[S2 + 3] = 'T') and
      (P[S2 + 4] = 'P') then
      Put(7, S2 + 1, B)
    else
      S2 := B;
    Put(4, A, S1);
    Q := S1 + 1;
    for K := S1 + 1 to S2 - 1 do
      if P[K] = '?' then
      begin
        Put(5, Q, K);
        Put(6, K + 1, S2);
        Exit;
      end;
    Put(5, Q, S2);
  end;

var
  A, B, K: Integer;
begin
  Result := False;
  for K := 0 to High(W) do
  begin
    W[K].P := P;
    W[K].L := 0;
  end;
  I := 0;
  if not (Token(0) and Token(1) and Token(2)) then Exit;
  if (I >= N) or (P[I] <> '[') then Exit;
  A := I + 1;
  while (I < N) and (P[I] <> ']') do
    Inc(I);
  if (I + 1 >= N) or (P[I + 1] <> ' ') then Exit;
  Put(3, A, I);
  Inc(I, 2);
  if not Quoted(A, B) then Exit;
  Request(A, B);
  A := I;
  if not Token(8) then Exit;
  B := A;
  while (B < N) and (P[B] in ['0'..'9']) do
    Inc(B);
  if not ((B - A = 3) or ((B = A) and (W[8].L = 0))) or ((B < N) and (B > A) and (P[B] <> ' ')) then Exit;
  A := I;
  if not Token(9) then Exit;
  for K := A to N - 1 do
  begin
    if P[K] = ' ' then Break;
    if not (P[K] in ['0'..'9']) and (W[9].L > 0) then Exit;
  end;
  if Quoted(A, B) then
  begin
    Put(10, A, B);
    if Quoted(A, B) then
      Put(11, A, B);
  end;
  Result := True;
end;

{ 12/Apr/2026:21:38:30 -0700 -> 2026-04-12 21:38:30 at D (19 bytes). }
function WebTime(P: PAnsiChar; L: Integer; D: PAnsiChar): Boolean;
const
  DIGIT_AT: array[0..11] of Integer = (0, 1, 7, 8, 9, 10, 12, 13, 15, 16, 18, 19);
var
  I, M: Integer;
begin
  Result := False;
  if (L < 20) or (P[2] <> '/') or (P[6] <> '/') or (P[11] <> ':') or (P[14] <> ':') or (P[17] <> ':') then Exit;
  for I := 0 to High(DIGIT_AT) do
    if not (P[DIGIT_AT[I]] in ['0'..'9']) then Exit;
  M := 0;
  while (M < 12) and not ((P[3] = MONTHS[M][1]) and (P[4] = MONTHS[M][2]) and (P[5] = MONTHS[M][3])) do
    Inc(M);
  if M = 12 then Exit;
  Inc(M);
  Move(P[7], D[0], 4);
  D[4] := '-';
  D[5] := AnsiChar(Ord('0') + M div 10);
  D[6] := AnsiChar(Ord('0') + M mod 10);
  D[7] := '-';
  D[8] := P[0];
  D[9] := P[1];
  D[10] := ' ';
  Move(P[12], D[11], 8);
  Result := True;
end;

function IsWebLogLine(const S: string): Boolean;
var
  R: UTF8String;
  W: TWebParts;
begin
  R := UTF8String(S);
  Result := ParseWeb(PAnsiChar(R), Length(R), W);
end;

{ --- TSqlRowReader ---------------------------------------------------------------------- }

constructor TSqlRowReader.Create(const AEnc: string; ADelim: Char; AWebLog: Boolean; AWant: Integer);
var
  I: Integer;
  S: string;
  Raw: AnsiString;
begin
  inherited Create;
  FEnc := AEnc;
  FDelim := ADelim;
  FWebLog := AWebLog;
  FWant := AWant;
  SetLength(Fields, AWant);
  if AWebLog and (AWant < Length(WEB_COLUMNS)) then
    SetLength(Fields, Length(WEB_COLUMNS));
  FUtf16BE := IsUtf16BEEncoding(AEnc);
  FUtf16 := FUtf16BE or IsUtf16LEEncoding(AEnc);
  if FUtf16 or IsUtf32LEEncoding(AEnc) or IsUtf32BEEncoding(AEnc) then Exit;
  FUtf8 := IsUtf8Encoding(AEnc);
  SetLength(Raw, 127);
  for I := 1 to 127 do
    Raw[I] := AnsiChar(I);
  S := FileBytesToUnicodeText(Raw, AEnc);
  FAsciiSame := Length(S) = 127;
  for I := 1 to Length(S) do
    FAsciiSame := FAsciiSame and (Ord(S[I]) = I);
  if FUtf8 or not FAsciiSame then Exit;
  { A pair that is one character shows a code page of two bytes, or UTF-8. }
  FSingleByte := Length(FileBytesToUnicodeText(#$C3#$A9, AEnc)) = 2;
  for I := 0 to 255 do
  begin
    Raw := AnsiChar(I) + AnsiString('A');
    S := FileBytesToUnicodeText(Raw, AEnc);
    if (Length(S) = 2) and (S[2] = 'A') and (S[1] <> #$FEFF) then
      FTable[I] := S[1]
    else if I > 0 then
      FSingleByte := False;
  end;
end;

procedure TSqlRowReader.Need(ABytes: Integer);
begin
  { 19 bytes more for the date of a web log }
  if Length(FScratch) < ABytes + 32 then
    SetLength(FScratch, ABytes + ABytes div 2 + 256);
  FScratchLen := 0;
end;

procedure TSqlRowReader.SetField(AIdx: Integer; P: PAnsiChar; L: Integer);
begin
  while (L > 0) and (P[L - 1] <= ' ') do
    Dec(L);
  while (L > 0) and (P^ <= ' ') do
  begin
    Inc(P);
    Dec(L);
  end;
  Fields[AIdx].P := P;
  Fields[AIdx].L := L;
end;

{ Each UTF-16 unit by itself: half a surrogate pair is kept as it is. }
procedure TSqlRowReader.PutUnits(P: PWideChar; ACount: Integer; ASwap: Boolean);
var
  I, N: Integer;
  U: Word;
  High: Boolean;
begin
  if Length(FLine) < ACount * 3 then
    SetLength(FLine, ACount * 3 + 256);
  N := 0;
  High := False;
  for I := 0 to ACount - 1 do
  begin
    U := Ord(P[I]);
    if ASwap then
      U := Swap(U);
    if U < $80 then
    begin
      FLine[N] := AnsiChar(U);
      Inc(N);
      Continue;
    end;
    High := True;
    if U = Ord(FDelim) then
    begin
      FLine[N] := DELIM_BYTE;
      Inc(N);
      Continue;
    end;
    if U < $800 then
    begin
      FLine[N] := AnsiChar($C0 or (U shr 6));
      Inc(N);
    end
    else
    begin
      FLine[N] := AnsiChar($E0 or (U shr 12));
      FLine[N + 1] := AnsiChar($80 or ((U shr 6) and $3F));
      Inc(N, 2);
    end;
    FLine[N] := AnsiChar($80 or (U and $3F));
    Inc(N);
  end;
  Line.P := PAnsiChar(FLine);
  Line.L := N;
  if High then
    Bytes := rbUtf8
  else
    Bytes := rbAscii;
end;

{ What DecodeSqlLine does, without making the text. False: leave it to DecodeSqlLine. }
function TSqlRowReader.LoadUtf16(P: PAnsiChar; ALen: Integer): Boolean;
var
  U: Word;

  function UnitAt(AOfs: Integer): Word;
  begin
    if FUtf16BE then
      Result := (Byte(P[AOfs]) shl 8) or Byte(P[AOfs + 1])
    else
      Result := (Byte(P[AOfs + 1]) shl 8) or Byte(P[AOfs]);
  end;

begin
  Result := False;
  if (ALen >= 2) and (UnitAt(0) = $FEFF) then
  begin
    Inc(P, 2);
    Dec(ALen, 2);
  end;
  if Odd(ALen) then
    if FUtf16BE then
    begin
      if P[ALen - 1] <> #0 then Exit;
      Dec(ALen);
    end
    else
    begin
      if P[0] <> #0 then Exit;
      Inc(P);
      Dec(ALen);
    end;
  while ALen >= 2 do
  begin
    U := UnitAt(ALen - 2);
    if (U <> 13) and (U <> 10) then Break;
    Dec(ALen, 2);
  end;
  if (ALen >= 2) and ((UnitAt(0) = $FEFF) or (UnitAt(0) = $FFFE)) then Exit;
  PutUnits(PWideChar(P), ALen div 2, FUtf16BE);
  Result := True;
end;

{ Strict UTF-8 only: what Windows does with broken bytes is left to Windows. }
function ValidUtf8(P: PAnsiChar; N: Integer): Boolean;
var
  I, K, More: Integer;
  B: Byte;
begin
  Result := False;
  I := 0;
  while I < N do
  begin
    B := Byte(P[I]);
    Inc(I);
    if B < $80 then Continue;
    case B of
      $C2..$DF: More := 1;
      $E0..$EF: More := 2;
      $F0..$F4: More := 3;
    else
      Exit;
    end;
    if I + More > N then Exit;
    case B of
      $E0: if Byte(P[I]) < $A0 then Exit;
      $ED: if Byte(P[I]) > $9F then Exit;
      $F0: if Byte(P[I]) < $90 then Exit;
      $F4: if Byte(P[I]) > $8F then Exit;
    end;
    for K := 1 to More do
    begin
      if (Byte(P[I]) and $C0) <> $80 then Exit;
      Inc(I);
    end;
  end;
  Result := True;
end;

function TSqlRowReader.Load(ALine: PAnsiChar; ALen: Integer): Boolean;
const
  HI = UInt64($8080808080808080);
  LO = UInt64($0101010101010101);
var
  Q, E: PAnsiChar;
  X, High, Zero: UInt64;
  Plain: Boolean;
  I: Integer;
  S: string;
begin
  Missed := False;
  Plain := False;
  if FAsciiSame and (Ord(FDelim) < 128) then
  begin
    while (ALen > 0) and (ALine[ALen - 1] in [#10, #13]) do
      Dec(ALen);
    High := 0;
    Zero := 0;
    Q := ALine;
    E := ALine + ALen;
    while E - Q >= 8 do
    begin
      X := PWord64(Q)^;
      High := High or X;
      Zero := Zero or ((X - LO) and not X);
      Inc(Q, 8);
    end;
    while Q < E do
    begin
      High := High or Byte(Q^);
      if Q^ = #0 then
        Zero := HI;
      Inc(Q);
    end;
    if (Zero and HI) = 0 then
      if (High and HI) = 0 then
      begin
        Bytes := rbAscii;
        Plain := True;
      end
      else if FUtf8 then
      begin
        Bytes := rbUtf8;
        Plain := not ((ALen >= 3) and (ALine[0] = #$EF) and (ALine[1] = #$BB) and (ALine[2] = #$BF)) and
          ValidUtf8(ALine, ALen);
      end
      else
      begin
        Bytes := rbTable;
        Plain := FSingleByte;
      end;
    if Plain then
    begin
      Line.P := ALine;
      Line.L := ALen;
    end;
  end
  else if FUtf16 then
    Plain := LoadUtf16(ALine, ALen);
  if not Plain then
  begin
    S := DecodeSqlLine(ALine, ALen, FEnc);
    PutUnits(PWideChar(S), Length(S), False);
  end;
  I := 0;
  while (I < Line.L) and (Line.P[I] <= ' ') do
    Inc(I);
  Result := I < Line.L;
  if not Result or (FWant = 0) then Exit;
  Need(Line.L);
  if FWebLog then
    SplitWeb
  else
    Split;
end;

{ Columns of a line ("..." quoting with "" inside), trimmed; stops at the last one wanted. }
procedure TSqlRowReader.Split;
var
  P: PAnsiChar;
  I, N, K, Start, Stop, Piece: Integer;
  D: AnsiChar;
  Doubled: Boolean;
  Out0: Integer;

  procedure Keep(AFrom, ATo: Integer);
  begin
    if ATo > AFrom then
    begin
      Move(P[AFrom], FScratch[FScratchLen], ATo - AFrom);
      Inc(FScratchLen, ATo - AFrom);
    end;
  end;

begin
  P := Line.P;
  N := Line.L;
  K := 0;
  if FDelim = #0 then
  begin
    SetField(0, P, N);
    K := 1;
  end
  else
  begin
    D := DELIM_BYTE;
    if Ord(FDelim) < 128 then
      D := AnsiChar(Ord(FDelim));
    I := 0;
    while K < FWant do
    begin
      Start := I;
      while (I < N) and (P[I] = ' ') do
        Inc(I);
      if (I < N) and (P[I] = '"') then
      begin
        Inc(I);
        Start := I;
        Piece := I;
        Doubled := False;
        Out0 := FScratchLen;
        while I < N do
        begin
          if P[I] = '"' then
          begin
            if (I + 1 < N) and (P[I + 1] = '"') then
            begin
              Doubled := True;
              Keep(Piece, I + 1);
              Inc(I, 2);
              Piece := I;
              Continue;
            end;
            Break;
          end;
          Inc(I);
        end;
        Stop := I;
        if I < N then
          Inc(I);
        if Doubled or ((I < N) and (P[I] <> D)) then
        begin
          { text after the closing quote belongs to the column }
          Keep(Piece, Stop);
          Piece := I;
          while (I < N) and (P[I] <> D) do
            Inc(I);
          Keep(Piece, I);
          SetField(K, @FScratch[Out0], FScratchLen - Out0);
        end
        else
          SetField(K, P + Start, Stop - Start);
      end
      else
      begin
        while (I < N) and (P[I] <> D) do
          Inc(I);
        SetField(K, P + Start, I - Start);
      end;
      Inc(K);
      if I >= N then Break;
      Inc(I);
      if I >= N then Break;
    end;
  end;
  while K < FWant do
  begin
    Fields[K].P := P;
    Fields[K].L := 0;
    Inc(K);
  end;
end;

procedure TSqlRowReader.SplitWeb;
var
  W: TWebParts;
  I: Integer;
begin
  Missed := not ParseWeb(Line.P, Line.L, W);
  for I := 0 to High(Fields) do
    Fields[I].L := 0;
  if Missed then Exit;
  for I := 0 to High(W) do
    SetField(I, W[I].P, W[I].L);
  if WebTime(W[3].P, W[3].L, PAnsiChar(FScratch)) then
    SetField(3, PAnsiChar(FScratch), 19);
end;

procedure TSqlRowReader.Text(const AField: TRowField; ABytes: TRowBytes; var S: string);
var
  P: PAnsiChar;
  D: PWideChar;
  I, L, N: Integer;
  B: Byte;
  C: Cardinal;
begin
  L := AField.L;
  P := AField.P;
  if L = 0 then
  begin
    S := '';
    Exit;
  end;
  if ABytes = rbUtf8 then
    N := Units(AField, ABytes)
  else
    N := L;
  SetLength(S, N);
  D := PWideChar(S);
  case ABytes of
    rbAscii:
      for I := 0 to L - 1 do
        D[I] := WideChar(Byte(P[I]));
    rbTable:
      for I := 0 to L - 1 do
        D[I] := FTable[Byte(P[I])];
  else
    I := 0;
    while I < L do
    begin
      B := Byte(P[I]);
      if B < $80 then
      begin
        D^ := WideChar(B);
        Inc(I);
      end
      else if B < $E0 then
      begin
        D^ := WideChar(((B and $1F) shl 6) or (Byte(P[I + 1]) and $3F));
        Inc(I, 2);
      end
      else if B < $F0 then
      begin
        D^ := WideChar(((B and $0F) shl 12) or ((Byte(P[I + 1]) and $3F) shl 6) or (Byte(P[I + 2]) and $3F));
        Inc(I, 3);
      end
      else if B = Ord(DELIM_BYTE) then
      begin
        D^ := FDelim;
        Inc(I);
      end
      else
      begin
        C := ((Cardinal(B) and 7) shl 18) or ((Cardinal(Byte(P[I + 1])) and $3F) shl 12) or
          ((Cardinal(Byte(P[I + 2])) and $3F) shl 6) or (Cardinal(Byte(P[I + 3])) and $3F);
        Dec(C, $10000);
        D^ := WideChar($D800 or (C shr 10));
        Inc(D);
        D^ := WideChar($DC00 or (C and $3FF));
        Inc(I, 4);
      end;
      Inc(D);
    end;
  end;
end;

function TSqlRowReader.Units(const AField: TRowField; ABytes: TRowBytes): Integer;
var
  I: Integer;
begin
  if ABytes <> rbUtf8 then
    Exit(AField.L);
  Result := 0;
  for I := 0 to AField.L - 1 do
    if (Byte(AField.P[I]) and $C0) <> $80 then
    begin
      Inc(Result);
      if Byte(AField.P[I]) in [$F0..$F4] then
        Inc(Result);
    end;
end;

function UnitsToBytes(const S: string): RawByteString;
var
  I, N: Integer;
  U: Word;
begin
  SetLength(Result, Length(S) * 3);
  N := 0;
  for I := 1 to Length(S) do
  begin
    U := Ord(S[I]);
    Inc(N);
    if U < $80 then
    begin
      Result[N] := AnsiChar(U);
      Continue;
    end;
    if U < $800 then
      Result[N] := AnsiChar($C0 or (U shr 6))
    else
    begin
      Result[N] := AnsiChar($E0 or (U shr 12));
      Inc(N);
      Result[N] := AnsiChar($80 or ((U shr 6) and $3F));
    end;
    Inc(N);
    Result[N] := AnsiChar($80 or (U and $3F));
  end;
  SetLength(Result, N);
end;

function TSqlRowReader.Utf8Of(const AField: TRowField; ABytes: TRowBytes): RawByteString;
var
  S: string;
begin
  if (ABytes = rbAscii) or ((ABytes = rbUtf8) and (Ord(FDelim) < 128)) then
    SetString(Result, AField.P, AField.L)
  else
  begin
    S := '';
    Text(AField, ABytes, S);
    Result := UnitsToBytes(S);
  end;
end;

{ --- TByteMap ------------------------------------------------------------------------------ }

function SameBytes(A, B: PAnsiChar; L: Integer): Boolean;
begin
  while L >= 8 do
  begin
    if PWord64(A)^ <> PWord64(B)^ then
      Exit(False);
    Inc(A, 8);
    Inc(B, 8);
    Dec(L, 8);
  end;
  while L > 0 do
  begin
    if A^ <> B^ then
      Exit(False);
    Inc(A);
    Inc(B);
    Dec(L);
  end;
  Result := True;
end;

function TByteMap.Find(P: PAnsiChar; L: Integer; AHash: Cardinal): Integer;
var
  Mask, S: Cardinal;
begin
  Result := -1;
  if Count = 0 then Exit;
  Mask := Length(FSlots) - 1;
  S := AHash and Mask;
  while FSlots[S] > 0 do
  begin
    Result := FSlots[S] - 1;
    if (FHashes[Result] = AHash) and (FLens[Result] = L) and SameBytes(P, PAnsiChar(FData) + FOfs[Result], L) then
      Exit;
    S := (S + 1) and Mask;
  end;
  Result := -1;
end;

procedure TByteMap.Grow;
var
  I, N: Integer;
  Mask, S: Cardinal;
begin
  N := Length(FSlots) * 2;
  if N < 1024 then
    N := 1024;
  FSlots := nil;
  SetLength(FSlots, N);
  Mask := N - 1;
  for I := 0 to Count - 1 do
  begin
    S := FHashes[I] and Mask;
    while FSlots[S] > 0 do
      S := (S + 1) and Mask;
    FSlots[S] := I + 1;
  end;
  SetLength(FHashes, N div 2);
  SetLength(FOfs, N div 2);
  SetLength(FLens, N div 2);
  SetLength(Values, N div 2);
end;

function TByteMap.Add(P: PAnsiChar; L: Integer; AHash: Cardinal; AValue: Integer): Integer;
var
  Mask, S: Cardinal;
  Cap: Int64;
begin
  if Count >= Length(Values) then
    Grow;
  if FDataLen + L > Length(FData) then
  begin
    Cap := Int64(Length(FData)) * 2;
    if Cap < FDataLen + L then
      Cap := FDataLen + L + 4096;
    SetLength(FData, Cap);
  end;
  if L > 0 then
    Move(P^, FData[FDataLen], L);
  Result := Count;
  FHashes[Result] := AHash;
  FOfs[Result] := FDataLen;
  FLens[Result] := L;
  Values[Result] := AValue;
  Inc(FDataLen, L);
  Inc(Count);
  Mask := Length(FSlots) - 1;
  S := AHash and Mask;
  while FSlots[S] > 0 do
    S := (S + 1) and Mask;
  FSlots[S] := Result + 1;
end;

procedure TByteMap.Clear;
begin
  if Count > 0 then
    FillChar(FSlots[0], Length(FSlots) * SizeOf(Integer), 0);
  Count := 0;
  FDataLen := 0;
end;

end.
