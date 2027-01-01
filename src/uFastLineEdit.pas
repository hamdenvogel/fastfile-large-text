unit uFastLineEdit;

{
  Edicao rapida de linhas em ficheiros grandes (inserir, substituir, apagar).

  A linha alvo e encontrada por uLineLocator, que so usa o indice se temp_index.meta
  descrever este ficheiro (caminho, tamanho e data). Depois escolhe o modo mais barato:

  - femInPlace: o conteudo novo tem o mesmo tamanho e os terminadores nas mesmas
    posicoes; grava so esses bytes. Os indices continuam validos.
  - femShift: desloca o sufixo dentro do proprio ficheiro. O diario guarda o sufixo
    inteiro a partir da primeira alteracao, para a recuperacao repor o original byte
    a byte. Sem espaco para esse diario, o sufixo anda em blocos, cada um copiado
    antes de ser deslocado.
  - femRewrite: alteracao na metade inicial, ou sufixo grande ao encolher: copia
    prefixo+payload+sufixo para um temporario no mesmo volume e renomeia (original
    intacto ate ao fim).

  femInPlace e femShift alteram o ficheiro original. Antes disso gravam um arquivo de recuperacao
  (.ffj em fastfile_temp); se a aplicacao cair a meio, RecoverInterruptedFastEdits
  (no arranque) repoe o original.

  Em femShift e femRewrite os indices sao reconstruidos na mesma passada: os
  registos antes da linha alvo sao copiados dos indices antigos e os restantes sao
  gerados por TLineIndexStreamBuilder a partir dos bytes que ja estao em memoria.
  Assim nao e preciso reindexar o ficheiro depois da edicao.
}

interface

uses
  Windows, SysUtils, Classes;

const
  { Abaixo disto o caminho completo de TEditFileThread ja e instantaneo. }
  FAST_EDIT_MIN_BYTES = Int64(32) * 1024 * 1024;

type
  TFastEditKind = (fekInsert, fekReplace, fekDelete);
  TFastEditMode = (femNone, femInPlace, femShift, femRewrite);

  EFastEditCancelled = class(Exception);
  EFastEditFileChanged = class(EInvalidOpException);
  EFastEditNoSpace = class(Exception)
  public
    Needed, FreeBytes: Int64;
  end;

  TFastEditRequest = record
    FileName: string;
    Kind: TFastEditKind;
    { 1-based. Inserir: antes desta linha; < 1 ou alem do EOF = anexar no fim. }
    TargetLine: Int64;
    { Linhas antigas afetadas (apagar); substituir usa sempre 1. }
    SpanLines: Int64;
    { Bytes novos ja codificados, cada linha com o seu terminador. }
    Payload: RawByteString;
    TermByte: Byte;
  end;

  TFastEditResult = record
    Mode: TFastEditMode;
    { Substituir: False quando a linha alvo nao existe (nada foi alterado). }
    TargetExists: Boolean;
    { Linhas reais antes da edicao (sem a linha vazia apos o ultimo terminador). }
    ExistingLines: Int64;
    { Primeira linha afetada, sem terminador (texto antigo para historico/undo). }
    OldFirstLine: RawByteString;
    SizeBefore: Int64;
    SizeAfter: Int64;
    { Semantica do leitor (TReadFileThread): terminadores + 1. }
    LineCountAfter: Int64;
    { False: dados gravados mas os indices nao puderam ser substituidos (reindexar). }
    IndexReady: Boolean;
    LocateMs: Int64;
    DataMs: Int64;
    { Telemetria: sufixo deslocado / bytes no arquivo de recuperacao / debito efectivo. }
    SuffixBytes: Int64;
    RecoveryBytes: Int64;
    Mbps: Double;
  end;

  TFastEditProgress = reference to procedure(const ADone, ATotal: Int64);
  TFastEditShouldStop = reference to function: Boolean;

{ Devolve False sem alterar nada quando o caminho rapido nao se aplica (ficheiro
  pequeno, indice ausente ou desatualizado, linha a apagar inexistente); o chamador
  usa entao o caminho completo. Devolve True quando tratou o pedido.
  Levanta EFastEditCancelled se cancelado antes de alterar o ficheiro, e Exception
  em erro de E/S (o ficheiro fica intacto ou e reposto a partir do arquivo de recuperacao). }
function TryFastLineEdit(const AReq: TFastEditRequest; out ARes: TFastEditResult;
  const AShouldStop: TFastEditShouldStop; const AOnProgress: TFastEditProgress): Boolean;

{ Replace [AStart0, AEnd0) using byte bounds obtained from the exact index.
  The file identity, size and write time must still match AExpectedFile.
  The caller must rebuild its line index after a successful edit. }
procedure FastEditByteRange(const AFileName: string; const AStart0, AEnd0: Int64;
  const APayload: RawByteString; const AExpectedFile: TByHandleFileInformation;
  out ARes: TFastEditResult; const AShouldStop: TFastEditShouldStop;
  const AOnProgress: TFastEditProgress);

type
  TFastByteRange = record
    Start0, End0: Int64;
    Payload: RawByteString;
  end;
  TFastByteRanges = TArray<TFastByteRange>;

{ Ordered, non-overlapping byte ranges, all relative to the original file.
  The caller must rebuild its line index after a successful edit. }
procedure FastEditByteRanges(const AFileName: string; const ARanges: TFastByteRanges;
  const AExpectedFile: TByHandleFileInformation; out ARes: TFastEditResult;
  const AShouldStop: TFastEditShouldStop; const AOnProgress: TFastEditProgress);

{ Varios intervalos (ordenados, sem sobreposicao, bytes do ficheiro original) com o
  original sempre recuperavel: diario do sufixo quando a alteracao fica perto do fim,
  senao temporario + rename. Nunca desloca o sufixo sem diario.
  ATermsBefore: terminadores antes do primeiro intervalo; se temp_index.meta descrever
  este ficheiro, o indice de linhas sai pronto na mesma passada (ARes.IndexReady).
  -1 = nao manter o indice.
  ABeforeSwap: antes de trocar o ficheiro ou o indice; quem os tiver abertos fecha-os.
  Levanta EFastEditCancelled, EFastEditFileChanged ou EFastEditNoSpace com o ficheiro intacto. }
procedure FastCommitRanges(const AFileName: string; const ATermByte: Byte;
  const ARanges: TFastByteRanges; const ATermsBefore: Int64;
  const AExpectedFile: TByHandleFileInformation; out ARes: TFastEditResult;
  const AShouldStop: TFastEditShouldStop; const AOnProgress: TFastEditProgress;
  const ABeforeSwap: TProc);

type
  { Mesclar linhas: uma linha substituida por Payload (bytes novos com terminador). }
  TFastReplaceEntry = record
    Line: Int64;
    Payload: RawByteString;
  end;
  TFastReplaceEntries = TArray<TFastReplaceEntry>;

{ Substitui varias linhas numa so passada. AEntries ordenadas por Line, sem
  repetidos. Linhas alem do fim sao anexadas, precedidas de linhas vazias (AEol)
  ate ao numero pedido. Mesmo contrato de TryFastLineEdit. }
function TryFastMultiReplace(const AFileName: string; const ATermByte: Byte;
  const AEol: RawByteString; const AEntries: TFastReplaceEntries;
  out ARes: TFastEditResult; const AShouldStop: TFastEditShouldStop;
  const AOnProgress: TFastEditProgress): Boolean;

{ Repoe ficheiros cuja edicao no proprio ficheiro foi interrompida. Chamar no
  arranque, antes de abrir ficheiros. Devolve o numero de ficheiros repostos. }
function RecoverInterruptedFastEdits: Integer;

implementation

uses uAppLog,
  Math, System.Threading, UnConsts, UnBufferedTextWriter, uLineIndexScan, uFastFilePaths,
  UnUtils, ThreadFileLog, uLineLocator, uBlockTotals;

const
  {$IFDEF WIN64}
  COPY_BLOCK_BYTES = 64 * 1024 * 1024;
  {$ELSE}
  COPY_BLOCK_BYTES = 16 * 1024 * 1024;
  {$ENDIF}
  { ~CKPT_INTERVAL linhas tipicas; saltos curtos (mescla) nao leem 1 MB cada. }
  OLD_LINE_CAPTURE_MAX = 16 * 1024 * 1024;
  IN_PLACE_MAX_BYTES = 64 * 1024 * 1024;
  FREE_SPACE_MARGIN = Int64(64) * 1024 * 1024;
  MAX_FAST_EDIT_LINES = Int64(1900000000);
  IN_PLACE_OPEN_RETRIES = 8;
  IN_PLACE_OPEN_SLEEP_MS = 50;
  RECOVERY_MAGIC_V1: array[0..3] of AnsiChar = 'FFJ1';
  RECOVERY_MAGIC_V2: array[0..3] of AnsiChar = 'FFJ2';
  RECOVERY_MAGIC_V3: array[0..3] of AnsiChar = 'FFJ3';
  RECOVERY_MAGIC_V4: array[0..3] of AnsiChar = 'FFJ4';
  RECOVERY_FILE_EXT = '.ffj';
  RECOVERY_STATE_OFFSET = 4;
  RECOVERY_STATE_WRITING = 0;
  RECOVERY_STATE_COMMITTED = 1;
  RECOVERY_STATE_DONE = 2;

type
  EFastEditNotApplicable = class(Exception);

  TLineLoc = record
    Offset0: Int64;
    TermsBefore: Int64;
  end;

  { Linha antiga [S, E) substituida por FEntries[Entry]. }
  TReplaceSpan = record
    S: Int64;
    E: Int64;
    Entry: Integer;
  end;

  TFastLineEditor = class
  private
    FReq: TFastEditRequest;
    FPath: string;
    FSize: Int64;
    FMetaLines: Int64;
    FCkptPath: string;
    FDensePath: string;
    FUseDense: Boolean;
    FCkptCount: Int64;
    FSrc: TStream;
    FCkpt: TFileStream;
    FBuf: TBytes;
    FBuf2: TBytes;
    FPending: ITask;
    FWriteError: string;
    FShouldStop: TFastEditShouldStop;
    FOnProgress: TFastEditProgress;
    FProgressDone: Int64;
    FProgressTotal: Int64;
    FCkptTmp: string;
    FDenseTmp: string;
    FCkptW: TBufferedTextWriter;
    FDenseW: TBufferedTextWriter;
    FBuilder: TLineIndexStreamBuilder;
    FRecoveryDataOffset: Int64;
    FRecoveryBytes: Int64;
    FEntries: TFastReplaceEntries;
    FSpans: TArray<TReplaceSpan>;
    FAppend: RawByteString;
    FFirstStart: Int64;
    FCheckIdentity: Boolean;
    FExpected: TByHandleFileInformation;
    FLocator: TLineLocator;
    FBlockShift: Boolean;
    procedure Validate;
    function ReadIndexRecord(AStream: TStream; const AIndex: Int64): Int64;
    function ReadByteAt(const AOffset: Int64): Byte;
    function LocateLine(const ALine: Int64): TLineLoc;
    function LocateLineFrom(const AFrom: TLineLoc; const ALine: Int64): TLineLoc;
    function CaptureFirstLine(const AStart, AEnd: Int64): RawByteString;
    function SameTermLayout(const AStart: Int64): Boolean;
    function SameTermLayoutAt(const AStart: Int64; const APayload: RawByteString): Boolean;
    procedure WritePiece(ADst: TStream; const APiece: RawByteString; var AOutPos: Int64);
    procedure WriteStitched(ASrc: TStream; const AShift: Int64; ADst: TStream;
      const ACancellable: Boolean; const AStopAt: Int64);
    procedure CheckStop;
    procedure Progress(const ABytes: Int64);
    procedure BeginIndexes(const ATermsBefore: Int64);
    procedure CopyIndexPrefix(const ASrcPath: string; const ARecords: Int64;
      AWriter: TBufferedTextWriter);
    function CommitIndexes: Boolean;
    procedure DiscardIndexes;
    procedure StartWrite(ADst: TStream; const APos: Int64; const ABuf: TBytes;
      const ALen: Integer);
    procedure WaitWrite;
    procedure WaitWriteQuiet;
    procedure CopyRange(ASrc: TStream; AFrom, ATo: Int64; ADst: TStream;
      const AFeedFrom, AFeedDelta: Int64; const ACancellable: Boolean);
    function NewRecoveryFilePath: string;
    function WriteRecoveryFile(const AStart, ABackupEnd, AOldSize, AFeedFrom,
      AFeedDelta: Int64): TStream;
    function WriteSparseRecoveryFile: TStream;
    function WriteBlockRecoveryFile: TStream;
    procedure AppendRecoveryBlock(ARecovery: TStream; const AStart, ALen: Int64);
    procedure MoveSuffix(ATarget: TStream; const AFrom, AOldSize, ADelta: Int64);
    procedure MoveSuffixBlocks(ATarget: TStream; ARecovery: TStream;
      const AFrom, AOldSize, ADelta: Int64);
    procedure FeedFileRange(const AFrom, ATo, AOutDelta: Int64);
    function CountTermsInRange(const AFrom, ATo: Int64): Int64;
    function CountTermsInPayload(const APayload: RawByteString): Int64;
    procedure ApplyShift(ATarget: TStream; const AStart, AEnd, ADelta: Int64);
    procedure BuildShiftedIndexTail(const AEnd, ADelta: Int64;
      const AOldSpanTerms, APayloadTerms: Int64);
    procedure RestoreFailedEdit(var ARecoveryStream: TStream; var ATarget: TStream);
    procedure RunRewrite(const AStart, AEnd: Int64);
    procedure RunByteRange(const AStart0, AEnd0: Int64;
      const AExpectedFile: TByHandleFileInformation; var ARes: TFastEditResult);
    procedure RunByteRanges(const ARanges: TFastByteRanges;
      const AExpectedFile: TByHandleFileInformation; var ARes: TFastEditResult);
    procedure CheckExpectedFile(ATarget: TStream;
      const AExpectedFile: TByHandleFileInformation; out AActual: TByHandleFileInformation);
    procedure InvalidateMatchingIndex(const AActual: TByHandleFileInformation);
    function OpenTargetReadWrite: TStream;
    procedure FillTelemetry(var ARes: TFastEditResult; const ASuffix: Int64);
    procedure CommitSpans(const ATermsBefore, ADelta: Int64; const AAllSame, AKeepIndex: Boolean;
      const ABeforeSwap: TProc; var ARes: TFastEditResult);
  public
    constructor Create(const AReq: TFastEditRequest;
      const AShouldStop: TFastEditShouldStop; const AOnProgress: TFastEditProgress);
    destructor Destroy; override;
    procedure Run(var ARes: TFastEditResult);
    procedure RunMulti(const AEntries: TFastReplaceEntries; const AEol: RawByteString;
      var ARes: TFastEditResult);
    procedure RunCommit(const ARanges: TFastByteRanges; const ATermsBefore: Int64;
      const AExpectedFile: TByHandleFileInformation; const ABeforeSwap: TProc;
      var ARes: TFastEditResult);
  end;

