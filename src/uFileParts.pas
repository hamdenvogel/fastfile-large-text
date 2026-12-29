unit uFileParts;

{ Motor das abas Partes iguais e Mesclar arquivos: dividir, reunir e mesclar. Sem interface.

  Dividir: PlanParts so' calcula onde cada parte termina; WriteParts copia os trechos em blocos.
  - por linhas: usa o indice de linhas quando ele descreve o arquivo; senao, uma leitura que
    guarda quantas quebras ha' antes de cada bloco de 1 MB;
  - por tamanho: le so' em volta de cada corte, sem contar linhas.
  Uma linha nunca e' cortada, em qualquer codificacao.

  Reunir e mesclar: a linha que perdeu a quebra no fim nao se junta com a seguinte, e o BOM
  so' fica no comeco do resultado. O resultado so' recebe o nome final quando esta' completo. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, uTextEncoding;

type
  TPartRule = (prEqualLines, prEqualSize, prMaxSize, prMaxLines);

  TPartOptions = record
    Rule: TPartRule;
    Parts: Integer;            { prEqualLines, prEqualSize }
    MaxBytes, MaxLines: Int64; { prMaxSize, prMaxLines }
    MaxParts: Integer;         { recusa acima disto }
    OutDir: string;            { vazio: pasta da origem }
    Header, Footer: string;
    RepeatFirstLine: Boolean;  { a primeira linha da origem tambem nas partes 2 em diante }
    Exact: Boolean;            { nenhum byte muda; sem cabecalho, rodape nem BOM extra }
    class function Default(AParts: Integer): TPartOptions; static;
  end;

  TPartProgress = reference to procedure(ACounting: Boolean; const ADone, ATotal: Int64;
    APart: Integer);
  TPartCancel = reference to function: Boolean;

  TPartPlan = record
    Size: Int64;
    Lines: Int64;              { 0: nao foi preciso contar }
    Ends: TArray<Int64>;
    LastLines: TArray<Int64>;  { ultima linha de cada parte; vazio quando Lines = 0 }
    function Count: Integer;
    function PartStart(I: Integer): Int64;
    function PartBytes(I: Integer): Int64;
    function PartLines(I: Integer): Int64;
  end;

  TTextLayout = record
    Path, Enc: string;
    Size: Int64;
    Scan: TEncodedLineScanKind;
    UnitBytes: Integer;
    Term: Byte;
    Bom, Eol: RawByteString;
  end;

  TMergePieceKind = (mpDest, mpSource, mpBytes);
  TMergePiece = record
    Kind: TMergePieceKind;
    Ofs, Len: Int64;
    Bytes: RawByteString;
  end;
  TMergePieces = TArray<TMergePiece>;

  EFilePartsCancelled = class(EAbort);

function TextLayoutOf(const APath: string): TTextLayout;
{ O byte antes de AOfs fecha uma linha (ou AOfs esta' no comeco do texto). }
function BreakBefore(const L: TTextLayout; const AOfs: Int64): Boolean;
{ Inicio da linha seguinte a' que contem AFrom; tamanho do arquivo se nao houver outra. }
function NextLineStart(const L: TTextLayout; const AFrom: Int64): Int64;

{ Inicio da linha (1-based), pelo indice em disco quando ele vale; -1 se ela nao existe. }
function LineStart(const L: TTextLayout; const ALine: Int64;
  const ACancel: TPartCancel = nil): Int64;

function PartFileName(const ASource, AOutDir: string; APart1: Integer): string;
{ .part001, .part002... que ja' existem em sequencia na pasta. }
function ExistingParts(const ASource, AOutDir: string): TArray<string>;

{ nome.partNNN.ext -> nome.ext, na mesma pasta. }
function ParsePartPath(const APath: string; out AWhole: string; out APart1: Integer): Boolean;
{ Onde juntar as partes: nunca por cima do arquivo original, se ele ainda existe. }
function JoinedPath(const AWhole: string): string;

function PlanParts(const ASource: string; const AOpt: TPartOptions;
  const AProgress: TPartProgress = nil; const ACancel: TPartCancel = nil): TPartPlan;
{ Em falha ou cancelamento apaga as partes ja' gravadas. }
procedure WriteParts(const ASource: string; const AOpt: TPartOptions; const APlan: TPartPlan;
  AFiles: TStrings; const AProgress: TPartProgress = nil; const ACancel: TPartCancel = nil);
{ ASkipFirstLine: a primeira linha das partes 2 em diante e' repetida; fica so' a da parte 1. }
procedure JoinParts(AParts: TStrings; const ADest: string; ASkipFirstLine: Boolean;
  const AProgress: TPartProgress = nil; const ACancel: TPartCancel = nil);

{ Mescla: o que gravar, em ordem. AInsertAt: posicao no destino; ASrcFrom/ASrcTo: trecho da
  origem. AFixBreaks: poe a quebra de linha que faltar entre os trechos. }
function PlanMerge(const ADest, ASource: string; AInsertAt, ASrcFrom, ASrcTo: Int64;
  ASkipFirstLine, AFixBreaks: Boolean): TMergePieces;
function PiecesBytes(const APieces: TMergePieces): Int64;
{ Copia os trechos para AOut, na posicao atual. }
procedure WritePieces(const ADest, ASource: string; const APieces: TMergePieces; AOut: TStream;
  const AProgress: TPartProgress = nil; const ACancel: TPartCancel = nil);

implementation

uses
  System.Math, uI18n, uEolPolicy, uFileFormatConvert, uFastLineSearch, uLineLocator,
  uFastFilePaths, UnUtils;

const
  BLOCK = 1024 * 1024;
  COPY_BLOCK = 4 * 1024 * 1024;

type
  TPartReader = class
  private
    FLay: TTextLayout;
    FIn: TFileStream;
    FBuf: TBytes;
    FBufOfs: Int64;
    FBufLen: Integer;
    FCum: TArray<Int64>;     { quebras antes de cada bloco }
    FBreaks: Int64;
    function Load(const AOfs: Int64): Boolean;
    function FindIn(AFrom: Integer): Integer;
    function CountIn: Int64;
  public
    constructor Create(const ALay: TTextLayout);
    destructor Destroy; override;
    function NextBreak(AFrom: Int64; out AAfter: Int64): Boolean;
    { Ultima quebra em (ALow, ATo]; AAfter = posicao logo depois dela. }
    function PrevBreak(const ATo, ALow: Int64; out AAfter: Int64): Boolean;
    procedure CountAll(const AProgress: TPartProgress; const ACancel: TPartCancel);
    { Inicio da linha AK + 1. }
    function AfterBreak(const AK: Int64): Int64;
    function TrimBreak(const AFrom, ATo: Int64): Int64;
    property Breaks: Int64 read FBreaks;
  end;

procedure CheckCancel(const ACancel: TPartCancel);
begin
  if Assigned(ACancel) and ACancel() then
    raise EFilePartsCancelled.Create('');
end;

function OpenRead(const APath: string): TFileStream;
begin
  Result := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
end;

function EncodeText(const S, AEnc: string): RawByteString;
begin
  if (AEnc = '') or IsUtf8Encoding(AEnc) then
    Result := UTF8Encode(S)
  else
    Result := UnicodeTextToFileBytes(S, AEnc);
end;

class function TPartOptions.Default(AParts: Integer): TPartOptions;
begin
  Result := System.Default(TPartOptions);
  Result.Parts := AParts;
  Result.MaxParts := MaxInt;
end;

function TPartPlan.Count: Integer;
begin
  Result := Length(Ends);
end;

function TPartPlan.PartStart(I: Integer): Int64;
begin
  if I = 0 then Result := 0 else Result := Ends[I - 1];
end;

function TPartPlan.PartBytes(I: Integer): Int64;
begin
  Result := Ends[I] - PartStart(I);
end;

function TPartPlan.PartLines(I: Integer): Int64;
begin
  Result := 0;
  if LastLines = nil then Exit;
  Result := LastLines[I];
  if I > 0 then Dec(Result, LastLines[I - 1]);
end;

function TextLayoutOf(const APath: string): TTextLayout;
var
  F: TFileStream;
  B: array[0..3] of Byte;
  N: Integer;
  Kind: TLineEndingKind;

  procedure IfBom(const A: array of Byte);
  begin
    if (Result.Bom = '') and (N >= Length(A)) and CompareMem(@B[0], @A[0], Length(A)) then
      SetString(Result.Bom, PAnsiChar(@A[0]), Length(A));
  end;

begin
  Result := System.Default(TTextLayout);
  Result.Path := APath;
  Result.Enc := DetectTextFileEncoding(APath);
  Result.Scan := EncodedLineScanKindOf(Result.Enc);
  Result.UnitBytes := EncodedLineUnitBytes(Result.Scan);
  Result.Term := LineTermByteForFile(APath);
  Kind := EolKindForFile(APath);
  if Result.Scan = elskByte then
    Result.Eol := OutputEolForFile(APath)
  else
    Result.Eol := EncodedOutputEolBytes(Result.Enc, Kind = lekWindows, Kind = lekMac);
  F := OpenRead(APath);
  try
    Result.Size := F.Size;
    N := F.Read(B[0], 4);
  finally
    F.Free;
  end;
  { UTF-32 LE antes de UTF-16 LE: o comeco e' o mesmo. }
  IfBom([$FF, $FE, 0, 0]);
  IfBom([0, 0, $FE, $FF]);
  IfBom([$EF, $BB, $BF]);
  IfBom([$FF, $FE]);
  IfBom([$FE, $FF]);
end;

function BreakBefore(const L: TTextLayout; const AOfs: Int64): Boolean;
var
  R: TPartReader;
begin
  if AOfs <= Length(L.Bom) then Exit(True);
  R := TPartReader.Create(L);
  try
    Result := R.TrimBreak(0, AOfs) < AOfs;
  finally
    R.Free;
  end;
end;

function NextLineStart(const L: TTextLayout; const AFrom: Int64): Int64;
var
  R: TPartReader;
begin
  R := TPartReader.Create(L);
  try
    if not R.NextBreak(AFrom, Result) then Result := L.Size;
  finally
    R.Free;
  end;
end;

function LineStart(const L: TTextLayout; const ALine: Int64;
  const ACancel: TPartCancel): Int64;
var
  Loc: TLineLocator;
  R: TPartReader;
  Ofs, Left, N: Int64;
begin
  Result := -1;
  if ALine < 1 then Exit;
  if ALine = 1 then Exit(0);
  Loc := TLineLocator.Create(L.Path);
  try
    Loc.IndexOnly := True;
    if Loc.Indexed and (Loc.Locate(ALine, Result) or (ALine > Loc.LineCount)) then Exit;
  finally
    Loc.Free;
  end;
  Result := -1;
  Left := ALine - 1;
  Ofs := 0;
  R := TPartReader.Create(L);
  try
    while R.Load(Ofs) do
    begin
      if Assigned(ACancel) and ACancel() then raise EFilePartsCancelled.Create('');
      N := R.CountIn;
      if N >= Left then
      begin
        while (Left > 0) and R.NextBreak(Ofs, Ofs) do Dec(Left);
        Exit(Ofs);
      end;
      Dec(Left, N);
      Inc(Ofs, BLOCK);
    end;
  finally
    R.Free;
  end;
end;

{ class TPartReader }

constructor TPartReader.Create(const ALay: TTextLayout);
begin
  inherited Create;
  FLay := ALay;
  FIn := OpenRead(ALay.Path);
  SetLength(FBuf, BLOCK);
  FBufOfs := -1;
end;

destructor TPartReader.Destroy;
begin
  FIn.Free;
  inherited;
end;

{ Bloco que contem AOfs. BLOCK e' multiplo de 4: nenhuma unidade larga fica partida. }
function TPartReader.Load(const AOfs: Int64): Boolean;
var
  Base: Int64;
begin
  if (AOfs < 0) or (AOfs >= FLay.Size) then Exit(False);
  Base := AOfs - AOfs mod BLOCK;
  if Base <> FBufOfs then
  begin
    FBufOfs := -1;
    FIn.Position := Base;
    FBufLen := FIn.Read(FBuf[0], BLOCK);
    FBufOfs := Base;
  end;
  Result := AOfs < Base + FBufLen;
end;

{ Primeira quebra do bloco a partir de AFrom: posicao da unidade, ou -1. }
function TPartReader.FindIn(AFrom: Integer): Integer;
var
  U, Rel, TermLen: Integer;
begin
  U := FLay.UnitBytes;
  if U = 1 then
  begin
    Result := FastFindByte(@FBuf[AFrom], FBufLen - AFrom, FLay.Term);
    if Result >= 0 then Inc(Result, AFrom);
    Exit;
  end;
  Rel := 0;
  if FLay.Scan in [elskUtf16BE, elskUtf32BE] then Rel := U - 1;
  Result := AFrom + (U - AFrom mod U) mod U;
  while Result + U <= FBufLen do
  begin
    if (FBuf[Result + Rel] = FLay.Term) and IsEncodedLineTermAt(@FBuf[0], Result + Rel,
      FBufOfs + Result + Rel, FBufLen, FLay.Scan, FLay.Term, TermLen) then Exit;
    Inc(Result, U);
  end;
  Result := -1;
end;

function TPartReader.CountIn: Int64;
var
  P: Integer;
begin
  if FLay.UnitBytes = 1 then
    Exit(FastCountByte(@FBuf[0], FBufLen, FLay.Term));
  Result := 0;
  P := FindIn(0);
  while P >= 0 do
  begin
    Inc(Result);
    Inc(P, FLay.UnitBytes);
    if P >= FBufLen then Break;
    P := FindIn(P);
  end;
end;

function TPartReader.NextBreak(AFrom: Int64; out AAfter: Int64): Boolean;
var
  P: Integer;
begin
  while Load(AFrom) do
  begin
    P := FindIn(Integer(AFrom - FBufOfs));
    if P >= 0 then
    begin
      AAfter := FBufOfs + P + FLay.UnitBytes;
      Exit(True);
    end;
    AFrom := FBufOfs + BLOCK;
  end;
  AAfter := FLay.Size;
  Result := False;
end;

function TPartReader.PrevBreak(const ATo, ALow: Int64; out AAfter: Int64): Boolean;
var
  Top, Base: Int64;
  P, From, Last, Lim: Integer;
begin
  Top := ATo;
  while (Top > ALow) and Load(Top - 1) do
  begin
    Base := FBufOfs;
    From := Integer(Max(ALow - Base, 0));
    Lim := Integer(Top - Base);
    Last := -1;
    if FLay.UnitBytes = 1 then
    begin
      Last := FastFindLastByte(@FBuf[From], Lim - From, FLay.Term);
      if Last >= 0 then Inc(Last, From);
    end
    else
    begin
      P := FindIn(From);
      while (P >= 0) and (P + FLay.UnitBytes <= Lim) do
      begin
        Last := P;
        if P + FLay.UnitBytes >= FBufLen then Break;
        P := FindIn(P + FLay.UnitBytes);
      end;
    end;
    if Last >= 0 then
    begin
      AAfter := Base + Last + FLay.UnitBytes;
      Exit(True);
    end;
    Top := Base;
  end;
  Result := False;
end;

procedure TPartReader.CountAll(const AProgress: TPartProgress; const ACancel: TPartCancel);
var
  I: Integer;
  Ofs: Int64;
begin
  SetLength(FCum, (FLay.Size + BLOCK - 1) div BLOCK);
  FBreaks := 0;
  for I := 0 to High(FCum) do
  begin
    Ofs := Int64(I) * BLOCK;
    FCum[I] := FBreaks;
    if not Load(Ofs) then raise EReadError.Create(SysErrorMessage(ERROR_HANDLE_EOF));
    Inc(FBreaks, CountIn);
    if I and 15 = 0 then
    begin
      CheckCancel(ACancel);
      if Assigned(AProgress) then AProgress(True, Ofs, FLay.Size, 0);
    end;
  end;
end;

function TPartReader.AfterBreak(const AK: Int64): Int64;
var
  Lo, Hi, Mid: Integer;
  N: Int64;
begin
  if AK <= 0 then Exit(0);
  { Ultimo bloco com menos de AK quebras antes dele. }
  Lo := 0;
  Hi := High(FCum);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi + 1) div 2;
    if FCum[Mid] < AK then Lo := Mid else Hi := Mid - 1;
  end;
  Result := Int64(Lo) * BLOCK;
  N := FCum[Lo];
  while N < AK do
  begin
    if not NextBreak(Result, Result) then Exit;
    Inc(N);
  end;
end;

{ Fim do trecho sem a ultima quebra de linha (uma so': linhas em branco sao conteudo). }
function TPartReader.TrimBreak(const AFrom, ATo: Int64): Int64;
var
  U, Rel: Integer;

  function UnitIs(const AAt: Int64; AByte: Byte): Boolean;
  var
    B: array[0..3] of Byte;
    I: Integer;
  begin
    if AAt < AFrom then Exit(False);
    FIn.Position := AAt;
    if FIn.Read(B[0], U) <> U then Exit(False);
    Result := B[Rel] = AByte;
    for I := 0 to U - 1 do
      if (I <> Rel) and (B[I] <> 0) then Exit(False);
  end;

begin
  U := FLay.UnitBytes;
  Rel := 0;
  if FLay.Scan in [elskUtf16BE, elskUtf32BE] then Rel := U - 1;
  Result := ATo;
  if UnitIs(ATo - U, FLay.Term) then
  begin
    Dec(Result, U);
    if (FLay.Term = 10) and UnitIs(Result - U, 13) then Dec(Result, U);
  end;
end;

{ --- dividir ---------------------------------------------------------------- }

function PartFileName(const ASource, AOutDir: string; APart1: Integer): string;
var
  Dir: string;
begin
  Dir := AOutDir;
  if Dir = '' then Dir := ExtractFilePath(ASource);
  if Dir <> '' then Dir := IncludeTrailingPathDelimiter(Dir);
  Result := Dir + ChangeFileExt(ExtractFileName(ASource), '') +
    Format('.part%.3d', [APart1]) + ExtractFileExt(ASource);
end;

function ParsePartPath(const APath: string; out AWhole: string; out APart1: Integer): Boolean;
var
  Name, Ext, Digits: string;
  P, I: Integer;
begin
  Result := False;
  AWhole := '';
  APart1 := 0;
  if Trim(APath) = '' then Exit;
  Ext := ExtractFileExt(APath);
  Name := ChangeFileExt(ExtractFileName(APath), '');
  { Arquivo sem extensao: nome.part001. }
  if (Pos('.part', LowerCase(Name)) = 0) and (Pos('.part', LowerCase(Ext)) = 1) then
  begin
    Name := Name + Ext;
    Ext := '';
  end;
  P := Pos('.part', LowerCase(Name));
  Digits := Copy(Name, P + 5, MaxInt);
  if (P < 2) or (Digits = '') or (Length(Digits) > 9) then Exit;
  for I := 1 to Length(Digits) do
    if not CharInSet(Digits[I], ['0'..'9']) then Exit;
  APart1 := StrToInt(Digits);
  if APart1 < 1 then Exit;
  AWhole := ExtractFilePath(ExpandFileName(APath)) + Copy(Name, 1, P - 1) + Ext;
  Result := True;
end;

function JoinedPath(const AWhole: string): string;
begin
  Result := AWhole;
  if FileExists(Result) then
    Result := ChangeFileExt(AWhole, '') + '_merged' + ExtractFileExt(AWhole);
end;

function ExistingParts(const ASource, AOutDir: string): TArray<string>;
var
  N: Integer;
  S: string;
begin
  Result := nil;
  N := 1;
  S := PartFileName(ASource, AOutDir, N);
  while FileExists(S) do
  begin
    Result := Result + [S];
    Inc(N);
    S := PartFileName(ASource, AOutDir, N);
  end;
end;

{ Cabecalho/rodape com as quebras de linha e a codificacao da origem. }
function BlockText(const S: string; const L: TTextLayout; AEndBreak: Boolean): RawByteString;
var
  T: string;
  Lines: TArray<string>;
  I: Integer;
begin
  Result := '';
  if S = '' then Exit;
  T := StringReplace(StringReplace(S, #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]);
  if T[Length(T)] = #10 then SetLength(T, Length(T) - 1);
  Lines := T.Split([#10]);
  for I := 0 to High(Lines) do
  begin
    if I > 0 then Result := Result + L.Eol;
    Result := Result + EncodeText(Lines[I], L.Enc);
  end;
  if Lines = nil then Result := L.Eol
  else if AEndBreak then Result := Result + L.Eol;
end;

function FirstLineBytes(R: TPartReader): RawByteString;
var
  E: Int64;
  Bom: Integer;
begin
  Bom := Length(R.FLay.Bom);
  R.NextBreak(Bom, E);
  if E - Bom > 16 * BLOCK then Exit('');
  SetLength(Result, E - Bom);
  if Result = '' then Exit;
  R.FIn.Position := Bom;
  R.FIn.ReadBuffer(Result[1], Length(Result));
end;

function PlanParts(const ASource: string; const AOpt: TPartOptions;
  const AProgress: TPartProgress; const ACancel: TPartCancel): TPartPlan;
var
  L: TTextLayout;
  R: TPartReader;
  Loc: TLineLocator;
  N, I, Extra: Integer;
  Total, Limit, At, E, Cum: Int64;
  Plan: TPartPlan;

  procedure CheckCount(const ACount: Int64);
  begin
    if ACount > AOpt.MaxParts then
      raise Exception.Create(Format(TrText('Split.TooManyParts'), [ACount, AOpt.MaxParts]));
  end;

  procedure TooSmall;
  begin
    raise Exception.Create(TrText('Could not compute split boundaries: file too small for the requested number of parts.'));
  end;

  { Pelo indice em disco: nenhuma leitura do arquivo inteiro. }
  function TryIndex: Boolean;
  var
    K: Integer;
  begin
    Result := False;
    Loc := TLineLocator.Create(ASource);
    try
      Loc.IndexOnly := True;
      if not Loc.Indexed then Exit;
      Total := Loc.LineCount;
      if R.TrimBreak(0, L.Size) < L.Size then Dec(Total);
      if Total < 1 then Exit;
      N := AOpt.Parts;
      if AOpt.Rule = prMaxLines then N := Integer(Min((Total + AOpt.MaxLines - 1) div AOpt.MaxLines, MaxInt));
      CheckCount(N);
      if N > Total then Exit(True);
      SetLength(Plan.Ends, N);
      SetLength(Plan.LastLines, N);
      Cum := 0;
      for K := 0 to N - 1 do
      begin
        CheckCancel(ACancel);
        if AOpt.Rule = prMaxLines then
          Cum := Min(Total, Cum + AOpt.MaxLines)
        else
          Inc(Cum, Total div N + Ord(K < Total mod N));
        Plan.LastLines[K] := Cum;
        if K = N - 1 then
          Plan.Ends[K] := L.Size
        else if not Loc.Locate(Cum + 1, Plan.Ends[K]) then
        begin
          Plan.Ends := nil;
          Plan.LastLines := nil;
          Exit;
        end;
      end;
      Result := True;
    finally
      Loc.Free;
    end;
  end;

begin
  Plan := System.Default(TPartPlan);
  L := TextLayoutOf(ASource);
  if L.Size <= Length(L.Bom) then
    raise Exception.Create(TrText('Source file is empty.'));
  Plan.Size := L.Size;
  if (AOpt.Rule in [prEqualLines, prEqualSize]) and (AOpt.Parts < 2) then TooSmall;
  if (AOpt.Rule = prMaxLines) and (AOpt.MaxLines < 1) then TooSmall;
  if (AOpt.Rule = prMaxSize) and (AOpt.MaxBytes < 1) then TooSmall;
  R := TPartReader.Create(L);
  try
    case AOpt.Rule of
      prEqualSize:
        begin
          CheckCount(AOpt.Parts);
          SetLength(Plan.Ends, AOpt.Parts);
          At := 0;
          for I := 1 to AOpt.Parts - 1 do
          begin
            CheckCancel(ACancel);
            E := L.Size div AOpt.Parts * I + L.Size mod AOpt.Parts * I div AOpt.Parts;
            { O corte ideal ja' pode estar logo depois de uma quebra. }
            R.NextBreak(Max(At, E - L.UnitBytes), E);
            if (E <= At) or (E >= L.Size) then TooSmall;
            Plan.Ends[I - 1] := E;
            At := E;
          end;
          Plan.Ends[AOpt.Parts - 1] := L.Size;
        end;
      prMaxSize:
        begin
          Limit := AOpt.MaxBytes;
          if not AOpt.Exact then
          begin
            Extra := Length(L.Bom) + Length(BlockText(AOpt.Header, L, True)) +
              Length(BlockText(AOpt.Footer, L, True));
            if AOpt.RepeatFirstLine then Inc(Extra, Length(FirstLineBytes(R)));
            if Extra > 0 then Limit := Max(Limit - Extra, 1);
          end;
          CheckCount((L.Size + Limit - 1) div Limit);
          At := 0;
          while At < L.Size do
          begin
            CheckCancel(ACancel);
            E := At + Limit;
            if E >= L.Size then
              E := L.Size
            else if not R.PrevBreak(E, At, E) then
              { Uma linha maior que o limite fica inteira. }
              R.NextBreak(Max(At, At + Limit - L.UnitBytes), E);
            Plan.Ends := Plan.Ends + [E];
            CheckCount(Length(Plan.Ends));
            At := E;
          end;
        end;
    else
      if not TryIndex then
      begin
        R.CountAll(AProgress, ACancel);
        Total := R.Breaks;
        if R.TrimBreak(0, L.Size) = L.Size then Inc(Total);
        N := AOpt.Parts;
        if AOpt.Rule = prMaxLines then
        begin
          CheckCount((Total + AOpt.MaxLines - 1) div AOpt.MaxLines);
          N := (Total + AOpt.MaxLines - 1) div AOpt.MaxLines;
        end
        else
          CheckCount(N);
        if N <= Total then
        begin
          SetLength(Plan.Ends, N);
          SetLength(Plan.LastLines, N);
          Cum := 0;
          for I := 0 to N - 1 do
          begin
            CheckCancel(ACancel);
            if AOpt.Rule = prMaxLines then
              Cum := Min(Total, Cum + AOpt.MaxLines)
            else
              Inc(Cum, Total div N + Ord(I < Total mod N));
            Plan.LastLines[I] := Cum;
            if I = N - 1 then Plan.Ends[I] := L.Size else Plan.Ends[I] := R.AfterBreak(Cum);
          end;
        end;
      end;
      if Plan.Ends = nil then
        raise Exception.Create(Format(
          TrText('Not enough lines in the file for this many parts (lines: %d, parts: %d).'),
          [Total, N]));
      Plan.Lines := Total;
    end;
  finally
    R.Free;
  end;
  Result := Plan;
end;

procedure CopyBytes(AIn: TFileStream; AOut: TStream; const AFrom, ALen: Int64;
  var ABuf: TBytes; var ADone: Int64; const ATotal: Int64; APart: Integer;
  const AProgress: TPartProgress; const ACancel: TPartCancel);
var
  Left: Int64;
  N: Integer;
begin
  if ALen <= 0 then Exit;
  if ABuf = nil then SetLength(ABuf, COPY_BLOCK);
  AIn.Position := AFrom;
  Left := ALen;
  while Left > 0 do
  begin
    CheckCancel(ACancel);
    N := AIn.Read(ABuf[0], Integer(Min(Left, COPY_BLOCK)));
    { Trecho que sumiu (arquivo encolheu): nunca entregar resultado pela metade. }
    if N <= 0 then raise EReadError.Create(SysErrorMessage(ERROR_HANDLE_EOF));
    AOut.WriteBuffer(ABuf[0], N);
    Dec(Left, N);
    Inc(ADone, N);
    if Assigned(AProgress) then AProgress(False, ADone, ATotal, APart);
  end;
end;

procedure PutRaw(AOut: TStream; const S: RawByteString);
begin
  if S <> '' then AOut.WriteBuffer(S[1], Length(S));
end;

procedure WriteParts(const ASource: string; const AOpt: TPartOptions; const APlan: TPartPlan;
  AFiles: TStrings; const AProgress: TPartProgress; const ACancel: TPartCancel);
var
  L: TTextLayout;
  R: TPartReader;
  O: TFileStream;
  Buf: TBytes;
  Head, Foot, First: RawByteString;
  I: Integer;
  From, Till, Done, E: Int64;
  Name: string;
begin
  L := TextLayoutOf(ASource);
  if L.Size <> APlan.Size then
    raise EReadError.Create(SysErrorMessage(ERROR_FILE_INVALID));
  Done := 0;
  R := TPartReader.Create(L);
  try
    if not AOpt.Exact then
    begin
      Head := BlockText(AOpt.Header, L, True);
      Foot := BlockText(AOpt.Footer, L, True);
      if AOpt.RepeatFirstLine then First := FirstLineBytes(R);
    end;
    if AOpt.OutDir <> '' then ForceDirectories(AOpt.OutDir);
    try
      for I := 0 to APlan.Count - 1 do
      begin
        CheckCancel(ACancel);
        Name := PartFileName(ASource, AOpt.OutDir, I + 1);
        O := TFileStream.Create(Name, fmCreate);
        try
          AFiles.Add(Name);
          From := APlan.PartStart(I);
          Till := APlan.Ends[I];
          if not AOpt.Exact then
          begin
            PutRaw(O, L.Bom);
            PutRaw(O, Head);
            if I = 0 then From := Length(L.Bom) else PutRaw(O, First);
            { Se ainda sobra uma quebra, a ultima linha e' em branco: tirar a dela faria a
              linha sumir ao reunir. }
            E := R.TrimBreak(From, Till);
            if (E > From) and (R.TrimBreak(From, E) = E) then Till := E;
          end;
          CopyBytes(R.FIn, O, From, Till - From, Buf, Done, L.Size, I + 1, AProgress, ACancel);
          if Foot <> '' then
          begin
            { O rodape comeca em linha propria. }
            if Till > From then PutRaw(O, L.Eol);
            PutRaw(O, Foot);
          end;
        finally
          O.Free;
        end;
      end;
    except
      for I := 0 to AFiles.Count - 1 do
        System.SysUtils.DeleteFile(AFiles[I]);
      AFiles.Clear;
      raise;
    end;
  finally
    R.Free;
  end;
end;

{ --- resultado em arquivo temporario ----------------------------------------- }

procedure ReplaceWith(const ATemp, ATarget: string);
var
  Err: string;
begin
  if not TryRenameTempOverTarget(ATemp, ATarget, Err) then
    raise Exception.Create(Err);
end;

procedure JoinParts(AParts: TStrings; const ADest: string; ASkipFirstLine: Boolean;
  const AProgress: TPartProgress; const ACancel: TPartCancel);
var
  Lay: TArray<TTextLayout>;
  Temp: string;
  O, F: TFileStream;
  Buf: TBytes;
  I: Integer;
  Total, Done, From: Int64;
  NeedBreak: Boolean;
begin
  if AParts.Count = 0 then
    raise Exception.Create(TrText('MergeFiles.Join.NoPartsFound'));
  Total := 0;
  Done := 0;
  SetLength(Lay, AParts.Count);
  for I := 0 to AParts.Count - 1 do
  begin
    if not FileExists(AParts[I]) then
      raise Exception.Create(TrText('Source file not found.') + ' (' + AParts[I] + ')');
    if SameFileName(ExpandFileName(AParts[I]), ExpandFileName(ADest)) then
      raise Exception.Create(TrText('Source and destination files must be different.'));
    Lay[I] := TextLayoutOf(AParts[I]);
    if I > 0 then
    begin
      { Uma parte sem BOM pode ser lida com outra codificacao: vale a da primeira. }
      Lay[I].Enc := Lay[0].Enc;
      Lay[I].Scan := Lay[0].Scan;
      Lay[I].UnitBytes := Lay[0].UnitBytes;
      Lay[I].Term := Lay[0].Term;
      if Lay[I].Bom <> Lay[0].Bom then Lay[I].Bom := '';
    end;
    Inc(Total, Lay[I].Size);
  end;
  Temp := FastFileScratchTempPathNearFile('join', ADest);
  try
    O := TFileStream.Create(Temp, fmCreate);
    try
      NeedBreak := False;
      for I := 0 to High(Lay) do
      begin
        CheckCancel(ACancel);
        From := 0;
        if I > 0 then
        begin
          From := Length(Lay[I].Bom);
          if ASkipFirstLine then From := NextLineStart(Lay[I], From);
        end;
        if From >= Lay[I].Size then Continue;
        if NeedBreak then PutRaw(O, Lay[0].Eol);
        F := OpenRead(AParts[I]);
        try
          CopyBytes(F, O, From, Lay[I].Size - From, Buf, Done, Total, I + 1, AProgress, ACancel);
        finally
          F.Free;
        end;
        NeedBreak := not BreakBefore(Lay[I], Lay[I].Size);
      end;
    finally
      O.Free;
    end;
    ReplaceWith(Temp, ADest);
  except
    System.SysUtils.DeleteFile(Temp);
    raise;
  end;
end;

{ --- mesclar ------------------------------------------------------------------ }

function PlanMerge(const ADest, ASource: string; AInsertAt, ASrcFrom, ASrcTo: Int64;
  ASkipFirstLine, AFixBreaks: Boolean): TMergePieces;
var
  D, S: TTextLayout;

  procedure Add(AKind: TMergePieceKind; const AFrom, ATo: Int64; const ABytes: RawByteString = '');
  var
    P: TMergePiece;
  begin
    P.Kind := AKind;
    P.Ofs := AFrom;
    P.Len := ATo - AFrom;
    P.Bytes := ABytes;
    if AKind = mpBytes then P.Len := Length(ABytes);
    if P.Len > 0 then Result := Result + [P];
  end;

begin
  Result := nil;
  D := TextLayoutOf(ADest);
  S := TextLayoutOf(ASource);
  AInsertAt := EnsureRange(AInsertAt, 0, D.Size);
  ASrcTo := EnsureRange(ASrcTo, 0, S.Size);
  ASrcFrom := EnsureRange(ASrcFrom, 0, ASrcTo);
  if D.Size > 0 then
  begin
    { O BOM do destino continua no comeco, e o da origem nao entra no meio. }
    AInsertAt := Max(AInsertAt, Length(D.Bom));
    ASrcFrom := Min(Max(ASrcFrom, Length(S.Bom)), ASrcTo);
  end;
  if ASkipFirstLine and (ASrcFrom <= Length(S.Bom)) then
    ASrcFrom := Min(NextLineStart(S, Length(S.Bom)), ASrcTo);
  Add(mpDest, 0, AInsertAt);
  if ASrcTo > ASrcFrom then
  begin
    if AFixBreaks and not BreakBefore(D, AInsertAt) then Add(mpBytes, 0, 0, D.Eol);
    Add(mpSource, ASrcFrom, ASrcTo);
    if AFixBreaks and (AInsertAt < D.Size) and not BreakBefore(S, ASrcTo) then
      Add(mpBytes, 0, 0, D.Eol);
  end;
  Add(mpDest, AInsertAt, D.Size);
end;

function PiecesBytes(const APieces: TMergePieces): Int64;
var
  P: TMergePiece;
begin
  Result := 0;
  for P in APieces do Inc(Result, P.Len);
end;

procedure WritePieces(const ADest, ASource: string; const APieces: TMergePieces; AOut: TStream;
  const AProgress: TPartProgress; const ACancel: TPartCancel);
var
  D, S: TFileStream;
  P: TMergePiece;
  Buf: TBytes;
  Done, Total: Int64;
begin
  Done := 0;
  Total := PiecesBytes(APieces);
  S := nil;
  D := OpenRead(ADest);
  try
    S := OpenRead(ASource);
    for P in APieces do
      case P.Kind of
        mpDest: CopyBytes(D, AOut, P.Ofs, P.Len, Buf, Done, Total, 0, AProgress, ACancel);
        mpSource: CopyBytes(S, AOut, P.Ofs, P.Len, Buf, Done, Total, 0, AProgress, ACancel);
      else
        PutRaw(AOut, P.Bytes);
        Inc(Done, P.Len);
      end;
  finally
    S.Free;
    D.Free;
  end;
end;

end.
