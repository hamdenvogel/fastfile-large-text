unit uAgentPrivacyScan;

{
  Personal data in a diagnosis, counted by the host and not by the AI: e-mail, CPF, CNPJ,
  card number and phone. One pass per text file on the parallel block reader
  (uBlockLineScan), with no time limit; the user may stop it and keep the partial count,
  which is reported as such. Memory does not grow with the file (counters plus PRIV_MAX_SAMPLES masked samples per kind). The original values are
  never kept: a sample is masked as soon as it is found. The AI receives only
  PrivacyScanBrief (numbers and lines).
  The same detector masks the texts of the report (PrivacyMaskText).
}

interface

uses
  Classes, SysUtils, Generics.Collections, uAgentLogScan;

const
  PRIV_MAX_SAMPLES = 3;

type
  TPrivacyKind = (pkEmail, pkCpf, pkCnpj, pkCard, pkPhone);

  TPrivacyStat = record
    Count: Int64;
    FirstLine: Int64;
    LastLine: Int64;
    { Already masked, different from each other. }
    Samples: TArray<string>;
    procedure Add(ALineNo: Int64; const AMasked: string);
    procedure Merge(const AOther: TPrivacyStat);
  end;

  TPrivacyFileStat = class
  public
    Path: string;
    Lines: Int64;
    Kinds: array[TPrivacyKind] of TPrivacyStat;
    { Stopped by the user: the numbers cover the first Lines lines. }
    Partial: Boolean;
    { A line longer than FASTFILE_MAX_RAW_LINE_BYTES was cut. }
    LongLine: Boolean;
    function Total: Int64;
    { The kind with the most occurrences. }
    function MainKind: TPrivacyKind;
  end;

  TPrivacyScanResult = class
  public
    { Text files read, most occurrences first. }
    Files: TObjectList<TPrivacyFileStat>;
    { Binary, without access or left out when the user stopped. }
    NotRead: Integer;
    Totals: array[TPrivacyKind] of Int64;
    constructor Create;
    destructor Destroy; override;
    function FilesWithHits: Integer;
  end;

{ False only when cancelled. AState^ = SCAN_STATE_STOP: ends here and keeps what was read. }
function AgentPrivacyScan(AFiles: TStrings; ACancel: PInteger; AResult: TPrivacyScanResult;
  AOnProgress: TAgentScanProgress = nil; AState: PInteger = nil): Boolean;

function PrivacyKindId(AKind: TPrivacyKind): string;
{ Numbers for the privacy specialist (English, not shown in the UI). }
function PrivacyScanBrief(AResult: TPrivacyScanResult; AMaxFiles: Integer = 30): string;

{ Masks e-mails, CPF, CNPJ, cards and phones inside a text. A number with the CPF or CNPJ
  punctuation is masked even when its check digits are wrong. AStrict also masks every run
  of 8 or more digits. Masking twice gives the same text. }
function PrivacyMaskText(const S: string; AStrict: Boolean = False): string;
{ First letter of each word and nothing else: for quotes that may hold names or addresses. }
function PrivacyMaskWords(const S: string): string;

implementation

uses
  Windows, Generics.Defaults, uFastFilePaths, uTextEncoding, uAgentTools, uBlockLineScan;

const
  { A bare number has only its check digits to tell it from an id, and some ids pass by
    chance: 1 in 100 for CPF and CNPJ, 1 in 10 for cards. Below this share of valid numbers
    (%) among the ones with the same shape in the file, they are not counted. }
  BARE_MIN_SHARE: array[TPrivacyKind] of Integer = (0, 5, 5, 30, 0);
  { Samples come from the first occurrences: in a column where every mask is equal, building
    one per value would take longer than finding it. }
  SAMPLE_HITS = 1000;
  MAX_LOCAL = 64;
  MAX_DOMAIN = 253;

type
  TPrivacyHit = record
    Kind: TPrivacyKind;
    Start, Len: Integer; { 0-based }
    Bare: Boolean;       { digits only }
    Valid: Boolean;
  end;

  { Where a sample is in the file, for the saved totals: they keep no text, not even masked.
    Ofs and Len: the bytes to read. Start and HitLen: the value inside them, once narrowed. }
  TPrivacyPlace = record
    Ofs: Int64;
    Len, Start, HitLen: Integer;
  end;

  { One kind in one part. Lines from 1. }
  TPrivacyPartStat = record
    Count, FirstNo, LastNo: Int64;
    Samples: array[0..PRIV_MAX_SAMPLES - 1] of string;
    { Which occurrence of the part gave each sample, from 1. }
    SampleAt: array[0..PRIV_MAX_SAMPLES - 1] of Int64;
    Places: array[0..PRIV_MAX_SAMPLES - 1] of TPrivacyPlace;
    SampleCount: Integer;
    procedure Add(ANo: Int64; const AMasked: string; const APlace: TPrivacyPlace);
  end;

  TPrivacyPart = class(TBlockPart)
  public
    { False: with punctuation or a fixed format. True: digits only. }
    Found: array[Boolean, TPrivacyKind] of TPrivacyPartStat;
    BareSeen: array[TPrivacyKind] of Int64;
  end;

  TPrivacyBlockScanner = class(TBlockLineScanner)
  private
    FEnc: string;
    FWide: Boolean;
    FUtf8: Boolean;
    FFound: array[Boolean, TPrivacyKind] of TPrivacyStat;
    { One for each sample of FFound. }
    FPlaces: array[Boolean, TPrivacyKind, 0..PRIV_MAX_SAMPLES - 1] of TPrivacyPlace;
    FBareSeen: array[TPrivacyKind] of Int64;
    { The file already has all the samples of the kind: the threads stop masking. }
    FNoSample: array[Boolean, TPrivacyKind] of Boolean;
    function Narrow(ALine: PAnsiChar; ALen: Integer): AnsiString;
    { AOfs and ALen: the line P was made from, or the value itself when P is the file. }
    procedure Note(P: PAnsiChar; const H: TPrivacyHit; ANo: Int64; APart: TPrivacyPart;
      const AOfs: Int64; ALen, AStart: Integer);
  protected
    function TotalCounters: TArray<Int64>; override;
    procedure SaveState(AOut: TStream); override;
    function NewPart: TBlockPart; override;
    procedure ScanLines(P: PAnsiChar; ALen: Integer; APart: TBlockPart); override;
    procedure MergePart(APart: TBlockPart; ABaseLine: Int64); override;
  public
    constructor Create(const AEnc: string);
    function TotalsKey: string; override;
    function LoadState(AIn, AFile: TStream; const ACounters: TArray<Int64>;
      const ALines, AStop: Int64): Boolean; override;
    procedure FillStat(AStat: TPrivacyFileStat);
  end;

