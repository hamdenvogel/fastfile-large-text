unit uLineStats;

{ Linhas repetidas e textos frequentes, em arquivos de qualquer tamanho. Nada aqui toca na tela:
  quem chama recebe o progresso e diz quando parar. A memoria usada tem limite; o que passa dele
  vai para arquivos temporarios. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, uMMF, uTextEncoding;

type
  TFrequentStringsMode = (fsmLines, fsmWords, fsmCsvCells);
  TDedupKeyMode = (dkmWholeLine, dkmCsvColumn);

  TLineStatsProgress = reference to procedure(const ADone, ATotal: Int64);
  TLineStatsStop = reference to function: Boolean;

  { As linhas de um arquivo, uma por vez e inteiras, nos bytes dele. }
  TMappedLines = class
  private
    FMap: TMMFReader;
    FView: PByte;
    FViewPos: Int64;
    FViewLen: Cardinal;
    FTerm: Byte;
    FKind: TEncodedLineScanKind;
    FCr: RawByteString;
    FCodePage: UINT;
  public
    Enc: string;
    Bom: RawByteString;
    Size: Int64;
    { Onde comeca a proxima linha. }
    Pos: Int64;
    { A linha atual: o texto e, com a quebra, RawLen bytes. }
    P: PAnsiChar;
    TextLen, RawLen: Integer;
    constructor Create(const APath: string);
    destructor Destroy; override;
    procedure Rewind;
    function Next: Boolean;
    { O texto da linha em um formato em que virgula, aspas e espaco ocupam um byte: os bytes do
      arquivo ou, em UTF-16/32, UTF-8. Vale ate' a proxima linha. }
    procedure PlainText(var ABuf: RawByteString; out APtr: PAnsiChar; out ALen: Integer);
    function ToUtf8(const S: RawByteString): RawByteString;
  end;

{ Grava em AOut o arquivo sem as linhas que repetem uma anterior, pelo texto inteiro ou por uma
  coluna CSV. As que ficam saem com os mesmos bytes. Devolve quantas ficaram; -1 se cancelado. }
function DeleteDuplicateLines(const ASource, AOut: string; AKey: TDedupKeyMode; ADelimiter: Char;
  AColumn: Integer; const AProgress: TLineStatsProgress; const AStop: TLineStatsStop): Int64;

{ Grava em AOut, em CSV UTF-8, cada texto que aparece pelo menos AMin vezes e a contagem.
  Devolve quantos textos; -1 se cancelado. }
function ExtractFrequentStrings(const ASource, AOut, AHeader: string; AMode: TFrequentStringsMode;
  ADelimiter: Char; const AMin: Int64; const AProgress: TLineStatsProgress;
  const AStop: TLineStatsStop): Int64;

var
  { Acima disto, em bytes, os dados vao para o disco. Os testes usam valores pequenos. }
  LineStatsMemory: Int64 = 256 * 1024 * 1024;

implementation

uses
  System.Math, System.Generics.Collections, System.Generics.Defaults,
  uEolPolicy, uFastFilePaths, uFastLineSearch, uHugeDiff, UnBufferedTextWriter, UnUtils;

const
  cParts = 256;
  cPartBuf = 64 * 1024;

type
  { Arquivos temporarios, um por faixa de hash. }
  TSpill = class
  private
    FPath: array[0..cParts - 1] of string;
    FOut: array[0..cParts - 1] of TBufferedTextWriter;
  public
    destructor Destroy; override;
    procedure Write(APart: Integer; P: Pointer; ALen: Integer);
    { Acaba de gravar e devolve a parte para leitura; nil se ela nao existe. }
    function Open(APart: Integer): TStream;
    procedure Drop(APart: Integer);
  end;

  TLineHash = record
    A, B: UInt64;
    Line: Int64;
  end;
  THashes = TArray<TLineHash>;

{ Segundo hash, de construcao diferente do primeiro: os dois juntos decidem se duas linhas sao
  iguais, e um engano apagaria uma linha. }
function OtherHash(P: PByte; N: NativeInt): UInt64;
const
  K1 = UInt64($87C37B91114253D5);
  K2 = UInt64($4CF5AD432745937F);

  procedure Mix(const AWord: UInt64);
  var
    W: UInt64;
  begin
    W := AWord * K1;
    W := (W shl 31) or (W shr 33);
    Result := Result xor (W * K2);
    Result := ((Result shl 27) or (Result shr 37)) * 5 + $52DCE729;
  end;

var
  W: UInt64;
begin
  Result := UInt64(N);
  while N >= 8 do
  begin
    Mix(PUInt64(P)^);
    Inc(P, 8);
    Dec(N, 8);
  end;
  W := 0;
  Move(P^, W, N);
  Mix(W);
  Result := (Result xor (Result shr 33)) * UInt64($FF51AFD7ED558CCD);
  Result := (Result xor (Result shr 33)) * UInt64($C4CEB9FE1A85EC53);
  Result := Result xor (Result shr 33);
end;

destructor TSpill.Destroy;
var
  I: Integer;
begin
  for I := 0 to cParts - 1 do Drop(I);
  inherited;
end;

procedure TSpill.Write(APart: Integer; P: Pointer; ALen: Integer);
begin
  if FOut[APart] = nil then
  begin
    FPath[APart] := FastFileScratchTempPath('lstat' + IntToStr(APart));
    FOut[APart] := TBufferedTextWriter.Create(FPath[APart], cPartBuf);
  end;
  FOut[APart].WriteRaw(P, ALen);
end;

function TSpill.Open(APart: Integer): TStream;
begin
  FreeAndNil(FOut[APart]);
  if FPath[APart] = '' then Exit(nil);
  Result := TBufferedFileStream.Create(FPath[APart], fmOpenRead or fmShareDenyWrite, 1024 * 1024);
end;

procedure TSpill.Drop(APart: Integer);
begin
  FreeAndNil(FOut[APart]);
  if FPath[APart] <> '' then TryDeleteFileWithRetry(FPath[APart], 8, 60);
  FPath[APart] := '';
end;

{ --- TMappedLines ---------------------------------------------------------- }

constructor TMappedLines.Create(const APath: string);
begin
  inherited Create;
  Enc := DetectTextFileEncoding(APath);
  FKind := EncodedLineScanKindOf(Enc);
  FTerm := LineTermByteForFile(APath);
  FCr := UnicodeTextToFileBytes(#13, Enc);
  if not TryGetCodePageFromEncoding(Enc, FCodePage) then FCodePage := CP_UTF8;
  Bom := FileBomBytes(APath);
  FMap := TMMFReader.Create(APath);
  Size := FMap.FileSize;
  Rewind;
end;

destructor TMappedLines.Destroy;
begin
  FMap.Free;
  inherited;
end;

procedure TMappedLines.Rewind;
begin
  Pos := Length(Bom);
  FView := nil;
end;

function TMappedLines.Next: Boolean;
var
  I, TermLen, U: Integer;
  Want: Int64;
  Found: Boolean;
begin
  Result := False;
  if Pos >= Size then Exit;
  if (FView = nil) or (Pos >= FViewPos + FViewLen) then
  begin
    FView := FMap.PtrAt(Pos, 1, FViewLen);
    FViewPos := Pos;
  end;
  I := 0;
  Found := False;
  TermLen := 0;
  repeat
    if (FView = nil) or (FViewLen = 0) then raise EReadError.Create('LineStats: short read');
    P := PAnsiChar(FView) + (Pos - FViewPos);
    RawLen := Integer(FViewPos + FViewLen - Pos);
    while I < RawLen do
    begin
      Found := IsEncodedLineTermAt(PByte(P), I, Pos + I, RawLen, FKind, FTerm, TermLen);
      if Found then Break;
      I := NextLineTermCandidate(PByte(P), I + 1, RawLen, FKind, FTerm);
    end;
    if Found or (Pos + RawLen >= Size) then Break;
    { A linha passa do fim da janela: uma que comece nela e seja maior. }
    if RawLen >= 1 shl 30 then raise EReadError.Create('LineStats: line larger than 1 GB');
    I := Max(0, I - 4);
    Want := Min(Max(Int64(RawLen) * 2, 64), Size - Pos);
    FView := FMap.PtrAt(Pos, Cardinal(Want), FViewLen);
    FViewPos := Pos;
    if (FView <> nil) and (Int64(FViewLen) <= RawLen) then
      raise EReadError.Create('LineStats: short read');
  until False;
  TextLen := RawLen;
  if Found then
  begin
    U := EncodedLineUnitBytes(FKind);
    RawLen := I + TermLen;
    TextLen := (RawLen div U) * U - U;
    if (FTerm = 10) and (TextLen >= Length(FCr)) and
      CompareMem(P + TextLen - Length(FCr), Pointer(FCr), Length(FCr)) then
      Dec(TextLen, Length(FCr));
  end;
  Inc(Pos, RawLen);
  Result := True;
end;

function TMappedLines.ToUtf8(const S: RawByteString): RawByteString;
begin
  if (FKind = elskByte) and ((FCodePage = CP_UTF8) or not HdHasHighBytes(Pointer(S), Length(S))) then
    Result := S
  else
    Result := UTF8Encode(FileBytesToUnicodeText(S, Enc));
  SetCodePage(Result, CP_UTF8, False);
end;

procedure TMappedLines.PlainText(var ABuf: RawByteString; out APtr: PAnsiChar; out ALen: Integer);
begin
  if FKind = elskByte then
  begin
    APtr := P;
    ALen := TextLen;
    Exit;
  end;
  SetString(ABuf, P, TextLen);
  ABuf := UTF8Encode(FileBytesToUnicodeText(ABuf, Enc));
  APtr := PAnsiChar(ABuf);
  ALen := Length(ABuf);
end;

{ --- CSV --------------------------------------------------------------------- }

{ O campo que comeca em AAt, sem as aspas; AAt passa ao proximo. AMore: ha' mais um campo. }
procedure NextField(P: PAnsiChar; ALen: Integer; var AAt: Integer; ADelimiter: AnsiChar;
  var AField: RawByteString; out AMore: Boolean);
var
  I, N: Integer;
  Quoted: Boolean;
begin
  I := AAt;
  N := 0;
  Quoted := False;
  AMore := False;
  SetLength(AField, 0);
  while I < ALen do
  begin
    if P[I] = '"' then
    begin
      if Quoted and (I + 1 < ALen) and (P[I + 1] = '"') then
        Inc(I)
      else
      begin
        Quoted := not Quoted;
        Inc(I);
        Continue;
      end;
    end
    else if not Quoted and (P[I] = ADelimiter) then
    begin
      AMore := True;
      Inc(I);
      Break;
    end;
    Inc(N);
    if N > Length(AField) then SetLength(AField, Min(ALen, Max(64, N * 2)));
    AField[N] := P[I];
    Inc(I);
  end;
  SetLength(AField, N);
  AAt := I;
end;

{ --- Linhas repetidas -------------------------------------------------------- }

{ Marca em ADup as linhas de AHash que repetem outra de antes. AHash esta' na ordem do arquivo. }
procedure MarkDuplicates(const AHash: THashes; ACount: Integer; var ADup: TArray<Byte>);
var
  Slots: TArray<Integer>;
  I, S, Mask: Integer;
begin
  S := 16;
  while S < Int64(ACount) * 2 do S := S * 2;
  SetLength(Slots, S);
  Mask := S - 1;
  for I := 0 to ACount - 1 do
  begin
    S := Integer(AHash[I].B and Cardinal(Mask));
    while (Slots[S] <> 0) and ((AHash[Slots[S] - 1].A <> AHash[I].A) or
      (AHash[Slots[S] - 1].B <> AHash[I].B)) do
      S := (S + 1) and Mask;
    if Slots[S] = 0 then
      Slots[S] := I + 1
    else
      ADup[AHash[I].Line shr 3] := ADup[AHash[I].Line shr 3] or (1 shl (AHash[I].Line and 7));
  end;
end;

function DeleteDuplicateLines(const ASource, AOut: string; AKey: TDedupKeyMode; ADelimiter: Char;
  AColumn: Integer; const AProgress: TLineStatsProgress; const AStop: TLineStatsStop): Int64;
var
  L: TMappedLines;
  Spill: TSpill;
  Hash: THashes;
  Dup: TArray<Byte>;
  Count, Limit, I, C, At, Len: Integer;
  Lines, N, Kept: Int64;
  H: TLineHash;
  Key, Buf: RawByteString;
  P: PAnsiChar;
  More: Boolean;
  W: TBufferedTextWriter;
  S: TStream;

  function Stopped: Boolean;
  begin
    Result := Assigned(AStop) and AStop();
  end;

  procedure Flush;
  var
    K: Integer;
  begin
    if Spill = nil then Spill := TSpill.Create;
    for K := 0 to Count - 1 do
      Spill.Write(Integer(Hash[K].A shr 56), @Hash[K], SizeOf(TLineHash));
    Count := 0;
  end;

begin
  Result := -1;
  Spill := nil;
  W := nil;
  L := TMappedLines.Create(ASource);
  try
    Limit := Integer(EnsureRange(LineStatsMemory div (SizeOf(TLineHash) + 2 * SizeOf(Integer)), 64, 1 shl 29));
    Count := 0;
    Lines := 0;
    while L.Next do
    begin
      if (Lines and 1023 = 0) or (L.RawLen > 1 shl 20) then
      begin
        if Stopped then Exit;
        if Assigned(AProgress) then AProgress(L.Pos div 2, L.Size);
      end;
      P := L.P;
      Len := L.TextLen;
      if AKey = dkmCsvColumn then
      begin
        L.PlainText(Buf, P, Len);
        At := 0;
        C := 1;
        repeat
          NextField(P, Len, At, AnsiChar(ADelimiter), Key, More);
          Inc(C);
        until (C > AColumn) or not More;
        { Linha sem essa coluna: vale como vazia. }
        if C <= AColumn then Key := '';
        P := PAnsiChar(Key);
        Len := Length(Key);
      end;
      H.A := HdHashBytes(PByte(P), Len, UInt64($9E3779B97F4A7C15));
      H.B := OtherHash(PByte(P), Len);
      H.Line := Lines;
      if Count = Length(Hash) then SetLength(Hash, Min(Limit, Max(1024, Count * 2)));
      Hash[Count] := H;
      Inc(Count);
      Inc(Lines);
      if Count = Limit then Flush;
    end;

    SetLength(Dup, Lines div 8 + 1);
    if Spill = nil then
      MarkDuplicates(Hash, Count, Dup)
    else
    begin
      Flush;
      for I := 0 to cParts - 1 do
      begin
        if Stopped then Exit;
        S := Spill.Open(I);
        if S = nil then Continue;
        try
          Count := Integer(S.Size div SizeOf(TLineHash));
          if Count > Length(Hash) then
          begin
            Hash := nil;
            SetLength(Hash, Count);
          end;
          S.ReadBuffer(Hash[0], NativeInt(Count) * SizeOf(TLineHash));
        finally
          S.Free;
        end;
        Spill.Drop(I);
        MarkDuplicates(Hash, Count, Dup);
      end;
    end;
    Hash := nil;

    W := TBufferedTextWriter.Create(AOut, 4 * 1024 * 1024);
    if L.Bom <> '' then W.WriteRaw(Pointer(L.Bom), Length(L.Bom));
    L.Rewind;
    N := 0;
    Kept := 0;
    while L.Next do
    begin
      if (N and 1023 = 0) or (L.RawLen > 1 shl 20) then
      begin
        if Stopped then Exit;
        if Assigned(AProgress) then AProgress(L.Size div 2 + L.Pos div 2, L.Size);
      end;
      if N >= Lines then raise EReadError.Create('LineStats: file changed');
      if Dup[N shr 3] and (1 shl (N and 7)) = 0 then
      begin
        W.WriteRaw(L.P, L.RawLen);
        Inc(Kept);
      end;
      Inc(N);
    end;
    if N <> Lines then raise EReadError.Create('LineStats: file changed');
    Result := Kept;
  finally
    W.Free;
    Spill.Free;
    L.Free;
  end;
end;

{ --- Textos frequentes ------------------------------------------------------- }

type
  TCounts = TDictionary<RawByteString, Int64>;

function KeyComparer: IEqualityComparer<RawByteString>;
begin
  Result := TDelegatedEqualityComparer<RawByteString>.Create(
    function(const A, B: RawByteString): Boolean
    begin
      Result := (Length(A) = Length(B)) and CompareMem(Pointer(A), Pointer(B), Length(A));
    end,
    function(const A: RawByteString): Integer
    begin
      Result := Integer(HdHashBytes(Pointer(A), Length(A), 7));
    end);
end;

function CompareBytes(const A, B: RawByteString): Integer;
var
  I: Integer;
begin
  for I := 1 to Min(Length(A), Length(B)) do
    if A[I] <> B[I] then Exit(Ord(A[I]) - Ord(B[I]));
  Result := Length(A) - Length(B);
end;

function ExtractFrequentStrings(const ASource, AOut, AHeader: string; AMode: TFrequentStringsMode;
  ADelimiter: Char; const AMin: Int64; const AProgress: TLineStatsProgress;
  const AStop: TLineStatsStop): Int64;
var
  L: TMappedLines;
  Counts: TCounts;
  Spill: TSpill;
  W: TBufferedTextWriter;
  Used, N: Int64;
  Key, Buf: RawByteString;
  P: PAnsiChar;
  At, Len, From, I: Integer;
  More: Boolean;
  S: TStream;
  C: Int64;

  function Stopped: Boolean;
  begin
    Result := Assigned(AStop) and AStop();
  end;

  procedure Flush;
  var
    X: TPair<RawByteString, Int64>;
    Part, K: Integer;
  begin
    if Spill = nil then Spill := TSpill.Create;
    for X in Counts do
    begin
      Part := Integer(HdHashBytes(Pointer(X.Key), Length(X.Key), 11) shr 56);
      K := Length(X.Key);
      Spill.Write(Part, @K, SizeOf(K));
      Spill.Write(Part, @X.Value, SizeOf(X.Value));
      Spill.Write(Part, Pointer(X.Key), K);
    end;
    Counts.Clear;
    Used := 0;
  end;

  procedure Add(const AKey: RawByteString; const ACount: Int64);
  var
    V: Int64;
  begin
    if Counts.TryGetValue(AKey, V) then
      Counts[AKey] := V + ACount
    else
    begin
      Counts.Add(AKey, ACount);
      Inc(Used, Length(AKey) + 64);
    end;
  end;

  procedure AddText(P: PAnsiChar; AFrom, ATo: Integer);
  begin
    while (AFrom < ATo) and (P[AFrom] <= ' ') do Inc(AFrom);
    while (AFrom < ATo) and (P[ATo - 1] <= ' ') do Dec(ATo);
    if AFrom >= ATo then Exit;
    SetString(Key, P + AFrom, ATo - AFrom);
    Add(Key, 1);
  end;

  procedure WriteText(const S: RawByteString);
  begin
    if S <> '' then W.WriteRaw(Pointer(S), Length(S));
  end;

  { Campo CSV: entre aspas quando precisa. }
  procedure WriteField(const S: RawByteString);
  var
    I: Integer;
    Quote: Boolean;
  begin
    Quote := False;
    for I := 1 to Length(S) do
      if S[I] in ['"', ',', #13, #10] then
      begin
        Quote := True;
        Break;
      end;
    if not Quote then
    begin
      WriteText(S);
      Exit;
    end;
    WriteText('"');
    for I := 1 to Length(S) do
    begin
      if S[I] = '"' then WriteText('"');
      W.WriteRaw(@S[I], 1);
    end;
    WriteText('"');
  end;

  procedure WriteCounts;
  var
    Keys: TArray<RawByteString>;
    K: RawByteString;
    M: Integer;
    V: Int64;
  begin
    SetLength(Keys, Counts.Count);
    M := 0;
    for K in Counts.Keys do
      if Counts[K] >= AMin then
      begin
        Keys[M] := K;
        Inc(M);
      end;
    SetLength(Keys, M);
    TArray.Sort<RawByteString>(Keys, TComparer<RawByteString>.Construct(CompareBytes));
    for K in Keys do
    begin
      V := Counts[K];
      { Em UTF-16/32 o texto ja' veio em UTF-8. }
      if L.FKind = elskByte then WriteField(L.ToUtf8(K)) else WriteField(K);
      WriteText(RawByteString(',' + IntToStr(V)));
      WriteText(#13#10);
      Inc(Result);
    end;
  end;

begin
  Result := -1;
  Spill := nil;
  W := nil;
  Counts := nil;
  L := TMappedLines.Create(ASource);
  try
    Counts := TCounts.Create(KeyComparer);
    Used := 0;
    N := 0;
    while L.Next do
    begin
      if (N and 1023 = 0) or (L.RawLen > 1 shl 20) then
      begin
        if Stopped then Exit;
        if Assigned(AProgress) then AProgress(L.Pos, L.Size);
      end;
      Inc(N);
      L.PlainText(Buf, P, Len);
      case AMode of
        fsmLines:
          if Len > 0 then
          begin
            SetString(Key, P, Len);
            Add(Key, 1);
          end;
        fsmWords:
          begin
            At := 0;
            while At < Len do
            begin
              while (At < Len) and (P[At] <= ' ') do Inc(At);
              From := At;
              while (At < Len) and (P[At] > ' ') do Inc(At);
              AddText(P, From, At);
            end;
          end;
        fsmCsvCells:
          begin
            At := 0;
            repeat
              NextField(P, Len, At, AnsiChar(ADelimiter), Key, More);
              AddText(PAnsiChar(Key), 0, Length(Key));
            until not More;
          end;
      end;
      if Used > LineStatsMemory then Flush;
    end;

    W := TBufferedTextWriter.Create(AOut, 4 * 1024 * 1024);
    WriteText(UTF8Encode(#$FEFF + AHeader + #13#10));
    Result := 0;
    if Spill = nil then
      WriteCounts
    else
    begin
      Flush;
      for I := 0 to cParts - 1 do
      begin
        if Stopped then Exit(-1);
        if Assigned(AProgress) then AProgress(L.Size, L.Size);
        S := Spill.Open(I);
        if S = nil then Continue;
        try
          while S.Read(Len, SizeOf(Len)) = SizeOf(Len) do
          begin
            S.ReadBuffer(C, SizeOf(C));
            SetLength(Key, Len);
            if Len > 0 then S.ReadBuffer(Key[1], Len);
            Add(Key, C);
          end;
        finally
          S.Free;
        end;
        Spill.Drop(I);
        WriteCounts;
        Counts.Clear;
      end;
    end;
  finally
    W.Free;
    Spill.Free;
    Counts.Free;
    L.Free;
  end;
end;

end.
