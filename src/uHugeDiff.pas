unit uHugeDiff;

{ Diff de dois arquivos inteiros, de qualquer tamanho, com memoria limitada (motor da aba
  "Diff entre dois arquivos").

  Comparacao (thread propria):
  - trechos iguais: comparacao de bytes em blocos, contando quebras de linha;
  - na primeira diferenca volta ao inicio da linha e alinha uma janela de linhas por hash
    (o algoritmo do GNU diff, com limite; senao ancoras de linhas unicas). Sem alinhamento, a
    janela cresce;
  - entre linhas repetidas ha' varios alinhamentos do mesmo tamanho: fica o mesmo que o
    WinMerge mostra (ver THdAligner);
  - na maior janela, procura adiante, nos dois arquivos, onde o texto volta a coincidir
    (bloco enorme inserido de um lado), com um total de leitura extra limitado.

  Em memoria ficam so' os blocos diferentes (linha, posicao e tamanho nos dois lados) e um
  ponto conhecido (linha, posicao) a cada ~1 MB. O texto e' lido do disco quando aparece.
  Acima de MaxBlocks diferencas, as vizinhas sao agrupadas: o resultado continua exato em
  bytes, so' menos detalhado.

  Mesclagem: copiar um bloco ou linhas so' marca a decisao. Save grava tudo de uma vez e o
  original fica intacto se falhar: FastCommitRanges (diario, indice de linhas) ou, com muito
  conteudo ou copia .bak, arquivo novo na mesma pasta + ReplaceFile. Depois de gravar, os
  blocos sao ajustados em memoria, sem comparar de novo.

  Entre dois blocos seguidos ha' sempre o mesmo numero de linhas nos dois lados. }

{$POINTERMATH ON}
{$Q-}
{$R-}

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.SyncObjs,
  System.Generics.Collections, System.RegularExpressions, uTextEncoding, uDiffRules;

type
  THdSide = (hdLeft, hdRight);
  THdWhite = (hwCompare, hwChanges, hwAll);

  THdOptions = record
    White: THdWhite;
    IgnoreCase, IgnoreEol, IgnoreBlank, IgnoreNumbers: Boolean;
    { Expressao regular: bloco em que todas as linhas casam nao conta como diferenca. }
    Filter: string;
    { Colunas ignoradas, data/hora, valor e tolerancia. }
    Rules: TDiffRules;
    class function Default: THdOptions; static;
  end;

  THdTake = (htNone, htLeft, htRight);   { conteudo escolhido para os dois lados }

  { Tipo de diferenca, para a legenda e as regras de mesclagem. }
  THdKind = (hkChanged, hkOnlyLeft, hkOnlyRight, hkMoved, hkConflict, hkIgnored, hkPending);
  THdKinds = set of THdKind;
  THdKindCounts = array[THdKind] of Int64;

  THdBoth = array[THdSide] of Int64;

  THdBlock = record
    Line, Count, Ofs, Len: array[THdSide] of Int64;   { Line: 1-based; Ofs: a partir de 0 }
    Edit: array[THdSide] of Integer;   { 1-based em FTexts; 0 = texto do arquivo }
    Take: THdTake;
    Trivial: Boolean;    { so' linhas em branco/filtradas: aparece, mas nao conta }
    Conflict: Boolean;   { 3 arquivos: os dois lados mudaram em relacao 'a base }
    { Bloco que so' existe de um lado e aparece igual no outro: linha de la'. 0 = nao. }
    Moved: Int64;
    Base, BaseCount: Int64;   { 3 arquivos: linhas da base; Base = 0: sem correspondencia }
    Skip: array[THdSide] of Boolean;   { fica fora da proxima gravacao deste lado }
    Seen: Boolean;       { marcado pelo usuario como revisado }
    function Kind: THdKind;
    function Rows: Int64;
    function Pending: Boolean;
  end;
  THdBlocks = TArray<THdBlock>;

  THdPoint = record
    Line, Ofs: Int64;
  end;

  THdState = (hsIdle, hsRunning, hsDone, hsStopped, hsFailed);

  THdFileInfo = record
    Path: string;
    Enc: string;
    Term: Byte;
    Eol: RawByteString;
    Bom: Integer;
    Size: Int64;
    Id: TByHandleFileInformation;
    Kind: TEncodedLineScanKind;
    UnitLen: Integer;
  end;

  { Linhas de um bloco escolhidas por uma regra de mesclagem. }
  THdMark = record
    Block: Integer;
    First, Last: Int64;
  end;
  THdMarks = TArray<THdMark>;

  THdMergeRule = record
    Text: string;            { vazio = todas as linhas }
    Regex, CaseSensitive: Boolean;
    Where: Integer;          { 0 qualquer lado, 1 esquerda, 2 direita }
    Kinds: THdKinds;
  end;

  EHdError = class(Exception);
  EHdCancelled = class(EHdError);
  EHdChanged = class(EHdError);
  EHdLineTooLong = class(EHdError);
  EHdUndoGone = class(EHdError);
  EHdNoSpace = class(EHdError)
  public
    Needed, FreeBytes: Int64;
  end;

  EHdBadSession = class(EHdError);

  { Uma decisao pelas linhas dos arquivos, para sobreviver a outra comparacao deles. }
  THdDecision = record
    Line, Count: THdBoth;
    Take: THdTake;
    Seen: Boolean;
    Skip, HasText: array[THdSide] of Boolean;
    Text: array[THdSide] of RawByteString;
  end;
  THdDecisions = TArray<THdDecision>;

  { Um lugar da comparacao que a gravacao acompanha enquanto as linhas mudam de numero. }
  THdSpot = record
    Block: Integer;          { -1: linha igual dos dois lados }
    Row: Int64;              { dentro do bloco }
    Next: THdBoth;           { a linha de cada lado, ou a seguinte se ali nao ha' }
    Side: THdSide;           { lado em que a linha existe }
  end;

  { Onde a tela estava ao guardar a sessao. }
  THdSessionUi = record
    Row: Int64;              { -1: nada selecionado }
    Side: THdSide;
    Context: Integer;
    HideSeen: Boolean;
  end;

  { Uma comparacao guardada em disco: com os arquivos iguais, volta sem comparar de novo. }
  THdSession = class
  public
    Path, Enc: array[THdSide] of string;
    Size, Time: THdBoth;
    Opt: THdOptions;
    Blocks: THdBlocks;
    Points: array[THdSide] of TArray<THdPoint>;
    EndLine, EndOfs: THdBoth;
    DiffTotal, DiffLines: Int64;
    Grouped, Stopped: Boolean;
    Texts: TArray<RawByteString>;
    Ui: THdSessionUi;
    Base: THdSession;
    destructor Destroy; override;
  end;

  THdStop = reference to function: Boolean;
  THdProgress = reference to procedure(const ADone, ATotal: Int64);
  THdSink = reference to procedure(P: PByte; ALen: NativeInt);

  THdReader = class
  private
    FH: THandle;
    FBuf: TBytes;
    FBase: Int64;
    FLen: NativeInt;
    FSize: Int64;
  public
    BytesRead: Int64;
    { Onde acabou a ultima leitura de linhas: a proxima continua dali, sem procurar. }
    SeqLine, SeqOfs: Int64;
    { Quanto ler do disco por vez. }
    Chunk: NativeInt;
    constructor Create(const APath: string; const ASize: Int64);
    destructor Destroy; override;
    { Ponteiro para AOfs com pelo menos Min(AWant, resto do arquivo) bytes. }
    function Need(const AOfs: Int64; AWant: NativeInt; out AAvail: NativeInt): PByte;
  end;

  THdWindow = record
    N: Integer;
    Start: TArray<Int64>;    { N + 1 }
    Hash: TArray<UInt64>;
    Skip: TArray<Boolean>;
    AtEof: Boolean;
  end;

  THdUndo = class
    First, CurCount: Integer;
    Blocks: THdBlocks;
    Takes: TArray<THdTake>;    { usado no lugar de Blocks quando so' as decisoes mudaram }
  end;

  THdSaveResult = record
    Changed: Boolean;
    BackupPath: string;
    IndexReady, SameSize: Boolean;
    Blocks: Integer;
    LossyLines: Int64;
  end;

  THugeDiff = class
  private
    FLock: TCriticalSection;
    FInfo: array[THdSide] of THdFileInfo;
    FOpt: THdOptions;
    FThread: TThread;
    FState: THdState;
    FError: string;
    FStop: Boolean;
    FVersion: Integer;       { muda quando mudam blocos anteriores ao ultimo }
    FPendVer: Integer;       { versao em que FPend foi contado }
    FPend: array[THdSide] of Integer;
    FBlocks: THdBlocks;
    FCount: Integer;
    FPoints: array[THdSide] of TArray<THdPoint>;
    FPointCount: array[THdSide] of Integer;
    FEndLine, FEndOfs: THdBoth;   { ate' onde ja' comparou }
    FDiffTotal, FDiffLines: Int64;
    FTexts: TList<RawByteString>;
    FUndo, FRedo: TObjectList<THdUndo>;
    FNeedRecompare: Boolean;
    FRegex: TRegEx;
    FHasRegex, FPlainHash, FNeedText, FFast: Boolean;
    FScratch: array[THdSide] of TBytes;
    FLookBudget: Int64;
    FView: array[THdSide] of THdReader;
    FGrouped: Boolean;
    { Gravacao em andamento (os metodos anonimos so' podem capturar Self). }
    FSaveStop: THdStop;
    FSaveProgress: THdProgress;
    FSaveOut: THandle;
    FSaveDone, FSaveTotal: Int64;
    FRuleSet: array[THdSide] of TDiffRuleSet;
    FTolerance: Boolean;
    FKinds: THdKindCounts;       { blocos [0, FKindDone) }
    FKindDone, FKindVer: Integer;
    FBase: THugeDiff;            { base x esquerda, depois de Merge3 }
    FSeenVer: Integer;           { versao em que FSeenDone e FSeenMarks foram contados }
    FSeenDone, FSeenMarks, FSeenTotal: Integer;
    FSaveUndo, FSaveRedo: TObjectList<TObject>;   { THdSaved }
    function SamePair(const ALeft, ARight: string): Boolean;
    procedure SnapDrop(AAll: Boolean);
    procedure SnapSwap(X: TObject);
    function SnapTake(ACopy: Boolean): TObject;
    procedure SnapLimit;
    function CommitRanges(S: THdSide; const ATermsBefore: Int64; const ABeforeSwap: TProc;
      AKeep: Boolean; var ARanges): THdSaveResult;
    function SwapSave(AUndo: Boolean; const AStop: THdStop; const AProgress: THdProgress;
      const ABeforeSwap: TProc): THdSaveResult;
    function BytesOf(S: THdSide; const AOfs, ALen: Int64): RawByteString;
    procedure SaveSums(S: THdSide; out ANew, AOld: Int64);
    procedure BuildRules;
    procedure FindMoved;
    procedure MarkMoved;
    procedure ApplyTakes(const AIdx: TArray<Integer>; const ATakes: TArray<THdTake>);
    procedure SetState(AState: THdState; const AError: string = '');
    procedure Run;
    procedure CheckStop;
    procedure LoadInfo(S: THdSide; const APath: string; out ASure: Boolean);
    procedure LoadInfos(const ALeft, ARight: string);
    function Gather(S: THdSide; R: THdReader; const AOfs: Int64; AMaxLines: Integer;
      AMaxBytes: NativeInt; var W: THdWindow): Boolean;
    function HashLine(S: THdSide; P: PByte; ALen: NativeInt; out ASkip: Boolean): UInt64;
    procedure AddPoint(S: THdSide; const ALine, AOfs: Int64);
    procedure AddBlock(const B: THdBlock);
    procedure GroupBlocks;
    function LookAhead(const AW: array of THdWindow; const ALine: array of Int64;
      out AStop: THdBlock): Boolean;
    function FindPoint(S: THdSide; const ALine: Int64; out APt: THdPoint): Boolean;
    function ViewReader(S: THdSide): THdReader;
    function ReadLinesAt(S: THdSide; const AFirst: Int64; ACount, AMaxLen: Integer): TArray<RawByteString>;
    function LocateLine(S: THdSide; const ALine: Int64; out AOfs: Int64): Boolean;
    procedure ReplaceBlocks(AFirst, ACount: Integer; const ANew: THdBlocks);
    procedure PushUndo(U: THdUndo);
    function SwapUndo(U: THdUndo): THdUndo;
    procedure ConvertTo(ASrc, ADst: THdSide; AData: RawByteString; const ASink: THdSink;
      var ALossy: Int64);
    procedure Prepare(const ALeft, ARight: string; const AOpt: THdOptions);
    procedure FinishPrepare;
    procedure CountSeen;
    { Saves: SourceOf, menos o que o usuario deixou para depois. }
    function Saves(const B: THdBlock; S: THdSide; out ASrc: THdSide; out AEdit: Integer): Boolean;
    function EqualBlock(const ALeftLine, ARightLine: Int64; out X: THdBlock; out APos: Integer): Boolean;
    function ApplyOne(const D: THdDecision): Boolean;
    procedure SpotFollow(var X: THdSpot; AFixed: THdSide);
    procedure SpotsSwapped(const AWas: THdBlocks; AFixed: THdSide);
    procedure WriteState(AOut: TObject; const AStop: THdStop; const AProgress: THdProgress);
    procedure Adopt(X: THdSession);
    procedure RawRange(S: THdSide; const AOfs, ALen: Int64; const ASink: THdSink);
    function EditLineOf(const AText: string; S: THdSide; const AOldRaw: RawByteString): RawByteString;
    function SplitPoint(const B: THdBlock; ARow: Int64; out A, C: THdBlock): Boolean;
    procedure IsolateRows(const AFirst, ALast: THdPoint; out AFrom, ATo: Integer; U: THdUndo);
  public
    { Preenchido por quem mostra a tela, antes de gravar; Save, UndoSave e RedoSave atualizam. }
    Spots: array[0..2] of THdSpot;
    { FindMarks: tempo maximo em ms (0 = sem limite) e se parou por ele. }
    MarksMaxMs: Cardinal;
    MarksCut: Boolean;
    MaxBlocks: Integer;
    { Save guarda o que for preciso para UndoSave. }
    KeepUndo: Boolean;
    { Bytes substituidos guardados na memoria, por gravacao; acima disso, o arquivo inteiro. }
    UndoBytes: Int64;
    MaxWindowLines: Integer;
    MaxWindowBytes: NativeInt;
    constructor Create;
    destructor Destroy; override;
    procedure Start(const ALeft, ARight: string; const AOpt: THdOptions);
    { So' detecta codificacao e quebra de linha dos dois arquivos. }
    procedure Probe(const ALeft, ARight: string);
    { Primeiras linhas de um arquivo, sem comparar. }
    class function HeadLines(const APath: string; ACount: Integer): TArray<string>; static;
    procedure Stop;
    procedure WaitDone;
    { Volta ao estado inicial: sem arquivos, diferencas nem gravacoes para desfazer. }
    procedure Clear;
    function Percent: Double;
    function BytesDone: Int64;
    function BytesTotal: Int64;

    { Leitura: use Lock/Unlock em volta de Blocks e Count. }
    procedure Lock;
    procedure Unlock;
    property Blocks: THdBlocks read FBlocks;
    property Count: Integer read FCount;
    property Version: Integer read FVersion;
    property State: THdState read FState;
    property Error: string read FError;
    property DiffTotal: Int64 read FDiffTotal;
    property DiffLines: Int64 read FDiffLines;
    property Grouped: Boolean read FGrouped;
    property NeedRecompare: Boolean read FNeedRecompare;
    property Options: THdOptions read FOpt;
    function Info(S: THdSide): THdFileInfo;
    function EndLine(S: THdSide): Int64;
    { Texto bruto (sem quebra) das linhas pedidas, cortado em AMaxLen. }
    function ReadLines(S: THdSide; const AFirst: Int64; ACount, AMaxLen: Integer): TArray<RawByteString>;
    { Comeco das primeiras linhas de um bloco, sem quebra: nunca le' mais que AMaxLen por linha
      alem de 1 MB por bloco, por maior que ela seja. }
    function BlockHead(S: THdSide; const B: THdBlock; ACount, AMaxLen: Integer): TArray<RawByteString>;
    function DecodeText(S: THdSide; const ARaw: RawByteString): string;
    function EditText(AIndex: Integer): RawByteString;
    procedure CloseViews;
    { Proxima ocorrencia a partir de ALine (inclusive). Pode ler o arquivo todo.
      AWrap: sem achar ate' o fim, continua do outro extremo ate' ALine. }
    function FindText(S: THdSide; const AText: string; ACase: Boolean; const ALine: Int64;
      ADown: Boolean; out AFound: Int64; const AStop: THdStop; AWrap: Boolean = False;
      const AProgress: THdProgress = nil): Boolean;

    { Mesclagem. ARow: linha dentro do bloco, a partir de 0. }
    function Ready: Boolean;
    procedure TakeBlocks(AFirst, ALast: Integer; ATake: THdTake);
    { Copia so' as linhas entre dois pontos (bloco, linha do bloco), inclusive. }
    procedure TakeRows(AFirstBlock: Integer; const AFirstRow: Int64; ALastBlock: Integer;
      const ALastRow: Int64; ATake: THdTake);
    { Troca o texto de uma linha. ABlock < 0: linha igual ALine[lado]. }
    function EditLine(S: THdSide; ABlock: Integer; const ARow: Int64; const ALeftLine,
      ARightLine: Int64; const AText: string): Boolean;
    function CanUndo: Boolean;
    function CanRedo: Boolean;
    procedure Undo;
    procedure Redo;
    function PendingCount(S: THdSide): Integer;
    { De onde vem o conteudo novo do lado S. False: este bloco nao muda o lado S. }
    function SourceOf(const B: THdBlock; S: THdSide; out ASrc: THdSide; out AEdit: Integer): Boolean;
    { Os blocos que mudam o lado S, em ordem. }
    function PendingBlocks(S: THdSide): TArray<Integer>;
    procedure SetSkip(S: THdSide; ABlock: Integer; ASkip: Boolean);
    procedure ClearSkips;
    { Marca de revisado. Nao muda os arquivos nem entra no desfazer. }
    procedure MarkSeen(AFirst, ALast: Integer; AOn: Boolean);
    { Revisadas ou ja' decididas, para o progresso; e so' as marcadas. }
    function DoneCount: Integer;
    function SeenMarks: Integer;
    { Quantas diferencas ha' para revisar. }
    function SeenTotal: Integer;
    { Decisoes (ou so' as marcas de revisado) para aplicar depois de comparar de novo os mesmos
      arquivos. ApplyDecisions devolve quantas decisoes nao couberam mais. }
    function TakeDecisions(APending: Boolean): THdDecisions;
    function ApplyDecisions(const A: THdDecisions): Integer;
    { Sessao: tudo o que foi comparado e decidido. WriteSession e ReadSession podem rodar em outra
      thread. Restore: EHdChanged, com o caminho, se um arquivo mudou; nada se perde nesse caso. }
    procedure WriteSession(const AOut: string; const AUi: THdSessionUi; const AStop: THdStop;
      const AProgress: THdProgress);
    class function ReadSession(const APath: string; const AStop: THdStop;
      const AProgress: THdProgress): THdSession; static;
    procedure Restore(ASession: THdSession);
    function KindCounts: THdKindCounts;
    { Linhas que a regra alcanca; ARows: quantas. Le' o texto dos blocos. }
    function FindMarks(const ARule: THdMergeRule; const AStop: THdStop;
      const AProgress: THdProgress; out ARows: Int64): THdMarks;
    { Copia as linhas marcadas, com um unico desfazer. }
    procedure TakeMarks(const AMarks: THdMarks; ATake: THdTake);
    { Terceiro arquivo: resolve o que so' um lado mudou e marca como conflito o que os dois
      mudaram. Devolve quantos blocos resolveu. }
    function Merge3(const ABase: string; const AStop: THdStop; const AProgress: THdProgress): Integer;
    function HasBase: Boolean;
    function BasePath: string;
    function BaseText(const ALine: Int64; AMaxLen: Integer): string;
    procedure SwapSides;
    { AOut = '': grava no proprio arquivo. Chamar fora da thread da interface em arquivo grande. }
    function Save(S: THdSide; const AOut: string; ABackup: Boolean; const AStop: THdStop;
      const AProgress: THdProgress; const ABeforeSwap: TProc): THdSaveResult;
    { Bytes de disco que ficam ocupados ate' fechar se Save puder ser desfeito. 0: nada. }
    function SaveKeeps(S: THdSide; ABackup: Boolean): Int64;
    { Desfazer/refazer a ultima gravacao: so' depois de esgotar as decisoes. O arquivo e as
      decisoes voltam ao que eram; sem a comparacao daquele momento, NeedRecompare. }
    function CanUndoSave: Boolean;
    function CanRedoSave: Boolean;
    { Arquivo que a proxima chamada troca. '' = nenhum. }
    function UndoSavePath(AUndo: Boolean): string;
    function UndoSave(const AStop: THdStop; const AProgress: THdProgress;
      const ABeforeSwap: TProc): THdSaveResult;
    function RedoSave(const AStop: THdStop; const AProgress: THdProgress;
      const ABeforeSwap: TProc): THdSaveResult;
    { Relatorio: AHtml = False grava um patch unificado. }
    procedure ExportDiff(const AOut: string; AHtml: Boolean; const AStop: THdStop;
      const AProgress: THdProgress);
  end;

function HdOther(S: THdSide): THdSide; inline;
function HdTakeOf(S: THdSide): THdTake; inline;

{ Leitura de linhas brutas, tambem para uKeyDiff e uPatchApply. }
{ Quebras de linha em [P, N); ALast: onde acaba a ultima. }
function HdCountTerms(P: PByte; N: NativeInt; const F: THdFileInfo; out ALast: NativeInt): Int64;
function HdLineEnd(P: PByte; N: NativeInt; const F: THdFileInfo): NativeInt;
function HdStripEol(P: PByte; N: NativeInt; const F: THdFileInfo; out AEol: Integer): NativeInt;
function HdHashBytes(P: PByte; N: NativeInt; ASeed: UInt64): UInt64;
procedure HdWriteAll(H: THandle; P: PByte; N: NativeInt);
function HdHasHighBytes(P: PByte; N: NativeInt): Boolean;
function HdSameFile(const APath: string; const AId: TByHandleFileInformation): Boolean;
{ Dois numeros iguais dentro da tolerancia. }
function HdClose(const A, B, ATol: Double): Boolean;

implementation

uses
  System.Math, System.StrUtils, System.Types, UnUtils, uEolPolicy, uFileFormatConvert, uFastFilePaths, uFastLineEdit, uFileSessionHistory, uSaveUndo;

const
  cBuf = 8 * 1024 * 1024;
  { Para a tela: um salto na barra le' so' o que vai mostrar, e nao 8 MB de cada arquivo. }
  cViewBuf = 256 * 1024;
  cPointBytes = 1024 * 1024;
  cStartWindow = 8192;
  cWholeBytes = 64 * 1024 * 1024;      { o que falta de cada lado cabe nisto: uma janela so' }
  cGram = 4;
  cMaxLineBytes = 512 * 1024 * 1024;
  cFastPayload = 256 * 1024 * 1024;
  cJournalMax = 2000;
  cSpaceMargin = 64 * 1024 * 1024;
  cUndoBytes = 64 * 1024 * 1024;
  cUndoSaves = 20;
  cUndoBlocks = 2000000;               { blocos guardados para voltar sem comparar de novo }

function HdOther(S: THdSide): THdSide;
begin
  if S = hdLeft then Result := hdRight else Result := hdLeft;
end;

function HdTakeOf(S: THdSide): THdTake;
begin
  if S = hdLeft then Result := htLeft else Result := htRight;
end;

class function THdOptions.Default: THdOptions;
begin
  Result := System.Default(THdOptions);
  Result.IgnoreEol := True;
end;

function THdBlock.Rows: Int64;
begin
  Result := Max(Count[hdLeft], Count[hdRight]);
end;

function THdBlock.Kind: THdKind;
begin
  if Pending then Result := hkPending
  else if Trivial then Result := hkIgnored
  else if Conflict then Result := hkConflict
  else if Moved > 0 then Result := hkMoved
  else if Count[hdRight] = 0 then Result := hkOnlyLeft
  else if Count[hdLeft] = 0 then Result := hkOnlyRight
  else Result := hkChanged;
end;

function THdBlock.Pending: Boolean;
begin
  Result := (Take <> htNone) or (Edit[hdLeft] <> 0) or (Edit[hdRight] <> 0);
end;

{ --- bytes ---------------------------------------------------------------- }

function HdClose(const A, B, ATol: Double): Boolean;
begin
  { Folga do arredondamento binario: 10.1 - 10.0 com tolerancia 0.1. }
  Result := Abs(A - B) <= ATol + 1E-9 * Max(1.0, Max(Abs(A), Abs(B)));
end;

function FirstDiff(A, B: PByte; N: NativeInt): NativeInt;
begin
  Result := 0;
  while Result + 32 <= N do
  begin
    if ((PUInt64(A + Result)^ xor PUInt64(B + Result)^) or
        (PUInt64(A + Result + 8)^ xor PUInt64(B + Result + 8)^) or
        (PUInt64(A + Result + 16)^ xor PUInt64(B + Result + 16)^) or
        (PUInt64(A + Result + 24)^ xor PUInt64(B + Result + 24)^)) <> 0 then
      Break;
    Inc(Result, 32);
  end;
  while (Result < N) and (A[Result] = B[Result]) do
    Inc(Result);
end;

function FindByte(P: PByte; N: NativeInt; B: Byte): NativeInt;
const
  cLo = UInt64($0101010101010101);
  cHi = UInt64($8080808080808080);
var
  Pat, W: UInt64;
begin
  Result := 0;
  Pat := cLo * B;
  while Result + 8 <= N do
  begin
    W := PUInt64(P + Result)^ xor Pat;
    if ((W - cLo) and (not W) and cHi) <> 0 then
      Break;
    Inc(Result, 8);
  end;
  while (Result < N) and (P[Result] <> B) do
    Inc(Result);
  if Result >= N then
    Result := -1;
end;

function CountByte(P: PByte; N: NativeInt; B: Byte): Int64;
const
  c7F = UInt64($7F7F7F7F7F7F7F7F);
  c01 = UInt64($0101010101010101);
var
  I: NativeInt;
  Pat, W, Sum: UInt64;
  K: Integer;
begin
  Result := 0;
  I := 0;
  Pat := c01 * B;
  while I + 8 <= N do
  begin
    Sum := 0;
    K := 0;
    while (I + 8 <= N) and (K < 255) do
    begin
      W := PUInt64(P + I)^ xor Pat;
      W := not (((W and c7F) + c7F) or W or c7F);
      Inc(Sum, W shr 7);
      Inc(I, 8);
      Inc(K);
    end;
    { soma dos 8 contadores de 8 bits }
    Sum := (Sum and UInt64($00FF00FF00FF00FF)) + ((Sum shr 8) and UInt64($00FF00FF00FF00FF));
    Inc(Result, Int64((Sum * UInt64($0001000100010001)) shr 48));
  end;
  while I < N do
  begin
    if P[I] = B then Inc(Result);
    Inc(I);
  end;
end;

type
  { Dois bytes do texto procurado, em maiuscula e minuscula: P[0] e P[Gap]. }
  THdPair = packed record
    Lo1, Up1, Lo2, Up2: array[0..15] of Byte;
    Gap: Int64;
  end;
  PHdPair = ^THdPair;

{ Primeiro I em [0, N), em grupos de 16, com os dois bytes no lugar; sem nenhum, onde parou
  (os ultimos N mod 16 ficam para quem chamou). Le ate' P[N - 1 + Gap]. }
{$IFDEF WIN64}
function ScanPair(P: PByte; N: NativeInt; APair: PHdPair): NativeInt;
asm
  .NOFRAME
  movdqu   xmm2, [r8]
  movdqu   xmm3, [r8 + 16]
  movdqu   xmm4, [r8 + 32]
  movdqu   xmm5, [r8 + 48]
  mov      r9, [r8 + 64]
  add      r9, rcx
  xor      rax, rax
  sub      rdx, 16
@loop:
  cmp      rax, rdx
  jg       @done
  movdqu   xmm0, [rcx + rax]
  movdqa   xmm1, xmm0
  pcmpeqb  xmm0, xmm2
  pcmpeqb  xmm1, xmm3
  por      xmm0, xmm1
  pmovmskb r10d, xmm0
  movdqu   xmm0, [r9 + rax]
  movdqa   xmm1, xmm0
  pcmpeqb  xmm0, xmm4
  pcmpeqb  xmm1, xmm5
  por      xmm0, xmm1
  pmovmskb r11d, xmm0
  and      r10d, r11d
  jnz      @hit
  add      rax, 16
  jmp      @loop
@hit:
  bsf      r10d, r10d
  add      rax, r10
@done:
end;
{$ELSE}
function ScanPair(P: PByte; N: NativeInt; APair: PHdPair): NativeInt;
begin
  Result := 0;
  while (Result + 16 <= N) and not (((P[Result] = APair.Lo1[0]) or (P[Result] = APair.Up1[0])) and
    ((P[Result + APair.Gap] = APair.Lo2[0]) or (P[Result + APair.Gap] = APair.Up2[0]))) do
    Inc(Result);
end;
{$ENDIF}

{ Fim (exclusivo) da quebra da linha que comeca em P, ou -1. P alinhado a' unidade. }
function LineEnd(P: PByte; N: NativeInt; const F: THdFileInfo): NativeInt;
var
  K, At: NativeInt;
  Lead: Integer;
begin
  if F.UnitLen = 1 then
  begin
    Result := FindByte(P, N, F.Term);
    if Result >= 0 then Inc(Result);
    Exit;
  end;
  if F.Kind in [elskUtf16BE, elskUtf32BE] then Lead := F.UnitLen - 1 else Lead := 0;
  At := 0;
  while At < N do
  begin
    K := FindByte(P + At, N - At, F.Term);
    if K < 0 then Exit(-1);
    Inc(At, K);
    if (At mod F.UnitLen = Lead) and (At - Lead + F.UnitLen <= N) then
    begin
      K := At - Lead;
      case F.Kind of
        elskUtf16LE: if P[K + 1] = 0 then Exit(K + 2);
        elskUtf16BE: if P[K] = 0 then Exit(K + 2);
        elskUtf32LE: if PCardinal(P + K)^ = F.Term then Exit(K + 4);
        elskUtf32BE: if (PWord(P + K)^ = 0) and (P[K + 2] = 0) then Exit(K + 4);
      end;
    end;
    Inc(At);
  end;
  Result := -1;
end;

{ Quebras em P[0..N) e fim da ultima delas (0 se nenhuma). }
function CountTerms(P: PByte; N: NativeInt; const F: THdFileInfo; out ALast: NativeInt): Int64;
var
  At, E: NativeInt;
begin
  ALast := 0;
  if F.UnitLen = 1 then
  begin
    Result := CountByte(P, N, F.Term);
    if Result > 0 then
    begin
      ALast := N;
      while P[ALast - 1] <> F.Term do Dec(ALast);
    end;
    Exit;
  end;
  Result := 0;
  At := 0;
  while At < N do
  begin
    E := LineEnd(P + At, N - At, F);
    if E < 0 then Break;
    Inc(At, E);
    Inc(Result);
    ALast := At;
  end;
end;

{ Tamanho do conteudo sem a quebra; AEol: 0 nenhuma, 1 simples, 2 CR LF. }
function StripEol(P: PByte; N: NativeInt; const F: THdFileInfo; out AEol: Integer): NativeInt;

  function UnitAt(I: NativeInt): Cardinal;
  begin
    case F.Kind of
      elskUtf16LE: Result := PWord(P + I)^;
      elskUtf16BE: Result := (Cardinal(P[I]) shl 8) or P[I + 1];
      elskUtf32LE: Result := PCardinal(P + I)^;
      elskUtf32BE: Result := (Cardinal(P[I]) shl 24) or (Cardinal(P[I + 1]) shl 16) or
        (Cardinal(P[I + 2]) shl 8) or P[I + 3];
    else
      Result := P[I];
    end;
  end;

begin
  AEol := 0;
  Result := N;
  if (Result >= F.UnitLen) and (UnitAt(Result - F.UnitLen) = F.Term) then
  begin
    Dec(Result, F.UnitLen);
    AEol := 1;
    if (F.Term = 10) and (Result >= F.UnitLen) and (UnitAt(Result - F.UnitLen) = 13) then
    begin
      Dec(Result, F.UnitLen);
      AEol := 2;
    end;
  end;
end;

function HashBytes(P: PByte; N: NativeInt; ASeed: UInt64): UInt64;
const
  K1 = UInt64($9E3779B97F4A7C15);
  K2 = UInt64($C2B2AE3D27D4EB4F);
var
  W: UInt64;
  I: Integer;
begin
  Result := (ASeed + UInt64(N) + 1) * K1;
  while N >= 8 do
  begin
    Result := (Result xor PUInt64(P)^) * K1;
    Result := Result xor (Result shr 32);
    Inc(P, 8);
    Dec(N, 8);
  end;
  if N > 0 then
  begin
    W := 0;
    for I := 0 to Integer(N) - 1 do
      W := W or (UInt64(P[I]) shl (I * 8));
    Result := (Result xor W) * K1;
    Result := Result xor (Result shr 32);
  end;
  Result := Result * K2;
  Result := Result xor (Result shr 29);
end;

function HasHighBytes(P: PByte; N: NativeInt): Boolean;
var
  I: NativeInt;
begin
  I := 0;
  while I + 8 <= N do
  begin
    if (PUInt64(P + I)^ and UInt64($8080808080808080)) <> 0 then Exit(True);
    Inc(I, 8);
  end;
  while I < N do
  begin
    if P[I] >= 128 then Exit(True);
    Inc(I);
  end;
  Result := False;
end;

function OpenShared(const APath: string): THandle;
begin
  Result := CreateFile(PChar(APath), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_SEQUENTIAL_SCAN, 0);
  if Result = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
end;

function SameFileInfo(const A, B: TByHandleFileInformation): Boolean;
begin
  Result := (A.nFileSizeHigh = B.nFileSizeHigh) and (A.nFileSizeLow = B.nFileSizeLow) and
    (A.ftLastWriteTime.dwLowDateTime = B.ftLastWriteTime.dwLowDateTime) and
    (A.ftLastWriteTime.dwHighDateTime = B.ftLastWriteTime.dwHighDateTime) and
    (A.nFileIndexHigh = B.nFileIndexHigh) and (A.nFileIndexLow = B.nFileIndexLow) and
    (A.dwVolumeSerialNumber = B.dwVolumeSerialNumber);
end;

function FileInfoOf(const APath: string): TByHandleFileInformation;
var
  H: THandle;
begin
  H := OpenShared(APath);
  try
    if not GetFileInformationByHandle(H, Result) then RaiseLastOSError;
  finally
    CloseHandle(H);
  end;
end;

procedure WriteAll(H: THandle; P: PByte; N: NativeInt);
var
  Done, Part: DWORD;
begin
  while N > 0 do
  begin
    Part := DWORD(Min(N, NativeInt(cBuf)));
    if not WriteFile(H, P^, Part, Done, nil) or (Done = 0) then RaiseLastOSError;
    Inc(P, Done);
    Dec(N, Done);
  end;
end;

function HdCountTerms(P: PByte; N: NativeInt; const F: THdFileInfo; out ALast: NativeInt): Int64;
begin
  Result := CountTerms(P, N, F, ALast);
end;

function HdLineEnd(P: PByte; N: NativeInt; const F: THdFileInfo): NativeInt;
begin
  Result := LineEnd(P, N, F);
end;

function HdStripEol(P: PByte; N: NativeInt; const F: THdFileInfo; out AEol: Integer): NativeInt;
begin
  Result := StripEol(P, N, F, AEol);
end;

function HdHashBytes(P: PByte; N: NativeInt; ASeed: UInt64): UInt64;
begin
  Result := HashBytes(P, N, ASeed);
end;

procedure HdWriteAll(H: THandle; P: PByte; N: NativeInt);
begin
  WriteAll(H, P, N);
end;

function HdHasHighBytes(P: PByte; N: NativeInt): Boolean;
begin
  Result := HasHighBytes(P, N);
end;

function HdSameFile(const APath: string; const AId: TByHandleFileInformation): Boolean;
begin
  Result := SameFileInfo(FileInfoOf(APath), AId);
end;

{ --- THdReader ------------------------------------------------------------ }

constructor THdReader.Create(const APath: string; const ASize: Int64);
begin
  inherited Create;
  FH := INVALID_HANDLE_VALUE;
  FH := OpenShared(APath);
  FSize := ASize;
  Chunk := cBuf;
end;

destructor THdReader.Destroy;
begin
  if FH <> INVALID_HANDLE_VALUE then CloseHandle(FH);
  inherited;
end;

function THdReader.Need(const AOfs: Int64; AWant: NativeInt; out AAvail: NativeInt): PByte;
var
  Keep, Skip, Cap, Room: NativeInt;
  Got: DWORD;
  Ov: TOverlapped;
  Pos: Int64;
begin
  AWant := Min(Int64(AWant), FSize - AOfs);
  if AWant <= 0 then
  begin
    AAvail := 0;
    Exit(nil);
  end;
  if (AOfs < FBase) or (AOfs + AWant > FBase + FLen) then
  begin
    if (AOfs >= FBase) and (AOfs < FBase + FLen) then
    begin
      Skip := AOfs - FBase;
      Keep := FLen - Skip;
    end
    else
    begin
      Skip := 0;
      Keep := 0;
    end;
    { Nunca maior que o arquivo: zerar 12 MB para ler poucos bytes custava mais que comparar. }
    Cap := Max(Int64(AWant), Min(Int64(Chunk), FSize));
    if Length(FBuf) < Cap then
    begin
      Cap := Cap + Cap div 2;
      if Keep > 0 then
      begin
        if Skip > 0 then Move(FBuf[Skip], FBuf[0], Keep);
        Skip := 0;
      end;
      SetLength(FBuf, Cap);
    end;
    if (Keep > 0) and (Skip > 0) then Move(FBuf[Skip], FBuf[0], Keep);
    FBase := AOfs;
    FLen := Keep;
    while (FLen < AWant) do
    begin
      Pos := FBase + FLen;
      Room := Min(Int64(Min(NativeInt(Length(FBuf)) - FLen, Chunk)), FSize - Pos);
      FillChar(Ov, SizeOf(Ov), 0);
      Ov.Offset := DWORD(Pos);
      Ov.OffsetHigh := DWORD(Pos shr 32);
      if not ReadFile(FH, FBuf[FLen], DWORD(Room), Got, @Ov) then
      begin
        if GetLastError = ERROR_HANDLE_EOF then
          raise EHdChanged.Create('file changed');
        RaiseLastOSError;
      end;
      if Got = 0 then raise EHdChanged.Create('file changed');
      Inc(FLen, Got);
      Inc(BytesRead, Got);
    end;
  end;
  Result := @FBuf[AOfs - FBase];
  AAvail := FBase + FLen - AOfs;
end;

{ --- alinhamento de uma janela -------------------------------------------- }

type
  { O alinhamento do GNU diff, o mesmo do WinMerge: entre varios alinhamentos possiveis sai o
    mesmo que ele mostra. Passos: descarta as linhas que so' confundem (sem par do outro lado
    ou repetidas demais), procura o menor numero de diferencas a partir das duas pontas e, por
    fim, desloca cada diferenca entre linhas repetidas para o lugar que ele escolhe. }
  THdAligner = class
  private
    FId: array[THdSide] of TArray<Integer>;      { linhas iguais tem o mesmo numero }
    FN: array[THdSide] of Integer;
    FIds: Integer;
    { [I + 1]: a linha I e' diferenca. As pontas (0 e N + 1) ficam sempre False. }
    FChg: array[THdSide] of TArray<Boolean>;
    FReal: array[THdSide] of TArray<Integer>;    { linhas nao descartadas }
    FVec: array[THdSide] of TArray<Integer>;
    FFwd, FBwd: TArray<Integer>;
    FDiagOfs, FCostMax: Integer;
    FWork: Int64;
    procedure Classify(const L, R: THdWindow);
    procedure Discard(const AFrom, ATo: array of Integer);
    function Middle(X0, X1, Y0, Y1: Integer; AMinimal: Boolean; out XMid, YMid: Integer;
      out ALoMin, AHiMin: Boolean): Boolean;
    procedure Solve(X0, X1, Y0, Y1: Integer; AMinimal: Boolean; ADepth: Integer);
    function Anchors(A0, A1, B0, B1: Integer): TArray<TPoint>;
    procedure Shift(S: THdSide; AFrom, ATo, AOther: Integer);
    procedure CheckEnd;
  public
    Match: TArray<Integer>;   { linha da esquerda -> linha da direita ou -1 }
    Matched: Integer;
    { Depende das linhas depois da janela: refazer a partir daqui (linhas da janela). }
    Open: Boolean;
    OpenAt: array[THdSide] of Integer;
    { Ate' onde o resultado pode ser usado quando os arquivos continuam depois da janela. }
    CutAt: array[THdSide] of Integer;
    { Para no meio; o resultado nao serve. }
    Stop: PBoolean;
    { AFinal: as duas janelas chegam ao fim dos arquivos. }
    procedure Run(const L, R: THdWindow; AFinal: Boolean);
  end;

procedure THdAligner.Run(const L, R: THdWindow; AFinal: Boolean);
const
  cMaxWork = 512 * 1024 * 1024;
var
  I, J, Pre, Suf, N: Integer;
  S: THdSide;
begin
  FN[hdLeft] := L.N;
  FN[hdRight] := R.N;
  Open := False;
  Classify(L, R);
  for S := hdLeft to hdRight do
  begin
    FChg[S] := nil;
    SetLength(FChg[S], FN[S] + 2);
  end;
  N := Min(L.N, R.N);
  Pre := 0;
  while (Pre < N) and (FId[hdLeft][Pre] = FId[hdRight][Pre]) do Inc(Pre);
  { O fim comum so' existe quando a janela vai ate' o fim dos arquivos. }
  Suf := 0;
  if AFinal then
    while (Suf < N - Pre) and (FId[hdLeft][L.N - 1 - Suf] = FId[hdRight][R.N - 1 - Suf]) do Inc(Suf);
  Discard([Pre, Pre], [L.N - Suf, R.N - Suf]);
  I := Length(FVec[hdLeft]);
  J := Length(FVec[hdRight]);
  FDiagOfs := J + 1;
  if Length(FFwd) < I + J + 3 then
  begin
    FFwd := nil;
    FBwd := nil;
    SetLength(FFwd, I + J + 3);
    SetLength(FBwd, I + J + 3);
  end;
  FCostMax := 1;
  N := I + J + 3;
  while N > 0 do
  begin
    FCostMax := FCostMax * 2;
    N := N shr 2;
  end;
  FCostMax := Max(4096, FCostMax);
  FWork := cMaxWork;
  Solve(0, I, 0, J, False, 0);
  FWork := cMaxWork;
  Shift(hdLeft, Pre, L.N - Suf, Pre);
  Shift(hdRight, Pre, R.N - Suf, Pre);
  { O que nao e' diferenca corresponde, na ordem. }
  SetLength(Match, L.N);
  Matched := 0;
  J := 0;
  for I := 0 to L.N - 1 do
    if FChg[hdLeft][I + 1] then
      Match[I] := -1
    else
    begin
      while (J < R.N) and FChg[hdRight][J + 1] do Inc(J);
      if J >= R.N then
        Match[I] := -1
      else
      begin
        Match[I] := J;
        Inc(J);
        Inc(Matched);
      end;
    end;
  if not AFinal then CheckEnd;
end;

procedure THdAligner.Classify(const L, R: THdWindow);
var
  Mask, I, P: Integer;
  Slot: TArray<Integer>;       { numero da linha; 0 = livre }
  Keys: TArray<UInt64>;
  S: THdSide;
  H: UInt64;
begin
  Mask := 1024;
  while Mask < (L.N + R.N) * 2 do Mask := Mask * 2;
  SetLength(Slot, Mask);
  Dec(Mask);
  SetLength(Keys, L.N + R.N + 1);
  FIds := 0;
  for S := hdLeft to hdRight do
  begin
    if Length(FId[S]) < FN[S] then SetLength(FId[S], FN[S]);
    for I := 0 to FN[S] - 1 do
    begin
      if S = hdLeft then H := L.Hash[I] else H := R.Hash[I];
      P := Integer((H shr 20) and UInt64(Mask));
      while (Slot[P] <> 0) and (Keys[Slot[P]] <> H) do P := (P + 1) and Mask;
      if Slot[P] = 0 then
      begin
        Inc(FIds);
        Slot[P] := FIds;
        Keys[FIds] := H;
      end;
      FId[S][I] := Slot[P];
    end;
  end;
end;

{ Linha sem par do outro lado ja' e' diferenca. Linha com pares demais so' e' descartada no meio
  de um trecho de linhas sem par. }
procedure THdAligner.Discard(const AFrom, ATo: array of Integer);
var
  Cnt: array[THdSide] of TArray<Integer>;
  D: TArray<Byte>;             { 1 = sem par, 2 = com pares demais }
  S: THdSide;
  I, J, N, F, Many, T, Prov, Len, Minimum, Consec, K: Integer;

  { Da ponta AAt para dentro (passo ADir), ate' tres linhas sem par seguidas. }
  procedure TrimRun(AAt, ADir: Integer);
  var
    X, Q: Integer;
  begin
    Q := 0;
    for X := 0 to Len - 1 do
    begin
      if (X >= 8) and (D[AAt + X * ADir] = 1) then Break;
      if D[AAt + X * ADir] = 1 then
        Inc(Q)
      else
      begin
        Q := 0;
        D[AAt + X * ADir] := 0;
      end;
      if Q = 3 then Break;
    end;
  end;

begin
  for S := hdLeft to hdRight do
  begin
    SetLength(Cnt[S], FIds + 1);
    for I := AFrom[Ord(S)] to ATo[Ord(S)] - 1 do Inc(Cnt[S][FId[S][I]]);
  end;
  for S := hdLeft to hdRight do
  begin
    F := AFrom[Ord(S)];
    N := ATo[Ord(S)] - F;
    D := nil;
    SetLength(D, N);
    Many := 5;
    T := (N div 64) shr 2;
    while T > 0 do
    begin
      Many := Many * 2;
      T := T shr 2;
    end;
    for I := 0 to N - 1 do
    begin
      T := Cnt[HdOther(S)][FId[S][F + I]];
      if T = 0 then D[I] := 1
      else if T > Many then D[I] := 2;
    end;
    I := 0;
    while I < N do
    begin
      if D[I] = 2 then
        D[I] := 0
      else if D[I] = 1 then
      begin
        J := I;
        Prov := 0;
        while (J < N) and (D[J] <> 0) do
        begin
          if D[J] = 2 then Inc(Prov);
          Inc(J);
        end;
        while (J > I) and (D[J - 1] = 2) do
        begin
          Dec(J);
          D[J] := 0;
          Dec(Prov);
        end;
        Len := J - I;
        if Prov * 4 > Len then
        begin
          for K := I to J - 1 do
            if D[K] = 2 then D[K] := 0;
        end
        else if Prov > 0 then
        begin
          Minimum := 1;
          T := (Len div 4) shr 2;
          while T > 0 do
          begin
            Minimum := Minimum * 2;
            T := T shr 2;
          end;
          Inc(Minimum);
          { Repetidas demais em sequencia dentro do trecho voltam a valer. }
          Consec := 0;
          for K := I to J do
            if (K < J) and (D[K] = 2) then
              Inc(Consec)
            else
            begin
              if Consec >= Minimum then
                for T := K - Consec to K - 1 do D[T] := 0;
              Consec := 0;
            end;
          TrimRun(I, 1);
          TrimRun(J - 1, -1);
        end;
        I := J - 1;
      end;
      Inc(I);
    end;
    SetLength(FReal[S], N);
    SetLength(FVec[S], N);
    J := 0;
    for I := 0 to N - 1 do
      if D[I] = 0 then
      begin
        FReal[S][J] := F + I;
        FVec[S][J] := FId[S][F + I];
        Inc(J);
      end
      else
        FChg[S][F + I + 1] := True;
    SetLength(FReal[S], J);
    SetLength(FVec[S], J);
  end;
end;

{ Ponto por onde passa um caminho com o menor numero de diferencas, procurado das duas pontas
  para o meio. Caro demais: o melhor ponto ate' ali. False: acabou o limite de trabalho. }
function THdAligner.Middle(X0, X1, Y0, Y1: Integer; AMinimal: Boolean; out XMid, YMid: Integer;
  out ALoMin, AHiMin: Boolean): Boolean;
const
  cSnake = 20;
  cTries = 200;
var
  F, B, VX, VY: PInteger;
  DMin, DMax, FMid, BMid, FMin, FMax, BMin, BMax, C, D, X, Y, FBest, FX, BBest, BX: Integer;
  IsOdd, Big: Boolean;

  { Depois de muitas tentativas, serve um caminho que ja' andou muito para o tanto de diferencas
    que tem e que termina num bom trecho de linhas iguais. }
  function Good: Boolean;
  var
    D, DD, X, Y, K: Integer;
    V, Best: Int64;
  begin
    Best := 0;
    D := FMax;
    while D >= FMin do
    begin
      DD := D - FMid;
      X := F[D];
      Y := X - D;
      V := (Int64(X) - X0) * 2 - DD;
      if (V > 12 * (Int64(C) + Abs(DD))) and (V > Best) and (X0 + cSnake <= X) and (X < X1) and
         (Y0 + cSnake <= Y) and (Y < Y1) then
      begin
        K := 1;
        while (K <= cSnake) and (VX[X - K] = VY[Y - K]) do Inc(K);
        if K > cSnake then
        begin
          Best := V;
          XMid := X;
          YMid := Y;
        end;
      end;
      Dec(D, 2);
    end;
    if Best > 0 then
    begin
      AHiMin := False;
      Exit(True);
    end;
    D := BMax;
    while D >= BMin do
    begin
      DD := D - BMid;
      X := B[D];
      Y := X - D;
      V := (Int64(X1) - X) * 2 + DD;
      if (V > 12 * (Int64(C) + Abs(DD))) and (V > Best) and (X0 < X) and (X <= X1 - cSnake) and
         (Y0 < Y) and (Y <= Y1 - cSnake) then
      begin
        K := 0;
        while (K < cSnake) and (VX[X + K] = VY[Y + K]) do Inc(K);
        if K = cSnake then
        begin
          Best := V;
          XMid := X;
          YMid := Y;
        end;
      end;
      Dec(D, 2);
    end;
    Result := Best > 0;
    if Result then ALoMin := False;
  end;

begin
  Result := True;
  ALoMin := True;
  AHiMin := True;
  F := @FFwd[FDiagOfs];
  B := @FBwd[FDiagOfs];
  VX := PInteger(FVec[hdLeft]);
  VY := PInteger(FVec[hdRight]);
  DMin := X0 - Y1;
  DMax := X1 - Y0;
  FMid := X0 - Y0;
  BMid := X1 - Y1;
  FMin := FMid;
  FMax := FMid;
  BMin := BMid;
  BMax := BMid;
  IsOdd := Odd(FMid - BMid);
  F[FMid] := X0;
  B[BMid] := X1;
  C := 0;
  repeat
    Inc(C);
    Big := False;
    if FMin > DMin then
    begin
      Dec(FMin);
      F[FMin - 1] := -1;
    end
    else Inc(FMin);
    if FMax < DMax then
    begin
      Inc(FMax);
      F[FMax + 1] := -1;
    end
    else Dec(FMax);
    D := FMax;
    while D >= FMin do
    begin
      if F[D - 1] >= F[D + 1] then X := F[D - 1] + 1 else X := F[D + 1];
      Y := X - D;
      FX := X;
      while (X < X1) and (Y < Y1) and (VX[X] = VY[Y]) do
      begin
        Inc(X);
        Inc(Y);
      end;
      if X - FX > cSnake then Big := True;
      F[D] := X;
      if IsOdd and (BMin <= D) and (D <= BMax) and (B[D] <= X) then
      begin
        XMid := X;
        YMid := Y;
        Exit;
      end;
      Dec(D, 2);
    end;
    if BMin > DMin then
    begin
      Dec(BMin);
      B[BMin - 1] := MaxInt;
    end
    else Inc(BMin);
    if BMax < DMax then
    begin
      Inc(BMax);
      B[BMax + 1] := MaxInt;
    end
    else Dec(BMax);
    D := BMax;
    while D >= BMin do
    begin
      if B[D - 1] < B[D + 1] then X := B[D - 1] else X := B[D + 1] - 1;
      Y := X - D;
      BX := X;
      while (X > X0) and (Y > Y0) and (VX[X - 1] = VY[Y - 1]) do
      begin
        Dec(X);
        Dec(Y);
      end;
      if BX - X > cSnake then Big := True;
      B[D] := X;
      if not IsOdd and (FMin <= D) and (D <= FMax) and (X <= F[D]) then
      begin
        XMid := X;
        YMid := Y;
        Exit;
      end;
      Dec(D, 2);
    end;
    Dec(FWork, 2 * C);
    if (Stop <> nil) and Stop^ then FWork := -1;
    if FWork < 0 then Exit(False);
    if Big and not AMinimal and (C > cTries) and Good then Exit;
  until not AMinimal and (C >= FCostMax);
  FBest := -1;
  FX := X0;
  D := FMax;
  while D >= FMin do
  begin
    X := Min(F[D], X1);
    Y := X - D;
    if Y > Y1 then
    begin
      X := Y1 + D;
      Y := Y1;
    end;
    if FBest < X + Y then
    begin
      FBest := X + Y;
      FX := X;
    end;
    Dec(D, 2);
  end;
  BBest := MaxInt;
  BX := X1;
  D := BMax;
  while D >= BMin do
  begin
    X := Max(X0, B[D]);
    Y := X - D;
    if Y < Y0 then
    begin
      X := Y0 + D;
      Y := Y0;
    end;
    if X + Y < BBest then
    begin
      BBest := X + Y;
      BX := X;
    end;
    Dec(D, 2);
  end;
  if Int64(X1) + Y1 - BBest < Int64(FBest) - (X0 + Y0) then
  begin
    XMid := FX;
    YMid := FBest - FX;
    AHiMin := False;
  end
  else
  begin
    XMid := BX;
    YMid := BBest - BX;
    ALoMin := False;
  end;
end;

procedure THdAligner.Solve(X0, X1, Y0, Y1: Integer; AMinimal: Boolean; ADepth: Integer);
var
  XMid, YMid, I: Integer;
  LoMin, HiMin: Boolean;
  P: TArray<TPoint>;
begin
  while True do
  begin
    while (X0 < X1) and (Y0 < Y1) and (FVec[hdLeft][X0] = FVec[hdRight][Y0]) do
    begin
      Inc(X0);
      Inc(Y0);
    end;
    while (X0 < X1) and (Y0 < Y1) and (FVec[hdLeft][X1 - 1] = FVec[hdRight][Y1 - 1]) do
    begin
      Dec(X1);
      Dec(Y1);
    end;
    if (X0 = X1) or (Y0 = Y1) then Break;
    if (FWork >= 0) and (ADepth < 4000) and
       Middle(X0, X1, Y0, Y1, AMinimal, XMid, YMid, LoMin, HiMin) then
    begin
      Solve(X0, XMid, Y0, YMid, LoMin, ADepth + 1);
      X0 := XMid;
      Y0 := YMid;
      AMinimal := HiMin;
      Continue;
    end;
    { Diferencas demais para procurar uma a uma: linhas unicas dos dois lados servem de guia. }
    if ADepth < 4000 then P := Anchors(X0, X1, Y0, Y1) else P := nil;
    if P = nil then Break;
    for I := 0 to High(P) do
    begin
      Solve(X0, P[I].X, Y0, P[I].Y, AMinimal, ADepth + 1);
      X0 := P[I].X + 1;
      Y0 := P[I].Y + 1;
    end;
  end;
  for I := X0 to X1 - 1 do FChg[hdLeft][FReal[hdLeft][I] + 1] := True;
  for I := Y0 to Y1 - 1 do FChg[hdRight][FReal[hdRight][I] + 1] := True;
end;

{ Linhas que aparecem uma unica vez de cada lado, na maior sequencia crescente. }
function THdAligner.Anchors(A0, A1, B0, B1: Integer): TArray<TPoint>;
var
  I, J, Lo, Hi, Mid, Len: Integer;
  PosA, PosB: TDictionary<Integer, Integer>;   { linha, ou -1 = repetida }
  Pairs: TArray<TPoint>;
  Tail, Prev: TArray<Integer>;
begin
  Result := nil;
  J := 0;
  PosA := TDictionary<Integer, Integer>.Create(A1 - A0);
  PosB := TDictionary<Integer, Integer>.Create(B1 - B0);
  try
    for I := A0 to A1 - 1 do
      if not PosA.TryAdd(FVec[hdLeft][I], I) then PosA[FVec[hdLeft][I]] := -1;
    for I := B0 to B1 - 1 do
      if not PosB.TryAdd(FVec[hdRight][I], I) then PosB[FVec[hdRight][I]] := -1;
    SetLength(Pairs, A1 - A0);
    for I := A0 to A1 - 1 do
      if (PosA[FVec[hdLeft][I]] = I) and PosB.TryGetValue(FVec[hdLeft][I], Mid) and (Mid >= 0) then
      begin
        Pairs[J] := Point(I, Mid);
        Inc(J);
      end;
  finally
    PosA.Free;
    PosB.Free;
  end;
  if J = 0 then Exit;
  SetLength(Tail, J);
  SetLength(Prev, J);
  Len := 0;
  for I := 0 to J - 1 do
  begin
    Lo := 0;
    Hi := Len;
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if Pairs[Tail[Mid]].Y < Pairs[I].Y then Lo := Mid + 1 else Hi := Mid;
    end;
    if Lo > 0 then Prev[I] := Tail[Lo - 1] else Prev[I] := -1;
    Tail[Lo] := I;
    if Lo = Len then Inc(Len);
  end;
  SetLength(Result, Len);
  I := Tail[Len - 1];
  while I >= 0 do
  begin
    Dec(Len);
    Result[Len] := Pairs[I];
    I := Prev[I];
  end;
end;

{ Uma diferenca entre linhas repetidas pode ficar em mais de um lugar. Sobe enquanto puder,
  juntando-se 'as anteriores; desce enquanto puder; e volta ate' encostar numa diferenca do
  outro lado, se houver (linha alterada em vez de removida aqui e inserida ali). }
procedure THdAligner.Shift(S: THdSide; AFrom, ATo, AOther: Integer);
var
  C, O: PBoolean;              { [-1] e [N] existem e sao False }
  Id: PInteger;
  I, J, Start, Run, Corr: Integer;
begin
  C := @FChg[S][1];
  O := @FChg[HdOther(S)][1];
  Id := PInteger(FId[S]);
  I := AFrom;
  J := AOther;
  while True do
  begin
    { J acompanha I: o ponto correspondente do outro lado. }
    while (I < ATo) and not C[I] do
    begin
      while O[J] do Inc(J);
      Inc(J);
      Inc(I);
    end;
    if (I >= ATo) or (FWork < 0) then Exit;
    Start := I;
    while C[I] do Inc(I);
    while O[J] do Inc(J);
    repeat
      Run := I - Start;
      while (Start > AFrom) and (Id[Start - 1] = Id[I - 1]) do
      begin
        Dec(Start);
        C[Start] := True;
        Dec(I);
        C[I] := False;
        while C[Start - 1] do Dec(Start);
        Dec(J);
        while O[J] do Dec(J);
        Dec(FWork);
      end;
      if O[J - 1] then Corr := I else Corr := ATo;
      while (I < ATo) and (Id[Start] = Id[I]) do
      begin
        C[Start] := False;
        Inc(Start);
        C[I] := True;
        Inc(I);
        while C[I] do Inc(I);
        Inc(J);
        while O[J] do
        begin
          Inc(J);
          Corr := I;
        end;
        Dec(FWork);
      end;
    until Run = I - Start;
    while Corr < I do
    begin
      Dec(Start);
      C[Start] := True;
      Dec(I);
      C[I] := False;
      Dec(J);
      while O[J] do Dec(J);
    end;
  end;
end;

{ Os arquivos continuam depois da janela: o fim dela ainda pode mudar. }
procedure THdAligner.CheckEnd;
const
  cPeriod = 4;
var
  I, J, D, C, X, Y, LastX, LastY, TailX: Integer;
  L, R: PInteger;
begin
  CutAt[hdLeft] := 0;
  CutAt[hdRight] := 0;
  if Matched = 0 then Exit;
  L := PInteger(FId[hdLeft]);
  R := PInteger(FId[hdRight]);
  { X, Y: fim da ultima diferenca seguida de linhas iguais; LastX, LastY: comeco dela. }
  X := 0;
  Y := 0;
  LastX := -1;
  LastY := -1;
  I := 0;
  J := 0;
  TailX := FN[hdLeft];
  D := -1;                     { uma diferenca no ultimo quarto da janela: refazer a partir dela }
  while (I < FN[hdLeft]) or (J < FN[hdRight]) do
  begin
    if (I < FN[hdLeft]) and (Match[I] = J) then
    begin
      Inc(I);
      Inc(J);
      Continue;
    end;
    C := I;
    while (C < FN[hdLeft]) and (Match[C] < 0) do Inc(C);
    if (D < 0) and (I + J > 0) and (I >= FN[hdLeft] - FN[hdLeft] div 4) and
       (J >= FN[hdRight] - FN[hdRight] div 4) then
    begin
      D := I;
      CutAt[hdLeft] := I;
      CutAt[hdRight] := J;
    end;
    if C >= FN[hdLeft] then
    begin
      { Depois daqui nao ha' mais linhas iguais. }
      TailX := I;
      if D < 0 then
      begin
        CutAt[hdLeft] := I;
        CutAt[hdRight] := J;
        D := I;
      end;
      Break;
    end;
    LastX := I;
    LastY := J;
    I := C;
    J := Match[C];
    X := I;
    Y := J;
  end;
  if D < 0 then
  begin
    CutAt[hdLeft] := FN[hdLeft];
    CutAt[hdRight] := FN[hdRight];
  end;
  { Da ultima diferenca ate' o fim da janela so' ha' linhas repetidas: o que vem depois e' que diz
    se a linha foi alterada, inserida ou removida. }
  if LastX < 0 then Exit;
  C := TailX - X;
  for D := 1 to cPeriod do
  begin
    { Poucas linhas ate' o fim da janela (C <= D) nao decidem nada. }
    I := 0;
    while (I < C - D) and (L[X + I] = R[Y + I + D]) do Inc(I);
    if I < C - D then Continue;
    Open := True;
    OpenAt[hdLeft] := LastX;
    OpenAt[hdRight] := LastY;
    Exit;
  end;
end;

{ --- THugeDiff: ciclo de vida --------------------------------------------- }

type
  THdThread = class(TThread)
  private
    FOwner: THugeDiff;
  protected
    procedure Execute; override;
  end;

procedure THdThread.Execute;
begin
  try
    FOwner.Run;
    FOwner.MarkMoved;
    FOwner.SetState(hsDone);
  except
    on EHdCancelled do FOwner.SetState(hsStopped);
    on E: EHdLineTooLong do FOwner.SetState(hsFailed, '*longline*');
    on E: EHdChanged do FOwner.SetState(hsFailed, '*changed*');
    on E: Exception do FOwner.SetState(hsFailed, E.Message);
  end;
end;

constructor THugeDiff.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FTexts := TList<RawByteString>.Create;
  FUndo := TObjectList<THdUndo>.Create;
  FRedo := TObjectList<THdUndo>.Create;
  UndoBytes := cUndoBytes;
  FSaveUndo := TObjectList<TObject>.Create;
  FSaveRedo := TObjectList<TObject>.Create;
  MaxBlocks := 4000000;
  FPendVer := -1;
  FKindVer := -1;
  MaxWindowLines := 1000000;
  MaxWindowBytes := 128 * 1024 * 1024;
end;

destructor THugeDiff.Destroy;
begin
  Stop;
  WaitDone;
  CloseViews;
  FBase.Free;
  FRuleSet[hdLeft].Free;
  FRuleSet[hdRight].Free;
  FSaveUndo.Free;
  FSaveRedo.Free;
  FUndo.Free;
  FRedo.Free;
  FTexts.Free;
  FLock.Free;
  inherited;
end;

procedure THugeDiff.Lock;
begin
  FLock.Enter;
end;

procedure THugeDiff.Unlock;
begin
  FLock.Leave;
end;

procedure THugeDiff.SetState(AState: THdState; const AError: string);
begin
  Lock;
  FError := AError;
  FState := AState;
  Unlock;
end;

procedure THugeDiff.Stop;
begin
  FStop := True;
end;

procedure THugeDiff.WaitDone;
begin
  if Assigned(FThread) then
  begin
    FThread.WaitFor;
    FreeAndNil(FThread);
  end;
end;

procedure THugeDiff.Clear;
var
  S: THdSide;
begin
  Stop;
  WaitDone;
  CloseViews;
  SnapDrop(True);
  FreeAndNil(FBase);
  Lock;
  try
    FCount := 0;
    FBlocks := nil;
    FDiffTotal := 0;
    FDiffLines := 0;
    FGrouped := False;
    FNeedRecompare := False;
    FTexts.Clear;
    FUndo.Clear;
    FRedo.Clear;
    FOpt := THdOptions.Default;
    for S := hdLeft to hdRight do
    begin
      FreeAndNil(FRuleSet[S]);
      FInfo[S] := Default(THdFileInfo);
      FPoints[S] := nil;
      FPointCount[S] := 0;
      FEndLine[S] := 0;
      FEndOfs[S] := 0;
      FScratch[S] := nil;
    end;
    FError := '';
    FState := hsIdle;
    Inc(FVersion);
  finally
    Unlock;
  end;
end;

procedure THugeDiff.CheckStop;
begin
  if FStop then raise EHdCancelled.Create('stopped');
end;

{ A deteccao comum olha so' o comeco. Aqui cinco amostras ao longo do arquivo: um log em ASCII
  que so' tem acentos mais adiante nao pode ser convertido por engano ao copiar linhas.
  False: so' ASCII nas amostras (qualquer codificacao de 8 bits serve). }
function SampleByteEncoding(const APath: string; const ASize: Int64; var AEnc: string): Boolean;
const
  cSample = 64 * 1024;
var
  R: THdReader;
  P: PByte;
  Av, A, B: NativeInt;
  I: Integer;
  Raw: AnsiString;
begin
  Result := False;
  R := THdReader.Create(APath, ASize);
  try
    for I := 0 to 4 do
    begin
      P := R.Need(Max(Int64(0), (ASize - cSample) div 4 * I), cSample, Av);
      if P = nil then Break;
      Av := Min(Av, NativeInt(cSample));
      if not HasHighBytes(P, Av) then Continue;
      { Nao cortar um caractere UTF-8 no meio. }
      A := 0;
      while (I > 0) and (A < Av) and (A < 4) and ((P[A] and $C0) = $80) do Inc(A);
      B := Av;
      while (B > A) and (Av - B < 4) and (P[B - 1] >= 128) and (Av = cSample) do Dec(B);
      SetString(Raw, PAnsiChar(P + A), B - A);
      if not HasHighBytes(PByte(PAnsiChar(Raw)), Length(Raw)) then Continue;
      Result := True;
      if not IsProbablyUtf8(Raw) then
      begin
        AEnc := 'ANSI';
        Exit;
      end;
      AEnc := 'UTF-8 (no BOM)';
    end;
  finally
    R.Free;
  end;
end;

procedure THugeDiff.LoadInfo(S: THdSide; const APath: string; out ASure: Boolean);
var
  F: THdFileInfo;
  H: THandle;
  B: array[0..3] of Byte;
  Got: DWORD;
begin
  F := Default(THdFileInfo);
  F.Path := APath;
  F.Id := FileInfoOf(APath);
  F.Size := (Int64(F.Id.nFileSizeHigh) shl 32) or F.Id.nFileSizeLow;
  F.Enc := DetectTextFileEncoding(APath);
  ASure := (EncodedLineScanKindOf(F.Enc) <> elskByte) or SameText(F.Enc, 'UTF-8 (BOM)');
  if not ASure then ASure := SampleByteEncoding(APath, F.Size, F.Enc);
  F.Kind := EncodedLineScanKindOf(F.Enc);
  F.UnitLen := EncodedLineUnitBytes(F.Kind);
  F.Term := LineTermByteForFile(APath);
  F.Eol := RawByteString(OutputEolForFile(APath));
  if F.UnitLen > 1 then
    F.Eol := RawByteString(EncodedOutputEolBytes(F.Enc, F.Eol = #13#10, F.Eol = #13));
  FillChar(B, SizeOf(B), 0);
  H := OpenShared(APath);
  try
    if not ReadFile(H, B, 4, Got, nil) then Got := 0;
  finally
    CloseHandle(H);
  end;
  if (Got >= 3) and (B[0] = $EF) and (B[1] = $BB) and (B[2] = $BF) then F.Bom := 3
  else if (F.UnitLen = 4) and (Got = 4) and
    ((PCardinal(@B)^ = $0000FEFF) or (PCardinal(@B)^ = $FFFE0000)) then F.Bom := 4
  else if (F.UnitLen = 2) and (Got >= 2) and
    ((PWord(@B)^ = $FEFF) or (PWord(@B)^ = $FFFE)) then F.Bom := 2;
  FInfo[S] := F;
end;

procedure THugeDiff.LoadInfos(const ALeft, ARight: string);
var
  Sure: array[THdSide] of Boolean;
  S, O: THdSide;
  Kinds: array[THdSide] of TLineEndingKind;
begin
  LoadInfo(hdLeft, ALeft, Sure[hdLeft]);
  LoadInfo(hdRight, ARight, Sure[hdRight]);
  Kinds[hdLeft] := EolKindForFile(ALeft);
  Kinds[hdRight] := EolKindForFile(ARight);
  if not Sure[hdLeft] and not Sure[hdRight] and (FInfo[hdLeft].Enc <> FInfo[hdRight].Enc) then
  begin
    FInfo[hdLeft].Enc := 'UTF-8 (no BOM)';
    FInfo[hdRight].Enc := FInfo[hdLeft].Enc;
  end;
  { Um lado que nao define codificacao ou quebra segue o outro. }
  for S := hdLeft to hdRight do
  begin
    O := HdOther(S);
    if not Sure[S] and Sure[O] and
       ((FInfo[S].Size = 0) or (FInfo[O].Kind = elskByte)) then
    begin
      FInfo[S].Enc := FInfo[O].Enc;
      FInfo[S].Kind := FInfo[O].Kind;
      FInfo[S].UnitLen := FInfo[O].UnitLen;
    end;
    if (Kinds[S] = lekUnknown) and (Kinds[O] <> lekUnknown) and
       (FInfo[S].Kind = FInfo[O].Kind) then
    begin
      FInfo[S].Eol := FInfo[O].Eol;
      FInfo[S].Term := FInfo[O].Term;
    end;
  end;
end;

procedure THugeDiff.Probe(const ALeft, ARight: string);
begin
  LoadInfos(ALeft, ARight);
end;

class function THugeDiff.HeadLines(const APath: string; ACount: Integer): TArray<string>;
const
  cMaxHead = 1024 * 1024;
var
  D: THugeDiff;
  R: THdReader;
  P: PByte;
  Av, At, E, N: NativeInt;
  Eol: Integer;
  Raw: RawByteString;
begin
  Result := nil;
  D := THugeDiff.Create;
  try
    D.LoadInfos(APath, APath);
    R := THdReader.Create(APath, D.FInfo[hdLeft].Size);
    try
      P := R.Need(D.FInfo[hdLeft].Bom, cMaxHead, Av);
      Av := Min(Av, NativeInt(cMaxHead));
      At := 0;
      while (At < Av) and (Length(Result) < ACount) do
      begin
        E := LineEnd(P + At, Av - At, D.FInfo[hdLeft]);
        if E < 0 then E := Av - At;
        N := StripEol(P + At, E, D.FInfo[hdLeft], Eol);
        SetString(Raw, PAnsiChar(P + At), N);
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := D.DecodeText(hdLeft, Raw);
        Inc(At, E);
      end;
    finally
      R.Free;
    end;
  finally
    D.Free;
  end;
end;

{ Colunas por nome e separador vem das primeiras linhas do lado esquerdo. }
procedure THugeDiff.BuildRules;
var
  S: THdSide;
  Head: TArray<string>;
  D: Char;
  Names: TArray<string>;
  Cols: TDiffColRanges;
begin
  for S := hdLeft to hdRight do FreeAndNil(FRuleSet[S]);
  FTolerance := FOpt.Rules.Tolerance > 0;
  if not FOpt.Rules.Active then Exit;
  Head := HeadLines(FInfo[hdLeft].Path, 200);
  D := FOpt.Rules.Delim;
  if FOpt.Rules.Fixed then D := #0
  else if D = #0 then D := DiffGuessDelim(Head);
  Names := nil;
  if FOpt.Rules.Header and not FOpt.Rules.Fixed and (Length(Head) > 0) then
    Names := DiffSplitText(Head[0], D);
  Cols := DiffParseCols(FOpt.Rules.Ignore, Names);
  { Sem separador nao ha' colunas: ignorar em silencio esconderia o engano. }
  if (Cols <> nil) and (D = #0) and not FOpt.Rules.Fixed then
    raise EDiffRule.Create('');
  for S := hdLeft to hdRight do
  begin
    FRuleSet[S] := TDiffRuleSet.Create(FOpt.Rules, D, Cols,
      (FInfo[S].UnitLen > 1) or FNeedText or StartsText('UTF-8', FInfo[S].Enc));
    if S = hdRight then Head := HeadLines(FInfo[S].Path, 200);
    FRuleSet[S].Decimal := DiffGuessDecimal(Head, D);
  end;
  { Um lado que nao mostra o separador decimal segue o outro. }
  for S := hdLeft to hdRight do
    if FRuleSet[S].Decimal = #0 then FRuleSet[S].Decimal := FRuleSet[HdOther(S)].Decimal;
end;

function THugeDiff.SamePair(const ALeft, ARight: string): Boolean;
var
  S: THdSide;
begin
  Result := False;
  if FSaveUndo.Count + FSaveRedo.Count = 0 then Exit;
  if not (SameText(ALeft, FInfo[hdLeft].Path) and SameText(ARight, FInfo[hdRight].Path)) and
     not (SameText(ARight, FInfo[hdLeft].Path) and SameText(ALeft, FInfo[hdRight].Path)) then Exit;
  try
    for S := hdLeft to hdRight do
      if not HdSameFile(FInfo[S].Path, FInfo[S].Id) then Exit;
    Result := True;
  except
    on EOSError do ;     { sem um dos arquivos, LoadInfos avisa }
  end;
end;

{ Opcoes e dados dos dois arquivos, antes de comparar ou de voltar a uma sessao. }
procedure THugeDiff.Prepare(const ALeft, ARight: string; const AOpt: THdOptions);
begin
  FStop := False;
  FOpt := AOpt;
  FHasRegex := AOpt.Filter <> '';
  if FHasRegex then
    FRegex := TRegEx.Create(AOpt.Filter, [roCompiled]);
  LoadInfos(ALeft, ARight);
  { Texto Unicode so' e' preciso quando os bytes nao podem ser comparados diretamente. }
  FNeedText := not SameTextEncodingFamily(FInfo[hdLeft].Enc, FInfo[hdRight].Enc);
end;

procedure THugeDiff.FinishPrepare;
begin
  FPlainHash := (FRuleSet[hdLeft] = nil) and not FNeedText and (FOpt.White = hwCompare) and not FOpt.IgnoreCase and
    not FOpt.IgnoreNumbers;
  { Bytes iguais sao texto igual, mesmo que so' um lado tenha sido reconhecido como UTF-8. }
  FFast := (FInfo[hdLeft].Term = FInfo[hdRight].Term) and
    (FInfo[hdLeft].Kind = FInfo[hdRight].Kind);
end;

procedure THugeDiff.Start(const ALeft, ARight: string; const AOpt: THdOptions);
var
  S: THdSide;
begin
  Stop;
  WaitDone;
  CloseViews;
  { Os mesmos dois arquivos, sem mudanca de fora: as gravacoes ainda podem voltar. }
  SnapDrop(not SamePair(ALeft, ARight));
  Prepare(ALeft, ARight, AOpt);
  try
    BuildRules;
  except
    { Os arquivos ja' sao outros: a comparacao anterior nao vale mais. }
    Lock;
    FCount := 0;
    FDiffTotal := 0;
    FDiffLines := 0;
    FEndLine[hdLeft] := 1;
    FEndLine[hdRight] := 1;
    FUndo.Clear;
    FRedo.Clear;
    FState := hsIdle;
    Inc(FVersion);
    Unlock;
    raise;
  end;
  FreeAndNil(FBase);
  Lock;
  try
    FCount := 0;
    FBlocks := nil;
    FDiffTotal := 0;
    FDiffLines := 0;
    FGrouped := False;
    FNeedRecompare := False;
    FTexts.Clear;
    FUndo.Clear;
    FRedo.Clear;
    for S := hdLeft to hdRight do
    begin
      FPoints[S] := nil;
      FPointCount[S] := 0;
      AddPoint(S, 1, FInfo[S].Bom);
      FEndLine[S] := 1;
      FEndOfs[S] := FInfo[S].Bom;
    end;
    Inc(FVersion);
    FState := hsRunning;
    FError := '';
  finally
    Unlock;
  end;
  FinishPrepare;
  FThread := THdThread.Create(True);
  THdThread(FThread).FOwner := Self;
  FThread.Start;
end;

function THugeDiff.BytesDone: Int64;
begin
  Lock;
  Result := FEndOfs[hdLeft] + FEndOfs[hdRight];
  Unlock;
end;

function THugeDiff.BytesTotal: Int64;
begin
  Result := FInfo[hdLeft].Size + FInfo[hdRight].Size;
end;

function THugeDiff.Percent: Double;
begin
  if State = hsDone then Exit(100);
  Result := BytesDone * 100 / Max(Int64(1), BytesTotal);
end;

function THugeDiff.Info(S: THdSide): THdFileInfo;
begin
  Result := FInfo[S];
end;

function THugeDiff.EndLine(S: THdSide): Int64;
begin
  Result := FEndLine[S] - 1;
end;

{ --- comparacao ----------------------------------------------------------- }

procedure THugeDiff.AddPoint(S: THdSide; const ALine, AOfs: Int64);
var
  N: Integer;
begin
  N := FPointCount[S];
  if (N > 0) and (AOfs - FPoints[S][N - 1].Ofs < cPointBytes) then Exit;
  if N >= Length(FPoints[S]) then
    SetLength(FPoints[S], Max(256, N + N div 2));
  FPoints[S][N].Line := ALine;
  FPoints[S][N].Ofs := AOfs;
  FPointCount[S] := N + 1;
end;

{ Chamar com Lock. Junta ao bloco anterior quando encosta nele. }
procedure THugeDiff.AddBlock(const B: THdBlock);
var
  P: ^THdBlock;
  S: THdSide;
begin
  if (B.Count[hdLeft] = 0) and (B.Count[hdRight] = 0) then Exit;
  if FCount > 0 then
  begin
    P := @FBlocks[FCount - 1];
    if (P.Line[hdLeft] + P.Count[hdLeft] = B.Line[hdLeft]) and
       (P.Line[hdRight] + P.Count[hdRight] = B.Line[hdRight]) then
    begin
      { Com tolerancia, linhas aceitas e recusadas podem ser vizinhas. }
      if FTolerance and (P.Trivial <> B.Trivial) then P := nil;
    end
    else P := nil;
    if P <> nil then
    begin
      if P.Trivial and not B.Trivial then
      begin
        Inc(FDiffTotal);
        Inc(FDiffLines, P.Rows);
      end;
      P.Trivial := P.Trivial and B.Trivial;
      if not P.Trivial then Dec(FDiffLines, P.Rows);
      for S := hdLeft to hdRight do
      begin
        Inc(P.Count[S], B.Count[S]);
        Inc(P.Len[S], B.Len[S]);
      end;
      if not P.Trivial then Inc(FDiffLines, P.Rows);
      Exit;
    end;
  end;
  if FCount >= MaxBlocks then GroupBlocks;
  if FCount >= Length(FBlocks) then
    SetLength(FBlocks, Max(1024, FCount + FCount div 2));
  FBlocks[FCount] := B;
  Inc(FCount);
  if not B.Trivial then
  begin
    Inc(FDiffTotal);
    Inc(FDiffLines, B.Rows);
  end;
end;

{ Junta blocos separados por poucas linhas iguais ate' caber na metade do limite. }
procedure THugeDiff.GroupBlocks;
var
  Gap: Int64;
  I, N: Integer;
  S: THdSide;
begin
  Gap := 1;
  while FCount > MaxBlocks div 2 do
  begin
    N := 0;
    for I := 1 to FCount - 1 do
      if FBlocks[I].Line[hdLeft] - FBlocks[N].Line[hdLeft] - FBlocks[N].Count[hdLeft] <= Gap then
      begin
        for S := hdLeft to hdRight do
        begin
          FBlocks[N].Count[S] := FBlocks[I].Line[S] + FBlocks[I].Count[S] - FBlocks[N].Line[S];
          FBlocks[N].Len[S] := FBlocks[I].Ofs[S] + FBlocks[I].Len[S] - FBlocks[N].Ofs[S];
        end;
        FBlocks[N].Trivial := FBlocks[N].Trivial and FBlocks[I].Trivial;
      end
      else
      begin
        Inc(N);
        FBlocks[N] := FBlocks[I];
      end;
    FCount := N + 1;
    Gap := Gap * 2;
  end;
  FGrouped := True;
  Inc(FVersion);
end;

function THugeDiff.HashLine(S: THdSide; P: PByte; ALen: NativeInt; out ASkip: Boolean): UInt64;
var
  Eol: Integer;
  N, I, O: NativeInt;
  Seed: UInt64;
  Raw: RawByteString;
  Txt: string;
  U: UTF8String;
  C: Byte;
  Blank, Space: Boolean;
begin
  N := StripEol(P, ALen, FInfo[S], Eol);
  if FOpt.IgnoreEol then Seed := 0 else Seed := Eol + 1;
  ASkip := False;
  if FOpt.IgnoreBlank then
  begin
    Blank := True;
    for I := 0 to N - 1 do
      if not (P[I] in [0, 9, 32]) then
      begin
        Blank := False;
        Break;
      end;
    ASkip := Blank;
  end;
  if FPlainHash then
    Exit(HashBytes(P, N, Seed));

  if (FInfo[S].UnitLen > 1) or ((FNeedText or FOpt.IgnoreCase) and HasHighBytes(P, N)) then
  begin
    SetString(Raw, PAnsiChar(P), N);
    Txt := FileBytesToUnicodeText(AnsiString(Raw), FInfo[S].Enc);
    if FOpt.IgnoreCase then Txt := AnsiLowerCase(Txt);
    U := UTF8Encode(Txt);
    P := PByte(PAnsiChar(U));
    N := Length(U);
  end;
  if FRuleSet[S] <> nil then
  begin
    N := FRuleSet[S].Canon(P, N);
    P := FRuleSet[S].Buffer;
  end;
  if (FOpt.White = hwCompare) and not FOpt.IgnoreCase and not FOpt.IgnoreNumbers then
    Exit(HashBytes(P, N, Seed));

  if Length(FScratch[S]) < N + 1 then SetLength(FScratch[S], N + N div 2 + 256);
  O := 0;
  Space := False;
  for I := 0 to N - 1 do
  begin
    C := P[I];
    if (C = 32) or (C = 9) then
    begin
      if FOpt.White = hwAll then Continue;
      if FOpt.White = hwChanges then
      begin
        Space := True;
        Continue;
      end;
    end
    else if Space then
    begin
      FScratch[S][O] := 32;
      Inc(O);
      Space := False;
      if O >= Length(FScratch[S]) then SetLength(FScratch[S], O * 2);
    end;
    if FOpt.IgnoreNumbers and (C >= 48) and (C <= 57) then Continue;
    if FOpt.IgnoreCase and (C >= 65) and (C <= 90) then Inc(C, 32);
    FScratch[S][O] := C;
    Inc(O);
  end;
  Result := HashBytes(@FScratch[S][0], O, Seed);
end;

{ Le' linhas inteiras a partir de AOfs. False: nao ha' mais linhas. }
function THugeDiff.Gather(S: THdSide; R: THdReader; const AOfs: Int64; AMaxLines: Integer;
  AMaxBytes: NativeInt; var W: THdWindow): Boolean;
var
  P: PByte;
  Avail, At, E, Want: NativeInt;
  Last: Boolean;
begin
  W.N := 0;
  W.AtEof := AOfs >= FInfo[S].Size;
  if Length(W.Start) = 0 then
  begin
    SetLength(W.Start, 1025);
    SetLength(W.Hash, 1024);
    SetLength(W.Skip, 1024);
  end;
  W.Start[0] := AOfs;
  if W.AtEof then Exit(False);
  { Comeca pequeno: a janela em linhas quase nunca precisa do limite em bytes. }
  Want := Min(AMaxBytes, Max(NativeInt(1024 * 1024), NativeInt(AMaxLines) * 64));
  At := 0;
  P := R.Need(AOfs, Want, Avail);
  while W.N < AMaxLines do
  begin
    Last := AOfs + At >= FInfo[S].Size;
    if Last then
    begin
      W.AtEof := True;
      Break;
    end;
    E := LineEnd(P + At, Avail - At, FInfo[S]);
    if E < 0 then
    begin
      if AOfs + Avail >= FInfo[S].Size then
        E := Avail - At
      else
      begin
        if (Avail >= AMaxBytes) and (W.N > 0) then Break;
        if Avail >= cMaxLineBytes then
          raise EHdLineTooLong.Create('line too long');
        CheckStop;
        Want := Min(NativeInt(cMaxLineBytes), Avail * 2);
        if W.N > 0 then Want := Min(Want, Max(AMaxBytes, Avail + 1));
        P := R.Need(AOfs, Want, Avail);
        Continue;
      end;
    end;
    if W.N >= Length(W.Hash) then
    begin
      SetLength(W.Hash, W.N * 2);
      SetLength(W.Skip, W.N * 2);
      SetLength(W.Start, W.N * 2 + 1);
    end;
    W.Hash[W.N] := HashLine(S, P + At, E, W.Skip[W.N]);
    Inc(At, E);
    Inc(W.N);
    W.Start[W.N] := AOfs + At;
    if (At >= AMaxBytes) then Break;
  end;
  if AOfs + At >= FInfo[S].Size then W.AtEof := True;
  Result := W.N > 0;
end;

{ Procura, adiante da janela, onde um lado volta a coincidir com a janela do outro.
  AStop.Line/Ofs: ponto de reencontro nos dois lados. }
function THugeDiff.LookAhead(const AW: array of THdWindow; const ALine: array of Int64;
  out AStop: THdBlock): Boolean;
const
  cStep = 32 * 1024 * 1024;
type
  TScan = record
    R: THdReader;
    Ofs, Line: Int64;
    Ring: array[0..cGram - 1] of UInt64;
    RingOfs: array[0..cGram - 1] of Int64;
    Fill: Integer;
    Points: TArray<THdPoint>;
    NPoints: Integer;
  end;
var
  Grams: array[THdSide] of TDictionary<UInt64, Integer>;
  Sc: array[THdSide] of TScan;
  S, O: THdSide;
  I, K, Hit: Integer;
  H: UInt64;
  W: THdWindow;
  Cap, Before: Int64;
  Any, Same: Boolean;

  function Mix(const A, B, C, D: UInt64): UInt64;
  begin
    Result := ((((A * 31) xor (B shr 7)) * 1099511628211 + B) xor (C shr 13)) * 1099511628211 +
      C * 17 + D * UInt64($9E3779B97F4A7C15);
  end;

  { Quatro linhas iguais entre si (brancos, tracos) nao identificam lugar nenhum. }
  function Weak(const A, B, C, D: UInt64): Boolean;
  begin
    Result := (A = B) and (B = C) and (C = D);
  end;

begin
  Result := False;
  AStop := Default(THdBlock);
  if FLookBudget <= 0 then Exit;
  Cap := FLookBudget;
  FillChar(Grams, SizeOf(Grams), 0);
  for S := hdLeft to hdRight do Sc[S].R := nil;
  try
    for S := hdLeft to hdRight do
    begin
      Grams[S] := TDictionary<UInt64, Integer>.Create(Max(16, AW[Ord(S)].N));
      for I := 0 to AW[Ord(S)].N - cGram do
        with AW[Ord(S)] do
          if not Weak(Hash[I], Hash[I + 1], Hash[I + 2], Hash[I + 3]) then
            Grams[S].TryAdd(Mix(Hash[I], Hash[I + 1], Hash[I + 2], Hash[I + 3]), I);
      Sc[S].R := THdReader.Create(FInfo[S].Path, FInfo[S].Size);
      Sc[S].Ofs := AW[Ord(S)].Start[0];
      Sc[S].Line := ALine[Ord(S)];
      Sc[S].Fill := 0;
      Sc[S].NPoints := 0;
      Sc[S].Points := nil;
    end;
    repeat
      Any := False;
      for S := hdLeft to hdRight do
      begin
        CheckStop;
        O := HdOther(S);
        if (Sc[S].Ofs >= FInfo[S].Size) or (Grams[O].Count = 0) then Continue;
        Any := True;
        Before := Sc[S].Ofs;
        if not Gather(S, Sc[S].R, Sc[S].Ofs, 500000, cStep, W) then Continue;
        for I := 0 to W.N - 1 do
        begin
          if (Sc[S].NPoints = 0) or
             (W.Start[I] - Sc[S].Points[Sc[S].NPoints - 1].Ofs >= cPointBytes) then
          begin
            if Sc[S].NPoints >= Length(Sc[S].Points) then
              SetLength(Sc[S].Points, Max(64, Sc[S].NPoints * 2));
            Sc[S].Points[Sc[S].NPoints].Line := Sc[S].Line;
            Sc[S].Points[Sc[S].NPoints].Ofs := W.Start[I];
            Inc(Sc[S].NPoints);
          end;
          for K := 0 to cGram - 2 do
          begin
            Sc[S].Ring[K] := Sc[S].Ring[K + 1];
            Sc[S].RingOfs[K] := Sc[S].RingOfs[K + 1];
          end;
          Sc[S].Ring[cGram - 1] := W.Hash[I];
          Sc[S].RingOfs[cGram - 1] := W.Start[I];
          Inc(Sc[S].Line);
          if Sc[S].Fill < cGram then Inc(Sc[S].Fill);
          if Sc[S].Fill < cGram then Continue;
          H := Mix(Sc[S].Ring[0], Sc[S].Ring[1], Sc[S].Ring[2], Sc[S].Ring[3]);
          if not Grams[O].TryGetValue(H, Hit) then Continue;
          Same := True;
          for K := 0 to cGram - 1 do
            Same := Same and (AW[Ord(O)].Hash[Hit + K] = Sc[S].Ring[K]);
          if not Same then Continue;
          AStop.Line[S] := Sc[S].Line - cGram;
          AStop.Ofs[S] := Sc[S].RingOfs[0];
          AStop.Line[O] := ALine[Ord(O)] + Hit;
          AStop.Ofs[O] := AW[Ord(O)].Start[Hit];
          Lock;
          try
            for K := 0 to Sc[S].NPoints - 1 do
              if Sc[S].Points[K].Ofs <= AStop.Ofs[S] then
                AddPoint(S, Sc[S].Points[K].Line, Sc[S].Points[K].Ofs);
            for K := 0 to Hit do
              AddPoint(O, ALine[Ord(O)] + K, AW[Ord(O)].Start[K]);
          finally
            Unlock;
          end;
          Dec(FLookBudget, W.Start[I] - Before);
          Exit(True);
        end;
        Sc[S].Ofs := W.Start[W.N];
        Dec(FLookBudget, Sc[S].Ofs - Before);
        Dec(Cap, Sc[S].Ofs - Before);
      end;
    until not Any or (Cap <= 0) or (FLookBudget <= 0);
    { Nada ate' o fim: as proximas buscas ficam curtas. }
    FLookBudget := Min(FLookBudget, Int64(1) shl 30);
  finally
    for S := hdLeft to hdRight do
    begin
      Grams[S].Free;
      Sc[S].R.Free;
    end;
  end;
end;

procedure THugeDiff.Run;
var
  R: array[THdSide] of THdReader;
  Ofs, Line: array[THdSide] of Int64;
  W: array[THdSide] of THdWindow;
  Al: THdAligner;
  S: THdSide;
  Lines: Integer;
  Bytes: NativeInt;
  P: array[THdSide] of PByte;
  Av: array[THdSide] of NativeInt;
  B: THdBlock;
  Low, AllEof, Maxed, LastDone: Boolean;
  N, NR: Integer;

  procedure Publish;
  var
    Q: THdSide;
  begin
    for Q := hdLeft to hdRight do
    begin
      FEndLine[Q] := Line[Q];
      FEndOfs[Q] := Ofs[Q];
    end;
  end;

  { Avanca enquanto os bytes forem iguais; para no inicio da primeira linha diferente. }
  procedure SkipEqual;
  var
    Cur: array[THdSide] of Int64;
    K, M, Last: NativeInt;
    C: Int64;
  begin
    Cur[hdLeft] := Ofs[hdLeft];
    Cur[hdRight] := Ofs[hdRight];
    repeat
      CheckStop;
      if (Cur[hdLeft] >= FInfo[hdLeft].Size) or (Cur[hdRight] >= FInfo[hdRight].Size) then Break;
      P[hdLeft] := R[hdLeft].Need(Cur[hdLeft], FInfo[hdLeft].UnitLen, Av[hdLeft]);
      P[hdRight] := R[hdRight].Need(Cur[hdRight], FInfo[hdRight].UnitLen, Av[hdRight]);
      M := Min(Av[hdLeft], Av[hdRight]);
      { Pontos conhecidos a cada ~1 MB: nao pular mais que isso de uma vez. }
      M := Min(M, NativeInt(cPointBytes));
      M := M - M mod FInfo[hdLeft].UnitLen;
      if M = 0 then Break;
      K := FirstDiff(P[hdLeft], P[hdRight], M);
      K := K - K mod FInfo[hdLeft].UnitLen;
      C := CountTerms(P[hdLeft], K, FInfo[hdLeft], Last);
      if C > 0 then
      begin
        Ofs[hdLeft] := Cur[hdLeft] + Last;
        Ofs[hdRight] := Cur[hdRight] + Last;
        Inc(Line[hdLeft], C);
        Inc(Line[hdRight], C);
        Lock;
        AddPoint(hdLeft, Line[hdLeft], Ofs[hdLeft]);
        AddPoint(hdRight, Line[hdRight], Ofs[hdRight]);
        Publish;
        Unlock;
      end;
      Inc(Cur[hdLeft], K);
      Inc(Cur[hdRight], K);
      if K < M then Break;
    until False;
    { Ultima linha igual, sem quebra no fim dos dois arquivos. }
    if (Cur[hdLeft] = FInfo[hdLeft].Size) and (Cur[hdRight] = FInfo[hdRight].Size) and
       (Ofs[hdLeft] < Cur[hdLeft]) then
    begin
      Ofs[hdLeft] := Cur[hdLeft];
      Ofs[hdRight] := Cur[hdRight];
      Inc(Line[hdLeft]);
      Inc(Line[hdRight]);
    end;
  end;

  function LineMatches(Q: THdSide; I: Integer): Boolean;
  var
    Raw: RawByteString;
    Q1: PByte;
    A1: NativeInt;
    E: Integer;
  begin
    Q1 := R[Q].Need(W[Q].Start[I], W[Q].Start[I + 1] - W[Q].Start[I], A1);
    A1 := StripEol(Q1, W[Q].Start[I + 1] - W[Q].Start[I], FInfo[Q], E);
    SetString(Raw, PAnsiChar(Q1), Min(A1, NativeInt(65536)));
    Result := FRegex.IsMatch(DecodeText(Q, Raw));
  end;

  function BlockTrivial(A0, A1, B0, B1: Integer): Boolean;
  var
    I: Integer;
  begin
    Result := False;
    if not (FOpt.IgnoreBlank or FHasRegex) then Exit;
    for I := A0 to A1 - 1 do
      if not W[hdLeft].Skip[I] and not (FHasRegex and LineMatches(hdLeft, I)) then Exit;
    for I := B0 to B1 - 1 do
      if not W[hdRight].Skip[I] and not (FHasRegex and LineMatches(hdRight, I)) then Exit;
    Result := True;
  end;

  { As duas linhas so' diferem em numeros, dentro da tolerancia. }
  function RowsClose(I, J: Integer): Boolean;
  var
    H: array[THdSide] of UInt64;
    Q: THdSide;
    K: Integer;
    Sk: Boolean;
    P1: PByte;
    A1: NativeInt;
  begin
    for Q := hdLeft to hdRight do
    begin
      if Q = hdLeft then K := I else K := J;
      P1 := R[Q].Need(W[Q].Start[K], W[Q].Start[K + 1] - W[Q].Start[K], A1);
      FRuleSet[Q].Collect := True;
      try
        H[Q] := HashLine(Q, P1, W[Q].Start[K + 1] - W[Q].Start[K], Sk);
      finally
        FRuleSet[Q].Collect := False;
      end;
    end;
    Result := (H[hdLeft] = H[hdRight]) and (FRuleSet[hdLeft].NumCount = FRuleSet[hdRight].NumCount);
    if not Result then Exit;
    for K := 0 to FRuleSet[hdLeft].NumCount - 1 do
      if not HdClose(FRuleSet[hdLeft].Nums[K], FRuleSet[hdRight].Nums[K], FOpt.Rules.Tolerance) then
        Exit(False);
  end;

  procedure EmitBlock(A0, A1, B0, B1: Integer; AClose: Boolean);
  var
    X: THdBlock;
    Q: THdSide;
    F, T: array[THdSide] of Integer;
  begin
    if (A0 = A1) and (B0 = B1) then Exit;
    F[hdLeft] := A0;
    T[hdLeft] := A1;
    F[hdRight] := B0;
    T[hdRight] := B1;
    X := Default(THdBlock);
    for Q := hdLeft to hdRight do
    begin
      X.Line[Q] := Line[Q] + F[Q];
      X.Count[Q] := T[Q] - F[Q];
      X.Ofs[Q] := W[Q].Start[F[Q]];
      X.Len[Q] := W[Q].Start[T[Q]] - X.Ofs[Q];
    end;
    X.Trivial := AClose or BlockTrivial(A0, A1, B0, B1);
    AddBlock(X);
  end;

  procedure Emit(A0, A1, B0, B1: Integer);
  var
    I, F: Integer;
    C, Was: Boolean;
  begin
    if not FTolerance or (A1 - A0 <> B1 - B0) then
    begin
      EmitBlock(A0, A1, B0, B1, False);
      Exit;
    end;
    { Linha com linha: as que ficam dentro da tolerancia nao contam. }
    F := A0;
    Was := False;
    for I := A0 to A1 - 1 do
    begin
      C := RowsClose(I, B0 + I - A0);
      if (I > A0) and (C <> Was) then
      begin
        EmitBlock(F, I, B0 + F - A0, B0 + I - A0, Was);
        F := I;
      end;
      Was := C;
    end;
    EmitBlock(F, A1, B0 + F - A0, B1, Was);
  end;

  function PairClose(I, J: Integer): Boolean;
  begin
    Result := (W[hdLeft].Hash[I] = W[hdRight].Hash[J]) or RowsClose(I, J);
  end;

  { Com tolerancia, linhas que casam tem hash diferente e o alinhamento por texto nao as ve.
    Procura o menor deslocamento em que as primeiras linhas casam. ANL/ANR: quanto consumir. }
  function CloseRun(out ANL, ANR: Integer): Boolean;
  const
    cProbe = 16;
    cMaxShift = 256;
  var
    D, N, K: Integer;
    Q: THdSide;

    function Fits(AL, AR: Integer): Boolean;
    var
      X, C, T: Integer;
    begin
      T := Min(cProbe, Min(W[hdLeft].N - AL, W[hdRight].N - AR));
      if T <= 0 then Exit(False);
      C := 0;
      for X := 0 to T - 1 do
      begin
        if PairClose(AL + X, AR + X) then Inc(C)
        else if (AL + AR > 0) and (X = 0) then Exit(False);
        { Ja' nao chega a' metade. }
        if (X - C) * 2 > T then Exit(False);
      end;
      Result := C * 2 >= T;
    end;

  begin
    Result := False;
    if not FTolerance or (W[hdLeft].N = 0) or (W[hdRight].N = 0) then Exit;
    N := Min(W[hdLeft].N, W[hdRight].N);
    ANL := 0;
    ANR := 0;
    if Fits(0, 0) then
    begin
      { Ate' a primeira linha que deixa de casar; se for ja' a primeira, ate' a proxima que casa. }
      K := 0;
      while (K < N) and PairClose(K, K) do Inc(K);
      if K = 0 then
      begin
        Inc(K);
        while (K < N) and not PairClose(K, K) do Inc(K);
      end;
      for D := 0 to K - 1 do
        if W[hdLeft].Hash[D] = W[hdRight].Hash[D] then Al.Match[D] := D else Al.Match[D] := -1;
      ANL := K;
      ANR := K;
      Exit(True);
    end;
    for D := 1 to cMaxShift do
      for Q := hdLeft to hdRight do
        if D < W[Q].N then
          if (Q = hdLeft) and Fits(D, 0) or (Q = hdRight) and Fits(0, D) then
          begin
            if Q = hdLeft then ANL := D else ANR := D;
            for K := 0 to ANL - 1 do Al.Match[K] := -1;
            Exit(True);
          end;
  end;

  { Consome NL/NR linhas da janela segundo o alinhamento. }
  procedure Commit(NL, NR: Integer);
  var
    I, A, C: Integer;
    Q: THdSide;
    U: array[THdSide] of Integer;
    Before: Integer;
  begin
    Lock;
    try
      Before := FCount;
      A := 0;
      C := 0;
      for I := 0 to NL - 1 do
        if Al.Match[I] >= 0 then
        begin
          Emit(A, I, C, Al.Match[I]);
          A := I + 1;
          C := Al.Match[I] + 1;
        end;
      Emit(A, NL, C, NR);
      if FCount > Before then LastDone := AllEof and (FCount > Before + 1);
      U[hdLeft] := NL;
      U[hdRight] := NR;
      for Q := hdLeft to hdRight do
      begin
        for I := 0 to U[Q] do
          AddPoint(Q, Line[Q] + I, W[Q].Start[I]);
        Inc(Line[Q], U[Q]);
        Ofs[Q] := W[Q].Start[U[Q]];
      end;
      Publish;
    finally
      Unlock;
    end;
  end;

  { No WinMerge o fim igual dos arquivos e' separado antes de alinhar, e a ultima diferenca nao
    desce para dentro dele. Aqui esse fim so' e' conhecido depois: a ultima diferenca, se so'
    existe de um lado, sobe entre as linhas repetidas o quanto puder. }
  procedure SettleLast;
  const
    cBack = 8192;
  var
    X, Prev: THdBlock;
    Q, Own: THdSide;
    Pt: THdPoint;
    Wn: array[THdSide] of THdWindow;
    First, Want: array[THdSide] of Int64;
    Back, K, I, E, M: Int64;
  begin
    if LastDone or FTolerance or FGrouped or (FCount < 2) then Exit;
    X := FBlocks[FCount - 1];
    Prev := FBlocks[FCount - 2];
    if (X.Count[hdLeft] > 0) and (X.Count[hdRight] > 0) then Exit;
    if X.Count[hdLeft] > 0 then Own := hdLeft else Own := hdRight;
    if (X.Count[Own] > cBack) or (X.Len[Own] > cWholeBytes) then Exit;
    Back := Min(Int64(cBack), X.Line[Own] - Prev.Line[Own] - Prev.Count[Own]);
    for Q := hdLeft to hdRight do
    begin
      { Do ponto conhecido antes das linhas ate' o fim do bloco. }
      if not FindPoint(Q, X.Line[Q] - Back, Pt) then Exit;
      if X.Ofs[Q] + X.Len[Q] - Pt.Ofs > 2 * cWholeBytes then Exit;
      First[Q] := Pt.Line;
      Want[Q] := X.Line[Q] + X.Count[Q] - Pt.Line;
      if Want[Q] > MaxInt div 2 then Exit;
      Gather(Q, R[Q], Pt.Ofs, Want[Q], 2 * cWholeBytes, Wn[Q]);
      if Wn[Q].N < Want[Q] then Exit;
    end;
    M := X.Line[Own] - First[Own];
    E := M + X.Count[Own];
    K := 0;
    while (K < Back) and (Wn[Own].Hash[M - K - 1] = Wn[Own].Hash[E - K - 1]) do Inc(K);
    { Encostou na diferenca anterior (ou no limite): fica onde esta'. }
    if (K = 0) or (K = Back) then Exit;
    for Q := hdLeft to hdRight do
    begin
      I := X.Line[Q] - First[Q] - K;
      Dec(X.Line[Q], K);
      X.Ofs[Q] := Wn[Q].Start[I];
      X.Len[Q] := Wn[Q].Start[I + X.Count[Q]] - X.Ofs[Q];
    end;
    Lock;
    FBlocks[FCount - 1] := X;
    Inc(FVersion);
    Unlock;
  end;

begin
  LastDone := False;
  Al := THdAligner.Create;
  Al.Stop := @FStop;
  R[hdLeft] := nil;
  R[hdRight] := nil;
  try
    for S := hdLeft to hdRight do
    begin
      R[S] := THdReader.Create(FInfo[S].Path, FInfo[S].Size);
      Ofs[S] := FInfo[S].Bom;
      Line[S] := 1;
    end;
    FLookBudget := 2 * BytesTotal;
    Lines := cStartWindow;
    while (Ofs[hdLeft] < FInfo[hdLeft].Size) or (Ofs[hdRight] < FInfo[hdRight].Size) do
    begin
      CheckStop;
      if FFast then
      begin
        SkipEqual;
        if (Ofs[hdLeft] >= FInfo[hdLeft].Size) and (Ofs[hdRight] >= FInfo[hdRight].Size) then
          Break;
      end;
      if not FTolerance and (FInfo[hdLeft].Size - Ofs[hdLeft] <= cWholeBytes) and
         (FInfo[hdRight].Size - Ofs[hdRight] <= cWholeBytes) then
        Lines := MaxWindowLines;
      Lines := Min(Lines, MaxWindowLines);
      Bytes := MaxWindowBytes;
      for S := hdLeft to hdRight do
        Gather(S, R[S], Ofs[S], Lines, Bytes, W[S]);
      AllEof := W[hdLeft].AtEof and W[hdRight].AtEof;
      Maxed := (Lines >= MaxWindowLines) or
        ((W[hdLeft].N < Lines) and (W[hdRight].N < Lines));
      Al.Run(W[hdLeft], W[hdRight], AllEof);
      CheckStop;
      Low := Al.Matched * 16 < Min(W[hdLeft].N, W[hdRight].N);
      if AllEof and not (FTolerance and Low) then
      begin
        Commit(W[hdLeft].N, W[hdRight].N);
        Break;
      end;
      if ((Al.Matched = 0) or Low) and CloseRun(N, NR) then
      begin
        Commit(N, NR);
        Lines := cStartWindow;
        Continue;
      end;
      if AllEof then
      begin
        Commit(W[hdLeft].N, W[hdRight].N);
        Break;
      end;
      if (Al.Matched = 0) or Low then
      begin
        if not Maxed then
        begin
          Lines := Min(MaxWindowLines, Lines * 8);
          Continue;
        end;
        N := 0;
        while (N < W[hdLeft].N) and (Al.Match[N] = N) do Inc(N);
        if N > 0 then
        begin
          Commit(N, N);
          Continue;
        end;
        if LookAhead([W[hdLeft], W[hdRight]], [Line[hdLeft], Line[hdRight]], B) then
        begin
          Lock;
          for S := hdLeft to hdRight do
          begin
            B.Count[S] := B.Line[S] - Line[S];
            B.Len[S] := B.Ofs[S] - Ofs[S];
            Line[S] := B.Line[S];
            Ofs[S] := B.Ofs[S];
            Dec(B.Line[S], B.Count[S]);
            Dec(B.Ofs[S], B.Len[S]);
          end;
          AddBlock(B);
          Publish;
          Unlock;
          Lines := cStartWindow;
          Continue;
        end;
        if Al.Matched = 0 then
        begin
          { Nada em comum: alinha pela posicao e segue. }
          N := Min(W[hdLeft].N, W[hdRight].N);
          if N = 0 then
            Commit(W[hdLeft].N, W[hdRight].N)
          else
            Commit(N, N);
          Continue;
        end;
      end;
      if Al.Open then
      begin
        if Al.OpenAt[hdLeft] + Al.OpenAt[hdRight] > 0 then
        begin
          Commit(Al.OpenAt[hdLeft], Al.OpenAt[hdRight]);
          Continue;
        end;
        { Linhas repetidas da diferenca ate' o fim da janela. }
        if not Maxed then
        begin
          Lines := Min(MaxWindowLines, Lines * 8);
          Continue;
        end;
      end;
      { O fim da janela ainda pode mudar de alinhamento: para antes do que e' incerto. }
      Commit(Al.CutAt[hdLeft], Al.CutAt[hdRight]);
      if not Low then Lines := Max(cStartWindow, Lines div 4);
    end;
    Lock;
    for S := hdLeft to hdRight do
      if Ofs[S] < FInfo[S].Size then
        Ofs[S] := FInfo[S].Size;
    Publish;
    Unlock;
    SettleLast;
  finally
    Al.Free;
    R[hdLeft].Free;
    R[hdRight].Free;
  end;
end;

{ --- leitura para a tela --------------------------------------------------- }

procedure THugeDiff.CloseViews;
begin
  if Assigned(FBase) then FBase.CloseViews;
  FreeAndNil(FView[hdLeft]);
  FreeAndNil(FView[hdRight]);
end;

function THugeDiff.ViewReader(S: THdSide): THdReader;
begin
  if not Assigned(FView[S]) then
    FView[S] := THdReader.Create(FInfo[S].Path, FInfo[S].Size);
  Result := FView[S];
end;

function THugeDiff.FindPoint(S: THdSide; const ALine: Int64; out APt: THdPoint): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  APt.Line := 1;
  APt.Ofs := FInfo[S].Bom;
  Lock;
  try
    Result := (ALine >= 1) and (ALine <= FEndLine[S]);
    if not Result then Exit;
    Lo := 0;
    Hi := FPointCount[S];
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if FPoints[S][Mid].Line <= ALine then Lo := Mid + 1 else Hi := Mid;
    end;
    if Lo > 0 then APt := FPoints[S][Lo - 1];
    Lo := 0;
    Hi := FCount;
    while Lo < Hi do
    begin
      Mid := (Lo + Hi) div 2;
      if FBlocks[Mid].Line[S] <= ALine then Lo := Mid + 1 else Hi := Mid;
    end;
    if (Lo > 0) and (FBlocks[Lo - 1].Line[S] > APt.Line) then
    begin
      APt.Line := FBlocks[Lo - 1].Line[S];
      APt.Ofs := FBlocks[Lo - 1].Ofs[S];
    end;
  finally
    Unlock;
  end;
end;

function THugeDiff.LocateLine(S: THdSide; const ALine: Int64; out AOfs: Int64): Boolean;
var
  Pt: THdPoint;
  P: PByte;
  Av, E: NativeInt;
begin
  Result := FindPoint(S, ALine, Pt);
  if not Result then Exit;
  with ViewReader(S) do
    if (SeqLine > Pt.Line) and (SeqLine <= ALine) then
    begin
      Pt.Line := SeqLine;
      Pt.Ofs := SeqOfs;
    end;
  while (Pt.Line < ALine) and (Pt.Ofs < FInfo[S].Size) do
  begin
    P := ViewReader(S).Need(Pt.Ofs, 1, Av);
    E := LineEnd(P, Av, FInfo[S]);
    while (E < 0) and (Pt.Ofs + Av < FInfo[S].Size) and (Av < cMaxLineBytes) do
    begin
      P := ViewReader(S).Need(Pt.Ofs, Av * 2, Av);
      E := LineEnd(P, Av, FInfo[S]);
    end;
    if E < 0 then E := Av;
    Inc(Pt.Ofs, E);
    Inc(Pt.Line);
  end;
  AOfs := Pt.Ofs;
end;

function THugeDiff.ReadLines(S: THdSide; const AFirst: Int64; ACount,
  AMaxLen: Integer): TArray<RawByteString>;
begin
  Result := nil;
  if ACount <= 0 then Exit;
  ViewReader(S).Chunk := cViewBuf;
  try
    Result := ReadLinesAt(S, AFirst, ACount, AMaxLen);
  finally
    { Procurar e gravar leem em sequencia: blocos grandes. }
    ViewReader(S).Chunk := cBuf;
  end;
end;

function THugeDiff.ReadLinesAt(S: THdSide; const AFirst: Int64; ACount,
  AMaxLen: Integer): TArray<RawByteString>;
var
  Ofs: Int64;
  P: PByte;
  Av, E, N: NativeInt;
  I, Eol: Integer;
begin
  Result := nil;
  if (ACount <= 0) or not LocateLine(S, AFirst, Ofs) then Exit;
  SetLength(Result, ACount);
  for I := 0 to ACount - 1 do
  begin
    if Ofs >= FInfo[S].Size then
    begin
      SetLength(Result, I);
      Exit;
    end;
    P := ViewReader(S).Need(Ofs, 1, Av);
    E := LineEnd(P, Av, FInfo[S]);
    while (E < 0) and (Ofs + Av < FInfo[S].Size) and (Av < cMaxLineBytes) do
    begin
      P := ViewReader(S).Need(Ofs, Av * 2, Av);
      E := LineEnd(P, Av, FInfo[S]);
    end;
    if E < 0 then E := Av;
    N := StripEol(P, E, FInfo[S], Eol);
    N := Min(N, NativeInt(AMaxLen - AMaxLen mod FInfo[S].UnitLen));
    SetString(Result[I], PAnsiChar(P), N);
    Inc(Ofs, E);
  end;
  ViewReader(S).SeqLine := AFirst + ACount;
  ViewReader(S).SeqOfs := Ofs;
end;

function THugeDiff.BlockHead(S: THdSide; const B: THdBlock; ACount, AMaxLen: Integer): TArray<RawByteString>;
const
  cPeek = 1024 * 1024;
var
  P: PByte;
  Av, At, E, N: NativeInt;
  I, Eol: Integer;
begin
  Result := nil;
  P := ViewReader(S).Need(B.Ofs[S], Max(cPeek, AMaxLen), Av);
  if P = nil then Exit;
  Av := Min(Int64(Min(Av, NativeInt(Max(cPeek, AMaxLen)))), B.Len[S]);
  At := 0;
  for I := 0 to Min(Int64(ACount), B.Count[S]) - 1 do
  begin
    if At >= Av then Break;
    E := LineEnd(P + At, Av - At, FInfo[S]);
    if E < 0 then N := Av - At else N := StripEol(P + At, E, FInfo[S], Eol);
    N := Min(N, NativeInt(AMaxLen));
    Dec(N, N mod FInfo[S].UnitLen);
    { Cortada: nao deixar metade de um caractere UTF-8. }
    if (FInfo[S].UnitLen = 1) and (At + N < Av) and IsUtf8Encoding(FInfo[S].Enc) then
      while (N > 0) and (P[At + N] and $C0 = $80) do Dec(N);
    SetLength(Result, I + 1);
    SetString(Result[I], PAnsiChar(P + At), N);
    if E < 0 then Break;
    Inc(At, E);
  end;
end;

function THugeDiff.DecodeText(S: THdSide; const ARaw: RawByteString): string;
var
  I: Integer;
  P: PByte;
  Q: PWord;
begin
  { So' ASCII, o caso comum: basta alargar cada byte. }
  if (FInfo[S].UnitLen = 1) and ((FInfo[S].Enc = 'ANSI') or StartsStr('UTF-8', FInfo[S].Enc)) and
    not HasHighBytes(PByte(PAnsiChar(ARaw)), Length(ARaw)) then
  begin
    SetLength(Result, Length(ARaw));
    P := PByte(PAnsiChar(ARaw));
    Q := PWord(PChar(Result));
    for I := 0 to Length(ARaw) - 1 do Q[I] := P[I];
    Exit;
  end;
  Result := FileBytesToUnicodeText(AnsiString(ARaw), FInfo[S].Enc);
end;

function THugeDiff.EditText(AIndex: Integer): RawByteString;
var
  Eol: Integer;
  N: NativeInt;
begin
  Result := FTexts[AIndex - 1];
  { O lado nao importa: a quebra foi gravada com a do proprio arquivo. }
  N := StripEol(PByte(PAnsiChar(Result)), Length(Result), FInfo[hdLeft], Eol);
  if Eol = 0 then
    N := StripEol(PByte(PAnsiChar(Result)), Length(Result), FInfo[hdRight], Eol);
  SetLength(Result, N);
end;

function THugeDiff.FindText(S: THdSide; const AText: string; ACase: Boolean;
  const ALine: Int64; ADown: Boolean; out AFound: Int64; const AStop: THdStop; AWrap: Boolean;
  const AProgress: THdProgress): Boolean;
const
  cReportBytes = 16 * 1024 * 1024;
  cBackPiece = 64 * 1024;
  cMaxFixed = 256;
var
  Done, Seen: Int64;       { bytes ja' varridos; quanto disso ja' foi informado }
  Lo, Up: TArray<RawByteString>;
  R: THdReader;
  I, J, MaxLen: Integer;
  Most: NativeInt;         { maior tamanho em bytes de uma ocorrencia }
  { Inicio do texto em que a posicao de cada byte e' certa, em maiuscula ou minuscula. }
  Fixed: Integer;
  FixLo, FixUp: array[0..cMaxFixed - 1] of Byte;
  Pair: THdPair;
  First: Integer;          { posicao do primeiro byte do par }
  UnitLen, Bom: Integer;
  EndLn, EndOfs, From, Hit: Int64;

  { Ocorrencia em P: tamanho em bytes, ou 0. }
  function MatchAt(P: PByte; N: NativeInt): NativeInt;
  var
    K: Integer;
  begin
    Result := 0;
    for K := 0 to High(Lo) do
      if (Result + Length(Lo[K]) <= N) and CompareMem(P + Result, PAnsiChar(Lo[K]), Length(Lo[K])) then
        Inc(Result, Length(Lo[K]))
      else if (Result + Length(Up[K]) <= N) and CompareMem(P + Result, PAnsiChar(Up[K]), Length(Up[K])) then
        Inc(Result, Length(Up[K]))
      else
        Exit(0);
    { Uma ocorrencia nao passa de uma linha para outra (a quebra pode ser o fim dela). }
    if LineEnd(P, Result - UnitLen, FInfo[S]) >= 0 then Result := 0;
  end;

  { Conferencia rapida dos bytes de posicao certa, do fim para o comeco: textos que comecam
    igual em toda linha costumam diferir no fim. }
  function FixedAt(P: PByte): Boolean;
  var
    K: Integer;
    B: Byte;
  begin
    K := Fixed - 1;
    while K >= 0 do
    begin
      B := P[K];
      if (B <> FixLo[K]) and (B <> FixUp[K]) then Exit(False);
      Dec(K);
    end;
    Result := True;
  end;

  { Os dois bytes do texto mais raros neste trecho do arquivo. }
  procedure ChoosePair(P: PByte; N: NativeInt);
  var
    Freq: array[Byte] of Integer;
    A, Step: NativeInt;
    K, B1, B2, F1, F2, F: Integer;
  begin
    FillChar(Freq, SizeOf(Freq), 0);
    Step := Max(NativeInt(1), N div 16384);
    if Step > 1 then Step := Step or 1;
    A := 0;
    while A < N do
    begin
      Inc(Freq[P[A]]);
      Inc(A, Step);
    end;
    B1 := 0;
    B2 := 0;
    F1 := MaxInt;
    F2 := MaxInt;
    for K := 0 to Fixed - 1 do
    begin
      F := Freq[FixLo[K]];
      if FixUp[K] <> FixLo[K] then Inc(F, Freq[FixUp[K]]);
      if F < F1 then
      begin
        B2 := B1;
        F2 := F1;
        B1 := K;
        F1 := F;
      end
      else if F < F2 then
      begin
        B2 := K;
        F2 := F;
      end;
    end;
    First := B1;
    FillChar(Pair.Lo1, 16, FixLo[B1]);
    FillChar(Pair.Up1, 16, FixUp[B1]);
    FillChar(Pair.Lo2, 16, FixLo[B2]);
    FillChar(Pair.Up2, 16, FixUp[B2]);
    Pair.Gap := B2 - B1;
  end;

  { Primeira (ou ultima) ocorrencia que comeca em [0, ACount) de P, ou -1. AOfs: posicao de P. }
  function InBlock(P: PByte; const AOfs: Int64; N, ACount: NativeInt; ALast: Boolean): NativeInt;
  var
    A, Stop: NativeInt;
  begin
    Result := -1;
    Stop := Min(ACount, N - Fixed + 1);
    A := 0;
    while A < Stop do
    begin
      Inc(A, ScanPair(P + A + First, Stop - A, @Pair));
      if A >= Stop then Break;
      if FixedAt(P + A) and ((AOfs + A - Bom) mod UnitLen = 0) and (MatchAt(P + A, N - A) > 0) then
      begin
        Result := A;
        if not ALast then Exit;
      end;
      Inc(A);
    end;
  end;

  procedure Report(ALen: NativeInt);
  begin
    Inc(Done, ALen);
    if Done - Seen < cReportBytes then Exit;
    Seen := Done;
    if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
    if Assigned(AProgress) then AProgress(Min(Done, EndOfs), EndOfs);
  end;

  { Primeira ocorrencia dentro de [AFrom, ATo), ou -1. }
  function Forwards(AFrom: Int64; const ATo: Int64): Int64;
  var
    P: PByte;
    Av, N, At: NativeInt;
  begin
    Result := -1;
    while AFrom < ATo do
    begin
      P := R.Need(AFrom, Min(Int64(Most), ATo - AFrom), Av);
      Av := Min(Int64(Av), ATo - AFrom);
      { So' os inicios em que a ocorrencia inteira ja' esta' na memoria. }
      N := Av;
      if AFrom + Av < ATo then N := Av - Most + 1;
      ChoosePair(P, Av);
      At := InBlock(P, AFrom, Av, N, False);
      if At >= 0 then Exit(AFrom + At);
      Inc(AFrom, N);
      Report(N);
    end;
  end;

  { Ultima ocorrencia dentro de [AFrom, ATo), ou -1. }
  function Backwards(const AFrom, ATo: Int64): Int64;
  var
    P: PByte;
    Av, N, A, At: NativeInt;
    Lim, Start: Int64;
  begin
    Result := -1;
    Lim := ATo;
    while Lim > AFrom do
    begin
      Start := Max(AFrom, Lim - Max(NativeInt(cBuf) - Most, NativeInt(cBuf) div 2));
      N := Lim - Start;
      P := R.Need(Start, Min(Int64(N) + Most, ATo - Start), Av);
      Av := Min(Int64(Av), ATo - Start);
      ChoosePair(P, Av);
      A := N;
      while A > 0 do
      begin
        A := Max(NativeInt(0), A - cBackPiece);
        At := InBlock(P + A, Start + A, Min(Av - A, NativeInt(cBackPiece) + Most),
          Min(N - A, NativeInt(cBackPiece)), True);
        if At >= 0 then Exit(Start + A + At);
      end;
      Lim := Start;
      Report(N);
    end;
  end;

  { Onde comeca a linha (ate' EndLn, que e' o fim do que foi comparado). }
  function OfsOf(const ALn: Int64): Int64;
  var
    Pt: THdPoint;
    P: PByte;
    Av, E: NativeInt;
  begin
    if ALn >= EndLn then Exit(EndOfs);
    if not FindPoint(S, ALn, Pt) then Exit(Bom);
    while (Pt.Line < ALn) and (Pt.Ofs < EndOfs) do
    begin
      P := R.Need(Pt.Ofs, 1, Av);
      E := LineEnd(P, Av, FInfo[S]);
      while (E < 0) and (Pt.Ofs + Av < FInfo[S].Size) do
      begin
        P := R.Need(Pt.Ofs, Av * 2, Av);
        E := LineEnd(P, Av, FInfo[S]);
      end;
      if E < 0 then E := Av;
      Inc(Pt.Ofs, E);
      Inc(Pt.Line);
    end;
    Result := Pt.Ofs;
  end;

  { So' depois de achar: conta as linhas desde o ponto conhecido mais proximo. }
  function LineOf(const AOfs: Int64): Int64;
  var
    A, B, M: Integer;
    Pt: THdPoint;
    P: PByte;
    Av, E: NativeInt;
  begin
    Pt.Line := 1;
    Pt.Ofs := Bom;
    Lock;
    try
      A := 0;
      B := FPointCount[S];
      while A < B do
      begin
        M := (A + B) div 2;
        if FPoints[S][M].Ofs <= AOfs then A := M + 1 else B := M;
      end;
      if A > 0 then Pt := FPoints[S][A - 1];
    finally
      Unlock;
    end;
    while Pt.Ofs < AOfs do
    begin
      P := R.Need(Pt.Ofs, UnitLen, Av);
      Av := Min(Int64(Av), AOfs - Pt.Ofs);
      if Av > UnitLen then Dec(Av, Av mod UnitLen);
      Inc(Pt.Line, CountTerms(P, Av, FInfo[S], E));
      Inc(Pt.Ofs, Av);
    end;
    Result := Pt.Line;
  end;

begin
  AFound := 0;
  Done := 0;
  Seen := 0;
  Result := False;
  if AText = '' then Exit;
  SetLength(Lo, Length(AText));
  SetLength(Up, Length(AText));
  MaxLen := 0;
  I := 0;
  while I < Length(AText) do
  begin
    { Par substituto fica junto na primeira posicao. }
    if (AText[I + 1] >= #$D800) and (AText[I + 1] <= #$DBFF) and (I + 2 <= Length(AText)) then
    begin
      Lo[MaxLen] := RawByteString(UnicodeTextToFileBytes(Copy(AText, I + 1, 2), FInfo[S].Enc));
      Up[MaxLen] := Lo[MaxLen];
      Inc(I);
    end
    else if ACase then
    begin
      Lo[MaxLen] := RawByteString(UnicodeTextToFileBytes(AText[I + 1], FInfo[S].Enc));
      Up[MaxLen] := Lo[MaxLen];
    end
    else
    begin
      Lo[MaxLen] := RawByteString(UnicodeTextToFileBytes(AnsiLowerCase(AText[I + 1]), FInfo[S].Enc));
      Up[MaxLen] := RawByteString(UnicodeTextToFileBytes(AnsiUpperCase(AText[I + 1]), FInfo[S].Enc));
    end;
    if (Lo[MaxLen] = '') or (Up[MaxLen] = '') or
       ((Lo[MaxLen] = '?') and (AText[I + 1] <> '?')) then Exit;
    if Up[MaxLen] = '?' then Up[MaxLen] := Lo[MaxLen];
    Inc(MaxLen);
    Inc(I);
  end;
  SetLength(Lo, MaxLen);
  SetLength(Up, MaxLen);
  UnitLen := FInfo[S].UnitLen;
  Bom := FInfo[S].Bom;
  Most := 0;
  for I := 0 to High(Lo) do Inc(Most, Max(Length(Lo[I]), Length(Up[I])));
  Fixed := 0;
  for I := 0 to High(Lo) do
  begin
    for J := 1 to Min(Length(Lo[I]), Length(Up[I])) do
      if Fixed < cMaxFixed then
      begin
        FixLo[Fixed] := Ord(Lo[I][J]);
        FixUp[Fixed] := Ord(Up[I][J]);
        Inc(Fixed);
      end;
    if Length(Lo[I]) <> Length(Up[I]) then Break;
  end;
  Lock;
  EndLn := FEndLine[S];
  EndOfs := FEndOfs[S];
  Unlock;
  R := THdReader.Create(FInfo[S].Path, FInfo[S].Size);
  try
    if ADown then
    begin
      if (ALine < 1) or (ALine > EndLn) then Exit;
      From := OfsOf(ALine);
      Hit := Forwards(From, EndOfs);
      if (Hit < 0) and AWrap then Hit := Forwards(Bom, From);
    end
    else
    begin
      From := OfsOf(ALine + 1);
      Hit := Backwards(Bom, From);
      if (Hit < 0) and AWrap then Hit := Backwards(From, EndOfs);
    end;
    if Hit >= 0 then AFound := LineOf(Hit);
  finally
    R.Free;
  end;
  Result := AFound > 0;
end;

{ --- decisoes -------------------------------------------------------------- }

function THugeDiff.Ready: Boolean;
begin
  Result := (State in [hsDone, hsStopped]) and not FNeedRecompare;
end;

procedure THugeDiff.PushUndo(U: THdUndo);
begin
  FUndo.Add(U);
  FRedo.Clear;
  FSaveRedo.Clear;
  if FUndo.Count > 500 then FUndo.Delete(0);
  Inc(FVersion);
end;

procedure THugeDiff.ReplaceBlocks(AFirst, ACount: Integer; const ANew: THdBlocks);
var
  Delta, I: Integer;
begin
  Delta := Length(ANew) - ACount;
  if Delta > 0 then
  begin
    if FCount + Delta > Length(FBlocks) then
      SetLength(FBlocks, FCount + Delta + Max(64, FCount div 8));
  end;
  if (Delta <> 0) and (FCount - AFirst - ACount > 0) then
    Move(FBlocks[AFirst + ACount], FBlocks[AFirst + ACount + Delta],
      NativeInt(FCount - AFirst - ACount) * SizeOf(THdBlock));
  Inc(FCount, Delta);
  for I := 0 to High(ANew) do
    FBlocks[AFirst + I] := ANew[I];
end;

function THugeDiff.SwapUndo(U: THdUndo): THdUndo;
var
  I: Integer;
begin
  Result := THdUndo.Create;
  Result.First := U.First;
  if Length(U.Takes) > 0 then
  begin
    SetLength(Result.Takes, Length(U.Takes));
    for I := 0 to High(U.Takes) do
    begin
      Result.Takes[I] := FBlocks[U.First + I].Take;
      FBlocks[U.First + I].Take := U.Takes[I];
    end;
  end
  else
  begin
    Result.CurCount := Length(U.Blocks);
    Result.Blocks := Copy(FBlocks, U.First, U.CurCount);
    ReplaceBlocks(U.First, U.CurCount, U.Blocks);
  end;
  Inc(FVersion);
end;

function THugeDiff.CanUndo: Boolean;
begin
  Result := FUndo.Count > 0;
end;

function THugeDiff.CanRedo: Boolean;
begin
  Result := FRedo.Count > 0;
end;

procedure THugeDiff.Undo;
begin
  if not CanUndo then Exit;
  Lock;
  try
    FRedo.Add(SwapUndo(FUndo.Last));
    FUndo.Delete(FUndo.Count - 1);
  finally
    Unlock;
  end;
end;

procedure THugeDiff.Redo;
begin
  if not CanRedo then Exit;
  Lock;
  try
    FUndo.Add(SwapUndo(FRedo.Last));
    FRedo.Delete(FRedo.Count - 1);
  finally
    Unlock;
  end;
end;

procedure THugeDiff.TakeBlocks(AFirst, ALast: Integer; ATake: THdTake);
var
  U: THdUndo;
  I: Integer;
begin
  if not Ready then Exit;
  Lock;
  try
    AFirst := Max(0, AFirst);
    ALast := Min(ALast, FCount - 1);
    if AFirst > ALast then Exit;
    U := THdUndo.Create;
    U.First := AFirst;
    SetLength(U.Takes, ALast - AFirst + 1);
    for I := AFirst to ALast do
    begin
      U.Takes[I - AFirst] := FBlocks[I].Take;
      { Em lote, linhas ignoradas pelas opcoes ficam como estao. }
      if (AFirst = ALast) or not FBlocks[I].Trivial then
        FBlocks[I].Take := ATake;
    end;
    PushUndo(U);
  finally
    Unlock;
  end;
end;

{ Divide o bloco: A = linhas [0, ARow), C = o resto. False se um dos dois ficaria vazio. }
function THugeDiff.SplitPoint(const B: THdBlock; ARow: Int64; out A, C: THdBlock): Boolean;
var
  S: THdSide;
  K, O: Int64;
begin
  Result := (ARow > 0) and (ARow < B.Rows);
  if not Result then Exit;
  A := B;
  C := B;
  for S := hdLeft to hdRight do
  begin
    K := Min(ARow, B.Count[S]);
    if K = B.Count[S] then
      O := B.Ofs[S] + B.Len[S]
    else if not LocateLine(S, B.Line[S] + K, O) then
      raise EHdError.Create('line not found');
    A.Count[S] := K;
    A.Len[S] := O - B.Ofs[S];
    C.Line[S] := B.Line[S] + K;
    C.Count[S] := B.Count[S] - K;
    C.Ofs[S] := O;
    C.Len[S] := B.Ofs[S] + B.Len[S] - O;
  end;
  if B.Moved > 0 then C.Moved := B.Moved + ARow;
  if B.Base > 0 then
  begin
    A.BaseCount := Min(ARow, B.BaseCount);
    C.Base := B.Base + A.BaseCount;
    C.BaseCount := B.BaseCount - A.BaseCount;
  end;
end;

{ Deixa as linhas pedidas em blocos so' delas. Os pontos usam Line = bloco, Ofs = linha. }
procedure THugeDiff.IsolateRows(const AFirst, ALast: THdPoint; out AFrom, ATo: Integer; U: THdUndo);
var
  N: THdBlocks;
  A, C, X: THdBlock;
  I, K: Integer;

  procedure Add(const B: THdBlock);
  begin
    SetLength(N, Length(N) + 1);
    N[High(N)] := B;
  end;

begin
  U.First := Integer(AFirst.Line);
  U.Blocks := Copy(FBlocks, U.First, Integer(ALast.Line) - U.First + 1);
  N := nil;
  K := 0;
  X := FBlocks[AFirst.Line];
  if SplitPoint(X, AFirst.Ofs, A, C) then
  begin
    Add(A);
    K := 1;
    X := C;
  end;
  if AFirst.Line = ALast.Line then
  begin
    if SplitPoint(X, ALast.Ofs - (FBlocks[AFirst.Line].Rows - X.Rows) + 1, A, C) then
    begin
      Add(A);
      ATo := High(N);
      Add(C);
    end
    else
    begin
      Add(X);
      ATo := High(N);
    end;
  end
  else
  begin
    Add(X);
    if ALast.Line - AFirst.Line > 1 then
    begin
      I := Length(N);
      SetLength(N, I + Integer(ALast.Line - AFirst.Line) - 1);
      for I := 0 to Integer(ALast.Line - AFirst.Line) - 2 do
        N[K + 1 + I] := FBlocks[AFirst.Line + 1 + I];
    end;
    if SplitPoint(FBlocks[ALast.Line], ALast.Ofs + 1, A, C) then
    begin
      Add(A);
      ATo := High(N);
      Add(C);
    end
    else
    begin
      Add(FBlocks[ALast.Line]);
      ATo := High(N);
    end;
  end;
  AFrom := U.First + K;
  Inc(ATo, U.First);
  U.CurCount := Length(N);
  ReplaceBlocks(U.First, Length(U.Blocks), N);
end;

procedure THugeDiff.TakeRows(AFirstBlock: Integer; const AFirstRow: Int64; ALastBlock: Integer;
  const ALastRow: Int64; ATake: THdTake);
var
  U: THdUndo;
  P, Q: THdPoint;
  I, A, B: Integer;
begin
  if not Ready then Exit;
  if (AFirstBlock < 0) or (ALastBlock >= FCount) or (AFirstBlock > ALastBlock) then Exit;
  if (AFirstRow <= 0) and (ALastRow >= FBlocks[ALastBlock].Rows - 1) then
  begin
    TakeBlocks(AFirstBlock, ALastBlock, ATake);
    Exit;
  end;
  P.Line := AFirstBlock;
  P.Ofs := AFirstRow;
  Q.Line := ALastBlock;
  Q.Ofs := ALastRow;
  Lock;
  try
    U := THdUndo.Create;
    try
      IsolateRows(P, Q, A, B, U);
    except
      U.Free;
      raise;
    end;
    for I := A to B do
      FBlocks[I].Take := ATake;
    PushUndo(U);
  finally
    Unlock;
  end;
end;

{ Bytes da linha editada, com a quebra que a linha ja' tinha (ou a do arquivo). }
function THugeDiff.EditLineOf(const AText: string; S: THdSide;
  const AOldRaw: RawByteString): RawByteString;
var
  Eol: Integer;
  N: NativeInt;
begin
  Result := RawByteString(UnicodeTextToFileBytes(AText, FInfo[S].Enc));
  N := StripEol(PByte(PAnsiChar(AOldRaw)), Length(AOldRaw), FInfo[S], Eol);
  if (Eol = 0) and (AOldRaw = '') then
    Result := Result + FInfo[S].Eol
  else
    Result := Result + Copy(AOldRaw, N + 1, MaxInt);
end;

{ Um bloco novo de uma linha igual dos dois lados, e a posicao dele. Chamar com Lock. }
function THugeDiff.EqualBlock(const ALeftLine, ARightLine: Int64; out X: THdBlock;
  out APos: Integer): Boolean;
var
  Q: THdSide;
  O: Int64;
  B, I: Integer;
begin
  X := Default(THdBlock);
  X.Line[hdLeft] := ALeftLine;
  X.Line[hdRight] := ARightLine;
  for Q := hdLeft to hdRight do
  begin
    X.Count[Q] := 1;
    if not LocateLine(Q, X.Line[Q], X.Ofs[Q]) or not LocateLine(Q, X.Line[Q] + 1, O) or
       (O <= X.Ofs[Q]) then Exit(False);
    X.Len[Q] := O - X.Ofs[Q];
  end;
  APos := 0;
  B := FCount;
  while APos < B do
  begin
    I := (APos + B) div 2;
    if FBlocks[I].Line[hdLeft] + FBlocks[I].Line[hdRight] <= ALeftLine + ARightLine then
      APos := I + 1
    else
      B := I;
  end;
  Result := True;
end;

function THugeDiff.EditLine(S: THdSide; ABlock: Integer; const ARow: Int64;
  const ALeftLine, ARightLine: Int64; const AText: string): Boolean;
var
  U: THdUndo;
  P: THdPoint;
  A, B: Integer;
  X: THdBlock;
  Old: RawByteString;
  Av: NativeInt;
  Ptr: PByte;
  N: THdBlocks;
begin
  Result := False;
  if not Ready then Exit;
  { Uma quebra colada viraria mais de uma linha e a contagem deixaria de valer. }
  if (Pos(#10, AText) > 0) or (Pos(#13, AText) > 0) then Exit;
  Lock;
  try
    U := THdUndo.Create;
    try
      if ABlock >= 0 then
      begin
        P.Line := ABlock;
        P.Ofs := ARow;
        IsolateRows(P, P, A, B, U);
      end
      else
      begin
        if not EqualBlock(ALeftLine, ARightLine, X, A) then
        begin
          FreeAndNil(U);
          Exit;
        end;
        U.First := A;
        U.CurCount := 1;
        SetLength(N, 1);
        N[0] := X;
        ReplaceBlocks(A, 0, N);
      end;
      if FBlocks[A].Count[S] <> 1 then
      begin
        { Linha que so' existe do outro lado: nada para editar. }
        SwapUndo(U).Free;
        FreeAndNil(U);
        Exit;
      end;
      Ptr := ViewReader(S).Need(FBlocks[A].Ofs[S], FBlocks[A].Len[S], Av);
      SetString(Old, PAnsiChar(Ptr), FBlocks[A].Len[S]);
      FTexts.Add(EditLineOf(AText, S, Old));
      FBlocks[A].Edit[S] := FTexts.Count;
      { A linha editada passa a valer: uma copia anterior por cima dela deixaria de aparecer. }
      FBlocks[A].Take := htNone;
      FBlocks[A].Trivial := False;
      PushUndo(U);
      U := nil;
      Result := True;
    except
      U.Free;
      raise;
    end;
  finally
    Unlock;
  end;
end;

{ Conteudo que o lado S vai receber. False: fica como esta'. }
function THugeDiff.SourceOf(const B: THdBlock; S: THdSide; out ASrc: THdSide;
  out AEdit: Integer): Boolean;
begin
  Result := False;
  ASrc := S;
  AEdit := 0;
  if (B.Take <> htNone) and (B.Take <> HdTakeOf(S)) then
  begin
    ASrc := HdOther(S);
    AEdit := B.Edit[ASrc];
    Result := True;
  end
  else if B.Edit[S] <> 0 then
  begin
    AEdit := B.Edit[S];
    Result := True;
  end;
end;

function THugeDiff.PendingCount(S: THdSide): Integer;
var
  I, E: Integer;
  Q, W: THdSide;
begin
  Lock;
  try
    { Toda decisao muda a versao; blocos novos da comparacao nascem sem decisao. }
    if FPendVer <> FVersion then
    begin
      for W := hdLeft to hdRight do
      begin
        FPend[W] := 0;
        for I := 0 to FCount - 1 do
          if SourceOf(FBlocks[I], W, Q, E) then Inc(FPend[W]);
      end;
      FPendVer := FVersion;
    end;
    Result := FPend[S];
  finally
    Unlock;
  end;
end;

procedure THugeDiff.SwapSides;
var
  I: Integer;
  F: THdFileInfo;
  Pt: TArray<THdPoint>;
  N: Integer;
  V: Int64;

  procedure Sw(var A, B: Int64);
  var
    T: Int64;
  begin
    T := A;
    A := B;
    B := T;
  end;

begin
  if State = hsRunning then Exit;
  Lock;
  try
    CloseViews;
    SnapDrop(False);
    FUndo.Clear;
    FRedo.Clear;
    F := FInfo[hdLeft];
    FInfo[hdLeft] := FInfo[hdRight];
    FInfo[hdRight] := F;
    Pt := FPoints[hdLeft];
    FPoints[hdLeft] := FPoints[hdRight];
    FPoints[hdRight] := Pt;
    N := FPointCount[hdLeft];
    FPointCount[hdLeft] := FPointCount[hdRight];
    FPointCount[hdRight] := N;
    Sw(FEndLine[hdLeft], FEndLine[hdRight]);
    Sw(FEndOfs[hdLeft], FEndOfs[hdRight]);
    for I := 0 to FCount - 1 do
    begin
      Sw(FBlocks[I].Line[hdLeft], FBlocks[I].Line[hdRight]);
      Sw(FBlocks[I].Count[hdLeft], FBlocks[I].Count[hdRight]);
      Sw(FBlocks[I].Ofs[hdLeft], FBlocks[I].Ofs[hdRight]);
      Sw(FBlocks[I].Len[hdLeft], FBlocks[I].Len[hdRight]);
      V := FBlocks[I].Edit[hdLeft];
      FBlocks[I].Edit[hdLeft] := FBlocks[I].Edit[hdRight];
      FBlocks[I].Edit[hdRight] := Integer(V);
      case FBlocks[I].Take of
        htLeft: FBlocks[I].Take := htRight;
        htRight: FBlocks[I].Take := htLeft;
      end;
    end;
    Inc(FVersion);
  finally
    Unlock;
  end;
end;

{ --- tipos, movidos, regras e terceiro arquivo ------------------------------ }

function THugeDiff.KindCounts: THdKindCounts;
begin
  Lock;
  try
    if FKindVer <> FVersion then
    begin
      FillChar(FKinds, SizeOf(FKinds), 0);
      FKindDone := 0;
      FKindVer := FVersion;
    end;
    { O ultimo bloco ainda pode crescer e mudar de tipo: conta por fora. }
    while FKindDone < FCount - 1 do
    begin
      Inc(FKinds[FBlocks[FKindDone].Kind]);
      Inc(FKindDone);
    end;
    Result := FKinds;
    if FCount > 0 then Inc(Result[FBlocks[FCount - 1].Kind]);
  finally
    Unlock;
  end;
end;

{ Bloco removido de um lugar e inserido igual em outro. So' pares sem duvida: o mesmo texto uma
  vez so' de cada lado. Um limite de leitura mantem o custo pequeno em arquivos enormes. }
procedure THugeDiff.FindMoved;
const
  cMaxBlock = 4 * 1024 * 1024;
  cBudget = Int64(512) * 1024 * 1024;
  cMinText = 4;
type
  TSpot = record
    Idx: array[THdSide] of Integer;   { -1 nenhum, -2 repetido }
  end;
var
  R: array[THdSide] of THdReader;
  Map: TDictionary<UInt64, TSpot>;
  Sp: TSpot;
  I: Integer;
  S, O: THdSide;
  Left: Int64;
  H: UInt64;
  Any: Boolean;
  Pair: TPair<UInt64, TSpot>;

  function BlockHash(Q: THdSide; const B: THdBlock; out AHash: UInt64): Boolean;
  var
    P: PByte;
    Av, At, E, N, K: NativeInt;
    Eol: Integer;
    Sk: Boolean;
    Text: Integer;
  begin
    P := R[Q].Need(B.Ofs[Q], B.Len[Q], Av);
    AHash := UInt64(B.Count[Q]);
    At := 0;
    Text := 0;
    while At < B.Len[Q] do
    begin
      E := LineEnd(P + At, B.Len[Q] - At, FInfo[Q]);
      if E < 0 then E := B.Len[Q] - At;
      if Text < cMinText then
      begin
        N := StripEol(P + At, E, FInfo[Q], Eol);
        for K := 0 to N - 1 do
          if not (P[At + K] in [0, 9, 32]) then Inc(Text);
      end;
      AHash := (AHash xor HashLine(Q, P + At, E, Sk)) * UInt64($9E3779B97F4A7C15);
      AHash := AHash xor (AHash shr 31);
      Inc(At, E);
    end;
    { Linhas em branco ou so' com uma chave estao em todo lugar. }
    Result := Text >= cMinText;
  end;

begin
  Any := False;
  for I := 0 to FCount - 1 do
    if FBlocks[I].Moved <> 0 then
    begin
      Any := True;
      FBlocks[I].Moved := 0;
    end;
  Left := cBudget;
  R[hdLeft] := nil;
  R[hdRight] := nil;
  Map := TDictionary<UInt64, TSpot>.Create;
  try
    if not FGrouped then
      for I := 0 to FCount - 1 do
      begin
        if I and 255 = 0 then CheckStop;
        with FBlocks[I] do
        begin
          if Trivial or Pending or ((Count[hdLeft] > 0) = (Count[hdRight] > 0)) then Continue;
          if Count[hdLeft] > 0 then S := hdLeft else S := hdRight;
          if Len[S] > cMaxBlock then Continue;
          Dec(Left, Len[S]);
        end;
        if Left < 0 then Break;
        if R[S] = nil then R[S] := THdReader.Create(FInfo[S].Path, FInfo[S].Size);
        if not BlockHash(S, FBlocks[I], H) then Continue;
        if not Map.TryGetValue(H, Sp) then
        begin
          Sp.Idx[hdLeft] := -1;
          Sp.Idx[hdRight] := -1;
        end;
        if Sp.Idx[S] = -1 then Sp.Idx[S] := I else Sp.Idx[S] := -2;
        Map.AddOrSetValue(H, Sp);
      end;
    Lock;
    try
      for Pair in Map do
        if (Pair.Value.Idx[hdLeft] >= 0) and (Pair.Value.Idx[hdRight] >= 0) then
        begin
          for S := hdLeft to hdRight do
          begin
            O := HdOther(S);
            FBlocks[Pair.Value.Idx[S]].Moved := FBlocks[Pair.Value.Idx[O]].Line[O];
          end;
          Any := True;
        end;
      if Any then Inc(FVersion);
    finally
      Unlock;
    end;
  finally
    Map.Free;
    R[hdLeft].Free;
    R[hdRight].Free;
  end;
end;

{ So' informa: se for interrompido ou nao der para ler, a comparacao (ou a gravacao) ja' vale. }
procedure THugeDiff.MarkMoved;
begin
  try
    FindMoved;
  except
    on EHdError do ;
    on EOSError do ;
  end;
end;

{ Decisoes em blocos quaisquer (AIdx crescente), com um unico desfazer. Chamar com Lock. }
procedure THugeDiff.ApplyTakes(const AIdx: TArray<Integer>; const ATakes: TArray<THdTake>);
var
  U: THdUndo;
  I: Integer;
begin
  if Length(AIdx) = 0 then Exit;
  U := THdUndo.Create;
  U.First := AIdx[0];
  SetLength(U.Takes, AIdx[High(AIdx)] - AIdx[0] + 1);
  for I := 0 to High(U.Takes) do U.Takes[I] := FBlocks[U.First + I].Take;
  for I := 0 to High(AIdx) do FBlocks[AIdx[I]].Take := ATakes[I];
  PushUndo(U);
end;

function THugeDiff.FindMarks(const ARule: THdMergeRule; const AStop: THdStop;
  const AProgress: THdProgress; out ARows: Int64): THdMarks;
const
  cPage = 1000;
  cMaxText = 1024 * 1024;
var
  Rx: TRegEx;
  I, N, K: Integer;
  B: THdBlock;
  Row, From: Int64;
  T: array[THdSide] of TArray<RawByteString>;
  S: THdSide;
  Hit, All: Boolean;
  Find: string;
  Tick: Cardinal;
  { Texto procurado so' ASCII: procura direto nos bytes das linhas so' ASCII. }
  Ascii: Boolean;
  FLo, FUp: RawByteString;
  Done, Total: Int64;

  function TimeUp: Boolean;
  begin
    if (MarksMaxMs > 0) and (GetTickCount - Tick > MarksMaxMs) then MarksCut := True;
    Result := MarksCut;
  end;

  procedure Close(const ALast: Int64);
  begin
    if From < 0 then Exit;
    if N >= Length(Result) then SetLength(Result, Max(64, N * 2));
    Result[N].Block := I;
    Result[N].First := From;
    Result[N].Last := ALast;
    Inc(N);
    Inc(ARows, ALast - From + 1);
    From := -1;
  end;

  function HasText(P: PByte; N: NativeInt): Boolean;
  var
    A, B: Byte;
    I, J, M: NativeInt;
  begin
    M := Length(FLo);
    A := Ord(FLo[1]);
    B := Ord(FUp[1]);
    for I := 0 to N - M do
      if (P[I] = A) or (P[I] = B) then
      begin
        J := 1;
        while (J < M) and ((P[I + J] = Ord(FLo[J + 1])) or (P[I + J] = Ord(FUp[J + 1]))) do Inc(J);
        if J >= M then Exit(True);
      end;
    Result := False;
  end;

  function Match(Q: THdSide): Boolean;
  var
    X: string;
  begin
    if K >= Length(T[Q]) then Exit(False);
    if not ARule.Regex and (FInfo[Q].UnitLen = 1) and
      not HasHighBytes(PByte(PAnsiChar(T[Q][K])), Length(T[Q][K])) then
      Exit(Ascii and HasText(PByte(PAnsiChar(T[Q][K])), Length(T[Q][K])));
    X := DecodeText(Q, T[Q][K]);
    if ARule.Regex then Exit(Rx.IsMatch(X));
    if not ARule.CaseSensitive then X := AnsiLowerCase(X);
    Result := Pos(Find, X) > 0;
  end;

begin
  Result := nil;
  ARows := 0;
  N := 0;
  if not Ready then Exit;
  Tick := GetTickCount;
  MarksCut := False;
  All := ARule.Text = '';
  Find := ARule.Text;
  if ARule.Regex then
  begin
    if ARule.CaseSensitive then Rx := TRegEx.Create(Find, [roCompiled])
    else Rx := TRegEx.Create(Find, [roCompiled, roIgnoreCase]);
  end
  else if not ARule.CaseSensitive then Find := AnsiLowerCase(Find);
  Ascii := True;
  for K := 1 to Length(Find) do Ascii := Ascii and (Find[K] < #128);
  if Ascii then
  begin
    FLo := RawByteString(Find);
    FUp := FLo;
    if not ARule.CaseSensitive then FUp := RawByteString(UpperCase(Find));
  end;
  { Em bytes: um unico bloco pode ter varios GB. }
  Done := 0;
  Total := 0;
  if not All then
    for I := 0 to FCount - 1 do
      for S := hdLeft to hdRight do
        if ARule.Where in [0, 1 + Ord(S)] then Inc(Total, FBlocks[I].Len[S]);
  for I := 0 to FCount - 1 do
  begin
    if I and 63 = 0 then
    begin
      if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
      if Assigned(AProgress) then
        if All then AProgress(I, FCount) else AProgress(Min(Done, Total), Total);
    end;
    if I > 0 then
      for S := hdLeft to hdRight do
        if ARule.Where in [0, 1 + Ord(S)] then Inc(Done, FBlocks[I - 1].Len[S]);
    if TimeUp then Break;
    B := FBlocks[I];
    if not (B.Kind in ARule.Kinds) or B.Pending then Continue;
    From := -1;
    if All then
    begin
      From := 0;
      Close(B.Rows - 1);
      Continue;
    end;
    Row := 0;
    while Row < B.Rows do
    begin
      if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
      for S := hdLeft to hdRight do
      begin
        T[S] := nil;
        if (ARule.Where in [0, 1 + Ord(S)]) and (Row < B.Count[S]) then
          T[S] := ReadLines(S, B.Line[S] + Row, Min(B.Count[S] - Row, Int64(cPage)), cMaxText);
      end;
      if (Row > 0) and Assigned(AProgress) then
        AProgress(Min(Done + Trunc((B.Len[hdLeft] * IfThen(ARule.Where <> 2, 1, 0) +
          B.Len[hdRight] * IfThen(ARule.Where <> 1, 1, 0)) * (Row / B.Rows)), Total), Total);
      for K := 0 to Min(B.Rows - Row, Int64(cPage)) - 1 do
      begin
        Hit := Match(hdLeft) or Match(hdRight);
        if Hit and (From < 0) then From := Row + K
        else if not Hit then Close(Row + K - 1);
      end;
      Inc(Row, cPage);
      if TimeUp then Break;
    end;
    Close(Min(Row, B.Rows) - 1);
  end;
  SetLength(Result, N);
  if Assigned(AProgress) then
    if All then AProgress(FCount, FCount) else AProgress(Total, Total);
end;

procedure THugeDiff.TakeMarks(const AMarks: THdMarks; ATake: THdTake);
var
  Idx: TArray<Integer>;
  Takes: TArray<THdTake>;
  I, J, M, N: Integer;
  Whole: Boolean;
  New: THdBlocks;
  X, A, C: THdBlock;
  Base: Int64;
  U: THdUndo;

  procedure Add(const B: THdBlock);
  begin
    if N >= Length(New) then SetLength(New, Max(64, N + N div 2));
    New[N] := B;
    Inc(N);
  end;

begin
  if not Ready or (Length(AMarks) = 0) then Exit;
  Whole := True;
  for I := 0 to High(AMarks) do
    Whole := Whole and (AMarks[I].First = 0) and
      (AMarks[I].Last = FBlocks[AMarks[I].Block].Rows - 1);
  Lock;
  try
    if Whole then
    begin
      SetLength(Idx, Length(AMarks));
      SetLength(Takes, Length(AMarks));
      for I := 0 to High(AMarks) do
      begin
        Idx[I] := AMarks[I].Block;
        Takes[I] := ATake;
      end;
      ApplyTakes(Idx, Takes);
      Exit;
    end;
    { Alguns blocos sao divididos: refaz o trecho entre o primeiro e o ultimo. }
    N := 0;
    M := 0;
    for J := AMarks[0].Block to AMarks[High(AMarks)].Block do
    begin
      X := FBlocks[J];
      Base := 0;
      while (M < Length(AMarks)) and (AMarks[M].Block = J) do
      begin
        if SplitPoint(X, AMarks[M].First - Base, A, C) then
        begin
          Add(A);
          X := C;
          Base := AMarks[M].First;
        end;
        if SplitPoint(X, AMarks[M].Last - Base + 1, A, C) then
        begin
          A.Take := ATake;
          Add(A);
          X := C;
          Base := AMarks[M].Last + 1;
        end
        else
          X.Take := ATake;
        Inc(M);
      end;
      Add(X);
    end;
    SetLength(New, N);
    U := THdUndo.Create;
    U.First := AMarks[0].Block;
    U.CurCount := N;
    U.Blocks := Copy(FBlocks, U.First, AMarks[High(AMarks)].Block - U.First + 1);
    ReplaceBlocks(U.First, Length(U.Blocks), New);
    PushUndo(U);
  finally
    Unlock;
  end;
end;

function THugeDiff.HasBase: Boolean;
begin
  Result := Assigned(FBase);
end;

function THugeDiff.BasePath: string;
begin
  if Assigned(FBase) then Result := FBase.FInfo[hdLeft].Path else Result := '';
end;

function THugeDiff.BaseText(const ALine: Int64; AMaxLen: Integer): string;
var
  T: TArray<RawByteString>;
begin
  Result := '';
  if not Assigned(FBase) or (ALine < 1) then Exit;
  T := FBase.ReadLines(hdLeft, ALine, 1, AMaxLen);
  if Length(T) > 0 then Result := FBase.DecodeText(hdLeft, T[0]);
end;

type
  { Linha de um lado -> linha da base, para linhas crescentes. }
  THdWalker = record
    D: THugeDiff;
    I: Integer;
    { Primeiro bloco que termina depois da linha; ABase: linha igual na base, ou -1. }
    function Go(const ALine: Int64; out ABase: Int64): Integer;
  end;

function THdWalker.Go(const ALine: Int64; out ABase: Int64): Integer;
begin
  { Blocos vizinhos: a linha antes deste ja' ficou para tras. }
  while (I > 0) and (D.FBlocks[I - 1].Line[hdRight] + D.FBlocks[I - 1].Count[hdRight] > ALine) do
    Dec(I);
  while (I < D.FCount) and (D.FBlocks[I].Line[hdRight] + D.FBlocks[I].Count[hdRight] <= ALine) do
    Inc(I);
  if (I < D.FCount) and (D.FBlocks[I].Line[hdRight] <= ALine) then ABase := -1
  else if I = 0 then ABase := ALine
  else
    with D.FBlocks[I - 1] do
      ABase := ALine - Line[hdRight] - Count[hdRight] + Line[hdLeft] + Count[hdLeft];
  Result := I;
end;

{ Um trecho e' de um lado so' quando as linhas iguais logo antes e logo depois dele caem nas
  mesmas linhas da base pelos dois caminhos. Sem essa certeza, e' conflito. }
function THugeDiff.Merge3(const ABase: string; const AStop: THdStop;
  const AProgress: THdProgress): Integer;
var
  D: array[THdSide] of THugeDiff;
  W: array[THdSide] of THdWalker;
  S: THdSide;
  I, N, A, B: Integer;
  P, E: array[THdSide] of Int64;
  Changed: array[THdSide] of Boolean;
  Idx: TArray<Integer>;
  Takes: TArray<THdTake>;
  Busy: Boolean;
begin
  Result := 0;
  if State <> hsDone then raise EHdError.Create('compare first');
  D[hdLeft] := nil;
  D[hdRight] := nil;
  try
    for S := hdLeft to hdRight do
    begin
      D[S] := THugeDiff.Create;
      D[S].MaxBlocks := MaxBlocks;
      D[S].Start(ABase, FInfo[S].Path, FOpt);
    end;
    repeat
      Busy := (D[hdLeft].State = hsRunning) or (D[hdRight].State = hsRunning);
      if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
      if Assigned(AProgress) then
        AProgress(D[hdLeft].BytesDone + D[hdRight].BytesDone,
          D[hdLeft].BytesTotal + D[hdRight].BytesTotal);
      if Busy then Sleep(20);
    until not Busy;
    for S := hdLeft to hdRight do
    begin
      D[S].WaitDone;
      if D[S].State <> hsDone then
        if D[S].Error = '*changed*' then raise EHdChanged.Create('file changed')
        else if D[S].Error = '*longline*' then raise EHdLineTooLong.Create('line too long')
        else raise EHdError.Create(D[S].Error);
      W[S].D := D[S];
      W[S].I := 0;
    end;
    N := 0;
    Lock;
    try
      for I := 0 to FCount - 1 do
      begin
        FBlocks[I].Conflict := False;
        FBlocks[I].Base := 0;
        FBlocks[I].BaseCount := 0;
        for S := hdLeft to hdRight do
        begin
          A := W[S].Go(FBlocks[I].Line[S] - 1, P[S]);
          B := W[S].Go(FBlocks[I].Line[S] + FBlocks[I].Count[S], E[S]);
          Changed[S] := A <> B;
        end;
        if FBlocks[I].Trivial or FBlocks[I].Pending then Continue;
        if (P[hdLeft] < 0) or (E[hdLeft] < 0) or (P[hdLeft] <> P[hdRight]) or
           (E[hdLeft] <> E[hdRight]) or D[hdLeft].Grouped or D[hdRight].Grouped then
        begin
          FBlocks[I].Conflict := True;
          Continue;
        end;
        FBlocks[I].Base := P[hdLeft] + 1;
        FBlocks[I].BaseCount := E[hdLeft] - P[hdLeft] - 1;
        if Changed[hdLeft] = Changed[hdRight] then
        begin
          FBlocks[I].Conflict := True;
          Continue;
        end;
        if N >= Length(Idx) then
        begin
          SetLength(Idx, Max(64, N * 2));
          SetLength(Takes, Length(Idx));
        end;
        Idx[N] := I;
        if Changed[hdLeft] then Takes[N] := htLeft else Takes[N] := htRight;
        Inc(N);
      end;
      SetLength(Idx, N);
      SetLength(Takes, N);
      ApplyTakes(Idx, Takes);
      Inc(FVersion);
      SnapDrop(False);
      FBase.Free;
      FBase := D[hdLeft];
      D[hdLeft] := nil;
    finally
      Unlock;
    end;
    Result := N;
  finally
    D[hdLeft].Free;
    D[hdRight].Free;
  end;
end;

{ --- gravacao -------------------------------------------------------------- }

procedure THugeDiff.RawRange(S: THdSide; const AOfs, ALen: Int64; const ASink: THdSink);
var
  R: THdReader;
  P: PByte;
  Av: NativeInt;
  O, E: Int64;
begin
  if ALen <= 0 then Exit;
  R := ViewReader(S);
  O := AOfs;
  E := AOfs + ALen;
  while O < E do
  begin
    P := R.Need(O, 1, Av);
    Av := Min(Int64(Av), E - O);
    ASink(P, Av);
    Inc(O, Av);
  end;
end;

{ Linhas inteiras de ASrc para a codificacao e a quebra de ADst. }
procedure THugeDiff.ConvertTo(ASrc, ADst: THdSide; AData: RawByteString; const ASink: THdSink;
  var ALossy: Int64);
var
  At, E, N: NativeInt;
  Eol: Integer;
  P: PByte;
  Raw, Dst: RawByteString;
  Txt: string;
  Same: Boolean;
begin
  P := PByte(PAnsiChar(AData));
  Same := SameTextEncodingFamily(FInfo[ASrc].Enc, FInfo[ADst].Enc);
  At := 0;
  while At < Length(AData) do
  begin
    E := LineEnd(P + At, Length(AData) - At, FInfo[ASrc]);
    if E < 0 then E := Length(AData) - At;
    N := StripEol(P + At, E, FInfo[ASrc], Eol);
    SetString(Raw, PAnsiChar(P + At), N);
    if Same then
      Dst := Raw
    else
    begin
      Txt := FileBytesToUnicodeText(AnsiString(Raw), FInfo[ASrc].Enc);
      Dst := RawByteString(UnicodeTextToFileBytes(Txt, FInfo[ADst].Enc));
      if FileBytesToUnicodeText(AnsiString(Dst), FInfo[ADst].Enc) <> Txt then Inc(ALossy);
    end;
    if Eol > 0 then
      if FOpt.IgnoreEol or not Same then
        Dst := Dst + FInfo[ADst].Eol
      else
      begin
        SetString(Raw, PAnsiChar(P + At + N), E - N);
        Dst := Dst + Raw;
      end;
    if Dst <> '' then ASink(PByte(PAnsiChar(Dst)), Length(Dst));
    Inc(At, E);
  end;
end;

type
  { A comparacao como estava antes de gravar, com as decisoes ainda por desfazer. }
  THdSnap = class
    Blocks: THdBlocks;
    Count: Integer;
    Points: array[THdSide] of TArray<THdPoint>;
    PointCount: array[THdSide] of Integer;
    EndLine, EndOfs: THdBoth;
    DiffTotal, DiffLines: Int64;
    Need: Boolean;             { NeedRecompare }
    Undo, Redo: TObjectList<THdUndo>;
    destructor Destroy; override;
  end;

  { Uma gravacao que pode voltar: pelo arquivo guardado (Kept) ou pelos bytes trocados (Ranges). }
  THdSaved = class
    Path, Bak: string;
    Kept: TKeptFile;
    Ranges: TFastByteRanges;
    Terms: Int64;
    Journal: TArray<string>;
    Snap: THdSnap;
    destructor Destroy; override;
  end;

destructor THdSnap.Destroy;
begin
  Undo.Free;
  Redo.Free;
  inherited;
end;

destructor THdSaved.Destroy;
begin
  Snap.Free;
  Kept.Free;
  inherited;
end;

{ Historico: os passos que voltam ao arquivo anterior, na ordem inversa. }
function ReverseJournal(const A: TArray<string>): TArray<string>;
var
  I, P, Q: Integer;
  T, Num: string;
begin
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
  begin
    T := A[High(A) - I];
    if StartsStr('BINS|', T) then T := 'BDEL' + Copy(T, 5, MaxInt)
    else if StartsStr('BDEL|', T) then T := 'BINS' + Copy(T, 5, MaxInt)
    else if StartsStr('EDT|', T) then
    begin
      { EDT|linha|antes|depois }
      P := Pos('|', T, 5);
      Q := Pos('|', T, P + 1);
      if (P > 0) and (Q > 0) then
      begin
        Num := Copy(T, 1, P);
        T := Num + Copy(T, Q + 1, MaxInt) + '|' + Copy(T, P + 1, Q - P - 1);
      end;
    end;
    Result[I] := T;
  end;
end;

function THugeDiff.Save(S: THdSide; const AOut: string; ABackup: Boolean; const AStop: THdStop;
  const AProgress: THdProgress; const ABeforeSwap: TProc): THdSaveResult;
const
  cBomLE: array[0..1] of Byte = ($FF, $FE);
  cBomBE: array[0..1] of Byte = ($FE, $FF);
type
  TItem = record
    Block: Integer;
    Src: THdSide;
    Edit: Integer;
    Lead, Tail: Boolean;    { precisa de quebra antes / depois }
    WLen: Int64;
  end;
var
  Items: TArray<TItem>;
  N, I, E: Integer;
  Src, O: THdSide;
  Total: Int64;
  Convert, LastHasTerm, InPlace, AddBom: Boolean;
  Res: THdSaveResult;
  Now: TByHandleFileInformation;
  Journal: TStringList;
  Keep, Fast: Boolean;
  Saved: THdSaved;
  OldTotal, FreeB: Int64;

  function EndsWithTerm(Q: THdSide; const AEnd: Int64): Boolean;
  var
    P: PByte;
    Av: NativeInt;
    Eol: Integer;
  begin
    if AEnd - FInfo[Q].UnitLen < FInfo[Q].Bom then Exit(True);
    P := ViewReader(Q).Need(AEnd - FInfo[Q].UnitLen, FInfo[Q].UnitLen, Av);
    StripEol(P, FInfo[Q].UnitLen, FInfo[Q], Eol);
    Result := Eol > 0;
  end;

  procedure CheckUser;
  begin
    if Assigned(FSaveStop) and FSaveStop() then raise EHdCancelled.Create('stopped');
  end;

  function IsBigEndian(const AEnc: string): Boolean;
  begin
    Result := ContainsText(AEnc, ' BE');
  end;

  { Conteudo novo de um item, em pedacos. }
  procedure Emit(const It: TItem; const ASink: THdSink);
  var
    B: THdBlock;
    Pos, Stop: Int64;
    P: PByte;
    Av, Cut: NativeInt;
    Raw: RawByteString;
  begin
    B := FBlocks[It.Block];
    if (It.Block = Items[0].Block) and AddBom then
      if IsBigEndian(FInfo[S].Enc) then ASink(@cBomBE, 2) else ASink(@cBomLE, 2);
    if It.Lead then ASink(PByte(PAnsiChar(FInfo[S].Eol)), Length(FInfo[S].Eol));
    if It.Edit > 0 then
    begin
      Raw := FTexts[It.Edit - 1];
      if It.Src = S then
        ASink(PByte(PAnsiChar(Raw)), Length(Raw))
      else
        ConvertTo(It.Src, S, Raw, ASink, Res.LossyLines);
    end
    else if not Convert then
      RawRange(It.Src, B.Ofs[It.Src], B.Len[It.Src], ASink)
    else
    begin
      Pos := B.Ofs[It.Src];
      Stop := Pos + B.Len[It.Src];
      while Pos < Stop do
      begin
        P := ViewReader(It.Src).Need(Pos, 1024 * 1024, Av);
        Av := Min(Int64(Av), Stop - Pos);
        if Pos + Av < Stop then
        begin
          CountTerms(P, Av, FInfo[It.Src], Cut);
          while Cut = 0 do
          begin
            if Av >= cMaxLineBytes then raise EHdLineTooLong.Create('line too long');
            P := ViewReader(It.Src).Need(Pos, Av * 2, Av);
            Av := Min(Int64(Av), Stop - Pos);
            CountTerms(P, Av, FInfo[It.Src], Cut);
            if Pos + Av >= Stop then
            begin
              Cut := Av;
              Break;
            end;
          end;
          Av := Cut;
        end;
        SetString(Raw, PAnsiChar(P), Av);
        ConvertTo(It.Src, S, Raw, ASink, Res.LossyLines);
        Inc(Pos, Av);
      end;
    end;
    if It.Tail then ASink(PByte(PAnsiChar(FInfo[S].Eol)), Length(FInfo[S].Eol));
  end;

  function PayloadOf(var It: TItem): RawByteString;
  var
    Buf: RawByteString;
    Used: NativeInt;
  begin
    Used := 0;
    SetLength(Buf, FBlocks[It.Block].Len[It.Src] + 16);
    Emit(It,
      procedure(P: PByte; ALen: NativeInt)
      begin
        if Used + ALen > Length(Buf) then
          SetLength(Buf, (Used + ALen) * 2);
        if ALen > 0 then Move(P^, Buf[Used + 1], ALen);
        Inc(Used, ALen);
      end);
    SetLength(Buf, Used);
    It.WLen := Used;
    Result := Buf;
  end;

  procedure Journalize;
  var
    J, K: Integer;
    B: THdBlock;
    Mx: Integer;
    OldT, NewT: TArray<RawByteString>;
    Cn: Int64;
  begin
    { Do fim para o comeco: cada numero de linha vale no estado do arquivo naquele passo. }
    Mx := FFHistoryExcerptMax;
    if N > cJournalMax then
    begin
      Journal.Add('MDLT|' + IntToStr(FBlocks[Items[0].Block].Line[S]) + '|' + IntToStr(N) + '||');
      Exit;
    end;
    for J := N - 1 downto 0 do
    begin
      B := FBlocks[Items[J].Block];
      Cn := B.Count[Items[J].Src];
      if (B.Count[S] = Cn) and (Cn <= 50) then
      begin
        OldT := ReadLines(S, B.Line[S], Integer(Cn), 4 * Mx);
        if Items[J].Edit > 0 then
          NewT := TArray<RawByteString>.Create(EditText(Items[J].Edit))
        else
          NewT := ReadLines(Items[J].Src, B.Line[Items[J].Src], Integer(Cn), 4 * Mx);
        for K := Min(High(OldT), High(NewT)) downto 0 do
          Journal.Add('EDT|' + IntToStr(B.Line[S] + K) + '|' +
            FFHistorySanitizeField(DecodeText(S, OldT[K]), Mx) + '|' +
            FFHistorySanitizeField(DecodeText(Items[J].Src, NewT[K]), Mx));
      end
      else
      begin
        if Cn > 0 then
          Journal.Add('BINS|' + IntToStr(B.Line[S] + B.Count[S]) + '|' + IntToStr(Cn) + '||');
        if B.Count[S] > 0 then
          Journal.Add('BDEL|' + IntToStr(B.Line[S]) + '|' + IntToStr(B.Count[S]) + '||');
      end;
    end;
  end;

  procedure CommitFast;
  var
    Ranges: TFastByteRanges;
    J: Integer;
    Terms: Int64;
    M: THdSaveResult;
  begin
    SetLength(Ranges, N);
    for J := 0 to N - 1 do
    begin
      if J and 1023 = 0 then CheckUser;
      Ranges[J].Start0 := FBlocks[Items[J].Block].Ofs[S];
      Ranges[J].End0 := Ranges[J].Start0 + FBlocks[Items[J].Block].Len[S];
      Ranges[J].Payload := PayloadOf(Items[J]);
    end;
    if FInfo[S].UnitLen = 1 then Terms := FBlocks[Items[0].Block].Line[S] - 1 else Terms := -1;
    if Items[0].Lead then Terms := -1;
    M := CommitRanges(S, Terms, ABeforeSwap, Keep, Ranges);
    Res.IndexReady := M.IndexReady;
    Res.SameSize := M.SameSize;
    if not Keep then Exit;
    Saved := THdSaved.Create;
    Saved.Ranges := Ranges;
    Saved.Terms := Terms;
  end;

  procedure CommitNewFile;
  var
    Tmp, Dest, OldPath: string;
    J: Integer;
    Pos, FreeB: Int64;
    Space: EHdNoSpace;
    Sink: THdSink;
  begin
    if AOut <> '' then Dest := AOut else Dest := FInfo[S].Path;
    { Conversao pode mudar o tamanho: estimativa com folga. }
    FSaveTotal := FInfo[S].Size;
    for J := 0 to N - 1 do
      with FBlocks[Items[J].Block] do
        if Items[J].Edit = 0 then
          Inc(FSaveTotal, Len[Items[J].Src] * IfThen(Convert, 2, 1) - Len[S]);
    FSaveTotal := Max(FSaveTotal, Int64(0));
    if VolumeFreeBytes(Dest, FreeB) and (FreeB < FSaveTotal + cSpaceMargin) then
    begin
      Space := EHdNoSpace.Create('no space');
      Space.Needed := FSaveTotal + cSpaceMargin;
      Space.FreeBytes := FreeB;
      raise Space;
    end;
    Tmp := FastFileScratchTempPathNearFile('diff', Dest);
    FSaveOut := CreateFile(PChar(Tmp), GENERIC_WRITE, 0, nil, CREATE_ALWAYS,
      FILE_FLAG_SEQUENTIAL_SCAN, 0);
    if FSaveOut = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      try
        FSaveDone := 0;
        Sink :=
          procedure(P: PByte; ALen: NativeInt)
          begin
            if Assigned(FSaveStop) and FSaveStop() then raise EHdCancelled.Create('stopped');
            WriteAll(FSaveOut, P, ALen);
            Inc(FSaveDone, ALen);
            if Assigned(FSaveProgress) then
              FSaveProgress(Min(FSaveDone, FSaveTotal), FSaveTotal);
          end;
        Pos := 0;
        for J := 0 to N - 1 do
        begin
          RawRange(S, Pos, FBlocks[Items[J].Block].Ofs[S] - Pos, Sink);
          Total := FSaveDone;
          Emit(Items[J], Sink);
          Items[J].WLen := FSaveDone - Total;
          Pos := FBlocks[Items[J].Block].Ofs[S] + FBlocks[Items[J].Block].Len[S];
        end;
        RawRange(S, Pos, FInfo[S].Size - Pos, Sink);
        if not FlushFileBuffers(FSaveOut) then RaiseLastOSError;
      finally
        CloseHandle(FSaveOut);
      end;
      CheckUser;
      if not SameFileInfo(FileInfoOf(FInfo[S].Path), FInfo[S].Id) then
        raise EHdChanged.Create('file changed');
      if (AOut <> '') and not FileExists(AOut) then
      begin
        if not MoveFileEx(PChar(Tmp), PChar(AOut), 0) then RaiseLastOSError;
        Exit;
      end;
      CloseViews;
      if Assigned(ABeforeSwap) then ABeforeSwap();
      if ABackup and (AOut = '') then
      begin
        Res.BackupPath := Dest + '.' + FormatDateTime('yyyymmdd"_"hhnnss', System.SysUtils.Now) + '.bak';
        if not ReplaceFile(PChar(Dest), PChar(Tmp), PChar(Res.BackupPath), 2, nil, nil) then
          RaiseLastOSError;
        if Keep then
        begin
          Saved := THdSaved.Create;
          Saved.Bak := Res.BackupPath;
          Saved.Kept := TKeptFile.Create(Res.BackupPath, False);
        end;
      end
      else if Keep and (AOut = '') then
      begin
        OldPath := KeptNewPath(Dest);
        KeptSwap(Dest, Tmp, OldPath);
        Saved := THdSaved.Create;
        Saved.Kept := TKeptFile.Create(OldPath, True);
      end
      else if not ReplaceFile(PChar(Dest), PChar(Tmp), nil, 2, nil, nil) then
        RaiseLastOSError;
    except
      System.SysUtils.DeleteFile(Tmp);
      raise;
    end;
  end;

  function LineHashOf(Q: THdSide; const B: THdBlock): UInt64;
  var
    P: PByte;
    Av: NativeInt;
    Sk: Boolean;
  begin
    P := ViewReader(Q).Need(B.Ofs[Q], B.Len[Q], Av);
    Result := HashLine(Q, P, B.Len[Q], Sk);
  end;

  { Ajusta blocos e pontos ao arquivo gravado, sem comparar de novo. }
  procedure Patch;
  var
    J, K, M, Pt, PtOut: Integer;
    dOfs, dLine: Int64;
    B: THdBlock;
    Keep: Boolean;
    Old: THdBlock;
    Q: Integer;
  begin
    dOfs := 0;
    dLine := 0;
    K := 0;
    M := 0;
    Pt := 0;
    PtOut := 0;
    for J := 0 to FCount - 1 do
    begin
      B := FBlocks[J];
      while (Pt < FPointCount[S]) and (FPoints[S][Pt].Ofs <= B.Ofs[S]) do
      begin
        FPoints[S][PtOut].Line := FPoints[S][Pt].Line + dLine;
        FPoints[S][PtOut].Ofs := FPoints[S][Pt].Ofs + dOfs;
        Inc(Pt);
        Inc(PtOut);
      end;
      Old := B;
      Inc(B.Ofs[S], dOfs);
      Inc(B.Line[S], dLine);
      Keep := True;
      if (M < N) and (Items[M].Block = J) then
      begin
        while (Pt < FPointCount[S]) and (FPoints[S][Pt].Ofs < Old.Ofs[S] + Old.Len[S]) do
          Inc(Pt);
        Inc(dOfs, Items[M].WLen - B.Len[S]);
        Inc(dLine, B.Count[Items[M].Src] - B.Count[S]);
        B.Count[S] := B.Count[Items[M].Src];
        B.Len[S] := Items[M].WLen;
        B.Edit[S] := 0;
        if Items[M].Src <> S then
        begin
          B.Take := htNone;
          { O outro lado tem texto ainda nao gravado: o bloco continua ate' gravar la'. }
          Keep := B.Edit[Items[M].Src] <> 0;
        end
        else if (B.Take = htNone) and (B.Edit[O] = 0) and (B.Count[O] = 1) and
          (B.Count[S] = 1) and (B.Len[S] < cBuf) and (B.Len[O] < cBuf) then
          Keep := LineHashOf(S, B) <> LineHashOf(O, B);
        Inc(M);
      end;
      for Q := 0 to High(Spots) do
        if Spots[Q].Block = J then
          if Keep then Spots[Q].Block := K else Spots[Q].Block := -1;
      if Keep then
      begin
        FBlocks[K] := B;
        Inc(K);
      end;
    end;
    while Pt < FPointCount[S] do
    begin
      FPoints[S][PtOut].Line := FPoints[S][Pt].Line + dLine;
      FPoints[S][PtOut].Ofs := FPoints[S][Pt].Ofs + dOfs;
      Inc(Pt);
      Inc(PtOut);
    end;
    FPointCount[S] := PtOut;
    FCount := K;
    Inc(FEndLine[S], dLine);
    Inc(FEndOfs[S], dOfs);
    for Q := 0 to High(Spots) do SpotFollow(Spots[Q], O);
    FDiffTotal := 0;
    FDiffLines := 0;
    for J := 0 to FCount - 1 do
      if not FBlocks[J].Trivial then
      begin
        Inc(FDiffTotal);
        Inc(FDiffLines, FBlocks[J].Rows);
      end;
    { Com SnapTake, as listas ja' sao novas. }
    FUndo.Clear;
    FRedo.Clear;
    Inc(FVersion);
  end;

begin
  Res := Default(THdSaveResult);
  Result := Res;
  if not Ready then raise EHdError.Create('compare first');
  FStop := False;
  FSaveStop := AStop;
  FSaveProgress := AProgress;
  O := HdOther(S);
  Convert := not SameTextEncodingFamily(FInfo[hdLeft].Enc, FInfo[hdRight].Enc) or
    (FOpt.IgnoreEol and (FInfo[hdLeft].Eol <> FInfo[hdRight].Eol));
  for Src := hdLeft to hdRight do
    if not SameFileInfo(FileInfoOf(FInfo[Src].Path), FInfo[Src].Id) then
      raise EHdChanged.Create('file changed');
  { Arquivo vazio recebendo UTF-16: sem a marca, ninguem mais reconheceria o texto. }
  AddBom := (FInfo[S].Size = 0) and (FInfo[S].UnitLen > 1);
  N := 0;
  Total := 0;
  LastHasTerm := EndsWithTerm(S, FInfo[S].Size);
  for I := 0 to FCount - 1 do
    if Saves(FBlocks[I], S, Src, E) then
    begin
      if N >= Length(Items) then SetLength(Items, Max(64, N * 2));
      Items[N].Block := I;
      Items[N].Src := Src;
      Items[N].Edit := E;
      Items[N].WLen := 0;
      { Insercao depois de uma ultima linha sem quebra. }
      Items[N].Lead := (Src <> S) and (FBlocks[I].Len[S] = 0) and (FBlocks[I].Len[Src] > 0) and
        (FBlocks[I].Ofs[S] = FInfo[S].Size) and not LastHasTerm;
      { Ultima linha da origem, sem quebra, indo para o meio do destino. }
      Items[N].Tail := (Src <> S) and (E = 0) and (FBlocks[I].Len[Src] > 0) and
        (FBlocks[I].Ofs[Src] + FBlocks[I].Len[Src] = FInfo[Src].Size) and
        (FBlocks[I].Ofs[S] + FBlocks[I].Len[S] < FInfo[S].Size) and
        not EndsWithTerm(Src, FInfo[Src].Size);
      if Items[N].Lead then
        LastHasTerm := True
      else if (Src <> S) and (FBlocks[I].Len[S] > 0) and
        (FBlocks[I].Ofs[S] + FBlocks[I].Len[S] = FInfo[S].Size) then
        LastHasTerm := (FBlocks[I].Len[Src] = 0) or
          EndsWithTerm(Src, FBlocks[I].Ofs[Src] + FBlocks[I].Len[Src]);
      Inc(Total, FBlocks[I].Len[Src]);
      Inc(N);
    end;
  Res.Blocks := N;
  AddBom := AddBom and (N > 0);
  if (N = 0) and (AOut = '') then Exit(Res);
  InPlace := AOut = '';
  Saved := nil;
  SaveSums(S, Total, OldTotal);
  Fast := InPlace and not ABackup and (Total <= cFastPayload);
  Keep := InPlace and KeepUndo;
  if Fast and Keep and (OldTotal > UndoBytes) then
    { Muita coisa sai do arquivo: para poder voltar, a versao anterior fica inteira no disco.
      Sem espaco para isso, grava do mesmo jeito, sem desfazer. }
    if VolumeFreeBytes(FInfo[S].Path, FreeB) and
       (FreeB < FInfo[S].Size + Total + cSpaceMargin) then
      Keep := False
    else
      Fast := False;
  Journal := TStringList.Create;
  try
    if InPlace then Journalize;
    if Fast then
      CommitFast
    else
      CommitNewFile;
    if not InPlace then Exit(Res);
    Res.Changed := True;
    CloseViews;
    Lock;
    try
      Now := FileInfoOf(FInfo[S].Path);
      FInfo[S].Id := Now;
      FInfo[S].Size := (Int64(Now.nFileSizeHigh) shl 32) or Now.nFileSizeLow;
      for I := 0 to N - 1 do
        if Items[I].Lead or Items[I].Tail then FNeedRecompare := True;
      if AddBom then FNeedRecompare := True;
      FSaveRedo.Clear;
      if Assigned(Saved) then
      begin
        FRedo.Clear;
        Saved.Path := FInfo[S].Path;
        Saved.Journal := ReverseJournal(Journal.ToStringArray);
        Saved.Snap := THdSnap(SnapTake(True));
        Saved.Snap.Need := False;
        FSaveUndo.Add(Saved);
        Saved := nil;
        SnapLimit;
      end
      else
        { Sem como voltar desta, as anteriores tambem nao servem mais. }
        FSaveUndo.Clear;
      Patch;
    finally
      Unlock;
    end;
    FFHistoryAppendOpLines(FInfo[S].Path, Journal);
    if not FNeedRecompare then MarkMoved;
  finally
    Journal.Free;
    Saved.Free;
  end;
  Result := Res;
end;

{ As linhas de AFixed nao mudaram: por elas se acha o lugar na lista nova. Chamar com Lock. }
procedure THugeDiff.SpotFollow(var X: THdSpot; AFixed: THdSide);
var
  A, Z, M: Integer;
  S: THdSide;
  L: Int64;
begin
  S := HdOther(AFixed);
  if X.Block < 0 then
  begin
    L := X.Next[AFixed];
    A := 0;
    Z := FCount;
    while A < Z do
    begin
      M := (A + Z) div 2;
      if FBlocks[M].Line[AFixed] + FBlocks[M].Count[AFixed] <= L then A := M + 1 else Z := M;
    end;
    if (A < FCount) and (FBlocks[A].Line[AFixed] <= L) then
    begin
      X.Block := A;
      X.Row := L - FBlocks[A].Line[AFixed];
    end
    else
    begin
      X.Side := AFixed;
      X.Next[S] := L;
      if A > 0 then
        X.Next[S] := L - FBlocks[A - 1].Line[AFixed] - FBlocks[A - 1].Count[AFixed] +
          FBlocks[A - 1].Line[S] + FBlocks[A - 1].Count[S];
      Exit;
    end;
  end;
  X.Row := Max(Int64(0), Min(X.Row, FBlocks[X.Block].Rows - 1));
  for S := hdLeft to hdRight do
    X.Next[S] := FBlocks[X.Block].Line[S] + Min(X.Row, FBlocks[X.Block].Count[S]);
  if X.Row < FBlocks[X.Block].Count[AFixed] then X.Side := AFixed else X.Side := HdOther(AFixed);
end;

{ Outra lista de blocos no lugar de AWas: o mesmo bloco, se ainda existir. Chamar com Lock. }
procedure THugeDiff.SpotsSwapped(const AWas: THdBlocks; AFixed: THdSide);
var
  Q, A, Z, M: Integer;
  B: THdBlock;
  S: THdSide;
begin
  S := HdOther(AFixed);
  for Q := 0 to High(Spots) do
  begin
    if (Spots[Q].Block >= 0) and (Spots[Q].Block < Length(AWas)) then
    begin
      B := AWas[Spots[Q].Block];
      Spots[Q].Block := -1;
      A := 0;
      Z := FCount;
      while A < Z do
      begin
        M := (A + Z) div 2;
        if FBlocks[M].Line[AFixed] < B.Line[AFixed] then A := M + 1 else Z := M;
      end;
      { Blocos que so' existem no outro lado repetem a linha deste. }
      while (A < FCount) and (FBlocks[A].Line[AFixed] = B.Line[AFixed]) do
      begin
        if (FBlocks[A].Count[AFixed] = B.Count[AFixed]) and (FBlocks[A].Count[S] = B.Count[S]) and
          (FBlocks[A].Len[S] = B.Len[S]) then
        begin
          Spots[Q].Block := A;
          Break;
        end;
        Inc(A);
      end;
    end;
    SpotFollow(Spots[Q], AFixed);
  end;
end;

{ --- revisao, marcas e sessao --- }

function THugeDiff.Saves(const B: THdBlock; S: THdSide; out ASrc: THdSide; out AEdit: Integer): Boolean;
begin
  Result := SourceOf(B, S, ASrc, AEdit) and not B.Skip[S];
end;

function THugeDiff.PendingBlocks(S: THdSide): TArray<Integer>;
var
  I, N, E: Integer;
  Q: THdSide;
begin
  SetLength(Result, PendingCount(S));
  N := 0;
  for I := 0 to FCount - 1 do
    if (N < Length(Result)) and SourceOf(FBlocks[I], S, Q, E) then
    begin
      Result[N] := I;
      Inc(N);
    end;
end;

procedure THugeDiff.SetSkip(S: THdSide; ABlock: Integer; ASkip: Boolean);
begin
  FBlocks[ABlock].Skip[S] := ASkip;
end;

procedure THugeDiff.ClearSkips;
var
  I: Integer;
begin
  Lock;
  try
    for I := 0 to FCount - 1 do
    begin
      FBlocks[I].Skip[hdLeft] := False;
      FBlocks[I].Skip[hdRight] := False;
    end;
  finally
    Unlock;
  end;
end;

procedure THugeDiff.MarkSeen(AFirst, ALast: Integer; AOn: Boolean);
var
  I: Integer;
begin
  Lock;
  try
    for I := Max(0, AFirst) to Min(ALast, FCount - 1) do
      if not AOn or not FBlocks[I].Trivial then FBlocks[I].Seen := AOn;
    Inc(FVersion);
  finally
    Unlock;
  end;
end;

procedure THugeDiff.CountSeen;
var
  I: Integer;
begin
  Lock;
  try
    { Durante a comparacao os blocos novos nao mudam a versao; e nada esta' marcado. }
    if (FSeenVer = FVersion) and (FState <> hsRunning) then Exit;
    FSeenDone := 0;
    FSeenMarks := 0;
    FSeenTotal := 0;
    FSeenVer := FVersion - 1;
    if FState = hsRunning then Exit;
    for I := 0 to FCount - 1 do
    begin
      if FBlocks[I].Seen then Inc(FSeenMarks);
      if not FBlocks[I].Trivial then Inc(FSeenTotal);
      if (FBlocks[I].Seen or FBlocks[I].Pending) and not FBlocks[I].Trivial then Inc(FSeenDone);
    end;
    FSeenVer := FVersion;
  finally
    Unlock;
  end;
end;

function THugeDiff.DoneCount: Integer;
begin
  CountSeen;
  Result := FSeenDone;
end;

function THugeDiff.SeenTotal: Integer;
begin
  CountSeen;
  Result := FSeenTotal;
end;

function THugeDiff.SeenMarks: Integer;
begin
  CountSeen;
  Result := FSeenMarks;
end;

function THugeDiff.TakeDecisions(APending: Boolean): THdDecisions;
var
  I, N: Integer;
  S: THdSide;
  D: THdDecision;
begin
  Result := nil;
  N := 0;
  for I := 0 to FCount - 1 do
    if FBlocks[I].Seen or (APending and FBlocks[I].Pending) then
    begin
      D := Default(THdDecision);
      for S := hdLeft to hdRight do
      begin
        D.Line[S] := FBlocks[I].Line[S];
        D.Count[S] := FBlocks[I].Count[S];
        D.Skip[S] := FBlocks[I].Skip[S];
        D.HasText[S] := APending and (FBlocks[I].Edit[S] <> 0);
        if D.HasText[S] then D.Text[S] := FTexts[FBlocks[I].Edit[S] - 1];
      end;
      if APending then D.Take := FBlocks[I].Take;
      D.Seen := FBlocks[I].Seen;
      if N >= Length(Result) then SetLength(Result, Max(64, N * 2));
      Result[N] := D;
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ Chamar com Lock. }
function THugeDiff.ApplyOne(const D: THdDecision): Boolean;
var
  S, Q: THdSide;
  A, Z, M: Integer;
  X: THdBlock;
  P, E: THdPoint;
  Off: Int64;
  U: THdUndo;
  N: THdBlocks;
begin
  Result := False;
  if D.Count[hdLeft] > 0 then S := hdLeft else S := hdRight;
  { Primeiro bloco que acaba depois da linha. }
  A := 0;
  Z := FCount;
  while A < Z do
  begin
    M := (A + Z) div 2;
    if FBlocks[M].Line[S] + FBlocks[M].Count[S] <= D.Line[S] then A := M + 1 else Z := M;
  end;
  if (A < FCount) and (FBlocks[A].Line[S] <= D.Line[S]) then
  begin
    X := FBlocks[A];
    Off := D.Line[S] - X.Line[S];
    for Q := hdLeft to hdRight do
      if (X.Line[Q] + Min(Off, X.Count[Q]) <> D.Line[Q]) or
         (D.Count[Q] > X.Count[Q] - Min(Off, X.Count[Q])) then Exit;
    M := A;
    if (X.Count[hdLeft] <> D.Count[hdLeft]) or (X.Count[hdRight] <> D.Count[hdRight]) then
    begin
      { So' uma parte do bloco: o corte tem de dar as mesmas linhas. }
      Z := A;
      Off := Max(D.Count[hdLeft], D.Count[hdRight]);
      for Q := hdLeft to hdRight do
        if Min(D.Line[S] - X.Line[S] + Off, X.Count[Q]) - Min(D.Line[S] - X.Line[S], X.Count[Q]) <> D.Count[Q] then Exit;
      P.Line := A;
      P.Ofs := D.Line[S] - X.Line[S];
      E.Line := A;
      E.Ofs := P.Ofs + Off - 1;
      U := THdUndo.Create;
      try
        IsolateRows(P, E, M, Z, U);
      finally
        U.Free;
      end;
    end;
  end
  else
  begin
    { Linha igual dos dois lados que tinha sido editada. }
    if (D.Count[hdLeft] <> 1) or (D.Count[hdRight] <> 1) or not (D.HasText[hdLeft] or D.HasText[hdRight]) then Exit;
    if not EqualBlock(D.Line[hdLeft], D.Line[hdRight], X, M) then Exit;
    if M > 0 then
    begin
      if D.Line[hdLeft] - FBlocks[M - 1].Line[hdLeft] - FBlocks[M - 1].Count[hdLeft] <>
         D.Line[hdRight] - FBlocks[M - 1].Line[hdRight] - FBlocks[M - 1].Count[hdRight] then Exit;
    end
    else if D.Line[hdLeft] <> D.Line[hdRight] then Exit;
    SetLength(N, 1);
    N[0] := X;
    ReplaceBlocks(M, 0, N);
  end;
  for Q := hdLeft to hdRight do
  begin
    if D.HasText[Q] then
    begin
      FTexts.Add(D.Text[Q]);
      FBlocks[M].Edit[Q] := FTexts.Count;
      FBlocks[M].Trivial := False;
    end;
    FBlocks[M].Skip[Q] := D.Skip[Q];
  end;
  FBlocks[M].Take := D.Take;
  FBlocks[M].Seen := D.Seen;
  Result := True;
end;

function THugeDiff.ApplyDecisions(const A: THdDecisions): Integer;
var
  I: Integer;
begin
  Result := 0;
  if A = nil then Exit;
  Lock;
  try
    for I := 0 to High(A) do
      if not ApplyOne(A[I]) and ((A[I].Take <> htNone) or A[I].HasText[hdLeft] or A[I].HasText[hdRight]) then
        Inc(Result);
    FUndo.Clear;
    FRedo.Clear;
    Inc(FVersion);
  finally
    Unlock;
  end;
end;

const
  cSesMagic: array[0..7] of AnsiChar = 'FFMERGE1';
  cSesBuf = 1024 * 1024;

type
  { Numeros de tamanho variavel e, no fim, a conferencia de todos os bytes. }
  TSesFile = class
  private
    FH: THandle;
    FBuf: TBytes;
    FPos, FLen: Integer;
    FHash: UInt64;
    FLeft: Int64;
    FWriting: Boolean;
    procedure Flush;
  public
    Size: Int64;
    constructor Create(const APath: string; AWrite: Boolean);
    destructor Destroy; override;
    procedure PutByte(B: Byte);
    function GetByte: Byte;
    procedure Put(const V: Int64);
    function Get: Int64;
    { Quantidade de itens: nunca mais que os bytes do arquivo. }
    function GetCount: Integer;
    procedure PutRaw(const S: RawByteString);
    function GetRaw: RawByteString;
    procedure PutText(const S: string);
    function GetText: string;
    procedure Finish;
    property Left: Int64 read FLeft;
  end;

procedure SesBad;
begin
  raise EHdBadSession.Create('bad session');
end;

constructor TSesFile.Create(const APath: string; AWrite: Boolean);
begin
  FWriting := AWrite;
  FHash := UInt64($CBF29CE484222325);
  SetLength(FBuf, cSesBuf);
  if AWrite then
  begin
    FH := CreateFile(PChar(APath), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, FILE_FLAG_SEQUENTIAL_SCAN, 0);
    if FH = INVALID_HANDLE_VALUE then RaiseLastOSError;
  end
  else
  begin
    FH := OpenShared(APath);
    if not GetFileSizeEx(FH, Size) then RaiseLastOSError;
    FLeft := Size;
  end;
end;

destructor TSesFile.Destroy;
begin
  if (FH <> 0) and (FH <> INVALID_HANDLE_VALUE) then CloseHandle(FH);
  inherited;
end;

procedure TSesFile.Flush;
begin
  if FPos > 0 then WriteAll(FH, @FBuf[0], FPos);
  FPos := 0;
end;

procedure TSesFile.PutByte(B: Byte);
begin
  if FPos = Length(FBuf) then Flush;
  FBuf[FPos] := B;
  Inc(FPos);
  {$Q-}{$R-}
  FHash := (FHash xor B) * UInt64($100000001B3);
end;

function TSesFile.GetByte: Byte;
var
  Got: DWORD;
begin
  if FPos = FLen then
  begin
    FPos := 0;
    if not ReadFile(FH, FBuf[0], Length(FBuf), Got, nil) then RaiseLastOSError;
    FLen := Got;
    if FLen = 0 then SesBad;
  end;
  Result := FBuf[FPos];
  Inc(FPos);
  Dec(FLeft);
  FHash := (FHash xor Result) * UInt64($100000001B3);
end;

procedure TSesFile.Put(const V: Int64);
var
  U: UInt64;
begin
  U := UInt64(V) shl 1;
  if V < 0 then U := not U;
  while U >= 128 do
  begin
    PutByte(Byte(U) or 128);
    U := U shr 7;
  end;
  PutByte(Byte(U));
end;

function TSesFile.Get: Int64;
var
  U: UInt64;
  B: Byte;
  Sh: Integer;
begin
  U := 0;
  Sh := 0;
  repeat
    B := GetByte;
    if Sh > 63 then SesBad;
    U := U or (UInt64(B and 127) shl Sh);
    Inc(Sh, 7);
  until B < 128;
  if U and 1 <> 0 then Result := Int64(not (U shr 1)) else Result := Int64(U shr 1);
end;

function TSesFile.GetCount: Integer;
var
  V: Int64;
begin
  V := Get;
  if (V < 0) or (V > FLeft) or (V > MaxInt div 2) then SesBad;
  Result := Integer(V);
end;

procedure TSesFile.PutRaw(const S: RawByteString);
var
  I: Integer;
begin
  Put(Length(S));
  for I := 1 to Length(S) do PutByte(Byte(S[I]));
end;

function TSesFile.GetRaw: RawByteString;
var
  I: Integer;
begin
  SetLength(Result, GetCount);
  for I := 1 to Length(Result) do Result[I] := AnsiChar(GetByte);
end;

procedure TSesFile.PutText(const S: string);
begin
  PutRaw(UTF8Encode(S));
end;

function TSesFile.GetText: string;
begin
  Result := UTF8ToString(GetRaw);
end;

procedure TSesFile.Finish;
var
  H: UInt64;
  I: Integer;
  V: UInt64;
begin
  H := FHash;
  if FWriting then
  begin
    for I := 0 to 7 do PutByte(Byte(H shr (8 * I)));
    Flush;
    if not FlushFileBuffers(FH) then RaiseLastOSError;
    Exit;
  end;
  if FLeft <> 8 then SesBad;
  V := 0;
  for I := 0 to 7 do V := V or (UInt64(GetByte) shl (8 * I));
  if V <> H then SesBad;
end;

destructor THdSession.Destroy;
begin
  Base.Free;
  inherited;
end;

function TimeOf(const A: TByHandleFileInformation): Int64;
begin
  Result := (Int64(A.ftLastWriteTime.dwHighDateTime) shl 32) or A.ftLastWriteTime.dwLowDateTime;
end;

procedure THugeDiff.WriteState(AOut: TObject; const AStop: THdStop; const AProgress: THdProgress);
var
  F: TSesFile;
  S: THdSide;
  I: Integer;
  B: ^THdBlock;
  Last: THdBoth;
  LastPt: THdPoint;
  Total: Int64;

  procedure Tick(const ADone: Int64);
  begin
    if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
    if Assigned(AProgress) then AProgress(ADone, Total);
  end;

begin
  F := TSesFile(AOut);
  Total := Int64(FCount) + 1;
  for S := hdLeft to hdRight do
  begin
    F.PutText(FInfo[S].Path);
    F.PutText(FInfo[S].Enc);
    F.Put(FInfo[S].Size);
    F.Put(TimeOf(FInfo[S].Id));
    F.Put(FEndLine[S]);
    F.Put(FEndOfs[S]);
  end;
  F.Put(Ord(FOpt.White));
  F.Put(Ord(FOpt.IgnoreCase) or Ord(FOpt.IgnoreEol) shl 1 or Ord(FOpt.IgnoreBlank) shl 2 or
    Ord(FOpt.IgnoreNumbers) shl 3 or Ord(FOpt.Rules.Fixed) shl 4 or Ord(FOpt.Rules.Header) shl 5 or
    Ord(FOpt.Rules.IgnoreDates) shl 6 or Ord(FOpt.Rules.ByValue) shl 7);
  F.PutText(FOpt.Filter);
  F.Put(Ord(FOpt.Rules.Delim));
  F.PutText(FOpt.Rules.Ignore);
  F.PutText(FloatToStr(FOpt.Rules.Tolerance, TFormatSettings.Invariant));
  F.Put(Ord(FGrouped) or Ord(FState = hsStopped) shl 1);
  F.Put(FDiffTotal);
  F.Put(FDiffLines);
  F.Put(FTexts.Count);
  for I := 0 to FTexts.Count - 1 do F.PutRaw(FTexts[I]);
  F.Put(FCount);
  Last := Default(THdBoth);
  for I := 0 to FCount - 1 do
  begin
    if I and 65535 = 0 then Tick(I);
    B := @FBlocks[I];
    F.PutByte(Ord(B.Take) or Ord(B.Trivial) shl 2 or Ord(B.Conflict) shl 3 or Ord(B.Seen) shl 4 or
      Ord((B.Edit[hdLeft] or B.Edit[hdRight]) <> 0) shl 5 or Ord(B.Moved <> 0) shl 6 or
      Ord((B.Base or B.BaseCount) <> 0) shl 7);
    for S := hdLeft to hdRight do
    begin
      { Quase sempre perto do bloco anterior: ocupa pouco. }
      F.Put(B.Line[S] - Last[S]);
      F.Put(B.Count[S]);
      F.Put(B.Ofs[S]);
      F.Put(B.Len[S]);
      Last[S] := B.Line[S] + B.Count[S];
      if (B.Edit[hdLeft] or B.Edit[hdRight]) <> 0 then F.Put(B.Edit[S]);
    end;
    if B.Moved <> 0 then F.Put(B.Moved);
    if (B.Base or B.BaseCount) <> 0 then
    begin
      F.Put(B.Base);
      F.Put(B.BaseCount);
    end;
  end;
  for S := hdLeft to hdRight do
  begin
    F.Put(FPointCount[S]);
    LastPt := Default(THdPoint);
    for I := 0 to FPointCount[S] - 1 do
    begin
      if I and 65535 = 0 then Tick(FCount);
      F.Put(FPoints[S][I].Line - LastPt.Line);
      F.Put(FPoints[S][I].Ofs - LastPt.Ofs);
      LastPt := FPoints[S][I];
    end;
  end;
  F.Put(Ord(Assigned(FBase)));
  if Assigned(FBase) then FBase.WriteState(F, AStop, nil);
  Tick(Total);
end;

procedure THugeDiff.WriteSession(const AOut: string; const AUi: THdSessionUi; const AStop: THdStop;
  const AProgress: THdProgress);
var
  F: TSesFile;
  Tmp: string;
  I: Integer;
begin
  if not Ready then raise EHdError.Create('compare first');
  Tmp := FastFileScratchTempPathNearFile('session', AOut);
  try
    F := TSesFile.Create(Tmp, True);
    try
      for I := 0 to 7 do F.PutByte(Byte(cSesMagic[I]));
      F.Put(AUi.Row);
      F.Put(Ord(AUi.Side));
      F.Put(AUi.Context);
      F.Put(Ord(AUi.HideSeen));
      WriteState(F, AStop, AProgress);
      F.Finish;
    finally
      F.Free;
    end;
    { A sessao anterior so' sai quando a nova esta' inteira. }
    if not MoveFileEx(PChar(Tmp), PChar(AOut), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
  except
    System.SysUtils.DeleteFile(Tmp);
    raise;
  end;
end;

function ReadState(F: TSesFile; ADepth: Integer; const AStop: THdStop; const AProgress: THdProgress): THdSession;
var
  S: THdSide;
  I, N: Integer;
  V: Int64;
  Fl: Byte;
  TextCount: Integer;
  Last: THdBoth;
  LastPt: THdPoint;

  procedure Tick;
  begin
    if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
    if Assigned(AProgress) then AProgress(F.Size - F.Left, F.Size);
  end;

  function GetEdit: Integer;
  var
    E: Int64;
  begin
    E := F.Get;
    if (E < 0) or (E > TextCount) then SesBad;
    GetEdit := Integer(E);
  end;

begin
  if ADepth > 1 then SesBad;
  Result := THdSession.Create;
  try
    for S := hdLeft to hdRight do
    begin
      Result.Path[S] := F.GetText;
      Result.Enc[S] := F.GetText;
      Result.Size[S] := F.Get;
      Result.Time[S] := F.Get;
      Result.EndLine[S] := F.Get;
      Result.EndOfs[S] := F.Get;
    end;
    Result.Opt := THdOptions.Default;
    V := F.Get;
    if (V < 0) or (V > Ord(High(THdWhite))) then SesBad;
    Result.Opt.White := THdWhite(V);
    V := F.Get;
    Result.Opt.IgnoreCase := V and 1 <> 0;
    Result.Opt.IgnoreEol := V and 2 <> 0;
    Result.Opt.IgnoreBlank := V and 4 <> 0;
    Result.Opt.IgnoreNumbers := V and 8 <> 0;
    Result.Opt.Rules.Fixed := V and 16 <> 0;
    Result.Opt.Rules.Header := V and 32 <> 0;
    Result.Opt.Rules.IgnoreDates := V and 64 <> 0;
    Result.Opt.Rules.ByValue := V and 128 <> 0;
    Result.Opt.Filter := F.GetText;
    Result.Opt.Rules.Delim := Char(Word(F.Get));
    Result.Opt.Rules.Ignore := F.GetText;
    if not TryStrToFloat(F.GetText, Result.Opt.Rules.Tolerance, TFormatSettings.Invariant) then SesBad;
    V := F.Get;
    Result.Grouped := V and 1 <> 0;
    Result.Stopped := V and 2 <> 0;
    Result.DiffTotal := F.Get;
    Result.DiffLines := F.Get;
    N := F.GetCount;
    SetLength(Result.Texts, N);
    TextCount := N;
    for I := 0 to N - 1 do Result.Texts[I] := F.GetRaw;
    N := F.GetCount;
    { Cresce com o que foi lido: um numero estragado nao reserva memoria 'a toa. }
    Last := Default(THdBoth);
    for I := 0 to N - 1 do
    begin
      if I and 65535 = 0 then Tick;
      if I >= Length(Result.Blocks) then SetLength(Result.Blocks, Min(N, Max(65536, I * 2)));
      with Result.Blocks[I] do
      begin
        Fl := F.GetByte;
        if Fl and 3 > Ord(High(THdTake)) then SesBad;
        Take := THdTake(Fl and 3);
        Trivial := Fl and 4 <> 0;
        Conflict := Fl and 8 <> 0;
        Seen := Fl and 16 <> 0;
        for S := hdLeft to hdRight do
        begin
          Line[S] := F.Get + Last[S];
          Count[S] := F.Get;
          Ofs[S] := F.Get;
          Len[S] := F.Get;
          if (Count[S] < 0) or (Len[S] < 0) or (Ofs[S] < 0) or (Line[S] < Last[S]) or
             (Ofs[S] + Len[S] > Result.Size[S]) then SesBad;
          Last[S] := Line[S] + Count[S];
          if Fl and 32 <> 0 then Edit[S] := GetEdit;
        end;
        if Fl and 64 <> 0 then Moved := F.Get;
        if Fl and 128 <> 0 then
        begin
          Base := F.Get;
          BaseCount := F.Get;
        end;
      end;
    end;
    SetLength(Result.Blocks, N);
    for S := hdLeft to hdRight do
    begin
      N := F.GetCount;
      SetLength(Result.Points[S], N);
      LastPt := Default(THdPoint);
      for I := 0 to N - 1 do
      begin
        if I and 65535 = 0 then Tick;
        Inc(LastPt.Line, F.Get);
        Inc(LastPt.Ofs, F.Get);
        Result.Points[S][I] := LastPt;
      end;
    end;
    if F.Get <> 0 then Result.Base := ReadState(F, ADepth + 1, AStop, nil);
  except
    Result.Free;
    raise;
  end;
end;

class function THugeDiff.ReadSession(const APath: string; const AStop: THdStop;
  const AProgress: THdProgress): THdSession;
var
  F: TSesFile;
  I: Integer;
  Ui: THdSessionUi;
  V: Int64;
begin
  F := TSesFile.Create(APath, False);
  try
    if F.Size < 16 then SesBad;
    for I := 0 to 7 do
      if AnsiChar(F.GetByte) <> cSesMagic[I] then SesBad;
    Ui.Row := F.Get;
    V := F.Get;
    if (V < 0) or (V > 1) then SesBad;
    Ui.Side := THdSide(V);
    V := F.Get;
    if (V < -1) or (V > 1000000) then SesBad;
    Ui.Context := Integer(V);
    Ui.HideSeen := F.Get <> 0;
    Result := ReadState(F, 0, AStop, AProgress);
    try
      F.Finish;
      Result.Ui := Ui;
    except
      Result.Free;
      raise;
    end;
  finally
    F.Free;
  end;
end;

{ Os dados da sessao no lugar dos da comparacao. FInfo ja' e' dos arquivos dela. }
procedure THugeDiff.Adopt(X: THdSession);
var
  S: THdSide;
  I: Integer;
begin
  Lock;
  try
    FBlocks := X.Blocks;
    FCount := Length(X.Blocks);
    FDiffTotal := X.DiffTotal;
    FDiffLines := X.DiffLines;
    FGrouped := X.Grouped;
    FNeedRecompare := False;
    FTexts.Clear;
    for I := 0 to High(X.Texts) do FTexts.Add(X.Texts[I]);
    FUndo.Clear;
    FRedo.Clear;
    for S := hdLeft to hdRight do
    begin
      FPoints[S] := X.Points[S];
      FPointCount[S] := Length(X.Points[S]);
      FEndLine[S] := X.EndLine[S];
      FEndOfs[S] := X.EndOfs[S];
    end;
    FError := '';
    if X.Stopped then FState := hsStopped else FState := hsDone;
    Inc(FVersion);
  finally
    Unlock;
  end;
end;

procedure THugeDiff.Restore(ASession: THdSession);
var
  T: THugeDiff;
  X: THdSession;
  S: THdSide;

  procedure Same(const APath: string; const ASize, ATime: Int64);
  var
    I: TByHandleFileInformation;
  begin
    try
      I := FileInfoOf(APath);
    except
      on EOSError do raise EHdChanged.Create(APath);
    end;
    if (((Int64(I.nFileSizeHigh) shl 32) or I.nFileSizeLow) <> ASize) or (TimeOf(I) <> ATime) then
      raise EHdChanged.Create(APath);
  end;

begin
  X := ASession;
  { Primeiro confere tudo: se algo mudou, a comparacao da tela continua valendo. }
  for S := hdLeft to hdRight do Same(X.Path[S], X.Size[S], X.Time[S]);
  if Assigned(X.Base) then Same(X.Base.Path[hdLeft], X.Base.Size[hdLeft], X.Base.Time[hdLeft]);
  T := THugeDiff.Create;
  try
    T.Prepare(X.Path[hdLeft], X.Path[hdRight], X.Opt);
    for S := hdLeft to hdRight do
      if not SameText(T.FInfo[S].Enc, X.Enc[S]) then raise EHdChanged.Create(X.Path[S]);
    T.BuildRules;
  finally
    T.Free;
  end;
  Stop;
  WaitDone;
  CloseViews;
  SnapDrop(True);
  FreeAndNil(FBase);
  Prepare(X.Path[hdLeft], X.Path[hdRight], X.Opt);
  BuildRules;
  FinishPrepare;
  Adopt(X);
  if not Assigned(X.Base) then Exit;
  { Da base so' se le' o texto: o outro lado dela pode ter sido gravado depois. }
  T := THugeDiff.Create;
  try
    T.Prepare(X.Base.Path[hdLeft], X.Path[hdLeft], X.Opt);
    T.Adopt(X.Base);
  except
    T.Free;
    raise;
  end;
  FBase := T;
end;

{ --- desfazer uma gravacao ---------------------------------------------------- }

{ Bytes que entram e que saem do lado S. }
procedure THugeDiff.SaveSums(S: THdSide; out ANew, AOld: Int64);
var
  I, E: Integer;
  Src: THdSide;
begin
  ANew := 0;
  AOld := 0;
  for I := 0 to FCount - 1 do
    if Saves(FBlocks[I], S, Src, E) then
    begin
      Inc(ANew, FBlocks[I].Len[Src]);
      Inc(AOld, FBlocks[I].Len[S]);
    end;
end;

function THugeDiff.SaveKeeps(S: THdSide; ABackup: Boolean): Int64;
var
  A, B: Int64;
begin
  Result := 0;
  { Com copia de seguranca, e' ela que volta. }
  if ABackup or not Ready then Exit;
  SaveSums(S, A, B);
  if (A > cFastPayload) or (B > UndoBytes) then Result := FInfo[S].Size;
end;

{ ACopy = False: quem chama preenche os blocos e os pontos a seguir. }
function THugeDiff.SnapTake(ACopy: Boolean): TObject;
var
  X: THdSnap;
  S: THdSide;
begin
  X := THdSnap.Create;
  X.Blocks := FBlocks;
  X.Count := FCount;
  if ACopy then FBlocks := Copy(FBlocks, 0, FCount);
  for S := hdLeft to hdRight do
  begin
    X.Points[S] := FPoints[S];
    X.PointCount[S] := FPointCount[S];
    if ACopy then FPoints[S] := Copy(FPoints[S], 0, FPointCount[S]);
  end;
  X.Need := FNeedRecompare;
  X.EndLine := FEndLine;
  X.EndOfs := FEndOfs;
  X.DiffTotal := FDiffTotal;
  X.DiffLines := FDiffLines;
  X.Undo := FUndo;
  X.Redo := FRedo;
  FUndo := TObjectList<THdUndo>.Create;
  FRedo := TObjectList<THdUndo>.Create;
  Result := X;
end;

procedure THugeDiff.SnapSwap(X: TObject);
var
  Now: THdSnap;
  Was: THdSnap;
  S: THdSide;
begin
  Was := THdSnap(X);
  Now := THdSnap(SnapTake(False));
  try
    FUndo.Free;
    FRedo.Free;
    FBlocks := Was.Blocks;
    FCount := Was.Count;
    for S := hdLeft to hdRight do
    begin
      FPoints[S] := Was.Points[S];
      FPointCount[S] := Was.PointCount[S];
      Was.Points[S] := Now.Points[S];
      Was.PointCount[S] := Now.PointCount[S];
    end;
    FNeedRecompare := Was.Need;
    FEndLine := Was.EndLine;
    FEndOfs := Was.EndOfs;
    FDiffTotal := Was.DiffTotal;
    FDiffLines := Was.DiffLines;
    FUndo := Was.Undo;
    FRedo := Was.Redo;
    Was.Blocks := Now.Blocks;
    Was.Count := Now.Count;
    Was.Need := Now.Need;
    Was.EndLine := Now.EndLine;
    Was.EndOfs := Now.EndOfs;
    Was.DiffTotal := Now.DiffTotal;
    Was.DiffLines := Now.DiffLines;
    Was.Undo := Now.Undo;
    Was.Redo := Now.Redo;
    Now.Undo := nil;
    Now.Redo := nil;
  finally
    Now.Free;
  end;
  Inc(FVersion);
end;

{ A comparacao guardada deixou de valer; os arquivos ainda podem voltar. AAll: nem eles. }
procedure THugeDiff.SnapDrop(AAll: Boolean);
var
  O: TObject;
begin
  if AAll then
  begin
    FSaveUndo.Clear;
    FSaveRedo.Clear;
    Exit;
  end;
  for O in FSaveUndo do FreeAndNil(THdSaved(O).Snap);
  for O in FSaveRedo do FreeAndNil(THdSaved(O).Snap);
end;

procedure THugeDiff.SnapLimit;
var
  I: Integer;
  N: Int64;
begin
  while FSaveUndo.Count > cUndoSaves do FSaveUndo.Delete(0);
  N := 0;
  for I := FSaveUndo.Count - 1 downto 0 do
    with THdSaved(FSaveUndo[I]) do
      if Assigned(Snap) then
      begin
        Inc(N, Snap.Count);
        { A ultima sempre volta na hora. }
        if (N > cUndoBlocks) and (I < FSaveUndo.Count - 1) then FreeAndNil(Snap);
      end;
end;

{ Troca os trechos e deixa em ARanges (TFastByteRanges) o que desfaz a troca. }
function THugeDiff.CommitRanges(S: THdSide; const ATermsBefore: Int64; const ABeforeSwap: TProc;
  AKeep: Boolean; var ARanges): THdSaveResult;
var
  Ranges: TFastByteRanges absolute ARanges;
  Back: TFastByteRanges;
  I: Integer;
  Shift: Int64;
  R: TFastEditResult;
  Space: EHdNoSpace;
begin
  Result := Default(THdSaveResult);
  Back := nil;
  if AKeep then
  begin
    SetLength(Back, Length(Ranges));
    Shift := 0;
    for I := 0 to High(Ranges) do
    begin
      if (I and 1023 = 0) and Assigned(FSaveStop) and FSaveStop() then
        raise EHdCancelled.Create('stopped');
      Back[I].Start0 := Ranges[I].Start0 + Shift;
      Back[I].End0 := Back[I].Start0 + Length(Ranges[I].Payload);
      Back[I].Payload := BytesOf(S, Ranges[I].Start0, Ranges[I].End0 - Ranges[I].Start0);
      Inc(Shift, Length(Ranges[I].Payload) - (Ranges[I].End0 - Ranges[I].Start0));
    end;
  end;
  CloseViews;
  try
    FastCommitRanges(FInfo[S].Path, FInfo[S].Term, Ranges, ATermsBefore, FInfo[S].Id, R,
      function: Boolean
      begin
        Result := Assigned(FSaveStop) and FSaveStop();
      end,
      procedure(const ADone, ATotal: Int64)
      begin
        if Assigned(FSaveProgress) then FSaveProgress(ADone, ATotal);
      end,
      ABeforeSwap);
  except
    on EFastEditCancelled do raise EHdCancelled.Create('stopped');
    on EFastEditFileChanged do raise EHdChanged.Create('file changed');
    on X: EFastEditNoSpace do
    begin
      Space := EHdNoSpace.Create('no space');
      Space.Needed := X.Needed;
      Space.FreeBytes := X.FreeBytes;
      raise Space;
    end;
  end;
  Result.IndexReady := R.IndexReady;
  Result.SameSize := R.Mode = femInPlace;
  Ranges := Back;
end;

function THugeDiff.BytesOf(S: THdSide; const AOfs, ALen: Int64): RawByteString;
var
  P: PByte;
  Av: NativeInt;
begin
  Result := '';
  if ALen <= 0 then Exit;
  P := ViewReader(S).Need(AOfs, ALen, Av);
  if Av < ALen then raise EHdChanged.Create('file changed');
  SetString(Result, PAnsiChar(P), ALen);
end;

function THugeDiff.CanUndoSave: Boolean;
begin
  Result := (State <> hsRunning) and (FUndo.Count = 0) and (FSaveUndo.Count > 0);
end;

function THugeDiff.CanRedoSave: Boolean;
begin
  Result := (State <> hsRunning) and (FRedo.Count = 0) and (FSaveRedo.Count > 0);
end;

function THugeDiff.UndoSavePath(AUndo: Boolean): string;
begin
  Result := '';
  if AUndo then
  begin
    if CanUndoSave then Result := THdSaved(FSaveUndo.Last).Path;
  end
  else if CanRedoSave then
    Result := THdSaved(FSaveRedo.Last).Path;
end;

function THugeDiff.UndoSave(const AStop: THdStop; const AProgress: THdProgress;
  const ABeforeSwap: TProc): THdSaveResult;
begin
  if not CanUndoSave then raise EHdError.Create('nothing to undo');
  Result := SwapSave(True, AStop, AProgress, ABeforeSwap);
end;

function THugeDiff.RedoSave(const AStop: THdStop; const AProgress: THdProgress;
  const ABeforeSwap: TProc): THdSaveResult;
begin
  if not CanRedoSave then raise EHdError.Create('nothing to redo');
  Result := SwapSave(False, AStop, AProgress, ABeforeSwap);
end;

function THugeDiff.SwapSave(AUndo: Boolean; const AStop: THdStop; const AProgress: THdProgress;
  const ABeforeSwap: TProc): THdSaveResult;
var
  From, Dest: TObjectList<TObject>;
  E: THdSaved;
  S, Q: THdSide;
  I: Integer;
  Old: string;
  L: TStringList;
  T: string;
  Was: THdBlocks;
begin
  if AUndo then
  begin
    From := FSaveUndo;
    Dest := FSaveRedo;
  end
  else
  begin
    From := FSaveRedo;
    Dest := FSaveUndo;
  end;
  E := THdSaved(From.Last);
  Result := Default(THdSaveResult);
  FStop := False;
  FSaveStop := AStop;
  FSaveProgress := AProgress;
  if SameText(FInfo[hdLeft].Path, E.Path) then S := hdLeft else S := hdRight;
  for Q := hdLeft to hdRight do
    if not SameFileInfo(FileInfoOf(FInfo[Q].Path), FInfo[Q].Id) then
      raise EHdChanged.Create('file changed');
  if Assigned(E.Kept) then
  begin
    if not FileExists(E.Kept.Path) then raise EHdUndoGone.Create('undo file missing');
    if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
    CloseViews;
    if Assigned(ABeforeSwap) then ABeforeSwap();
    { Refazer devolve a copia de seguranca ao nome que o usuario conhece. }
    if not AUndo and (E.Bak <> '') and not FileExists(E.Bak) then Old := E.Bak
    else Old := KeptNewPath(E.Path);
    E.Kept.Release;
    try
      KeptSwap(E.Path, E.Kept.Path, Old);
    except
      E.Kept.Hold;
      raise;
    end;
    E.Kept.Gone;
    FreeAndNil(E.Kept);
    E.Kept := TKeptFile.Create(Old, Old <> E.Bak);
    if (Old = E.Bak) then Result.BackupPath := Old;
  end
  else
  begin
    Result := CommitRanges(S, E.Terms, ABeforeSwap, True, E.Ranges);
  end;
  Result.Changed := True;
  CloseViews;
  Lock;
  try
    FInfo[S].Id := FileInfoOf(FInfo[S].Path);
    FInfo[S].Size := (Int64(FInfo[S].Id.nFileSizeHigh) shl 32) or FInfo[S].Id.nFileSizeLow;
    From.Extract(E);
    Dest.Add(E);
    if Assigned(E.Snap) then
    begin
      Was := FBlocks;
      SnapSwap(E.Snap);
      SpotsSwapped(Was, HdOther(S));
    end
    else
    begin
      FNeedRecompare := True;
      { Vai ser comparado de novo: valem as linhas do lado que nao mudou. }
      for I := 0 to High(Spots) do Spots[I].Side := HdOther(S);
    end;
    Inc(FVersion);
  finally
    Unlock;
  end;
  L := TStringList.Create;
  try
    for T in E.Journal do L.Add(T);
    FFHistoryAppendOpLines(E.Path, L);
  finally
    L.Free;
  end;
  E.Journal := ReverseJournal(E.Journal);
end;

{ --- relatorio ------------------------------------------------------------- }

procedure THugeDiff.ExportDiff(const AOut: string; AHtml: Boolean; const AStop: THdStop;
  const AProgress: THdProgress);
const
  cCtx = 3;
  cOutBuf = 4 * 1024 * 1024;
var
  Fs: TFileStream;
  Buf: TBytes;
  BufLen: NativeInt;
  I, J: Integer;
  B: THdBlock;
  First, Last: array[THdSide] of Int64;
  S: THdSide;
  N, MaxText: Integer;
  Done, Total: Int64;      { bytes dos blocos }

  procedure PutRaw(P: PByte; ALen: NativeInt);
  begin
    if ALen <= 0 then Exit;
    if BufLen + ALen > cOutBuf then
    begin
      if BufLen > 0 then Fs.WriteBuffer(Buf[0], BufLen);
      BufLen := 0;
    end;
    if ALen > cOutBuf then
    begin
      Fs.WriteBuffer(P^, ALen);
      Exit;
    end;
    Move(P^, Buf[BufLen], ALen);
    Inc(BufLen, ALen);
  end;

  procedure PutA(const T: RawByteString); inline;
  begin
    PutRaw(PByte(PAnsiChar(T)), Length(T));
  end;

  procedure Put(const T: string);
  begin
    PutA(UTF8Encode(T + #13#10));
  end;

  { Uma linha do arquivo em UTF-8; AEsc: para HTML. }
  procedure PutLine(Q: THdSide; const ARaw: RawByteString; AEsc: Boolean);
  var
    U: RawByteString;
    P: PByte;
    K, From, Cnt: NativeInt;
  begin
    U := ARaw;
    { Cortada, a ultima letra pode estar pela metade: a conversao resolve. }
    if (FInfo[Q].UnitLen > 1) or (HasHighBytes(PByte(PAnsiChar(U)), Length(U)) and
      (not IsUtf8Encoding(FInfo[Q].Enc) or (Length(U) >= MaxText))) then
      U := UTF8Encode(DecodeText(Q, ARaw));
    P := PByte(PAnsiChar(U));
    Cnt := Length(U);
    if not AEsc then
    begin
      PutRaw(P, Cnt);
      Exit;
    end;
    From := 0;
    for K := 0 to Cnt - 1 do
      case P[K] of
        Ord('&'), Ord('<'), Ord('>'):
          begin
            PutRaw(P + From, K - From);
            From := K + 1;
            case P[K] of
              Ord('&'): PutA('&amp;');
              Ord('<'): PutA('&lt;');
            else
              PutA('&gt;');
            end;
          end;
      end;
    PutRaw(P + From, Cnt - From);
  end;

  { Patch: a linha leva a quebra do proprio arquivo. }
  procedure PutPatch(Q: THdSide; ASign: AnsiChar; const ALine: Int64; const ARaw: RawByteString);
  var
    P: PByte;
    Av: NativeInt;
    Eol: Integer;
  begin
    PutRaw(@ASign, 1);
    PutLine(Q, ARaw, False);
    if FInfo[Q].Eol = #13#10 then PutA(#13#10) else PutA(#10);
    if (ALine = FEndLine[Q] - 1) and (FInfo[Q].Size >= FInfo[Q].UnitLen) then
    begin
      P := ViewReader(Q).Need(FInfo[Q].Size - FInfo[Q].UnitLen, FInfo[Q].UnitLen, Av);
      StripEol(P, FInfo[Q].UnitLen, FInfo[Q], Eol);
      if Eol = 0 then PutA('\ No newline at end of file'#10);
    end;
  end;

  function Esc(const T: string): string;
  begin
    Result := StringReplace(T, '&', '&amp;', [rfReplaceAll]);
    Result := StringReplace(Result, '<', '&lt;', [rfReplaceAll]);
    Result := StringReplace(Result, '>', '&gt;', [rfReplaceAll]);
  end;

  { Linhas [L1, L2) e [R1, R2). ACls: 0 iguais, 1 diferentes. }
  procedure Lines(const L1, L2, R1, R2: Int64; ACls: Integer);
  const
    cPage = 1000;
  var
    A, C, NL, NR: Int64;
    X, Y: TArray<RawByteString>;
    K, M: Integer;
    Has1, Has2: Boolean;
  begin
    A := L1;
    C := R1;
    while (A < L2) or (C < R2) do
    begin
      if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
      NL := Min(L2 - A, Int64(cPage));
      NR := Min(R2 - C, Int64(cPage));
      X := ReadLines(hdLeft, A, Integer(NL), MaxText);
      Y := ReadLines(hdRight, C, Integer(NR), MaxText);
      if not AHtml then
      begin
        for K := 0 to High(X) do
          PutPatch(hdLeft, AnsiChar(IfThen(ACls = 0, Ord(' '), Ord('-'))), A + K, X[K]);
        if ACls <> 0 then
          for K := 0 to High(Y) do
            PutPatch(hdRight, '+', C + K, Y[K]);
      end
      else
      begin
        M := Max(Length(X), Length(Y));
        for K := 0 to M - 1 do
        begin
          Has1 := K < Length(X);
          Has2 := K < Length(Y);
          if ACls = 0 then PutA('<tr><th>') else PutA('<tr class="d"><th>');
          if Has1 then PutA(RawByteString(IntToStr(A + K)));
          if Has1 or (ACls = 0) then PutA('</th><td>') else PutA('</th><td class="g">');
          if Has1 then PutLine(hdLeft, X[K], True);
          PutA('</td><th>');
          if Has2 then PutA(RawByteString(IntToStr(C + K)));
          if Has2 or (ACls = 0) then PutA('</th><td>') else PutA('</th><td class="g">');
          if Has2 then PutLine(hdRight, Y[K], True);
          PutA('</td></tr>'#13#10);
        end;
      end;
      if ACls <> 0 then
      begin
        { Em bytes: um unico bloco pode ter varios GB. }
        for K := 0 to High(X) do Inc(Done, Length(X[K]));
        for K := 0 to High(Y) do Inc(Done, Length(Y[K]));
        if Assigned(AProgress) then AProgress(Min(Done, Total), Total);
      end;
      if (Length(X) < NL) or (Length(Y) < NR) then Break;
      Inc(A, NL);
      Inc(C, NR);
    end;
  end;

begin
  if State = hsRunning then raise EHdError.Create('compare first');
  { Os blocos ignorados tambem entram: sem eles as linhas dos dois lados deixam de casar. }
  N := FCount;
  if AHtml then MaxText := 64 * 1024 else MaxText := cMaxLineBytes;
  Done := 0;
  Total := 0;
  for I := 0 to N - 1 do Inc(Total, FBlocks[I].Len[hdLeft] + FBlocks[I].Len[hdRight]);
  SetLength(Buf, cOutBuf);
  BufLen := 0;
  Fs := TFileStream.Create(AOut, fmCreate);
  try
    try
      if AHtml then
      begin
        Put('<!DOCTYPE html><html><head><meta charset="utf-8"><title>' +
          Esc(ExtractFileName(FInfo[hdLeft].Path) + ' / ' + ExtractFileName(FInfo[hdRight].Path)) +
          '</title><style>body{font:13px Segoe UI,Arial,sans-serif}table{border-collapse:collapse;' +
          'width:100%;table-layout:fixed;direction:ltr}th{width:90px;color:#777;font-weight:normal;' +
          'text-align:right;padding:0 6px;background:#f4f4f4;vertical-align:top}');
        Put('td{font-family:Consolas,monospace;white-space:pre-wrap;word-break:break-all;' +
          'padding:0 4px;vertical-align:top}.d td{background:#efcb05}.d td.g{background:#c0c0c0}' +
          '.s td{background:#dde6f0;height:6px}</style></head><body><table>');
        Put('<tr><th></th><td><b>' + Esc(FInfo[hdLeft].Path) + '</b></td><th></th><td><b>' +
          Esc(FInfo[hdRight].Path) + '</b></td></tr>');
      end
      else
      begin
        Put('--- ' + FInfo[hdLeft].Path);
        Put('+++ ' + FInfo[hdRight].Path);
      end;
      I := 0;
      while I < N do
      begin
        J := I;
        while (J + 1 < N) and (FBlocks[J + 1].Line[hdLeft] - FBlocks[J].Line[hdLeft] -
          FBlocks[J].Count[hdLeft] <= 2 * cCtx) do
          Inc(J);
        for S := hdLeft to hdRight do
        begin
          First[S] := FBlocks[I].Line[S];
          Last[S] := FBlocks[J].Line[S] + FBlocks[J].Count[S];
        end;
        { Contexto antes/depois: linhas iguais, mesma quantidade nos dois lados. }
        B.Count[hdLeft] := Min(Int64(cCtx), Min(First[hdLeft], First[hdRight]) - 1);
        B.Count[hdRight] := Min(Int64(cCtx), Min(FEndLine[hdLeft] - Last[hdLeft],
          FEndLine[hdRight] - Last[hdRight]));
        if AHtml then
          Put('<tr class="s"><th></th><td></td><th></th><td></td></tr>')
        else
          Put(Format('@@ -%d,%d +%d,%d @@', [First[hdLeft] - B.Count[hdLeft],
            Last[hdLeft] - First[hdLeft] + B.Count[hdLeft] + B.Count[hdRight],
            First[hdRight] - B.Count[hdLeft],
            Last[hdRight] - First[hdRight] + B.Count[hdLeft] + B.Count[hdRight]]));
        Lines(First[hdLeft] - B.Count[hdLeft], First[hdLeft],
          First[hdRight] - B.Count[hdLeft], First[hdRight], 0);
        while I <= J do
        begin
          with FBlocks[I] do
            Lines(Line[hdLeft], Line[hdLeft] + Count[hdLeft],
              Line[hdRight], Line[hdRight] + Count[hdRight], 1);
          Inc(I);
          if I <= J then
            Lines(FBlocks[I - 1].Line[hdLeft] + FBlocks[I - 1].Count[hdLeft], FBlocks[I].Line[hdLeft],
              FBlocks[I - 1].Line[hdRight] + FBlocks[I - 1].Count[hdRight], FBlocks[I].Line[hdRight], 0);
        end;
        Lines(Last[hdLeft], Last[hdLeft] + B.Count[hdRight],
          Last[hdRight], Last[hdRight] + B.Count[hdRight], 0);
      end;
      if AHtml then Put('</table></body></html>');
      if BufLen > 0 then Fs.WriteBuffer(Buf[0], BufLen);
      if Assigned(AProgress) then AProgress(Total, Total);
    finally
      Fs.Free;
    end;
  except
    System.SysUtils.DeleteFile(AOut);
    raise;
  end;
end;

end.
