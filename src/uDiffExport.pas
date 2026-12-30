unit uDiffExport;

{ Exporta so' as linhas diferentes de uma comparacao (uHugeDiff): de um lado ou dos dois, por tipo.

  A leitura e' sequencial, a partir da posicao de cada bloco: um bloco de varios GB e' copiado em
  pedacos, sem ficar na memoria. Vale o que esta' no disco; decisoes por salvar ficam de fora.
  O destino so' e' trocado no fim: cancelar ou falhar nao deixa arquivo pela metade.

  O tipo e' por linha: num bloco alterado, as linhas sem par contam como so' daquele lado. }

{$POINTERMATH ON}
{$Q-}
{$R-}

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, uHugeDiff;

type
  TDxFormat = (dfPlain, dfMarked, dfCsv);
  TDxSides = set of THdSide;
  TDxCounts = array[THdKind, THdSide] of Int64;

  TDxOptions = record
    Sides: TDxSides;
    { Dois lados: um arquivo para cada. }
    Split: Boolean;
    Kinds: THdKinds;
    Format: TDxFormat;
    { Textos no idioma atual, para dfMarked e dfCsv. }
    KindNames: array[THdKind] of string;
    HeadKind: string;
    HeadLine, HeadText: array[THdSide] of string;
    class function Default: TDxOptions; static;
  end;

{ Linhas de cada tipo e lado. }
function DxCount(D: THugeDiff): TDxCounts;
function DxTotal(const ACounts: TDxCounts; AKinds: THdKinds; ASides: TDxSides): Int64;
{ Nome do arquivo de um lado, quando sao dois: nome_left.txt / nome_right.txt. }
function DxSplitPath(const AOut: string; S: THdSide): string;
{ Devolve as linhas gravadas. }
function DxExport(D: THugeDiff; const AOut: string; const AOpt: TDxOptions; const AStop: THdStop;
  const AProgress: THdProgress): Int64;

implementation

uses
  System.Math, System.StrUtils, uTextEncoding, uFastFilePaths, UnUtils;

const
  cOut = 4 * 1024 * 1024;
  cTick = 4 * 1024 * 1024;
  cPiece = 1024 * 1024;

class function TDxOptions.Default: TDxOptions;
begin
  Result := System.Default(TDxOptions);
  Result.Sides := [hdLeft, hdRight];
  Result.Kinds := [hkChanged, hkOnlyLeft, hkOnlyRight, hkMoved, hkConflict];
  Result.Format := dfMarked;
end;

