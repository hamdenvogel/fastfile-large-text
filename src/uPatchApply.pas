unit uPatchApply;

{ Aplica um patch unificado (.patch/.diff) em um arquivo de qualquer tamanho e grava o resultado
  em outro. O original so' e' lido. O arquivo passa uma vez, do comeco ao fim: na memoria fica um
  trecho do patch por vez.

  Cada trecho e' conferido com o arquivo. Se as linhas mudaram de lugar, procura por perto. Se um
  trecho nao confere, nada e' gravado. O fim de linha das linhas novas e' o do arquivo. }

{$POINTERMATH ON}
{$Q-}
{$R-}

interface

uses
  System.SysUtils, uHugeDiff;

type
  { O trecho AHunk (a partir de 1) nao confere; ALine: linha do arquivo onde deveria estar. }
  EPatchMismatch = class(Exception)
  public
    Hunk: Integer;
    Line: Int64;
  end;
  { Nao e' um patch unificado, ou nao tem nada para este arquivo. }
  EPatchFormat = class(Exception);

  TPatchResult = record
    Hunks: Integer;
    Added, Removed: Int64;
    { Trechos achados fora da linha indicada. }
    Moved: Integer;
  end;

function ApplyPatchFile(const AFile, APatch, AOut: string; const AStop: THdStop;
  const AProgress: THdProgress): TPatchResult;

implementation

uses
  Winapi.Windows, System.Classes, System.Math, uTextEncoding, uFastFilePaths, UnUtils;

const
  cNear = 5000;
  cMaxHunk = 512 * 1024 * 1024;
  cMargin = Int64(64) * 1024 * 1024;

type
  THunkLine = record
    Kind: AnsiChar;            { ' ', '-', '+' }
    Text: RawByteString;       { sem a quebra, na codificacao do arquivo }
    NoEol: Boolean;
  end;

  THunk = record
    Start, OldCount, NewCount: Int64;
    L: TArray<THunkLine>;
    N: Integer;
  end;

  { Le' o patch linha a linha. }
  TPatchReader = class
  private
    FR: THdReader;
    FInfo: THdFileInfo;
    FOfs: Int64;
    FBack: Boolean;
    FLine: RawByteString;
    FUtf8: Boolean;
    FEnc: string;
  public
    constructor Create(const APatch: string; const AInfo: THdFileInfo; const AEnc: string);
    destructor Destroy; override;
    function Next(out S: RawByteString): Boolean;
    procedure Back;
    function Target(const S: RawByteString): RawByteString;
  end;

constructor TPatchReader.Create(const APatch: string; const AInfo: THdFileInfo; const AEnc: string);
begin
  inherited Create;
  FInfo := AInfo;
  FOfs := AInfo.Bom;
  FEnc := AEnc;
  FUtf8 := Pos('UTF-8', UpperCase(AInfo.Enc)) = 1;
  FR := THdReader.Create(APatch, AInfo.Size);
end;

destructor TPatchReader.Destroy;
begin
  FR.Free;
  inherited;
end;

function TPatchReader.Next(out S: RawByteString): Boolean;
var
  P: PByte;
  Av, E: NativeInt;
  Eol: Integer;
begin
  if FBack then
  begin
    FBack := False;
    S := FLine;
    Exit(True);
  end;
  S := '';
  if FOfs >= FInfo.Size then Exit(False);
  P := FR.Need(FOfs, 1, Av);
  E := HdLineEnd(P, Av, FInfo);
  while (E < 0) and (FOfs + Av < FInfo.Size) do
  begin
    if Av >= cMaxHunk then raise EHdLineTooLong.Create('line too long');
    P := FR.Need(FOfs, Av * 2, Av);
    E := HdLineEnd(P, Av, FInfo);
  end;
  if E < 0 then E := Av;
  Inc(FOfs, E);
  E := HdStripEol(P, E, FInfo, Eol);
  SetString(S, PAnsiChar(P), E);
  FLine := S;
  Result := True;
end;

procedure TPatchReader.Back;
begin
  FBack := True;
end;

{ Patch em UTF-8 (o que o FastMerge exporta) para arquivo em outra codificacao. }
function TPatchReader.Target(const S: RawByteString): RawByteString;
begin
  if not HdHasHighBytes(PByte(PAnsiChar(S)), Length(S)) and (Pos('UTF-16', FEnc) = 0) and
     (Pos('UTF-32', FEnc) = 0) then Exit(S);
  if SameTextEncodingFamily(FInfo.Enc, FEnc) then Exit(S);
  Result := RawByteString(UnicodeTextToFileBytes(FileBytesToUnicodeText(AnsiString(S), FInfo.Enc), FEnc));
end;

{ '@@ -12,5 +12,7 @@' }
function ParseHead(const S: RawByteString; out H: THunk): Boolean;
var
  P: Integer;

  function Num(out V: Int64): Boolean;
  begin
    V := 0;
    Result := (P <= Length(S)) and (S[P] in ['0'..'9']);
    while (P <= Length(S)) and (S[P] in ['0'..'9']) do
    begin
      V := V * 10 + Ord(S[P]) - 48;
      Inc(P);
    end;
  end;

  function Pair(ASign: AnsiChar; out A, B: Int64): Boolean;
  begin
    while (P <= Length(S)) and (S[P] = ' ') do Inc(P);
    Result := (P <= Length(S)) and (S[P] = ASign);
    if not Result then Exit;
    Inc(P);
    Result := Num(A);
    B := 1;
    if Result and (P <= Length(S)) and (S[P] = ',') then
    begin
      Inc(P);
      Result := Num(B);
    end;
  end;

var
  Dummy: Int64;
begin
  H := Default(THunk);
  Result := Copy(S, 1, 3) = '@@ ';
  if not Result then Exit;
  P := 4;
  Result := Pair('-', H.Start, H.OldCount) and Pair('+', Dummy, H.NewCount);
end;

{ Nome de '--- a/pasta/arq.txt<tab>data', sem pasta. }
function PatchName(const S: RawByteString): string;
var
  T: string;
  P: Integer;
begin
  T := UTF8ToString(Copy(S, 5, MaxInt));
  P := Pos(#9, T);
  if P > 0 then T := Copy(T, 1, P - 1);
  Result := ExtractFileName(StringReplace(Trim(T), '/', '\', [rfReplaceAll]));
end;

function ApplyPatchFile(const AFile, APatch, AOut: string; const AStop: THdStop;
  const AProgress: THdProgress): TPatchResult;
var
  Pr: THugeDiff;
  F: THdFileInfo;
  Src: THdReader;
  Pt: TPatchReader;
  Fh: THandle;
  Tmp: string;
  H: THunk;
  S, Old: RawByteString;
  Ofs, Line, Shift, FreeB, Copied: Int64;
  Buf: TBytes;
  Used: NativeInt;
  Files, Mine: Integer;
  InMine, Bare: Boolean;
  Space: EHdNoSpace;

  procedure CheckUser;
  begin
    if Assigned(AStop) and AStop() then raise EHdCancelled.Create('stopped');
  end;

  procedure Flush;
  begin
    if Used > 0 then HdWriteAll(Fh, @Buf[0], Used);
    Used := 0;
  end;

  procedure Put(P: PByte; N: NativeInt);
  begin
    if N <= 0 then Exit;
    if Used + N > Length(Buf) then Flush;
    if N > Length(Buf) then
      HdWriteAll(Fh, P, N)
    else
    begin
      Move(P^, Buf[Used], N);
      Inc(Used, N);
    end;
  end;

  { Linha do arquivo em AOfs. False: acabou. }
  function LineAt(const AOfs: Int64; out P: PByte; out AFull, AText: NativeInt): Boolean;
  var
    Av: NativeInt;
    Eol: Integer;
  begin
    Result := AOfs < F.Size;
    if not Result then Exit;
    P := Src.Need(AOfs, 1, Av);
    AFull := HdLineEnd(P, Av, F);
    while (AFull < 0) and (AOfs + Av < F.Size) do
    begin
      if Av >= cMaxHunk then raise EHdLineTooLong.Create('line too long');
      P := Src.Need(AOfs, Av * 2, Av);
      AFull := HdLineEnd(P, Av, F);
    end;
    if AFull < 0 then AFull := Av;
    AText := HdStripEol(P, AFull, F, Eol);
  end;

  { Copia linhas intactas ate' a linha ATo (exclusive). }
  procedure CopyTo(const ATo: Int64);
  const
    cWhole = 256 * 1024;
    cFew = 1000;       { menos linhas que isto: contar o pedaco nao compensa }
  var
    P: PByte;
    N, T: NativeInt;
    Terms: Int64;
    Whole: Boolean;

    procedure Tell;
    begin
      if Ofs - Copied <= 16 * 1024 * 1024 then Exit;
      Copied := Ofs;
      CheckUser;
      if Assigned(AProgress) then AProgress(Ofs, F.Size);
    end;

  begin
    Whole := True;
    while Line < ATo do
    begin
      { Pedacos inteiros vao direto do leitor para o arquivo; so' o fim e' linha a linha. }
      while Whole and (ATo - Line > cFew) and (F.Size - Ofs >= cWhole) do
      begin
        P := Src.Need(Ofs, cWhole, N);
        Terms := HdCountTerms(P, cWhole, F, T);
        { Zero: uma linha maior que o pedaco. Passa por ela e volta a tentar. }
        if Terms = 0 then Break;
        Whole := Terms <= ATo - Line;
        if not Whole then Break;
        Put(P, T);
        Bare := False;
        Inc(Ofs, T);
        Inc(Line, Terms);
        Tell;
      end;
      if (Line >= ATo) or not LineAt(Ofs, P, N, T) then Break;
      Put(P, N);
      Bare := N = T;
      Inc(Ofs, N);
      Inc(Line);
      Tell;
    end;
  end;

  { As linhas antigas do trecho estao em AOfs? }
  function Fits(AOfs: Int64): Boolean;
  var
    I: Integer;
    P: PByte;
    N, T: NativeInt;
  begin
    for I := 0 to H.N - 1 do
    begin
      if H.L[I].Kind = '+' then Continue;
      if not LineAt(AOfs, P, N, T) or (T <> Length(H.L[I].Text)) or
         ((T > 0) and not CompareMem(P, PAnsiChar(H.L[I].Text), T)) then Exit(False);
      Inc(AOfs, N);
    end;
    Result := True;
  end;

  { Onde comeca a linha ALine, a partir da atual, sem copiar nada. }
  function PlaceOf(const ALine: Int64; out AOfs: Int64): Boolean;
  const
    cStep = 64 * 1024;
  var
    P: PByte;
    Av, At, N, T: NativeInt;
    L, C: Int64;
  begin
    Result := False;
    { Tudo a partir de Ofs: o leitor nao precisa voltar depois. }
    P := Src.Need(Ofs, 1, Av);
    At := 0;
    L := Line;
    while L < ALine do
    begin
      if At + cStep > Av then
      begin
        if At > cMaxHunk then Exit;
        P := Src.Need(Ofs, At + cStep, Av);
      end;
      N := Min(Av - At, NativeInt(cStep));
      if N <= 0 then Exit;
      C := HdCountTerms(P + At, N, F, T);
      if C = 0 then Exit;
      if C <= ALine - L then
      begin
        Inc(L, C);
        Inc(At, T);
        Continue;
      end;
      while L < ALine do
      begin
        Inc(At, HdLineEnd(P + At, Av - At, F));
        Inc(L);
      end;
    end;
    AOfs := Ofs + At;
    Result := True;
  end;

  { Linha onde o trecho cabe, a mais proxima da esperada, sem voltar atras do que ja' foi copiado. }
  function Locate(const AWant: Int64; out AFound: Int64): Boolean;
  var
    From, L, O: Int64;
    P: PByte;
    N, T: NativeInt;
  begin
    Result := False;
    AFound := -1;
    From := Max(Line, AWant - cNear);
    { Ate' a janela so' da' para avancar: o que fica para tras ja' esta' decidido. }
    CopyTo(From);
    { Quase sempre o trecho esta' na linha indicada: nada pode ser mais proximo que ela. }
    if (Line < AWant) and PlaceOf(AWant, O) and Fits(O) then
    begin
      AFound := AWant;
      Exit(True);
    end;
    L := Line;
    O := Ofs;
    while L <= AWant + cNear do
    begin
      if (Abs(L - AWant) < Abs(AFound - AWant)) or (AFound < 0) then
        if Fits(O) then AFound := L;
      if (AFound >= 0) and (L - AWant >= Abs(AFound - AWant)) then Break;
      if not LineAt(O, P, N, T) then Break;
      Inc(O, N);
      Inc(L);
    end;
    Result := AFound >= 0;
  end;

  procedure ReadHunk;
  var
    A, B: Int64;
    K: THunkLine;
    Size: Int64;
  begin
    A := H.OldCount;
    B := H.NewCount;
    Size := 0;
    H.N := 0;
    while (A > 0) or (B > 0) do
    begin
      if not Pt.Next(S) then raise EPatchFormat.Create('truncated');
      if (S <> '') and (S[1] = '\') then
      begin
        if H.N > 0 then H.L[H.N - 1].NoEol := True;
        Continue;
      end;
      { Alguns programas tiram o espaco de uma linha de contexto vazia. }
      if S = '' then K.Kind := ' ' else K.Kind := S[1];
      if not (K.Kind in [' ', '-', '+']) then raise EPatchFormat.Create('bad line');
      K.Text := Pt.Target(Copy(S, 2, MaxInt));
      K.NoEol := False;
      if K.Kind <> '+' then Dec(A);
      if K.Kind <> '-' then Dec(B);
      Inc(Size, Length(S) + SizeOf(K));
      if Size > cMaxHunk then raise EHdLineTooLong.Create('hunk too long');
      if H.N >= Length(H.L) then SetLength(H.L, Max(64, H.N * 2));
      H.L[H.N] := K;
      Inc(H.N);
      if H.N and 4095 = 0 then CheckUser;
    end;
    if (A < 0) or (B < 0) then raise EPatchFormat.Create('bad count');
    if Pt.Next(S) then
      if (S <> '') and (S[1] = '\') then H.L[H.N - 1].NoEol := True
      else Pt.Back;
  end;

  procedure ApplyHunk;
  var
    Want, At: Int64;
    I: Integer;
    P: PByte;
    N, T: NativeInt;
    E: EPatchMismatch;
  begin
    Inc(Result.Hunks);
    Want := H.Start + Shift;
    { Sem linhas antigas, o numero e' o da linha anterior. }
    if H.OldCount = 0 then
    begin
      Inc(Want);
      if Want < Line then Want := Line;
      CopyTo(Want);
      { A ultima linha do arquivo nao tinha quebra e agora ha' algo depois dela. }
      if Bare then Put(PByte(PAnsiChar(F.Eol)), Length(F.Eol));
      Bare := False;
    end
    else
    begin
      Want := Max(Want, Int64(1));
      if not Locate(Want, At) then
      begin
        E := EPatchMismatch.Create('hunk mismatch');
        E.Hunk := Result.Hunks;
        E.Line := Want;
        raise E;
      end;
      if At <> Want then
      begin
        Inc(Result.Moved);
        Inc(Shift, At - Want);
      end;
      CopyTo(At);
    end;
    for I := 0 to H.N - 1 do
      case H.L[I].Kind of
        '+':
          begin
            Put(PByte(PAnsiChar(H.L[I].Text)), Length(H.L[I].Text));
            if not (H.L[I].NoEol) then Put(PByte(PAnsiChar(F.Eol)), Length(F.Eol));
            Inc(Result.Added);
          end;
      else
        LineAt(Ofs, P, N, T);
        if H.L[I].Kind = ' ' then
        begin
          Put(P, N);
          { Contexto sem quebra no fim do arquivo, seguido de linhas novas. }
          if (N = T) and (I < H.N - 1) then Put(PByte(PAnsiChar(F.Eol)), Length(F.Eol));
        end
        else
          Inc(Result.Removed);
        Inc(Ofs, N);
        Inc(Line);
      end;
  end;

begin
  Result := Default(TPatchResult);
  Pr := THugeDiff.Create;
  Src := nil;
  Pt := nil;
  Fh := INVALID_HANDLE_VALUE;
  Tmp := '';
  Used := 0;
  Shift := 0;
  Copied := 0;
  Bare := False;
  Old := '';
  SetLength(Buf, 4 * 1024 * 1024);
  try
    Pr.Probe(APatch, APatch);
    { Um patch com quebra CR LF pode ter linhas so' com LF: o que separa e' sempre o LF. }
    F := Pr.Info(hdLeft);
    F.Term := 10;
    if F.UnitLen > 1 then raise EPatchFormat.Create('encoding');
    Pr.Probe(AFile, AFile);
    { Conta os arquivos do patch: com mais de um, so' vale a parte deste. }
    Pt := TPatchReader.Create(APatch, F, Pr.Info(hdLeft).Enc);
    F := Pr.Info(hdLeft);
    Files := 0;
    Mine := 0;
    while Pt.Next(S) do
    begin
      if Copy(S, 1, 4) = '--- ' then
      begin
        Old := S;
        if Pt.Next(S) then
          if Copy(S, 1, 4) = '+++ ' then
          begin
            Inc(Files);
            if SameText(PatchName(Old), ExtractFileName(AFile)) or
               SameText(PatchName(S), ExtractFileName(AFile)) then Inc(Mine);
          end
          else Pt.Back;
      end
      else if ParseHead(S, H) then
      begin
        CheckUser;
        ReadHunk;
      end;
    end;
    if (Files > 1) and (Mine <> 1) then raise EPatchFormat.Create('files');
    Old := '';
    H := Default(THunk);
    Pt.FOfs := Pt.FInfo.Bom;
    Pt.FBack := False;

    if VolumeFreeBytes(AOut, FreeB) and (FreeB < F.Size + Pt.FInfo.Size + cMargin) then
    begin
      Space := EHdNoSpace.Create('no space');
      Space.Needed := F.Size + Pt.FInfo.Size + cMargin;
      Space.FreeBytes := FreeB;
      raise Space;
    end;
    Src := THdReader.Create(AFile, F.Size);
    Tmp := FastFileScratchTempPathNearFile('patch', AOut);
    Fh := CreateFile(PChar(Tmp), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, FILE_FLAG_SEQUENTIAL_SCAN, 0);
    if Fh = INVALID_HANDLE_VALUE then
    begin
      Tmp := '';
      RaiseLastOSError;
    end;
    { A marca de codificacao vai junto com a primeira linha. }
    Ofs := F.Bom;
    if F.Bom > 0 then
    begin
      var N: NativeInt;
      Put(Src.Need(0, F.Bom, N), F.Bom);
    end;
    Line := 1;
    InMine := Files <= 1;
    while Pt.Next(S) do
      if Copy(S, 1, 4) = '--- ' then
      begin
        Old := S;
        if Pt.Next(S) then
          if Copy(S, 1, 4) = '+++ ' then
            InMine := (Files <= 1) or SameText(PatchName(Old), ExtractFileName(AFile)) or
              SameText(PatchName(S), ExtractFileName(AFile))
          else Pt.Back;
        Old := '';
      end
      else if ParseHead(S, H) then
      begin
        ReadHunk;
        if InMine then ApplyHunk;
      end;
    if Result.Hunks = 0 then raise EPatchFormat.Create('no hunks');
    CopyTo(High(Int64));
    Flush;
    if not HdSameFile(AFile, F.Id) then raise EHdChanged.Create('file changed');
    CheckUser;
    CloseHandle(Fh);
    Fh := INVALID_HANDLE_VALUE;
    if not MoveFileEx(PChar(Tmp), PChar(AOut), MOVEFILE_REPLACE_EXISTING) then RaiseLastOSError;
    Tmp := '';
    if Assigned(AProgress) then AProgress(F.Size, F.Size);
  finally
    if Fh <> INVALID_HANDLE_VALUE then CloseHandle(Fh);
    if Tmp <> '' then System.SysUtils.DeleteFile(Tmp);
    Src.Free;
    Pt.Free;
    Pr.Free;
  end;
end;

end.
