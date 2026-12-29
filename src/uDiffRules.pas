unit uDiffRules;

{ Regras do FastMerge por coluna e por valor, usadas na comparacao por linhas (uHugeDiff) e na
  comparacao por chave (uKeyDiff): colunas ignoradas, data/hora ignorada, numeros comparados pelo
  valor (10,00 = 10.0) e tolerancia numerica. Trabalham nos bytes da linha (8 bits ou UTF-8), sem
  a quebra. Um campo entre aspas pode ter o separador; nao pode ter quebra de linha.

  Numeros que so' parecem numero ficam como texto: com zero a esquerda (codigos) e com um unico
  separador seguido de tres digitos (1.000), quando o arquivo nao mostra qual e' o decimal. }

{$POINTERMATH ON}
{$Q-}
{$R-}

interface

uses
  System.SysUtils;

type
  TDiffRules = record
    Delim: Char;            { #0: descobrir pelo arquivo }
    Fixed: Boolean;         { colunas por posicao: 1-10,25-30 }
    Header: Boolean;        { a primeira linha tem os nomes das colunas }
    Ignore: string;         { colunas ignoradas: numeros, faixas ou nomes }
    IgnoreDates, ByValue: Boolean;
    Tolerance: Double;      { 0 = sem tolerancia }
    function Active: Boolean;
    class function Default: TDiffRules; static;
  end;

  TDiffColRange = record
    A, B: Integer;          { 1-based, inclusive }
  end;
  TDiffColRanges = TArray<TDiffColRange>;

  { Uma coluna que nao existe ou uma faixa mal escrita. Message = o trecho. }
  EDiffRule = class(Exception);

  { Um por arquivo e por thread: guarda areas de trabalho. }
  TDiffRuleSet = class
  private
    FRules: TDiffRules;
    FDelim: Byte;
    FSplit: Boolean;
    FIgnore: TDiffColRanges;
    FUtf8: Boolean;
    FA, FB: TArray<NativeInt>;
    FOut: TBytes;
    FLen: NativeInt;
    procedure Put(P: PByte; N: NativeInt);
    procedure PutByte(B: Byte);
    procedure Text(P: PByte; N: NativeInt);
  public
    { Com True, cada numero vira uma marca no texto e o valor vai para Nums. }
    Collect: Boolean;
    { Campo entre aspas igual ao mesmo sem aspas; espacos nas pontas do campo fora. }
    StripQuotes, TrimFields: Boolean;
    { Separador decimal do arquivo; #0 = nao se sabe. }
    Decimal: Char;
    Nums: TArray<Double>;
    NumCount: Integer;
    constructor Create(const ARules: TDiffRules; const ADelim: Char; const AIgnore: TDiffColRanges;
      AUtf8: Boolean);
    { Texto da linha depois das regras, em Buffer. }
    function Canon(P: PByte; N: NativeInt): NativeInt;
    function Buffer: PByte;
    { So' um pedaco (um campo), sem tratar colunas. }
    function CanonField(P: PByte; N: NativeInt): NativeInt;
    function Split(P: PByte; N: NativeInt): Integer;
    { Campo I (a partir de 0) da ultima linha dividida: [A, B). }
    procedure Field(I: Integer; out A, B: NativeInt);
    function Ignored(ACol: Integer): Boolean;
    property Delim: Byte read FDelim;
  end;

{ Separador mais provavel das primeiras linhas, ou #0. }
function DiffGuessDelim(const ALines: TArray<string>): Char;
{ Separador decimal, pelos numeros das primeiras linhas, ou #0. }
function DiffGuessDecimal(const ALines: TArray<string>; ADelim: Char): Char;
function DiffSplitText(const S: string; ADelim: Char): TArray<string>;
{ '1,3-5' ou nomes do cabecalho. Vazio = nenhuma. }
function DiffParseCols(const ASpec: string; const AHeader: TArray<string>): TDiffColRanges;
function DiffInCols(const ACols: TDiffColRanges; ACol: Integer): Boolean;

implementation

uses
  System.Math;

const
  cMark = 2;
  cSep = 31;

{ TDiffRules }

class function TDiffRules.Default: TDiffRules;
begin
  Result := System.Default(TDiffRules);
end;

function TDiffRules.Active: Boolean;
begin
  Result := (Trim(Ignore) <> '') or IgnoreDates or ByValue or (Tolerance > 0);
end;

{ --- texto ------------------------------------------------------------------ }

function DiffSplitText(const S: string; ADelim: Char): TArray<string>;
var
  I, F, N: Integer;
  Q: Boolean;
  T: string;
begin
  Result := nil;
  N := 0;
  F := 1;
  Q := False;
  for I := 1 to Length(S) + 1 do
  begin
    if (I <= Length(S)) and (S[I] = '"') and (Q or (I = F)) then
    begin
      Q := not Q;
      Continue;
    end;
    { Aspas de fechar seguidas de outra: aspas dentro do campo. }
    if (I <= Length(S)) and (S[I] = '"') and (S[I - 1] = '"') then
    begin
      Q := True;
      Continue;
    end;
    if (I > Length(S)) or ((S[I] = ADelim) and not Q) then
    begin
      T := Copy(S, F, I - F);
      if (Length(T) >= 2) and (T[1] = '"') and (T[Length(T)] = '"') then
        T := StringReplace(Copy(T, 2, Length(T) - 2), '""', '"', [rfReplaceAll]);
      if N >= Length(Result) then SetLength(Result, Max(16, N * 2));
      Result[N] := T;
      Inc(N);
      F := I + 1;
      Q := False;
    end;
  end;
  SetLength(Result, N);
end;

function DiffGuessDelim(const ALines: TArray<string>): Char;
const
  cTry: array[0..3] of Char = (';', #9, '|', ',');
var
  C: Char;
  L: string;
  N, First, Good, Best, Seen: Integer;
begin
  Result := #0;
  Best := 0;
  for C in cTry do
  begin
    First := 0;
    Good := 0;
    Seen := 0;
    for L in ALines do
    begin
      if L = '' then Continue;
      Inc(Seen);
      N := Length(DiffSplitText(L, C));
      if First = 0 then First := N;
      if (N = First) and (N > 1) then Inc(Good);
    end;
    { Quase todas as linhas com o mesmo numero de campos. }
    if (Seen > 0) and (Good * 10 >= Seen * 9) and (First > Best) then
    begin
      Best := First;
      Result := C;
    end;
  end;
end;

function DiffGuessDecimal(const ALines: TArray<string>; ADelim: Char): Char;
var
  L: string;
  I, F, N, Dot, Comma: Integer;

  function Digit(K: Integer): Boolean;
  begin
    Result := (K >= 1) and (K <= Length(L)) and (L[K] >= '0') and (L[K] <= '9');
  end;

begin
  Dot := 0;
  Comma := 0;
  for L in ALines do
  begin
    I := 1;
    while I <= Length(L) do
    begin
      if not Digit(I) then
      begin
        Inc(I);
        Continue;
      end;
      { Um numero: digitos com pontos e virgulas entre eles. }
      F := 0;
      N := 0;
      while Digit(I) or ((I <= Length(L)) and CharInSet(L[I], ['.', ',']) and (L[I] <> ADelim) and
        Digit(I + 1)) do
      begin
        if not Digit(I) then
        begin
          if (F = 0) or (L[I] <> L[F]) then Inc(N) else N := 99;
          F := I;
        end;
        Inc(I);
      end;
      { Dois separadores diferentes, ou um so' que nao separa milhar. }
      if (F > 0) and ((N = 2) or ((N = 1) and (I - F <> 4))) then
        if L[F] = '.' then Inc(Dot) else Inc(Comma);
    end;
  end;
  Result := #0;
  if (Dot > 0) and (Comma = 0) then Result := '.'
  else if (Comma > 0) and (Dot = 0) then Result := ',';
end;

function DiffParseCols(const ASpec: string; const AHeader: TArray<string>): TDiffColRanges;
var
  Part, T: string;
  R: TDiffColRange;
  I, P: Integer;
  Ok: Boolean;
begin
  Result := nil;
  for Part in ASpec.Split([',', ';']) do
  begin
    T := Trim(Part);
    if T = '' then Continue;
    Ok := False;
    { O nome vem primeiro: uma coluna pode se chamar "2024". }
    for I := 0 to High(AHeader) do
      if AnsiSameText(Trim(AHeader[I]), T) then
      begin
        R.A := I + 1;
        R.B := I + 1;
        Ok := True;
        Break;
      end;
    if not Ok then
    begin
      P := Pos('-', T);
      if P > 0 then
        Ok := TryStrToInt(Trim(Copy(T, 1, P - 1)), R.A) and TryStrToInt(Trim(Copy(T, P + 1, MaxInt)), R.B)
      else
      begin
        Ok := TryStrToInt(T, R.A);
        R.B := R.A;
      end;
      Ok := Ok and (R.A >= 1) and (R.B >= R.A);
    end;
    if not Ok then raise EDiffRule.Create(T);
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := R;
  end;
end;

function DiffInCols(const ACols: TDiffColRanges; ACol: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(ACols) do
    if (ACol >= ACols[I].A) and (ACol <= ACols[I].B) then Exit(True);
  Result := False;
end;

{ TDiffRuleSet }

constructor TDiffRuleSet.Create(const ARules: TDiffRules; const ADelim: Char;
  const AIgnore: TDiffColRanges; AUtf8: Boolean);
begin
  inherited Create;
  FRules := ARules;
  FDelim := Byte(Ord(ADelim));
  FIgnore := AIgnore;
  FUtf8 := AUtf8;
  FSplit := not ARules.Fixed and (ADelim <> #0);
end;

function TDiffRuleSet.Buffer: PByte;
begin
  if Length(FOut) = 0 then SetLength(FOut, 256);
  Result := @FOut[0];
end;

function TDiffRuleSet.Ignored(ACol: Integer): Boolean;
begin
  Result := DiffInCols(FIgnore, ACol);
end;

procedure TDiffRuleSet.Put(P: PByte; N: NativeInt);
begin
  if N <= 0 then Exit;
  if FLen + N > Length(FOut) then SetLength(FOut, (FLen + N) * 2 + 256);
  Move(P^, FOut[FLen], N);
  Inc(FLen, N);
end;

procedure TDiffRuleSet.PutByte(B: Byte);
begin
  if FLen >= Length(FOut) then SetLength(FOut, FLen * 2 + 256);
  FOut[FLen] := B;
  Inc(FLen);
end;

function IsDigit(B: Byte): Boolean; inline;
begin
  Result := (B >= 48) and (B <= 57);
end;

function IsWord(B: Byte): Boolean; inline;
begin
  Result := IsDigit(B) or ((B or 32 >= 97) and (B or 32 <= 122)) or (B = 95) or (B >= 128);
end;

function Digits(P: PByte; N, I: NativeInt): NativeInt;
begin
  Result := I;
  while (Result < N) and IsDigit(P[Result]) do Inc(Result);
  Dec(Result, I);
end;

{ Fim da data ou da hora que comeca em I, ou I. }
function DateEnd(P: PByte; N, I: NativeInt): NativeInt;
var
  A, B, C, J, K: NativeInt;
  Sep: Byte;
begin
  Result := I;
  A := Digits(P, N, I);
  J := I + A;
  if (J >= N) or not (A in [1, 2, 4]) then Exit;
  Sep := P[J];
  if (Sep = Ord(':')) and (A <= 2) then
  begin
    if Digits(P, N, J + 1) <> 2 then Exit;
    J := J + 3;
    if (J < N) and (P[J] = Ord(':')) and (Digits(P, N, J + 1) = 2) then
    begin
      Inc(J, 3);
      if (J < N) and (P[J] in [Ord('.'), Ord(',')]) then
      begin
        K := Digits(P, N, J + 1);
        if (K > 0) and (K <= 9) then Inc(J, K + 1);
      end;
    end;
    if (J < N) and (P[J] = Ord(':')) then Exit;
    { Fuso: Z, +03:00, -0300 }
    if (J < N) and (P[J] = Ord('Z')) then Inc(J)
    else if (J < N) and (P[J] in [Ord('+'), Ord('-')]) then
    begin
      K := Digits(P, N, J + 1);
      if K = 4 then Inc(J, 5)
      else if (K = 2) and (J + 3 < N) and (P[J + 3] = Ord(':')) and (Digits(P, N, J + 4) = 2) then Inc(J, 6);
    end;
  end
  else if Sep in [Ord('-'), Ord('/'), Ord('.')] then
  begin
    B := Digits(P, N, J + 1);
    if not (B in [1, 2]) then Exit;
    J := J + 1 + B;
    if (J >= N) or (P[J] <> Sep) then Exit;
    C := Digits(P, N, J + 1);
    if A = 4 then
    begin
      if not (C in [1, 2]) then Exit;
    end
    else if not ((C = 4) or ((C = 2) and (Sep = Ord('/')))) then Exit;
    J := J + 1 + C;
    { 1.2.2024.5 nao e' data. }
    if (J + 1 < N) and (P[J] = Sep) and IsDigit(P[J + 1]) then Exit;
    { 2026-12-29T10:00 }
    if (J + 1 < N) and (P[J] = Ord('T')) and IsDigit(P[J + 1]) then Exit(J + 1);
  end
  else
    Exit;
  if (J < N) and IsWord(P[J]) then Exit;
  Result := J;
end;

{ Copia P[0..N) aplicando data, valor e tolerancia. }
procedure TDiffRuleSet.Text(P: PByte; N: NativeInt);
var
  I, J, K, Start, LastSep, IntLen, FracLen, Keep: NativeInt;
  Dots, Commas, S: Integer;
  Neg, Num: Boolean;
  Tmp: array[0..39] of Byte;
  T: Integer;
  V, Scale: Double;
begin
  if not (FRules.IgnoreDates or FRules.ByValue or (FRules.Tolerance > 0)) then
  begin
    Put(P, N);
    Exit;
  end;
  Num := FRules.ByValue or (FRules.Tolerance > 0);
  I := 0;
  Keep := 0;
  while I < N do
  begin
    if not IsDigit(P[I]) then
    begin
      Inc(I);
      Continue;
    end;
    if (I > 0) and IsWord(P[I - 1]) then
    begin
      { Digitos no meio de uma palavra: abc123 }
      Inc(I, Digits(P, N, I));
      Continue;
    end;
    if FRules.IgnoreDates then
    begin
      J := DateEnd(P, N, I);
      if J > I then
      begin
        Put(P + Keep, I - Keep);
        PutByte(1);
        I := J;
        Keep := J;
        { Entre a data e a hora: "2026-12-29 10:00" e "2026-12-29T10:00" sao iguais. }
        if (P[I - 1] = Ord('T')) and (DateEnd(P, N, I) > I) then
        begin
          I := DateEnd(P, N, I);
          Keep := I;
          PutByte(1);
        end
        else if (P[I - 1] <> Ord('T')) and (I + 1 < N) and (P[I] = 32) and (DateEnd(P, N, I + 1) > I + 1) then
        begin
          Inc(I);
          Keep := I;
        end;
        Continue;
      end;
    end;
    { Numero inteiro com seus separadores. }
    J := I;
    Dots := 0;
    Commas := 0;
    LastSep := -1;
    while J < N do
    begin
      if IsDigit(P[J]) then Inc(J)
      else if (P[J] in [Ord('.'), Ord(',')]) and (J + 1 < N) and IsDigit(P[J + 1]) then
      begin
        if P[J] = Ord('.') then Inc(Dots) else Inc(Commas);
        LastSep := J;
        Inc(J);
      end
      else Break;
    end;
    S := Dots + Commas;
    if not Num or ((J < N) and IsWord(P[J])) or (J - I > 30) then
    begin
      I := J;
      Continue;
    end;
    { Qual e' o separador decimal. }
    if S = 0 then LastSep := J
    else if (Dots > 0) and (Commas > 0) then
    begin
      { O ultimo tipo aparece uma vez so'. }
      if (P[LastSep] = Ord('.')) and (Dots > 1) or (P[LastSep] = Ord(',')) and (Commas > 1) then
      begin
        I := J;
        Continue;
      end;
    end
    else if S > 1 then LastSep := J
    else if (J - LastSep = 4) and not ((LastSep - I = 1) and (P[I] = 48)) then
    begin
      { 1.000: mil ou um? }
      if Decimal = #0 then
      begin
        I := J;
        Continue;
      end;
      if P[LastSep] <> Ord(Decimal) then LastSep := J;
    end;
    { Os separadores de milhar precisam estar nos lugares certos: 1.2.3 e' uma versao. }
    if S - Ord(LastSep < J) > 0 then
    begin
      K := I;
      while K < LastSep do
      begin
        if not IsDigit(P[K]) and ((K + 4 > LastSep) or
           ((K + 4 < LastSep) and IsDigit(P[K + 4])) or (Digits(P, LastSep, K + 1) <> 3)) then Break;
        Inc(K);
      end;
      if K < LastSep then
      begin
        I := J;
        Continue;
      end;
    end;
    IntLen := LastSep - I;
    if (P[I] = 48) and (IntLen > 1) then
    begin
      { Zero a esquerda: codigo. }
      I := J;
      Continue;
    end;
    Start := I;
    Neg := (I > 0) and (P[I - 1] in [Ord('-'), Ord('+')]) and ((I = 1) or not IsWord(P[I - 2]));
    if Neg then
    begin
      Dec(Start);
      Neg := P[Start] = Ord('-');
    end;
    T := 0;
    V := 0;
    for K := I to LastSep - 1 do
      if IsDigit(P[K]) then
      begin
        Tmp[T] := P[K];
        Inc(T);
        V := V * 10 + (P[K] - 48);
      end;
    FracLen := J - LastSep - 1;
    while (FracLen > 0) and (P[LastSep + FracLen] = 48) do Dec(FracLen);
    if FracLen > 0 then
    begin
      Tmp[T] := Ord('.');
      Inc(T);
      Scale := 1;
      for K := LastSep + 1 to LastSep + FracLen do
      begin
        Tmp[T] := P[K];
        Inc(T);
        Scale := Scale * 10;
        V := V * 10 + (P[K] - 48);
      end;
      V := V / Scale;
    end;
    Put(P + Keep, Start - Keep);
    if Collect and (FRules.Tolerance > 0) then
    begin
      if NumCount >= Length(Nums) then SetLength(Nums, Max(16, NumCount * 2));
      if Neg then V := -V;
      Nums[NumCount] := V;
      Inc(NumCount);
      PutByte(cMark);
    end
    else
    begin
      if Neg and (V <> 0) then PutByte(Ord('-'));
      Put(@Tmp[0], T);
    end;
    I := J;
    Keep := J;
  end;
  Put(P + Keep, N - Keep);
end;

function TDiffRuleSet.CanonField(P: PByte; N: NativeInt): NativeInt;
begin
  FLen := 0;
  NumCount := 0;
  Text(P, N);
  Result := FLen;
end;

function TDiffRuleSet.Split(P: PByte; N: NativeInt): Integer;
var
  I, F: NativeInt;
  Q: Boolean;
begin
  Result := 0;
  F := 0;
  I := 0;
  Q := False;
  while I <= N do
  begin
    if (I < N) and (P[I] = 34) and (Q or (I = F) or (P[I - 1] = 34)) then
    begin
      Q := not Q;
      Inc(I);
      Continue;
    end;
    if (I = N) or ((P[I] = FDelim) and not Q) then
    begin
      if Result >= Length(FA) then
      begin
        SetLength(FA, Max(64, Result * 2));
        SetLength(FB, Length(FA));
      end;
      FA[Result] := F;
      FB[Result] := I;
      Inc(Result);
      F := I + 1;
      Q := False;
    end;
    Inc(I);
  end;
end;

procedure TDiffRuleSet.Field(I: Integer; out A, B: NativeInt);
begin
  A := FA[I];
  B := FB[I];
end;

function TDiffRuleSet.Canon(P: PByte; N: NativeInt): NativeInt;
var
  I, K, Col: Integer;
  At, From, A, B: NativeInt;
  Skip, Was: Boolean;
begin
  FLen := 0;
  NumCount := 0;
  if FSplit then
  begin
    K := Split(P, N);
    for I := 0 to K - 1 do
    begin
      if (FIgnore = nil) or not Ignored(I + 1) then
      begin
        A := FA[I];
        B := FB[I];
        if StripQuotes and (B - A >= 2) and (P[A] = 34) and (P[B - 1] = 34) then
        begin
          Inc(A);
          Dec(B);
        end;
        if TrimFields then
        begin
          while (B > A) and (P[B - 1] in [9, 32]) do Dec(B);
          while (B > A) and (P[A] in [9, 32]) do Inc(A);
        end;
        Text(P + A, B - A);
      end;
      PutByte(cSep);
    end;
  end
  else if FRules.Fixed and (FIgnore <> nil) then
  begin
    Col := 0;
    From := 0;
    Was := False;
    At := 0;
    while At <= N do
    begin
      if (At < N) and FUtf8 and (P[At] and $C0 = $80) then
      begin
        Inc(At);
        Continue;
      end;
      Inc(Col);
      Skip := (At < N) and Ignored(Col);
      if (At = N) or (Skip <> Was) then
      begin
        if not Was then Text(P + From, At - From);
        PutByte(cSep);
        From := At;
        Was := Skip;
      end;
      Inc(At);
    end;
  end
  else
    Text(P, N);
  Result := FLen;
end;

end.