{ O tipo do bloco como esta' no disco, com ou sem decisao. }
function DiskKind(B: THdBlock): THdKind;
begin
  B.Take := htNone;
  B.Edit[hdLeft] := 0;
  B.Edit[hdRight] := 0;
  Result := B.Kind;
end;

function DxCount(D: THugeDiff): TDxCounts;
var
  I: Integer;
  K: THdKind;
  C, L, R: Int64;
begin
  FillChar(Result, SizeOf(Result), 0);
  D.Lock;
  try
    for I := 0 to D.Count - 1 do
    begin
      K := DiskKind(D.Blocks[I]);
      L := D.Blocks[I].Count[hdLeft];
      R := D.Blocks[I].Count[hdRight];
      if K = hkChanged then
      begin
        C := Min(L, R);
        Inc(Result[hkChanged, hdLeft], C);
        Inc(Result[hkChanged, hdRight], C);
        Inc(Result[hkOnlyLeft, hdLeft], L - C);
        Inc(Result[hkOnlyRight, hdRight], R - C);
      end
      else
      begin
        Inc(Result[K, hdLeft], L);
        Inc(Result[K, hdRight], R);
      end;
    end;
  finally
    D.Unlock;
  end;
end;

function DxTotal(const ACounts: TDxCounts; AKinds: THdKinds; ASides: TDxSides): Int64;
var
  K: THdKind;
  S: THdSide;
begin
  Result := 0;
  for K in AKinds do
    for S in ASides do Inc(Result, ACounts[K, S]);
end;

function DxSplitPath(const AOut: string; S: THdSide): string;
begin
  Result := ChangeFileExt(AOut, '') + IfThen(S = hdLeft, '_left', '_right') + ExtractFileExt(AOut);
end;

type
  TDxCursor = record
    Ofs, Row: Int64;
  end;

  TDxLine = record
    P: PByte;
    N: NativeInt;      { sem a quebra; -1: nao ha' linha }
    Num: Int64;
  end;

  TDxRun = class
  private
    D: THugeDiff;
    O: TDxOptions;
    Stop: THdStop;
    Progress: THdProgress;
    F: array[THdSide] of THdFileInfo;
    R: array[THdSide] of THdReader;
    At: array[THdSide] of TDxCursor;
    Utf8: array[THdSide] of Boolean;
    H: THandle;
    Buf: TBytes;
    Len: NativeInt;
    Done, Total, Told: Int64;
    Lines: Int64;
    KindRaw: array[THdKind] of RawByteString;
    { Lados que vao para o arquivo aberto; os dois tem a mesma codificacao. }
    Now: TDxSides;
    Same: Boolean;
    procedure Tick(const ABytes: Int64);
    procedure Flush;
    procedure Put(P: PByte; N: NativeInt);
    procedure PutS(const S: RawByteString); inline;
    procedure PutText(S: THdSide; const L: TDxLine; AQuote: Boolean);
    function Next(S: THdSide; const B: THdBlock): TDxLine;
    procedure SkipTo(S: THdSide; const B: THdBlock; const ARow: Int64);
    procedure CopyRest(S: THdSide; const B: THdBlock);
    procedure Rows(const B: THdBlock; const AFrom, ATo: Int64; AKind: THdKind);
    procedure Block(const B: THdBlock);
    procedure Head;
    procedure WriteFile(const APath: string);
    procedure Measure(out ALeast: Int64);
  public
    destructor Destroy; override;
  end;

destructor TDxRun.Destroy;
begin
  R[hdLeft].Free;
  R[hdRight].Free;
  inherited;
end;

{ Informa e ve' se cancelaram, a cada poucos MB lidos. }
procedure TDxRun.Tick(const ABytes: Int64);
begin
  Inc(Done, ABytes);
  if Done - Told < cTick then Exit;
  Told := Done;
  if Assigned(Stop) and Stop() then raise EHdCancelled.Create('stopped');
  if Assigned(Progress) then Progress(Min(Done, Total), Total);
end;

procedure TDxRun.Flush;
begin
  if Len > 0 then HdWriteAll(H, @Buf[0], Len);
  Len := 0;
end;

procedure TDxRun.Put(P: PByte; N: NativeInt);
begin
  if N <= 0 then Exit;
  if Len + N > cOut then Flush;
  if N > cOut then
  begin
    HdWriteAll(H, P, N);
    Exit;
  end;
  Move(P^, Buf[Len], N);
  Inc(Len, N);
end;

procedure TDxRun.PutS(const S: RawByteString);
begin
  Put(PByte(PAnsiChar(S)), Length(S));
end;

{ O texto em UTF-8; AQuote: campo de CSV, entre aspas. }
procedure TDxRun.PutText(S: THdSide; const L: TDxLine; AQuote: Boolean);
var
  P: PByte;
  N, I, A: NativeInt;
  Raw: AnsiString;
  U: UTF8String;
begin
  P := L.P;
  N := L.N;
  if (N > 0) and not Utf8[S] and ((F[S].UnitLen > 1) or HdHasHighBytes(P, N)) then
  begin
    SetString(Raw, PAnsiChar(P), N);
    U := UTF8Encode(FileBytesToUnicodeText(Raw, F[S].Enc));
    P := PByte(PAnsiChar(U));
    N := Length(U);
  end;
  if not AQuote then
  begin
    Put(P, N);
    Exit;
  end;
  PutS('"');
  A := 0;
  for I := 0 to N - 1 do
    if P[I] = Ord('"') then
    begin
      Put(P + A, I - A + 1);
      A := I;
    end;
  Put(P + A, N - A);
  PutS('"');
end;

function TDxRun.Next(S: THdSide; const B: THdBlock): TDxLine;
var
  Av, E, Seen: NativeInt;
  Eol: Integer;
begin
  Result.N := -1;
  Result.P := nil;
  Result.Num := 0;
  if (At[S].Row >= B.Count[S]) or (At[S].Ofs >= F[S].Size) then Exit;
  Result.P := R[S].Need(At[S].Ofs, 1, Av);
  E := HdLineEnd(Result.P, Av, F[S]);
  while (E < 0) and (At[S].Ofs + Av < F[S].Size) do
  begin
    Seen := Av;
    Result.P := R[S].Need(At[S].Ofs, Av * 2, Av);
    { So' o que ainda nao foi visto, sem partir uma unidade. }
    Dec(Seen, Seen mod F[S].UnitLen);
    E := HdLineEnd(Result.P + Seen, Av - Seen, F[S]);
    if E >= 0 then Inc(E, Seen);
  end;
  if E < 0 then E := Av;
  Result.N := HdStripEol(Result.P, E, F[S], Eol);
  Result.Num := B.Line[S] + At[S].Row;
  Inc(At[S].Ofs, E);
  Inc(At[S].Row);
  Tick(E);
end;

procedure TDxRun.SkipTo(S: THdSide; const B: THdBlock; const ARow: Int64);
begin
  while (At[S].Row < ARow) and (Next(S, B).N >= 0) do ;
end;

{ Do cursor ao fim do bloco, sem separar as linhas. }
procedure TDxRun.CopyRest(S: THdSide; const B: THdBlock);
var
  P: PByte;
  Av: NativeInt;
  E: Int64;
  Eol: Integer;
begin
  E := B.Ofs[S] + B.Len[S];
  if At[S].Ofs >= E then Exit;
  Inc(Lines, B.Count[S] - At[S].Row);
  while At[S].Ofs < E do
  begin
    P := R[S].Need(At[S].Ofs, 1, Av);
    Av := Min(Min(Int64(Av), E - At[S].Ofs), Int64(cPiece));
    Put(P, Av);
    Inc(At[S].Ofs, Av);
    Tick(Av);
  end;
  At[S].Row := B.Count[S];
  { A ultima linha do arquivo pode nao ter quebra: a proxima nao pode colar nela. }
  if E < F[S].Size then Exit;
  P := R[S].Need(E - F[S].UnitLen, F[S].UnitLen, Av);
  HdStripEol(P, F[S].UnitLen, F[S], Eol);
  if Eol = 0 then PutS(F[S].Eol);
end;

{ Linhas [AFrom, ATo) do bloco, todas de um tipo que interessa. }
procedure TDxRun.Rows(const B: THdBlock; const AFrom, ATo: Int64; AKind: THdKind);
var
  S, Q: THdSide;
  Need: TDxSides;
  L: array[THdSide] of TDxLine;
  Row: Int64;
  Any, Grouped: Boolean;
begin
  if AFrom >= ATo then Exit;
  Any := False;
  for S in Now do Any := Any or (B.Count[S] > AFrom);
  if not Any then Exit;
  Grouped := D.Grouped and (B.Count[hdLeft] > 0) and (B.Count[hdRight] > 0);
  if (O.Format = dfPlain) and not Grouped and ((Now = [hdLeft]) or (Now = [hdRight])) then
  begin
    if hdLeft in Now then S := hdLeft else S := hdRight;
    if ATo >= B.Count[S] then
    begin
      SkipTo(S, B, AFrom);
      CopyRest(S, B);
      Exit;
    end;
  end;
  Need := Now;
  if Grouped then Need := [hdLeft, hdRight];
  for S in Need do SkipTo(S, B, AFrom);
  Row := AFrom;
  while Row < ATo do
  begin
    Any := False;
    for S := hdLeft to hdRight do
    begin
      L[S].N := -1;
      if S in Need then L[S] := Next(S, B);
      Any := Any or (L[S].N >= 0);
    end;
    if not Any then Break;
    Inc(Row);
    { Com diferencas demais, os blocos juntam linhas iguais: essas nao saem. }
    if Grouped and Same and (L[hdLeft].N >= 0) and (L[hdLeft].N = L[hdRight].N) and
       CompareMem(L[hdLeft].P, L[hdRight].P, L[hdLeft].N) then Continue;
    if O.Format = dfCsv then
    begin
      Any := False;
      for S in Now do Any := Any or (L[S].N >= 0);
      if not Any then Continue;
      PutS(KindRaw[AKind]);
      for S in Now do
      begin
        PutS(';');
        if L[S].N >= 0 then PutS(RawByteString(IntToStr(L[S].Num)));
        PutS(';');
        if L[S].N >= 0 then
        begin
          PutText(S, L[S], True);
          Inc(Lines);
        end;
      end;
      PutS(#13#10);
      Continue;
    end;
    for S in Now do
    begin
      if L[S].N < 0 then Continue;
      Inc(Lines);
      if O.Format = dfMarked then
      begin
        PutS(KindRaw[AKind]);
        if S = hdLeft then PutS('- ') else PutS('+ ');
        PutS(RawByteString(IntToStr(L[S].Num)));
        PutS(': ');
        PutText(S, L[S], False);
        PutS(#13#10);
      end
      else if Same or (Now <> [hdLeft, hdRight]) then
      begin
        { Num arquivo so', a quebra e' uma so'. }
        if hdLeft in Now then Q := hdLeft else Q := hdRight;
        Put(L[S].P, L[S].N);
        PutS(F[Q].Eol);
      end
      else
      begin
        PutText(S, L[S], False);
        PutS(#13#10);
      end;
    end;
  end;
end;

procedure TDxRun.Block(const B: THdBlock);
var
  S: THdSide;
  K: THdKind;
  C, M: Int64;
begin
  for S := hdLeft to hdRight do
  begin
    At[S].Ofs := B.Ofs[S];
    At[S].Row := 0;
  end;
  K := DiskKind(B);
  C := Min(B.Count[hdLeft], B.Count[hdRight]);
  M := Max(B.Count[hdLeft], B.Count[hdRight]);
  if K <> hkChanged then
  begin
    if K in O.Kinds then Rows(B, 0, M, K);
    Exit;
  end;
  if B.Count[hdLeft] > C then K := hkOnlyLeft else K := hkOnlyRight;
  { Tudo de um bloco: de uma vez, para copiar sem separar as linhas. }
  if (O.Format = dfPlain) and (hkChanged in O.Kinds) and ((K in O.Kinds) or (C = M)) then
  begin
    Rows(B, 0, M, hkChanged);
    Exit;
  end;
  if hkChanged in O.Kinds then Rows(B, 0, C, hkChanged);
  if K in O.Kinds then Rows(B, C, M, K);
end;

procedure TDxRun.Head;
var
  S: THdSide;
  P: PByte;
  Av: NativeInt;

  function Q(const V: string): RawByteString;
  begin
    Result := UTF8Encode('"' + StringReplace(V, '"', '""', [rfReplaceAll]) + '"');
  end;

begin
  if (O.Format = dfPlain) and (Same or (Now <> [hdLeft, hdRight])) then
  begin
    if hdLeft in Now then S := hdLeft else S := hdRight;
    if F[S].Bom = 0 then Exit;
    P := R[S].Need(0, F[S].Bom, Av);
    Put(P, F[S].Bom);
    Exit;
  end;
  PutS(#$EF#$BB#$BF);
  if O.Format <> dfCsv then Exit;
  PutS(Q(O.HeadKind));
  for S in Now do PutS(';' + Q(O.HeadLine[S]) + ';' + Q(O.HeadText[S]));
  PutS(#13#10);
end;

procedure TDxRun.WriteFile(const APath: string);
var
  I: Integer;
begin
  H := CreateFile(PChar(APath), GENERIC_WRITE, 0, nil, CREATE_ALWAYS,
    FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN, 0);
  if H = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    Len := 0;
    Head;
    for I := 0 to D.Count - 1 do
    begin
      { Milhoes de blocos que nao interessam tambem podem ser cancelados. }
      if (I and $FFFF = 0) and Assigned(Stop) and Stop() then raise EHdCancelled.Create('stopped');
      Block(D.Blocks[I]);
    end;
    Flush;
  finally
    CloseHandle(H);
  end;
end;

{ Bytes a ler e o minimo que o resultado ocupa. }
procedure TDxRun.Measure(out ALeast: Int64);
var
  I: Integer;
  S: THdSide;
  K, X: THdKind;
  Part: Boolean;
begin
  ALeast := 0;
  for I := 0 to D.Count - 1 do
    with D.Blocks[I] do
    begin
      K := DiskKind(D.Blocks[I]);
      Part := False;
      if (K = hkChanged) and (Count[hdLeft] <> Count[hdRight]) then
      begin
        if Count[hdLeft] > Count[hdRight] then X := hkOnlyLeft else X := hkOnlyRight;
        Part := (K in O.Kinds) <> (X in O.Kinds);
        if X in O.Kinds then K := X;
      end;
      if not (K in O.Kinds) then Continue;
      for S in O.Sides do
      begin
        Inc(Total, Len[S]);
        if not Part and ((O.Format = dfPlain) or (F[S].UnitLen = 1)) then Inc(ALeast, Len[S]);
      end;
    end;
  if D.Grouped or not Same then ALeast := 0;
end;

function DxExport(D: THugeDiff; const AOut: string; const AOpt: TDxOptions; const AStop: THdStop;
  const AProgress: THdProgress): Int64;
var
  X: TDxRun;
  S: THdSide;
  K: THdKind;
  Tmp, Dest: array[THdSide] of string;
  Least, FreeB: Int64;
  Sp: EHdNoSpace;

  procedure One(ASides: TDxSides; ATo: THdSide; const APath: string);
  begin
    Dest[ATo] := APath;
    Tmp[ATo] := FastFileScratchTempPathNearFile('dexp' + IntToStr(Ord(ATo)), APath);
    X.Now := ASides;
    X.WriteFile(Tmp[ATo]);
  end;

begin
  if D.State = hsRunning then raise EHdError.Create('compare first');
  X := TDxRun.Create;
  try
    X.D := D;
    X.O := AOpt;
    X.Stop := AStop;
    X.Progress := AProgress;
    SetLength(X.Buf, cOut);
    for S := hdLeft to hdRight do
    begin
      X.F[S] := D.Info(S);
      if not HdSameFile(X.F[S].Path, X.F[S].Id) then raise EHdChanged.Create('file changed');
      X.R[S] := THdReader.Create(X.F[S].Path, X.F[S].Size);
      X.Utf8[S] := IsUtf8Encoding(X.F[S].Enc);
    end;
    X.Same := SameTextEncodingFamily(X.F[hdLeft].Enc, X.F[hdRight].Enc);
    for K := Low(THdKind) to High(THdKind) do
      if AOpt.Format = dfCsv then
        X.KindRaw[K] := UTF8Encode('"' + StringReplace(AOpt.KindNames[K], '"', '""', [rfReplaceAll]) + '"')
      else
        X.KindRaw[K] := UTF8Encode('[' + AOpt.KindNames[K] + '] ');
    X.Measure(Least);
    if VolumeFreeBytes(AOut, FreeB) and (FreeB < Least) then
    begin
      Sp := EHdNoSpace.Create('no space');
      Sp.Needed := Least;
      Sp.FreeBytes := FreeB;
      raise Sp;
    end;
    try
      if AOpt.Split and (AOpt.Sides = [hdLeft, hdRight]) then
        for S := hdLeft to hdRight do One([S], S, DxSplitPath(AOut, S))
      else
        One(AOpt.Sides, hdLeft, AOut);
      for S := hdLeft to hdRight do
        if Tmp[S] <> '' then
        begin
          if not MoveFileEx(PChar(Tmp[S]), PChar(Dest[S]), MOVEFILE_REPLACE_EXISTING) then
            RaiseLastOSError;
          Tmp[S] := '';
        end;
    except
      for S := hdLeft to hdRight do
        if Tmp[S] <> '' then System.SysUtils.DeleteFile(Tmp[S]);
      raise;
    end;
    if Assigned(AProgress) then AProgress(X.Total, X.Total);
    Result := X.Lines;
  finally
    X.Free;
  end;
end;

end.
