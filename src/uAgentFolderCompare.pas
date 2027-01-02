unit uAgentFolderCompare;

{
  Side-by-side folder inventory for AI diagnosis. No AI and no file contents:
  each folder is listed with the same mask, depth and MaxFiles as the diagnosis,
  then files are matched by relative path. Size comes from the directory entry.
}

interface

uses
  Classes, SysUtils, Generics.Collections, uAgentPrefs;

const
  { Paths listed in the report for each difference kind. }
  CMP_MAX_LISTED = 80;
  { Clickable findings per difference kind. }
  CMP_MAX_FINDINGS = 8;

type
  TFolderCompareKind = (fcOnlyLeft, fcOnlyRight, fcDiffSize, fcSameSize);

  TFolderCompareFile = class
  public
    RelPath: string;
    LeftPath: string;
    RightPath: string;
    LeftBytes: Int64;
    RightBytes: Int64;
    Kind: TFolderCompareKind;
  end;

  TFolderCompareExt = class
  public
    Ext: string;
    LeftCount: Integer;
    RightCount: Integer;
    LeftBytes: Int64;
    RightBytes: Int64;
  end;

  TFolderCompareResult = class
  public
    LeftRoot: string;
    RightRoot: string;
    LeftFiles: Integer;
    RightFiles: Integer;
    LeftBytes: Int64;
    RightBytes: Int64;
    LeftTruncated: Boolean;
    RightTruncated: Boolean;
    SameSize: Integer;
    OnlyLeft: TObjectList<TFolderCompareFile>;
    OnlyRight: TObjectList<TFolderCompareFile>;
    DiffSize: TObjectList<TFolderCompareFile>;
    Exts: TObjectList<TFolderCompareExt>;
    { Every listed path, left then right, for the run history. }
    AllFiles: TStringList;
    constructor Create;
    destructor Destroy; override;
    function Identical: Boolean;
  end;

  TFolderCompareProgress = reference to procedure(AListed: Integer);

{ True when ARoots has exactly two existing folders and nothing else. }
function FolderCompareRootsOk(ARoots: TStrings; out ALeft, ARight: string;
  out AWhyKey: string): Boolean;

{ False only when cancelled. AWhyKey is a translation key when the roots are wrong. }
function AgentFolderCompare(ARoots: TStrings; const APrefs: TAgentPrefs;
  ACancel: PInteger; AResult: TFolderCompareResult;
  AOnProgress: TFolderCompareProgress; out AWhyKey: string): Boolean;

function FolderCompareRelPath(const ARoot, AFile: string): string;

implementation

uses
  uAgentTools, uAgentDiscovery, uAgentHubModel, Generics.Defaults;

type
  TCompareDiscoverBridge = class
  public
    Base: Integer;
    OnProgress: TFolderCompareProgress;
    procedure Progress(AListed: Integer);
  end;

procedure TCompareDiscoverBridge.Progress(AListed: Integer);
begin
  if Assigned(OnProgress) then
    OnProgress(Base + AListed);
end;

function RootPathOf(ARoots: TStrings; AIndex: Integer): string;
begin
  Result := '';
  if (ARoots = nil) or (AIndex < 0) or (AIndex >= ARoots.Count) then Exit;
  if ARoots.Objects[AIndex] is TAgentRoot then
    Result := TAgentRoot(ARoots.Objects[AIndex]).Path
  else if Copy(ARoots[AIndex], 1, 2) = 'D|' then
    Result := Copy(ARoots[AIndex], 3, MaxInt)
  else if Copy(ARoots[AIndex], 1, 2) = 'F|' then
    Result := Copy(ARoots[AIndex], 3, MaxInt)
  else
    Result := ARoots[AIndex];
  Result := ExcludeTrailingPathDelimiter(Trim(Result));
end;

function RootIsFolder(ARoots: TStrings; AIndex: Integer): Boolean;
var
  P: string;
begin
  Result := False;
  if (ARoots = nil) or (AIndex < 0) or (AIndex >= ARoots.Count) then Exit;
  if ARoots.Objects[AIndex] is TAgentRoot then
    Exit(TAgentRoot(ARoots.Objects[AIndex]).Kind = arkFolder);
  if Copy(ARoots[AIndex], 1, 2) = 'F|' then Exit;
  P := RootPathOf(ARoots, AIndex);
  Result := (P <> '') and DirectoryExists(P);
end;

function FileByteSize(const APath: string): Int64;
var
  SR: TSearchRec;
begin
  Result := 0;
  if FindFirst(APath, faAnyFile, SR) = 0 then
  try
    Result := SR.Size;
  finally
    FindClose(SR);
  end;
end;

function FolderCompareRelPath(const ARoot, AFile: string): string;
var
  Root, FileN: string;
