unit uConvertBatch;

{ Converte codificacao e fim de linha de varios arquivos numa so' passada em cada um.

  Cada resultado vai para um arquivo temporario ao lado do destino e so' depois toma o lugar do
  original: cancelar, falhar ou perder caracteres deixa o original como estava. Arquivos grandes
  vao um de cada vez (a conversao ja' usa todos os nucleos); os pequenos vao em grupos. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, uFileFormatConvert;

type
  TConvertState = (csWaiting, csDone, csSame, csLoss, csBinary, csError, csCancelled);

  TConvertItem = record
    Path: string;
    Rel: string;               { caminho dentro da pasta escolhida; '' = so' o nome }
    Size: Int64;
    Enc: string;               { detectada }
    HasBom: Boolean;
    Eol: TLineEndingKind;      { por amostra; exata depois de converter }
    State: TConvertState;
    Lost: Int64;               { caracteres sem equivalente + trechos invalidos }
    FirstLine: Int64;
    Error: string;
    OutPath, BackupPath: string;
    Stamp: TFileTime;          { gravacao do arquivo quando foi examinado }
  end;
  TConvertItems = TArray<TConvertItem>;

  TConvertBatchOptions = record
    SrcEnc: string;            { '' = detectada; um BOM vale sempre mais }
    DstEnc: string;            { '' = manter }
    Eol: TLineEndingKind;      { lekUnknown = manter }
    OutDir: string;            { '' = substituir os originais }
    KeepBackup: Boolean;
    AllowLoss: Boolean;
  end;

  { Troca o arquivo pelo convertido; quem mostra o arquivo na tela precisa saber antes. }
  TConvertSwap = reference to function(AIndex: Integer; const ATemp, ATarget, ABackup: string;
    out AError: string): Boolean;

{ Arquivos da pasta que casam com AMasks ("*.txt;*.csv"). Pastas ocultas, de sistema, atalhos de
  pasta e as que comecam com ponto (.git) ficam de fora, e tambem as copias .bak. }
function FindFilesToConvert(const AFolder, AMasks: string; ASubfolders: Boolean;
  const ACancel: TConvertCancel): TConvertItems;
function ConvertItemOf(const APath: string): TConvertItem;
{ Tamanho, codificacao, fim de linha e se e' texto. Le no maximo 1 MB. }
procedure InspectConvertItem(var AItem: TConvertItem);
{ Examina de novo se o arquivo mudou depois da ultima vez. }
function RefreshConvertItem(var AItem: TConvertItem): Boolean;
{ Codificacao com que o arquivo sera' lido. }
function SourceEncodingOf(const AItem: TConvertItem; const AOptions: TConvertBatchOptions): string;
function ConvertOutPath(const AItem: TConvertItem; const AOptions: TConvertBatchOptions): string;
{ Espaco que a conversao pode exigir no destino. }
function ConvertBatchSpace(const AItems: TConvertItems; const AOptions: TConvertBatchOptions): Int64;
{ APathInUse: arquivo aberto no programa; vai sozinho e pela troca ASwap. }
procedure RunConvertBatch(var AItems: TConvertItems; const AOptions: TConvertBatchOptions;
  const AProgress: TConvertProgress; const ACancel: TConvertCancel;
  const APathInUse: string = ''; const ASwap: TConvertSwap = nil);

{ nome.ext.bak, ou .bak2, .bak3... quando ja' existe: uma copia nunca apaga outra. }
function FreeBackupName(const APath: string): string;
{ Troca imediata em qualquer tamanho. ABackup <> '': o original passa a ter esse nome. }
function ReplaceByConverted(const ATemp, ATarget, ABackup: string; out AError: string): Boolean;

{ Codificacoes oferecidas nas listas: nome para a tela e codigo. }
procedure FillEncodingChoices(ANames: TStrings; out AIds: TArray<string>);

implementation

uses uAppErrors, uI18n,
  System.Masks, System.Math, System.StrUtils, System.Threading,
  UnConsts, uTextEncoding, uFastFilePaths;

const
  cSmall = 2 * 1024 * 1024;
  cGroup = 16;
  ERR_CANNOT_REMOVE_REPLACED = 1175;

procedure FillEncodingChoices(ANames: TStrings; out AIds: TArray<string>);
var
  G, I: Integer;
  Ids: TArray<string>;

  procedure Add(const AName, AId: string);
  begin
    ANames.Add(AName);
    Ids := Ids + [AId];
  end;

begin
  Ids := nil;
  Add('UTF-8', 'UTF-8 (no BOM)');
  Add('UTF-8 BOM', 'UTF-8 (BOM)');
  Add('UTF-16 LE BOM', 'UTF-16 LE');
  Add('UTF-16 BE BOM', 'UTF-16 BE');
  Add('UTF-32 LE BOM', 'UTF-32 LE');
  Add('UTF-32 BE BOM', 'UTF-32 BE');
  Add(AnsiDisplayCaption, 'ANSI');
  for G := 0 to FileFormatCharsetGroupCount - 1 do
    for I := 0 to FileFormatCharsetCount(G) - 1 do
      if not SameEncodingChoice(FileFormatCharsetId(G, I), 'ANSI') then
        Add(FileFormatCharsetCaption(G, I), FileFormatCharsetId(G, I));
  AIds := Ids;
end;

function IsBackupName(const AName: string): Boolean;
var
  E: string;
  N: Integer;
begin
  E := LowerCase(ExtractFileExt(AName));
  Result := (E = '.bak') or (StartsStr('.bak', E) and TryStrToInt(Copy(E, 5, 9), N));
end;

function FindFilesToConvert(const AFolder, AMasks: string; ASubfolders: Boolean;
  const ACancel: TConvertCancel): TConvertItems;
var
  Masks: TArray<TMask>;
  M: TMask;
  S, Root: string;
  Found: TConvertItems;
  Count: Integer;

  function Wanted(const AName: string): Boolean;
  var
    K: TMask;
  begin
    if IsBackupName(AName) or StartsText(FASTFILE_TEMP_SCRATCH_PREFIX + 'convert', AName) then Exit(False);
    Result := Masks = nil;
    for K in Masks do
      if K.Matches(AName) then Exit(True);
  end;

  procedure Scan(const ARel: string);
  var
    R: TSearchRec;
    Dirs: TArray<string>;
    D: string;
  begin
    Dirs := nil;
    if System.SysUtils.FindFirst(Root + ARel + '*', faAnyFile, R) <> 0 then Exit;
    try
      repeat
        if Assigned(ACancel) and ACancel() then Exit;
        if (R.Name = '.') or (R.Name = '..') then Continue;
        if (R.Attr and (FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_SYSTEM)) <> 0 then Continue;
        if (R.Attr and faDirectory) <> 0 then
        begin
          if ASubfolders and not StartsStr('.', R.Name) and
            ((R.Attr and FILE_ATTRIBUTE_REPARSE_POINT) = 0) then
            Dirs := Dirs + [ARel + R.Name + '\'];
        end
        else if Wanted(R.Name) then
        begin
          if Count = Length(Found) then SetLength(Found, Max(64, Count * 2));
          Found[Count] := Default(TConvertItem);
          Found[Count].Path := Root + ARel + R.Name;
          Found[Count].Rel := ARel + R.Name;
          Found[Count].Size := R.Size;
          Inc(Count);
        end;
      until System.SysUtils.FindNext(R) <> 0;
    finally
      System.SysUtils.FindClose(R);
    end;
    for D in Dirs do Scan(D);
  end;

begin
  Found := nil;
  Count := 0;
  Masks := nil;
  Root := IncludeTrailingPathDelimiter(ExpandFileName(AFolder));
  try
    for S in AMasks.Split([';', ',', '|']) do
      if (Trim(S) <> '') and (Trim(S) <> '*.*') and (Trim(S) <> '*') then
        Masks := Masks + [TMask.Create(Trim(S))]
      else if Trim(S) <> '' then
      begin
        { "*.*" quer dizer todos, tambem os sem extensao. }
        for M in Masks do M.Free;
        Masks := nil;
        Break;
      end;
    Scan('');
  finally
    for M in Masks do M.Free;
  end;
  SetLength(Found, Count);
  Result := Found;
end;

function ConvertItemOf(const APath: string): TConvertItem;
begin
  Result := Default(TConvertItem);
  Result.Path := ExpandFileName(APath);
end;

function LooksBinary(const APath, AEnc: string; const ASize: Int64): Boolean;
var
  F: TFileStream;
  Raw: AnsiString;
  S: string;
  I, Odd, N: Integer;
  C: Char;
  P: Integer;
begin
  Result := False;
  F := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    for P := 0 to 1 do
    begin
      if (P = 1) and (ASize < 256 * 1024) then Break;
      F.Position := (ASize div 2) and not 3 * P;
      SetLength(Raw, 16384);
      N := F.Read(Pointer(Raw)^, Length(Raw));
      SetLength(Raw, N);
      if N = 0 then Exit;
      if EncodedLineScanKindOf(AEnc) = elskByte then
        S := string(Raw)
      else
        S := FileBytesToUnicodeText(Raw, AEnc);
      Odd := 0;
      for I := 1 to Length(S) do
      begin
        C := S[I];
        if C = #0 then
        begin
          { Um NUL solto existe em alguns logs; varios sao dados binarios. }
          Inc(Odd, 8);
        end
        else if (C < ' ') and not CharInSet(C, [#7..#13, #26, #27, #28..#31]) then
          Inc(Odd);
      end;
      if Odd > Length(S) div 100 then Exit(True);
    end;
  finally
    F.Free;
  end;
end;

function Stamp(const APath: string; out ASize: Int64; out ATime: TFileTime): Boolean;
var
  D: TWin32FileAttributeData;
begin
  Result := GetFileAttributesEx(PChar(APath), GetFileExInfoStandard, @D);
  ASize := (Int64(D.nFileSizeHigh) shl 32) or D.nFileSizeLow;
  ATime := D.ftLastWriteTime;
end;

procedure InspectConvertItem(var AItem: TConvertItem);
begin
  AItem.State := csWaiting;
  AItem.Error := '';
  AItem.Lost := 0;
  { Antes de ler: uma mudanca durante a leitura e' vista na proxima vez. }
  Stamp(AItem.Path, AItem.Size, AItem.Stamp);
  try
    with TFileStream.Create(AItem.Path, fmOpenRead or fmShareDenyNone) do
    try
      AItem.Size := Size;
    finally
      Free;
    end;
    AItem.Enc := DetectTextFileEncoding(AItem.Path);
    AItem.HasBom := FileBomBytes(AItem.Path) <> '';
    if (AItem.Size > 0) and LooksBinary(AItem.Path, AItem.Enc, AItem.Size) then
      AItem.State := csBinary
    else
      AItem.Eol := SampleLineEnding(AItem.Path, AItem.Enc);
  except
    on E: Exception do
    begin
      AItem.State := csError;
      AItem.Error := UserErrorText(E, 'ConvertBatch');
    end;
  end;
end;

function RefreshConvertItem(var AItem: TConvertItem): Boolean;
var
  Sz: Int64;
  T: TFileTime;
begin
  Result := not Stamp(AItem.Path, Sz, T) or (Sz <> AItem.Size) or
    (CompareFileTime(T, AItem.Stamp) <> 0);
  if Result then InspectConvertItem(AItem);
end;

function SourceEncodingOf(const AItem: TConvertItem; const AOptions: TConvertBatchOptions): string;
begin
  if (AOptions.SrcEnc <> '') and not AItem.HasBom then
    Result := AOptions.SrcEnc
  else
    Result := AItem.Enc;
end;

function ConvertOutPath(const AItem: TConvertItem; const AOptions: TConvertBatchOptions): string;
begin
  if AOptions.OutDir = '' then Exit(AItem.Path);
  Result := AItem.Rel;
  if Result = '' then Result := ExtractFileName(AItem.Path);
  Result := IncludeTrailingPathDelimiter(ExpandFileName(AOptions.OutDir)) + Result;
end;

function ConvertBatchSpace(const AItems: TConvertItems; const AOptions: TConvertBatchOptions): Int64;
var
  I: Integer;
  N: Int64;
begin
  Result := 0;
  for I := 0 to High(AItems) do
  begin
    if AItems[I].State = csBinary then Continue;
    N := ConvertedSizeLimit(AItems[I].Size, SourceEncodingOf(AItems[I], AOptions), AOptions.DstEnc,
      AOptions.Eol);
    { Sem copia, cada temporario some antes do proximo. }
    if (AOptions.OutDir <> '') or AOptions.KeepBackup then
      Inc(Result, N)
    else
      Result := Max(Result, N);
  end;
end;

function FreeBackupName(const APath: string): string;
var
  N: Integer;
begin
  Result := APath + '.bak';
  N := 2;
  while FileExists(Result) do
  begin
    Result := APath + '.bak' + IntToStr(N);
    Inc(N);
  end;
end;

function ReplaceByConverted(const ATemp, ATarget, ABackup: string; out AError: string): Boolean;
var
  Bak: PChar;
  I: Integer;
  Err: DWORD;
begin
  AError := '';
  Err := 0;
  Bak := nil;
  if ABackup <> '' then Bak := PChar(ABackup);
  for I := 1 to 6 do
  begin
    { Mantem permissoes, atributos e data de criacao. }
    if ReplaceFile(PChar(ATarget), PChar(ATemp), Bak, 0, nil, nil) then Exit(True);
    Err := GetLastError;
    { Falhou no meio: o original ja' saiu e o convertido ainda nao entrou. }
    if not FileExists(ATarget) then
    begin
      Result := MoveFile(PChar(ATemp), PChar(ATarget));
      if Result then Exit;
      Err := GetLastError;
      if (ABackup <> '') and FileExists(ABackup) then MoveFile(PChar(ABackup), PChar(ATarget));
      Break;
    end;
    { Antivirus ou indexador com o arquivo aberto por um instante. }
    if (Err <> ERROR_SHARING_VIOLATION) and (Err <> ERR_CANNOT_REMOVE_REPLACED) then Break;
    Sleep(100);
  end;
  AError := UserOsErrorText(Err, 'ConvertBatch');
  Result := False;
end;

type
  TBatchRun = class
    Items: TConvertItems;
    Options: TConvertBatchOptions;
    Progress: TConvertProgress;
    Cancel: TConvertCancel;
    Swap: TConvertSwap;
    InUse: string;
    Total, Done: Int64;
    Group: TArray<Integer>;
    function Cancelled: Boolean;
    procedure Report(const AMore: Int64);
    procedure One(K: Integer; AShowProgress: Boolean);
    procedure RunGroup;
    procedure Run;
  end;

function TBatchRun.Cancelled: Boolean;
begin
  Result := Assigned(Cancel) and Cancel();
end;

procedure TBatchRun.Report(const AMore: Int64);
begin
  if Assigned(Progress) and (Total > 0) then Progress(Min(Total, Done + AMore), Total);
end;

procedure TBatchRun.One(K: Integer; AShowProgress: Boolean);
var
  St: TConvertStats;
  Src, Temp, Target, Bak, Err: string;
  SameEnc, Ok: Boolean;
  Shown: TConvertProgress;
  S0, S1: Int64;
  T0, T1: TFileTime;
begin
  { O arquivo pode ter mudado depois de entrar na lista: a codificacao antiga estragaria o texto. }
  if RefreshConvertItem(Items[K]) and (Items[K].State = csError) then Exit;
  if Items[K].State = csBinary then Exit;
  Items[K].Error := '';
  Items[K].Lost := 0;
  Items[K].BackupPath := '';
  if Cancelled then
  begin
    Items[K].State := csCancelled;
    Exit;
  end;
  Shown := nil;
  if AShowProgress then
    Shown := procedure(const ADone, ATotal: Int64)
      begin
        Report(ADone);
      end;
  Src := SourceEncodingOf(Items[K], Options);
  SameEnc := (Options.DstEnc = '') or SameEncodingChoice(Src, Options.DstEnc);
  Target := ConvertOutPath(Items[K], Options);
  Items[K].OutPath := Target;
  Temp := '';
  Err := '';
  try
    try
      if Options.OutDir = '' then
      begin
        if (Items[K].Size = 0) or (SameEnc and (Options.Eol = lekUnknown)) then
        begin
          Items[K].State := csSame;
          Exit;
        end;
        { Provavelmente ja' esta' certo: ler custa menos do que gravar tudo para descobrir. }
        if SameEnc and (Items[K].Eol in [Options.Eol, lekUnknown]) then
        begin
          Ok := ConvertTextFile(Items[K].Path, '', Src, Options.DstEnc, Options.Eol, St, Err,
            Shown, Cancel);
          if not Ok then
          begin
            if St.Cancelled then Items[K].State := csCancelled else Items[K].State := csError;
            Items[K].Error := Err;
            Exit;
          end;
          if not St.Changed then
          begin
            Items[K].State := csSame;
            Items[K].Eol := St.LineEnding;
            Exit;
          end;
        end;
      end
      else if SameText(Target, Items[K].Path) then
        raise EInOutError.Create(Target);

      { Outro nucleo pode ter criado a pasta neste instante. }
      if not ForceDirectories(ExtractFilePath(Target)) and
        not DirectoryExists(ExtractFilePath(Target)) then RaiseLastOSError;
      Temp := FastFileScratchTempPathNearFile('convert' + IntToStr(K), Target);
      Stamp(Items[K].Path, S0, T0);
      if not ConvertTextFile(Items[K].Path, Temp, Src, Options.DstEnc, Options.Eol, St, Err,
        Shown, Cancel) then
      begin
        if St.Cancelled then Items[K].State := csCancelled else Items[K].State := csError;
        Items[K].Error := Err;
        Exit;
      end;
      Items[K].Eol := St.LineEnding;
      Items[K].Lost := St.Lost + St.Bad;
      Items[K].FirstLine := St.FirstLostLine;
      if (St.Lost = 0) or ((St.Bad > 0) and (St.FirstBadLine < St.FirstLostLine)) then
        Items[K].FirstLine := St.FirstBadLine;
      if (Items[K].Lost > 0) and not Options.AllowLoss then
      begin
        Items[K].State := csLoss;
        Exit;
      end;
      if Options.OutDir <> '' then
      begin
        if not MoveFileEx(PChar(Temp), PChar(Target), MOVEFILE_REPLACE_EXISTING) then RaiseLastOSError;
      end
      else
      begin
        if not St.Changed then
        begin
          Items[K].State := csSame;
          Exit;
        end;
        if (not Stamp(Items[K].Path, S1, T1)) or (S0 <> S1) or (CompareFileTime(T0, T1) <> 0) then
        begin
          Items[K].State := csError;
          Items[K].Error := TrText('Merge.FileChanged');
          Exit;
        end;
        Bak := '';
        if Options.KeepBackup then Bak := FreeBackupName(Target);
        if (InUse <> '') and SameText(InUse, Items[K].Path) and Assigned(Swap) then
          Ok := Swap(K, Temp, Target, Bak, Err)
        else
          Ok := ReplaceByConverted(Temp, Target, Bak, Err);
        if not Ok then
        begin
          Items[K].State := csError;
          Items[K].Error := Err;
          Exit;
        end;
        Items[K].BackupPath := Bak;
        if Options.DstEnc <> '' then
        begin
          Items[K].Enc := Options.DstEnc;
          Items[K].HasBom := EncodingBomBytes(Options.DstEnc) <> '';
        end;
        if Options.Eol <> lekUnknown then Items[K].Eol := Options.Eol;
        Stamp(Target, Items[K].Size, Items[K].Stamp);
      end;
      if Options.DstEnc <> '' then DeclareFileEncoding(Target, Options.DstEnc);
      Items[K].State := csDone;
    except
      on E: Exception do
      begin
        Items[K].State := csError;
        Items[K].Error := UserErrorText(E, 'ConvertBatch');
      end;
    end;
  finally
    if (Temp <> '') and FileExists(Temp) then
    begin
      { ReplaceFile passa os atributos do original antes de falhar: pode ser so' leitura. }
      SetFileAttributes(PChar(Temp), FILE_ATTRIBUTE_NORMAL);
      System.SysUtils.DeleteFile(Temp);
    end;
  end;
end;

procedure TBatchRun.RunGroup;
var
  K: Integer;
begin
  { As pastas antes: varias threads criando a mesma arvore se atrapalham. }
  if (Options.OutDir <> '') and not Cancelled then
    for K in Group do
      if Items[K].State <> csBinary then
        System.SysUtils.ForceDirectories(ExtractFilePath(ConvertOutPath(Items[K], Options)));
  if Length(Group) = 1 then
    One(Group[0], False)
  else if Group <> nil then
    TParallel.For(0, Integer(High(Group)),
      procedure(J: Integer)
      begin
        One(Group[J], False);
      end);
  for K in Group do Inc(Done, Max(Int64(1), Items[K].Size));
  Group := nil;
  Report(0);
end;

procedure TBatchRun.Run;
var
  I: Integer;
  Size: Int64;
begin
  Total := 0;
  for I := 0 to High(Items) do Inc(Total, Max(Int64(1), Items[I].Size));
  for I := 0 to High(Items) do
  begin
    if (Items[I].Size <= cSmall) and not SameText(Items[I].Path, InUse) then
    begin
      Group := Group + [I];
      if Length(Group) >= cGroup then RunGroup;
      Continue;
    end;
    RunGroup;
    Size := Max(Int64(1), Items[I].Size);
    One(I, True);
    Inc(Done, Size);
    Report(0);
  end;
  RunGroup;
end;

procedure RunConvertBatch(var AItems: TConvertItems; const AOptions: TConvertBatchOptions;
  const AProgress: TConvertProgress; const ACancel: TConvertCancel; const APathInUse: string;
  const ASwap: TConvertSwap);
var
  R: TBatchRun;
begin
  R := TBatchRun.Create;
  try
    R.Items := Copy(AItems);
    R.Options := AOptions;
    R.Progress := AProgress;
    R.Cancel := ACancel;
    R.Swap := ASwap;
    if APathInUse <> '' then R.InUse := ExpandFileName(APathInUse);
    R.Run;
    AItems := R.Items;
  finally
    R.Free;
  end;
end;

end.
