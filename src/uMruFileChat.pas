unit uMruFileChat;

{ "Fale com a IA" de um arquivo da lista de recentes: o usuario escreve o que quer fazer
  ("renomear para 'x.txt'"), o programa faz e responde. O que e' reconhecido aqui nao usa a rede. }

interface

uses
  System.Classes, Vcl.Forms, uMruFileOps;

type
  { Faz a operacao no disco. ANewPath = nome novo ou copia. AReload = o arquivo estava aberto e
    precisa ser lido de novo com o nome novo. False com AError vazio = cancelado. }
  TMruChatRun = function(AAction: TMruFileAction; const APath, ANewName: string;
    out ANewPath, AError: string; out AReload: Boolean): Boolean of object;
  TMruChatInvoke = function(const APrompt: WideString; out AAnswer: WideString;
    out AError: string): Boolean;

{ Devolve o que ainda falta fazer com a janela ja' fechada (abrir, comparar, historico...);
  mfaNone = nada. APath volta com o nome atual do arquivo; ATopic = pergunta sobre o conteudo. }
function ShowMruFileChat(AOwner: TComponent; var APath: string; ARun: TMruChatRun;
  out ATopic: string; AInvoke: TMruChatInvoke = nil): TMruFileAction;

implementation

uses uAppErrors,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Math, System.StrUtils, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics, Vcl.Menus, UnConsts, uI18n, uBidiLayout,
  uFastFileScale, uFastFileMsgDlg, uDiskSpaceCheck, uFastFileAIClient;

const
  WM_CHAT_ANSWER = WM_APP + 84;
  CHAT_CHIPS: array[0..5] of TMruFileAction = (mfaRename, mfaDuplicate, mfaCompare, mfaHistory,
    mfaAnalyze, mfaOpen);
  CMuted = TColor($00606870);

type
  TPending = (pkNone, pkOpen, pkName, pkRename, pkTrash);

  TChatNote = class
    Token: Integer;
    Answer, Error: string;
  end;

  { A janela pode fechar antes da resposta: a thread so' conhece este objeto. }
  IChatLink = interface
    procedure Post(ANote: TChatNote);
    procedure Cut;
  end;

  TChatLink = class(TInterfacedObject, IChatLink)
  private
    FWnd: HWND;
  public
    constructor Create(AWnd: HWND);
    procedure Post(ANote: TChatNote);
    procedure Cut;
  end;

  TMruChatForm = class(TForm)
  private
    FPath, FTopic, FAsked: string;
    FRun: TMruChatRun;
    FInvoke: TMruChatInvoke;
    FFinal: TMruFileAction;
    FPending: TPending;
    FHint, FPlan: TMruPlan;
    FToken: Integer;
    FWaiting: Boolean;
    FLink: IChatLink;
    PnlTop, PnlBottom: TPanel;
    LblFile, LblInfo, LblState: TLabel;
    Memo: TMemo;
    Edit: TEdit;
    BtnSend, BtnYes, BtnNo, BtnClose: TButton;
    Chips: array[0..High(CHAT_CHIPS)] of TButton;
    procedure ShowFile;
    procedure Say(const AText: string; AUser: Boolean = False);
    procedure Ask(APending: TPending; const AText: string);
    procedure LayoutAll(Sender: TObject);
    procedure FormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ChipClick(Sender: TObject);
    procedure SendClick(Sender: TObject);
    procedure YesClick(Sender: TObject);
    procedure NoClick(Sender: TObject);
    procedure SetWaiting(AOn: Boolean);
    procedure Request(const AText: string);
    procedure AskAI(const AText: string);
    procedure Execute(const APlan: TMruPlan; AFromAI: Boolean);
    procedure RunNow(AAction: TMruFileAction; const AName: string; AThenOpen: Boolean);
    procedure Finish(AAction: TMruFileAction);
    procedure WMAnswer(var Msg: TMessage); message WM_CHAT_ANSWER;
  protected
    procedure DestroyWnd; override;
  public
    constructor CreateChat(AOwner: TComponent; const APath: string; ARun: TMruChatRun;
      AInvoke: TMruChatInvoke);
    destructor Destroy; override;
  end;

constructor TChatLink.Create(AWnd: HWND);
begin
  inherited Create;
  FWnd := AWnd;
end;

procedure TChatLink.Post(ANote: TChatNote);
begin
  if (FWnd = 0) or not PostMessage(FWnd, WM_CHAT_ANSWER, 0, LPARAM(ANote)) then
    ANote.Free;
end;

procedure TChatLink.Cut;
begin
  FWnd := 0;
end;

function DefaultInvoke(const APrompt: WideString; out AAnswer: WideString; out AError: string): Boolean;
begin
  Result := FastFileAIInvokePrompt(APrompt, AAnswer, AError);
end;

function CleanCaption(const AKey: string): string;
begin
  Result := StringReplace(StripHotkey(TrText(AKey)), '...', '', []);
end;

constructor TMruChatForm.CreateChat(AOwner: TComponent; const APath: string; ARun: TMruChatRun;
  AInvoke: TMruChatInvoke);
const
  CAPS: array[0..High(CHAT_CHIPS)] of string = ('MRU.Rename', 'MRU.Duplicate', 'MRU.Compare',
    'Session history', 'MRU.Analyze', 'Open file');
var
  I: Integer;

  function NewPanel(AAlign: TAlign): TPanel;
  begin
    Result := TPanel.Create(Self);
    Result.Parent := Self;
    Result.BevelOuter := bvNone;
    Result.Align := AAlign;
  end;

  function NewLabel(AParent: TWinControl): TLabel;
  begin
    Result := TLabel.Create(Self);
    Result.Parent := AParent;
    Result.AutoSize := False;
    Result.ShowAccelChar := False;
  end;

  function NewButton(const ACaption: string; AClick: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := PnlBottom;
    Result.Caption := StringReplace(ACaption, '&', '&&', [rfReplaceAll]);
    Result.OnClick := AClick;
  end;

begin
  inherited CreateNew(AOwner);
  FPath := APath;
  FRun := ARun;
  FInvoke := AInvoke;
  if not Assigned(FInvoke) then FInvoke := DefaultInvoke;
  Caption := CleanCaption('MergeFiles.TalkToAI');
  BorderStyle := bsSizeable;
  BorderIcons := [biSystemMenu, biMaximize];
  Position := poDesigned;
  KeyPreview := True;
  OnKeyDown := FormKey;
  Font.Name := FONT_SEGOE_UI;
  Font.Size := 9;

  PnlTop := NewPanel(alTop);
  LblFile := NewLabel(PnlTop);
  LblFile.Font.Style := [fsBold];
  LblFile.EllipsisPosition := epEndEllipsis;
  LblInfo := NewLabel(PnlTop);
  LblInfo.Font.Color := CMuted;
  LblInfo.EllipsisPosition := epPathEllipsis;

  PnlBottom := NewPanel(alBottom);
  { Ordem do Tab: escrever, enviar, responder, atalhos. }
  Edit := TEdit.Create(Self);
  Edit.Parent := PnlBottom;
  Edit.TextHint := TrText('MruChat.Placeholder');
  BtnSend := NewButton(CleanCaption('Send'), SendClick);
  BtnSend.Default := True;
  BtnYes := NewButton(CleanCaption('Yes'), YesClick);
  BtnNo := NewButton(CleanCaption('No'), NoClick);
  BtnYes.Visible := False;
  BtnNo.Visible := False;
  for I := 0 to High(Chips) do
  begin
    Chips[I] := NewButton(CleanCaption(CAPS[I]), ChipClick);
    Chips[I].Tag := I;
  end;
  BtnClose := NewButton(CleanCaption('Close'), nil);
  BtnClose.ModalResult := mrCancel;
  LblState := NewLabel(PnlBottom);
  LblState.WordWrap := True;
  LblState.Font.Color := CMuted;
  LblState.Caption := TrText('MruChat.Privacy');

  Memo := TMemo.Create(Self);
  Memo.Parent := Self;
  Memo.Align := alClient;
  Memo.AlignWithMargins := True;
  Memo.ReadOnly := True;
  Memo.TabStop := False;
  if BidiIsRtl then Memo.BiDiMode := bdRightToLeft;
  Memo.ScrollBars := ssVertical;

  FfPrepareDialog(Self, 600, 460);
  Constraints.MinWidth := Min(Width, FfPx(360));
  Constraints.MinHeight := Min(Height, FfPx(360));
  OnResize := LayoutAll;
  ShowFile;
  LayoutAll(nil);
  Say(Format(TrText('MruChat.Hello'), [ExtractFileName(MruNextCopyPath(FPath))]));
  ActiveControl := Edit;
end;

destructor TMruChatForm.Destroy;
begin
  if Assigned(FLink) then FLink.Cut;
  inherited;
end;

procedure TMruChatForm.DestroyWnd;
var
  M: TMsg;
begin
  if Assigned(FLink) then
  begin
    FLink.Cut;
    FLink := nil;
  end;
  { Resposta que chegou junto com o fechamento. }
  while PeekMessage(M, WindowHandle, WM_CHAT_ANSWER, WM_CHAT_ANSWER, PM_REMOVE) do
    TChatNote(M.lParam).Free;
  inherited;
end;

procedure TMruChatForm.ShowFile;
var
  D: TWin32FileAttributeData;
  S: string;
begin
  LblFile.Caption := ExtractFileName(FPath);
  S := ExcludeTrailingPathDelimiter(ExtractFilePath(FPath));
  if GetFileAttributesEx(PChar(FPath), GetFileExInfoStandard, @D) then
    S := FormatByteSize((Int64(D.nFileSizeHigh) shl 32) or Int64(D.nFileSizeLow)) + '   ' + S;
  LblInfo.Caption := S;
end;

procedure TMruChatForm.LayoutAll(Sender: TObject);
var
  BL: IInterface;
  Pad, Gap, H, X, Y, W, I, Lh, Right: Integer;
  Bmp: TBitmap;
  R: TRect;

  function BtnW(B: TButton): Integer;
  begin
    Result := Min(PnlBottom.ClientWidth - 2 * Pad,
      Max(FfPx(72), Bmp.Canvas.TextWidth(StripHotkey(B.Caption)) + FfPx(24)));
  end;

begin
  if (Memo = nil) or (csDestroying in ComponentState) then Exit;
  BL := BidiLayoutScope([PnlTop, PnlBottom]);
  Bmp := TBitmap.Create;
  try
    Bmp.Canvas.Font.Assign(Font);
    Lh := Bmp.Canvas.TextHeight('Wg');
    Pad := FfPx(12);
    Gap := FfPx(8);
    H := Lh + FfPx(11);
    LblFile.SetBounds(Pad, Gap, PnlTop.ClientWidth - 2 * Pad, Lh + 2);
    LblInfo.SetBounds(Pad, Gap + Lh + FfPx(3), PnlTop.ClientWidth - 2 * Pad, Lh + 2);
    PnlTop.ClientHeight := Gap + 2 * Lh + FfPx(6);
    Memo.Margins.SetBounds(Pad, FfPx(4), Pad, FfPx(4));

    Right := PnlBottom.ClientWidth - Pad;
    Y := FfPx(4);
    if BtnYes.Visible then
    begin
      BtnYes.SetBounds(Pad, Y, BtnW(BtnYes), H);
      BtnNo.SetBounds(Pad + BtnYes.Width + Gap, Y, BtnW(BtnNo), H);
      Inc(Y, H + Gap);
    end;
    W := BtnW(BtnSend);
    BtnSend.SetBounds(Right - W, Y, W, H);
    Edit.SetBounds(Pad, Y + (H - Edit.Height) div 2, Right - W - Gap - Pad, Edit.Height);
    Inc(Y, H + Gap);
    X := Pad;
    for I := 0 to High(Chips) do
    begin
      W := BtnW(Chips[I]);
      if (X > Pad) and (X + W > Right) then
      begin
        X := Pad;
        Inc(Y, H + FfPx(5));
      end;
      Chips[I].SetBounds(X, Y, W, H);
      Inc(X, W + FfPx(6));
    end;
    Inc(Y, H + Gap);
    W := BtnW(BtnClose);
    { O texto maior dos dois que este rotulo mostra decide a altura. }
    R := Rect(0, 0, Max(40, Right - W - Gap - Pad), 0);
    DrawText(Bmp.Canvas.Handle, PChar(TrText('MruChat.Privacy')), -1, R,
      DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
    I := Max(H, R.Bottom + 2);
    BtnClose.SetBounds(Right - W, Y + (I - H) div 2, W, H);
    LblState.SetBounds(Pad, Y + (I - R.Bottom) div 2, Right - W - Gap - Pad, R.Bottom + 2);
    PnlBottom.ClientHeight := Y + I + Gap;
    { A ultima mensagem continua 'a vista com menos altura. }
    if Memo.HandleAllocated then
      PostMessage(Memo.Handle, WM_VSCROLL, SB_BOTTOM, 0);
  finally
    Bmp.Free;
  end;
end;

procedure TMruChatForm.FormKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_ESCAPE) and (Shift = []) then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

procedure TMruChatForm.Say(const AText: string; AUser: Boolean);
var
  Who: string;
begin
  if Trim(AText) = '' then Exit;
  if AUser then Who := TrText('MruChat.You') else Who := 'FastFile';
  if Memo.Lines.Count > 0 then Memo.Lines.Add('');
  Memo.Lines.Add(Who + ': ' + Trim(AText));
  Memo.SelStart := MaxInt;
  if Memo.HandleAllocated then
    SendMessage(Memo.Handle, EM_SCROLLCARET, 0, 0);
end;

procedure TMruChatForm.Ask(APending: TPending; const AText: string);
begin
  FPending := APending;
  if AText <> '' then Say(AText);
  BtnYes.Visible := APending in [pkOpen, pkRename, pkTrash];
  BtnNo.Visible := BtnYes.Visible;
  LayoutAll(nil);
  { A Lixeira nao fica no Enter. }
  BtnSend.Default := not (APending in [pkOpen, pkRename]);
  BtnYes.Default := APending in [pkOpen, pkRename];
  if not Showing then Exit;
  if BtnYes.Default then BtnYes.SetFocus
  else if Edit.CanFocus then Edit.SetFocus;
end;

procedure TMruChatForm.SetWaiting(AOn: Boolean);
var
  B: TButton;
begin
  FWaiting := AOn;
  BtnSend.Enabled := not AOn;
  for B in Chips do B.Enabled := not AOn;
  if AOn then LblState.Caption := TrText('Assistant.Thinking')
  else LblState.Caption := TrText('MruChat.Privacy');
end;

procedure TMruChatForm.ChipClick(Sender: TObject);
var
  P: TMruPlan;
begin
  P := Default(TMruPlan);
  P.Action := CHAT_CHIPS[TButton(Sender).Tag];
  Say(StringReplace(TButton(Sender).Caption, '&&', '&', [rfReplaceAll]), True);
  FAsked := '';
  Execute(P, False);
end;

procedure TMruChatForm.SendClick(Sender: TObject);
var
  S, L: string;
begin
  S := Trim(Edit.Text);
  if (S = '') or FWaiting then Exit;
  Edit.Text := '';
  Say(S, True);
  L := AnsiLowerCase(S);
  if BtnYes.Visible then
  begin
    if MatchText(L, [CleanCaption('Yes'), 'yes', 'sim', 'ok', 'y', 's']) then
    begin
      YesClick(nil);
      Exit;
    end;
    if MatchText(L, [CleanCaption('No'), 'no', 'não', 'nao', 'n']) then
    begin
      NoClick(nil);
      Exit;
    end;
  end;
  if FPending = pkName then
  begin
    { So' o nome, ou uma frase inteira de novo. }
    if not MruParseRequest(S, FPath, FHint) then
    begin
      Ask(pkNone, '');
      RunNow(mfaRename, MruCompleteName(FPath, S.Trim(['"', '''', ' '])), False);
      Exit;
    end;
  end;
  Ask(pkNone, '');
  Request(S);
end;

procedure TMruChatForm.Request(const AText: string);
begin
  FAsked := AText;
  if MruParseRequest(AText, FPath, FHint) then
    Execute(FHint, False)
  else
    AskAI(AText);
end;

procedure TMruChatForm.AskAI(const AText: string);
var
  Prompt: string;
  Link: IChatLink;
  Invoke: TMruChatInvoke;
  Tok: Integer;
  D: TWin32FileAttributeData;
  Size: Int64;
begin
  Size := 0;
  if GetFileAttributesEx(PChar(FPath), GetFileExInfoStandard, @D) then
    Size := (Int64(D.nFileSizeHigh) shl 32) or Int64(D.nFileSizeLow);
  Prompt := MruBuildPrompt(AText, FPath, Size, AppLanguageCode(GetCurrentLanguage));
  Inc(FToken);
  Tok := FToken;
  FLink := TChatLink.Create(Handle);
  Link := FLink;
  Invoke := FInvoke;
  SetWaiting(True);
  TThread.CreateAnonymousThread(
    procedure
    var
      N: TChatNote;
      A: WideString;
    begin
      N := TChatNote.Create;
      N.Token := Tok;
      try
        if Invoke(WideString(Prompt), A, N.Error) then
        begin
          N.Error := '';
          N.Answer := string(A);
        end
        else if N.Error = '' then
          N.Error := '?';
      except
        on E: Exception do N.Error := UserErrorText(E, 'MruFileChat');
      end;
      Link.Post(N);
    end).Start;
end;

procedure TMruChatForm.WMAnswer(var Msg: TMessage);
var
  N: TChatNote;
  P: TMruPlan;
begin
  N := TChatNote(Msg.LParam);
  try
    if N.Token <> FToken then Exit;
    SetWaiting(False);
    if N.Error <> '' then
    begin
      { Sem rede ainda da' para renomear: basta o nome. }
      if FHint.Action = mfaRename then
        Ask(pkName, TrText('MruChat.AskName'))
      else
        Say(TrText('Assistant.Error.Network') + sLineBreak + TrText('MruChat.NotUnderstood'));
      Exit;
    end;
    if MruParseAnswer(N.Answer, FPath, P) then
      Execute(P, True)
    else
      Say(TrText('MruChat.NotUnderstood'));
  finally
    N.Free;
    if Showing and Edit.CanFocus and not BtnYes.Default then Edit.SetFocus;
  end;
end;

procedure TMruChatForm.Execute(const APlan: TMruPlan; AFromAI: Boolean);
begin
  FPlan := APlan;
  case APlan.Action of
    mfaNone:
      if APlan.Reply <> '' then
        Ask(pkNone, APlan.Reply)
      else
        Ask(pkNone, TrText('MruChat.NotUnderstood'));
    mfaRename:
      if APlan.NewName = '' then
        Ask(pkName, TrText('MruChat.AskName'))
      { Nome que o usuario nao escreveu (sugestao da IA): so' com o sim dele. }
      else if AFromAI and not MruNameInRequest(FAsked, APlan.NewName) then
        Ask(pkRename, Format(TrText('MruChat.ConfirmRename'), [APlan.NewName]))
      else
        RunNow(mfaRename, APlan.NewName, APlan.ThenOpen);
    mfaTrash:
      Ask(pkTrash, Format(TrText('MRU.TrashAsk'), [ExtractFileName(FPath)]));
    mfaDuplicate, mfaOpenFolder, mfaCopyPath:
      RunNow(APlan.Action, APlan.NewName, APlan.ThenOpen);
  else
    if APlan.Action = mfaAnalyze then FTopic := FAsked;
    Finish(APlan.Action);
  end;
end;

procedure TMruChatForm.RunNow(AAction: TMruFileAction; const AName: string; AThenOpen: Boolean);
var
  NewPath, Err: string;
  Reload, Ok: Boolean;
begin
  Ask(pkNone, '');
  case AAction of
    mfaRename: Say(Format(TrText('MruChat.Renaming'), [AName]));
    mfaDuplicate: Say(TrText('MruChat.Duplicating'));
  end;
  Memo.Update;
  Ok := FRun(AAction, FPath, AName, NewPath, Err, Reload);
  if not Ok then
  begin
    { O arquivo aberto foi fechado para nada: ler de novo. }
    if Reload then
    begin
      FastFileMsgError(Err);
      Finish(mfaOpen);
      Exit;
    end;
    if Err = '' then Say(TrText('MruChat.Cancelled'))
    else Say(Err);
    { Nome recusado: escrever outro. }
    if (AAction = mfaRename) and (Err <> '') then Ask(pkName, TrText('MruChat.AskName'));
    Exit;
  end;
  case AAction of
    mfaRename, mfaDuplicate:
      begin
        FPath := NewPath;
        ShowFile;
        if Reload or AThenOpen then
        begin
          Finish(mfaOpen);
          Exit;
        end;
        if AAction = mfaRename then
          Say(Format(TrText('MruChat.Renamed'), [ExtractFileName(NewPath)]))
        else
          Say(Format(TrText('MRU.CopyDone'), [ExtractFileName(NewPath)]));
        Ask(pkOpen, TrText('MRU.OpenNow'));
      end;
    mfaTrash:
      begin
        FPath := '';
        ModalResult := mrOk;
      end;
  else
    Say(TrText('MruChat.Done'));
  end;
end;

procedure TMruChatForm.YesClick(Sender: TObject);
begin
  case FPending of
    pkOpen: Finish(mfaOpen);
    pkRename: RunNow(mfaRename, FPlan.NewName, FPlan.ThenOpen);
    pkTrash: RunNow(mfaTrash, '', False);
  end;
end;

procedure TMruChatForm.NoClick(Sender: TObject);
begin
  Ask(pkNone, TrText('MruChat.WhatElse'));
end;

procedure TMruChatForm.Finish(AAction: TMruFileAction);
begin
  FFinal := AAction;
  ModalResult := mrOk;
end;

function ShowMruFileChat(AOwner: TComponent; var APath: string; ARun: TMruChatRun;
  out ATopic: string; AInvoke: TMruChatInvoke): TMruFileAction;
var
  F: TMruChatForm;
begin
  F := TMruChatForm.CreateChat(AOwner, APath, ARun, AInvoke);
  try
    F.ShowModal;
    APath := F.FPath;
    ATopic := F.FTopic;
    Result := F.FFinal;
  finally
    F.Free;
  end;
end;

end.
