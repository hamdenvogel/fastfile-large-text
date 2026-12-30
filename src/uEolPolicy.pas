unit uEolPolicy;

{
  Politica de fim de linha por ficheiro.
  - Byte terminador para indexar/percorrer linhas: LF (#10) em Windows/Unix/misto,
    CR (#13) em ficheiros Mac classico (so CR). Offsets do indice apontam para este byte.
  - Bytes de EOL para gravar linhas novas: os do ficheiro fonte; em misto/desconhecido,
    a preferencia "EOL padrao" (Windows por omissao).
  Deteccao por amostra (64 KB) com cache por caminho + tamanho + data de escrita.
}

interface

uses
  uFileFormatConvert,
  uPosBMH;

function EolKindForFile(const AFileName: string): TLineEndingKind;
function LineTermByteForFile(const AFileName: string): Byte;
function LineTermCharForFile(const AFileName: string): AnsiChar;
function OutputEolForFile(const AFileName: string): AnsiString;
function OutputEolForKind(AKind: TLineEndingKind): AnsiString;
{ As mesmas quebras nos bytes de AEnc (UTF-16/32 incluidos). Arquivo vazio, de uma linha so ou
  misto: a preferencia do usuario. }
function OutputEolBytesForFile(const AFileName, AEnc: string): AnsiString;
{ Converte quebras de linha de S (CRLF/CR/LF) para o EOL do ficheiro, se este for
  Windows, Unix ou Mac; caso contrario devolve S sem alteracao. }
function NormalizeTextEolForFile(const S, AFileName: string): string;

{ Fim de linha escolhido para um arquivo novo: vale enquanto o arquivo nao tiver nenhum.
  lekUnknown esquece a escolha. }
procedure DeclareFileEol(const AFileName: string; AKind: TLineEndingKind);
function DeclaredFileEol(const AFileName: string): TLineEndingKind;

procedure SetDefaultOutputEolKind(AKind: TLineEndingKind);
function DefaultOutputEolKind: TLineEndingKind;

implementation

uses
  Windows, SysUtils, Classes, SyncObjs, Generics.Collections, uTextEncoding;

const
  EOL_CACHE_SLOTS = 8;

type
  TEolCacheEntry = record
    Path: string;
    Size: Int64;
    WriteTime: TFileTime;
    Kind: TLineEndingKind;
  end;

var
  GEolLock: TCriticalSection;
  GEolCache: array[0..EOL_CACHE_SLOTS - 1] of TEolCacheEntry;
  GEolCacheNext: Integer = 0;
  GDefaultOutputEol: TLineEndingKind = lekWindows;
  GDeclaredEol: TDictionary<string, TLineEndingKind>;

function ReadFileStamp(const AFileName: string; out ASize: Int64;
  out AWriteTime: TFileTime): Boolean;
var
  Data: TWin32FileAttributeData;
begin
  Result := GetFileAttributesEx(PChar(AFileName), GetFileExInfoStandard, @Data) and
    ((Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) = 0);
  if not Result then
  begin
    ASize := 0;
    AWriteTime.dwLowDateTime := 0;
    AWriteTime.dwHighDateTime := 0;
    Exit;
  end;
  ASize := (Int64(Data.nFileSizeHigh) shl 32) or Int64(Data.nFileSizeLow);
  AWriteTime := Data.ftLastWriteTime;
end;

{ UTF-16/32 entram na mesma detecção por unidade de código. O byte usado para
  varrer linhas continua a ser LF, salvo Mac (só CR). A gravação usa o tipo real. }
function DetectEolKindForPolicy(const AFileName: string): TLineEndingKind;
begin
  Result := DetectLineEndingFromFile(AFileName);
end;

function EolKindForFile(const AFileName: string): TLineEndingKind;
var
  Key: string;
  Size: Int64;
  WT: TFileTime;
  I: Integer;
begin
  Result := lekUnknown;
  if AFileName = '' then Exit;
  if not ReadFileStamp(AFileName, Size, WT) then Exit;
  Key := AnsiUpperCase(AFileName);
  GEolLock.Enter;
  try
    for I := 0 to EOL_CACHE_SLOTS - 1 do
      if (GEolCache[I].Path = Key) and (GEolCache[I].Size = Size) and
         (GEolCache[I].WriteTime.dwLowDateTime = WT.dwLowDateTime) and
         (GEolCache[I].WriteTime.dwHighDateTime = WT.dwHighDateTime) then
      begin
        Result := GEolCache[I].Kind;
        Exit;
      end;
  finally
    GEolLock.Leave;
  end;
  Result := DetectEolKindForPolicy(AFileName);
  GEolLock.Enter;
  try
    I := GEolCacheNext;
    GEolCache[I].Path := Key;
    GEolCache[I].Size := Size;
    GEolCache[I].WriteTime := WT;
    GEolCache[I].Kind := Result;
    GEolCacheNext := (I + 1) mod EOL_CACHE_SLOTS;
  finally
    GEolLock.Leave;
  end;
end;

function LineTermByteForFile(const AFileName: string): Byte;
begin
  if EolKindForFile(AFileName) = lekMac then
    Result := 13
  else
    Result := 10;
end;

function LineTermCharForFile(const AFileName: string): AnsiChar;
begin
  Result := AnsiChar(LineTermByteForFile(AFileName));
end;

function OutputEolForKind(AKind: TLineEndingKind): AnsiString;
begin
  if not (AKind in [lekWindows, lekUnix, lekMac]) then
    AKind := GDefaultOutputEol;
  Result := LineEndingBytesForKind(AKind);
end;

procedure DeclareFileEol(const AFileName: string; AKind: TLineEndingKind);
begin
  if AFileName = '' then Exit;
  GEolLock.Enter;
  try
    if AKind in [lekWindows, lekUnix, lekMac] then
      GDeclaredEol.AddOrSetValue(AnsiUpperCase(ExpandFileName(AFileName)), AKind)
    else
      GDeclaredEol.Remove(AnsiUpperCase(ExpandFileName(AFileName)));
  finally
    GEolLock.Leave;
  end;
end;

function DeclaredFileEol(const AFileName: string): TLineEndingKind;
begin
  GEolLock.Enter;
  try
    if (AFileName = '') or
      not GDeclaredEol.TryGetValue(AnsiUpperCase(ExpandFileName(AFileName)), Result) then
      Result := lekUnknown;
  finally
    GEolLock.Leave;
  end;
end;

function OutputEolForFile(const AFileName: string): AnsiString;
var
  Kind: TLineEndingKind;
begin
  Kind := EolKindForFile(AFileName);
  if Kind = lekUnknown then Kind := DeclaredFileEol(AFileName);
  { Quebras misturadas sao lidas por LF: uma linha nova so' com CR nao seria linha. }
  if (Kind = lekMixed) and (GDefaultOutputEol = lekMac) then Kind := lekWindows;
  Result := OutputEolForKind(Kind);
end;

function OutputEolBytesForFile(const AFileName, AEnc: string): AnsiString;
var
  Eol: AnsiString;
begin
  Eol := OutputEolForFile(AFileName);
  Result := EncodedOutputEolBytes(AEnc, Eol = #13#10, Eol = #13);
end;

function NormalizeTextEolForFile(const S, AFileName: string): string;
var
  Kind: TLineEndingKind;
begin
  Result := S;
  if (PosBMH(#13, S) = 0) and (PosBMH(#10, S) = 0) then Exit;
  Kind := EolKindForFile(AFileName);
  if not (Kind in [lekWindows, lekUnix, lekMac]) then Exit;
  Result := StringReplace(Result, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(Result, #13, #10, [rfReplaceAll]);
  case Kind of
    lekWindows: Result := StringReplace(Result, #10, #13#10, [rfReplaceAll]);
    lekMac: Result := StringReplace(Result, #10, #13, [rfReplaceAll]);
  end;
end;

procedure SetDefaultOutputEolKind(AKind: TLineEndingKind);
begin
  if AKind in [lekWindows, lekUnix, lekMac] then
    GDefaultOutputEol := AKind
  else
    GDefaultOutputEol := lekWindows;
end;

function DefaultOutputEolKind: TLineEndingKind;
begin
  Result := GDefaultOutputEol;
end;

initialization
  GEolLock := TCriticalSection.Create;
  GDeclaredEol := TDictionary<string, TLineEndingKind>.Create;

finalization
  FreeAndNil(GDeclaredEol);
  FreeAndNil(GEolLock);

end.
