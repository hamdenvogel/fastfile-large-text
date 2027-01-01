unit uDiffVersions;

{ Arquivos que o usuario provavelmente quer comparar com o atual: os que ja' foram comparados
  com ele (lista so' neste computador, ao lado do programa) e as outras versoes na mesma pasta. }

interface

uses
  System.Classes;

procedure DiffPairAdd(const ALeft, ARight: string);
{ Comparados antes com APath, do mais recente ao mais antigo; so' os que ainda existem. }
procedure DiffPairsOf(const APath: string; AList: TStrings);
{ O arquivo mudou de nome. }
procedure DiffPairsRename(const AOld, ANew: string);
procedure DiffPairsClear;
{ Mesma pasta e mesmo nome-base (copias .bak, datas, "v2", "(1)"...), mais novos primeiro. }
procedure DiffSimilarFiles(const APath: string; AList: TStrings; AMax: Integer = 20);
{ Nome sem extensao, data, numero de versao e marcas de copia. }
function DiffVersionStem(const AFileName: string): string;

implementation

uses uAppLog,
  System.SysUtils, System.RegularExpressions, System.Generics.Collections,
  System.Generics.Defaults, UnConsts, uFastFilePaths;

const
  cMaxPairs = 200;

function PairsFile: string;
begin
  Result := FastFileSettingsPath(DIFF_PAIRS_FILE);
end;

procedure LoadPairs(AList: TStrings);
begin
  AList.Clear;
  if FileExists(PairsFile) then
    try
      AList.LoadFromFile(PairsFile, TEncoding.UTF8);
    except
      AList.Clear;
    end;
end;

function SplitPair(const S: string; out A, B: string): Boolean;
var
  P: Integer;
begin
  P := Pos(#9, S);
  Result := P > 1;
  if not Result then Exit;
  A := Copy(S, 1, P - 1);
  B := Copy(S, P + 1, MaxInt);
end;

procedure DiffPairAdd(const ALeft, ARight: string);
var
  L: TStringList;
  I: Integer;
  A, B: string;
begin
  if (ALeft = '') or (ARight = '') or SameText(ALeft, ARight) then Exit;
  L := TStringList.Create;
  try
    LoadPairs(L);
    for I := L.Count - 1 downto 0 do
      if not SplitPair(L[I], A, B) or (SameText(A, ALeft) and SameText(B, ARight)) or
         (SameText(B, ALeft) and SameText(A, ARight)) then
        L.Delete(I);
    L.Insert(0, ALeft + #9 + ARight);
    while L.Count > cMaxPairs do L.Delete(L.Count - 1);
    try
      L.SaveToFile(PairsFile, TEncoding.UTF8);
    except
      { A lista e' so' conveniencia: sem acesso a' pasta, segue sem ela. }
      on E: Exception do TAppLog.Silent('uDiffVersions.DiffPairAdd', E);
    end;
  finally
    L.Free;
  end;
end;

procedure DiffPairsOf(const APath: string; AList: TStrings);
var
  L: TStringList;
  I: Integer;
  A, B: string;
begin
  AList.Clear;
  if APath = '' then Exit;
  L := TStringList.Create;
  try
    LoadPairs(L);
    for I := 0 to L.Count - 1 do
    begin
      if not SplitPair(L[I], A, B) then Continue;
      if SameText(B, APath) then B := A
      else if not SameText(A, APath) then Continue;
      if FileExists(B) and (AList.IndexOf(B) < 0) then AList.Add(B);
    end;
  finally
    L.Free;
  end;
end;

procedure DiffPairsRename(const AOld, ANew: string);
var
  L: TStringList;
  I: Integer;
  A, B: string;
  Changed: Boolean;
begin
  L := TStringList.Create;
  try
    LoadPairs(L);
    Changed := False;
    for I := 0 to L.Count - 1 do
    begin
      if not SplitPair(L[I], A, B) or not (SameText(A, AOld) or SameText(B, AOld)) then Continue;
      if SameText(A, AOld) then A := ANew;
      if SameText(B, AOld) then B := ANew;
      L[I] := A + #9 + B;
      Changed := True;
    end;
    if not Changed then Exit;
    try
      L.SaveToFile(PairsFile, TEncoding.UTF8);
    except
      { Como em DiffPairAdd: a lista e' so' conveniencia. }
      on E: Exception do TAppLog.Silent('uDiffVersions.DiffPairsRename', E);
    end;
  finally
    L.Free;
  end;
end;

procedure DiffPairsClear;
begin
  System.SysUtils.DeleteFile(PairsFile);
  { A de uma versao antiga, se as duas existiam: sem isto, ela voltaria na proxima leitura. }
  System.SysUtils.DeleteFile(FastFileTempDir + DIFF_PAIRS_FILE);
end;

function DiffVersionStem(const AFileName: string): string;
const
  cMarks = '(?:[ _.\-]*\(\d+\)|[ _.\-]+(?:copy|copia|c\x{00F3}pia|old|new|novo|orig|original|bak|backup|' +
    'v?\d[\d_.\-]*))+$';
var
  S, Ext: string;
begin
  S := AnsiLowerCase(ExtractFileName(AFileName));
  repeat
    Ext := ExtractFileExt(S);
    if (Ext = '.bak') or (Ext = '.old') or (Ext = '.orig') or (Ext = '.tmp') then
      S := Copy(S, 1, Length(S) - Length(Ext))
    else if (S <> '') and (S[Length(S)] = '~') then
      SetLength(S, Length(S) - 1)
    else
      Break;
  until False;
  Result := TRegEx.Replace(S, cMarks, '');
  if Result = '' then Result := S;
  S := ChangeFileExt(Result, '');
  if S = '' then Exit;
  Result := TRegEx.Replace(S, cMarks, '');
  if Result = '' then Result := S;
end;

procedure DiffSimilarFiles(const APath: string; AList: TStrings; AMax: Integer);
type
  TItem = record
    Path: string;
    Stamp: TDateTime;
  end;
var
  SR: TSearchRec;
  Dir, Stem: string;
  Items: TList<TItem>;
  It: TItem;
  I: Integer;
begin
  AList.Clear;
  Dir := ExtractFilePath(APath);
  Stem := DiffVersionStem(APath);
  if (Dir = '') or (Stem = '') then Exit;
  Items := TList<TItem>.Create;
  try
    { O prefixo na mascara evita listar uma pasta com centenas de milhares de arquivos. }
    if FindFirst(Dir + Stem + '*', faAnyFile and not faDirectory, SR) = 0 then
    try
      repeat
        if (SR.Attr and faDirectory) <> 0 then Continue;
        if SameText(Dir + SR.Name, APath) or (DiffVersionStem(SR.Name) <> Stem) then Continue;
        It.Path := Dir + SR.Name;
        It.Stamp := SR.TimeStamp;
        Items.Add(It);
      until (Items.Count >= 5000) or (FindNext(SR) <> 0);
    finally
      FindClose(SR);
    end;
    Items.Sort(TComparer<TItem>.Construct(
      function(const A, B: TItem): Integer
      begin
        if A.Stamp > B.Stamp then Result := -1
        else if A.Stamp < B.Stamp then Result := 1
        else Result := CompareText(A.Path, B.Path);
      end));
    for I := 0 to Items.Count - 1 do
    begin
      if I >= AMax then Break;
      AList.Add(Items[I].Path);
    end;
  finally
    Items.Free;
  end;
end;

end.
