unit uPathEdit;

{ Campo de caminho com autocompletar de arquivos e pastas, o mesmo do Windows e do WinMerge. Quem
  procura os nomes e' o Windows, em outra thread: pasta grande ou rede lenta nao trava a digitacao. }

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.ActiveX, System.Classes, Vcl.Controls, Vcl.StdCtrls;

const
  WM_PATH_ENTER = WM_APP + 731;
  { Tempo para o Windows comecar a procura depois de digitar, e para abrir a lista depois dela. }
  PATH_SEARCH_MS = 1000;

type
  { IAutoCompleteDropDown }
  IPathDropDown = interface(IUnknown)
    ['{3CD141F4-3C6A-11D2-BCAA-00C04FD929DB}']
    function GetDropDownStatus(out AFlags: DWORD; AText: PPWideChar): HRESULT; stdcall;
    function ResetEnumerator: HRESULT; stdcall;
  end;

  { A procura de nomes esta' em andamento, por mais que a rede demore? }
  IPathSearch = interface(IUnknown)
    ['{6B0E1B52-7C0B-4B0E-9B43-2C1B6D0E8F17}']
    { ATick: a hora em que acabou a ultima etapa; 0 = nenhuma ainda. }
    function Running(out ATick: UInt64): Boolean;
  end;

  { O nome continua TEdit: o skin escolhe os controles pelo nome da classe. }
  TEdit = class(Vcl.StdCtrls.TEdit)
  private
    FAuto: IUnknown;
    FSearch: IPathSearch;
    FListKey: Word;
    { Hora da ultima letra ainda sem lista; 0 = nenhuma. }
    FTypedAt: UInt64;
    FOnEnterKey: TNotifyEvent;
    function Searching: Boolean;
    procedure CNKeyDown(var Msg: TWMKeyDown); message CN_KEYDOWN;
    procedure WMKeyDown(var Msg: TWMKeyDown); message WM_KEYDOWN;
    procedure WMEnterKey(var Msg: TMessage); message WM_PATH_ENTER;
  protected
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure KeyPress(var Key: Char); override;
  public
    class var
      { So' para os testes: abrir uma pasta demora isto, como em uma rede lenta. }
      SlowMs: Integer;
    { A lista de sugestoes esta' aberta. }
    function ListOpen: Boolean;
    property Auto: IUnknown read FAuto;
    { No lugar de OnKeyPress: o autocompletar do Windows engole o Enter. }
    property OnEnterKey: TNotifyEvent read FOnEnterKey write FOnEnterKey;
  end;

implementation

uses
  System.SysUtils, System.Win.ComObj;

const
  CLSID_AutoComplete: TGUID = '{00BB2763-6A77-11D0-A535-00C04FD7D062}';
  CLSID_ACListISF: TGUID = '{03C036F1-A186-11D0-824A-00AA005B4383}';
  ACO_AUTOSUGGEST = 1;
  ACO_UPDOWNKEYDROPSLIST = $20;
  ACLO_MYCOMPUTER = 4;
  ACLO_FILESYSONLY = $10;
  ACDD_VISIBLE = 1;

type
  IAutoComplete2 = interface(IUnknown)
    ['{EAC04BC0-3791-11D2-BB95-0060977B464C}']
    function Init(AEdit: HWND; const AList: IUnknown; AKey, AQuick: PWideChar): HRESULT; stdcall;
    function Enable(AOn: BOOL): HRESULT; stdcall;
    function SetOptions(AFlags: DWORD): HRESULT; stdcall;
    function GetOptions(out AFlags: DWORD): HRESULT; stdcall;
  end;

  IACList2 = interface(IUnknown)
    ['{470141A0-5186-11D2-BBB6-0060977B464C}']
    function Expand(AText: PWideChar): HRESULT; stdcall;
    function SetOptions(AFlags: DWORD): HRESULT; stdcall;
    function GetOptions(out AFlags: DWORD): HRESULT; stdcall;
  end;

type
  { Entre o Windows e a lista de nomes: repassa tudo e anota quando ha' uma leitura em andamento.
    O Windows chama de outra thread, e pode terminar depois de o campo fechar: nada aqui usa o
    campo. }
  TPathNames = class(TInterfacedObject, IEnumString, IACList2, IPathSearch)
  private
    FNames: IEnumString;
    FList: IACList2;
    FCalls: Integer;
    FEnded: UInt64;
    procedure Enter;
    procedure Leave;
  public
    constructor Create(const ANames: IEnumString; const AList: IACList2);
    { IEnumString }
    function Next(celt: Longint; out elt; pceltFetched: PLongint): HRESULT; stdcall;
    function Skip(celt: Longint): HRESULT; stdcall;
    function Reset: HRESULT; stdcall;
    function Clone(out enm: IEnumString): HRESULT; stdcall;
    { IACList2 }
    function Expand(AText: PWideChar): HRESULT; stdcall;
    function SetOptions(AFlags: DWORD): HRESULT; stdcall;
    function GetOptions(out AFlags: DWORD): HRESULT; stdcall;
    { IUnknown }
    function QueryInterface(const IID: TGUID; out Obj): HRESULT; stdcall;
    { IPathSearch }
    function Running(out ATick: UInt64): Boolean;
  end;

const
  { Expand vem de IACList; o Windows pede por ele. }
  IID_IACList: TGUID = '{77A130B0-94FD-11D0-A544-00C04FD7D062}';

constructor TPathNames.Create(const ANames: IEnumString; const AList: IACList2);
begin
  inherited Create;
  FNames := ANames;
  FList := AList;
end;

function TPathNames.QueryInterface(const IID: TGUID; out Obj): HRESULT;
begin
  if IsEqualGUID(IID, IID_IACList) then
    Result := inherited QueryInterface(IACList2, Obj)
  else
    Result := inherited QueryInterface(IID, Obj);
end;

procedure TPathNames.Enter;
begin
  AtomicIncrement(FCalls);
end;

procedure TPathNames.Leave;
begin
  AtomicExchange(FEnded, GetTickCount64);
  AtomicDecrement(FCalls);
end;

function TPathNames.Running(out ATick: UInt64): Boolean;
begin
  Result := AtomicCmpExchange(FCalls, 0, 0) > 0;
  ATick := AtomicCmpExchange(FEnded, 0, 0);
end;

function TPathNames.Next(celt: Longint; out elt; pceltFetched: PLongint): HRESULT;
begin
  Enter;
  Result := FNames.Next(celt, elt, pceltFetched);
  Leave;
end;

function TPathNames.Skip(celt: Longint): HRESULT;
begin
  Enter;
  Result := FNames.Skip(celt);
  Leave;
end;

function TPathNames.Reset: HRESULT;
begin
  Enter;
  Result := FNames.Reset;
  Leave;
end;

function TPathNames.Clone(out enm: IEnumString): HRESULT;
begin
  Result := FNames.Clone(enm);
end;

function TPathNames.Expand(AText: PWideChar): HRESULT;
begin
  Enter;
  if TEdit.SlowMs > 0 then Sleep(TEdit.SlowMs);
  Result := FList.Expand(AText);
  Leave;
end;

function TPathNames.SetOptions(AFlags: DWORD): HRESULT;
begin
  Result := FList.SetOptions(AFlags);
end;

function TPathNames.GetOptions(out AFlags: DWORD): HRESULT;
begin
  Result := FList.GetOptions(AFlags);
end;

{ A janela e' refeita quando o skin ou a escala mudam: ligar de novo a cada vez. }
procedure TEdit.CreateWnd;
var
  A: IAutoComplete2;
  L: IUnknown;
  L2: IACList2;
  N: IEnumString;
begin
  inherited;
  FAuto := nil;
  FSearch := nil;
  if csDesigning in ComponentState then Exit;
  { Sem o componente do Windows, o campo continua como um campo comum. }
  if Failed(CoCreateInstance(CLSID_AutoComplete, nil, CLSCTX_INPROC_SERVER, IAutoComplete2, A)) then Exit;
  if Failed(CoCreateInstance(CLSID_ACListISF, nil, CLSCTX_INPROC_SERVER, IUnknown, L)) then Exit;
  if Supports(L, IACList2, L2) then
  begin
    L2.SetOptions(ACLO_MYCOMPUTER or ACLO_FILESYSONLY);
    if Supports(L, IEnumString, N) then
    begin
      { O Windows solta a lista na thread dele. }
      IsMultiThread := True;
      FSearch := TPathNames.Create(N, L2);
      L := FSearch;
    end;
  end;
  if Failed(A.Init(Handle, L, nil, nil)) then Exit;
  A.SetOptions(ACO_AUTOSUGGEST or ACO_UPDOWNKEYDROPSLIST);
  FAuto := A;
end;

procedure TEdit.DestroyWnd;
begin
  FAuto := nil;
  FSearch := nil;
  inherited;
end;

{ Com a lista aberta as teclas sao dela, e nao dos atalhos do programa. }
procedure TEdit.CNKeyDown(var Msg: TWMKeyDown);
begin
  FListKey := 0;
  if Msg.CharCode = VK_RETURN then
  begin
    { Com a lista aberta, primeiro ela poe no campo o item escolhido. }
    Msg.Result := Ord(not ListOpen);
    PostMessage(Handle, WM_PATH_ENTER, 0, 0);
  end
  else if (Msg.CharCode <> VK_TAB) and (ListOpen or ((Msg.CharCode = VK_ESCAPE) and Searching)) then
  begin
    FListKey := Msg.CharCode;
    Msg.Result := 0;
  end
  else
    inherited;
  if (Msg.CharCode = VK_RETURN) or (Msg.CharCode = VK_ESCAPE) then FTypedAt := 0;
end;

{ A lista pode estar para abrir: Esc desiste dela, e nao fecha a aba. }
function TEdit.Searching: Boolean;
var
  Ended: UInt64;
begin
  Result := Assigned(FAuto) and (FTypedAt <> 0);
  if not Result or (GetTickCount64 - FTypedAt < PATH_SEARCH_MS) then Exit;
  Result := Assigned(FSearch) and (FSearch.Running(Ended) or
    ((Ended > FTypedAt) and (GetTickCount64 - Ended < PATH_SEARCH_MS)));
end;

procedure TEdit.WMEnterKey(var Msg: TMessage);
begin
  if Assigned(FOnEnterKey) then FOnEnterKey(Self);
end;

procedure TEdit.KeyPress(var Key: Char);
begin
  if Key = #13 then Key := #0;
  { #8 apaga; #22 = Ctrl+V. }
  if (Key >= ' ') or (Key = #8) or (Key = #22) then FTypedAt := GetTickCount64;
  inherited;
end;

procedure TEdit.WMKeyDown(var Msg: TWMKeyDown);
begin
  { Esc fecha a lista; so' o proximo fecha a aba. }
  if (Msg.CharCode = VK_ESCAPE) and (FListKey = VK_ESCAPE) then
  begin
    FListKey := 0;
    Msg.Result := 0;
  end
  else
    inherited;
end;

function TEdit.ListOpen: Boolean;
var
  D: IPathDropDown;
  F: DWORD;
begin
  Result := Supports(FAuto, IPathDropDown, D) and Succeeded(D.GetDropDownStatus(F, nil)) and
    (F and ACDD_VISIBLE <> 0);
end;

end.
