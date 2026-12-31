unit uDiffWatch;

{ Vigia os dois arquivos do FastMerge: avisa quando um deles muda no disco depois da comparacao.
  Roda em thread propria, porque uma pasta de rede fora do ar pode demorar a responder. Le' so' o
  tamanho e a data: nao abre o arquivo e nao atrapalha quem estiver gravando. }

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs;

type
  IDiffWatchState = interface
    procedure Expect(AIndex: Integer; const APath: string; const ASize, ATime: Int64);
    procedure Pause;
    function Changed(AIndex: Integer): Boolean;
    procedure Quit;
    procedure Check;
    function Wait: Boolean;
  end;

{ Comeca a vigiar. Largar a interface depois de Quit: a thread termina sozinha. }
function StartDiffWatch: IDiffWatchState;

var
  DiffWatchMs: Cardinal = 2000;

implementation

uses
  Winapi.Windows;

type
  TItem = record
    Path: string;
    Size, Time: Int64;
    Bad: Integer;            { conferencias seguidas em que estava diferente }
  end;

  TWatchState = class(TInterfacedObject, IDiffWatchState)
  private
    FLock: TCriticalSection;
    FEvent: TEvent;
    FQuit: Boolean;
    FItems: array[0..1] of TItem;
    FTurn: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Expect(AIndex: Integer; const APath: string; const ASize, ATime: Int64);
    procedure Pause;
    function Changed(AIndex: Integer): Boolean;
    procedure Quit;
    procedure Check;
    function Wait: Boolean;
  end;

  TWatchThread = class(TThread)
  private
    FState: IDiffWatchState;
  protected
    procedure Execute; override;
  end;

constructor TWatchState.Create;
begin
  inherited;
  FLock := TCriticalSection.Create;
  FEvent := TEvent.Create(nil, True, False, '');
end;

destructor TWatchState.Destroy;
begin
  FEvent.Free;
  FLock.Free;
  inherited;
end;

procedure TWatchState.Expect(AIndex: Integer; const APath: string; const ASize, ATime: Int64);
begin
  FLock.Enter;
  try
    FItems[AIndex].Path := APath;
    FItems[AIndex].Size := ASize;
    FItems[AIndex].Time := ATime;
    FItems[AIndex].Bad := 0;
    { Uma leitura que comecou antes nao vale mais. }
    Inc(FTurn);
  finally
    FLock.Leave;
  end;
end;

procedure TWatchState.Pause;
begin
  Expect(0, '', 0, 0);
  Expect(1, '', 0, 0);
end;

function TWatchState.Changed(AIndex: Integer): Boolean;
begin
  FLock.Enter;
  { Duas vezes seguidas: quem grava trocando o arquivo o deixa sumido por um instante. }
  Result := FItems[AIndex].Bad >= 2;
  FLock.Leave;
end;

procedure TWatchState.Quit;
begin
  FQuit := True;
  FEvent.SetEvent;
end;

function TWatchState.Wait: Boolean;
begin
  FEvent.WaitFor(DiffWatchMs);
  Result := not FQuit;
end;

procedure TWatchState.Check;
var
  I, Turn: Integer;
  T: TItem;
  A: TWin32FileAttributeData;
  Same: Boolean;
begin
  for I := 0 to 1 do
  begin
    FLock.Enter;
    T := FItems[I];
    Turn := FTurn;
    FLock.Leave;
    if T.Path = '' then Continue;
    Same := GetFileAttributesEx(PChar(T.Path), GetFileExInfoStandard, @A) and
      (((Int64(A.nFileSizeHigh) shl 32) or A.nFileSizeLow) = T.Size) and
      (((Int64(A.ftLastWriteTime.dwHighDateTime) shl 32) or A.ftLastWriteTime.dwLowDateTime) = T.Time);
    FLock.Enter;
    if Turn = FTurn then
      if Same then FItems[I].Bad := 0
      else if FItems[I].Bad < 2 then Inc(FItems[I].Bad);
    FLock.Leave;
  end;
end;

procedure TWatchThread.Execute;
begin
  while FState.Wait do FState.Check;
end;

function StartDiffWatch: IDiffWatchState;
var
  T: TWatchThread;
begin
  Result := TWatchState.Create;
  T := TWatchThread.Create(True);
  T.FreeOnTerminate := True;
  T.Priority := tpLower;
  T.FState := Result;
  T.Start;
end;

end.