var
  { Characters where NextHit has something to try. }
  GHitStart: array[AnsiChar] of Boolean;

procedure InitHitStart;
var
  C: AnsiChar;
begin
  for C := Low(AnsiChar) to High(AnsiChar) do
    GHitStart[C] := C in ['@', '+', '(', '0'..'9', 'A'..'Z'];
end;

function Cancelled(AFlag: PInteger): Boolean;
begin
  Result := (AFlag <> nil) and (AFlag^ <> 0);
end;

{ TPrivacyStat }

procedure TPrivacyStat.Add(ALineNo: Int64; const AMasked: string);
var
  I: Integer;
begin
  Inc(Count);
  if FirstLine = 0 then
    FirstLine := ALineNo;
  LastLine := ALineNo;
  if (AMasked = '') or (Length(Samples) >= PRIV_MAX_SAMPLES) then Exit;
  for I := 0 to High(Samples) do
    if Samples[I] = AMasked then Exit;
  SetLength(Samples, Length(Samples) + 1);
  Samples[High(Samples)] := AMasked;
end;

procedure TPrivacyStat.Merge(const AOther: TPrivacyStat);
var
  I: Integer;
  Before, First, Last: Int64;
begin
  if AOther.Count = 0 then Exit;
  First := AOther.FirstLine;
  Last := AOther.LastLine;
  if Count > 0 then
  begin
    if FirstLine < First then First := FirstLine;
    if LastLine > Last then Last := LastLine;
  end;
  Before := Count;
  for I := 0 to High(AOther.Samples) do
    Add(First, AOther.Samples[I]);
  Count := Before + AOther.Count;
  FirstLine := First;
  LastLine := Last;
end;

{ TPrivacyFileStat }

function TPrivacyFileStat.Total: Int64;
var
  K: TPrivacyKind;
begin
  Result := 0;
  for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    Inc(Result, Kinds[K].Count);
end;

function TPrivacyFileStat.MainKind: TPrivacyKind;
var
  K: TPrivacyKind;
begin
  Result := Low(TPrivacyKind);
  for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    if Kinds[K].Count > Kinds[Result].Count then
      Result := K;
end;

{ TPrivacyScanResult }

constructor TPrivacyScanResult.Create;
begin
  inherited Create;
  Files := TObjectList<TPrivacyFileStat>.Create(True);
end;

destructor TPrivacyScanResult.Destroy;
begin
  Files.Free;
  inherited;
end;

function TPrivacyScanResult.FilesWithHits: Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Files.Count - 1 do
    if Files[I].Total > 0 then
      Inc(Result);
end;

{ Detector. It works on bytes: every value it looks for is ASCII, so UTF-8 and the ANSI code
  pages need no decoding. UTF-16/32 lines and strings go through a one-to-one narrow copy. }

function IsDigit(C: AnsiChar): Boolean; inline;
begin
  Result := (C >= '0') and (C <= '9');
end;

function IsAlnum(C: AnsiChar): Boolean; inline;
begin
  Result := ((C >= '0') and (C <= '9')) or ((C >= 'A') and (C <= 'Z')) or
    ((C >= 'a') and (C <= 'z'));
end;

function IsWord(C: AnsiChar): Boolean; inline;
begin
  Result := IsAlnum(C) or (C = '_');
end;

{ Not the tail of a longer number, date, path or identifier. }
function LeftOk(P: PAnsiChar; I: Integer): Boolean;
begin
  Result := True;
  if I = 0 then Exit;
  if IsWord(P[I - 1]) then Exit(False);
  if (P[I - 1] in ['.', '-', '/']) and (I >= 2) and IsDigit(P[I - 2]) then
    Result := False;
end;

function RightOk(P: PAnsiChar; ALen, AEnd: Integer): Boolean;
begin
  Result := True;
  if AEnd >= ALen then Exit;
  if IsWord(P[AEnd]) or (P[AEnd] = '@') then Exit(False);
  if (P[AEnd] in ['.', '-', '/']) and (AEnd + 1 < ALen) and IsDigit(P[AEnd + 1]) then
    Result := False;
end;

{ 9 = digit, A = digit or capital letter, ? = blank or hyphen, anything else is itself. }
function Matches(P: PAnsiChar; ALen, I: Integer; const ATemplate: AnsiString): Boolean;
var
  K: Integer;
  C: AnsiChar;
