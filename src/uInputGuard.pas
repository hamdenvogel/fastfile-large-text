unit uInputGuard;

{ Enquanto uma rotina roda, os cliques, a roda do mouse e o teclado nao chegam 'as janelas que ja'
  estavam abertas. Elas continuam pintando, podem ser movidas, redimensionadas e minimizadas; e a
  janela de progresso (com o Cancelar) e as mensagens que abrirem depois funcionam. So' na thread
  da interface. }

interface

uses
  Winapi.Windows;

{ A janela de progresso apareceu. O bloqueio vale enquanto ela existir e estiver visivel: mesmo
  que alguem esqueca InputGuardHide, a tela nunca fica presa. }
procedure InputGuardShow(AOverlay: HWND);
procedure InputGuardHide;
{ Bloqueio sem janela de progresso (esperas curtas). Sempre em par, com try/finally. }
procedure InputGuardEnter;
procedure InputGuardLeave;
function InputGuardActive: Boolean;

var
  { Esc em uma janela bloqueada: cancelar, se a rotina permitir. }
  InputGuardEscape: procedure = nil;

implementation

uses
  Winapi.Messages, Winapi.ShellAPI, Vcl.Forms;

var
  GHook: HHOOK;
  GOverlay: HWND;
  GDepth: Integer;
  GForms: TArray<HWND>;

function InputGuardActive: Boolean;
begin
  Result := (GDepth > 0) or ((GOverlay <> 0) and IsWindowVisible(GOverlay));
end;

function Blocked(AWnd: HWND): Boolean;
var
  Root, F: HWND;
begin
  Result := False;
  if (AWnd = 0) or not InputGuardActive then Exit;
  Root := GetAncestor(AWnd, GA_ROOT);
  if Root = GOverlay then Exit;
  for F in GForms do
    if F = Root then Exit(True);
end;

function GetMsgHook(ACode: Integer; AParam: WPARAM; AMsg: LPARAM): LRESULT; stdcall;
var
  M: PMsg;
  Eat: Boolean;
begin
  if (ACode = HC_ACTION) and (AParam = PM_REMOVE) then
  begin
    M := PMsg(AMsg);
    Eat := False;
    case M.message of
      WM_LBUTTONDOWN..WM_MOUSELAST, WM_KEYFIRST..WM_KEYLAST, WM_CONTEXTMENU, WM_DROPFILES:
        Eat := True;
      { Mover, redimensionar, minimizar e maximizar continuam. }
      WM_NCLBUTTONDOWN..WM_NCMBUTTONDBLCLK:
        Eat := (M.wParam = HTCLOSE) or (M.wParam = HTMENU) or (M.wParam = HTSYSMENU) or
          (M.wParam = HTVSCROLL) or (M.wParam = HTHSCROLL);
      WM_SYSCOMMAND:
        Eat := (M.wParam and $FFF0) = SC_CLOSE;
    end;
    if Eat and Blocked(M.hwnd) then
    begin
      if (M.message = WM_KEYDOWN) and (M.wParam = VK_ESCAPE) and Assigned(InputGuardEscape) then
        InputGuardEscape();
      if M.message = WM_DROPFILES then DragFinish(M.wParam);
      M.message := WM_NULL;
      M.wParam := 0;
      M.lParam := 0;
    end;
  end;
  Result := CallNextHookEx(GHook, ACode, AParam, AMsg);
end;

procedure Snapshot;
var
  I: Integer;
begin
  GForms := nil;
  for I := 0 to Screen.FormCount - 1 do
    if Screen.Forms[I].HandleAllocated and Screen.Forms[I].Visible and (Screen.Forms[I].Parent = nil) and
      (Screen.Forms[I].Handle <> GOverlay) then
      GForms := GForms + [Screen.Forms[I].Handle];
  if GHook = 0 then GHook := SetWindowsHookEx(WH_GETMESSAGE, @GetMsgHook, 0, GetCurrentThreadId);
end;

procedure Release;
begin
  if InputGuardActive then Exit;
  GForms := nil;
  if GHook <> 0 then UnhookWindowsHookEx(GHook);
  GHook := 0;
end;

procedure InputGuardShow(AOverlay: HWND);
begin
  if GetCurrentThreadId <> MainThreadID then Exit;
  GOverlay := AOverlay;
  Snapshot;
end;

procedure InputGuardHide;
begin
  if GetCurrentThreadId <> MainThreadID then Exit;
  GOverlay := 0;
  Release;
end;

procedure InputGuardEnter;
begin
  if not InputGuardActive then Snapshot;
  Inc(GDepth);
end;

procedure InputGuardLeave;
begin
  if GDepth > 0 then Dec(GDepth);
  Release;
end;

initialization

finalization
  if GHook <> 0 then UnhookWindowsHookEx(GHook);

end.
