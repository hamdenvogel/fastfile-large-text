unit uFastMergeUI;

{ Aba FastMerge: compara e mescla dois arquivos de qualquer tamanho. A tela e' uDiffMergePanel e
  o motor e' uHugeDiff; aqui fica so' a ligacao com a aba do programa principal. }

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types,
  Vcl.Controls, Vcl.Forms, uDiffMergePanel;

const
  { Nome do recurso: igual em todos os idiomas. }
  FASTMERGE_NAME = 'FastMerge';
  FASTMERGE_SHORTCUT = 'Ctrl+Alt+H';

type
  TfrmFastMerge = class(TForm)
  private
    FPanel: TDiffMergePanel;
    FWaitOurs: Boolean;
    FOnEscape: TNotifyEvent;
    procedure PanelWait(AShow: Boolean; const ATitle, ADetail: string; APercent: Integer;
      var ACancel: Boolean);
    { = uI18n.WM_FF_LANGUAGE_CHANGED }
    procedure WMFfLanguageChanged(var Msg: TMessage); message $8000 + $3A1;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor CreateHosted(AOwner: TComponent; AHost: TWinControl; const AFile: string);
    destructor Destroy; override;
    { False: ha' alteracoes por salvar e o usuario quis ficar. }
    function ConfirmDiscard: Boolean;
    function TryScrollWheelAt(const APt: TPoint; ADelta: Integer): Boolean;
    property Panel: TDiffMergePanel read FPanel;
    property OnEscapeEmbedded: TNotifyEvent read FOnEscape write FOnEscape;
  end;

{ 'FastMerge: comparar e mesclar...' no idioma atual, com o atalho. }
function FastMergeHint: string;

implementation

uses
  uI18n, uSmoothLoading;

function FastMergeHint: string;
begin
  Result := FASTMERGE_NAME + ': ' + TrText('FastMerge.Desc') + ' (' + FASTMERGE_SHORTCUT + ')';
end;

constructor TfrmFastMerge.CreateHosted(AOwner: TComponent; AHost: TWinControl; const AFile: string);
begin
  inherited CreateNew(AOwner);
  { Escondida antes de BorderStyle/Parent: a janela nunca aparece solta. }
  Visible := False;
  Position := poDesigned;
  BorderStyle := bsNone;
  AutoScroll := False;
  KeyPreview := True;
  Caption := FASTMERGE_NAME;
  Parent := AHost;
  Align := alClient;
  FPanel := TDiffMergePanel.Create(Self);
  FPanel.OnWait := PanelWait;
  FPanel.Parent := Self;
  FPanel.Align := alClient;
  FPanel.ApplyLanguage;
  FPanel.SetFiles(AFile, '');
  Visible := True;
end;

destructor TfrmFastMerge.Destroy;
begin
  if Assigned(FPanel) then FPanel.StopAll;
  inherited;
end;

function TfrmFastMerge.ConfirmDiscard: Boolean;
begin
  Result := FPanel.ConfirmDiscard;
end;

function TfrmFastMerge.TryScrollWheelAt(const APt: TPoint; ADelta: Integer): Boolean;
begin
  { IsWindowVisible: em aba inativa, a roda e' da aba que esta' na tela. }
  Result := (ADelta <> 0) and HandleAllocated and IsWindowVisible(Handle) and
    (GetKeyState(VK_CONTROL) >= 0) and FPanel.ScrollAt(APt, ADelta);
end;

procedure TfrmFastMerge.WMFfLanguageChanged(var Msg: TMessage);
begin
  FPanel.ApplyLanguage;
end;

procedure TfrmFastMerge.KeyDown(var Key: Word; Shift: TShiftState);
begin
  if Shift = [] then
    case Key of
      VK_ESCAPE:
        begin
          Key := 0;
          { Primeiro cancela o que estiver em andamento; so' depois fecha a aba. }
          if FPanel.CancelWork then Exit;
          if Assigned(FOnEscape) then FOnEscape(Self);
          Exit;
        end;
      VK_F7, VK_F8:
        begin
          if Key = VK_F7 then FPanel.View.GotoDiff(-1) else FPanel.View.GotoDiff(1);
          Key := 0;
          Exit;
        end;
    end;
  inherited;
end;

{ Gravar, exportar e procurar usam o mesmo aviso de espera do resto do programa. }
procedure TfrmFastMerge.PanelWait(AShow: Boolean; const ATitle, ADetail: string;
  APercent: Integer; var ACancel: Boolean);
begin
  if AShow and (ATitle <> '') and not TfrmSmoothLoading.IsShowing then
  begin
    TfrmSmoothLoading.ShowLoading(ATitle, False);
    TfrmSmoothLoading.SetCancelVisible(True);
    { A primeira chamada poe o texto; a segunda reserva a altura da linha de detalhe. }
    TfrmSmoothLoading.SetWaitTexts(ATitle, ADetail);
    TfrmSmoothLoading.SetWaitTexts(ATitle, ADetail);
    FWaitOurs := True;
  end;
  { O aviso e' unico no programa: nao mexer no de outra operacao. }
  if not FWaitOurs then Exit;
  if AShow then
  begin
    ACancel := TfrmSmoothLoading.CancelRequested;
    if TfrmSmoothLoading.IsShowing then
      TfrmSmoothLoading.UpdateProgressWithDetail(APercent, ADetail);
    Exit;
  end;
  FWaitOurs := False;
  TfrmSmoothLoading.HideLoading;
  TfrmSmoothLoading.ResetCancel;
end;

end.
