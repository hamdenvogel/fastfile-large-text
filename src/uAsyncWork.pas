unit uAsyncWork;

{ A espera unica do programa: o trabalho roda em outra thread; a tela continua pintando e pode ser
  movida ou minimizada; os demais eventos ficam bloqueados (uInputGuard); e, se demorar, aparece o
  "carregando" de uSmoothLoading, com progresso e Cancelar. So' na thread da interface. }

interface

uses
  System.Classes, uFileFormatConvert;

type
  TUiWork = reference to procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel);

{ Roda AWork e so' volta quando terminar. Um erro volta como EUserError, ja' para mostrar.
  ACanCancel: AWork consulta ACancel. ADelayMs: o "carregando" so' aparece depois disto. }
procedure RunUiWork(const ACaption: string; const AWork: TUiWork; ACanCancel: Boolean = True;
  ADelayMs: Cardinal = 300);
{ Espera uma thread ja' criada (sem FreeOnTerminate). Se ja' houver um "carregando", fica ele. }
procedure WaitThreadUi(AThread: TThread; const ACaption: string; ACanCancel: Boolean; ADelayMs: Cardinal = 300);

implementation

uses
  Winapi.Windows, System.SysUtils, System.Math, Vcl.Forms, uAppErrors, uInputGuard, uSmoothLoading,
  uFastFileWatchdog;

type
  TWorkThread = class(TThread)
  private
    FWork: TUiWork;
  protected
    procedure Execute; override;
  public
    Error: string;
    Aborted: Boolean;
    constructor Create(const AWork: TUiWork);
  end;

constructor TWorkThread.Create(const AWork: TUiWork);
begin
  FWork := AWork;
  inherited Create(False);
end;

procedure TWorkThread.Execute;
var
  Last: Integer;
begin
  Last := -1;
  try
    FWork(
      procedure(const ADone, ATotal: Int64)
      var
        P: Integer;
      begin
        P := Integer(Trunc(ADone / Max(Int64(1), ATotal) * 1000));
        if P = Last then Exit;
        Last := P;
        TfrmSmoothLoading.PostProgressFineFromWorker(P);
      end,
      function: Boolean
      begin
        Result := TfrmSmoothLoading.CancelRequested;
      end);
  except
    on EAbort do Aborted := True;
    on E: Exception do Error := UserErrorText(E, 'RunUiWork');
  end;
end;

procedure WaitThreadUi(AThread: TThread; const ACaption: string; ACanCancel: Boolean; ADelayMs: Cardinal);
var
  H: array[0..0] of THandle;
  Mine: Boolean;
  Start: UInt64;
begin
  Mine := False;
  Start := GetTickCount64;
  InputGuardEnter;
  try
    H[0] := AThread.Handle;
    repeat
      if not Mine and not TfrmSmoothLoading.IsShowing and (GetTickCount64 - Start >= ADelayMs) then
      begin
        Mine := True;
        TfrmSmoothLoading.ShowLoading(ACaption, False);
        TfrmSmoothLoading.SetCancelVisible(ACanCancel);
      end;
      if MsgWaitForMultipleObjects(1, H, False, 50, QS_ALLINPUT) = WAIT_OBJECT_0 then Break;
      FastFileWatchdogPulse;
      Application.ProcessMessages;
      CheckSynchronize;
    until False;
    { O que a thread mandou no fim. }
    CheckSynchronize;
  finally
    InputGuardLeave;
    if Mine then TfrmSmoothLoading.HideLoading;
  end;
end;

procedure RunUiWork(const ACaption: string; const AWork: TUiWork; ACanCancel: Boolean; ADelayMs: Cardinal);
var
  Th: TWorkThread;
  Err: string;
  Stop: Boolean;
begin
  TfrmSmoothLoading.ResetCancel;
  Th := TWorkThread.Create(AWork);
  try
    WaitThreadUi(Th, ACaption, ACanCancel, ADelayMs);
    Err := Th.Error;
    Stop := Th.Aborted;
  finally
    Th.Free;
    TfrmSmoothLoading.ResetCancel;
  end;
  if Err <> '' then raise EUserError.Create(Err);
  if Stop then Abort;
end;

end.
