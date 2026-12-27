unit uLineLocator;

{ Localizacao de linha: a unica rotina que transforma um numero de linha em posicao no arquivo.

  Reconhece os dois indices gravados ao lado do executavel:
  - temp.txt: um registro por linha (arquivos ate' 2 GB);
  - temp_ckpt.txt: um registro a cada CKPT_INTERVAL linhas (o unico acima de 2 GB).

  O indice so' e' usado quando temp_index.meta descreve este arquivo (caminho, tamanho e data),
  o numero de registros confere e a posicao encontrada vem logo depois de uma quebra de linha.
  Sem indice valido, le desde o inicio e guarda os proprios checkpoints na memoria, ou recusa
  (IndexOnly). Nunca adivinha a posicao.

  Log que so' cresceu: GrownLineIndexUsable aceita o trecho ja' indexado depois de conferir
  que os inicios de linha desse trecho continuam iguais aos do indice. }

interface

uses
  Windows, SysUtils, Classes, Generics.Collections, uTextEncoding, UnBufferedTextWriter;

type
  TLineIndexKind = (likNone, likDense, likSparse);

  { True = parar. ADone: bytes ja' lidos. }
  TLineLocatorPoll = function(const ADone, ATotal: Int64): Boolean of object;

  { Inicio (a partir de 0) de uma linha (1-based) que o chamador ja' conhece. }
  TLineHint = record
    Line, Ofs: Int64;
  end;

  TLineLocator = class
  private
    FPath: string;
    FSrc, FIdx: THandle;
    FKind: TLineIndexKind;
    FSize, FLines, FIndexSize: Int64;
    FTerm: Byte;
    FScan: TEncodedLineScanKind;
    FUnit: Integer;
    FIndexOnly, FCancelled, FLastHadBreak: Boolean;
    FOnPoll: TLineLocatorPoll;
    FBuf: TBytes;
    FBufOfs: Int64;
    FBufLen, FChunk: Integer;
    FSincePoll: Int64;
    FIdxBuf: TBytes;
    FIdxFirst, FIdxCount: Int64;
    { Inicio conhecido mais recente: linhas seguidas sao lidas sem voltar ao indice. }
    FCurLine, FCurOfs: Int64;
    FMem: TList<Int64>;
    FHints: TArray<TLineHint>;
    procedure OpenIndex(const AStamp: Int64; AIndexedSize: Int64);
    procedure DropIndex;
    function IndexRecord(const ARec: Int64; out AOfs: Int64): Boolean;
    function ReadAt(const AOfs: Int64; P: PByte; ALen: Integer): Integer;
    function Load(const AOfs: Int64): Boolean;
    function StartsLine(const AOfs: Int64): Boolean;
    function NextLine(AFrom: Int64; out ANext: Int64): Boolean;
    procedure Known(const ALine, AOfs: Int64);
    function Bounds(const ALine: Int64; out AStart, AEnd: Int64): Boolean;
    function UnitIs(P: PByte; AValue: Byte): Boolean;
    function GetIndexed: Boolean;
    function NearestHint(const ALine: Int64; out AHint: TLineHint): Boolean;
  public
    { AIndexedSize >= 0: arquivo que so' cresce (Tail). Aceita o indice feito para esse tamanho,
      mesmo que o arquivo ja' tenha crescido de novo; as linhas alem dele nao existem para o indice. }
    constructor Create(const APath: string; AIndexedSize: Int64 = -1);
    destructor Destroy; override;
    { Inicio da linha (1-based), em bytes a partir de 0. False: a linha nao existe, foi cancelado,
      ou nao ha' indice valido e IndexOnly esta' ligado. }
    function Locate(const ALine: Int64; out AStart: Int64): Boolean;
    { Como Locate; se o arquivo cresceu alem do indice aceito, segue a partir da ultima linha indexada. }
    function LocateCurrent(const ALine: Int64; out AStart: Int64): Boolean;
    { Os inicios de linha do trecho indexado ainda coincidem com o indice. }
    function PrefixMatchesIndex: Boolean;
    { Bytes da linha sem a quebra, ate' AMaxLen. }
    function ReadLine(const ALine: Int64; AMaxLen: Integer; out AText: AnsiString;
      out AHadCR: Boolean): Boolean;
    { Sem indice em disco (abertura instantanea): de onde partir, em ordem de linha. }
    property Hints: TArray<TLineHint> read FHints write FHints;
    property Indexed: Boolean read GetIndexed;
    property Kind: TLineIndexKind read FKind;
    property FileSize: Int64 read FSize;
    property LineCount: Int64 read FLines;
    property IndexSize: Int64 read FIndexSize;
    property IndexOnly: Boolean read FIndexOnly write FIndexOnly;
    property Cancelled: Boolean read FCancelled;
    { A ultima linha lida terminava em quebra (False so' na ultima linha do arquivo). }
    property LastHadBreak: Boolean read FLastHadBreak;
    property OnPoll: TLineLocatorPoll read FOnPoll write FOnPoll;
  end;

  { Saida de linhas exportadas, com a quebra e a codificacao da origem. }
  TLineTextWriter = class
  private
    FWriter: TBufferedTextWriter;
    FEnc: string;
    FWide, FMac, FAnyCR: Boolean;
  public
    constructor Create(const AOutFile, ASourceFile: string);
    destructor Destroy; override;
    procedure WriteLine(const AText: AnsiString; AHadCR: Boolean);
    property Wide: Boolean read FWide;
  end;

  TLineIndexGrowth = record
    NewSize: Int64;        { bytes ja' contados }
    LineCount: Int64;      { como no F5: quebras + 1 }
    FirstNew, LastNew: Int64;   { linhas novas com texto; FirstNew > LastNew = nenhuma }
    Indexed: Boolean;      { o indice em disco descreve NewSize }
  end;

{ Arquivo que cresceu no fim: conta as linhas novas e continua os indices que valiam para
  AOldSize/AOldLines. False se nao cresceu. }
function GrowLineIndex(const APath: string; const AOldSize, AOldLines: Int64;
  out AGrowth: TLineIndexGrowth): Boolean;

{ O arquivo termina em quebra de linha (ou esta' vazio): a ultima linha do indice nao tem texto. }
function FileEndsWithLineBreak(const APath: string; ASize: Int64 = -1): Boolean;

{ Indice que descreve APath, para quem le o indice fora daqui (ScriptEngine). AFromLine: primeira
  linha que sera' pedida; a posicao dela e' conferida. }
function ValidLineIndexFor(const APath: string; const AIndexedSize, AFromLine: Int64;
  out AIndexPath: string; out ASparse: Boolean): Boolean;

{ Parte de RUNFILE que diz ao ScriptEngine qual indice usar. }
function LineIndexPayload(const AIndexPath: string; ASparse: Boolean): string;

{ True quando o arquivo cresceu e o prefixo descrito pelo meta ainda tem os mesmos inicios
  de linha do indice. AIndexedSize: tamanho para o qual o indice foi feito. }
function GrownLineIndexUsable(const APath: string; out AIndexedSize: Int64): Boolean;

implementation

uses
  Math, UnConsts, UnUtils, uFastFilePaths, uEolPolicy, uFastLineSearch;

const
  CHUNK_FIRST = 64 * 1024;
  CHUNK_MAX = 1024 * 1024;
  POLL_BYTES = 16 * 1024 * 1024;
  IDX_BLOCK = 512;
  SHARE_ALL = FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE;

function OpenShared(const APath: string): THandle;
begin
  Result := CreateFile(PChar(APath), GENERIC_READ, SHARE_ALL, nil, OPEN_EXISTING,
    FILE_ATTRIBUTE_NORMAL, 0);
end;

procedure HandleStamp(AHandle: THandle; out ASize, AStamp: Int64);
var
  Info: TByHandleFileInformation;
begin
  if not GetFileInformationByHandle(AHandle, Info) then RaiseLastOSError;
  ASize := (Int64(Info.nFileSizeHigh) shl 32) or Int64(Info.nFileSizeLow);
  AStamp := (Int64(Info.ftLastWriteTime.dwHighDateTime) shl 32) or
    Int64(Info.ftLastWriteTime.dwLowDateTime);
end;

{ Leitura por posicao, sem mexer no ponteiro do arquivo. }
function HandleReadAt(AHandle: THandle; const AOfs: Int64; P: PByte; ALen: Integer): Integer;
var
  Ov: TOverlapped;
  Got: DWORD;
  Pos: Int64;
begin
  Result := 0;
  while Result < ALen do
  begin
    Pos := AOfs + Result;
    FillChar(Ov, SizeOf(Ov), 0);
    Ov.Offset := DWORD(Pos and $FFFFFFFF);
    Ov.OffsetHigh := DWORD(Pos shr 32);
    Got := 0;
    if not ReadFile(AHandle, P[Result], DWORD(ALen - Result), Got, @Ov) then
    begin
      if GetLastError = ERROR_HANDLE_EOF then Exit;
      RaiseLastOSError;
    end;
    if Got = 0 then Exit;
    Inc(Result, Integer(Got));
  end;
end;

{ 18 digitos alinhados a' direita, 1-based. AOfs volta 0-based. }
function ParseRecord(P: PByte; out AOfs: Int64): Boolean;
var
  I: Integer;
  V: Int64;
  Seen: Boolean;
begin
  V := 0;
  Seen := False;
  for I := 0 to 17 do
    case P[I] of
      Ord('0')..Ord('9'):
        begin
          V := V * 10 + (P[I] - Ord('0'));
          Seen := True;
        end;
      Ord(' '), Ord('-'):
        if Seen then Exit(False);
    else
      Exit(False);
    end;
  AOfs := V - 1;
  Result := Seen and (V > 0);
end;

{ TLineLocator }

constructor TLineLocator.Create(const APath: string; AIndexedSize: Int64);
var
  Stamp: Int64;
begin
  inherited Create;
  FIdx := INVALID_HANDLE_VALUE;
  FPath := ExpandFileName(APath);
  FSrc := OpenShared(FPath);
  if FSrc = INVALID_HANDLE_VALUE then RaiseLastOSError;
  HandleStamp(FSrc, FSize, Stamp);
  FTerm := LineTermByteForFile(FPath);
  FScan := EncodedLineScanKindOf(DetectTextFileEncoding(FPath));
  FUnit := EncodedLineUnitBytes(FScan);
  FChunk := CHUNK_FIRST;
  SetLength(FBuf, CHUNK_MAX);
  FMem := TList<Int64>.Create;
  FMem.Add(0);
  FIndexSize := 0;
  OpenIndex(Stamp, AIndexedSize);
end;

destructor TLineLocator.Destroy;
begin
  if (FIdx <> 0) and (FIdx <> INVALID_HANDLE_VALUE) then CloseHandle(FIdx);
  if (FSrc <> 0) and (FSrc <> INVALID_HANDLE_VALUE) then CloseHandle(FSrc);
  FMem.Free;
  inherited;
end;

procedure TLineLocator.OpenIndex(const AStamp: Int64; AIndexedSize: Int64);
var
  Size, Stamp, Lines, Size2, Stamp2, Lines2, IdxSize, Dummy: Int64;

  function Describes(out ASize, ATime, ALines: Int64): Boolean;
  var
    Path: string;
  begin
    Result := ReadLineIndexMetaRecord(LineIndexCachePath, Path, ASize, ATime, ALines) and
      SameText(Path, FPath);
    if not Result then Exit;
    if AIndexedSize >= 0 then
      Result := (ASize = AIndexedSize) and ((ASize < FSize) or ((ASize = FSize) and (ATime = AStamp)))
    else
      Result := (ASize = FSize) and (ATime = AStamp);
  end;

  function TryOpen(const AName: string; ARecords: Int64): Boolean;
  begin
    FIdx := OpenShared(FastFileExeDirPath(AName));
    Result := FIdx <> INVALID_HANDLE_VALUE;
    if not Result then Exit;
    HandleStamp(FIdx, IdxSize, Dummy);
    Result := IdxSize = ARecords * INDEX_RECORD_SIZE;
    if Result then Exit;
    CloseHandle(FIdx);
    FIdx := INVALID_HANDLE_VALUE;
  end;

  { Uma edicao pode ter refeito um indice e deixado o outro: os dois tem de concordar no fim. }
  function DenseAgrees: Boolean;
  var
    H: THandle;
    B: array[0..INDEX_RECORD_SIZE - 1] of Byte;
    K, A, C: Int64;
  begin
    Result := True;
    K := (Lines - 1) div CKPT_INTERVAL;
    H := OpenShared(FastFileExeDirPath(TEMP_CKPT_FILE));
    if H = INVALID_HANDLE_VALUE then Exit;
    try
      HandleStamp(H, IdxSize, Dummy);
      if IdxSize <> (K + 1) * INDEX_RECORD_SIZE then Exit;
      Result := (HandleReadAt(H, K * INDEX_RECORD_SIZE, @B[0], SizeOf(B)) = SizeOf(B)) and
        ParseRecord(@B[0], C) and IndexRecord(K * CKPT_INTERVAL, A) and (A = C);
    finally
      CloseHandle(H);
    end;
  end;

begin
  if not Describes(Size, Stamp, Lines) then Exit;
  FLines := Lines;
  if TryOpen(TEMPFILE, Lines) then
  begin
    FKind := likDense;
    if not DenseAgrees then DropIndex;
  end
  else if TryOpen(TEMP_CKPT_FILE, 1 + (Lines - 1) div CKPT_INTERVAL) then
    FKind := likSparse;
  { O indice pode ter sido trocado entre a leitura do meta e a abertura. }
  if (FKind <> likNone) and not (Describes(Size2, Stamp2, Lines2) and
     (Size2 = Size) and (Stamp2 = Stamp) and (Lines2 = Lines)) then
    DropIndex;
  if FKind = likNone then
  begin
    FLines := 0;
    FIndexSize := 0;
  end
  else
    FIndexSize := Size;
end;

procedure TLineLocator.DropIndex;
begin
  FKind := likNone;
  FLines := 0;
  FIndexSize := 0;
  if FIdx <> INVALID_HANDLE_VALUE then CloseHandle(FIdx);
  FIdx := INVALID_HANDLE_VALUE;
  FIdxCount := 0;
  FCurLine := 0;
end;

function TLineLocator.GetIndexed: Boolean;
begin
  Result := FKind <> likNone;
end;

function TLineLocator.IndexRecord(const ARec: Int64; out AOfs: Int64): Boolean;
begin
  Result := False;
  AOfs := -1;
  if ARec < 0 then Exit;
  if (ARec < FIdxFirst) or (ARec >= FIdxFirst + FIdxCount) then
  begin
    if FIdxBuf = nil then SetLength(FIdxBuf, IDX_BLOCK * INDEX_RECORD_SIZE);
    FIdxFirst := ARec;
    FIdxCount := HandleReadAt(FIdx, ARec * INDEX_RECORD_SIZE, @FIdxBuf[0], Length(FIdxBuf)) div
      INDEX_RECORD_SIZE;
    if FIdxCount = 0 then Exit;
  end;
  Result := ParseRecord(@FIdxBuf[(ARec - FIdxFirst) * INDEX_RECORD_SIZE], AOfs) and (AOfs <= FSize);
end;

function TLineLocator.ReadAt(const AOfs: Int64; P: PByte; ALen: Integer): Integer;
begin
  Result := HandleReadAt(FSrc, AOfs, P, ALen);
end;

{ Deixa AOfs dentro do buffer. O buffer comeca sempre em multiplo de 4: um caractere UTF-16 ou
  UTF-32 nunca fica partido entre dois blocos. }
function TLineLocator.Load(const AOfs: Int64): Boolean;
var
  Start: Int64;
begin
  if (AOfs >= FBufOfs) and (AOfs < FBufOfs + FBufLen) then Exit(True);
  Start := AOfs and not Int64(3);
  if (FBufLen > 0) and (Start = FBufOfs + FBufLen) then
    FChunk := Min(FChunk * 2, CHUNK_MAX)
  else
    FChunk := CHUNK_FIRST;
  Inc(FSincePoll, FBufLen);
  if FSincePoll >= POLL_BYTES then
  begin
    FSincePoll := 0;
    if Assigned(FOnPoll) and FOnPoll(AOfs, FSize) then FCancelled := True;
  end;
  if FCancelled then Exit(False);
  FBufOfs := Start;
  FBufLen := ReadAt(Start, @FBuf[0], Integer(Min(Int64(FChunk), FSize - Start)));
  Result := AOfs < FBufOfs + FBufLen;
  { O arquivo encolheu durante a leitura. }
  if not Result then
    raise EInOutError.Create(SysErrorMessage(ERROR_HANDLE_EOF));
end;

function TLineLocator.StartsLine(const AOfs: Int64): Boolean;
var
  Pos: Int64;
  TermLen: Integer;
begin
  if AOfs = 0 then Exit(True);
  if (AOfs < FUnit) or (AOfs > FSize) or (AOfs mod FUnit <> 0) then Exit(False);
  Pos := AOfs - FUnit;
  if FScan in [elskUtf16BE, elskUtf32BE] then Pos := AOfs - 1;
  Result := Load(AOfs - FUnit) and IsEncodedLineTermAt(@FBuf[0], Integer(Pos - FBufOfs), Pos,
    FBufLen, FScan, FTerm, TermLen);
end;

{ Inicio da linha seguinte a' que contem AFrom. False: nao ha' outra quebra ate' o fim. }
function TLineLocator.NextLine(AFrom: Int64; out ANext: Int64): Boolean;
var
  Rel, N, TermLen: Integer;
begin
  Result := False;
  while AFrom < FSize do
  begin
    if not Load(AFrom) then Exit;
    Rel := Integer(AFrom - FBufOfs);
    while Rel < FBufLen do
    begin
      N := FastFindByte(@FBuf[Rel], FBufLen - Rel, FTerm);
      if N < 0 then Break;
      Inc(Rel, N);
      if FScan = elskByte then
      begin
        ANext := FBufOfs + Rel + 1;
        Exit(True);
      end;
      if IsEncodedLineTermAt(@FBuf[0], Rel, FBufOfs + Rel, FBufLen, FScan, FTerm, TermLen) then
      begin
        ANext := FBufOfs + Rel + TermLen;
        Exit(True);
      end;
      Inc(Rel);
    end;
    AFrom := FBufOfs + FBufLen;
  end;
end;

procedure TLineLocator.Known(const ALine, AOfs: Int64);
begin
  FCurLine := ALine;
  FCurOfs := AOfs;
  if (FKind = likNone) and ((ALine - 1) mod CKPT_INTERVAL = 0) and
     ((ALine - 1) div CKPT_INTERVAL = FMem.Count) then
    FMem.Add(AOfs);
end;

function TLineLocator.NearestHint(const ALine: Int64; out AHint: TLineHint): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := High(FHints);
  while Lo <= Hi do
  begin
    Mid := Lo + (Hi - Lo) div 2;
    if FHints[Mid].Line <= ALine then
      Lo := Mid + 1
    else
      Hi := Mid - 1;
  end;
  Result := Hi >= 0;
  if Result then AHint := FHints[Hi];
end;

function TLineLocator.Locate(const ALine: Int64; out AStart: Int64): Boolean;
var
  K, Line, Ofs, Next: Int64;
  Hint: TLineHint;
begin
  Result := False;
  AStart := -1;
  if (ALine < 1) or FCancelled then Exit;
  if Indexed and (ALine > FLines) then Exit;

  if FKind = likDense then
  begin
    if IndexRecord(ALine - 1, Ofs) and StartsLine(Ofs) then
    begin
      AStart := Ofs;
      Exit(True);
    end;
    if FCancelled then Exit;
    DropIndex;
  end;

  K := (ALine - 1) div CKPT_INTERVAL;
  if (FCurLine > K * CKPT_INTERVAL) and (FCurLine <= ALine) then
  begin
    Line := FCurLine;
    Ofs := FCurOfs;
  end
  else
  begin
    Line := K * CKPT_INTERVAL + 1;
    if (FKind = likSparse) and not (IndexRecord(K, Ofs) and StartsLine(Ofs)) then
    begin
      if FCancelled then Exit;
      DropIndex;
    end;
    if FKind = likNone then
    begin
      if FIndexOnly then Exit;
      K := Min(K, Int64(FMem.Count) - 1);
      Line := K * CKPT_INTERVAL + 1;
      Ofs := FMem[Integer(K)];
      if (FCurLine > Line) and (FCurLine <= ALine) then
      begin
        Line := FCurLine;
        Ofs := FCurOfs;
      end;
      if NearestHint(ALine, Hint) and (Hint.Line > Line) and StartsLine(Hint.Ofs) then
      begin
        Line := Hint.Line;
        Ofs := Hint.Ofs;
      end;
      if FCancelled then Exit;
    end;
  end;

  while Line < ALine do
  begin
    if not NextLine(Ofs, Next) then
    begin
      Known(Line, Ofs);
      Exit;
    end;
    Ofs := Next;
    Inc(Line);
    if FKind = likNone then Known(Line, Ofs);
  end;
  Known(Line, Ofs);
  AStart := Ofs;
  Result := True;
end;

function TLineLocator.LocateCurrent(const ALine: Int64; out AStart: Int64): Boolean;
var
  Line, Next: Int64;
begin
  Result := Locate(ALine, AStart);
  if Result or (not Indexed) or (ALine <= FLines) or FCancelled then Exit;
  if not Locate(FLines, AStart) then Exit;
  Line := FLines;
  while Line < ALine do
  begin
    if not NextLine(AStart, Next) then Exit;
    AStart := Next;
    Inc(Line);
  end;
  Result := True;
end;

function TLineLocator.PrefixMatchesIndex: Boolean;
var
  Line, Ofs, Next, RecOfs, Rec: Int64;
begin
  Result := False;
  if (not Indexed) or (FIndexSize < 0) or (FIndexSize > FSize) or FCancelled then Exit;
  Line := 1;
  Ofs := 0;
  while True do
  begin
    if FCancelled then Exit;
    if FKind = likDense then
    begin
      if (not IndexRecord(Line - 1, RecOfs)) or (RecOfs <> Ofs) then Exit;
    end
    else if ((Line - 1) mod CKPT_INTERVAL) = 0 then
    begin
      Rec := (Line - 1) div CKPT_INTERVAL;
      if (not IndexRecord(Rec, RecOfs)) or (RecOfs <> Ofs) then Exit;
    end;
    if Ofs >= FIndexSize then
      Exit(Line = FLines);
    if not NextLine(Ofs, Next) then
      Exit((Line = FLines) and (Ofs < FIndexSize));
    if Next > FIndexSize then
      Exit(Line = FLines);
    Ofs := Next;
    Inc(Line);
    if Line > FLines + 1 then Exit;
  end;
end;

function TLineLocator.Bounds(const ALine: Int64; out AStart, AEnd: Int64): Boolean;
begin
  Result := Locate(ALine, AStart);
  if not Result then Exit;
  if (FKind = likDense) and (ALine < FLines) then
  begin
    FLastHadBreak := True;
    if IndexRecord(ALine, AEnd) and (AEnd > AStart) then Exit;
    DropIndex;
    Exit(Bounds(ALine, AStart, AEnd));
  end;
  FLastHadBreak := NextLine(AStart, AEnd);
  if FCancelled then Exit(False);
  if FLastHadBreak then
    Known(ALine + 1, AEnd)
  else
    AEnd := FSize;
end;

function TLineLocator.UnitIs(P: PByte; AValue: Byte): Boolean;
begin
  case FScan of
    elskUtf16LE: Result := (P[0] = AValue) and (P[1] = 0);
    elskUtf16BE: Result := (P[0] = 0) and (P[1] = AValue);
    elskUtf32LE: Result := PCardinal(P)^ = AValue;
    elskUtf32BE: Result := PCardinal(P)^ = Cardinal(AValue) shl 24;
  else
    Result := P^ = AValue;
  end;
end;

function TLineLocator.ReadLine(const ALine: Int64; AMaxLen: Integer; out AText: AnsiString;
  out AHadCR: Boolean): Boolean;
var
  S, E: Int64;
  Len: Integer;
  P: PByte;
begin
  AText := '';
  AHadCR := False;
  Result := Bounds(ALine, S, E);
  if not Result or (E = S) then Exit;
  AMaxLen := AMaxLen - AMaxLen mod FUnit;
  Len := Integer(Min(E - S, Int64(AMaxLen)));
  SetLength(AText, Len);
  P := PByte(Pointer(AText));
  if (S >= FBufOfs) and (S + Len <= FBufOfs + FBufLen) then
    Move(FBuf[S - FBufOfs], P^, Len)
  else if ReadAt(S, P, Len) <> Len then
    raise EInOutError.Create(SysErrorMessage(ERROR_HANDLE_EOF));
  if E - S > Len then Exit;
  while (Len >= FUnit) and (UnitIs(P + Len - FUnit, 10) or UnitIs(P + Len - FUnit, 13)) do
  begin
    if UnitIs(P + Len - FUnit, 13) then AHadCR := True;
    Dec(Len, FUnit);
  end;
  SetLength(AText, Len);
end;

{ TLineTextWriter }

constructor TLineTextWriter.Create(const AOutFile, ASourceFile: string);
var
  Bom: AnsiString;
begin
  inherited Create;
  FEnc := DetectTextFileEncoding(ASourceFile);
  FWide := EncodedLineScanKindOf(FEnc) <> elskByte;
  FMac := LineTermByteForFile(ASourceFile) = 13;
  FWriter := TBufferedTextWriter.Create(AOutFile, 4 * 1024 * 1024);
  if not FWide then
  begin
    FWriter.LineBreak := OutputEolForFile(ASourceFile);
    Exit;
  end;
  case EncodedLineScanKindOf(FEnc) of
    elskUtf16LE: Bom := #$FF#$FE;
    elskUtf16BE: Bom := #$FE#$FF;
    elskUtf32LE: Bom := #$FF#$FE#0#0;
  else
    Bom := #0#0#$FE#$FF;
  end;
  FWriter.WriteRaw(Pointer(Bom), Length(Bom));
end;

destructor TLineTextWriter.Destroy;
begin
  FWriter.Free;
  inherited;
end;

procedure TLineTextWriter.WriteLine(const AText: AnsiString; AHadCR: Boolean);
var
  Brk: AnsiString;
  Skip: Integer;
begin
  if not FWide then
  begin
    FWriter.WriteLine(AText);
    Exit;
  end;
  { A marca de codificacao ja' foi escrita no comeco da saida. }
  Skip := 0;
  case EncodedLineScanKindOf(FEnc) of
    elskUtf16LE: if Copy(AText, 1, 2) = AnsiString(#$FF#$FE) then Skip := 2;
    elskUtf16BE: if Copy(AText, 1, 2) = AnsiString(#$FE#$FF) then Skip := 2;
    elskUtf32LE: if Copy(AText, 1, 4) = AnsiString(#$FF#$FE#0#0) then Skip := 4;
    elskUtf32BE: if Copy(AText, 1, 4) = AnsiString(#0#0#$FE#$FF) then Skip := 4;
  end;
  if Length(AText) > Skip then
    FWriter.WriteRaw(@AText[Skip + 1], Length(AText) - Skip);
  { A ultima linha, sem quebra propria, segue o estilo das anteriores. }
  FAnyCR := FAnyCR or AHadCR;
  Brk := EncodedOutputEolBytes(FEnc, FAnyCR and not FMac, FMac);
  FWriter.WriteRaw(Pointer(Brk), Length(Brk));
end;

{ --- arquivo que cresce ---------------------------------------------------- }

function EndsAtBreak(AHandle: THandle; const ASize: Int64; AScan: TEncodedLineScanKind;
  ATerm: Byte): Boolean;
var
  B: array[0..3] of Byte;
  U, Rel, TermLen: Integer;
begin
  if ASize = 0 then Exit(True);
  U := EncodedLineUnitBytes(AScan);
  if (ASize < U) or (ASize mod U <> 0) then Exit(False);
  if HandleReadAt(AHandle, ASize - U, @B[0], U) <> U then Exit(False);
  Rel := 0;
  if AScan in [elskUtf16BE, elskUtf32BE] then Rel := U - 1;
  Result := IsEncodedLineTermAt(@B[0], Rel, ASize - U + Rel, U, AScan, ATerm, TermLen);
end;

function FileEndsWithLineBreak(const APath: string; ASize: Int64): Boolean;
var
  H: THandle;
  Size, Stamp: Int64;
begin
  Result := False;
  H := OpenShared(APath);
  if H = INVALID_HANDLE_VALUE then Exit;
  try
    HandleStamp(H, Size, Stamp);
    if (ASize >= 0) and (ASize <= Size) then Size := ASize;
    Result := EndsAtBreak(H, Size, EncodedLineScanKindOf(DetectTextFileEncoding(APath)),
      LineTermByteForFile(APath));
  finally
    CloseHandle(H);
  end;
end;

type
  { Registros acrescentados a um indice; voltam atras se a leitura falhar. }
  TIndexTail = class
  private
    FStream: TFileStream;
    FSize: Int64;
    FMem: TMemoryStream;
  public
    constructor Create(AStream: TFileStream);
    destructor Destroy; override;
    procedure Add(const AOfs1: Int64);
    procedure Flush;
    procedure Undo;
  end;

constructor TIndexTail.Create(AStream: TFileStream);
begin
  inherited Create;
  FStream := AStream;
  FSize := AStream.Size;
  FMem := TMemoryStream.Create;
end;

destructor TIndexTail.Destroy;
begin
  FMem.Free;
  FStream.Free;
  inherited;
end;

procedure TIndexTail.Add(const AOfs1: Int64);
var
  Rec: array[0..INDEX_RECORD_SIZE - 1] of AnsiChar;
  I: Integer;
  V: Int64;
begin
  FillChar(Rec, SizeOf(Rec), ' ');
  V := AOfs1;
  I := 17;
  repeat
    Rec[I] := AnsiChar(Ord('0') + V mod 10);
    V := V div 10;
    Dec(I);
  until (V = 0) or (I < 0);
  Rec[18] := #13;
  Rec[19] := #10;
  FMem.WriteBuffer(Rec, SizeOf(Rec));
  if FMem.Position >= 1024 * 1024 then Flush;
end;

procedure TIndexTail.Flush;
begin
  if FMem.Position = 0 then Exit;
  FStream.Seek(Int64(0), soEnd);
  FStream.WriteBuffer(FMem.Memory^, FMem.Position);
  FMem.Position := 0;
end;

procedure TIndexTail.Undo;
begin
  FMem.Position := 0;
  FStream.Size := FSize;
end;

function OpenIndexTail(const AName: string; ARecords: Int64): TIndexTail;
var
  F: TFileStream;
  Path: string;
begin
  Result := nil;
  Path := FastFileExeDirPath(AName);
  if (ARecords < 1) or not FileExists(Path) then Exit;
  F := TFileStream.Create(Path, fmOpenReadWrite or fmShareDenyNone);
  if F.Size = ARecords * INDEX_RECORD_SIZE then
    Result := TIndexTail.Create(F)
  else
    F.Free;
end;

function GrowLineIndex(const APath: string; const AOldSize, AOldLines: Int64;
  out AGrowth: TLineIndexGrowth): Boolean;
var
  H: THandle;
  Size, Stamp, MetaSize, MetaTime, MetaLines, Pos, Line, Next: Int64;
  Term: Byte;
  Scan: TEncodedLineScanKind;
  U, Len, Rel, N, TermLen: Integer;
  Buf: TBytes;
  Dense, Ckpt: TIndexTail;
  MetaPath: string;
  MetaOk, OldBreak: Boolean;
  Ft: TFileTime;
begin
  Result := False;
  FillChar(AGrowth, SizeOf(AGrowth), 0);
  H := OpenShared(APath);
  if H = INVALID_HANDLE_VALUE then Exit;
  Dense := nil;
  Ckpt := nil;
  try
    HandleStamp(H, Size, Stamp);
    Term := LineTermByteForFile(APath);
    Scan := EncodedLineScanKindOf(DetectTextFileEncoding(APath));
    U := EncodedLineUnitBytes(Scan);
    { Um caractere escrito pela metade fica para a proxima vez. }
    Size := Size - Size mod U;
    if Size <= AOldSize then Exit;

    MetaOk := ReadLineIndexMetaRecord(LineIndexCachePath, MetaPath, MetaSize, MetaTime, MetaLines) and
      SameText(MetaPath, ExpandFileName(APath)) and (MetaSize = AOldSize) and (MetaLines = AOldLines);
    { A tela le o indice sem o meta (uma edicao nem sempre o atualiza): os registros sao continuados
      sempre que a quantidade confere, mas o meta so' e' renovado se ja' valia. }
    Dense := OpenIndexTail(TEMPFILE, AOldLines);
    Ckpt := OpenIndexTail(TEMP_CKPT_FILE, 1 + (AOldLines - 1) div CKPT_INTERVAL);
    OldBreak := EndsAtBreak(H, AOldSize, Scan, Term);
    Line := Max(Int64(1), AOldLines);
    AGrowth.FirstNew := Line + Ord(not OldBreak);
    try
      SetLength(Buf, CHUNK_MAX);
      Pos := AOldSize and not Int64(3);
      Rel := Integer(AOldSize - Pos);
      while Pos < Size do
      begin
        Len := HandleReadAt(H, Pos, @Buf[0], Integer(Min(Int64(CHUNK_MAX), Size - Pos)));
        if Len <= Rel then raise EInOutError.Create(SysErrorMessage(ERROR_HANDLE_EOF));
        while Rel < Len do
        begin
          N := FastFindByte(@Buf[Rel], Len - Rel, Term);
          if N < 0 then Break;
          Inc(Rel, N);
          if IsEncodedLineTermAt(@Buf[0], Rel, Pos + Rel, Len, Scan, Term, TermLen) then
          begin
            Next := EncodedNextLineStart1Based(Pos + Rel, TermLen);
            if Assigned(Dense) then Dense.Add(Next);
            if Assigned(Ckpt) and (Line mod CKPT_INTERVAL = 0) then Ckpt.Add(Next);
            Inc(Line);
          end;
          Inc(Rel);
        end;
        Inc(Pos, Len);
        Rel := 0;
      end;
      if Assigned(Dense) then Dense.Flush;
      if Assigned(Ckpt) then Ckpt.Flush;
    except
      if Assigned(Dense) then Dense.Undo;
      if Assigned(Ckpt) then Ckpt.Undo;
      raise;
    end;
    AGrowth.NewSize := Size;
    AGrowth.LineCount := Line;
    AGrowth.LastNew := Line - Ord(EndsAtBreak(H, Size, Scan, Term));
    if MetaOk and (Assigned(Dense) or Assigned(Ckpt)) then
    begin
      FreeAndNil(Dense);
      FreeAndNil(Ckpt);
      Ft.dwLowDateTime := DWORD(Stamp and $FFFFFFFF);
      Ft.dwHighDateTime := DWORD(Stamp shr 32);
      AGrowth.Indexed := SaveWorkingLineIndexMeta(APath, Size, Line, Ft);
    end;
    Result := True;
  finally
    Dense.Free;
    Ckpt.Free;
    CloseHandle(H);
  end;
end;

function ValidLineIndexFor(const APath: string; const AIndexedSize, AFromLine: Int64;
  out AIndexPath: string; out ASparse: Boolean): Boolean;
var
  Loc: TLineLocator;
  Ofs: Int64;
begin
  AIndexPath := '';
  ASparse := False;
  Loc := nil;
  try
    try
      Loc := TLineLocator.Create(APath, AIndexedSize);
      Loc.IndexOnly := True;
      Result := Loc.Locate(AFromLine, Ofs) and Loc.Indexed;
    except
      on EOSError do Result := False;
      on EInOutError do Result := False;
    end;
    if not Result then Exit;
    ASparse := Loc.Kind = likSparse;
    if ASparse then
      AIndexPath := FastFileExeDirPath(TEMP_CKPT_FILE)
    else
      AIndexPath := FastFileExeDirPath(TEMPFILE);
  finally
    Loc.Free;
  end;
end;

function LineIndexPayload(const AIndexPath: string; ASparse: Boolean): string;
begin
  if ASparse then
    Result := 'CKPT=' + AIndexPath + #10 + 'CKPT_INTERVAL=' + IntToStr(CKPT_INTERVAL)
  else
    Result := 'INDEX=' + AIndexPath;
end;

var
  GGrowKnown: Boolean;
  GGrowOk: Boolean;
  GGrowPath: string;
  GGrowIndexed, GGrowSize, GGrowStamp: Int64;

function GrownLineIndexUsable(const APath: string; out AIndexedSize: Int64): Boolean;
var
  MetaPath, Full: string;
  MetaSize, MetaTime, MetaLines, Size, Stamp: Int64;
  Wt: TFileTime;
  Loc: TLineLocator;
begin
  Result := False;
  AIndexedSize := 0;
  Full := ExpandFileName(APath);
  if (Full = '') or not ReadLineIndexMetaRecord(LineIndexCachePath, MetaPath, MetaSize,
     MetaTime, MetaLines) then Exit;
  if not SameText(MetaPath, Full) then Exit;
  UnUtils.GetFileSizeAndWriteTime(Full, Size, Wt);
  Stamp := (Int64(Wt.dwHighDateTime) shl 32) or Int64(Wt.dwLowDateTime);
  if Size <= MetaSize then Exit;
  if GGrowKnown and SameText(GGrowPath, Full) and (GGrowIndexed = MetaSize) and
     (GGrowSize = Size) and (GGrowStamp = Stamp) then
  begin
    Result := GGrowOk;
    if Result then AIndexedSize := MetaSize;
    Exit;
  end;
  Loc := nil;
  try
    try
      Loc := TLineLocator.Create(Full, MetaSize);
      Result := Loc.Indexed and Loc.PrefixMatchesIndex;
    except
      Result := False;
    end;
  finally
    Loc.Free;
  end;
  GGrowKnown := True;
  GGrowOk := Result;
  GGrowPath := Full;
  GGrowIndexed := MetaSize;
  GGrowSize := Size;
  GGrowStamp := Stamp;
  if Result then AIndexedSize := MetaSize;
end;

end.