{ ============================================================================ }
{ Arquivo de recuperacao                                                                       }
{ ============================================================================ }

type
  { CreateFileW + FILE_FLAG_SEQUENTIAL_SCAN; fecha o handle no Destroy. }
  TSeqFileStream = class(THandleStream)
  public
    constructor CreatePath(const APath: string; AAccess, AShare, ADisposition,
      AFlags: DWORD);
    destructor Destroy; override;
  end;

constructor TSeqFileStream.CreatePath(const APath: string; AAccess, AShare,
  ADisposition, AFlags: DWORD);
var
  H: THandle;
  LongPath: string;
begin
  if (Length(APath) >= 2) and (APath[2] = ':') then
    LongPath := '\\?\' + APath
  else
    LongPath := APath;
  H := CreateFileW(PWideChar(LongPath), AAccess, AShare, nil, ADisposition,
    AFlags or FILE_ATTRIBUTE_NORMAL, 0);
  if H = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  inherited Create(H);
end;

destructor TSeqFileStream.Destroy;
var
  H: THandle;
begin
  H := Handle;
  inherited Destroy;
  if (H <> 0) and (H <> INVALID_HANDLE_VALUE) then
    CloseHandle(H);
end;

function StreamHandle(AStream: TStream): THandle;
begin
  if AStream is THandleStream then
    Result := THandleStream(AStream).Handle
  else
    Result := INVALID_HANDLE_VALUE;
end;

procedure FlushStream(AStream: TStream);
var
  H: THandle;
begin
  H := StreamHandle(AStream);
  if (H <> INVALID_HANDLE_VALUE) and not FlushFileBuffers(H) then
    RaiseLastOSError;
end;

function OpenSeqRead(const APath: string): TStream;
begin
  Result := TSeqFileStream.CreatePath(APath, GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, OPEN_EXISTING,
    FILE_FLAG_SEQUENTIAL_SCAN);
end;

function OpenSeqReadWrite(const APath: string): TStream;
begin
  Result := TSeqFileStream.CreatePath(APath, GENERIC_READ or GENERIC_WRITE,
    FILE_SHARE_READ, OPEN_EXISTING, FILE_FLAG_SEQUENTIAL_SCAN);
end;

function OpenSeqCreate(const APath: string): TStream;
begin
  Result := TSeqFileStream.CreatePath(APath, GENERIC_READ or GENERIC_WRITE,
    0, CREATE_ALWAYS, FILE_FLAG_SEQUENTIAL_SCAN);
end;

procedure WriteRecoveryHeader(AStream: TStream; const ATarget: string;
  const AStart, ABackupEnd, AOldSize: Int64; const ASparse: Boolean = False);
var
  State, PathLen: Integer;
begin
  if ASparse then
    AStream.WriteBuffer(RECOVERY_MAGIC_V3[0], 4)
  else
    AStream.WriteBuffer(RECOVERY_MAGIC_V2[0], 4);
  State := RECOVERY_STATE_WRITING;
  AStream.WriteBuffer(State, SizeOf(State));
  AStream.WriteBuffer(AStart, SizeOf(AStart));
  AStream.WriteBuffer(ABackupEnd, SizeOf(ABackupEnd));
  AStream.WriteBuffer(AOldSize, SizeOf(AOldSize));
  PathLen := Length(ATarget);
  AStream.WriteBuffer(PathLen, SizeOf(PathLen));
  if PathLen > 0 then
    AStream.WriteBuffer(ATarget[1], PathLen * SizeOf(Char));
end;

function ReadRecoveryHeader(AStream: TStream; out ATarget: string;
  out AStart, ABackupEnd, AOldSize: Int64; out AState: Integer;
  out ASparse: Boolean): Boolean;
var
  Magic: array[0..3] of AnsiChar;
  PathLen: Integer;
  V2: Boolean;
begin
  Result := False;
  ATarget := '';
  AStart := 0;
  ABackupEnd := 0;
  AOldSize := 0;
  AState := RECOVERY_STATE_WRITING;
  ASparse := False;
  AStream.Position := 0;
  if AStream.Read(Magic[0], 4) <> 4 then Exit;
  ASparse := CompareMem(@Magic[0], @RECOVERY_MAGIC_V3[0], 4);
  V2 := ASparse or CompareMem(@Magic[0], @RECOVERY_MAGIC_V2[0], 4);
  if (not V2) and (not CompareMem(@Magic[0], @RECOVERY_MAGIC_V1[0], 4)) then Exit;
  if AStream.Read(AState, SizeOf(AState)) <> SizeOf(AState) then Exit;
  if AStream.Read(AStart, SizeOf(AStart)) <> SizeOf(AStart) then Exit;
  if V2 then
  begin
    if AStream.Read(ABackupEnd, SizeOf(ABackupEnd)) <> SizeOf(ABackupEnd) then Exit;
    if AStream.Read(AOldSize, SizeOf(AOldSize)) <> SizeOf(AOldSize) then Exit;
  end
  else
  begin
    if AStream.Read(AOldSize, SizeOf(AOldSize)) <> SizeOf(AOldSize) then Exit;
    ABackupEnd := AOldSize;
  end;
  if AStream.Read(PathLen, SizeOf(PathLen)) <> SizeOf(PathLen) then Exit;
  if (PathLen <= 0) or (PathLen > 32767) then Exit;
  SetLength(ATarget, PathLen);
  if AStream.Read(ATarget[1], PathLen * SizeOf(Char)) <> PathLen * SizeOf(Char) then Exit;
  Result := (AStart >= 0) and (ABackupEnd >= AStart) and (AOldSize >= ABackupEnd);
end;

procedure SetRecoveryState(AStream: TStream; const AState: Integer);
begin
  AStream.Position := RECOVERY_STATE_OFFSET;
  AStream.WriteBuffer(AState, SizeOf(AState));
  FlushStream(AStream);
end;

{ ARecoveryStream posicionado no inicio dos dados (logo apos o cabecalho). Repoe
  [AStart, ABackupEnd) e trunca/estende o ficheiro para AOldSize. }
procedure RestoreFromRecoveryFile(ARecoveryStream: TStream; const ATarget: string;
  const AStart, ABackupEnd, AOldSize: Int64);
var
  T: TStream;
  Buf: TBytes;
  N: Integer;
  Pos: Int64;
begin
  SetLength(Buf, Min(COPY_BLOCK_BYTES, 8 * 1024 * 1024));
  T := OpenSeqReadWrite(ATarget);
  try
    Pos := AStart;
    while Pos < ABackupEnd do
    begin
      N := Integer(Min(Int64(Length(Buf)), ABackupEnd - Pos));
      ARecoveryStream.ReadBuffer(Buf[0], N);
      T.Position := Pos;
      T.WriteBuffer(Buf[0], N);
      Inc(Pos, N);
    end;
    T.Size := AOldSize;
    FlushStream(T);
  finally
    T.Free;
  end;
end;

function ReadBlockRecoveryHeader(AStream: TStream; out ATarget: string;
  out AOldSize: Int64; out AState: Integer): Boolean;
var
  Magic: array[0..3] of AnsiChar;
  PathLen: Integer;
begin
  Result := False;
  ATarget := '';
  AOldSize := 0;
  AState := RECOVERY_STATE_WRITING;
  AStream.Position := 0;
  if AStream.Read(Magic[0], 4) <> 4 then Exit;
  if not CompareMem(@Magic[0], @RECOVERY_MAGIC_V4[0], 4) then Exit;
  if AStream.Read(AState, SizeOf(AState)) <> SizeOf(AState) then Exit;
  if AStream.Read(AOldSize, SizeOf(AOldSize)) <> SizeOf(AOldSize) then Exit;
  if AStream.Read(PathLen, SizeOf(PathLen)) <> SizeOf(PathLen) then Exit;
  if (PathLen <= 0) or (PathLen > 32767) or (AOldSize < 0) then Exit;
  SetLength(ATarget, PathLen);
  if AStream.Read(ATarget[1], PathLen * SizeOf(Char)) <> PathLen * SizeOf(Char) then Exit;
  Result := True;
end;

procedure WriteBlockRecoveryHeader(AStream: TStream; const ATarget: string;
  const AOldSize: Int64);
var
  State, PathLen: Integer;
begin
  AStream.WriteBuffer(RECOVERY_MAGIC_V4[0], 4);
  State := RECOVERY_STATE_WRITING;
  AStream.WriteBuffer(State, SizeOf(State));
  AStream.WriteBuffer(AOldSize, SizeOf(AOldSize));
  PathLen := Length(ATarget);
  AStream.WriteBuffer(PathLen, SizeOf(PathLen));
  if PathLen > 0 then
    AStream.WriteBuffer(ATarget[1], PathLen * SizeOf(Char));
end;

procedure RestoreBlockRecoveryFile(ARecoveryStream: TStream; const ATarget: string;
  const AOldSize: Int64);
var
  T: TStream;
  Buf: TBytes;
  Start, Len, Left, DataLeft: Int64;
  N: Integer;
begin
  SetLength(Buf, Min(COPY_BLOCK_BYTES, 8 * 1024 * 1024));
  T := OpenSeqReadWrite(ATarget);
  try
    while ARecoveryStream.Position < ARecoveryStream.Size do
    begin
      DataLeft := ARecoveryStream.Size - ARecoveryStream.Position;
      { Bloco incompleto no fim: a queda ocorreu antes de o original ser deslocado. }
      if DataLeft < 16 then Break;
      ARecoveryStream.ReadBuffer(Start, SizeOf(Start));
      ARecoveryStream.ReadBuffer(Len, SizeOf(Len));
      if (Start < 0) or (Len < 0) or (Start > AOldSize) or (Len > AOldSize - Start) then
        raise Exception.Create('Invalid block edit recovery file range');
      if Len > ARecoveryStream.Size - ARecoveryStream.Position then Break;
      T.Position := Start;
      Left := Len;
      while Left > 0 do
      begin
        N := Integer(Min(Int64(Length(Buf)), Left));
        ARecoveryStream.ReadBuffer(Buf[0], N);
        T.WriteBuffer(Buf[0], N);
        Dec(Left, N);
      end;
    end;
    T.Size := AOldSize;
    FlushStream(T);
  finally
    T.Free;
  end;
