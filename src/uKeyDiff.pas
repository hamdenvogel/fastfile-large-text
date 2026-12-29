unit uKeyDiff;

{ Comparacao por chave do FastMerge: casa os registros dos dois arquivos pela coluna-chave, em
  qualquer ordem, em arquivos de qualquer tamanho (CSV e largura fixa).

  1. Os arquivos sao lidos em pedacos de 8 MB por todos os nucleos. De cada linha ficam 24 bytes:
     hash da chave, hash da linha (depois das regras) e posicao.
  2. Essas entradas sao separadas em partes pelo hash da chave e ficam na memoria; o que passa do
     limite vai para um arquivo temporario. A mesma chave cai na mesma parte dos dois lados.
  3. Cada parte, em um nucleo: ordena, casa e guarda so' o que difere. O texto e' lido na tela.

  Quando as entradas nao caberiam na memoria, uma passada antes separa o que interessa (TKeySieve):
  grupos de chaves em que a soma das linhas da esquerda e' igual a' da direita sao iguais e ficam
  de fora. A segunda passada guarda so' o resto, e quase nada vai para o disco.

  Chave repetida: primeiro casam as linhas iguais; as que sobram, na ordem dos arquivos.
  Um registro e' uma linha: quebra de linha dentro de aspas nao e' suportada. }

{$POINTERMATH ON}
{$Q-}
{$R-}

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.SyncObjs, uHugeDiff, uDiffRules;

