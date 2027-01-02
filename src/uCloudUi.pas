unit uCloudUi;

{ Arquivos "somente online" (uCloudFiles): a pergunta antes de baixar, o download com progresso e Cancelar,
  e os textos nos 30 idiomas (uI18nCloud). So' na thread da interface.

  Quem le um arquivo chama CloudReady antes; quem varre pastas chama CloudPrepareRoots antes de comecar. }

interface

uses
  System.Classes, uAgentPrefs, uCloudFiles;

{ True: o conteudo esta' neste computador e a leitura pode comecar. False: o usuario desistiu ou o download
  falhou (ja' avisado). Nao faz nada com arquivos comuns. Caminho vazio ou inexistente nao impede. }
function CloudReady(const APaths: array of string): Boolean;

{ Ha' arquivos "somente online" em uma lista: baixar, seguir sem eles ou desistir (False).
  Os recusados nao voltam a ser perguntados nesta sessao, se nao aparecer nenhum novo, salvo AAskAgain. }
function CloudOffer(const AItems: TCloudItems; AAskAgain: Boolean = False): Boolean;

{ Procura nas pastas e arquivos escolhidos (itens de AgentExpandRoots) e chama CloudOffer. }
function CloudPrepareRoots(ARoots: TStrings; const APrefs: TAgentPrefs): Boolean;

var
  { Testes: responde no lugar das perguntas. AMany: pergunta sobre varios arquivos. }
  CloudTestAnswer: function(const AText: string; AMany: Boolean): Integer = nil;

implementation

uses
  System.SysUtils, System.UITypes, System.Math, System.StrUtils, Vcl.Forms, Vcl.Controls, Vcl.Dialogs, uI18n, uFastFileMsgDlg, uDiskSpaceCheck, uAsyncWork,
  uFileFormatConvert, uUserPrefs, uAppErrors, uAppLog, uAgentTools, UnConsts;

const
  LOG_AREA = 'Cloud';
  { Abaixo disto baixa sem perguntar: demora menos do que responder. }
  ASK_BYTES = 10 * 1024 * 1024;

var
  GBusy: Boolean;
  GDeclined: TStringList;

function ListText(const AItems: TCloudItems): string;
const
  SHOWN = 5;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to Min(SHOWN, Length(AItems)) - 1 do
    Result := Result + #13#10 + ExtractFileName(AItems[I].Path) + ' (' + FormatByteSize(AItems[I].Size) + ')';
  if Length(AItems) > SHOWN then
    Result := Result + Format(#13#10'... (%d, %s)', [Length(AItems), FormatByteSize(CloudTotal(AItems))]);
end;

function Ask(const AText: string; AMany: Boolean; var AAlways: Boolean): Integer;
begin
  if Assigned(CloudTestAnswer) then Exit(CloudTestAnswer(AText, AMany));
  if AMany then
    Result := FastFileMsgDlg(AText, fmkConfirm, [mbYes, mbNo, mbCancel], TrText('Cloud.Title'), mbNo)
  else if FastFileMsgYesNoCheck(AText, TrText('Cloud.Title'), TrText('Cloud.Always'), AAlways) then
    Result := mrYes
  else
    Result := mrNo;
end;

{ Onde o conteudo vai ficar: na propria pasta; no Google Drive, no cache dele, na pasta do usuario. }
function SpaceOk(const AItems: TCloudItems): Boolean;
var
  I: TCloudItem;
  Here, Cache: Int64;
  Path: string;
begin
  Here := 0;
  Cache := 0;
  Path := '';
  for I in AItems do
    if I.State = csMaybe then
      Inc(Cache, I.Size)
    else
    begin
      Inc(Here, I.Size);
      Path := I.Path;
    end;
  Result := True;
  if Here > 0 then Result := ConfirmDiskSpaceForPaths(TrText('Cloud.Loading'), Path, Here);
  if Result and (Cache > 0) then
    Result := ConfirmDiskSpaceForPaths(TrText('Cloud.Loading'),
      IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')), Cache);
end;

function Fetch(const AItems: TCloudItems): Boolean;
var
  Text: string;
begin
  Result := False;
  if not SpaceOk(AItems) then Exit;
  Text := Format('%d, %s', [Length(AItems), FormatByteSize(CloudTotal(AItems))]);
  TAppLog.Add(LOG_AREA, 'Download: ' + Text);
  try
    RunUiWork(TrText('Cloud.Loading'),
      procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
      begin
        CloudFetch(AItems, AProgress, ACancel);
      end);
    Result := True;
    TAppLog.Add(LOG_AREA, 'Download: ok');
  except
    on EAbort do TAppLog.Add(LOG_AREA, 'Download: cancelled', allWarn);
    { RunUiWork ja' registrou o detalhe. }
    on E: Exception do
      if Assigned(CloudTestAnswer) then CloudTestAnswer(E.Message, False)
      else FastFileMsgError(E.Message, TrText('Cloud.Title'));
  end;
end;

function CloudReady(const APaths: array of string): Boolean;
var
  Items: TCloudItems;
  Item: TCloudItem;
  P, Text: string;
  Always, Online: Boolean;
  V: TUserPrefValues;
begin
  Result := True;
  Items := nil;
  Online := False;
  for P in APaths do
  begin
    if Trim(P) = '' then Continue;
    Item := CloudItemOf(Trim(P));
    if Item.State = csLocal then Continue;
    Online := Online or (Item.State = csOnline);
    Items := Items + [Item];
  end;
  if Items = nil then Exit;
  { A pergunta e o download deixam a fila andar: um segundo pedido no meio do primeiro nao vale. }
  if GBusy then Exit(False);
  GBusy := True;
  try
    if (CloudTotal(Items) >= ASK_BYTES) and PrefAskCloudDownload then
    begin
      if Online then Text := TrText('Cloud.AskOnline: %s') else Text := TrText('Cloud.AskMaybe: %s');
      Always := False;
      if Ask(Format(Text, [ListText(Items)]), False, Always) <> mrYes then
      begin
        TAppLog.Add(LOG_AREA, 'Download: declined');
        Exit(False);
      end;
      if Always then
      begin
        V := GetUserPrefValues;
        V.AskCloudDownload := False;
        SetUserPrefValues(V);
        SaveUserPrefs(ExtractFilePath(ParamStr(0)) + ASKIN_INI);
      end;
    end;
    Result := Fetch(Items);
  finally
    GBusy := False;
  end;
end;

function CloudOffer(const AItems: TCloudItems; AAskAgain: Boolean): Boolean;
var
  I: TCloudItem;
  News, Always: Boolean;
begin
  Result := True;
  if AItems = nil then Exit;
  if GBusy then Exit(False);
  News := AAskAgain;
  for I in AItems do News := News or (GDeclined.IndexOf(I.Path) < 0);
  if not News then Exit;
  GBusy := True;
  try
    Always := False;
    case Ask(Format(TrText('Cloud.AskMany: %s %s'), [IntToStr(Length(AItems)), FormatByteSize(CloudTotal(AItems))]),
      True, Always) of
      mrYes: Result := Fetch(AItems);
      mrNo:
        begin
          for I in AItems do GDeclined.Add(I.Path);
          TAppLog.Add(LOG_AREA, Format('Skipped, online only: %d, %s', [Length(AItems),
            FormatByteSize(CloudTotal(AItems))]), allWarn);
        end;
    else
      Result := False;
    end;
  finally
    GBusy := False;
  end;
end;

type
  TScanStop = class
  public
    Cancel: TConvertCancel;
    procedure Tick(AListed: Integer; var ACancel: Boolean);
  end;

procedure TScanStop.Tick(AListed: Integer; var ACancel: Boolean);
begin
  if Assigned(Cancel) and Cancel() then ACancel := True;
end;

function CloudPrepareRoots(ARoots: TStrings; const APrefs: TAgentPrefs): Boolean;
var
  Online: TStringList;
  Items: TCloudItems;
  I, K: Integer;
  Path: string;
begin
  Result := True;
  if (ARoots = nil) or (ARoots.Count = 0) then Exit;
  Items := nil;
  Online := TStringList.Create;
  try
    try
      RunUiWork(TrText('Searching...'),
        procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
        var
          Files: TStringList;
          Stop: TScanStop;
          J: Integer;
        begin
          Files := TStringList.Create;
          Stop := TScanStop.Create;
          try
            Stop.Cancel := ACancel;
            AgentExpandRoots(ARoots, APrefs, Files, Stop.Tick, False, Online);
            if ACancel() then Abort;
            SetLength(Items, Online.Count);
            for J := 0 to Online.Count - 1 do Items[J] := CloudItemOf(Online[J]);
          finally
            Stop.Free;
            Files.Free;
          end;
        end);
    except
      on EAbort do Exit(False);
      { A busca em si vai encontrar e mostrar o mesmo erro. }
      on E: Exception do Exit(True);
    end;
  finally
    Online.Free;
  end;
  { Arquivo escolhido um a um: pergunta toda vez. }
  for I := 0 to ARoots.Count - 1 do
  begin
    Path := ARoots[I];
    if ARoots.Objects[I] is TAgentRoot then Path := TAgentRoot(ARoots.Objects[I]).Path
    else if StartsStr('F|', Path) then Delete(Path, 1, 2)
    else Continue;
    K := GDeclined.IndexOf(ExpandFileName(Path));
    if K >= 0 then GDeclined.Delete(K);
  end;
  Result := CloudOffer(Items);
end;

initialization
  GDeclined := TStringList.Create;
  GDeclined.Sorted := True;
  GDeclined.Duplicates := dupIgnore;

finalization
  GDeclined.Free;

end.