end;

procedure RestoreSparseRecoveryFile(ARecoveryStream: TStream; const ATarget: string;
  const AOldSize: Int64);
var
  T: TStream;
  Buf: TBytes;
  Count, I, N: Integer;
  DataStart, Start, Len, PrevEnd, Left: Int64;
begin
  ARecoveryStream.ReadBuffer(Count, SizeOf(Count));
  if (Count < 0) or (Count > (ARecoveryStream.Size - ARecoveryStream.Position) div 16) then
    raise Exception.Create('Invalid sparse edit recovery file');
  DataStart := ARecoveryStream.Position;
  PrevEnd := 0;
  for I := 0 to Count - 1 do
  begin
    ARecoveryStream.ReadBuffer(Start, SizeOf(Start));
    ARecoveryStream.ReadBuffer(Len, SizeOf(Len));
    if (Start < PrevEnd) or (Start > AOldSize) or (Len < 0) or
       (Len > AOldSize - Start) or (Len > ARecoveryStream.Size - ARecoveryStream.Position) then
      raise Exception.Create('Invalid sparse edit recovery file range');
    PrevEnd := Start + Len;
    ARecoveryStream.Position := ARecoveryStream.Position + Len;
  end;
  if ARecoveryStream.Position <> ARecoveryStream.Size then
    raise Exception.Create('Invalid sparse edit recovery file length');

  SetLength(Buf, Min(COPY_BLOCK_BYTES, 8 * 1024 * 1024));
  T := OpenSeqReadWrite(ATarget);
  try
    ARecoveryStream.Position := DataStart;
    for I := 0 to Count - 1 do
    begin
      ARecoveryStream.ReadBuffer(Start, SizeOf(Start));
      ARecoveryStream.ReadBuffer(Len, SizeOf(Len));
      T.Position := Start;
      Left := Len;
      while Left > 0 do
      begin
        N := Integer(Min(Int64(Length(Buf)), Left));
        ARecoveryStream.ReadBuffer(Buf[0], N);
        T.WriteBuffer(Buf[0], N);
        Dec(Left, N);
      end;
    end;
    T.Size := AOldSize;
    FlushStream(T);
  finally
    T.Free;
  end;
end;

function RecoverInterruptedFastEdits: Integer;
var
  Dir, RecoveryPath, Target: string;
  SR: TSearchRec;
  RecoveryStream: TFileStream;
  Start, BackupEnd, OldSize: Int64;
  State: Integer;
  Restored, Drop, Sparse, Blocks: Boolean;
begin
  Result := 0;
  Dir := FastFileTempDir;
  if not DirectoryExists(Dir) then Exit;
  if FindFirst(Dir + '*' + RECOVERY_FILE_EXT, faAnyFile, SR) <> 0 then Exit;
  try
    repeat
      if (SR.Attr and faDirectory) <> 0 then Continue;
      RecoveryPath := Dir + SR.Name;
      try
        { Exclusivo: um arquivo de recuperacao ainda aberto pertence a uma edicao em curso. }
        RecoveryStream := TFileStream.Create(RecoveryPath, fmOpenRead or fmShareExclusive);
      except
        Continue;
      end;
      Restored := False;
      Drop := True;
      try
        try
          Blocks := ReadBlockRecoveryHeader(RecoveryStream, Target, OldSize, State);
          if Blocks then
          begin
            if (State = RECOVERY_STATE_COMMITTED) and FileExists(Target) then
            begin
              RestoreBlockRecoveryFile(RecoveryStream, Target, OldSize);
              Restored := True;
            end;
          end
          else if ReadRecoveryHeader(RecoveryStream, Target, Start, BackupEnd, OldSize, State, Sparse) and
             (State = RECOVERY_STATE_COMMITTED) then
          begin
            if FileExists(Target) then
            begin
              if Sparse then
                RestoreSparseRecoveryFile(RecoveryStream, Target, OldSize)
              else
                RestoreFromRecoveryFile(RecoveryStream, Target, Start, BackupEnd, OldSize);
              Restored := True;
            end;
          end;
        except
          on E: Exception do
          begin
            Drop := False;
            LogAsync(FastFileRuntimeLogPath, Format('[EditFast] recovery log restore failed %s: %s',
              [RecoveryPath, E.Message]));
          end;
        end;
      finally
        RecoveryStream.Free;
      end;
      if Restored then
      begin
        Inc(Result);
        UnUtils.TryDeleteFileWithRetry(LineIndexCachePath, 6, 40);
        LogAsync(FastFileRuntimeLogPath, Format('[EditFast] restored %s from recovery log %s',
          [Target, RecoveryPath]));
      end;
      if Drop then
        UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
    until FindNext(SR) <> 0;
  finally
    SysUtils.FindClose(SR);
  end;
end;

{ Metade final: shift com diario do sufixo. Metade inicial: rewrite 1×
  (o original fica intacto ate ao rename). }
function ChooseFastEditMode(const ADelta, ASuffix, AFileSize: Int64;
  const ASameLayout: Boolean): TFastEditMode;
begin
  if (ADelta = 0) and ASameLayout then
    Result := femInPlace
  else if (Int64(2) * ASuffix) < AFileSize then
    Result := femShift
  else
    Result := femRewrite;
end;

{ ============================================================================ }
{ TFastLineEditor                                                              }
{ ============================================================================ }

constructor TFastLineEditor.Create(const AReq: TFastEditRequest;
  const AShouldStop: TFastEditShouldStop; const AOnProgress: TFastEditProgress);
begin
  inherited Create;
  FReq := AReq;
  FPath := ExpandFileName(AReq.FileName);
  FShouldStop := AShouldStop;
  FOnProgress := AOnProgress;
  SetLength(FBuf, COPY_BLOCK_BYTES);
  SetLength(FBuf2, COPY_BLOCK_BYTES);
end;

destructor TFastLineEditor.Destroy;
begin
  DiscardIndexes;
  FLocator.Free;
  FCkpt.Free;
  FSrc.Free;
  { An edited line may keep the size of the file, and the file may grow before the next count. }
  BlockTotalsDrop(FPath);
  inherited;
end;

function TFastLineEditor.ReadIndexRecord(AStream: TStream; const AIndex: Int64): Int64;
var
  Rec: array[0..INDEX_RECORD_BYTES - 1] of AnsiChar;
  I: Integer;
  Any: Boolean;
begin
  AStream.Position := AIndex * INDEX_RECORD_BYTES;
  AStream.ReadBuffer(Rec[0], INDEX_RECORD_BYTES);
  Result := 0;
  Any := False;
  for I := 0 to INDEX_RECORD_BYTES - 3 do
    if Rec[I] in ['0'..'9'] then
    begin
      Result := Result * 10 + (Ord(Rec[I]) - Ord('0'));
      Any := True;
    end
    else if Rec[I] <> ' ' then
      raise EFastEditNotApplicable.Create('index record is not numeric');
  if not Any then
    raise EFastEditNotApplicable.Create('empty index record');
end;

function TFastLineEditor.ReadByteAt(const AOffset: Int64): Byte;
begin
  FSrc.Position := AOffset;
  FSrc.ReadBuffer(Result, 1);
end;

procedure TFastLineEditor.Validate;
var
  Wt: TFileTime;
  CkptSize, DenseSize: Int64;
begin
  if not FileExists(FPath) then
    raise EFastEditNotApplicable.Create('file not found');
  UnUtils.GetFileSizeAndWriteTime(FPath, FSize, Wt);
  if FSize < FAST_EDIT_MIN_BYTES then
    raise EFastEditNotApplicable.Create('small file');
  if not ReadLineIndexMetaFile(LineIndexCachePath, FPath, FSize, Wt, FMetaLines) then
    raise EFastEditNotApplicable.Create('line index meta does not match the file');
  if (FMetaLines < 1) or (FMetaLines > MAX_FAST_EDIT_LINES) then
    raise EFastEditNotApplicable.Create('line count out of range');

  FCkptPath := FastFileExeDirPath(TEMP_CKPT_FILE);
  if not FileExists(FCkptPath) then
    raise EFastEditNotApplicable.Create('checkpoint index missing');
  CkptSize := UnUtils.GetFileSize(FCkptPath);
  FCkptCount := CkptSize div INDEX_RECORD_BYTES;
  if (CkptSize mod INDEX_RECORD_BYTES <> 0) or
     (FCkptCount <> 1 + (FMetaLines - 1) div CKPT_INTERVAL) then
    raise EFastEditNotApplicable.Create('checkpoint index size mismatch');

  { Com ckpt valido o indice de blocos Zero Scan e so um hint de Find: remove-o
    para nao bloquear o caminho rapido nem ficar stale apos a edicao. }
  if FileExists(FastFileExeDirPath(TEMP_ZERO_SCAN_BLOCK_IDX)) then
    UnUtils.TryDeleteFileWithRetry(FastFileExeDirPath(TEMP_ZERO_SCAN_BLOCK_IDX), 4, 30);

  FDensePath := FastFileExeDirPath(TEMPFILE);
  FUseDense := FileExists(FDensePath);
  if FUseDense then
  begin
    DenseSize := UnUtils.GetFileSize(FDensePath);
    if DenseSize <> FMetaLines * INDEX_RECORD_BYTES then
      raise EFastEditNotApplicable.Create('dense index size mismatch');
  end;

  FSrc := OpenSeqRead(FPath);
  FCkpt := TFileStream.Create(FCkptPath, fmOpenRead or fmShareDenyNone);
  if ReadIndexRecord(FCkpt, 0) <> 1 then
    raise EFastEditNotApplicable.Create('checkpoint index does not start at 1');
  FreeAndNil(FLocator);
  FLocator := TLineLocator.Create(FPath);
  FLocator.IndexOnly := True;
  if not FLocator.Indexed then
    raise EFastEditNotApplicable.Create('line index does not match the file');
end;

{ Inicio da linha ALine, por uLineLocator. Alem do EOF devolve Offset0 = FSize. }
function TFastLineEditor.LocateLine(const ALine: Int64): TLineLoc;
var
  L, Ofs: Int64;
begin
  L := Max(ALine, Int64(1));
  Result.TermsBefore := L - 1;
  if FLocator = nil then
  begin
    FLocator := TLineLocator.Create(FPath);
    FLocator.IndexOnly := True;
  end;
  if not FLocator.Indexed then
    raise EFastEditNotApplicable.Create('line index does not match the file');
  if FLocator.Locate(L, Ofs) then
    Result.Offset0 := Ofs
  else if L > FMetaLines then
  begin
    Result.Offset0 := FSize;
    if FMetaLines > 0 then
      Result.TermsBefore := FMetaLines - 1;
  end
  else
    raise EFastEditNotApplicable.Create('line not found');
end;

{ Como LocateLine; AFrom permanece na assinatura dos chamadores da mescla. }
function TFastLineEditor.LocateLineFrom(const AFrom: TLineLoc; const ALine: Int64): TLineLoc;
begin
  if AFrom.Offset0 < 0 then
    raise EFastEditNotApplicable.Create('previous line offset');
  Result := LocateLine(ALine);
end;

function TFastLineEditor.CaptureFirstLine(const AStart, AEnd: Int64): RawByteString;
var
  Len, I: Integer;
