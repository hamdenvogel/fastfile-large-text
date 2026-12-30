unit uFindReplace;

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls;

type
  TFindReplaceAction = (fraFindNext, fraReplace, fraReplaceAll, fraClosed);

  TfrmFindReplace = class(TForm)
    lblFind: TLabel;
    lblReplace: TLabel;
    edtFind: TEdit;
    edtReplace: TEdit;
    chkCaseSensitive: TCheckBox;
    chkWholeWord: TCheckBox;
    btnFindNext: TButton;
    btnReplace: TButton;
    btnReplaceAll: TButton;
    btnClose: TButton;
    Bevel1: TBevel;
    lblStatus: TLabel;
    procedure btnFindNextClick(Sender: TObject);
    procedure btnReplaceClick(Sender: TObject);
    procedure btnReplaceAllClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  protected
    procedure DoShow; override;
  private
    FAction: TFindReplaceAction;
  public
    property Action: TFindReplaceAction read FAction;

    function GetFindText: string;
    function GetReplaceText: string;
    function GetCaseSensitive: boolean;
    function GetWholeWord: boolean;

    { Call once after the translation, before showing. }
    procedure FitTexts;
    procedure SetStatus(const S: string);
    procedure SetReplaceEnabled(const AEnabled: Boolean);
  end;

var
  frmFindReplace: TfrmFindReplace;

implementation

uses
  Math, uI18n, uBidiLayout, uFastFileScale;

{$R *.dfm}

{ Labels, check boxes and buttons follow the translated captions; the window
  grows when a language needs more room. }
procedure TfrmFindReplace.FitTexts;
var
  X, Y, L, W, I, Gap: Integer;
  Btns: array[0..3] of TButton;
  Bmp: TBitmap;
  BL: IInterface;

  function TextW(AFont: TFont; const S: string): Integer;
  begin
    Bmp.Canvas.Font.Assign(AFont);
    FfFixMeasureFont(Bmp.Canvas.Font, S);
    Result := Bmp.Canvas.TextWidth(StringReplace(S, '&', '', [rfReplaceAll]));
  end;

begin
  Bmp := TBitmap.Create;
  try
  Gap := FfPx(8);
  BL := BidiLayoutScope([Self]);
  { Not read from the labels: right-to-left, AutoSize already moved them. }
  L := FfPx(16);
  Btns[0] := btnFindNext;
  Btns[1] := btnReplace;
  Btns[2] := btnReplaceAll;
  Btns[3] := btnClose;
  W := 0;
  for I := 0 to 3 do
  begin
    Btns[I].Width := Max(FfPx(90), TextW(Btns[I].Font, Btns[I].Caption) + FfPx(24));
    Inc(W, Btns[I].Width + Gap);
  end;
  X := Max(FfPx(108), L + Gap +
    Max(TextW(lblFind.Font, lblFind.Caption), TextW(lblReplace.Font, lblReplace.Caption)));
  W := Max(W - Gap, Max(X - L + FfPx(260), FfPx(425)));
  if ClientWidth < W + 2 * L then
    ClientWidth := W + 2 * L;
  edtFind.SetBounds(X, edtFind.Top, L + W - X, edtFind.Height);
  edtReplace.SetBounds(X, edtReplace.Top, L + W - X, edtReplace.Height);
  lblFind.Left := L;
  lblReplace.Left := L;
  chkCaseSensitive.Left := L;
  Bevel1.SetBounds(L, Bevel1.Top, W, Bevel1.Height);
  chkCaseSensitive.Width := TextW(chkCaseSensitive.Font, chkCaseSensitive.Caption) + FfPx(24);
  chkWholeWord.Width := TextW(chkWholeWord.Font, chkWholeWord.Caption) + FfPx(24);
  X := chkCaseSensitive.Left + chkCaseSensitive.Width + FfPx(16);
  Y := chkCaseSensitive.Top;
  if X + chkWholeWord.Width > L + W then
  begin
    X := L;
    Y := Y + chkCaseSensitive.Height + FfPx(2);
  end;
  chkWholeWord.SetBounds(X, Y, chkWholeWord.Width, chkWholeWord.Height);
  X := L;
  for I := 0 to 2 do
  begin
    Btns[I].Left := X;
    Inc(X, Btns[I].Width + Gap);
  end;
  btnClose.Left := L + W - btnClose.Width;
  finally
    Bmp.Free;
  end;
end;

procedure TfrmFindReplace.DoShow;
begin
  { Search / replacement text is raw file content: keep it left-to-right. }
  BidiKeepLtr(edtFind);
  BidiKeepLtr(edtReplace);
  inherited DoShow;
end;

function TfrmFindReplace.GetFindText: string;
begin
  Result := edtFind.Text;
end;

function TfrmFindReplace.GetReplaceText: string;
begin
  Result := edtReplace.Text;
end;

function TfrmFindReplace.GetCaseSensitive: boolean;
begin
  Result := chkCaseSensitive.Checked;
end;

function TfrmFindReplace.GetWholeWord: boolean;
begin
  Result := chkWholeWord.Checked;
end;

procedure TfrmFindReplace.SetStatus(const S: string);
begin
  lblStatus.Caption := TrText(S);
end;

procedure TfrmFindReplace.SetReplaceEnabled(const AEnabled: Boolean);
begin
  btnReplace.Enabled := AEnabled;
  btnReplaceAll.Enabled := AEnabled;
  if not AEnabled then
    edtReplace.Color := clBtnFace
  else
    edtReplace.Color := clWindow;
end;

procedure TfrmFindReplace.btnFindNextClick(Sender: TObject);
begin
  if Trim(edtFind.Text) = '' then
  begin
    SetStatus('Enter search text.');
    Exit;
  end;
  FAction := fraFindNext;
  ModalResult := mrOk;
end;

procedure TfrmFindReplace.btnReplaceClick(Sender: TObject);
begin
  if not btnReplace.Enabled then
  begin
    SetStatus('Read-only session is enabled. Turn it off in Options to edit or save the file.');
    Exit;
  end;
  if Trim(edtFind.Text) = '' then
  begin
    SetStatus('Enter search text.');
    Exit;
  end;
  FAction := fraReplace;
  ModalResult := mrOk;
end;

procedure TfrmFindReplace.btnReplaceAllClick(Sender: TObject);
begin
  if not btnReplaceAll.Enabled then
  begin
    SetStatus('Read-only session is enabled. Turn it off in Options to edit or save the file.');
    Exit;
  end;
  if Trim(edtFind.Text) = '' then
  begin
    SetStatus('Enter search text.');
    Exit;
  end;
  FAction := fraReplaceAll;
  ModalResult := mrOk;
end;

procedure TfrmFindReplace.btnCloseClick(Sender: TObject);
begin
  FAction := fraClosed;
  ModalResult := mrCancel;
end;

procedure TfrmFindReplace.FormKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    FAction := fraClosed;
    ModalResult := mrCancel;
  end;
end;

end.