begin
  Result := False;
  if I + Length(ATemplate) > ALen then Exit;
  for K := 1 to Length(ATemplate) do
  begin
    C := P[I + K - 1];
    case ATemplate[K] of
      '9': if not IsDigit(C) then Exit;
      'A': if not (IsDigit(C) or ((C >= 'A') and (C <= 'Z'))) then Exit;
      '?': if not (C in [' ', '-']) then Exit;
    else
      if C <> ATemplate[K] then Exit;
    end;
  end;
  Result := RightOk(P, ALen, I + Length(ATemplate));
end;

{ Digits and capital letters of the value, without punctuation. }
function Plain(P: PAnsiChar; AStart, ALen: Integer): AnsiString;
var
  I, N: Integer;
begin
  SetLength(Result, ALen);
  N := 0;
  for I := AStart to AStart + ALen - 1 do
    if IsAlnum(P[I]) then
    begin
      Inc(N);
      Result[N] := P[I];
    end;
  SetLength(Result, N);
end;

function AllEqual(const S: AnsiString): Boolean;
var
  I: Integer;
begin
  for I := 2 to Length(S) do
    if S[I] <> S[1] then Exit(False);
  Result := True;
end;

{ Modulo 11 over the first ACount characters, weights 2, 3... from the right up to AMaxWeight. }
function Mod11(const S: AnsiString; ACount, AMaxWeight: Integer): Integer;
var
  I, W, Sum: Integer;
begin
  Sum := 0;
  W := 2;
  for I := ACount downto 1 do
  begin
    Inc(Sum, (Ord(S[I]) - Ord('0')) * W);
    Inc(W);
    if W > AMaxWeight then
      W := 2;
  end;
  Result := Sum mod 11;
  if Result < 2 then
    Result := 0
  else
    Result := 11 - Result;
end;

function CpfOk(const S: AnsiString): Boolean;
begin
  Result := (Length(S) = 11) and not AllEqual(S) and
    (Ord(S[10]) - Ord('0') = Mod11(S, 9, 11)) and (Ord(S[11]) - Ord('0') = Mod11(S, 10, 11));
end;

{ Also the format with letters: each one is worth its character code minus 48. }
function CnpjOk(const S: AnsiString): Boolean;
begin
  Result := (Length(S) = 14) and not AllEqual(S) and
    (Ord(S[13]) - Ord('0') = Mod11(S, 12, 9)) and (Ord(S[14]) - Ord('0') = Mod11(S, 13, 9));
end;

function LuhnOk(const S: AnsiString): Boolean;
var
  I, D, Sum: Integer;
  Twice: Boolean;
begin
  Sum := 0;
  Twice := False;
  for I := Length(S) downto 1 do
  begin
    D := Ord(S[I]) - Ord('0');
    if Twice then
    begin
      D := D * 2;
      if D > 9 then Dec(D, 9);
    end;
    Inc(Sum, D);
    Twice := not Twice;
  end;
  Result := (Sum > 0) and (Sum mod 10 = 0);
end;

{ First digits and length used by the card brands (Visa, Mastercard, Amex, Diners, Discover,
  JCB, Elo, Hipercard). }
function CardShape(const S: AnsiString): Boolean;
var
  N, P2, P3, P4: Integer;
begin
  Result := False;
  N := Length(S);
  if (N < 13) or (N > 19) then Exit;
  P4 := StrToIntDef(string(Copy(S, 1, 4)), 0);
  P3 := P4 div 10;
  P2 := P4 div 100;
  case P2 of
    40..49: Result := N in [13, 16, 19];
    51..55: Result := N = 16;
    34, 37: Result := N = 15;
    36, 38, 39: Result := N = 14;
    30: Result := (N = 14) and (P3 <= 305);
    35: Result := (N = 16) and (P4 >= 3528) and (P4 <= 3589);
    65: Result := N >= 16;
    64: Result := (N >= 16) and (P3 >= 644);
    60: Result := (N = 16) and ((P4 = 6011) or (P4 = 6062));
    22..27: Result := (N = 16) and (P4 >= 2221) and (P4 <= 2720);
    50: Result := (N = 16) and ((P4 = 5041) or (P4 = 5066) or (P4 = 5067) or (P4 = 5090));
    62, 63: Result := (N = 16) and ((P4 = 6277) or (P4 = 6362) or (P4 = 6363));
  end;
end;

procedure SetHit(out H: TPrivacyHit; AKind: TPrivacyKind; AStart, ALen: Integer;
  ABare, AValid: Boolean);
begin
  H.Kind := AKind;
  H.Start := AStart;
  H.Len := ALen;
  H.Bare := ABare;
  H.Valid := AValid;
end;

{ AAt is the position of '@'; ALow, the end of the previous hit. }
function TryEmail(P: PAnsiChar; ALen, ALow, AAt: Integer; out H: TPrivacyHit): Boolean;
var
  L, R, Dot, I: Integer;
  Tld: AnsiString;
