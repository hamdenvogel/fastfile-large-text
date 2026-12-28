program LineEditorBreaksTest;

{ Editor de linha na Abertura instantanea: o word wrap nao cria
  quebras; Enter/colar criam, e Confirmar pergunta: gravar
  varias linhas (S), juntar (N) ou continuar editando (C). }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.UITypes,
  Vcl.Forms, Vcl.Controls, Vcl.ExtCtrls, uFastLineEdit, uSmoothLoading, uI18n, uLineEditor;

type
  TDriver = class
    Insert: string;        { texto posto na posicao 100 do memo }
    Answers: string;       { resposta de cada dialogo: S / N / C }
    Shown: Integer;        { dialogos vistos }
    VisualLines, WrapBreaks: Integer;
    AfterCancel: string;       { texto do memo depois de Cancelar }
    Step: Integer;
    Started: Cardinal;
    procedure Tick(Sender: TObject);
  end;

var
  Checks, Fails: Integer;
  Driver: TDriver;
  Timer: TTimer;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

procedure TDriver.Tick(Sender: TObject);
var
  Dlg: TCustomForm;
begin
  if GetTickCount - Started > 15000 then
  begin
    Writeln('FAIL timeout');
    Halt(1);
  end;
  if (frmLineEditor = nil) or not frmLineEditor.Visible then Exit;
  Dlg := Screen.ActiveCustomForm;
  if (Dlg <> nil) and (Dlg <> frmLineEditor) then
  begin
    if (fsModal in Dlg.FormState) and (Dlg.ModalResult = mrNone) then
    begin
      Inc(Shown);
      if Shown > Length(Answers) then
        Dlg.ModalResult := mrCancel
      else if Answers[Shown] = 'E' then
        PostMessage(Dlg.Handle, WM_KEYDOWN, VK_ESCAPE, 0)
      else if Answers[Shown] = 'S' then
        Dlg.ModalResult := mrYes
      else if Answers[Shown] = 'N' then
        Dlg.ModalResult := mrNo
      else
        Dlg.ModalResult := mrCancel;
    end;
    Exit;
  end;
  case Step of
    0:
      begin
        Step := 1;
        VisualLines := frmLineEditor.mmContent.Lines.Count;
        WrapBreaks := Pos(#13, frmLineEditor.mmContent.Text) +
          Pos(#10, frmLineEditor.mmContent.Text);
        frmLineEditor.mmContent.SelStart := 100;
        frmLineEditor.mmContent.SelLength := 0;
        frmLineEditor.mmContent.SelText := Insert;
        frmLineEditor.btnConfirm.Click;   { volta depois dos dialogos }
        if frmLineEditor.ModalResult = mrNone then
          Step := 2;
      end;
    2:
      begin
        Step := 3;
        AfterCancel := frmLineEditor.mmContent.Text;
        frmLineEditor.ModalResult := mrCancel;
      end;
  end;
end;

function Run(const AInsert, AAnswers: string; ASingle: Boolean; out AText: string): Boolean;
var
  Op: TOperationType;
  Line: Int64;
begin
  Driver.Insert := AInsert;
  Driver.Answers := AAnswers;
  Driver.Shown := 0;
  Driver.Step := 0;
  Driver.AfterCancel := '';
  Driver.Started := GetTickCount;
  Op := otEdit;
  Line := 2;
  AText := StringOfChar('0', 315);
  Timer.Enabled := True;
  Result := TfrmLineEditor.Execute(Op, Line, AText, True, nil, nil, nil, False, -1, 0, ASingle);
  Timer.Enabled := False;
end;

var
  S, L, R: string;
  Ok: Boolean;
begin
  Application.Initialize;
  Application.ShowMainForm := False;
  Driver := TDriver.Create;
  Timer := TTimer.Create(nil);
  Timer.Enabled := False;
  Timer.Interval := 30;
  Timer.OnTimer := Driver.Tick;
  L := StringOfChar('0', 100);
  R := StringOfChar('0', 215);

  Ok := Run('7', 'S', True, S);
  Check('wrap: memo shows several visual lines', Driver.VisualLines > 1);
  Check('wrap: no line break in the text', Driver.WrapBreaks = 0);
  Check('wrap: only the usual confirmation', Driver.Shown = 1);
  Check('wrap: saved', Ok and (S = L + '7' + R));

  Ok := Run('7'#13#10#13#10'8', 'S', True, S);
  Check('Yes: one question', Driver.Shown = 1);
  Check('Yes: several lines', Ok and (S = L + '7'#10#10'8' + R));

  Ok := Run('7'#13#10'8', 'NS', True, S);
  Check('No: asked, then confirmed', Driver.Shown = 2);
  Check('No: saved as one line', Ok and (S = L + '78' + R));

  Ok := Run('7'#13#10'8', 'C', True, S);
  Check('Cancel: not saved', not Ok and (Driver.Shown = 1));
  Check('Cancel: text kept in the editor', Driver.AfterCancel = L + '7'#13#10'8' + R);

  Ok := Run('7'#13#10'8', 'E', True, S);
  Check('Esc: not saved', not Ok and (Driver.Shown = 1));
  Check('Esc: text kept in the editor', Driver.AfterCancel = L + '7'#13#10'8' + R);

  Ok := Run('7'#13#10'8', 'S', False, S);
  Check('other modes: unchanged', Ok and (Driver.Shown = 1) and (S = L + '7'#10'8' + R));

  Writeln(Format('%d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