type
  TKeyOptions = record
    Rules: TDiffRules;
    Key: string;
    IgnoreCase, IgnoreSpace: Boolean;
  end;

  TKeyMode = (kmAuto, kmOnePass, kmSieve);

  TKeyKind = (kkChanged, kkOnlyLeft, kkOnlyRight);

  TKeyItem = record
    Kind: TKeyKind;
    Ofs, Line: array[THdSide] of Int64;    { Line = 0: nao existe deste lado }
  end;

  { Pos: pedaco (18 bits), posicao no pedaco (23) e linha dentro dele (23). }
  TKeyEntry = packed record
    Key, Row, Pos: UInt64;
  end;
  PKeyEntry = ^TKeyEntry;
  TKeyEntries = TArray<TKeyEntry>;

  { Entradas de um lado, por parte: blocos na memoria ou no arquivo temporario. }
  TKeyStore = class
  private
    FLock: TCriticalSection;
    FH: THandle;
    FSize: Int64;
    FLists: array of record
      Mem: TArray<PKeyEntry>;
      MemLen: TArray<Integer>;
      Ofs: TArray<Int64>;
      MemCount, OfsCount: Integer;
      Rows: Int64;
    end;
    FBlock: Integer;
    FMem: PInt64;                { bytes em uso, dos dois lados }
    FMaxMem: Int64;
    FCheckAt: Int64;
    function Spill: THandle;
  public
    constructor Create(AParts, ABlock: Integer; AMem: PInt64; const AMaxMem: Int64);
    destructor Destroy; override;
    { Recebe um bloco cheio (ou o ultimo). True: ficou com ele; False: gravou e pode ser reusado. }
    function Give(APart: Integer; ABuf: PKeyEntry; ACount: Integer): Boolean;
    procedure Load(APart: Integer; var A: TKeyEntries; out ACount: Integer);
    property Size: Int64 read FSize;
  end;

  { Passada de selecao. Por grupo de chaves, soma da esquerda menos soma da direita; e as chaves
    que aparecem mais de uma vez no mesmo lado (mais algumas por acaso, nunca de menos). }
  TKeySieve = class
  private
    FDiff: PInt64;
    FSeen: array[THdSide] of PInt64;
    FHot: PInt64;
    FDiffShift: Integer;
    FSeenMask, FHotMask: UInt64;
    FDups: Int64;
    FBytes: NativeInt;
    function Mark(P: PInt64; AWord: UInt64; ABits: Int64): Boolean;
  public
    constructor Create(const ARows, AMaxMem: Int64);
    destructor Destroy; override;
    procedure Add(S: THdSide; P: PKeyEntry; N: Integer);
    { Fica so' com as que interessam; devolve quantas. }
    function Filter(P: PKeyEntry; N: Integer): Integer;
    { Parcela (0..1) das entradas que deve passar. }
    function Share: Double;
  end;

  TKeyDiff = class
  private
    FLock: TCriticalSection;
    FProbe: THugeDiff;
    FOpt: TKeyOptions;
    FThread: TThread;
    FState: THdState;
    FError: string;
    FStop: Boolean;
    FWorkErr: Exception;
    FDone, FWork: Int64;
    FPart, FParts: Integer;
    FNext: array[THdSide] of Integer;       { proximo pedaco }
    FPieces: array[THdSide] of Integer;
    FPieceLines: array[THdSide] of TArray<Integer>;
    FPieceBase: array[THdSide] of TArray<Int64>;
    FPlain: Boolean;                        { sem regras: a linha vale pelos bytes }
    FKeyMax: Integer;
    FPass: Integer;                         { 0 = selecao }
    FMemUsed, FMaxMem: Int64;
    FBlock: Integer;
    FSieve: TKeySieve;
    FDelim: Char;
    FDecimal: array[THdSide] of Char;
    FNames: TArray<string>;
    FKeyCols, FIgnore: TDiffColRanges;
    FStore: array[THdSide] of TKeyStore;
    FItems: TArray<TKeyItem>;
    FCount, FKept: Integer;
    FTotals: array[TKeyKind] of Int64;
    FSame, FRepeated: Int64;
    FRows, FStored: array[THdSide] of Int64;
    FFile: array[THdSide] of THandle;
    FTwoPass: Boolean;
    FTempBytes: Int64;
    FArenas: TArray<Pointer>;
    procedure FreeArenas;
    procedure Run;
    procedure RunWorkers(AMatch: Boolean);
    function NextPiece(out S: THdSide; out APiece: Integer): Boolean;
    function RowsEstimate: Int64;
    function NewRules(S: THdSide): TDiffRuleSet;
    procedure CheckStop;
    function RawAt(AFile: THandle; S: THdSide; const AOfs: Int64): RawByteString;
    function Fold(P: PByte; N: NativeInt; var ABuf: TBytes): NativeInt;
    function Utf8Of(S: THdSide; const ARaw: RawByteString): RawByteString;
    procedure SortItems;
  public
    { Acima disto as diferencas sao contadas, mas nao listadas. }
    MaxItems: Integer;
    { 0 = automatico: partes, nucleos usados e bytes de memoria. }
    Parts, Threads: Integer;
    MaxMemory: Int64;
    Mode: TKeyMode;
    constructor Create;
    destructor Destroy; override;
    { Solta os arquivos lidos para a tela. }
    procedure CloseFiles;
    { EDiffRule: coluna que nao existe ou arquivo sem separador reconhecido. }
    procedure Start(const ALeft, ARight: string; const AOpt: TKeyOptions);
    procedure Stop;
    procedure WaitDone;
    function Percent: Double;
    function Path(S: THdSide): string;
    function Info(S: THdSide): THdFileInfo;
    { Campos do registro I de um lado; vazio se nao existe. }
    function Fields(I: Integer; S: THdSide): TArray<string>;
    function KeyText(I: Integer): string;
    { Colunas (1-based) que diferem segundo as regras. }
    function ChangedCols(I: Integer): TArray<Integer>;
    function ColName(ACol: Integer): string;
    procedure ExportCsv(const AOut: string; const AStop: THdStop; const AProgress: THdProgress;
      const AKindNames: array of string; const AHead: array of string);
    property State: THdState read FState;
    property Error: string read FError;
    property Items: TArray<TKeyItem> read FItems;
    property Count: Integer read FCount;
    function Total(AKind: TKeyKind): Int64;
    function Differences: Int64;
    property Same: Int64 read FSame;
    property Repeated: Int64 read FRepeated;
    property Delim: Char read FDelim;
    { Da ultima comparacao, para o log. }
    property TwoPass: Boolean read FTwoPass;
    property TempBytes: Int64 read FTempBytes;
  end;

implementation

uses
  System.Math, System.Generics.Collections, System.Generics.Defaults, uTextEncoding, uFastFilePaths, UnUtils;

const
  cPieceBits = 23;
  cPiece = 1 shl cPieceBits;
  cMaxSize = Int64(1) shl (18 + cPieceBits);      { 2 TB: 18 bits de pedaco em TKeyEntry.Pos }
  cPartBytes = 3 * 1024 * 1024;                   { os dois lados: ordenar dentro do cache }
  cMaxParts = 2048;
  cMaxBlock = 256 * 1024 div SizeOf(TKeyEntry);   { para o disco }
  cMemBlock = 12 * 1024 div SizeOf(TKeyEntry);    { so' na memoria }
  cMaxLine = 64 * 1024 * 1024;
  cMinFree = Int64(512) * 1024 * 1024;
  cBatch = 256;
  cSlack = 64;                                    { sobra depois dos dados: ScanByte le de 16 em 16 }
  cK1 = UInt64($9E3779B97F4A7C15);
  cK2 = UInt64($C2B2AE3D27D4EB4F);

{ Primeiro B em [0, N), ou -1. Pode ler ate' 15 bytes alem de N. }
{$IFDEF WIN64}
function ScanByte(P: PByte; N: NativeInt; B: Byte): NativeInt;
asm
  .NOFRAME
  movzx      r8d, r8b
  movd       xmm1, r8d
  punpcklbw  xmm1, xmm1
  punpcklwd  xmm1, xmm1
  pshufd     xmm1, xmm1, 0
  xor        rax, rax
@loop:
  cmp        rax, rdx
  jge        @none
  movdqu     xmm0, [rcx + rax]
  pcmpeqb    xmm0, xmm1
  pmovmskb   r9d, xmm0
  test       r9d, r9d
  jnz        @hit
  add        rax, 16
  jmp        @loop
@hit:
  bsf        r9d, r9d
  add        rax, r9
  cmp        rax, rdx
  jl         @done
@none:
  mov        rax, -1
@done:
end;

procedure Prefetch(P: Pointer);
asm
  .NOFRAME
  prefetcht0 [rcx]
end;
{$ELSE}
function ScanByte(P: PByte; N: NativeInt; B: Byte): NativeInt;
begin
  Result := 0;
  while (Result < N) and (P[Result] <> B) do Inc(Result);
  if Result >= N then Result := -1;
end;

procedure Prefetch(P: Pointer); inline;
begin
end;
{$ENDIF}

{ O tamanho entra na semente e cada passo e' uma bijecao: a troca de um trecho sempre muda o valor. }
function KeyHash(P: PByte; N: NativeInt; ASeed: UInt64): UInt64;
var
  W: UInt64;
begin
  Result := (ASeed + UInt64(N) + 1) * cK1;
  if N >= 8 then
  begin
    while N > 8 do
    begin
      Result := (Result xor PUInt64(P)^) * cK1;
      Result := Result xor (Result shr 32);
      Inc(P, 8);
      Dec(N, 8);
    end;
    { Os ultimos 8, mesmo repetindo alguns ja' lidos. }
    W := PUInt64(P + N - 8)^;
  end
  else if N >= 4 then
    W := PCardinal(P)^ or (UInt64(PCardinal(P + N - 4)^) shl 32)
  else if N > 0 then
    W := P[0] or (UInt64(P[N shr 1]) shl 8) or (UInt64(P[N - 1]) shl 16)
  else
    W := 0;
  Result := (Result xor W) * cK1;
  Result := Result xor (Result shr 32);
  Result := Result * cK2;
  Result := Result xor (Result shr 29);
end;

{ --- TKeyStore --------------------------------------------------------------- }

constructor TKeyStore.Create(AParts, ABlock: Integer; AMem: PInt64; const AMaxMem: Int64);
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FH := INVALID_HANDLE_VALUE;
  SetLength(FLists, AParts);
  FBlock := ABlock;
  FMem := AMem;
  FMaxMem := AMaxMem;
end;

destructor TKeyStore.Destroy;
begin
  if FH <> INVALID_HANDLE_VALUE then CloseHandle(FH);
  FLock.Free;
  inherited;
end;

{ Dentro de FLock. }
function TKeyStore.Spill: THandle;
var
  FreeB: Int64;
  E: EHdNoSpace;
begin
  if FH = INVALID_HANDLE_VALUE then
  begin
    FH := CreateFile(PChar(FastFileScratchTempPath('keydiff')), GENERIC_READ or GENERIC_WRITE, 0, nil,
      CREATE_ALWAYS, FILE_ATTRIBUTE_TEMPORARY or FILE_FLAG_DELETE_ON_CLOSE, 0);
    if FH = INVALID_HANDLE_VALUE then RaiseLastOSError;
  end;
  { A cada 64 MB: parar antes de encher o disco. }
  if FSize >= FCheckAt then
  begin
    FCheckAt := FSize + 64 * 1024 * 1024;
    if VolumeFreeBytes(FastFileScratchTempPath('keydiff'), FreeB) and (FreeB < cMinFree) then
    begin
      E := EHdNoSpace.Create('no space');
      E.Needed := cMinFree;
      E.FreeBytes := FreeB;
      raise E;
    end;
  end;
  Result := FH;
end;

function TKeyStore.Give(APart: Integer; ABuf: PKeyEntry; ACount: Integer): Boolean;
var
  Bytes: Int64;
  At: Int64;
  H: THandle;
  Ov: TOverlapped;
  Done: DWORD;
begin
  Bytes := Int64(ACount) * SizeOf(TKeyEntry);
  { Um bloco incompleto (o ultimo de cada nucleo) fica sempre na memoria. }
  At := 0;
  H := 0;
  FLock.Enter;
  try
    with FLists[APart] do
    begin
      Inc(Rows, ACount);
      Result := (ACount < FBlock) or (AtomicIncrement(FMem^, 0) + Bytes <= FMaxMem);
      if Result then
      begin
        AtomicIncrement(FMem^, Int64(FBlock) * SizeOf(TKeyEntry));
        if MemCount >= Length(Mem) then
        begin
          SetLength(Mem, Max(8, MemCount * 2));
          SetLength(MemLen, Length(Mem));
        end;
        Mem[MemCount] := ABuf;
        MemLen[MemCount] := ACount;
        Inc(MemCount);
      end
      else
      begin
        H := Spill;
        At := FSize;
        Inc(FSize, Bytes);
        if OfsCount >= Length(Ofs) then SetLength(Ofs, Max(8, OfsCount * 2));
        Ofs[OfsCount] := At;
        Inc(OfsCount);
      end;
    end;
  finally
    FLock.Leave;
  end;
  if Result then Exit;
  FillChar(Ov, SizeOf(Ov), 0);
  Ov.Offset := DWORD(At);
  Ov.OffsetHigh := DWORD(At shr 32);
  if not WriteFile(H, ABuf^, DWORD(Bytes), Done, @Ov) or (Done <> DWORD(Bytes)) then RaiseLastOSError;
end;

procedure TKeyStore.Load(APart: Integer; var A: TKeyEntries; out ACount: Integer);
var
  K, N: Integer;
  Got: DWORD;
  Ov: TOverlapped;
begin
  with FLists[APart] do
  begin
    if Rows > MaxInt then OutOfMemoryError;
    if Length(A) < Rows then
    begin
      A := nil;
      SetLength(A, Rows + Rows div 8 + 1);
    end;
    N := 0;
    for K := 0 to MemCount - 1 do
    begin
      if MemLen[K] > 0 then Move(Mem[K]^, A[N], MemLen[K] * SizeOf(TKeyEntry));
      Inc(N, MemLen[K]);
    end;
    for K := 0 to OfsCount - 1 do
    begin
      FillChar(Ov, SizeOf(Ov), 0);
      Ov.Offset := DWORD(Ofs[K]);
      Ov.OffsetHigh := DWORD(Ofs[K] shr 32);
      if not ReadFile(FH, A[N], FBlock * SizeOf(TKeyEntry), Got, @Ov) or
         (Got <> DWORD(FBlock) * SizeOf(TKeyEntry)) then RaiseLastOSError;
      Inc(N, FBlock);
    end;
  end;
  ACount := N;
end;

{ --- TKeySieve --------------------------------------------------------------- }

constructor TKeySieve.Create(const ARows, AMaxMem: Int64);
var
  Bits, D: Integer;
  Max: Int64;
  P: Pointer;
  DiffBytes, SeenBytes, HotBytes: NativeInt;
begin
  inherited Create;
  Max := AMaxMem;
  repeat
    { Dois bits por chave, na mesma palavra: ver Mark. }
    Bits := 16;
    while (Bits < 38) and (Int64(1) shl Bits < ARows * 8) and
      ((Int64(1) shl (Bits + 1)) div 8 * 9 div 4 <= Max div 4 * 3) do Inc(Bits);
    D := 13;
    while (D < 32) and (Int64(1) shl D < ARows div 4) and ((Int64(1) shl (D + 1)) * 8 <= Max div 4) do Inc(D);
    SeenBytes := NativeInt(1) shl (Bits - 3);
    HotBytes := SeenBytes shr 2;
    DiffBytes := NativeInt(8) shl D;
    FBytes := DiffBytes + SeenBytes * 2 + HotBytes;
    P := VirtualAlloc(nil, FBytes, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
    { Memoria ocupada por outros: tenta com menos. }
    if (P = nil) and (Bits <= 16) then OutOfMemoryError;
    Max := FBytes div 2;
  until P <> nil;
  FDiff := P;
  FSeen[hdLeft] := PInt64(PByte(P) + DiffBytes);
  FSeen[hdRight] := PInt64(PByte(P) + DiffBytes + SeenBytes);
  FHot := PInt64(PByte(P) + DiffBytes + SeenBytes * 2);
  FDiffShift := 64 - D;
  FSeenMask := (UInt64(1) shl (Bits - 6)) - 1;
  FHotMask := FSeenMask shr 2;
end;

destructor TKeySieve.Destroy;
begin
  if Assigned(FDiff) then VirtualFree(FDiff, 0, MEM_RELEASE);
  inherited;
end;

{ Marca os dois bits de uma vez; True = ja' estavam. Com duas marcas separadas, dois nucleos com a
  mesma chave poderiam ver so' uma cada, e a repetida passaria sem aviso. }
function TKeySieve.Mark(P: PInt64; AWord: UInt64; ABits: Int64): Boolean;
var
  Old: Int64;
begin
  Inc(P, NativeInt(AWord));
  repeat
    Old := P^;
    if Old and ABits = ABits then Exit(True);
  until AtomicCmpExchange(P^, Old or ABits, Old) = Old;
  Result := False;
end;

{ Dois bits da chave; a palavra e o grupo vem de outros pedacos dela. }
function BitsOf(AKey: UInt64): Int64; inline;
begin
  Result := (Int64(1) shl ((AKey shr 40) and 63)) or (Int64(1) shl ((AKey shr 46) and 63));
end;

procedure TKeySieve.Add(S: THdSide; P: PKeyEntry; N: Integer);
var
  I: Integer;
  M: UInt64;
  X: PKeyEntry;
begin
  for I := 0 to N - 1 do
  begin
    X := P + I;
    Prefetch(FDiff + NativeInt(X.Key shr FDiffShift));
    Prefetch(FSeen[S] + NativeInt(X.Key and FSeenMask));
  end;
  for I := 0 to N - 1 do
  begin
    X := P + I;
    { Valor da linha: a soma so' coincide com as mesmas linhas, em qualquer ordem. }
    M := (X.Key xor ((X.Row shl 29) or (X.Row shr 35))) * cK1;
    M := (M xor (M shr 32)) * cK2;
    M := M xor (M shr 29);
    if S = hdRight then M := UInt64(-Int64(M));
    AtomicIncrement(FDiff[NativeInt(X.Key shr FDiffShift)], Int64(M));
    if Mark(FSeen[S], X.Key and FSeenMask, BitsOf(X.Key)) then
    begin
      Mark(FHot, X.Key and FHotMask, BitsOf(X.Key));
      AtomicIncrement(FDups);
    end;
  end;
end;

function TKeySieve.Filter(P: PKeyEntry; N: Integer): Integer;
var
  I: Integer;
  X: PKeyEntry;
  Bits: Int64;
begin
  for I := 0 to N - 1 do
  begin
    X := P + I;
    Prefetch(FDiff + NativeInt(X.Key shr FDiffShift));
    Prefetch(FHot + NativeInt(X.Key and FHotMask));
  end;
  Result := 0;
  for I := 0 to N - 1 do
  begin
    X := P + I;
    Bits := BitsOf(X.Key);
    if (FDiff[NativeInt(X.Key shr FDiffShift)] <> 0) or (FHot[NativeInt(X.Key and FHotMask)] and Bits = Bits) then
    begin
      if Result <> I then (P + Result)^ := X^;
      Inc(Result);
    end;
  end;
end;

function TKeySieve.Share: Double;
var
  I, Step, Total: NativeInt;
  N, Hit: Integer;
begin
  Total := NativeInt(1) shl (64 - FDiffShift);
  Step := Max(NativeInt(1), Total div 65536);
  N := 0;
  Hit := 0;
  I := 0;
  while I < Total do
  begin
    if FDiff[I] <> 0 then Inc(Hit);
    Inc(N);
    Inc(I, Step);
  end;
  Result := Hit / N;
end;

type
  TKeyThread = class(TThread)
  protected
    procedure Execute; override;
  public
    Owner: TKeyDiff;
  end;

procedure TKeyThread.Execute;

  procedure Finish(AState: THdState; const AError: string);
  begin
    Owner.FLock.Enter;
    Owner.FError := AError;
    Owner.FState := AState;
    Owner.FLock.Leave;
  end;

begin
  try
    Owner.Run;
    Finish(hsDone, '');
  except
    on EHdCancelled do Finish(hsStopped, '');
    on EHdLineTooLong do Finish(hsFailed, '*longline*');
    on EHdChanged do Finish(hsFailed, '*changed*');
    on EHdNoSpace do Finish(hsFailed, '*space*');
    on E: Exception do Finish(hsFailed, E.Message);
  end;
end;

{ TKeyDiff }

constructor TKeyDiff.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FProbe := THugeDiff.Create;
  MaxItems := 2000000;
  FFile[hdLeft] := INVALID_HANDLE_VALUE;
  FFile[hdRight] := INVALID_HANDLE_VALUE;
end;

destructor TKeyDiff.Destroy;
begin
  Stop;
  WaitDone;
  CloseFiles;
  FStore[hdLeft].Free;
  FStore[hdRight].Free;
  FSieve.Free;
  FWorkErr.Free;
  FProbe.Free;
  FLock.Free;
  inherited;
end;

procedure TKeyDiff.CloseFiles;
var
  S: THdSide;
begin
  for S := hdLeft to hdRight do
    if FFile[S] <> INVALID_HANDLE_VALUE then
    begin
      CloseHandle(FFile[S]);
      FFile[S] := INVALID_HANDLE_VALUE;
    end;
end;

procedure TKeyDiff.Stop;
begin
  FStop := True;
end;

procedure TKeyDiff.WaitDone;
begin
  if Assigned(FThread) then
  begin
    FThread.WaitFor;
    FreeAndNil(FThread);
  end;
end;

procedure TKeyDiff.CheckStop;
begin
  if FStop then raise EHdCancelled.Create('stopped');
end;

function TKeyDiff.Path(S: THdSide): string;
begin
  Result := FProbe.Info(S).Path;
end;

function TKeyDiff.Info(S: THdSide): THdFileInfo;
begin
  Result := FProbe.Info(S);
end;

function TKeyDiff.Total(AKind: TKeyKind): Int64;
begin
  Result := FTotals[AKind];
end;

function TKeyDiff.Differences: Int64;
begin
  Result := FTotals[kkChanged] + FTotals[kkOnlyLeft] + FTotals[kkOnlyRight];
end;

function TKeyDiff.Percent: Double;
begin
  if FState = hsDone then Exit(100);
  { Leitura ate' 90%; o resto e' casar as partes. }
  Result := AtomicIncrement(FDone, 0) * 90 / Max(Int64(1), FWork);
  if FParts > 0 then Result := Result + FPart * 10 / FParts;
  Result := Min(Result, 99.9);
end;

procedure TKeyDiff.Start(const ALeft, ARight: string; const AOpt: TKeyOptions);
var
  Head: TArray<string>;
  K: TKeyKind;
  S: THdSide;
  I: Integer;
begin
  Stop;
  WaitDone;
  CloseFiles;
  FStop := False;
  FOpt := AOpt;
  FProbe.Probe(ALeft, ARight);
  Head := THugeDiff.HeadLines(ALeft, 200);
  FDelim := AOpt.Rules.Delim;
  if AOpt.Rules.Fixed then FDelim := #0
  else if FDelim = #0 then FDelim := DiffGuessDelim(Head);
  FDecimal[hdLeft] := DiffGuessDecimal(Head, FDelim);
  FDecimal[hdRight] := DiffGuessDecimal(THugeDiff.HeadLines(ARight, 200), FDelim);
  { Um lado que nao mostra o separador decimal segue o outro. }
  for S := hdLeft to hdRight do
    if FDecimal[S] = #0 then FDecimal[S] := FDecimal[HdOther(S)];
  FNames := nil;
  if AOpt.Rules.Header and not AOpt.Rules.Fixed and (Length(Head) > 0) then
    FNames := DiffSplitText(Head[0], FDelim);
  if not AOpt.Rules.Fixed and (FDelim = #0) then raise EDiffRule.Create('');
  FKeyCols := DiffParseCols(AOpt.Key, FNames);
  if FKeyCols = nil then raise EDiffRule.Create(AOpt.Key);
  for S := hdLeft to hdRight do
    if Info(S).Size > cMaxSize then RaiseLastOSError(223 { ERROR_FILE_TOO_LARGE });
  FIgnore := DiffParseCols(AOpt.Rules.Ignore, FNames);
  FItems := nil;
  FCount := 0;
  FSame := 0;
  FRepeated := 0;
  FPart := 0;
  FParts := 0;
  for K := Low(TKeyKind) to High(TKeyKind) do FTotals[K] := 0;
  for S := hdLeft to hdRight do
  begin
    FRows[S] := 0;
    FStored[S] := 0;
    FPieces[S] := Integer((Info(S).Size + cPiece - 1) div cPiece);
    FreeAndNil(FStore[S]);
  end;
  FDone := 0;
  FWork := Info(hdLeft).Size + Info(hdRight).Size;
  FKept := 0;
  FTempBytes := 0;
  FTwoPass := False;
  FreeAndNil(FSieve);
  FreeAndNil(FWorkErr);
  FPlain := not (AOpt.Rules.Fixed or AOpt.Rules.Active or AOpt.IgnoreCase or AOpt.IgnoreSpace);
  FKeyMax := 0;
  for I := 0 to High(FKeyCols) do FKeyMax := Max(FKeyMax, FKeyCols[I].B);
  FError := '';
  FState := hsRunning;
  FThread := TKeyThread.Create(True);
  TKeyThread(FThread).Owner := Self;
  FThread.Start;
end;

function TKeyDiff.NewRules(S: THdSide): TDiffRuleSet;
var
  R: TDiffRules;
begin
  R := FOpt.Rules;
  Result := TDiffRuleSet.Create(R, FDelim, FIgnore, True);
  Result.StripQuotes := True;
  Result.Decimal := FDecimal[S];
  Result.TrimFields := FOpt.IgnoreSpace;
end;

{ Texto em UTF-8 quando ha' caracteres alem do ASCII: os dois lados e as posicoes de largura fixa
  ficam comparaveis em qualquer codificacao. }
function TKeyDiff.Utf8Of(S: THdSide; const ARaw: RawByteString): RawByteString;
begin
  if (Info(S).UnitLen = 1) and (not HdHasHighBytes(PByte(PAnsiChar(ARaw)), Length(ARaw)) or
     (Pos('UTF-8', UpperCase(Info(S).Enc)) = 1)) then
    Result := ARaw
  else
    Result := RawByteString(UTF8Encode(FProbe.DecodeText(S, ARaw)));
end;

{ Espacos nas pontas e maiusculas, conforme as opcoes. }
function TKeyDiff.Fold(P: PByte; N: NativeInt; var ABuf: TBytes): NativeInt;
var
  I: NativeInt;
  Raw: RawByteString;
  U: UTF8String;
begin
  if FOpt.IgnoreSpace then
  begin
    while (N > 0) and (P[N - 1] in [9, 32]) do Dec(N);
    while (N > 0) and (P[0] in [9, 32]) do
    begin
      Inc(P);
      Dec(N);
    end;
  end;
  if FOpt.IgnoreCase and HdHasHighBytes(P, N) then
  begin
    SetString(Raw, PAnsiChar(P), N);
    SetCodePage(Raw, CP_UTF8, False);
    U := UTF8Encode(AnsiLowerCase(UTF8ToString(Raw)));
    N := Length(U);
    if Length(ABuf) < N then SetLength(ABuf, N * 2);
    Move(U[1], ABuf[0], N);
    Exit(N);
  end;
  if Length(ABuf) < N then SetLength(ABuf, N * 2 + 64);
  if N > 0 then Move(P^, ABuf[0], N);
  if FOpt.IgnoreCase then
    for I := 0 to N - 1 do
      if ABuf[I] in [65..90] then Inc(ABuf[I], 32);
  Result := N;
end;

{ Parte de P entre as colunas (caracteres UTF-8) A e B, 1-based. }
procedure FixedPart(P: PByte; N: NativeInt; A, B: Integer; out AFrom, ATo: NativeInt);
var
  I: NativeInt;
  C: Integer;
begin
  AFrom := N;
  ATo := N;
  C := 0;
  for I := 0 to N - 1 do
    if P[I] and $C0 <> $80 then
    begin
      Inc(C);
      if C = A then AFrom := I;
      if C = B + 1 then
      begin
        ATo := I;
        Exit;
      end;
    end;
end;

function OpenRandom(const APath: string): THandle;
begin
  Result := CreateFile(PChar(APath), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_RANDOM_ACCESS, 0);
  if Result = INVALID_HANDLE_VALUE then RaiseLastOSError;
end;

{ Uma linha a partir de sua posicao, lendo pouco: sao saltos pelo arquivo todo. }
function TKeyDiff.RawAt(AFile: THandle; S: THdSide; const AOfs: Int64): RawByteString;
var
  Ov: TOverlapped;
  Got: DWORD;
  Cap: Integer;
  E: NativeInt;
  Eol: Integer;
begin
  Cap := 4096;
  repeat
    SetLength(Result, Cap);
    FillChar(Ov, SizeOf(Ov), 0);
    Ov.Offset := DWORD(AOfs);
    Ov.OffsetHigh := DWORD(AOfs shr 32);
    if not ReadFile(AFile, Result[1], Cap, Got, @Ov) then
    begin
      if GetLastError <> ERROR_HANDLE_EOF then RaiseLastOSError;
      Got := 0;
    end;
    E := HdLineEnd(PByte(PAnsiChar(Result)), Got, Info(S));
    if (E < 0) and (Integer(Got) < Cap) then E := Got;
    if (E < 0) and (Cap >= cMaxLine) then E := Got;
    Cap := Cap * 4;
  until E >= 0;
  if E = 0 then Exit('');
  E := HdStripEol(PByte(PAnsiChar(Result)), E, Info(S), Eol);
  SetLength(Result, E);
end;

{ --- nucleos ------------------------------------------------------------------ }

type
  { Um por nucleo, nas duas fases: ler pedacos ou casar partes. }
  TKeyWorker = class(TThread)
  private
    FMatch: Boolean;
    FInfo: array[THdSide] of THdFileInfo;
    FConv: array[THdSide] of Boolean;
    FRules: array[THdSide] of TDiffRuleSet;
    FFiles: array[THdSide] of THandle;
    FBufs: array[THdSide] of TArray<PKeyEntry>;
    FUsed: array[THdSide] of TArray<Integer>;
    FBatch: array[0..cBatch - 1] of TKeyEntry;
    FBatchN: Integer;
    FRead: PByte;
    FCap: NativeInt;
    FText, FFold: TBytes;
    FA, FB: TArray<NativeInt>;
    FRows, FStored: array[THdSide] of Int64;
    FPart: array[THdSide] of TKeyEntries;
    FTemp: TKeyEntries;
    FAt: TArray<Integer>;
    FItems: TArray<TKeyItem>;
    FCount: Integer;
    FTotals: array[TKeyKind] of Int64;
    FSame, FRepeated: Int64;
    FArena: PByte;
    FArenaLeft: NativeInt;
    function NewBlock: PKeyEntry;
    procedure Room(ANeed: NativeInt);
    procedure ReadAt(S: THdSide; const AOfs: Int64; AAt, ACount: NativeInt);
    procedure ScanPiece(S: THdSide; I: Integer);
    procedure Entry(S: THdSide; Q: PByte; N: NativeInt; AQuotes: Boolean; var X: TKeyEntry);
    procedure FlushBatch(S: THdSide);
    procedure GiveAll;
    procedure AddItem(AKind: TKeyKind; L, R: PKeyEntry);
    function OfsOf(const X: TKeyEntry): Int64;
    function SameWithin(const L, R: TKeyEntry): Boolean;
    procedure Arrange(S: THdSide; APart, AParts, N: Integer);
    procedure MatchPart(I: Integer);
    procedure Merge;
  protected
    procedure Execute; override;
  public
    Owner: TKeyDiff;
    constructor Create(AOwner: TKeyDiff; AMatch: Boolean);
    destructor Destroy; override;
  end;

constructor TKeyWorker.Create(AOwner: TKeyDiff; AMatch: Boolean);
var
  S: THdSide;
begin
  inherited Create(True);
  Owner := AOwner;
  FMatch := AMatch;
  for S := hdLeft to hdRight do
  begin
    FFiles[S] := INVALID_HANDLE_VALUE;
    FInfo[S] := AOwner.Info(S);
    FConv[S] := (FInfo[S].UnitLen > 1) or (Pos('UTF-8', UpperCase(FInfo[S].Enc)) <> 1);
    FRules[S] := AOwner.NewRules(S);
    if not AMatch and Assigned(AOwner.FStore[S]) then
    begin
      SetLength(FBufs[S], Length(AOwner.FStore[S].FLists));
      SetLength(FUsed[S], Length(FBufs[S]));
    end;
  end;
  { A tela continua respondendo com todos os nucleos ocupados. }
  Priority := tpLower;
end;

destructor TKeyWorker.Destroy;
var
  S: THdSide;
begin
  inherited;
  for S := hdLeft to hdRight do
  begin
    FRules[S].Free;
    if FFiles[S] <> INVALID_HANDLE_VALUE then CloseHandle(FFiles[S]);
  end;
  if Assigned(FRead) then FreeMem(FRead);
end;

procedure TKeyWorker.Execute;
var
  S: THdSide;
  I: Integer;
begin
  try
    for S := hdLeft to hdRight do
      if FMatch then FFiles[S] := OpenRandom(FInfo[S].Path)
      else
      begin
        FFiles[S] := CreateFile(PChar(FInfo[S].Path), GENERIC_READ,
          FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
          FILE_FLAG_SEQUENTIAL_SCAN, 0);
        if FFiles[S] = INVALID_HANDLE_VALUE then RaiseLastOSError;
      end;
    if FMatch then
      while True do
      begin
        Owner.CheckStop;
        I := AtomicIncrement(Owner.FNext[hdLeft]) - 1;
        if I >= Length(Owner.FStore[hdLeft].FLists) then Break;
        MatchPart(I);
        AtomicIncrement(Owner.FPart);
      end
    else
    begin
      while Owner.NextPiece(S, I) do
      begin
        Owner.CheckStop;
        ScanPiece(S, I);
      end;
      if Owner.FPass > 0 then GiveAll;
    end;
    Merge;
  except
    Owner.FLock.Enter;
    try
      { O erro de verdade vale mais que o cancelamento que ele provoca nos outros. }
      if (Owner.FWorkErr = nil) or (Owner.FWorkErr is EHdCancelled) then
      begin
        Owner.FWorkErr.Free;
        Owner.FWorkErr := Exception(AcquireExceptionObject);
      end;
      Owner.FStop := True;
    finally
      Owner.FLock.Leave;
    end;
  end;
end;

procedure TKeyWorker.Merge;
var
  S: THdSide;
  K: TKeyKind;
begin
  Owner.FLock.Enter;
  try
    for S := hdLeft to hdRight do
    begin
      Inc(Owner.FRows[S], FRows[S]);
      Inc(Owner.FStored[S], FStored[S]);
    end;
    for K := Low(TKeyKind) to High(TKeyKind) do Inc(Owner.FTotals[K], FTotals[K]);
    Inc(Owner.FSame, FSame);
    Inc(Owner.FRepeated, FRepeated);
    if FCount > 0 then
    begin
      if Owner.FCount + FCount > Length(Owner.FItems) then
        SetLength(Owner.FItems, Owner.FCount + FCount + Owner.FCount div 2);
      Move(FItems[0], Owner.FItems[Owner.FCount], FCount * SizeOf(TKeyItem));
      Inc(Owner.FCount, FCount);
    end;
  finally
    Owner.FLock.Leave;
  end;
end;

{ De uma reserva deste nucleo: com o gerenciador de memoria comum os nucleos esperariam uns pelos
  outros. Tudo e' solto de uma vez, em FreeArenas. }
function TKeyWorker.NewBlock: PKeyEntry;
var
  Need, Size: NativeInt;
begin
  Need := Owner.FBlock * SizeOf(TKeyEntry);
  if FArenaLeft < Need then
  begin
    Size := Max(NativeInt(1024 * 1024), Need);
    FArena := VirtualAlloc(nil, Size, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
    if FArena = nil then OutOfMemoryError;
    FArenaLeft := Size;
    Owner.FLock.Enter;
    try
      Owner.FArenas := Owner.FArenas + [FArena];
    finally
      Owner.FLock.Leave;
    end;
  end;
  Result := PKeyEntry(FArena);
  Inc(FArena, Need);
  Dec(FArenaLeft, Need);
end;

procedure TKeyWorker.Room(ANeed: NativeInt);
begin
  if ANeed + cSlack <= FCap then Exit;
  FCap := ANeed + cSlack;
  if FRead <> nil then FCap := FCap + FCap div 4;
  ReallocMem(FRead, FCap);
end;

procedure TKeyWorker.ReadAt(S: THdSide; const AOfs: Int64; AAt, ACount: NativeInt);
var
  Ov: TOverlapped;
  Got: DWORD;
  O: Int64;
begin
  O := AOfs;
  while ACount > 0 do
  begin
    FillChar(Ov, SizeOf(Ov), 0);
    Ov.Offset := DWORD(O);
    Ov.OffsetHigh := DWORD(O shr 32);
    { Menos do que o tamanho inicial: o arquivo encolheu. }
    if not ReadFile(FFiles[S], FRead[AAt], DWORD(Min(ACount, NativeInt(cPiece))), Got, @Ov) then
      if GetLastError = ERROR_HANDLE_EOF then raise EHdChanged.Create('file changed') else RaiseLastOSError;
    if Got = 0 then raise EHdChanged.Create('file changed');
    Inc(O, Got);
    Inc(AAt, Got);
    Dec(ACount, Got);
  end;
end;

{ As linhas que comecam no pedaco I, mesmo que a ultima termine no seguinte. }
procedure TKeyWorker.ScanPiece(S: THdSide; I: Integer);
var
  From, Start, Size: Int64;
  At, Got, Limit, E, N, More: NativeInt;
  P: PByte;
  Line, Eol: Integer;
  Quotes, High8, One: Boolean;
  F: ^THdFileInfo;
  Term: Byte;
  X: TKeyEntry;
  T: RawByteString;
begin
  F := @FInfo[S];
  Size := F.Size;
  Start := Int64(I) shl cPieceBits;
  From := Start;
  { Uma unidade antes: a quebra que termina a linha anterior. }
  if I > 0 then Dec(From, F.UnitLen);
  Got := Min(Start + cPiece, Size) - From;
  Limit := Got;
  Room(Got);
  ReadAt(S, From, 0, Got);
  P := FRead;
  One := F.UnitLen = 1;
  Term := F.Term;
  Quotes := ScanByte(P, Got, 34) >= 0;
  High8 := HdHasHighBytes(P, Got);
  Line := 0;
  if I = 0 then At := F.Bom
  else
  begin
    At := HdLineEnd(P, Got, F^);
    if At < 0 then At := Limit;
  end;
  while At < Limit do
  begin
    if One then
    begin
      E := ScanByte(P + At, Got - At, Term);
      if E >= 0 then Inc(E);
    end
    else
      E := HdLineEnd(P + At, Got - At, F^);
    if E < 0 then
      if From + Got >= Size then E := Got - At
      else
      begin
        if Got - At >= cMaxLine then raise EHdLineTooLong.Create('line too long');
        Owner.CheckStop;
        More := Min(Int64(Max(NativeInt(65536), Got - At)), Size - From - Got);
        Room(Got + More);
        P := FRead;
        ReadAt(S, From + Got, Got, More);
        Quotes := Quotes or (ScanByte(P + Got, More, 34) >= 0);
        High8 := High8 or HdHasHighBytes(P + Got, More);
        Inc(Got, More);
        Continue;
      end;
    if One then
    begin
      N := E;
      if P[At + N - 1] = Term then
      begin
        Dec(N);
        if (Term = 10) and (N > 0) and (P[At + N - 1] = 13) then Dec(N);
      end;
    end
    else
      N := HdStripEol(P + At, E, F^, Eol);
    if (N > 0) and not ((I = 0) and (Line = 0) and Owner.FOpt.Rules.Header) then
    begin
      X.Pos := (UInt64(I) shl (2 * cPieceBits)) or (UInt64(From + At - Start) shl cPieceBits) or UInt64(Line);
      if FConv[S] and (not One or (High8 and HdHasHighBytes(P + At, N))) then
      begin
        SetString(T, PAnsiChar(P + At), N);
        T := Owner.Utf8Of(S, T);
        N := Length(T);
        if Length(FText) < N + cSlack then SetLength(FText, N * 2 + cSlack);
        if N > 0 then Move(T[1], FText[0], N);
        Entry(S, @FText[0], N, True, X);
      end
      else
        Entry(S, P + At, N, Quotes, X);
      FBatch[FBatchN] := X;
      Inc(FBatchN);
      if FBatchN = cBatch then FlushBatch(S);
      Inc(FRows[S]);
    end;
    Inc(Line);
    Inc(At, E);
  end;
  FlushBatch(S);
  Owner.FPieceLines[S][I] := Line;
  AtomicIncrement(Owner.FDone, Min(Int64(cPiece), Size - Start));
end;

{ Hash da chave e da linha. Q pode ser lido um pouco alem de N. }
procedure TKeyWorker.Entry(S: THdSide; Q: PByte; N: NativeInt; AQuotes: Boolean; var X: TKeyEntry);
var
  R: TDiffRuleSet;
  Cols, I, K: Integer;
  A, B, E, At: NativeInt;
  Delim: Byte;
  Inside: Boolean;
  O: PByte;
  Own: TKeyDiff;
begin
  Own := Owner;
  R := FRules[S];
  X.Key := 7;
  if Own.FPlain and AQuotes then AQuotes := ScanByte(Q, N, 34) >= 0;
  if Own.FPlain and not AQuotes and (Own.FKeyMax <= 4096) then
  begin
    { Caminho comum: sem aspas nem regras, so' procura as colunas da chave. }
    if Length(FA) < Own.FKeyMax then
    begin
      SetLength(FA, Own.FKeyMax);
      SetLength(FB, Own.FKeyMax);
    end;
    Delim := R.Delim;
    Cols := 0;
    At := 0;
    while Cols < Own.FKeyMax do
    begin
      E := ScanByte(Q + At, N - At, Delim);
      FA[Cols] := At;
      if E < 0 then FB[Cols] := N else FB[Cols] := At + E;
      Inc(Cols);
      if E < 0 then Break;
      At := At + E + 1;
    end;
    for I := 0 to High(Own.FKeyCols) do
      for K := Own.FKeyCols[I].A to Min(Own.FKeyCols[I].B, Max(Cols, Own.FKeyCols[I].A)) do
        if K <= Cols then X.Key := KeyHash(Q + FA[K - 1], FB[K - 1] - FA[K - 1], X.Key)
        else X.Key := KeyHash(nil, 0, X.Key);
    X.Row := KeyHash(Q, N, 11);
    Exit;
  end;
  if Own.FOpt.Rules.Fixed then
    for I := 0 to High(Own.FKeyCols) do
    begin
      FixedPart(Q, N, Own.FKeyCols[I].A, Own.FKeyCols[I].B, A, B);
      E := Own.Fold(Q + A, B - A, FFold);
      X.Key := KeyHash(PByte(FFold), E, X.Key);
    end
  else
  begin
    Cols := R.Split(Q, N);
    for I := 0 to High(Own.FKeyCols) do
      for K := Own.FKeyCols[I].A to Min(Own.FKeyCols[I].B, Max(Cols, Own.FKeyCols[I].A)) do
      begin
        A := 0;
        B := 0;
        if K <= Cols then R.Field(K - 1, A, B);
        { "123" e 123 sao a mesma chave. }
        if (B - A >= 2) and (Q[A] = 34) and (Q[B - 1] = 34) then
        begin
          Inc(A);
          Dec(B);
        end;
        if Own.FPlain then X.Key := KeyHash(Q + A, B - A, X.Key)
        else
        begin
          E := Own.Fold(Q + A, B - A, FFold);
          X.Key := KeyHash(PByte(FFold), E, X.Key);
        end;
      end;
    if Own.FPlain then
    begin
      { A linha sem as aspas de fora dos campos: a mesma de um arquivo gravado sem aspas. Com o
        separador dentro de um campo isso ficaria ambiguo: outra marca e outra semente. }
      if Length(FFold) < N + cSlack then SetLength(FFold, N * 2 + cSlack);
      O := @FFold[0];
      At := 0;
      Delim := R.Delim;
      Inside := False;
      for I := 0 to Cols - 1 do
      begin
        R.Field(I, A, B);
        if (B - A >= 2) and (Q[A] = 34) and (Q[B - 1] = 34) then
        begin
          Inc(A);
          Dec(B);
        end;
        Inside := Inside or (ScanByte(Q + A, B - A, Delim) >= 0);
        if I > 0 then
        begin
          O[At] := Delim;
          Inc(At);
        end;
        if B > A then Move(Q[A], O[At], B - A);
        Inc(At, B - A);
      end;
      if not Inside then X.Row := KeyHash(O, At, 11)
      else
      begin
        X.Row := 13;
        for I := 0 to Cols - 1 do
        begin
          R.Field(I, A, B);
          if (B - A >= 2) and (Q[A] = 34) and (Q[B - 1] = 34) then
          begin
            Inc(A);
            Dec(B);
          end;
          X.Row := KeyHash(Q + A, B - A, X.Row);
        end;
      end;
      Exit;
    end;
  end;
  if not Own.FOpt.Rules.Fixed or Own.FOpt.Rules.Active or Own.FOpt.IgnoreCase or Own.FOpt.IgnoreSpace then
  begin
    N := R.Canon(Q, N);
    Q := R.Buffer;
    if Own.FOpt.IgnoreCase or Own.FOpt.IgnoreSpace then
    begin
      N := Own.Fold(Q, N, FFold);
      Q := PByte(FFold);
    end;
  end;
  X.Row := KeyHash(Q, N, 11);
end;

procedure TKeyWorker.FlushBatch(S: THdSide);
var
  I, N, K, U, Parts, Block: Integer;
  X: PKeyEntry;
begin
  N := FBatchN;
  FBatchN := 0;
  if N = 0 then Exit;
  if Owner.FPass = 0 then
  begin
    Owner.FSieve.Add(S, @FBatch[0], N);
    Exit;
  end;
  if Assigned(Owner.FSieve) then N := Owner.FSieve.Filter(@FBatch[0], N);
  Inc(FStored[S], N);
  Parts := Length(FBufs[S]);
  Block := Owner.FBlock;
  for I := 0 to N - 1 do
  begin
    X := @FBatch[I];
    { Pelos bits de cima: cada parte e' uma faixa de chaves (ver Arrange). }
    K := Integer(((X.Key shr 32) * UInt64(Parts)) shr 32);
    if FBufs[S][K] = nil then FBufs[S][K] := NewBlock;
    U := FUsed[S][K];
    (FBufs[S][K] + U)^ := X^;
    Inc(U);
    if U = Block then
    begin
      if Owner.FStore[S].Give(K, FBufs[S][K], U) then FBufs[S][K] := nil;
      U := 0;
    end;
    FUsed[S][K] := U;
  end;
end;

procedure TKeyWorker.GiveAll;
var
  S: THdSide;
  I: Integer;
begin
  for S := hdLeft to hdRight do
    for I := 0 to High(FBufs[S]) do
      if FUsed[S][I] > 0 then
        Owner.FStore[S].Give(I, FBufs[S][I], FUsed[S][I]);
end;

{ Por chave e, na mesma chave, pela ordem do arquivo. }
procedure SortEntries(A: PKeyEntry; L, R: Integer);
var
  I, J: Integer;
  P, T: TKeyEntry;

  function Less(const X, Y: TKeyEntry): Boolean; inline;
  begin
    Result := (X.Key < Y.Key) or ((X.Key = Y.Key) and (X.Pos < Y.Pos));
  end;

begin
  while R - L > 16 do
  begin
    I := L;
    J := R;
    P := A[L + (R - L) div 2];
    repeat
      while Less(A[I], P) do Inc(I);
      while Less(P, A[J]) do Dec(J);
      if I <= J then
      begin
        T := A[I];
        A[I] := A[J];
        A[J] := T;
        Inc(I);
        Dec(J);
      end;
    until I > J;
    { O lado menor por recursao: a pilha nao cresce. }
    if J - L < R - I then
    begin
      SortEntries(A, L, J);
      L := I;
    end
    else
    begin
      SortEntries(A, I, R);
      R := J;
    end;
  end;
  for I := L + 1 to R do
  begin
    T := A[I];
    J := I - 1;
    while (J >= L) and Less(T, A[J]) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

{ Poe a parte na ordem da chave. As chaves sao hashes espalhados por igual na faixa da parte: cada
  uma vai direto para perto do seu lugar, e sobra ordenar poucos vizinhos. }
procedure TKeyWorker.Arrange(S: THdSide; APart, AParts, N: Integer);
var
  Slots, I, K, C, From: Integer;
  Scale, Base: UInt64;
  X: PKeyEntry;
  T: TKeyEntries;
begin
  if N < 64 then
  begin
    if N > 1 then SortEntries(PKeyEntry(FPart[S]), 0, N - 1);
    Exit;
  end;
  Slots := Max(16, N div 4);
  Scale := UInt64(AParts) * UInt64(Slots);
  if Scale > UInt64($FFFFFFFF) then
  begin
    SortEntries(PKeyEntry(FPart[S]), 0, N - 1);
    Exit;
  end;
  Base := UInt64(APart) * UInt64(Slots);
  if Length(FAt) < Slots + 1 then SetLength(FAt, Slots + Slots div 4 + 1);
  FillChar(FAt[0], (Slots + 1) * SizeOf(Integer), 0);
  X := PKeyEntry(FPart[S]);
  for I := 0 to N - 1 do
  begin
    Inc(FAt[NativeInt(((X.Key shr 32) * Scale) shr 32 - Base)]);
    Inc(X);
  end;
  From := 0;
  for K := 0 to Slots do
  begin
    C := FAt[K];
    FAt[K] := From;
    Inc(From, C);
  end;
  if Length(FTemp) < Length(FPart[S]) then
  begin
    FTemp := nil;
    SetLength(FTemp, Length(FPart[S]));
  end;
  X := PKeyEntry(FPart[S]);
  for I := 0 to N - 1 do
  begin
    K := Integer(((X.Key shr 32) * Scale) shr 32 - Base);
    FTemp[FAt[K]] := X^;
    Inc(FAt[K]);
    Inc(X);
  end;
  T := FPart[S];
  FPart[S] := FTemp;
  FTemp := T;
  { Agora FAt[K] e' o fim do grupo K. }
  From := 0;
  for K := 0 to Slots - 1 do
  begin
    C := FAt[K];
    if C - From > 1 then SortEntries(PKeyEntry(FPart[S]), From, C - 1);
    From := C;
  end;
end;

function TKeyWorker.OfsOf(const X: TKeyEntry): Int64;
begin
  Result := (Int64(X.Pos shr (2 * cPieceBits)) shl cPieceBits) + Int64((X.Pos shr cPieceBits) and (cPiece - 1));
end;

{ Um registro com numeros dentro da tolerancia e o resto igual. }
function TKeyWorker.SameWithin(const L, R: TKeyEntry): Boolean;
var
  S: THdSide;
  Raw: RawByteString;
  H: array[THdSide] of UInt64;
  N: NativeInt;
  I: Integer;
begin
  for S := hdLeft to hdRight do
  begin
    if S = hdLeft then Raw := Owner.Utf8Of(S, Owner.RawAt(FFiles[S], S, OfsOf(L)))
    else Raw := Owner.Utf8Of(S, Owner.RawAt(FFiles[S], S, OfsOf(R)));
    FRules[S].Collect := True;
    N := FRules[S].Canon(PByte(PAnsiChar(Raw)), Length(Raw));
    N := Owner.Fold(FRules[S].Buffer, N, FFold);
    H[S] := KeyHash(PByte(FFold), N, 11);
  end;
  Result := (H[hdLeft] = H[hdRight]) and (FRules[hdLeft].NumCount = FRules[hdRight].NumCount);
  if Result then
    for I := 0 to FRules[hdLeft].NumCount - 1 do
      if not HdClose(FRules[hdLeft].Nums[I], FRules[hdRight].Nums[I], Owner.FOpt.Rules.Tolerance) then Exit(False);
end;

procedure TKeyWorker.AddItem(AKind: TKeyKind; L, R: PKeyEntry);

  procedure Put(var AItem: TKeyItem; S: THdSide; X: PKeyEntry);
  begin
    AItem.Ofs[S] := 0;
    AItem.Line[S] := 0;
    if X = nil then Exit;
    AItem.Ofs[S] := OfsOf(X^);
    AItem.Line[S] := Owner.FPieceBase[S][Integer(X.Pos shr (2 * cPieceBits))] + Int64(X.Pos and (cPiece - 1)) + 1;
  end;

begin
  Inc(FTotals[AKind]);
  if (Owner.FKept >= Owner.MaxItems) or (AtomicIncrement(Owner.FKept) > Owner.MaxItems) then Exit;
  if FCount >= Length(FItems) then SetLength(FItems, Max(1024, FCount + FCount div 2));
  FItems[FCount].Kind := AKind;
  Put(FItems[FCount], hdLeft, L);
  Put(FItems[FCount], hdRight, R);
  Inc(FCount);
end;

procedure TKeyWorker.MatchPart(I: Integer);
var
  A: array[THdSide] of PKeyEntry;
  N, P, E: array[THdSide] of Integer;
  S: THdSide;
  K: UInt64;
  Turn: Integer;

  procedure Pair(L, R: PKeyEntry);
  begin
    if (L.Row = R.Row) or ((Owner.FOpt.Rules.Tolerance > 0) and SameWithin(L^, R^)) then Inc(FSame)
    else AddItem(kkChanged, L, R);
  end;

  { Repetidas: tira as linhas iguais dos dois lados e casa o resto na ordem. }
  procedure Several;
  var
    L, R, NL, NR, J, M, Left, C: Integer;
    Taken: array[0..63] of Boolean;
    Used: TDictionary<UInt64, Integer>;
    AL, AR: PKeyEntry;
  begin
    AL := A[hdLeft] + P[hdLeft];
    AR := A[hdRight] + P[hdRight];
    NL := E[hdLeft] - P[hdLeft];
    NR := E[hdRight] - P[hdRight];
    Left := 0;                    { sobras da esquerda, no comeco }
    M := NR;                      { sobras da direita, a partir de M }
    if (NR <= Length(Taken)) and (NL <= 256) then
    begin
      FillChar(Taken, NR, 0);
      for L := 0 to NL - 1 do
      begin
        C := -1;
        for R := 0 to NR - 1 do
          if not Taken[R] and (AR[R].Row = AL[L].Row) then
          begin
            C := R;
            Break;
          end;
        if C >= 0 then
        begin
          Taken[C] := True;
          Inc(FSame);
        end
        else
        begin
          AL[Left] := AL[L];
          Inc(Left);
        end;
      end;
      for R := NR - 1 downto 0 do
        if not Taken[R] then
        begin
          Dec(M);
          AR[M] := AR[R];
        end;
    end
    else
    begin
      Used := TDictionary<UInt64, Integer>.Create;
      try
        for J := 0 to NR - 1 do
        begin
          if not Used.TryGetValue(AR[J].Row, C) then C := 0;
          Used.AddOrSetValue(AR[J].Row, C + 1);
        end;
        for J := 0 to NL - 1 do
          if Used.TryGetValue(AL[J].Row, C) and (C > 0) then
          begin
            Used[AL[J].Row] := C - 1;
            Inc(FSame);
          end
          else
          begin
            AL[Left] := AL[J];
            Inc(Left);
          end;
        { O que sobrou em Used sao as linhas da direita sem par: ficam as ultimas de cada. }
        for J := NR - 1 downto 0 do
        begin
          C := Used[AR[J].Row];
          if C > 0 then
          begin
            Used[AR[J].Row] := C - 1;
            Dec(M);
            AR[M] := AR[J];
          end;
        end;
      finally
        Used.Free;
      end;
    end;
    J := 0;
    while (J < Left) and (M < NR) do
    begin
      Pair(AL + J, AR + M);
      Inc(J);
      Inc(M);
    end;
    while J < Left do
    begin
      AddItem(kkOnlyLeft, AL + J, nil);
      Inc(J);
    end;
    while M < NR do
    begin
      AddItem(kkOnlyRight, nil, AR + M);
      Inc(M);
    end;
  end;

var
  J: Integer;
begin
  for S := hdLeft to hdRight do
  begin
    Owner.FStore[S].Load(I, FPart[S], N[S]);
    Owner.CheckStop;
    Arrange(S, I, Length(Owner.FStore[S].FLists), N[S]);
    A[S] := PKeyEntry(FPart[S]);
    P[S] := 0;
  end;
  Turn := 0;
  while (P[hdLeft] < N[hdLeft]) or (P[hdRight] < N[hdRight]) do
  begin
    Inc(Turn);
    if Turn and 1023 = 0 then Owner.CheckStop;
    if P[hdLeft] >= N[hdLeft] then K := A[hdRight][P[hdRight]].Key
    else if P[hdRight] >= N[hdRight] then K := A[hdLeft][P[hdLeft]].Key
    else if A[hdLeft][P[hdLeft]].Key < A[hdRight][P[hdRight]].Key then K := A[hdLeft][P[hdLeft]].Key
    else K := A[hdRight][P[hdRight]].Key;
    for S := hdLeft to hdRight do
    begin
      E[S] := P[S];
      while (E[S] < N[S]) and (A[S][E[S]].Key = K) do Inc(E[S]);
      if E[S] - P[S] > 1 then Inc(FRepeated, E[S] - P[S] - 1);
    end;
    if (E[hdLeft] - P[hdLeft] = 1) and (E[hdRight] - P[hdRight] = 1) then
      Pair(A[hdLeft] + P[hdLeft], A[hdRight] + P[hdRight])
    else if (E[hdLeft] > P[hdLeft]) and (E[hdRight] > P[hdRight]) then
      Several
    else
    begin
      for J := P[hdLeft] to E[hdLeft] - 1 do AddItem(kkOnlyLeft, A[hdLeft] + J, nil);
      for J := P[hdRight] to E[hdRight] - 1 do AddItem(kkOnlyRight, nil, A[hdRight] + J);
    end;
    P := E;
  end;
end;

{ O lado mais atrasado: os dois terminam juntos. }
function TKeyDiff.NextPiece(out S: THdSide; out APiece: Integer): Boolean;
begin
  FLock.Enter;
  try
    if FNext[hdLeft] >= FPieces[hdLeft] then S := hdRight
    else if FNext[hdRight] >= FPieces[hdRight] then S := hdLeft
    else if Int64(FNext[hdLeft]) * FPieces[hdRight] <= Int64(FNext[hdRight]) * FPieces[hdLeft] then S := hdLeft
    else S := hdRight;
    APiece := FNext[S];
    Result := APiece < FPieces[S];
    if Result then Inc(FNext[S]);
  finally
    FLock.Leave;
  end;
end;

{ Na ordem do arquivo da esquerda; o que so' existe na direita vai pela linha de la'. }
procedure TKeyDiff.SortItems;
begin
  SetLength(FItems, FCount);
  TArray.Sort<TKeyItem>(FItems, TComparer<TKeyItem>.Construct(
    function(const X, Y: TKeyItem): Integer
    var
      A, B: Int64;
    begin
      A := X.Line[hdLeft];
      if A = 0 then A := X.Line[hdRight];
      B := Y.Line[hdLeft];
      if B = 0 then B := Y.Line[hdRight];
      Result := CompareValue(A, B);
      if Result = 0 then Result := Ord(X.Kind) - Ord(Y.Kind);
    end));
end;

{ Linhas dos dois arquivos, por uma amostra do comeco e do meio de cada um. }
function TKeyDiff.RowsEstimate: Int64;
const
  cSample = 512 * 1024;
var
  S: THdSide;
  F: THdFileInfo;
  H: THandle;
  B: TBytes;
  K: Integer;
  At, N, E, Seen: NativeInt;
  Lines: Int64;
  Ov: TOverlapped;
  Got: DWORD;
  O: Int64;
begin
  Result := 0;
  SetLength(B, cSample);
  for S := hdLeft to hdRight do
  begin
    F := Info(S);
    if F.Size = 0 then Continue;
    H := OpenRandom(F.Path);
    try
      Lines := 1;
      Seen := 0;
      for K := 0 to 1 do
      begin
        O := F.Size div 2 * K and not Int64(7);
        FillChar(Ov, SizeOf(Ov), 0);
        Ov.Offset := DWORD(O);
        Ov.OffsetHigh := DWORD(O shr 32);
        if not ReadFile(H, B[0], cSample, Got, @Ov) then Continue;
        N := Got;
        Inc(Seen, N);
        At := 0;
        while At < N do
        begin
          E := HdLineEnd(@B[At], N - At, F);
          if E < 0 then Break;
          Inc(At, E);
          Inc(Lines);
        end;
      end;
      Inc(Result, Trunc(F.Size / Max(1, Seen) * Lines) + 1);
    finally
      CloseHandle(H);
    end;
  end;
end;

procedure TKeyDiff.FreeArenas;
var
  P: Pointer;
begin
  for P in FArenas do VirtualFree(P, 0, MEM_RELEASE);
  FArenas := nil;
end;

{ Trabalha com todos os nucleos ate' acabar; levanta o erro de qualquer um. }
procedure TKeyDiff.RunWorkers(AMatch: Boolean);
var
  W: TArray<TKeyWorker>;
  I, N: Integer;
  S: THdSide;
  E: Exception;
begin
  FNext[hdLeft] := 0;
  FNext[hdRight] := 0;
  N := Threads;
  if N <= 0 then N := EnsureRange(TThread.ProcessorCount, 2, {$IFDEF WIN64}32{$ELSE}4{$ENDIF});
  if AMatch then N := Min(N, Length(FStore[hdLeft].FLists))
  else N := Min(N, Max(1, FPieces[hdLeft] + FPieces[hdRight]));
  SetLength(W, N);
  try
    for I := 0 to N - 1 do W[I] := TKeyWorker.Create(Self, AMatch);
    for I := 0 to N - 1 do W[I].Start;
    for I := 0 to N - 1 do W[I].WaitFor;
  finally
    for I := 0 to N - 1 do W[I].Free;
  end;
  if Assigned(FWorkErr) then
  begin
    E := FWorkErr;
    FWorkErr := nil;
    raise E;
  end;
  CheckStop;
  if not AMatch then
    for S := hdLeft to hdRight do
      if not HdSameFile(Info(S).Path, Info(S).Id) then raise EHdChanged.Create('file changed');
end;

procedure TKeyDiff.Run;
var
  S: THdSide;
  Est, Bytes, Room: Int64;
  I, N, W: Integer;
  Mem: TMemoryStatusEx;
begin
  FMaxMem := MaxMemory;
  if FMaxMem <= 0 then
  begin
    { Metade do que esta' livre: os outros programas nao vao para o disco. }
    FillChar(Mem, SizeOf(Mem), 0);
    Mem.dwLength := SizeOf(Mem);
    GlobalMemoryStatusEx(Mem);
    FMaxMem := EnsureRange(Int64(Mem.ullAvailPhys div 2), Int64(256) shl 20,
      {$IFDEF WIN64}Int64(16) shl 30{$ELSE}Int64(384) shl 20{$ENDIF});
  end;
  for S := hdLeft to hdRight do
  begin
    SetLength(FPieceLines[S], FPieces[S]);
    SetLength(FPieceBase[S], FPieces[S]);
  end;
  try
    Est := RowsEstimate;
    FTwoPass := (Mode = kmSieve) or ((Mode = kmAuto) and (Est * SizeOf(TKeyEntry) > FMaxMem));
    Room := FMaxMem;
    if FTwoPass then
    begin
      FWork := FWork * 2;
      FSieve := TKeySieve.Create(Est, FMaxMem div 2);
      Room := Max(Int64(64) shl 20, FMaxMem - FSieve.FBytes);
      FPass := 0;
      RunWorkers(False);
      Est := Trunc((FRows[hdLeft] + FRows[hdRight]) * FSieve.Share) + FSieve.FDups * 4;
    end;
    { A segunda vez so' se a selecao nao fechar: lados com quantidades diferentes de fora. }
    repeat
      for S := hdLeft to hdRight do
      begin
        FRows[S] := 0;
        FStored[S] := 0;
      end;
      FMemUsed := 0;
      FPass := 1;
      Bytes := Est * SizeOf(TKeyEntry);
      N := Parts;
      if N = 0 then N := EnsureRange(Bytes div cPartBytes + 1, 1, cMaxParts);
      W := Max(2, TThread.ProcessorCount);
      { Os blocos em preenchimento usam ate' 1/8 da memoria. }
      FBlock := EnsureRange(FMaxMem div 8 div (Int64(W) * N * 2 * SizeOf(TKeyEntry)), 128,
        IfThen(Bytes < Room, cMemBlock, cMaxBlock));
      FreeArenas;
      for S := hdLeft to hdRight do
      begin
        FreeAndNil(FStore[S]);
        FStore[S] := TKeyStore.Create(N, FBlock, @FMemUsed, Room);
      end;
      RunWorkers(False);
      if (FSieve = nil) or (FRows[hdLeft] - FStored[hdLeft] = FRows[hdRight] - FStored[hdRight]) then Break;
      FreeAndNil(FSieve);
      Est := FRows[hdLeft] + FRows[hdRight];
      FWork := FWork + FWork div 2;
    until False;
    if Assigned(FSieve) then
    begin
      FSame := FRows[hdLeft] - FStored[hdLeft];
      FreeAndNil(FSieve);
    end;
    for S := hdLeft to hdRight do
    begin
      Inc(FTempBytes, FStore[S].Size);
      for I := 1 to FPieces[S] - 1 do
        FPieceBase[S][I] := FPieceBase[S][I - 1] + FPieceLines[S][I - 1];
    end;
    FParts := N;
    RunWorkers(True);
  finally
    FreeAndNil(FSieve);
    FreeAndNil(FStore[hdLeft]);
    FreeAndNil(FStore[hdRight]);
    FreeArenas;
    FPieceLines[hdLeft] := nil;
    FPieceLines[hdRight] := nil;
  end;
  SortItems;
end;

{ --- leitura para a tela ----------------------------------------------------- }

function TKeyDiff.Fields(I: Integer; S: THdSide): TArray<string>;
var
  T: string;
  K, P, N: Integer;
  Cut: TArray<Integer>;

  procedure AddCut(V: Integer);
  begin
    if (V > 1) and (V <= Length(T)) then
    begin
      SetLength(Cut, Length(Cut) + 1);
      Cut[High(Cut)] := V;
    end;
  end;

begin
  Result := nil;
  if (I < 0) or (I >= FCount) or (FItems[I].Line[S] = 0) then Exit;
  if FFile[S] = INVALID_HANDLE_VALUE then FFile[S] := OpenRandom(Info(S).Path);
  T := FProbe.DecodeText(S, RawAt(FFile[S], S, FItems[I].Ofs[S]));
  if not FOpt.Rules.Fixed then Exit(DiffSplitText(T, FDelim));
  { Largura fixa: corta nos limites da chave e das colunas ignoradas. }
  Cut := nil;
  for K := 0 to High(FKeyCols) do
  begin
    AddCut(FKeyCols[K].A);
    AddCut(FKeyCols[K].B + 1);
  end;
  for K := 0 to High(FIgnore) do
  begin
    AddCut(FIgnore[K].A);
    AddCut(FIgnore[K].B + 1);
  end;
  TArray.Sort<Integer>(Cut);
  P := 1;
  for K := 0 to Length(Cut) do
  begin
    if K < Length(Cut) then N := Cut[K] else N := Length(T) + 1;
    if N = P then Continue;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Copy(T, P, N - P);
    P := N;
  end;
end;

function TKeyDiff.KeyText(I: Integer): string;
var
  S: THdSide;
  F: TArray<string>;
  T: string;
  K, C: Integer;
begin
  Result := '';
  if (I < 0) or (I >= FCount) then Exit;
  if FItems[I].Line[hdLeft] > 0 then S := hdLeft else S := hdRight;
  F := Fields(I, S);
  if FOpt.Rules.Fixed then
  begin
    T := string.Join('', F);
    for K := 0 to High(FKeyCols) do
    begin
      if K > 0 then Result := Result + ' | ';
      Result := Result + Trim(Copy(T, FKeyCols[K].A, FKeyCols[K].B - FKeyCols[K].A + 1));
    end;
    Exit;
  end;
  for K := 0 to High(FKeyCols) do
    for C := FKeyCols[K].A to Min(FKeyCols[K].B, Length(F)) do
    begin
      if Result <> '' then Result := Result + ' | ';
      Result := Result + F[C - 1];
    end;
end;

function TKeyDiff.ColName(ACol: Integer): string;
begin
  if (ACol >= 1) and (ACol <= Length(FNames)) and (Trim(FNames[ACol - 1]) <> '') then
    Result := Trim(FNames[ACol - 1])
  else
    Result := IntToStr(ACol);
end;

function TKeyDiff.ChangedCols(I: Integer): TArray<Integer>;
var
  A, B: TArray<string>;
  C, N, K, P: Integer;
  X, Y: string;
  RL, RR: TDiffRuleSet;
  Same, Skip: Boolean;

  function Text(R: TDiffRuleSet; const V: string): string;
  var
    U: UTF8String;
    L: NativeInt;
    Raw: RawByteString;
    Buf: TBytes;
  begin
    U := UTF8Encode(V);
    R.Collect := True;
    L := R.CanonField(PByte(PAnsiChar(U)), Length(U));
    L := Fold(R.Buffer, L, Buf);
    SetString(Raw, PAnsiChar(Buf), L);
    Result := string(Raw);
  end;

begin
  Result := nil;
  if (I < 0) or (I >= FCount) or (FItems[I].Kind <> kkChanged) then Exit;
  A := Fields(I, hdLeft);
  B := Fields(I, hdRight);
  RL := NewRules(hdLeft);
  RR := NewRules(hdRight);
  try
    N := 0;
    P := 1;
    for C := 0 to Max(Length(A), Length(B)) - 1 do
    begin
      if FOpt.Rules.Fixed then
      begin
        { Aqui o numero do campo e' so' a ordem do pedaco. }
        Skip := DiffInCols(FIgnore, P);
        if C < Length(A) then Inc(P, Length(A[C]));
      end
      else
        Skip := DiffInCols(FIgnore, C + 1);
      if Skip then Continue;
      Same := (C < Length(A)) and (C < Length(B));
      if Same then
      begin
        X := Text(RL, A[C]);
        Y := Text(RR, B[C]);
        Same := (X = Y) and (RL.NumCount = RR.NumCount);
        if Same then
          for K := 0 to RL.NumCount - 1 do
            if not HdClose(RL.Nums[K], RR.Nums[K], FOpt.Rules.Tolerance) then Same := False;
      end;
      if Same then Continue;
      SetLength(Result, N + 1);
      Result[N] := C + 1;
      Inc(N);
    end;
  finally
    RL.Free;
    RR.Free;
  end;
end;

procedure TKeyDiff.ExportCsv(const AOut: string; const AStop: THdStop; const AProgress: THdProgress;
  const AKindNames, AHead: array of string);
var
  Fs: TFileStream;
  Buf: TStringBuilder;
  I, K, C: Integer;
  Cols: TArray<Integer>;
  A, B: TArray<string>;
  Bom: TBytes;

  function Q(const V: string): string;
  begin
    Result := '"' + StringReplace(V, '"', '""', [rfReplaceAll]) + '"';
  end;

  procedure Flush;
  var
    X: TBytes;
  begin
    X := TEncoding.UTF8.GetBytes(Buf.ToString);
    if Length(X) > 0 then Fs.WriteBuffer(X[0], Length(X));
    Buf.Clear;
  end;

  procedure Row(const ACol, L, R: string);
  begin
    Buf.Append(Q(AKindNames[Ord(FItems[I].Kind)])).Append(';').Append(Q(KeyText(I))).Append(';')
      .Append(Q(ACol)).Append(';').Append(Q(L)).Append(';').Append(Q(R)).Append(';')
      .Append(FItems[I].Line[hdLeft]).Append(';').Append(FItems[I].Line[hdRight]).Append(#13#10);
  end;

  function At(const F: TArray<string>; N: Integer): string;
  begin
    if N <= Length(F) then Result := F[N - 1] else Result := '';
  end;

begin
  Fs := TFileStream.Create(AOut, fmCreate);
  Buf := TStringBuilder.Create;
  try
    try
      Bom := TEncoding.UTF8.GetPreamble;
      Fs.WriteBuffer(Bom[0], Length(Bom));
      for K := 0 to High(AHead) do
      begin
        if K > 0 then Buf.Append(';');
        Buf.Append(Q(AHead[K]));
      end;
      Buf.Append(#13#10);
      for I := 0 to FCount - 1 do
      begin
        if I and 255 = 0 then
        begin
          if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
          if Assigned(AProgress) then AProgress(I, FCount);
        end;
        A := Fields(I, hdLeft);
        B := Fields(I, hdRight);
        if FItems[I].Kind = kkChanged then
        begin
          Cols := ChangedCols(I);
          for C in Cols do Row(ColName(C), At(A, C), At(B, C));
        end
        else if FDelim = #0 then Row('', string.Join('', A), string.Join('', B))
        else Row('', string.Join(string(FDelim), A), string.Join(string(FDelim), B));
        if Buf.Length > 1024 * 1024 then Flush;
      end;
      Flush;
    finally
      Buf.Free;
      Fs.Free;
    end;
  except
    System.SysUtils.DeleteFile(AOut);
    raise;
  end;
end;

end.