begin
  Result := False;
  L := AAt;
  while (L > ALow) and (AAt - L < MAX_LOCAL) and
    (IsWord(P[L - 1]) or (P[L - 1] in ['.', '-', '+', '%']) or (P[L - 1] >= #$80)) do
    Dec(L);
  while (L < AAt) and (P[L] in ['.', '-', '+', '%']) do
    Inc(L);
  if (L = AAt) or (P[AAt - 1] = '.') then Exit;
  R := AAt + 1;
  while (R < ALen) and (R - AAt <= MAX_DOMAIN) and (IsAlnum(P[R]) or (P[R] in ['.', '-'])) do
    Inc(R);
  while (R > AAt + 1) and (P[R - 1] in ['.', '-']) do
    Dec(R);
  if (R = AAt + 1) or not IsAlnum(P[AAt + 1]) then Exit;
  Dot := 0;
  for I := AAt + 2 to R - 1 do
    if P[I] = '.' then
    begin
      if P[I - 1] = '.' then Exit;
      Dot := I;
    end;
  if (Dot = 0) or (R - Dot - 1 < 2) or (R - Dot - 1 > 24) then Exit;
  for I := Dot + 1 to R - 1 do
    if IsDigit(P[I]) or (P[I] = '-') then Exit;
  { logo@2x.png is a file name. }
  SetString(Tld, P + Dot + 1, R - Dot - 1);
  if (R - Dot - 1 <= 4) and (Pos(' ' + LowerCase(string(Tld)) + ' ',
    ' png jpg jpeg gif svg webp ') > 0) then Exit;
  SetHit(H, pkEmail, L, R - L, False, True);
  Result := True;
end;

{ +55 11 98765-4321: 10 to 15 digits, in groups. }
function TryPlusPhone(P: PAnsiChar; ALen, I: Integer; out H: TPrivacyHit): Boolean;
var
  J, G, Digits, LastEnd: Integer;

  function PairEnds(AFrom: Integer): Boolean;
  begin
    Result := (AFrom + 1 < ALen) and IsDigit(P[AFrom]) and IsDigit(P[AFrom + 1]) and
      ((AFrom + 2 >= ALen) or not (IsWord(P[AFrom + 2]) or (P[AFrom + 2] in [' ', '-', '.', '/', ':'])));
  end;

begin
  Result := False;
  if (I > 0) and IsWord(P[I - 1]) then Exit;
  if (I + 1 >= ALen) or not (P[I + 1] in ['1'..'9']) then Exit;
  J := I + 1;
  Digits := 0;
  LastEnd := 0;
  while J < ALen do
  begin
    G := J;
    while (J < ALen) and IsDigit(P[J]) do
      Inc(J);
    if (J = G) or (Digits + J - G > 15) then Break;
    Inc(Digits, J - G);
    LastEnd := J;
    if (J < ALen) and (P[J] in [' ', '-', '.', '(', ')']) then
    begin
      { With 10 digits the number may be complete: after a blank, only a final pair of digits
        still belongs to it. Anything longer is the next number. }
      if (Digits >= 10) and (P[J] = ' ') and not PairEnds(J + 1) then Break;
      Inc(J);
      if (J < ALen) and (P[J] in [' ', '(']) then
        Inc(J);
      { Parentheses hold the area code, right after the country code. }
      if (P[J - 1] = '(') and (Digits > 3) then Break;
    end
    else
      Break;
  end;
  if (Digits < 10) or ((LastEnd < ALen) and (IsWord(P[LastEnd]) or (P[LastEnd] = '@'))) then Exit;
  SetHit(H, pkPhone, I, LastEnd - I, False, True);
  Result := True;
end;

function TryParenPhone(P: PAnsiChar; ALen, I: Integer; out H: TPrivacyHit): Boolean;
const
  T: array[0..7] of AnsiString = ('(99) 99999?9999', '(99) 9999?9999', '(99)99999?9999',
    '(99)9999?9999', '(99) 9 9999?9999', '(999) 999?9999', '(999)999?9999', '(99) 999999999');
var
  K: Integer;
begin
  Result := False;
  if (I + 1 >= ALen) or not IsDigit(P[I + 1]) then Exit;
  for K := Low(T) to High(T) do
    if Matches(P, ALen, I, T[K]) then
    begin
      SetHit(H, pkPhone, I, Length(T[K]), False, True);
      Exit(True);
    end;
end;

{ I starts a word: digit or capital letter. }
function TryNumber(P: PAnsiChar; ALen, I: Integer; out H: TPrivacyHit): Boolean;
const
  CPF: array[0..1] of AnsiString = ('999.999.999-99', '999999999-99');
  CNPJ: array[0..1] of AnsiString = ('AA.AAA.AAA/AAAA-99', '99999999/9999-99');
  CARD: array[0..1] of AnsiString = ('9999?9999?9999?9999', '9999?999999?99999');
var
  K, E: Integer;
  S: AnsiString;
begin
  Result := False;
  { Most words end here: the first group of every format below has one of these sizes. }
  if (I + 11 > ALen) then Exit;
  if P[I + 2] <> '.' then
  begin
    E := I;
    while (E < ALen) and (E - I < 11) and IsDigit(P[E]) do
      Inc(E);
    if not ((E - I) in [2, 3, 4, 8, 9, 11]) then Exit;
  end;
  for K := 0 to 1 do
    if Matches(P, ALen, I, CNPJ[K]) then
    begin
      SetHit(H, pkCnpj, I, Length(CNPJ[K]), False, CnpjOk(Plain(P, I, Length(CNPJ[K]))));
      Exit(True);
    end;
  if not IsDigit(P[I]) then Exit;
  for K := 0 to 1 do
    if Matches(P, ALen, I, CPF[K]) then
    begin
      SetHit(H, pkCpf, I, Length(CPF[K]), False, CpfOk(Plain(P, I, Length(CPF[K]))));
      Exit(True);
    end;
  for K := 0 to 1 do
    if Matches(P, ALen, I, CARD[K]) then
    begin
      S := Plain(P, I, Length(CARD[K]));
      if CardShape(S) then
      begin
        SetHit(H, pkCard, I, Length(CARD[K]), False, LuhnOk(S));
        Exit(True);
      end;
    end;
  if (Matches(P, ALen, I, '99 99999-9999') and (P[I + 3] = '9')) then
  begin
    SetHit(H, pkPhone, I, 13, False, True);
    Exit(True);
  end;
  if Matches(P, ALen, I, '999-999-9999') and (P[I] >= '2') then
  begin
    SetHit(H, pkPhone, I, 12, False, True);
    Exit(True);
  end;
  E := I;
  while (E < ALen) and IsDigit(P[E]) do
    Inc(E);
  if (E - I < 11) or (E - I > 19) or not RightOk(P, ALen, E) then Exit;
  SetString(S, P + I, E - I);
  if (Length(S) = 14) and CnpjOk(S) then
    SetHit(H, pkCnpj, I, 14, True, True)
  else if CardShape(S) and ((Length(S) <> 14) or LuhnOk(S)) then
    SetHit(H, pkCard, I, E - I, True, LuhnOk(S))
  else if Length(S) = 14 then
    SetHit(H, pkCnpj, I, 14, True, False)
  else if Length(S) = 11 then
    SetHit(H, pkCpf, I, 11, True, CpfOk(S))
  else
    Exit;
  Result := True;
end;

{ P may hold several lines: no value contains a line break, and at both ends of a value a
  break counts the same as the end of the text.
  Next value at or after APos; APos moves to its end. Hits with Valid = False are numbers with
  the right shape and wrong check digits. }
function NextHit(P: PAnsiChar; ALen: Integer; var APos: Integer; out H: TPrivacyHit): Boolean;
var
  I, Low: Integer;
begin
  Low := APos;
  I := APos;
  while I < ALen do
  begin
    Result := False;
    if not GHitStart[P[I]] then
    begin
      Inc(I);
      Continue;
    end;
    case P[I] of
      '@': Result := TryEmail(P, ALen, Low, I, H);
      '+': Result := TryPlusPhone(P, ALen, I, H);
      '(': Result := TryParenPhone(P, ALen, I, H);
      '0'..'9', 'A'..'Z':
        begin
          if LeftOk(P, I) then
            Result := TryNumber(P, ALen, I, H);
          if not Result then
            while (I + 1 < ALen) and IsWord(P[I + 1]) do
              Inc(I);
        end;
    end;
    if Result then
    begin
      APos := H.Start + H.Len;
      Exit;
    end;
    Inc(I);
  end;
  APos := ALen;
  Result := False;
end;

{ Only ASCII characters are kept, so the value can come from any encoding. }
function MaskHit(P: PAnsiChar; const H: TPrivacyHit): string;
var
  I, At, Dot, Keep: Integer;
  C: AnsiChar;
begin
  Result := '';
  if H.Kind = pkEmail then
  begin
    At := H.Start;
    while P[At] <> '@' do
      Inc(At);
    Dot := H.Start + H.Len - 1;
    while P[Dot] <> '.' do
      Dec(Dot);
    if (At - H.Start >= 3) and IsAlnum(P[H.Start]) then
      Result := Char(P[H.Start]);
    Result := Result + '***@***';
    for I := Dot to H.Start + H.Len - 1 do
      Result := Result + Char(P[I]);
    Exit;
  end;
  if H.Kind = pkCard then
    Keep := 4
  else
    Keep := 2;
  for I := H.Start + H.Len - 1 downto H.Start do
  begin
    C := P[I];
    if IsAlnum(C) then
    begin
      if Keep <= 0 then
        C := '*';
      Dec(Keep);
    end;
    Result := Char(C) + Result;
  end;
end;

{ Same length as S, so positions match. }
function NarrowText(const S: string): AnsiString;
var
  I: Integer;
begin
  SetLength(Result, Length(S));
  for I := 1 to Length(S) do
    if Ord(S[I]) < 128 then
      Result[I] := AnsiChar(Ord(S[I]))
    else
      Result[I] := #$80;
end;

{ TPrivacyPartStat }

procedure TPrivacyPartStat.Add(ANo: Int64; const AMasked: string; const APlace: TPrivacyPlace);
var
  I: Integer;
begin
  Inc(Count);
  if FirstNo = 0 then
    FirstNo := ANo;
  LastNo := ANo;
  if (AMasked = '') or (SampleCount >= PRIV_MAX_SAMPLES) then Exit;
  for I := 0 to SampleCount - 1 do
    if Samples[I] = AMasked then Exit;
  Samples[SampleCount] := AMasked;
  SampleAt[SampleCount] := Count;
  Places[SampleCount] := APlace;
  Inc(SampleCount);
end;

{ TPrivacyBlockScanner }

constructor TPrivacyBlockScanner.Create(const AEnc: string);
begin
  inherited Create;
  FEnc := AEnc;
  FWide := IsWideEncoding(AEnc);
  FUtf8 := IsUtf8Encoding(AEnc);
end;

function TPrivacyBlockScanner.NewPart: TBlockPart;
begin
  Result := TPrivacyPart.Create;
end;

function TPrivacyBlockScanner.Narrow(ALine: PAnsiChar; ALen: Integer): AnsiString;
var
  Raw: AnsiString;
begin
  { The line break is one byte: the other bytes of a wide break stay on the next line. }
  if (ALen mod 4 <> 0) and IsUtf32LEEncoding(FEnc) then
  begin
    Inc(ALine, ALen mod 4);
    Dec(ALen, ALen mod 4);
  end;
  SetString(Raw, ALine, ALen);
  Result := NarrowText(FileBytesToUnicodeText(AlignWideLine(Raw, FEnc), FEnc));
end;

procedure TPrivacyBlockScanner.Note(P: PAnsiChar; const H: TPrivacyHit; ANo: Int64;
  APart: TPrivacyPart; const AOfs: Int64; ALen, AStart: Integer);
var
  Masked: string;
  Place: TPrivacyPlace;
begin
  Place.Ofs := AOfs;
  Place.Len := ALen;
  Place.Start := AStart;
  Place.HitLen := H.Len;
  Masked := '';
  with APart.Found[H.Bare, H.Kind] do
  begin
    if (Count < SAMPLE_HITS) and (SampleCount < PRIV_MAX_SAMPLES) and
       not FNoSample[H.Bare, H.Kind] then
      Masked := MaskHit(P, H);
    Add(ANo, Masked, Place);
  end;
end;

procedure TPrivacyBlockScanner.ScanLines(P: PAnsiChar; ALen: Integer; APart: TBlockPart);
var
  Part: TPrivacyPart;
  At, CountedTo, LineEnd, N, Raw: Integer;
  No, Base: Int64;
  H: TPrivacyHit;
  S: AnsiString;

  function Next(AText: PAnsiChar; ATextLen: Integer; var APos: Integer): Boolean;
  begin
    Result := NextHit(AText, ATextLen, APos, H);
    if Result and H.Bare then
      Inc(Part.BareSeen[H.Kind]);
  end;

begin
  Part := TPrivacyPart(APart);
  No := 1;
  if FWide then
  begin
    { Line by line: each one is decoded on its own. }
    At := 0;
    while (At < ALen) and not Aborted do
    begin
      LineEnd := BlockFindByte(P, At, ALen, Term);
      if LineEnd < 0 then
        LineEnd := ALen;
      N := LineEnd - At;
      if (N > 0) and (P[LineEnd - 1] = #13) then
        Dec(N);
      if N > 0 then
      begin
        S := Narrow(P + At, N);
        Raw := N;
        N := 0;
        while (N < Length(S)) and Next(PAnsiChar(S), Length(S), N) do
          if H.Valid then
            Note(PAnsiChar(S), H, No, Part, Part.BaseOfs + At, Raw, H.Start);
      end;
      Inc(No);
      At := LineEnd + 1;
    end;
    Exit;
  end;

  Base := Part.BaseOfs;
  if Part.AtStart and FUtf8 and (ALen >= 3) and (P[0] = #$EF) and (P[1] = #$BB) and
     (P[2] = #$BF) then
  begin
    Inc(P, 3);
    Dec(ALen, 3);
    Inc(Base, 3);
  end;
  At := 0;
  CountedTo := 0;
  while not Aborted and Next(P, ALen, At) do
    if H.Valid then
    begin
      Inc(No, BlockCountByte(P + CountedTo, H.Start - CountedTo, Term));
      CountedTo := H.Start;
      Note(P, H, No, Part, Base + H.Start, H.Len, 0);
    end;
end;

procedure TPrivacyBlockScanner.MergePart(APart: TBlockPart; ABaseLine: Int64);
var
  B: Boolean;
  K: TPrivacyKind;
  Part: TPrivacyPart;

  { The same samples as reading the file in order: different from each other, taken from the
    first SAMPLE_HITS occurrences of the file. }
  procedure MergeStat(const AFrom: TPrivacyPartStat; var ATo: TPrivacyStat;
    var APlaces: array of TPrivacyPlace);
  var
    I, J: Integer;
    Known: Boolean;
  begin
    if AFrom.Count = 0 then Exit;
    for I := 0 to AFrom.SampleCount - 1 do
    begin
      if (Length(ATo.Samples) >= PRIV_MAX_SAMPLES) or
         (ATo.Count + AFrom.SampleAt[I] > SAMPLE_HITS) then Break;
      Known := False;
      for J := 0 to High(ATo.Samples) do
        Known := Known or (ATo.Samples[J] = AFrom.Samples[I]);
      if not Known then
      begin
        ATo.Samples := ATo.Samples + [AFrom.Samples[I]];
        APlaces[High(ATo.Samples)] := AFrom.Places[I];
      end;
    end;
    Inc(ATo.Count, AFrom.Count);
    if ATo.FirstLine = 0 then
      ATo.FirstLine := ABaseLine + AFrom.FirstNo;
    ATo.LastLine := ABaseLine + AFrom.LastNo;
  end;

begin
  Part := TPrivacyPart(APart);
  for B := False to True do
    for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    begin
      MergeStat(Part.Found[B, K], FFound[B, K], FPlaces[B, K]);
      FNoSample[B, K] := (FFound[B, K].Count >= SAMPLE_HITS) or
        (Length(FFound[B, K].Samples) >= PRIV_MAX_SAMPLES);
    end;
  for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    Inc(FBareSeen[K], Part.BareSeen[K]);
end;

function TPrivacyBlockScanner.TotalsKey: string;
begin
  Result := 'privacy1|' + FEnc;
end;

function TPrivacyBlockScanner.TotalCounters: TArray<Int64>;
var
  B: Boolean;
  K: TPrivacyKind;
begin
  Result := nil;
  for B := False to True do
    for K := Low(TPrivacyKind) to High(TPrivacyKind) do
      Result := Result + [FFound[B, K].Count];
  for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    Result := Result + [FBareSeen[K]];
end;

procedure TPrivacyBlockScanner.SaveState(AOut: TStream);
var
  B: Boolean;
  K: TPrivacyKind;
  I: Integer;
begin
  for B := False to True do
    for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    begin
      TotalsPut(AOut, FFound[B, K].FirstLine);
      TotalsPut(AOut, FFound[B, K].LastLine);
      TotalsPut(AOut, Length(FFound[B, K].Samples));
      for I := 0 to High(FFound[B, K].Samples) do
      begin
        TotalsPut(AOut, FPlaces[B, K, I].Ofs);
        TotalsPut(AOut, FPlaces[B, K, I].Len);
        TotalsPut(AOut, FPlaces[B, K, I].Start);
        TotalsPut(AOut, FPlaces[B, K, I].HitLen);
      end;
    end;
end;

function TPrivacyBlockScanner.LoadState(AIn, AFile: TStream; const ACounters: TArray<Int64>;
  const ALines, AStop: Int64): Boolean;
const
  KINDS = Ord(High(TPrivacyKind)) + 1;
var
  Found: array[Boolean, TPrivacyKind] of TPrivacyStat;
  Places: array[Boolean, TPrivacyKind, 0..PRIV_MAX_SAMPLES - 1] of TPrivacyPlace;
  B: Boolean;
  K: TPrivacyKind;
  I, N, At: Integer;
  Pl: TPrivacyPlace;
  S: AnsiString;
  H: TPrivacyHit;
begin
  Result := False;
  if Length(ACounters) <> KINDS * 3 then Exit;
  for B := False to True do
    for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    begin
      Found[B, K].Count := ACounters[Ord(B) * KINDS + Ord(K)];
      Found[B, K].FirstLine := TotalsGet(AIn, 0, ALines);
      Found[B, K].LastLine := TotalsGet(AIn, Found[B, K].FirstLine, ALines);
      N := TotalsGet(AIn, 0, PRIV_MAX_SAMPLES);
      if (N > 0) <> (Found[B, K].Count > 0) then Exit;
      SetLength(Found[B, K].Samples, N);
      for I := 0 to N - 1 do
      begin
        Pl.Ofs := TotalsGet(AIn, 0, AStop);
        Pl.Len := TotalsGet(AIn, 0, AStop - Pl.Ofs);
        Pl.Start := TotalsGet(AIn, 0, Pl.Len);
        Pl.HitLen := TotalsGet(AIn, 1, Pl.Len);
        S := TotalsFileBytes(AFile, Pl.Ofs, Pl.Len);
        if FWide then
          S := Narrow(PAnsiChar(S), Length(S));
        { The same value must be found again there: otherwise the file is another one. }
        At := Pl.Start;
        if not NextHit(PAnsiChar(S), Length(S), At, H) or (H.Start <> Pl.Start) or
           (H.Len <> Pl.HitLen) or (H.Kind <> K) or (H.Bare <> B) or not H.Valid then Exit;
        Places[B, K, I] := Pl;
        Found[B, K].Samples[I] := MaskHit(PAnsiChar(S), H);
      end;
    end;
  for B := False to True do
    for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    begin
      FFound[B, K] := Found[B, K];
      for I := 0 to PRIV_MAX_SAMPLES - 1 do
        FPlaces[B, K, I] := Places[B, K, I];
    end;
  for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    FBareSeen[K] := ACounters[2 * KINDS + Ord(K)];
  Result := True;
end;

procedure TPrivacyBlockScanner.FillStat(AStat: TPrivacyFileStat);
var
  K: TPrivacyKind;
begin
  AStat.Lines := Lines;
  for K := Low(TPrivacyKind) to High(TPrivacyKind) do
  begin
    AStat.Kinds[K] := FFound[False, K];
    if (FFound[True, K].Count > 0) and
       (FFound[True, K].Count * 100 >= FBareSeen[K] * BARE_MIN_SHARE[K]) then
      AStat.Kinds[K].Merge(FFound[True, K]);
  end;
end;

function AgentPrivacyScan(AFiles: TStrings; ACancel: PInteger; AResult: TPrivacyScanResult;
  AOnProgress: TAgentScanProgress; AState: PInteger): Boolean;
var
  I: Integer;
  Path, Enc: string;
  Ok: Boolean;
  K: TPrivacyKind;
  Scan: TPrivacyBlockScanner;
  Probe: TAgentScanProbe;
  Stat: TPrivacyFileStat;
begin
  AResult.Files.Clear;
  AResult.NotRead := 0;
  for K := Low(TPrivacyKind) to High(TPrivacyKind) do
    AResult.Totals[K] := 0;
  Result := not Cancelled(ACancel);
  if not Result or (AFiles = nil) then Exit;
  for I := 0 to AFiles.Count - 1 do
  begin
    if Cancelled(ACancel) then Exit(False);
    if ScanStopWanted(AState) then
    begin
      Inc(AResult.NotRead);
      Continue;
    end;
    Path := AFiles[I];
    Stat := TPrivacyFileStat.Create;
    try
      Stat.Path := Path;
      Ok := False;
      try
        if FileExists(Path) then
        begin
          Enc := DetectTextFileEncoding(Path);
          if not LooksBinary(Path, Enc) then
          begin
            Probe := nil;
            Scan := TPrivacyBlockScanner.Create(Enc);
            try
              Probe := TAgentScanProbe.Create(ACancel, AState, Path, I + 1, AFiles.Count, AOnProgress);
              Ok := FastFileRunBlockScan(Path, Scan, Probe.Tick);
              if not Ok and Probe.Stopped and not Scan.Failed and (Scan.Lines > 0) then
              begin
                Ok := True;
                Stat.Partial := True;
              end;
              Stat.LongLine := FastFileScanLineWasCut;
              Scan.FillStat(Stat);
            finally
              Probe.Free;
              Scan.Free;
            end;
          end;
        end;
      except
        { Locked or unreadable file: reported in NotRead. }
        on E: Exception do Ok := False;
      end;
      if Cancelled(ACancel) then Exit(False);
      if not Ok then
      begin
        Inc(AResult.NotRead);
        Continue;
      end;
      for K := Low(TPrivacyKind) to High(TPrivacyKind) do
        Inc(AResult.Totals[K], Stat.Kinds[K].Count);
      AResult.Files.Add(Stat);
      Stat := nil;
    finally
      Stat.Free;
    end;
  end;
  AResult.Files.Sort(TComparer<TPrivacyFileStat>.Construct(
    function(const A, B: TPrivacyFileStat): Integer
    begin
      if A.Total > B.Total then Result := -1
      else if A.Total < B.Total then Result := 1
      else Result := CompareText(A.Path, B.Path);
    end));
end;

function PrivacyKindId(AKind: TPrivacyKind): string;
begin
  case AKind of
    pkEmail: Result := 'email';
    pkCpf: Result := 'cpf';
    pkCnpj: Result := 'cnpj';
    pkCard: Result := 'card';
  else
    Result := 'phone';
  end;
end;

function PrivacyScanBrief(AResult: TPrivacyScanResult; AMaxFiles: Integer): string;
var
  SL: TStringList;
  I, Shown: Integer;
  F: TPrivacyFileStat;
  K: TPrivacyKind;
  S: string;
begin
  Result := '';
  if (AResult = nil) or ((AResult.Files.Count = 0) and (AResult.NotRead = 0)) then Exit;
  SL := TStringList.Create;
  try
    S := Format('text files read=%d not_read=%d', [AResult.Files.Count, AResult.NotRead]);
    for K := Low(TPrivacyKind) to High(TPrivacyKind) do
      S := S + Format(' %s=%d', [PrivacyKindId(K), AResult.Totals[K]]);
    SL.Add(S + ' (cpf, cnpj and card only with valid check digits)');
    Shown := 0;
    for I := 0 to AResult.Files.Count - 1 do
    begin
      F := AResult.Files[I];
      if F.Total = 0 then Break;
      if Shown >= AMaxFiles then
      begin
        SL.Add('... more files with fewer occurrences');
        Break;
      end;
      Inc(Shown);
      S := F.Path + ': lines=' + IntToStr(F.Lines);
      if F.Partial then
        S := S + ' (partial, stopped by the user)';
      if F.LongLine then
        S := S + ' (a line longer than ' + IntToStr(FASTFILE_MAX_RAW_LINE_BYTES) +
          ' bytes was cut)';
      for K := Low(TPrivacyKind) to High(TPrivacyKind) do
        if F.Kinds[K].Count > 0 then
          S := S + Format(' %s=%d (first line %d, last line %d)',
            [PrivacyKindId(K), F.Kinds[K].Count, F.Kinds[K].FirstLine, F.Kinds[K].LastLine]);
      SL.Add(S);
    end;
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

function MaskDigitRuns(const S: string): string;
var
  I, Start: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    Start := I;
    while (I <= Length(S)) and CharInSet(S[I], ['0'..'9']) do
      Inc(I);
    if I - Start >= 8 then
      Result := Result + '****'
    else if I > Start then
      Result := Result + Copy(S, Start, I - Start)
    else
    begin
      Result := Result + S[I];
      Inc(I);
    end;
  end;
end;

function PrivacyMaskText(const S: string; AStrict: Boolean): string;
var
  A: AnsiString;
  P: PAnsiChar;
  Pos, Done: Integer;
  H: TPrivacyHit;
begin
  Result := '';
  if S = '' then Exit;
  A := NarrowText(S);
  P := PAnsiChar(A);
  Pos := 0;
  Done := 0;
  while NextHit(P, Length(A), Pos, H) do
    if H.Valid or not H.Bare then
    begin
      Result := Result + Copy(S, Done + 1, H.Start - Done) + MaskHit(P, H);
      Done := H.Start + H.Len;
    end;
  Result := Result + Copy(S, Done + 1, MaxInt);
  if AStrict then
    Result := MaskDigitRuns(Result);
end;

function PrivacyMaskWords(const S: string): string;
var
  I, Start: Integer;

  function InWord(C: Char): Boolean;
  begin
    Result := CharInSet(C, ['0'..'9', 'A'..'Z', 'a'..'z', '_', '*']) or (Ord(C) > 127);
  end;

begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    Start := I;
    while (I <= Length(S)) and InWord(S[I]) do
      Inc(I);
    if I = Start then
    begin
      Result := Result + S[I];
      Inc(I);
      Continue;
    end;
    if (I - Start >= 3) and not CharInSet(S[Start], ['0'..'9', '*']) and
       not ((Ord(S[Start]) >= $D800) and (Ord(S[Start]) <= $DFFF)) then
      Result := Result + S[Start];
    Result := Result + '***';
  end;
end;

initialization
  InitHitStart;

end.
