unit uToolbarOrder;

{ Ordem e visibilidade dos botoes de uma barra, por identificador. Sem interface: a barra
  principal usa por meio de uMainToolbar. }

interface

uses
  System.SysUtils, System.Classes;

type
  TToolbarOrder = class
  private
    FDefaults, FItems, FHidden: TStringList;
    function GetCount: Integer;
    function GetItem(AIndex: Integer): string;
    procedure AddMissing;
  public
    constructor Create(const ADefaults: array of string);
    destructor Destroy; override;
    { Textos com ids separados por ';'. Ids desconhecidos ou repetidos sao ignorados; um botao
      que ainda nao existia quando a ordem foi gravada entra ao lado do vizinho padrao. }
    procedure Load(const AOrder, AHidden: string);
    procedure Reset;
    { Vazio = ordem padrao / nenhum oculto. }
    function OrderText: string;
    function HiddenText: string;
    function IsDefault: Boolean;
    function IsHidden(const AId: string): Boolean;
    function VisibleCount: Integer;
    function VisibleId(AIndex: Integer): string;
    function VisibleIndexOf(const AId: string): Integer;
    { False: nada mudou. O ultimo botao visivel nao pode ser oculto. }
    function SetHidden(const AId: string; AHide: Boolean): Boolean;
    { AIndex: posicao de insercao entre os visiveis, contando o proprio botao
      (0 = antes do primeiro; VisibleCount = depois do ultimo). }
    function MoveTo(const AId: string; AIndex: Integer): Boolean;
    function WouldMove(const AId: string; AIndex: Integer): Boolean;
    property Count: Integer read GetCount;
    property Items[AIndex: Integer]: string read GetItem; default;
  end;

implementation

function NewList: TStringList;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := False;
  Result.Delimiter := ';';
  Result.StrictDelimiter := True;
end;

constructor TToolbarOrder.Create(const ADefaults: array of string);
var
  I: Integer;
begin
  inherited Create;
  FDefaults := NewList;
  FItems := NewList;
  FHidden := NewList;
  for I := Low(ADefaults) to High(ADefaults) do
    FDefaults.Add(ADefaults[I]);
  FItems.Assign(FDefaults);
end;

destructor TToolbarOrder.Destroy;
begin
  FHidden.Free;
  FItems.Free;
  FDefaults.Free;
  inherited;
end;

function TToolbarOrder.GetCount: Integer;
begin
  Result := FItems.Count;
end;

function TToolbarOrder.GetItem(AIndex: Integer): string;
begin
  Result := FItems[AIndex];
end;

procedure TToolbarOrder.AddMissing;
var
  I: Integer;
begin
  { Em ordem: o vizinho anterior de cada um ja' esta' na lista. }
  for I := 0 to FDefaults.Count - 1 do
    if FItems.IndexOf(FDefaults[I]) < 0 then
      if I = 0 then
        FItems.Insert(0, FDefaults[I])
      else
        FItems.Insert(FItems.IndexOf(FDefaults[I - 1]) + 1, FDefaults[I]);
end;

procedure TToolbarOrder.Load(const AOrder, AHidden: string);

  procedure Fill(ADest: TStringList; const AText: string);
  var
    Src: TStringList;
    I, D: Integer;
  begin
    ADest.Clear;
    Src := NewList;
    try
      Src.DelimitedText := AText;
      for I := 0 to Src.Count - 1 do
      begin
        D := FDefaults.IndexOf(Trim(Src[I]));
        if (D >= 0) and (ADest.IndexOf(FDefaults[D]) < 0) then
          ADest.Add(FDefaults[D]);
      end;
    finally
      Src.Free;
    end;
  end;

begin
  Fill(FItems, AOrder);
  AddMissing;
  Fill(FHidden, AHidden);
  if VisibleCount = 0 then
    FHidden.Clear;
end;

procedure TToolbarOrder.Reset;
begin
  FItems.Assign(FDefaults);
  FHidden.Clear;
end;

function TToolbarOrder.OrderText: string;
begin
  if FItems.Text = FDefaults.Text then
    Result := ''
  else
    Result := FItems.DelimitedText;
end;

function TToolbarOrder.HiddenText: string;
begin
  Result := FHidden.DelimitedText;
end;

function TToolbarOrder.IsDefault: Boolean;
begin
  Result := (FHidden.Count = 0) and (OrderText = '');
end;

function TToolbarOrder.IsHidden(const AId: string): Boolean;
begin
  Result := FHidden.IndexOf(AId) >= 0;
end;

function TToolbarOrder.VisibleCount: Integer;
begin
  Result := FItems.Count - FHidden.Count;
end;

function TToolbarOrder.VisibleId(AIndex: Integer): string;
var
  I: Integer;
begin
  Result := '';
  if AIndex < 0 then Exit;
  for I := 0 to FItems.Count - 1 do
    if not IsHidden(FItems[I]) then
    begin
      if AIndex = 0 then Exit(FItems[I]);
      Dec(AIndex);
    end;
end;

function TToolbarOrder.VisibleIndexOf(const AId: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  if IsHidden(AId) or (FItems.IndexOf(AId) < 0) then Exit;
  for I := 0 to FItems.IndexOf(AId) do
    if not IsHidden(FItems[I]) then
      Inc(Result);
end;

function TToolbarOrder.SetHidden(const AId: string; AHide: Boolean): Boolean;
var
  I: Integer;
begin
  Result := False;
  I := FItems.IndexOf(AId);
  if (I < 0) or (IsHidden(AId) = AHide) then Exit;
  if AHide then
  begin
    if VisibleCount <= 1 then Exit;
    FHidden.Add(FItems[I]);
  end
  else
    FHidden.Delete(FHidden.IndexOf(AId));
  Result := True;
end;

function TToolbarOrder.WouldMove(const AId: string; AIndex: Integer): Boolean;
var
  Cur: Integer;
begin
  Cur := VisibleIndexOf(AId);
  Result := (Cur >= 0) and (AIndex >= 0) and (AIndex <= VisibleCount) and
    (AIndex <> Cur) and (AIndex <> Cur + 1);
end;

function TToolbarOrder.MoveTo(const AId: string; AIndex: Integer): Boolean;
var
  Id, Anchor: string;
  After: Boolean;
  P: Integer;
begin
  Result := WouldMove(AId, AIndex);
  if not Result then Exit;
  After := AIndex = VisibleCount;
  if After then
    Anchor := VisibleId(AIndex - 1)
  else
    Anchor := VisibleId(AIndex);
  P := FItems.IndexOf(AId);
  Id := FItems[P];
  FItems.Delete(P);
  P := FItems.IndexOf(Anchor);
  if After then Inc(P);
  FItems.Insert(P, Id);
end;

end.