begin
  Root := IncludeTrailingPathDelimiter(ExpandFileName(Trim(ARoot)));
  FileN := ExpandFileName(Trim(AFile));
  if (Length(FileN) >= Length(Root)) and
     SameText(Copy(FileN, 1, Length(Root)), Root) then
    Result := Copy(FileN, Length(Root) + 1, MaxInt)
  else
    Result := ExtractFileName(FileN);
  Result := StringReplace(Result, '/', '\', [rfReplaceAll]);
end;

function FolderCompareRootsOk(ARoots: TStrings; out ALeft, ARight: string;
  out AWhyKey: string): Boolean;
begin
  ALeft := '';
  ARight := '';
  AWhyKey := '';
  Result := False;
  if (ARoots = nil) or (ARoots.Count <> 2) then
  begin
    AWhyKey := 'Hub.Compare.NeedTwo';
    Exit;
  end;
  if not RootIsFolder(ARoots, 0) or not RootIsFolder(ARoots, 1) then
  begin
    AWhyKey := 'Hub.Compare.NeedFolders';
    Exit;
  end;
  ALeft := RootPathOf(ARoots, 0);
  ARight := RootPathOf(ARoots, 1);
  if (ALeft = '') or (ARight = '') or not DirectoryExists(ALeft) or
     not DirectoryExists(ARight) then
  begin
    AWhyKey := 'Hub.Compare.NeedFolders';
    Exit;
  end;
  Result := True;
end;

constructor TFolderCompareResult.Create;
begin
  inherited Create;
  OnlyLeft := TObjectList<TFolderCompareFile>.Create(True);
  OnlyRight := TObjectList<TFolderCompareFile>.Create(True);
  DiffSize := TObjectList<TFolderCompareFile>.Create(True);
  Exts := TObjectList<TFolderCompareExt>.Create(True);
  AllFiles := TStringList.Create;
end;

destructor TFolderCompareResult.Destroy;
begin
  OnlyLeft.Free;
  OnlyRight.Free;
  DiffSize.Free;
  Exts.Free;
  AllFiles.Free;
  inherited;
end;

function TFolderCompareResult.Identical: Boolean;
begin
  Result := (OnlyLeft.Count = 0) and (OnlyRight.Count = 0) and (DiffSize.Count = 0) and
    not LeftTruncated and not RightTruncated;
end;

function AgentFolderCompare(ARoots: TStrings; const APrefs: TAgentPrefs;
  ACancel: PInteger; AResult: TFolderCompareResult;
  AOnProgress: TFolderCompareProgress; out AWhyKey: string): Boolean;
var
  LeftRoot, RightRoot: string;
  LeftDisc, RightDisc: THubDiscovery;
  LeftRoots, RightRoots: TStringList;
  LeftMap: TDictionary<string, TFolderCompareFile>;
  ExtMap: TDictionary<string, TFolderCompareExt>;
  I: Integer;
  Rel, Key: string;
  Item: TFolderCompareFile;
  ES: TFolderCompareExt;
  Sz: Int64;
  Listed: Integer;
  Moved: Boolean;
  Bridge: TCompareDiscoverBridge;
  PairFile: TPair<string, TFolderCompareFile>;
  PairExt: TPair<string, TFolderCompareExt>;

  function Stopped: Boolean;
  begin
    Result := Assigned(ACancel) and (ACancel^ <> 0);
  end;

  procedure Note(AListed: Integer);
  begin
    if Assigned(AOnProgress) then
      AOnProgress(AListed);
  end;

  function NormExt(const APath: string): string;
  begin
    Result := LowerCase(ExtractFileExt(APath));
    if Result = '' then
      Result := '(none)';
  end;

  procedure TouchExt(const AExt: string; ALeft: Boolean; ABytes: Int64);
  begin
    if not ExtMap.TryGetValue(AExt, ES) then
    begin
      ES := TFolderCompareExt.Create;
      ES.Ext := AExt;
      ExtMap.Add(AExt, ES);
    end;
    if ALeft then
    begin
      Inc(ES.LeftCount);
      Inc(ES.LeftBytes, ABytes);
    end
    else
    begin
      Inc(ES.RightCount);
      Inc(ES.RightBytes, ABytes);
    end;
  end;

  function NewItem(const ARel: string): TFolderCompareFile;
  begin
    Result := TFolderCompareFile.Create;
    Result.RelPath := ARel;
    Result.LeftBytes := -1;
    Result.RightBytes := -1;
  end;

  procedure SortFiles(AList: TObjectList<TFolderCompareFile>);
  begin
    AList.Sort(
      TComparer<TFolderCompareFile>.Construct(
        function(const L, R: TFolderCompareFile): Integer
        begin
          Result := CompareText(L.RelPath, R.RelPath);
        end));
  end;

  procedure SortExts;
  var
    List: TList<TFolderCompareExt>;
    J: Integer;
    PairExt: TPair<string, TFolderCompareExt>;
  begin
    List := TList<TFolderCompareExt>.Create;
    try
      for PairExt in ExtMap do
        List.Add(PairExt.Value);
      ExtMap.Clear;
      List.Sort(
        TComparer<TFolderCompareExt>.Construct(
          function(const L, R: TFolderCompareExt): Integer
          begin
            Result := (R.LeftCount + R.RightCount) - (L.LeftCount + L.RightCount);
            if Result = 0 then
              Result := CompareText(L.Ext, R.Ext);
          end));
      for J := 0 to List.Count - 1 do
        AResult.Exts.Add(List[J]);
    finally
      List.Free;
    end;
  end;

begin
  Result := False;
  Moved := False;
  AWhyKey := '';
  if AResult = nil then Exit;
  AResult.LeftRoot := '';
  AResult.RightRoot := '';
  AResult.LeftFiles := 0;
  AResult.RightFiles := 0;
  AResult.LeftBytes := 0;
  AResult.RightBytes := 0;
  AResult.LeftTruncated := False;
  AResult.RightTruncated := False;
  AResult.SameSize := 0;
  AResult.OnlyLeft.Clear;
  AResult.OnlyRight.Clear;
  AResult.DiffSize.Clear;
  AResult.Exts.Clear;
  AResult.AllFiles.Clear;

  if not FolderCompareRootsOk(ARoots, LeftRoot, RightRoot, AWhyKey) then
    Exit;

  AResult.LeftRoot := LeftRoot;
  AResult.RightRoot := RightRoot;
  LeftDisc := THubDiscovery.Create;
  RightDisc := THubDiscovery.Create;
  LeftRoots := TStringList.Create;
  RightRoots := TStringList.Create;
  LeftMap := TDictionary<string, TFolderCompareFile>.Create;
  ExtMap := TDictionary<string, TFolderCompareExt>.Create;
  Bridge := TCompareDiscoverBridge.Create;
  try
    Bridge.OnProgress := AOnProgress;
    LeftRoots.Add(LeftRoot);
    RightRoots.Add(RightRoot);
    Note(0);
    Bridge.Base := 0;
    if not AgentHubDiscover(LeftRoots, APrefs, LeftDisc, ACancel, Bridge.Progress, True) then
      Exit;
    if Stopped then Exit;
    Listed := LeftDisc.Files.Count;
    Bridge.Base := Listed;
    if not AgentHubDiscover(RightRoots, APrefs, RightDisc, ACancel, Bridge.Progress, True) then
      Exit;
    if Stopped then Exit;

    AResult.LeftFiles := LeftDisc.Files.Count;
    AResult.RightFiles := RightDisc.Files.Count;
    AResult.LeftBytes := LeftDisc.TotalBytes;
    AResult.RightBytes := RightDisc.TotalBytes;
    AResult.LeftTruncated := LeftDisc.Truncated;
    AResult.RightTruncated := RightDisc.Truncated;

    for I := 0 to LeftDisc.Files.Count - 1 do
    begin
      if Stopped then Exit;
      Rel := FolderCompareRelPath(LeftRoot, LeftDisc.Files[I]);
      Key := AnsiLowerCase(Rel);
      if LeftMap.ContainsKey(Key) then Continue;
      Sz := FileByteSize(LeftDisc.Files[I]);
      Item := NewItem(Rel);
      Item.LeftPath := LeftDisc.Files[I];
      Item.LeftBytes := Sz;
      LeftMap.Add(Key, Item);
      AResult.AllFiles.Add(LeftDisc.Files[I]);
      TouchExt(NormExt(LeftDisc.Files[I]), True, Sz);
    end;

    for I := 0 to RightDisc.Files.Count - 1 do
    begin
      if Stopped then Exit;
      Rel := FolderCompareRelPath(RightRoot, RightDisc.Files[I]);
      Key := AnsiLowerCase(Rel);
      Sz := FileByteSize(RightDisc.Files[I]);
      AResult.AllFiles.Add(RightDisc.Files[I]);
      TouchExt(NormExt(RightDisc.Files[I]), False, Sz);
      if LeftMap.TryGetValue(Key, Item) then
      begin
        Item.RightPath := RightDisc.Files[I];
        Item.RightBytes := Sz;
        if Item.LeftBytes = Sz then
        begin
          Item.Kind := fcSameSize;
          Inc(AResult.SameSize);
          LeftMap.Remove(Key);
          Item.Free;
        end
        else
        begin
          Item.Kind := fcDiffSize;
          AResult.DiffSize.Add(Item);
          LeftMap.Remove(Key);
        end;
      end
      else
      begin
        Item := NewItem(Rel);
        Item.RightPath := RightDisc.Files[I];
        Item.RightBytes := Sz;
        Item.Kind := fcOnlyRight;
        AResult.OnlyRight.Add(Item);
      end;
    end;

    for PairFile in LeftMap do
    begin
      PairFile.Value.Kind := fcOnlyLeft;
      AResult.OnlyLeft.Add(PairFile.Value);
    end;
    LeftMap.Clear;
    Moved := True;

    SortFiles(AResult.OnlyLeft);
    SortFiles(AResult.OnlyRight);
    SortFiles(AResult.DiffSize);
    SortExts;
    Result := not Stopped;
  finally
    if not Moved then
    begin
      for PairFile in LeftMap do
        PairFile.Value.Free;
      for PairExt in ExtMap do
        PairExt.Value.Free;
    end;
    Bridge.Free;
    ExtMap.Free;
    LeftMap.Free;
    RightRoots.Free;
    LeftRoots.Free;
    RightDisc.Free;
    LeftDisc.Free;
  end;
end;

end.