begin
  Len := Integer(Min(AEnd - AStart, Int64(OLD_LINE_CAPTURE_MAX)));
  SetLength(Result, Len);
  if Len = 0 then Exit;
  FSrc.Position := AStart;
  FSrc.ReadBuffer(Result[1], Len);
  for I := 1 to Len do
    if Byte(Result[I]) = FReq.TermByte then
    begin
      SetLength(Result, I - 1);
      Break;
    end;
  while (Length(Result) > 0) and (Result[Length(Result)] in [#10, #13]) do
    SetLength(Result, Length(Result) - 1);
end;

{ Bytes antigos em [AStart, AStart + Length(Payload)) com terminadores nas mesmas
  posicoes que o conteudo novo: os inicios de linha nao mudam. }
function TFastLineEditor.SameTermLayout(const AStart: Int64): Boolean;
begin
  Result := SameTermLayoutAt(AStart, FReq.Payload);
end;

function TFastLineEditor.SameTermLayoutAt(const AStart: Int64;
  const APayload: RawByteString): Boolean;
var
  Len, I, N, Pos: Integer;
  Term: Byte;
  P: PByte;
begin
  Result := False;
  Len := Length(APayload);
  if Len = 0 then Exit;
  FSrc.Position := AStart;
  Term := FReq.TermByte;
  P := PByte(PAnsiChar(APayload));
  Pos := 0;
  while Pos < Len do
  begin
    N := Min(Length(FBuf), Len - Pos);
    FSrc.ReadBuffer(FBuf[0], N);
    for I := 0 to N - 1 do
      if (FBuf[I] = Term) <> (P[Pos + I] = Term) then
        Exit;
    Inc(Pos, N);
  end;
  Result := True;
end;

procedure TFastLineEditor.CheckStop;
begin
  if Assigned(FShouldStop) and FShouldStop then
    raise EFastEditCancelled.Create('cancelled');
end;

procedure TFastLineEditor.Progress(const ABytes: Int64);
begin
  Inc(FProgressDone, ABytes);
  if Assigned(FOnProgress) and (FProgressTotal > 0) then
    FOnProgress(Min(FProgressDone, FProgressTotal), FProgressTotal);
end;

procedure TFastLineEditor.CopyIndexPrefix(const ASrcPath: string; const ARecords: Int64;
  AWriter: TBufferedTextWriter);
var
  S: TFileStream;
  Left: Int64;
  N: Integer;
begin
  S := TFileStream.Create(ASrcPath, fmOpenRead or fmShareDenyNone);
  try
    Left := ARecords * INDEX_RECORD_BYTES;
    if S.Size < Left then
      raise EFastEditNotApplicable.Create('index shorter than expected');
    while Left > 0 do
    begin
      N := Integer(Min(Int64(COPY_BLOCK_BYTES), Left));
      S.ReadBuffer(FBuf[0], N);
      AWriter.WriteRaw(@FBuf[0], N);
      Dec(Left, N);
    end;
  finally
    S.Free;
  end;
end;

{ Registos que nao mudam: checkpoint ate a linha ATermsBefore + 1 e, no denso,
  todas as linhas ate essa. O resto vem do TLineIndexStreamBuilder. }
procedure TFastLineEditor.BeginIndexes(const ATermsBefore: Int64);
var
  Bundle: TLineIndexWriterBundle;
begin
  FCkptTmp := FCkptPath + '.edit';
  UnUtils.TryDeleteFileWithRetry(FCkptTmp, 4, 30);
  FCkptW := TBufferedTextWriter.Create(FCkptTmp, 2 * 1024 * 1024);
  CopyIndexPrefix(FCkptPath, ATermsBefore div CKPT_INTERVAL + 1, FCkptW);
  if FUseDense then
  begin
    FDenseTmp := FDensePath + '.edit';
    UnUtils.TryDeleteFileWithRetry(FDenseTmp, 4, 30);
    FDenseW := TBufferedTextWriter.Create(FDenseTmp, 8 * 1024 * 1024);
    CopyIndexPrefix(FDensePath, ATermsBefore + 1, FDenseW);
  end;
  Bundle.IdxW := FDenseW;
  Bundle.CkptW := FCkptW;
  Bundle.BlkW := nil;
  Bundle.SparseCkptOnly := not FUseDense;
  FBuilder := TLineIndexStreamBuilder.Create(Bundle, ATermsBefore, FReq.TermByte);
end;

procedure TFastLineEditor.DiscardIndexes;
begin
  FreeAndNil(FBuilder);
  FreeAndNil(FCkptW);
  FreeAndNil(FDenseW);
  if FCkptTmp <> '' then
    UnUtils.TryDeleteFileWithRetry(FCkptTmp, 4, 30);
  if FDenseTmp <> '' then
    UnUtils.TryDeleteFileWithRetry(FDenseTmp, 4, 30);
  FCkptTmp := '';
  FDenseTmp := '';
end;

function TFastLineEditor.CommitIndexes: Boolean;
var
  Err: string;
begin
  FreeAndNil(FBuilder);
  FreeAndNil(FCkptW);
  FreeAndNil(FDenseW);
  FreeAndNil(FCkpt);
  Result := UnUtils.TryRenameTempOverTarget(FCkptTmp, FCkptPath, Err);
  if Result then
    FCkptTmp := ''
  else
    LogAsync(FastFileRuntimeLogPath, '[EditFast] checkpoint replace failed: ' + Err);
  if Result and FUseDense then
  begin
    Result := UnUtils.TryRenameTempOverTarget(FDenseTmp, FDensePath, Err);
    if Result then
      FDenseTmp := ''
    else
      LogAsync(FastFileRuntimeLogPath, '[EditFast] dense index replace failed: ' + Err);
  end;
  if not Result then
  begin
    DiscardIndexes;
    UnUtils.TryDeleteFileWithRetry(FCkptPath, 6, 40);
    if FUseDense then
      UnUtils.TryDeleteFileWithRetry(FDensePath, 6, 40);
  end;
end;

{ Copia [AFrom, ATo) de ASrc para ADst (posicao atual de ADst). Bytes a partir de
  AFeedFrom alimentam o indice com offset de saida = offset de origem + AFeedDelta. }
{ Escrita de um bloco noutra thread, para ler o bloco seguinte ao mesmo tempo.
  APos < 0 = posicao atual de ADst. ADst nao pode ser usado ate WaitWrite. }
procedure TFastLineEditor.StartWrite(ADst: TStream; const APos: Int64; const ABuf: TBytes;
  const ALen: Integer);
begin
  FPending := TTask.Run(
    procedure
    begin
      try
        if APos >= 0 then
          ADst.Position := APos;
        ADst.WriteBuffer(ABuf[0], ALen);
      except
        on E: Exception do
          FWriteError := E.Message;
      end;
    end);
end;

procedure TFastLineEditor.WaitWrite;
begin
  if FPending = nil then Exit;
  FPending.Wait;
  FPending := nil;
  if FWriteError <> '' then
    raise Exception.Create(FWriteError);
end;

{ Em erro ja a propagar: so esperar (o buffer pode estar em uso pela escrita). }
procedure TFastLineEditor.WaitWriteQuiet;
begin
  try
    WaitWrite;
  except
    on E: Exception do TAppLog.Silent('uFastLineEdit.WaitWriteQuiet', E);
  end;
end;

procedure TFastLineEditor.CopyRange(ASrc: TStream; AFrom, ATo: Int64; ADst: TStream;
  const AFeedFrom, AFeedDelta: Int64; const ACancellable: Boolean);
var
  N, Skip, Cur: Integer;
  Bufs: array[0..1] of TBytes;
begin
  Bufs[0] := FBuf;
  Bufs[1] := FBuf2;
  Cur := 0;
  ASrc.Position := AFrom;
  try
    while AFrom < ATo do
    begin
      if ACancellable then
        CheckStop;
      N := Integer(Min(Int64(COPY_BLOCK_BYTES), ATo - AFrom));
      ASrc.ReadBuffer(Bufs[Cur][0], N);
      if Assigned(FBuilder) and (AFrom + N > AFeedFrom) then
      begin
        Skip := Integer(Max(Int64(0), AFeedFrom - AFrom));
        FBuilder.Feed(@Bufs[Cur][Skip], N - Skip, AFrom + Skip + AFeedDelta);
      end;
      WaitWrite;
      StartWrite(ADst, -1, Bufs[Cur], N);
      Cur := 1 - Cur;
      Inc(AFrom, N);
      Progress(N);
    end;
    WaitWrite;
  except
    WaitWriteQuiet;
    raise;
  end;
end;

function TFastLineEditor.NewRecoveryFilePath: string;
begin
  Result := EnsureFastFileTempDir + 'ff_edit_' + IntToStr(GetTickCount64) + '_' +
    IntToStr(GetCurrentThreadId) + RECOVERY_FILE_EXT;
end;

function TFastLineEditor.OpenTargetReadWrite: TStream;
var
  Attempt: Integer;
begin
  Result := nil;
  for Attempt := 1 to IN_PLACE_OPEN_RETRIES do
  begin
    try
      Result := OpenSeqReadWrite(FPath);
      Exit;
    except
      on E: Exception do
      begin
        if Attempt >= IN_PLACE_OPEN_RETRIES then
          raise;
        LogAsync(FastFileRuntimeLogPath, Format(
          '[EditFast] open RW retry %d/%d: %s', [Attempt, IN_PLACE_OPEN_RETRIES, E.Message]));
        Sleep(IN_PLACE_OPEN_SLEEP_MS);
      end;
    end;
  end;
end;

procedure TFastLineEditor.FillTelemetry(var ARes: TFastEditResult; const ASuffix: Int64);
var
  Sec: Double;
  Bytes: Int64;
begin
  ARes.SuffixBytes := ASuffix;
  ARes.RecoveryBytes := FRecoveryBytes;
  case ARes.Mode of
    femInPlace:
      Bytes := FRecoveryBytes;
    femShift:
      Bytes := ASuffix + FRecoveryBytes;
    femRewrite:
      Bytes := ARes.SizeBefore + ARes.SizeAfter;
  else
    Bytes := 0;
  end;
  Sec := ARes.DataMs / 1000.0;
  if (Sec > 0) and (Bytes > 0) then
    ARes.Mbps := Bytes / (Sec * 1024.0 * 1024.0)
  else
    ARes.Mbps := 0;
end;

{ Grava os bytes originais [AStart, ABackupEnd) e marca o arquivo de recuperacao como valido.
  AOldSize e o tamanho do ficheiro antes da edicao (para truncate na recuperacao). }
function TFastLineEditor.WriteRecoveryFile(const AStart, ABackupEnd, AOldSize, AFeedFrom,
  AFeedDelta: Int64): TStream;
var
  RecoveryPath: string;
begin
  RecoveryPath := NewRecoveryFilePath;
  Result := TFileStream.Create(RecoveryPath, fmCreate or fmShareExclusive);
  try
    WriteRecoveryHeader(Result, FPath, AStart, ABackupEnd, AOldSize);
    FRecoveryDataOffset := Result.Position;
    FRecoveryBytes := ABackupEnd - AStart;
    CopyRange(FSrc, AStart, ABackupEnd, Result, AFeedFrom, AFeedDelta, True);
    SetRecoveryState(Result, RECOVERY_STATE_COMMITTED);
  except
    Result.Free;
    UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
    raise;
  end;
end;

function TFastLineEditor.WriteSparseRecoveryFile: TStream;
var
  RecoveryPath: string;
  Count, I: Integer;
  Len: Int64;
begin
  RecoveryPath := NewRecoveryFilePath;
  Result := TFileStream.Create(RecoveryPath, fmCreate or fmShareExclusive);
  try
    WriteRecoveryHeader(Result, FPath, 0, 0, FSize, True);
    Count := Length(FSpans);
    Result.WriteBuffer(Count, SizeOf(Count));
    FRecoveryBytes := 0;
    for I := 0 to Count - 1 do
    begin
      Len := FSpans[I].E - FSpans[I].S;
      Result.WriteBuffer(FSpans[I].S, SizeOf(FSpans[I].S));
      Result.WriteBuffer(Len, SizeOf(Len));
      CopyRange(FSrc, FSpans[I].S, FSpans[I].E, Result, High(Int64), 0, True);
      Inc(FRecoveryBytes, Len);
    end;
    SetRecoveryState(Result, RECOVERY_STATE_COMMITTED);
  except
    Result.Free;
    UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
    raise;
  end;
end;

function TFastLineEditor.WriteBlockRecoveryFile: TStream;
var
  RecoveryPath: string;
begin
  RecoveryPath := NewRecoveryFilePath;
  Result := TFileStream.Create(RecoveryPath, fmCreate or fmShareExclusive);
  try
    WriteBlockRecoveryHeader(Result, FPath, FSize);
    FRecoveryDataOffset := Result.Position;
    FRecoveryBytes := 0;
    { COMMITTED ja aqui: se cair depois de aumentar o ficheiro, a recuperacao trunca. }
    SetRecoveryState(Result, RECOVERY_STATE_COMMITTED);
  except
    Result.Free;
    UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
    raise;
  end;
end;

procedure TFastLineEditor.AppendRecoveryBlock(ARecovery: TStream; const AStart, ALen: Int64);
begin
  ARecovery.Position := ARecovery.Size;
  ARecovery.WriteBuffer(AStart, SizeOf(AStart));
  ARecovery.WriteBuffer(ALen, SizeOf(ALen));
  CopyRange(FSrc, AStart, AStart + ALen, ARecovery, High(Int64), 0, True);
  FlushStream(ARecovery);
  Inc(FRecoveryBytes, ALen);
end;

{ Desloca [AFrom, AOldSize) de ADelta bytes dentro do ficheiro. }
procedure TFastLineEditor.MoveSuffix(ATarget: TStream; const AFrom, AOldSize, ADelta: Int64);
var
  Pos: Int64;
  N, Cur: Integer;
  Bufs: array[0..1] of TBytes;
  Reader: TStream;
begin
  if ADelta = 0 then Exit;
  Bufs[0] := FBuf;
  Bufs[1] := FBuf2;
  Cur := 0;
  if ADelta > 0 then
    ATarget.Size := AOldSize + ADelta;
  Reader := OpenSeqRead(FPath);
  try
    try
      if ADelta > 0 then
      begin
        Pos := AOldSize;
        while Pos > AFrom do
        begin
          CheckStop;
          N := Integer(Min(Int64(COPY_BLOCK_BYTES), Pos - AFrom));
          Dec(Pos, N);
          Reader.Position := Pos;
          Reader.ReadBuffer(Bufs[Cur][0], N);
          WaitWrite;
          StartWrite(ATarget, Pos + ADelta, Bufs[Cur], N);
          Cur := 1 - Cur;
          Progress(N);
        end;
      end
      else
      begin
        Pos := AFrom;
        while Pos < AOldSize do
        begin
          CheckStop;
          N := Integer(Min(Int64(COPY_BLOCK_BYTES), AOldSize - Pos));
          Reader.Position := Pos;
          Reader.ReadBuffer(Bufs[Cur][0], N);
          WaitWrite;
          StartWrite(ATarget, Pos + ADelta, Bufs[Cur], N);
          Cur := 1 - Cur;
          Inc(Pos, N);
          Progress(N);
        end;
      end;
      WaitWrite;
    except
      WaitWriteQuiet;
      raise;
    end;
  finally
    Reader.Free;
  end;
  if ADelta < 0 then
    ATarget.Size := AOldSize + ADelta;
end;

{ Sem espaco para o diario do sufixo inteiro: cada bloco e copiado antes de ser deslocado. }
procedure TFastLineEditor.MoveSuffixBlocks(ATarget: TStream; ARecovery: TStream;
  const AFrom, AOldSize, ADelta: Int64);
var
  Pos, Len: Int64;
  N: Integer;
begin
  if ADelta <= 0 then
    raise Exception.Create('block shift requires growth');
  if FSrc = nil then
    FSrc := OpenSeqRead(FPath);
  ATarget.Size := AOldSize + ADelta;
  Pos := AOldSize;
  while Pos > AFrom do
  begin
    CheckStop;
    Len := Min(Int64(COPY_BLOCK_BYTES), Pos - AFrom);
    Dec(Pos, Len);
    AppendRecoveryBlock(ARecovery, Pos, Len);
    FSrc.Position := Pos;
    ATarget.Position := Pos + ADelta;
    while Len > 0 do
    begin
      N := Integer(Min(Int64(Length(FBuf)), Len));
      FSrc.ReadBuffer(FBuf[0], N);
      ATarget.WriteBuffer(FBuf[0], N);
      Dec(Len, N);
      Progress(N);
    end;
    FlushStream(ATarget);
  end;
end;

function TFastLineEditor.CountTermsInPayload(const APayload: RawByteString): Int64;
var
  I: Integer;
  Term: Byte;
begin
  Result := 0;
  Term := FReq.TermByte;
  for I := 1 to Length(APayload) do
    if Byte(APayload[I]) = Term then
      Inc(Result);
end;

function TFastLineEditor.CountTermsInRange(const AFrom, ATo: Int64): Int64;
var
  Pos: Int64;
  N, I: Integer;
  Term: Byte;
begin
  Result := 0;
  if ATo <= AFrom then Exit;
  { Spans enormes: nao vale a pena contar — o chamador usa FeedFileRange. }
  if (ATo - AFrom) > IN_PLACE_MAX_BYTES then
  begin
    Result := -1;
    Exit;
  end;
  Term := FReq.TermByte;
  Pos := AFrom;
  FSrc.Position := Pos;
  while Pos < ATo do
  begin
    N := Integer(Min(Int64(Length(FBuf)), ATo - Pos));
    FSrc.ReadBuffer(FBuf[0], N);
    for I := 0 to N - 1 do
      if FBuf[I] = Term then
        Inc(Result);
    Inc(Pos, N);
  end;
end;

{ Indice do sufixo apos edicao com o mesmo numero de terminadores: copia + ADelta.
  Se a contagem diferir, faz scan sequencial do sufixo original (FeedFileRange). }
procedure TFastLineEditor.BuildShiftedIndexTail(const AEnd, ADelta: Int64;
  const AOldSpanTerms, APayloadTerms: Int64);
var
  FirstCopyLine: Int64;
  Dense: TFileStream;
begin
  if (AOldSpanTerms >= 0) and (AOldSpanTerms = APayloadTerms) then
  begin
    FirstCopyLine := FBuilder.LineCount + 2;
    Dense := nil;
    try
      if FUseDense then
        Dense := TFileStream.Create(FDensePath, fmOpenRead or fmShareDenyNone);
      FBuilder.EmitShiftedTail(Dense, FCkpt, FirstCopyLine, FMetaLines, ADelta);
    finally
      Dense.Free;
    end;
  end
  else
    FeedFileRange(AEnd, FSize, ADelta);
end;

{ Alimenta o indice em ordem crescente. AOutDelta: offsets finais = posicao lida + delta. }
procedure TFastLineEditor.FeedFileRange(const AFrom, ATo, AOutDelta: Int64);
var
  Pos: Int64;
  N: Integer;
  Reader: TStream;
  OwnReader: Boolean;
begin
  if (ATo <= AFrom) or (not Assigned(FBuilder)) then Exit;
  OwnReader := FSrc = nil;
  if OwnReader then
    Reader := OpenSeqRead(FPath)
  else
    Reader := FSrc;
  try
    Pos := AFrom;
    Reader.Position := Pos;
    while Pos < ATo do
    begin
      CheckStop;
      N := Integer(Min(Int64(COPY_BLOCK_BYTES), ATo - Pos));
      Reader.ReadBuffer(FBuf[0], N);
      FBuilder.Feed(@FBuf[0], N, Pos + AOutDelta);
      Inc(Pos, N);
      Progress(N);
    end;
  finally
    if OwnReader then
      Reader.Free;
  end;
end;

{ Desloca [AEnd, FSize) e grava o payload em AStart. O chamador deve ter alimentado
  o indice do sufixo antes (crescimento/Delta=0) ou via arquivo de recuperacao (encolher). }
procedure TFastLineEditor.ApplyShift(ATarget: TStream; const AStart, AEnd, ADelta: Int64);
begin
  MoveSuffix(ATarget, AEnd, FSize, ADelta);
  if Length(FReq.Payload) > 0 then
  begin
    ATarget.Position := AStart;
    ATarget.WriteBuffer(FReq.Payload[1], Length(FReq.Payload));
  end;
  FlushStream(ATarget);
end;

{ Falha depois de comecar a alterar o ficheiro: repoe a partir do arquivo de recuperacao. Se nem
  isso for possivel, o arquivo de recuperacao fica em disco para RecoverInterruptedFastEdits. }
procedure TFastLineEditor.RestoreFailedEdit(var ARecoveryStream: TStream; var ATarget: TStream);
var
  RecoveryPath, Path: string;
  St, BackupEnd, OldSize: Int64;
  State: Integer;
  Sparse: Boolean;
begin
  if ARecoveryStream is TFileStream then
    RecoveryPath := TFileStream(ARecoveryStream).FileName
  else
    RecoveryPath := '';
  FreeAndNil(ATarget);
  try
    if (ARecoveryStream <> nil) and ReadBlockRecoveryHeader(ARecoveryStream, Path, OldSize, State) then
    begin
      RestoreBlockRecoveryFile(ARecoveryStream, Path, OldSize);
      FreeAndNil(ARecoveryStream);
      if RecoveryPath <> '' then
        UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
      LogAsync(FastFileRuntimeLogPath, '[EditFast] edit failed, original restored: ' + Path);
    end
    else if (ARecoveryStream <> nil) and ReadRecoveryHeader(ARecoveryStream, Path, St, BackupEnd, OldSize, State, Sparse) then
    begin
      if Sparse then
        RestoreSparseRecoveryFile(ARecoveryStream, Path, OldSize)
      else
        RestoreFromRecoveryFile(ARecoveryStream, Path, St, BackupEnd, OldSize);
      FreeAndNil(ARecoveryStream);
      if RecoveryPath <> '' then
        UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
      LogAsync(FastFileRuntimeLogPath, '[EditFast] edit failed, original restored: ' + Path);
    end;
  except
    on E: Exception do
      LogAsync(FastFileRuntimeLogPath, Format('[EditFast] restore failed, recovery log kept %s: %s',
        [RecoveryPath, E.Message]));
  end;
  FreeAndNil(ARecoveryStream);
end;

procedure TFastLineEditor.RunRewrite(const AStart, AEnd: Int64);
var
  Tmp, Err: string;
  Dst: TStream;
  Delta, FreeBytes: Int64;
  Done: Boolean;
begin
  Delta := Int64(Length(FReq.Payload)) - (AEnd - AStart);
  Tmp := FastFileScratchTempPathNearFile('edit', FPath);
  if UnUtils.VolumeFreeBytes(Tmp, FreeBytes) and
     (FreeBytes < FSize + Delta + FREE_SPACE_MARGIN) then
    raise Exception.CreateFmt('Not enough free disk space to save the edit ' +
      '(%d MB needed, %d MB free).', [(FSize + Delta) shr 20, FreeBytes shr 20]);
  Done := False;
  Dst := OpenSeqCreate(Tmp);
  try
    try
      CopyRange(FSrc, 0, AStart, Dst, High(Int64), 0, True);
      if Length(FReq.Payload) > 0 then
      begin
        Dst.WriteBuffer(FReq.Payload[1], Length(FReq.Payload));
        FBuilder.Feed(PByte(PAnsiChar(FReq.Payload)), Length(FReq.Payload), AStart);
      end;
      CopyRange(FSrc, AEnd, FSize, Dst, AEnd, Delta, True);
      FlushStream(Dst);
      FreeAndNil(Dst);
      FreeAndNil(FSrc);
      if not UnUtils.TryRenameTempOverTarget(Tmp, FPath, Err) then
        raise Exception.Create(Err);
      Done := True;
    finally
      Dst.Free;
    end;
  finally
    if not Done then
      UnUtils.TryDeleteFileWithRetry(Tmp, 6, 40);
  end;
end;

procedure TFastLineEditor.CheckExpectedFile(ATarget: TStream;
  const AExpectedFile: TByHandleFileInformation; out AActual: TByHandleFileInformation);
begin
  if not GetFileInformationByHandle(StreamHandle(ATarget), AActual) then
    RaiseLastOSError;
  if (AActual.dwVolumeSerialNumber <> AExpectedFile.dwVolumeSerialNumber) or
     (AActual.nFileIndexHigh <> AExpectedFile.nFileIndexHigh) or
     (AActual.nFileIndexLow <> AExpectedFile.nFileIndexLow) or
     (AActual.nFileSizeHigh <> AExpectedFile.nFileSizeHigh) or
     (AActual.nFileSizeLow <> AExpectedFile.nFileSizeLow) or
     (AActual.ftLastWriteTime.dwHighDateTime <> AExpectedFile.ftLastWriteTime.dwHighDateTime) or
     (AActual.ftLastWriteTime.dwLowDateTime <> AExpectedFile.ftLastWriteTime.dwLowDateTime) then
    raise EFastEditFileChanged.Create('File changed since the line index was built');
end;

procedure TFastLineEditor.InvalidateMatchingIndex(const AActual: TByHandleFileInformation);
var
  CachedLines: Int64;
begin
  if ReadLineIndexMetaFile(LineIndexCachePath, FPath, FSize,
     AActual.ftLastWriteTime, CachedLines) then
    if not UnUtils.TryDeleteFileWithRetry(LineIndexCachePath, 6, 40) then
      raise EInOutError.Create('Cannot invalidate the previous line index');
end;

procedure TFastLineEditor.RunByteRange(const AStart0, AEnd0: Int64;
  const AExpectedFile: TByHandleFileInformation; var ARes: TFastEditResult);
var
  Ranges: TFastByteRanges;
begin
  { Um único intervalo: reutiliza RunByteRanges (rewrite cedo, diário mínimo). }
  SetLength(Ranges, 1);
  Ranges[0].Start0 := AStart0;
  Ranges[0].End0 := AEnd0;
  Ranges[0].Payload := FReq.Payload;
  RunByteRanges(Ranges, AExpectedFile, ARes);
end;

procedure TFastLineEditor.Run(var ARes: TFastEditResult);
var
  Loc: TLineLoc;
  S, E, Delta, Suffix, FreeBytes, RecoverySpaceRequired: Int64;
  T0: UInt64;
  Target, RecoveryStream: TStream;
  RecoveryPath: string;
  Wt: TFileTime;
  Sz: Int64;
  LastTerm: Boolean;
  SameLayout: Boolean;
begin
  T0 := GetTickCount64;
  RecoveryPath := '';
  FRecoveryBytes := 0;
  Validate;
  ARes.SizeBefore := FSize;
  LastTerm := ReadByteAt(FSize - 1) = FReq.TermByte;
  ARes.ExistingLines := FMetaLines - 1;
  if not LastTerm then
    Inc(ARes.ExistingLines);

  if (FReq.Kind = fekInsert) and (FReq.TargetLine < 1) then
  begin
    Loc.Offset0 := FSize;
    Loc.TermsBefore := FMetaLines - 1;
  end
  else
    Loc := LocateLine(FReq.TargetLine);
  ARes.TargetExists := (FReq.TargetLine >= 1) and (Loc.Offset0 < FSize);
  S := Loc.Offset0;
  case FReq.Kind of
    fekInsert:
      E := S;
    fekReplace:
      begin
        if not ARes.TargetExists then
        begin
          ARes.Mode := femNone;
          ARes.LocateMs := Int64(GetTickCount64 - T0);
          Exit;
        end;
        E := LocateLine(FReq.TargetLine + Max(FReq.SpanLines, Int64(1))).Offset0;
      end;
  else
    begin
      if not ARes.TargetExists then
        raise EFastEditNotApplicable.Create('delete target beyond EOF');
      E := LocateLine(FReq.TargetLine + Max(FReq.SpanLines, Int64(1))).Offset0;
    end;
  end;
  if FReq.Kind <> fekInsert then
    ARes.OldFirstLine := CaptureFirstLine(S, E);
  Delta := Int64(Length(FReq.Payload)) - (E - S);
  Suffix := FSize - E;
  SameLayout := (Delta = 0) and (FReq.Kind <> fekInsert) and SameTermLayout(S);
  ARes.LocateMs := Int64(GetTickCount64 - T0);
  T0 := GetTickCount64;

  ARes.Mode := ChooseFastEditMode(Delta, Suffix, FSize, SameLayout);
  FBlockShift := False;

  { Diario do sufixo a partir de S. Sem espaco: rewrite, ou blocos se o rewrite tambem nao couber. }
  if ARes.Mode = femShift then
  begin
    RecoverySpaceRequired := (FSize - S) + FREE_SPACE_MARGIN;
    if UnUtils.VolumeFreeBytes(EnsureFastFileTempDir, FreeBytes) and
       (FreeBytes < RecoverySpaceRequired) then
    begin
      if UnUtils.VolumeFreeBytes(FPath, FreeBytes) and
         (FreeBytes >= FSize + Max(Delta, Int64(0)) + FREE_SPACE_MARGIN) then
        ARes.Mode := femRewrite
      else if (Delta >= 0) and UnUtils.VolumeFreeBytes(EnsureFastFileTempDir, FreeBytes) and
         (FreeBytes >= Int64(COPY_BLOCK_BYTES) + FREE_SPACE_MARGIN) then
        FBlockShift := True
      else if FReq.Kind = fekReplace then
        raise Exception.CreateFmt('Not enough free disk space for the edit recovery file ' +
          '(%d MB needed, %d MB free).', [RecoverySpaceRequired shr 20, FreeBytes shr 20])
      else
        ARes.Mode := femRewrite;
    end;
  end
  else if ARes.Mode = femRewrite then
  begin
    if UnUtils.VolumeFreeBytes(FPath, FreeBytes) and
       (FreeBytes < FSize + Max(Delta, Int64(0)) + FREE_SPACE_MARGIN) then
    begin
      if (Delta >= 0) and UnUtils.VolumeFreeBytes(EnsureFastFileTempDir, FreeBytes) and
         (FreeBytes >= Int64(COPY_BLOCK_BYTES) + FREE_SPACE_MARGIN) then
      begin
        ARes.Mode := femShift;
        FBlockShift := True;
      end;
    end;
  end;

  Target := nil;
  if ARes.Mode in [femInPlace, femShift] then
  begin
    try
      Target := OpenTargetReadWrite;
    except
      on E1: Exception do
      begin
        LogAsync(FastFileRuntimeLogPath, '[EditFast] in-place open failed: ' + E1.Message);
        if FReq.Kind = fekReplace then
          raise;
        if ARes.Mode = femInPlace then
          raise EFastEditNotApplicable.Create('file busy');
        ARes.Mode := femRewrite;
      end;
    end;
  end;

  try
    if ARes.Mode = femInPlace then
    begin
      FProgressTotal := E - S;
      RecoveryStream := WriteRecoveryFile(S, E, FSize, High(Int64), 0);
      try
        if RecoveryStream is TFileStream then
          RecoveryPath := TFileStream(RecoveryStream).FileName;
        Target.Position := S;
        Target.WriteBuffer(FReq.Payload[1], Length(FReq.Payload));
        FlushStream(Target);
        SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
      except
        RestoreFailedEdit(RecoveryStream, Target);
        raise;
      end;
      FreeAndNil(Target);
      FreeAndNil(RecoveryStream);
      if RecoveryPath <> '' then
        UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
      ARes.LineCountAfter := FMetaLines;
      ARes.IndexReady := True;
    end
    else
    begin
      BeginIndexes(Loc.TermsBefore);
      if ARes.Mode = femShift then
      begin
        if Length(FReq.Payload) > 0 then
          FBuilder.Feed(PByte(PAnsiChar(FReq.Payload)), Length(FReq.Payload), S);
        if Delta >= 0 then
        begin
          if FBlockShift then
          begin
            { Sem espaco para o sufixo inteiro: diario da zona e de cada bloco. }
            FProgressTotal := Suffix + Max(Int64(0), E - S);
            RecoveryStream := WriteBlockRecoveryFile;
            try
              if RecoveryStream is TFileStream then
                RecoveryPath := TFileStream(RecoveryStream).FileName;
              if E > S then
                AppendRecoveryBlock(RecoveryStream, S, E - S);
              BuildShiftedIndexTail(E, Delta, CountTermsInRange(S, E),
                CountTermsInPayload(FReq.Payload));
              MoveSuffixBlocks(Target, RecoveryStream, E, FSize, Delta);
              if Length(FReq.Payload) > 0 then
              begin
                Target.Position := S;
                Target.WriteBuffer(FReq.Payload[1], Length(FReq.Payload));
              end;
              FlushStream(Target);
              SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
            except
              RestoreFailedEdit(RecoveryStream, Target);
              raise;
            end;
          end
          else
          begin
            { Diario do sufixo [S, FSize) antes de deslocar; a recuperacao repoem o original. }
            FProgressTotal := 2 * (FSize - S);
            RecoveryStream := WriteRecoveryFile(S, FSize, FSize, High(Int64), 0);
            try
              if RecoveryStream is TFileStream then
                RecoveryPath := TFileStream(RecoveryStream).FileName;
              BuildShiftedIndexTail(E, Delta, CountTermsInRange(S, E),
                CountTermsInPayload(FReq.Payload));
              FreeAndNil(FSrc);
              ApplyShift(Target, S, E, Delta);
              SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
            except
              RestoreFailedEdit(RecoveryStream, Target);
              raise;
            end;
          end;
        end
        else
        begin
          { Encolher com sufixo pequeno: diário do sufixo + deslocação. }
          FProgressTotal := (FSize - S) + Suffix;
          RecoveryStream := WriteRecoveryFile(S, FSize, FSize, E, Delta);
          try
            if RecoveryStream is TFileStream then
              RecoveryPath := TFileStream(RecoveryStream).FileName;
            FreeAndNil(FSrc);
            ApplyShift(Target, S, E, Delta);
            SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
          except
            RestoreFailedEdit(RecoveryStream, Target);
            raise;
          end;
        end;
        FreeAndNil(Target);
        FreeAndNil(RecoveryStream);
      end
      else
      begin
        FProgressTotal := FSize;
        FRecoveryBytes := 0;
        RunRewrite(S, E);
      end;
      ARes.LineCountAfter := FBuilder.LineCount + 1;
      ARes.IndexReady := CommitIndexes;
      if RecoveryPath <> '' then
        UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
    end;
  finally
    Target.Free;
  end;

  UnUtils.GetFileSizeAndWriteTime(FPath, Sz, Wt);
  ARes.SizeAfter := Sz;
  if ARes.IndexReady then
    SaveLineIndexCache(FPath, Sz, ARes.LineCountAfter, Wt)
  else
    UnUtils.TryDeleteFileWithRetry(LineIndexCachePath, 6, 40);
  ARes.DataMs := Int64(GetTickCount64 - T0);
  FillTelemetry(ARes, Suffix);
end;

{ Concatena bytes sem conversao de codepage. }
procedure AppendBytes(var ADst: RawByteString; const ASrc: RawByteString);
var
  L: Integer;
begin
  if Length(ASrc) = 0 then Exit;
  L := Length(ADst);
  SetLength(ADst, L + Length(ASrc));
  Move(ASrc[1], ADst[L + 1], Length(ASrc));
end;

procedure TFastLineEditor.WritePiece(ADst: TStream; const APiece: RawByteString;
  var AOutPos: Int64);
begin
  if Length(APiece) = 0 then Exit;
  ADst.WriteBuffer(APiece[1], Length(APiece));
  if Assigned(FBuilder) then
    FBuilder.Feed(PByte(PAnsiChar(APiece)), Length(APiece), AOutPos);
  Inc(AOutPos, Length(APiece));
end;

{ Grava em ADst (a partir da posicao atual = FFirstStart no ficheiro final) os
  bytes originais intercalados com as linhas novas, e alimenta o indice.
  Byte original X do ficheiro esta em ASrc na posicao X + AShift.
  AStopAt < FSize: nao copia o sufixo (ja deslocado); so a zona editada. }
procedure TFastLineEditor.WriteStitched(ASrc: TStream; const AShift: Int64; ADst: TStream;
  const ACancellable: Boolean; const AStopAt: Int64);
var
  I: Integer;
  Pos, OutPos, StopAt: Int64;

  procedure CopySeg(const AFrom, ATo: Int64);
  begin
    if ATo <= AFrom then Exit;
    CopyRange(ASrc, AFrom + AShift, ATo + AShift, ADst, 0, OutPos - (AFrom + AShift),
      ACancellable);
    Inc(OutPos, ATo - AFrom);
  end;

begin
  StopAt := AStopAt;
  if StopAt < 0 then
    StopAt := FSize;
  Pos := FFirstStart;
  OutPos := FFirstStart;
  for I := 0 to High(FSpans) do
  begin
    CopySeg(Pos, FSpans[I].S);
    WritePiece(ADst, FEntries[FSpans[I].Entry].Payload, OutPos);
    Pos := FSpans[I].E;
  end;
  if Pos < StopAt then
    CopySeg(Pos, StopAt);
  if StopAt >= FSize then
    WritePiece(ADst, FAppend, OutPos)
  else if Length(FAppend) > 0 then
    WritePiece(ADst, FAppend, OutPos);
end;

procedure TFastLineEditor.RunByteRanges(const ARanges: TFastByteRanges;
  const AExpectedFile: TByHandleFileInformation; var ARes: TFastEditResult);
var
  I: Integer;
  Target, RecoveryStream, Dst: TStream;
  Actual: TByHandleFileInformation;
  NewSize, SpanSize, ZoneBytes, Required, FreeBytes, NetDelta: Int64;
  LastEnd, Suffix: Int64;
  AllSame: Boolean;
  RecoveryPath, Tmp, Err: string;
  T0: UInt64;
  Done: Boolean;
begin
  if Length(ARanges) = 0 then
    raise EArgumentException.Create('At least one edit byte range is required');
  FSize := (Int64(AExpectedFile.nFileSizeHigh) shl 32) or AExpectedFile.nFileSizeLow;
  if FSize < 0 then
    raise EArgumentOutOfRangeException.Create('File size exceeds Int64');
  NewSize := FSize;
  AllSame := True;
  LastEnd := 0;
  ZoneBytes := 0;
  SetLength(FSpans, Length(ARanges));
  SetLength(FEntries, Length(ARanges));
  for I := 0 to High(ARanges) do
  begin
    if (ARanges[I].Start0 < 0) or (ARanges[I].End0 < ARanges[I].Start0) or
       (ARanges[I].End0 > FSize) then
      raise EArgumentOutOfRangeException.Create('Invalid or overlapping edit byte ranges');
    if I > 0 then
      if (ARanges[I].Start0 < LastEnd) or
         (ARanges[I].Start0 = ARanges[I - 1].Start0) then
        raise EArgumentOutOfRangeException.Create('Invalid or overlapping edit byte ranges');
    SpanSize := ARanges[I].End0 - ARanges[I].Start0;
    Dec(NewSize, SpanSize);
    if NewSize > High(Int64) - Length(ARanges[I].Payload) then
      raise EArgumentOutOfRangeException.Create('Edited file size exceeds Int64');
    Inc(NewSize, Length(ARanges[I].Payload));
    Inc(ZoneBytes, SpanSize);
    if SpanSize <> Length(ARanges[I].Payload) then AllSame := False;
    FSpans[I].S := ARanges[I].Start0;
    FSpans[I].E := ARanges[I].End0;
    FSpans[I].Entry := I;
    FEntries[I].Payload := ARanges[I].Payload;
    LastEnd := ARanges[I].End0;
  end;
  FFirstStart := ARanges[0].Start0;
  Suffix := FSize - LastEnd;
  NetDelta := NewSize - FSize;
  if AllSame then
    ARes.Mode := femInPlace
  else
    ARes.Mode := ChooseFastEditMode(NetDelta, Suffix, FSize, False);
  { Espaço livre: diario do sufixo / temp de rewrite / um bloco. }
  FBlockShift := False;
  case ARes.Mode of
    femInPlace:
      Required := ZoneBytes + FREE_SPACE_MARGIN;
    femShift:
      Required := (FSize - FFirstStart) + FREE_SPACE_MARGIN;
  else
    Required := NewSize + FREE_SPACE_MARGIN;
  end;
  if Required < FREE_SPACE_MARGIN then
    Required := FREE_SPACE_MARGIN;
  CheckStop;
  T0 := GetTickCount64;
  Target := nil;
  RecoveryStream := nil;
  RecoveryPath := '';
  FRecoveryBytes := 0;
  try
    if ARes.Mode in [femInPlace, femShift] then
      Target := OpenTargetReadWrite;
    if Assigned(Target) then
      CheckExpectedFile(Target, AExpectedFile, Actual)
    else
    begin
      { Rewrite: validar identidade sem manter o handle de escrita aberto. }
      Target := OpenTargetReadWrite;
      try
        CheckExpectedFile(Target, AExpectedFile, Actual);
      finally
        FreeAndNil(Target);
      end;
    end;
    if UnUtils.VolumeFreeBytes(EnsureFastFileTempDir, FreeBytes) and
       (FreeBytes < Required) then
    begin
      if (ARes.Mode <> femInPlace) and (NetDelta >= 0) and
         (FreeBytes >= Int64(COPY_BLOCK_BYTES) + FREE_SPACE_MARGIN) then
      begin
        ARes.Mode := femShift;
        FBlockShift := True;
        if Target = nil then
          Target := OpenTargetReadWrite;
      end
      else if (ARes.Mode = femShift) and
         UnUtils.VolumeFreeBytes(FPath, FreeBytes) and
         (FreeBytes >= NewSize + FREE_SPACE_MARGIN) then
        ARes.Mode := femRewrite
      else
        raise Exception.CreateFmt('Not enough free disk space for the edit recovery file ' +
          '(%d MB needed, %d MB free).', [Required shr 20, FreeBytes shr 20]);
    end;
    FSrc := OpenSeqRead(FPath);
    InvalidateMatchingIndex(Actual);

    case ARes.Mode of
      femInPlace:
        begin
          FProgressTotal := ZoneBytes;
          RecoveryStream := WriteSparseRecoveryFile;
          if RecoveryStream is TFileStream then
            RecoveryPath := TFileStream(RecoveryStream).FileName;
          try
            FreeAndNil(FSrc);
            for I := 0 to High(FSpans) do
              if Length(FEntries[I].Payload) > 0 then
              begin
                Target.Position := FSpans[I].S;
                Target.WriteBuffer(FEntries[I].Payload[1], Length(FEntries[I].Payload));
              end;
            FlushStream(Target);
            SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
          except
            RestoreFailedEdit(RecoveryStream, Target);
            raise;
          end;
          FreeAndNil(Target);
          FreeAndNil(RecoveryStream);
        end;
      femShift:
        if FBlockShift then
        begin
          { Sem espaco para o sufixo inteiro: diario da zona e de cada bloco. }
          FProgressTotal := (FSize - FFirstStart) + Suffix;
          RecoveryStream := WriteBlockRecoveryFile;
          if RecoveryStream is TFileStream then
            RecoveryPath := TFileStream(RecoveryStream).FileName;
          try
            if LastEnd > FFirstStart then
              AppendRecoveryBlock(RecoveryStream, FFirstStart, LastEnd - FFirstStart);
            MoveSuffixBlocks(Target, RecoveryStream, LastEnd, FSize, NetDelta);
            Target.Position := FFirstStart;
            { O bloco da zona vem depois do cabecalho FFJ4 e dos 16 bytes do registo. }
            WriteStitched(RecoveryStream, (FRecoveryDataOffset + 16) - FFirstStart,
              Target, False, LastEnd);
            Target.Size := NewSize;
            FlushStream(Target);
            SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
          except
            RestoreFailedEdit(RecoveryStream, Target);
            raise;
          end;
          FreeAndNil(Target);
          FreeAndNil(RecoveryStream);
        end
        else
        begin
          { Diario do sufixo [FirstStart, FSize) + costura. O original so muda
            depois de o diario estar gravado. }
          FProgressTotal := (FSize - FFirstStart) + Suffix;
          RecoveryStream := WriteRecoveryFile(FFirstStart, FSize, FSize, High(Int64), 0);
          if RecoveryStream is TFileStream then
            RecoveryPath := TFileStream(RecoveryStream).FileName;
          try
            FreeAndNil(FSrc);
            Target.Position := FFirstStart;
            WriteStitched(RecoveryStream, FRecoveryDataOffset - FFirstStart,
              Target, False, FSize);
            Target.Size := NewSize;
            FlushStream(Target);
            SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
          except
            RestoreFailedEdit(RecoveryStream, Target);
            raise;
          end;
          FreeAndNil(Target);
          FreeAndNil(RecoveryStream);
        end;
    else
      begin
        { Apagar cedo / encolher com sufixo grande: rewrite 1× (temp + rename). }
        ARes.Mode := femRewrite;
        FProgressTotal := FSize;
        FRecoveryBytes := 0;
        Tmp := FastFileScratchTempPathNearFile('edit', FPath);
        if UnUtils.VolumeFreeBytes(Tmp, FreeBytes) and
           (FreeBytes < NewSize + FREE_SPACE_MARGIN) then
          raise Exception.CreateFmt('Not enough free disk space to save the edit ' +
            '(%d MB needed, %d MB free).',
            [(NewSize + FREE_SPACE_MARGIN) shr 20, FreeBytes shr 20]);
        FreeAndNil(Target);
        Done := False;
        Dst := OpenSeqCreate(Tmp);
        try
          try
            CopyRange(FSrc, 0, FFirstStart, Dst, High(Int64), 0, True);
            WriteStitched(FSrc, 0, Dst, True, FSize);
            FlushStream(Dst);
            FreeAndNil(Dst);
            FreeAndNil(FSrc);
            if not UnUtils.TryRenameTempOverTarget(Tmp, FPath, Err) then
              raise Exception.Create(Err);
            Done := True;
          finally
            Dst.Free;
          end;
        finally
          if not Done then
            UnUtils.TryDeleteFileWithRetry(Tmp, 6, 40);
        end;
      end;
    end;

    if RecoveryPath <> '' then
      UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
    ARes.SizeBefore := FSize;
    ARes.SizeAfter := NewSize;
    ARes.TargetExists := True;
    ARes.IndexReady := False;
    ARes.DataMs := Int64(GetTickCount64 - T0);
    FillTelemetry(ARes, Suffix);
  finally
    RecoveryStream.Free;
    Target.Free;
    FSrc.Free;
    FSrc := nil;
  end;
end;

procedure TFastLineEditor.RunMulti(const AEntries: TFastReplaceEntries;
  const AEol: RawByteString; var ARes: TFastEditResult);
var
  I, NSpans: Integer;
  Loc, Prev, Next, FirstLoc: TLineLoc;
  HavePrev, AllSame: Boolean;
  CurLine, Delta: Int64;
  T0: UInt64;
begin
  T0 := GetTickCount64;
  FEntries := AEntries;
  Validate;
  ARes.SizeBefore := FSize;
  ARes.ExistingLines := FMetaLines - 1;
  if ReadByteAt(FSize - 1) <> FReq.TermByte then
    Inc(ARes.ExistingLines);

  SetLength(FSpans, Length(FEntries));
  NSpans := 0;
  HavePrev := False;
  FirstLoc.Offset0 := FSize;
  FirstLoc.TermsBefore := FMetaLines - 1;
  I := 0;
  while (I < Length(FEntries)) and (FEntries[I].Line <= ARes.ExistingLines) do
  begin
    if (I > 0) and (FEntries[I].Line <= FEntries[I - 1].Line) then
      raise EFastEditNotApplicable.Create('entries not sorted');
    if HavePrev then
      Loc := LocateLineFrom(Prev, FEntries[I].Line)
    else
      Loc := LocateLine(FEntries[I].Line);
    Next := LocateLineFrom(Loc, FEntries[I].Line + 1);
    if NSpans = 0 then
      FirstLoc := Loc;
    FSpans[NSpans].S := Loc.Offset0;
    FSpans[NSpans].E := Next.Offset0;
    FSpans[NSpans].Entry := I;
    Inc(NSpans);
    Prev := Next;
    HavePrev := True;
    if (I and 1023) = 0 then
      CheckStop;
    Inc(I);
  end;
  SetLength(FSpans, NSpans);

  { Alem do fim: linhas vazias ate ao numero pedido (como o caminho completo). }
  FAppend := '';
  CurLine := ARes.ExistingLines + 1;
  while I < Length(FEntries) do
  begin
    while CurLine < FEntries[I].Line do
    begin
      AppendBytes(FAppend, AEol);
      Inc(CurLine);
    end;
    AppendBytes(FAppend, FEntries[I].Payload);
    CurLine := FEntries[I].Line + 1;
    Inc(I);
  end;

  FFirstStart := FirstLoc.Offset0;
  Delta := Length(FAppend);
  AllSame := FAppend = '';
  for I := 0 to NSpans - 1 do
    Inc(Delta, Int64(Length(FEntries[FSpans[I].Entry].Payload)) - (FSpans[I].E - FSpans[I].S));
  if AllSame then
    for I := 0 to NSpans - 1 do
      if not ((Length(FEntries[FSpans[I].Entry].Payload) = FSpans[I].E - FSpans[I].S) and
              SameTermLayoutAt(FSpans[I].S, FEntries[FSpans[I].Entry].Payload)) then
      begin
        AllSame := False;
        Break;
      end;
  ARes.TargetExists := True;
  ARes.LocateMs := Int64(GetTickCount64 - T0);

  if NSpans + Length(FAppend) = 0 then
  begin
    ARes.Mode := femInPlace;
    ARes.SizeAfter := FSize;
    ARes.LineCountAfter := FMetaLines;
    ARes.IndexReady := True;
    Exit;
  end;
  CommitSpans(FirstLoc.TermsBefore, Delta, AllSame, True, nil, ARes);
end;

{ Grava FSpans/FEntries/FAppend. O original so' muda com o diario ja gravado, ou por
  rename de um temporario completo. AKeepIndex: Validate correu e FCkpt esta aberto. }
procedure TFastLineEditor.CommitSpans(const ATermsBefore, ADelta: Int64;
  const AAllSame, AKeepIndex: Boolean; const ABeforeSwap: TProc; var ARes: TFastEditResult);
var
  I: Integer;
  FreeBytes, Sz, Zone: Int64;
  T0: UInt64;
  Target, RecoveryStream, Dst: TStream;
  RecoveryPath, Tmp, Err: string;
  Wt: TFileTime;
  Done: Boolean;
  Space: EFastEditNoSpace;

  procedure CheckIdentity(AStream: TStream);
  var
    Actual: TByHandleFileInformation;
  begin
    if FCheckIdentity then
      CheckExpectedFile(AStream, FExpected, Actual);
  end;

  procedure BeforeSwap;
  begin
    if Assigned(ABeforeSwap) then
      ABeforeSwap();
  end;

  procedure FinishIndexes;
  begin
    if not AKeepIndex then Exit;
    ARes.LineCountAfter := FBuilder.LineCount + 1;
    ARes.IndexReady := CommitIndexes;
  end;

begin
  T0 := GetTickCount64;
  RecoveryPath := '';
  FRecoveryBytes := 0;
  { O diario e a regravacao comecam na primeira alteracao, nao na ultima. }
  Zone := FSize - FFirstStart;
  if AAllSame then
    ARes.Mode := femInPlace
  else if Int64(2) * Zone < FSize then
    ARes.Mode := femShift
  else
    ARes.Mode := femRewrite;
  if (ARes.Mode = femShift) and UnUtils.VolumeFreeBytes(EnsureFastFileTempDir, FreeBytes) and
     (FreeBytes < Zone + FREE_SPACE_MARGIN) then
    ARes.Mode := femRewrite;

  Target := nil;
  if ARes.Mode in [femInPlace, femShift] then
  begin
    try
      Target := OpenTargetReadWrite;
    except
      on E1: Exception do
      begin
        LogAsync(FastFileRuntimeLogPath, '[EditFast] merge in-place open failed: ' +
          E1.Message);
        raise;
      end;
    end;
  end;

  try
    if Target <> nil then
      CheckIdentity(Target);
    case ARes.Mode of
      femInPlace:
        begin
          FProgressTotal := 0;
          for I := 0 to High(FSpans) do
            Inc(FProgressTotal, FSpans[I].E - FSpans[I].S);
          RecoveryStream := WriteSparseRecoveryFile;
          try
            if RecoveryStream is TFileStream then
              RecoveryPath := TFileStream(RecoveryStream).FileName;
            for I := 0 to High(FSpans) do
            begin
              Target.Position := FSpans[I].S;
              Target.WriteBuffer(FEntries[FSpans[I].Entry].Payload[1],
                Length(FEntries[FSpans[I].Entry].Payload));
            end;
            FlushStream(Target);
            SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
          except
            RestoreFailedEdit(RecoveryStream, Target);
            raise;
          end;
          FreeAndNil(Target);
          FreeAndNil(RecoveryStream);
          if RecoveryPath <> '' then
            UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
          RecoveryPath := '';
          ARes.LineCountAfter := FMetaLines;
          ARes.IndexReady := AKeepIndex;
        end;
      femShift:
        begin
          { Alteracao perto do fim: diario do sufixo + costura (custo ~sufixo). }
          FProgressTotal := 2 * Zone;
          if AKeepIndex then
            BeginIndexes(ATermsBefore);
          RecoveryStream := WriteRecoveryFile(FFirstStart, FSize, FSize, High(Int64), 0);
          try
            if RecoveryStream is TFileStream then
              RecoveryPath := TFileStream(RecoveryStream).FileName;
            Target.Position := FFirstStart;
            WriteStitched(RecoveryStream, FRecoveryDataOffset - FFirstStart, Target, False, FSize);
            Target.Size := Target.Position;
            FlushStream(Target);
            SetRecoveryState(RecoveryStream, RECOVERY_STATE_DONE);
          except
            RestoreFailedEdit(RecoveryStream, Target);
            raise;
          end;
          FreeAndNil(Target);
          FreeAndNil(RecoveryStream);
          BeforeSwap;
          FinishIndexes;
        end;
    else
      begin
        FProgressTotal := FSize;
        Tmp := FastFileScratchTempPathNearFile('merge', FPath);
        if UnUtils.VolumeFreeBytes(Tmp, FreeBytes) and
           (FreeBytes < FSize + ADelta + FREE_SPACE_MARGIN) then
        begin
          Space := EFastEditNoSpace.CreateFmt('Not enough free disk space to save the merge ' +
            '(%d MB needed, %d MB free).', [(FSize + ADelta) shr 20, FreeBytes shr 20]);
          Space.Needed := FSize + ADelta;
          Space.FreeBytes := FreeBytes;
          raise Space;
        end;
        if AKeepIndex then
          BeginIndexes(ATermsBefore);
        Done := False;
        Dst := OpenSeqCreate(Tmp);
        try
          try
            CopyRange(FSrc, 0, FFirstStart, Dst, High(Int64), 0, True);
            WriteStitched(FSrc, 0, Dst, True, FSize);
            FlushStream(Dst);
            FreeAndNil(Dst);
            CheckStop;
            CheckIdentity(FSrc);
            BeforeSwap;
            FreeAndNil(FSrc);
            if not UnUtils.TryRenameTempOverTarget(Tmp, FPath, Err) then
              raise Exception.Create(Err);
            Done := True;
          finally
            Dst.Free;
          end;
        finally
          if not Done then
            UnUtils.TryDeleteFileWithRetry(Tmp, 6, 40);
        end;
        FinishIndexes;
      end;
    end;
    if RecoveryPath <> '' then
      UnUtils.TryDeleteFileWithRetry(RecoveryPath, 6, 40);
  finally
    Target.Free;
  end;

  UnUtils.GetFileSizeAndWriteTime(FPath, Sz, Wt);
  ARes.SizeAfter := Sz;
  if ARes.IndexReady then
    SaveLineIndexCache(FPath, Sz, ARes.LineCountAfter, Wt)
  else if AKeepIndex then
    UnUtils.TryDeleteFileWithRetry(LineIndexCachePath, 6, 40);
  ARes.DataMs := Int64(GetTickCount64 - T0);
  FillTelemetry(ARes, Zone);
end;

procedure TFastLineEditor.RunCommit(const ARanges: TFastByteRanges; const ATermsBefore: Int64;
  const AExpectedFile: TByHandleFileInformation; const ABeforeSwap: TProc;
  var ARes: TFastEditResult);
var
  I: Integer;
  LastEnd, Delta, Span: Int64;
  Loc: TLineLoc;
  KeepIndex, AllSame: Boolean;
  Actual: TByHandleFileInformation;
begin
  if Length(ARanges) = 0 then
    raise EArgumentException.Create('At least one edit byte range is required');
  KeepIndex := False;
  Loc.TermsBefore := 0;
  if ATermsBefore >= 0 then
    try
      Validate;
      Loc := LocateLine(ATermsBefore + 1);
      { O indice tem de concordar com quem localizou o intervalo (linha 1: BOM). }
      KeepIndex := (Loc.Offset0 = ARanges[0].Start0) or (ATermsBefore = 0);
    except
      on E: EFastEditNotApplicable do
        LogAsync(FastFileRuntimeLogPath, '[EditFast] index not kept: ' + E.Message);
    end;
  if FSrc = nil then
    FSrc := OpenSeqRead(FPath);
  FSize := (Int64(AExpectedFile.nFileSizeHigh) shl 32) or AExpectedFile.nFileSizeLow;
  FExpected := AExpectedFile;
  FCheckIdentity := True;
  CheckExpectedFile(FSrc, AExpectedFile, Actual);
  ARes.SizeBefore := FSize;

  SetLength(FSpans, Length(ARanges));
  SetLength(FEntries, Length(ARanges));
  FAppend := '';
  LastEnd := 0;
  Delta := 0;
  AllSame := True;
  for I := 0 to High(ARanges) do
  begin
    if (ARanges[I].Start0 < LastEnd) or (ARanges[I].End0 < ARanges[I].Start0) or
       (ARanges[I].End0 > FSize) then
      raise EArgumentOutOfRangeException.Create('Invalid or overlapping edit byte ranges');
    LastEnd := ARanges[I].End0;
    Span := ARanges[I].End0 - ARanges[I].Start0;
    Inc(Delta, Int64(Length(ARanges[I].Payload)) - Span);
    FSpans[I].S := ARanges[I].Start0;
    FSpans[I].E := ARanges[I].End0;
    FSpans[I].Entry := I;
    FEntries[I].Payload := ARanges[I].Payload;
    if AllSame then
      AllSame := (Length(ARanges[I].Payload) = Span) and
        SameTermLayoutAt(ARanges[I].Start0, ARanges[I].Payload);
  end;
  FFirstStart := ARanges[0].Start0;
  ARes.TargetExists := True;
  CommitSpans(Loc.TermsBefore, Delta, AllSame, KeepIndex, ABeforeSwap, ARes);
end;

procedure FastCommitRanges(const AFileName: string; const ATermByte: Byte;
  const ARanges: TFastByteRanges; const ATermsBefore: Int64;
  const AExpectedFile: TByHandleFileInformation; out ARes: TFastEditResult;
  const AShouldStop: TFastEditShouldStop; const AOnProgress: TFastEditProgress;
  const ABeforeSwap: TProc);
var
  Req: TFastEditRequest;
  Ed: TFastLineEditor;
begin
  ARes := Default(TFastEditResult);
  Req := Default(TFastEditRequest);
  Req.FileName := AFileName;
  Req.Kind := fekReplace;
  Req.TermByte := ATermByte;
  Ed := TFastLineEditor.Create(Req, AShouldStop, AOnProgress);
  try
    Ed.RunCommit(ARanges, ATermsBefore, AExpectedFile, ABeforeSwap, ARes);
  finally
    Ed.Free;
  end;
end;

function TryFastMultiReplace(const AFileName: string; const ATermByte: Byte;
  const AEol: RawByteString; const AEntries: TFastReplaceEntries;
  out ARes: TFastEditResult; const AShouldStop: TFastEditShouldStop;
  const AOnProgress: TFastEditProgress): Boolean;
var
  Req: TFastEditRequest;
  Ed: TFastLineEditor;
begin
  ARes := Default(TFastEditResult);
  Result := False;
  Req := Default(TFastEditRequest);
  Req.FileName := AFileName;
  Req.Kind := fekReplace;
  Req.TermByte := ATermByte;
  Ed := TFastLineEditor.Create(Req, AShouldStop, AOnProgress);
  try
    try
      Ed.RunMulti(AEntries, AEol, ARes);
      Result := True;
    except
      on E: EFastEditNotApplicable do
      begin
        LogAsync(FastFileRuntimeLogPath, '[EditFast] merge not applicable: ' + E.Message);
        ARes := Default(TFastEditResult);
      end;
    end;
  finally
    Ed.Free;
  end;
end;

function TryFastLineEdit(const AReq: TFastEditRequest; out ARes: TFastEditResult;
  const AShouldStop: TFastEditShouldStop; const AOnProgress: TFastEditProgress): Boolean;
var
  Ed: TFastLineEditor;
begin
  ARes := Default(TFastEditResult);
  Result := False;
  Ed := TFastLineEditor.Create(AReq, AShouldStop, AOnProgress);
  try
    try
      Ed.Run(ARes);
      Result := True;
    except
      on E: EFastEditNotApplicable do
      begin
        LogAsync(FastFileRuntimeLogPath, '[EditFast] not applicable: ' + E.Message);
        ARes := Default(TFastEditResult);
      end;
    end;
  finally
    Ed.Free;
  end;
end;

procedure FastEditByteRange(const AFileName: string; const AStart0, AEnd0: Int64;
  const APayload: RawByteString; const AExpectedFile: TByHandleFileInformation;
  out ARes: TFastEditResult; const AShouldStop: TFastEditShouldStop;
  const AOnProgress: TFastEditProgress);
var
  Req: TFastEditRequest;
  Ed: TFastLineEditor;
begin
  ARes := Default(TFastEditResult);
  Req := Default(TFastEditRequest);
  Req.FileName := AFileName;
  Req.Payload := APayload;
  Ed := TFastLineEditor.Create(Req, AShouldStop, AOnProgress);
  try
    Ed.RunByteRange(AStart0, AEnd0, AExpectedFile, ARes);
  finally
    Ed.Free;
  end;
end;

procedure FastEditByteRanges(const AFileName: string; const ARanges: TFastByteRanges;
  const AExpectedFile: TByHandleFileInformation; out ARes: TFastEditResult;
  const AShouldStop: TFastEditShouldStop; const AOnProgress: TFastEditProgress);
var
  Req: TFastEditRequest;
  Ed: TFastLineEditor;
begin
  ARes := Default(TFastEditResult);
  Req := Default(TFastEditRequest);
  Req.FileName := AFileName;
  Ed := TFastLineEditor.Create(Req, AShouldStop, AOnProgress);
  try
    Ed.RunByteRanges(ARanges, AExpectedFile, ARes);
  finally
    Ed.Free;
  end;
end;

end.
