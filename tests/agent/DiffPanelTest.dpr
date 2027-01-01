program DiffPanelTest;

{ Painel do diff entre dois arquivos (uDiffMergePanel/uDiffMergeView), sem o programa principal.
  "DiffPanelTest shots <pasta>" grava fotos da tela em alguns idiomas. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.IOUtils, System.Math,
  Vcl.Forms, Vcl.Buttons, Vcl.Controls, Vcl.Graphics, Vcl.Menus, Vcl.Imaging.pngimage,
  uPathEdit, uUserPrefs, Winapi.CommCtrl, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, uDiffRules, uDiffLegend, uKeyDiff, uKeyDiffPanel,
  uPatchApply, uFastMergeDlgs, uFastMergeLog, uI18nFastMerge,
  uI18n, uBidiLayout, uHugeDiff, uDiffMergeView, uDiffMergePanel, uDiffVersions, uFastMergeUI, uDiffExport, uDiffWatch,
  sSpeedButton;

function PrintWindow(Wnd: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external user32;

var
  Checks, Fails: Integer;
  Dir: string;
  F: TForm;
  P: TDiffMergePanel;
  Answers, Asked: string;

type
  THook = class
    Stages: string;
    Shown, Hidden, Updates, LastPct: Integer;
    CancelAt: Integer;
    StopSeen: Boolean;
    Escapes, Lost: Integer;
    OnRelease: TProc;
    { Colar: o texto vem daqui, e a area de transferencia de quem usa o computador nao e' tocada. }
    PasteEdit: TWinControl;
    PasteText: string;
    PasteOld: TWndMethod;
    Pastes: Integer;
    procedure PasteProc(var Msg: TMessage);
    procedure OnFile(const APath: string; AStage: Integer);
    procedure OnWait(AShow: Boolean; const ATitle, ADetail: string; APercent: Integer;
      var ACancel: Boolean);
    procedure OnEscape(Sender: TObject);
    procedure OnDeactivate(Sender: TObject);
  end;

  THostKeys = class(TfrmFastMerge);

procedure THook.OnFile(const APath: string; AStage: Integer);
begin
  Stages := Stages + IntToStr(AStage);
  if (AStage = 0) and Assigned(OnRelease) then OnRelease();
end;

procedure THook.OnEscape(Sender: TObject);
begin
  Inc(Escapes);
end;

procedure THook.PasteProc(var Msg: TMessage);
begin
  if Msg.Msg = WM_PASTE then
  begin
    Inc(Pastes);
    SendMessage(PasteEdit.Handle, EM_REPLACESEL, 1, LPARAM(PChar(PasteText)));
    Msg.Result := 1;
  end
  else
    PasteOld(Msg);
end;

procedure THook.OnDeactivate(Sender: TObject);
begin
  Inc(Lost);
end;

function HasButton(const ACaption: string): Boolean; forward;

procedure THook.OnWait(AShow: Boolean; const ATitle, ADetail: string; APercent: Integer;
  var ACancel: Boolean);
begin
  if not AShow then Inc(Hidden)
  else if ATitle <> '' then
  begin
    Inc(Shown);
    StopSeen := HasButton(TrText('Hub.Stop'));
  end;
  if not AShow then Exit;
  Inc(Updates);
  LastPct := Max(LastPct, APercent);
  ACancel := (CancelAt > 0) and (Updates >= CancelAt);
end;

function Part(const AName: string): Boolean;
begin
  Result := (ParamStr(1) = '') or (ParamStr(1) = 'all') or (ParamStr(1) = AName);
end;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if GetEnvironmentVariable('DPT_VERBOSE') <> '' then begin Writeln(AName); Flush(Output); end;
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

procedure Pump(AMs: Cardinal = 0);
var
  T: Cardinal;
begin
  T := GetTickCount;
  repeat
    Application.ProcessMessages;
    CheckSynchronize(1);
  until GetTickCount - T >= AMs;
end;

{ Um aviso inesperado esperaria um clique para sempre: mostra o texto e termina. }
procedure WatchModal(Wnd: HWND; Msg: UINT; Id: UINT_PTR; Time: DWORD); stdcall;
var
  I: Integer;
begin
  if Application.ModalLevel = 0 then Exit;
  if Answers <> '' then
  begin
    { 'y'/'n': Yes or No; upper case: with the box checked. }
    Asked := '';
    for I := 0 to Screen.ActiveCustomForm.ComponentCount - 1 do
      if Screen.ActiveCustomForm.Components[I] is TLabel then
        Asked := Asked + TLabel(Screen.ActiveCustomForm.Components[I]).Caption + #10;
    for I := 0 to Screen.ActiveCustomForm.ComponentCount - 1 do
      if (Screen.ActiveCustomForm.Components[I] is TCheckBox) and CharInSet(Answers[1], ['Y', 'N']) then
        TCheckBox(Screen.ActiveCustomForm.Components[I]).Checked := True;
    if CharInSet(Answers[1], ['Y', 'y']) then Screen.ActiveCustomForm.ModalResult := mrYes
    else Screen.ActiveCustomForm.ModalResult := mrNo;
    Delete(Answers, 1, 1);
    Exit;
  end;
  Writeln('MODAL ', Screen.ActiveCustomForm.ClassName, ' ', Screen.ActiveCustomForm.Caption);
  for I := 0 to Screen.ActiveCustomForm.ComponentCount - 1 do
    if Screen.ActiveCustomForm.Components[I] is TLabel then
      Writeln('  ', TLabel(Screen.ActiveCustomForm.Components[I]).Caption);
  Flush(Output);
  ExitProcess(3);
end;

procedure PutFile(const APath: string; const S: RawByteString);
var
  B: TBytes;
  T: Cardinal;
begin
  P.Model.CloseViews;
  SetLength(B, Length(S));
  if S <> '' then Move(S[1], B[0], Length(S));
  { Antivirus e indexador abrem por um instante o arquivo que acabou de mudar. Um arquivo que o
    proprio FastMerge deixasse aberto continuaria preso depois deste prazo, e o teste falharia. }
  T := GetTickCount;
  while True do
    try
      TFile.WriteAllBytes(APath, B);
      Break;
    except
      on E: Exception do
      begin
        if GetTickCount - T > 2000 then raise;
        Sleep(50);
      end;
    end;
end;

function GetFile(const APath: string): RawByteString;
var
  B: TBytes;
begin
  B := TFile.ReadAllBytes(APath);
  SetString(Result, PAnsiChar(B), Length(B));
end;

procedure CompareWait;
var
  T: Cardinal;
begin
  P.Compare;
  P.Model.WaitDone;
  T := GetTickCount;
  repeat
    Pump(200);
  until (P.Model.State <> hsRunning) or (GetTickCount - T > 20000);
  Pump(200);
end;

procedure Key(AKey: Word; AShift: TShiftState);
begin
  P.View.OnCommandKey(P.View, AKey, AShift);
  Pump;
end;

procedure WaitJob;
var
  T: Cardinal;
begin
  T := GetTickCount;
  repeat
    Pump(50);
  until not P.View.Busy or (GetTickCount - T > 20000);
  Check('job ended', not P.View.Busy);
end;

{ Linha da tela <-> linha do arquivo, com e sem linhas iguais escondidas. }
procedure CheckRows(const AName: string);
var
  Row, Last: Int64;
  R: TDvRow;
  S: THdSide;
  Next: array[THdSide] of Int64;
  Ok, Back: Boolean;
begin
  Next[hdLeft] := 1;
  Next[hdRight] := 1;
  Ok := True;
  Back := True;
  Row := 0;
  while Row < P.View.Total do
  begin
    Ok := Ok and P.View.Resolve(Row, R);
    if R.Kind = dvGap then
    begin
      Inc(Next[hdLeft], R.Hidden);
      Inc(Next[hdRight], R.Hidden);
    end
    else
      for S := hdLeft to hdRight do
        if R.Line[S] > 0 then
        begin
          Ok := Ok and (R.Line[S] = Next[S]);
          Inc(Next[S]);
          Back := Back and (P.View.RowOfLine(S, R.Line[S]) = Row);
        end;
    Inc(Row);
  end;
  for S := hdLeft to hdRight do
  begin
    Last := P.Model.EndLine(S);
    Ok := Ok and (Next[S] = Last + 1);
  end;
  Check(AName + ' rows', Ok);
  Check(AName + ' back', Back);
end;

function RandomPair(out L, R: RawByteString): Integer;
var
  I, N: Integer;
  T: RawByteString;
begin
  L := '';
  R := '';
  Result := 0;
  N := 1 + Random(120);
  for I := 1 to N do
  begin
    T := RawByteString('line ' + IntToStr(I) + ' value ' + IntToStr(Random(1000000)));
    case Random(12) of
      0: L := L + T + #13#10;
      1: R := R + T + #13#10;
      2: begin L := L + T + ' old'#13#10; R := R + T + ' new'#13#10; end;
    else
      L := L + T + #13#10;
      R := R + T + #13#10;
      Continue;
    end;
    Inc(Result);
  end;
end;

procedure TestRows;
var
  I, N, K: Integer;
  L, R: RawByteString;
begin
  for I := 1 to 40 do
  begin
    RandomPair(L, R);
    PutFile(Dir + 'a.txt', L);
    PutFile(Dir + 'b.txt', R);
    P.SetFiles(Dir + 'a.txt', Dir + 'b.txt');
    P.Compare;
    P.Model.WaitDone;
    P.View.Context := -1;
    P.View.Sync;
    CheckRows('all ' + IntToStr(I));
    P.View.Context := 3;
    CheckRows('context ' + IntToStr(I));
    N := 0;
    if P.View.GotoDiff(-2) then
    begin
      Inc(N);
      while P.View.GotoDiff(1) do Inc(N);
    end;
    Check('next visits all ' + IntToStr(I), N = P.Model.Count);
    K := 0;
    if P.View.GotoDiff(2) then
    begin
      Inc(K);
      while P.View.GotoDiff(-1) do Inc(K);
    end;
    Check('prev visits all ' + IntToStr(I), K = P.Model.Count);
    P.View.Context := -1;
  end;
end;

procedure TestMerge;
var
  L, R: RawByteString;
  H: THook;
  I: Integer;
  A, B: TDvRow;
begin
  H := THook.Create;
  try
    P.OnFile := H.OnFile;
    for I := 1 to 12 do
    begin
      repeat until RandomPair(L, R) > 0;
      PutFile(Dir + 'a.txt', L);
      PutFile(Dir + 'b.txt', R);
      P.SetFiles(Dir + 'a.txt', Dir + 'b.txt');
      CompareWait;
      P.View.GotoDiff(-2);
      Check('nothing pending', not P.HasPending);
      { Um a um com o teclado, como no WinMerge. }
      while P.View.SelectedBlocks(A, B) and (P.Model.Blocks[A.Block].Take = htNone) do
        if Odd(I) then Key(VK_RIGHT, [ssCtrl, ssAlt]) else Key(VK_LEFT, [ssCtrl, ssAlt]);
      Check('pending', P.HasPending);
      Key(Ord('Z'), [ssCtrl]);
      Key(Ord('Y'), [ssCtrl]);
      Key(Ord('S'), [ssCtrl]);
      WaitJob;
      Pump(200);
      if Odd(I) then Check('merged right', GetFile(Dir + 'b.txt') = L)
      else Check('merged left', GetFile(Dir + 'a.txt') = R);
      Check('no longer pending', not P.HasPending);
      Check('no differences left', P.Model.DiffTotal = 0);
      Check('no current difference', P.View.CurBlock < 0);
      Check('main window told', H.Stages <> '');
      { Quem foi solto tem de ser reaberto. }
      Check('released then reopened ' + H.Stages, (Pos('0', H.Stages) = 0) or (Pos('1', H.Stages) > 0));
      H.Stages := '';
    end;
    P.OnFile := nil;
  finally
    H.Free;
  end;
end;

procedure TestPartial;
begin
  { So' as linhas selecionadas de um bloco de tres. }
  PutFile(Dir + 'a.txt', 'x'#10'a1'#10'a2'#10'a3'#10'y'#10);
  PutFile(Dir + 'b.txt', 'x'#10'b1'#10'b2'#10'b3'#10'y'#10);
  P.SetFiles(Dir + 'a.txt', Dir + 'b.txt');
  CompareWait;
  P.View.GotoRow(P.View.RowOfLine(hdLeft, 3));
  P.View.Side := hdLeft;
  P.Model.TakeRows(0, 1, 0, 1, htLeft);
  P.View.Sync;
  CheckRows('partial');
  Key(Ord('S'), [ssCtrl]);
  WaitJob;
  Check('partial merge', GetFile(Dir + 'b.txt') = 'x'#10'b1'#10'a2'#10'b3'#10'y'#10);
end;

{ Caminho trocado sem comparar: salvar nao pode gravar no arquivo antigo. }
procedure TestPathGuard;
begin
  PutFile(Dir + 'a.txt', 'x'#10'a'#10);
  PutFile(Dir + 'b.txt', 'x'#10'b'#10);
  P.SetFiles(Dir + 'a.txt', Dir + 'b.txt');
  CompareWait;
  P.View.GotoDiff(-2);
  Key(VK_RIGHT, [ssAlt]);
  P.PathEdit(hdRight).Text := Dir + 'other.txt';
  Key(Ord('S'), [ssCtrl]);
  WaitJob;
  Check('other path not saved', GetFile(Dir + 'b.txt') = 'x'#10'b'#10);
  P.PathEdit(hdRight).Text := Dir + 'b.txt';
  Key(Ord('S'), [ssCtrl]);
  WaitJob;
  Check('same path saved', GetFile(Dir + 'b.txt') = 'x'#10'a'#10);
end;

function HasButton(const ACaption: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to P.ComponentCount - 1 do
    if (P.Components[I] is TSpeedButton) and (TSpeedButton(P.Components[I]).Caption = ACaption) then Exit(True);
end;

function LineAtCaret: Int64;
var
  R: TDvRow;
begin
  Result := 0;
  if P.View.Resolve(P.View.Caret, R) then Result := R.Line[P.View.Side];
end;

{ Trabalho demorado: aviso de espera aberto e fechado, com porcentagem; cancelar nao grava. }
procedure TestWait;
var
  H: THook;
  L: TStringBuilder;
  A, B: RawByteString;
  I, Calls: Integer;
  Last, Found: Int64;
  Good: Boolean;
begin
  L := TStringBuilder.Create;
  for I := 1 to 6000000 do L.Append('line ').Append(I).Append(' some plain text to fill the file').Append(#10);
  A := RawByteString(L.ToString);
  L.Free;
  B := A + 'end of the right file'#10;
  A := 'top of the left file'#10 + A;
  PutFile(Dir + 'a.txt', A);
  PutFile(Dir + 'b.txt', B);
  P.SetFiles(Dir + 'a.txt', Dir + 'b.txt');
  CompareWait;
  H := THook.Create;
  try
    P.OnWait := H.OnWait;
    P.WaitAfterMs := 0;
    { Copia inteira para outro lado (.bak liga a regravacao): cancelada, o original fica. }
    P.Backup := True;
    P.View.GotoDiff(-2);
    Key(VK_RIGHT, [ssAlt]);
    H.CancelAt := 1;
    Key(Ord('S'), [ssCtrl]);
    WaitJob;
    Check('wait shown once', (H.Shown = 1) and (H.Hidden = 1));
    Check('cancelled save keeps the file', GetFile(Dir + 'b.txt') = B);
    Check('still pending after cancel', P.HasPending);
    H.CancelAt := 0;
    Key(Ord('S'), [ssCtrl]);
    WaitJob;
    Check('wait closed again', (H.Shown = 2) and (H.Hidden = 2));
    Check('saved after retry', GetFile(Dir + 'b.txt') = 'top of the left file'#10 + B);
    { Procura: texto que so' existe antes do cursor (da' a volta); e texto que nao existe. }
    CompareWait;
    P.FindText := 'top of the left';
    P.View.GotoDiff(2);
    H.StopSeen := False;
    Key(VK_F3, []);
    WaitJob;
    Check('button says stop', H.StopSeen);
    Check('find wraps to line 1', LineAtCaret = 1);
    Check('button back to compare', not HasButton(TrText('Hub.Stop')));
    { Progresso da procura: sempre crescente e, com a volta, uma unica leitura do arquivo. }
    Calls := 0;
    Last := 0;
    Good := True;
    P.Model.FindText(hdLeft, 'not in this file', False, 3000000, True, Found, nil, True,
      procedure(const ADone, ATotal: Int64)
      begin
        Inc(Calls);
        if (ADone < Last) or (ADone > ATotal) then Good := False;
        Last := ADone;
      end);
    Check('find progress', Good and (Calls > 10) and (Found = 0) and
      (Last > P.Model.Info(hdLeft).Size div 10 * 9));
    Check('find reads once', Calls <= P.Model.Info(hdLeft).Size div (16 * 1024 * 1024) + 1);
    Check('overlay closed after find', (H.Shown = 3) and (H.Hidden = 3));
  finally
    P.Backup := False;
    P.OnWait := nil;
    H.Free;
  end;
end;

procedure TestInline;
var
  A, B: TArray<TDvSpan>;
begin
  DvInlineDiff('price = 100;', 'price = 200;', A, B);
  Check('inline word', (Length(A) = 1) and (A[0].A = 8) and (A[0].B = 11) and
    (Length(B) = 1) and (B[0].A = 8) and (B[0].B = 11));
  DvInlineDiff('a b c', 'a c', A, B);
  Check('inline removed', (Length(A) = 1) and (Length(B) = 0));
  DvInlineDiff('same', 'same', A, B);
  Check('inline same', (A = nil) and (B = nil));
  DvInlineDiff('', 'x', A, B);
  Check('inline empty', (A = nil) and (Length(B) = 1));
  { Fixed-width data: one endless word, from its first to its last change, as WinMerge does. }
  DvInlineDiff('020066102003648262005500100001155811032010009600020700005XXX0000',
    '020066102003245262005500100001155811032010009600020700005XXX0000', A, B);
  Check('inline long word', (Length(A) = 1) and (A[0].A = 12) and (A[0].B = 15) and
    (Length(B) = 1) and (B[0].A = 12) and (B[0].B = 15));
  DvInlineDiff('08480397421847624788937940979748989342899734471364743281',
    '04260397421847624788937940979756522342899734471364743281', A, B);
  Check('inline two fields', (Length(A) = 1) and (A[0].A = 1) and (A[0].B = 35) and
    (Length(B) = 1) and (B[0].A = 1) and (B[0].B = 35));
  DvInlineDiff('ab12cdefghijklmnopqrstuvwxyz0123456789 k=200, zz',
    'ab34cdefghijklmnopqXstuvwxyz0123456789 k=300, zz', A, B);
  Check('inline fields of two words', (Length(A) = 2) and (A[0].A = 2) and (A[0].B = 20) and
    (A[1].A = 41) and (A[1].B = 42) and (Length(B) = 2));
  DvInlineDiff('0200661020036482620055001000011558110320100', '02006610200348262005500100001155811032010', A, B);
  Check('inline long word, other size', (Length(A) = 1) and (A[0].A >= 11) and (Length(B) <= 1));
end;

{ A linha que sobra num bloco alterado tem cor propria; a so' inserida ou excluida, nao. }
procedure TestExtraLine;
var
  B: TBitmap;

  function Count(AColor: TColor): Integer;
  var
    X, Y: Integer;
    L: PRGBQuad;
    C: TColor;
    O: TPoint;
  begin
    Result := 0;
    { So' os paineis: a legenda mostra todas as cores. }
    O := F.ScreenToClient(P.View.ClientToScreen(Point(0, 0)));
    for Y := O.Y to Min(B.Height, O.Y + P.View.Height) - 1 do
    begin
      L := B.ScanLine[Y];
      for X := 0 to B.Width - 1 do
      begin
        C := RGB(L.rgbRed, L.rgbGreen, L.rgbBlue);
        if C = AColor then Inc(Result);
        Inc(L);
      end;
    end;
  end;

  procedure Grab;
  begin
    Pump(100);
    B.SetSize(F.ClientWidth, F.ClientHeight);
    B.Canvas.Lock;
    PrintWindow(F.Handle, B.Canvas.Handle, 1);
    B.Canvas.Unlock;
    GdiFlush;
  end;

  procedure Snap(const ALeft, ARight: RawByteString);
  begin
    PutFile(Dir + 'x1.txt', ALeft);
    PutFile(Dir + 'x2.txt', ARight);
    P.SetFiles(Dir + 'x1.txt', Dir + 'x2.txt');
    CompareWait;
    P.View.GotoDiff(-2);
    Grab;
  end;

begin
  B := TBitmap.Create;
  try
    B.PixelFormat := pf32bit;
    { Bloco 0: uma linha alterada (atual). Bloco 1: duas por tres. }
    Snap('one'#10'k1'#10'aaaa'#10'bbbb'#10'k2'#10, 'two'#10'k1'#10'cccc'#10'dddd'#10'extra line'#10'k2'#10);
    Check('extra line colour', Count(cDvExtra) > 200);
    Check('extra line not selected', Count(cDvSelExtra) = 0);
    { Do outro lado, no bloco atual. }
    Snap('k1'#10'cccc'#10'dddd'#10'extra line'#10'k2'#10, 'k1'#10'aaaa'#10'bbbb'#10'k2'#10);
    Check('extra line selected', Count(cDvSelExtra) > 200);
    { So' inserida e so' excluida: amarelo, como antes. }
    Snap('k1'#10'k2'#10'gone'#10'k3'#10, 'k1'#10'new'#10'k2'#10'k3'#10);
    Check('plain insert and delete', (P.View.Model.DiffTotal = 2) and (Count(cDvExtra) = 0) and
      (Count(cDvSelExtra) = 0) and (Count(cDvDiff) > 200));
    { Decisao pendente continua verde. }
    Snap('k1'#10'aaaa'#10'k2'#10, 'k1'#10'cccc'#10'extra line'#10'k2'#10);
    P.Model.TakeBlocks(0, 0, htRight);
    P.View.Sync;
    Grab;
    Check('pending has no extra', (Count(cDvPending) > 200) and (Count(cDvExtra) = 0) and
      (Count(cDvSelExtra) = 0));
    P.Model.Undo;
    P.View.Sync;
  finally
    B.Free;
  end;
end;

{ Em arabe/hebraico cada caminho continua acima do seu painel. }
procedure TestRtl;
begin
  SetCurrentLanguage(alHebrew);
  P.SetFiles('', '');
  P.ApplyLanguage;
  BidiApplyForm(F);
  Check('rtl first pass', P.PathEdit(hdLeft).Left < P.PathEdit(hdRight).Left);
  P.DoLayout;
  BidiApplyForm(F);
  Check('rtl sides stay', P.PathEdit(hdLeft).Left < P.PathEdit(hdRight).Left);
  SetCurrentLanguage(alPortuguese);
  P.ApplyLanguage;
  BidiApplyForm(F);
end;

procedure TestVersions;
var
  L: TStringList;
begin
  Check('stem copy', DiffVersionStem('data (2).csv') = DiffVersionStem('data.csv'));
  Check('stem bak', DiffVersionStem('data.csv.20260102_030405.bak') = 'data');
  Check('stem date', DiffVersionStem('data_2026-01-02.csv') = 'data');
  Check('stem version', DiffVersionStem('Data-v2.csv') = 'data');
  Check('stem other', DiffVersionStem('database.csv') <> 'data');
  Check('stem number only', DiffVersionStem('2026.csv') <> '');
  PutFile(Dir + 'sales.csv', '1');
  PutFile(Dir + 'sales_old.csv', '1');
  PutFile(Dir + 'sales.csv.bak', '1');
  PutFile(Dir + 'salesman.csv', '1');
  L := TStringList.Create;
  try
    DiffSimilarFiles(Dir + 'sales.csv', L);
    Check('similar', L.Count = 2);
    DiffPairsClear;
    DiffPairAdd(Dir + 'sales.csv', Dir + 'sales_old.csv');
    DiffPairAdd(Dir + 'sales.csv.bak', Dir + 'sales.csv');
    DiffPairAdd(Dir + 'sales_old.csv', Dir + 'sales.csv');
    DiffPairsOf(Dir + 'sales.csv', L);
    Check('pairs', (L.Count = 2) and SameText(L[0], Dir + 'sales_old.csv'));
    P.SetFiles(Dir + 'sales.csv', '');
    DiffPairsClear;
    DiffPairsOf(Dir + 'sales.csv', L);
    Check('pairs cleared', L.Count = 0);
  finally
    L.Free;
  end;
end;

{ A aba FastMerge: arquivo aberto a' esquerda, teclas, idioma e nome igual em todos. }
procedure TestHost;
var
  M: TfrmFastMerge;
  H: THook;
  Old: TDiffMergePanel;
  L: TAppLanguage;
  K: Word;
  First: Int64;
begin
  PutFile(Dir + 'h1.txt', 'a'#10'b'#10'c'#10'd'#10'e'#10);
  PutFile(Dir + 'h2.txt', 'a'#10'X'#10'c'#10'Y'#10'e'#10);
  H := THook.Create;
  M := TfrmFastMerge.CreateHosted(nil, F, Dir + 'h1.txt');
  Old := P;
  try
    M.OnEscapeEmbedded := H.OnEscape;
    Check('host left file', SameText(M.Panel.PathEdit(hdLeft).Text, Dir + 'h1.txt'));
    Check('host fills tab', (M.Parent = F) and (M.ClientWidth = F.ClientWidth));
    P := M.Panel;
    P.ReviewSave := False;
    P.PathEdit(hdRight).Text := Dir + 'h2.txt';
    CompareWait;
    Check('host compared', P.Model.State = hsDone);
    P.View.GotoDiff(-2);
    First := P.View.CurBlock;
    K := VK_F8;
    THostKeys(M).KeyDown(K, []);
    Check('F8 next', (K = 0) and (P.View.CurBlock <> First));
    K := VK_F7;
    THostKeys(M).KeyDown(K, []);
    Check('F7 previous', (K = 0) and (P.View.CurBlock = First));
    K := VK_ESCAPE;
    THostKeys(M).KeyDown(K, []);
    Check('Esc asks to close', (K = 0) and (H.Escapes = 1));
    Check('nothing pending', M.ConfirmDiscard);
    for L := Low(TAppLanguage) to High(TAppLanguage) do
    begin
      SetCurrentLanguage(L);
      M.Perform(WM_FF_LANGUAGE_CHANGED, 0, 0);
      Check('hint ' + IntToStr(Ord(L)), (Pos('FastMerge: ', FastMergeHint) = 1) and
        (Pos('FastMerge.Desc', FastMergeHint) = 0) and HasButton(TrText('DiffX.Compare')));
    end;
  finally
    SetCurrentLanguage(alPortuguese);
    P := Old;
    M.Free;
    H.Free;
  end;
end;

procedure Shot(const AName: string);
var
  B: TBitmap;
  G: TPngImage;
begin
  Pump(300);
  B := TBitmap.Create;
  G := TPngImage.Create;
  try
    B.SetSize(F.ClientWidth, F.ClientHeight);
    B.Canvas.Lock;
    PrintWindow(F.Handle, B.Canvas.Handle, 1);
    B.Canvas.Unlock;
    G.Assign(B);
    G.SaveToFile(IncludeTrailingPathDelimiter(ParamStr(2)) + AName + '.png');
  finally
    G.Free;
    B.Free;
  end;
end;

procedure Shots;
var
  I: Integer;
  L, R, T: string;
begin
  L := '';
  R := '';
  for I := 1 to 400 do
  begin
    T := '2026-05-' + Format('%.2d', [1 + I mod 28]) + ' INFO cliente=' + IntToStr(1000 + I) +
      ' a'#$00E7#$00E3'o=gravar valor=' + IntToStr(I * 37);
    if I mod 23 = 0 then
    begin
      L := L + T + ' status=ok'#13#10;
      R := R + StringReplace(T, 'gravar', 'apagar', []) + ' status=erro'#13#10;
    end
    else if I mod 41 = 0 then L := L + T + #13#10
    else if I mod 53 = 0 then R := R + T + #13#10 + T + #13#10
    else
    begin
      L := L + T + #13#10;
      R := R + T + #13#10;
    end;
  end;
  PutFile(Dir + 'clientes.log', UTF8Encode(#$FEFF + L));
  PutFile(Dir + 'clientes_v2.log', UTF8Encode(#$FEFF + R));
  P.SetFiles(Dir + 'clientes.log', Dir + 'clientes_v2.log');
  P.ApplyLanguage;
  CompareWait;
  Shot('ao_abrir');
  P.View.GotoDiff(1);
  Shot('pt');
  Key(VK_RIGHT, [ssAlt]);
  Key(VK_DOWN, [ssAlt]);
  Key(VK_LEFT, [ssAlt]);
  Key(VK_SPACE, []);
  Shot('pt_modificado');
  P.View.HideSeen := True;
  Shot('pt_revisada_escondida');
  P.View.HideSeen := False;
  P.View.Context := 3;
  P.ApplyLanguage;
  Shot('pt_so_diferencas');
  F.Width := 760;
  Shot('pt_estreito');
  PutFile(Dir + 'clientes.log', GetFile(Dir + 'clientes.log') + 'x');
  Pump(1200);
  F.Width := 560;
  Shot('pt_aviso_560');
  F.Width := 1000;
  Shot('pt_aviso_1000');
  F.Width := 1200;
  SetCurrentLanguage(alGerman);
  P.ApplyLanguage;
  Shot('de');
  SetCurrentLanguage(alArabic);
  P.ApplyLanguage;
  BidiApplyForm(F);
  Shot('ar');
  P.ClearAll;
end;

{ --- legenda, edicao direta, ferramentas -------------------------------------------- }

procedure CheckLegend(const AName: string);
var
  I, J: Integer;
  R, Q: TRect;
  Ok: Boolean;
begin
  Ok := P.Legend.Visible and (P.Legend.Top >= P.View.Top + P.View.Height) and
    (P.Legend.Top + P.Legend.Height <= P.ClientHeight);
  for I := 0 to P.Legend.ItemCount - 1 do
  begin
    R := P.Legend.ItemRect(I);
    Ok := Ok and (R.Left >= 0) and (R.Right <= P.Legend.Width) and (R.Bottom <= P.Legend.Height);
    for J := 0 to I - 1 do Ok := Ok and not IntersectRect(Q, R, P.Legend.ItemRect(J));
  end;
  Check('legend fits ' + AName, Ok);
end;

{ Botoes da barra: dentro da tela e sem sobrepor. }
procedure CheckBar(const AName: string);
var
  I, J: Integer;
  L: TArray<TControl>;
  Q: TRect;
  Ok: Boolean;
begin
  L := nil;
  for I := 0 to P.ControlCount - 1 do
    if P.Controls[I].Visible and not (P.Controls[I] is TKeyDiffPanel) then L := L + [P.Controls[I]];
  Ok := True;
  for I := 0 to High(L) do
  begin
    if (L[I].Left < 0) or (L[I].Left + L[I].Width > P.ClientWidth) then Ok := False;
    for J := 0 to I - 1 do
      if IntersectRect(Q, L[I].BoundsRect, L[J].BoundsRect) then Ok := False;
  end;
  Check('bar fits ' + AName, Ok);
end;

procedure TestLegend;
var
  L: TAppLanguage;
  W, I: Integer;
  C: THdKindCounts;
  R: TDvRow;

  procedure Click(const AText: string);
  var
    J: Integer;
    Q: TRect;
  begin
    for J := 0 to P.Legend.ItemCount - 1 do
      if Pos(AText, P.Legend.ItemText(J)) = 1 then
      begin
        Q := P.Legend.ItemRect(J);
        P.Legend.Perform(WM_LBUTTONDOWN, 0, MakeLParam(Q.Left + 5, Q.Top + 5));
        P.Legend.Perform(WM_LBUTTONUP, 0, MakeLParam(Q.Left + 5, Q.Top + 5));
        Pump;
        Exit;
      end;
    Check('legend item ' + AText, False);
  end;

begin
  PutFile(Dir + 'g1.txt', 'k1'#10'aaaa'#10'k2'#10'gone'#10'k3'#10'k4'#10);
  PutFile(Dir + 'g2.txt', 'k1'#10'bbbb'#10'k2'#10'k3'#10'new'#10'k4'#10);
  P.SetFiles(Dir + 'g1.txt', Dir + 'g2.txt');
  CompareWait;
  C := P.Model.KindCounts;
  Check('kinds', (C[hkChanged] = 1) and (C[hkOnlyLeft] = 1) and (C[hkOnlyRight] = 1));
  for L := Low(TAppLanguage) to High(TAppLanguage) do
  begin
    SetCurrentLanguage(L);
    P.ApplyLanguage;
    for W in [1200, 800, 640] do
    begin
      F.Width := W;
      Pump;
      CheckLegend(IntToStr(Ord(L)) + ' ' + IntToStr(W));
      CheckBar(IntToStr(Ord(L)) + ' ' + IntToStr(W));
    end;
  end;
  SetCurrentLanguage(alEnglish);
  P.ApplyLanguage;
  F.Width := 1200;
  Pump;
  Click('Only on the right');
  Check('legend goes', P.View.Resolve(P.View.Caret, R) and (R.Kind = dvBlock) and
    (P.Model.Blocks[R.Block].Kind = hkOnlyRight));
  Click('Only on the left');
  Check('legend wraps around', P.View.Resolve(P.View.Caret, R) and (P.Model.Blocks[R.Block].Kind = hkOnlyLeft));
  { Bloco movido: aparece e leva 'a outra ponta. }
  PutFile(Dir + 'g1.txt', 'moved line one'#10'moved line two'#10'moved line three'#10'k1'#10'k2'#10'k3'#10'k4'#10);
  PutFile(Dir + 'g2.txt', 'k1'#10'k2'#10'k3'#10'k4'#10'moved line one'#10'moved line two'#10'moved line three'#10);
  CompareWait;
  Check('moved counted', P.Model.KindCounts[hkMoved] = 2);
  Click('Moved');
  I := P.View.CurBlock;
  P.View.GotoMoved;
  Check('moved other end', (P.View.CurBlock <> I) and (P.Model.Blocks[P.View.CurBlock].Kind = hkMoved));
  SetCurrentLanguage(alPortuguese);
  P.ApplyLanguage;
end;

{ Ao comparar nada fica selecionado; a opcao vai para a primeira diferenca; Ctrl+D limpa. }
procedure TestSelect;
var
  A, B: TDvRow;
  Panel, Second: TDiffMergePanel;

  procedure ClickRow(ARow: Integer; AShift: Boolean = False);
  var
    H, K: Integer;
    M: TBitmap;
  begin
    M := TBitmap.Create;
    try
      M.Canvas.Font.Assign(P.View.Font);
      H := M.Canvas.TextHeight('Wg') + 2;
    finally
      M.Free;
    end;
    if AShift then K := MK_SHIFT else K := 0;
    P.View.Perform(WM_LBUTTONDOWN, K, MakeLParam(P.View.Width - 60, ARow * H + H div 2));
    P.View.Perform(WM_LBUTTONUP, K, MakeLParam(P.View.Width - 60, ARow * H + H div 2));
    Pump;
  end;

  { As opcoes do menu, pelo texto. }
  procedure Pick(const AKey: string; out AChecked, AEnabled: Boolean; AClick: Boolean);
  var
    M: TPopupMenu;
    I, J: Integer;
  begin
    AChecked := False;
    AEnabled := False;
    P.FillOptions;
    for I := 0 to P.ComponentCount - 1 do
      if P.Components[I] is TPopupMenu then
      begin
        M := TPopupMenu(P.Components[I]);
        for J := 0 to M.Items.Count - 1 do
          if Pos(TrText(AKey), StringReplace(M.Items[J].Caption, '&', '', [rfReplaceAll])) = 1 then
          begin
            AChecked := M.Items[J].Checked;
            AEnabled := M.Items[J].Enabled;
            if AClick then M.Items[J].Click;
            Exit;
          end;
      end;
    Check('menu item ' + AKey, False);
  end;

var
  C, E: Boolean;
begin
  { A primeira linha ja' e' uma diferenca. }
  PutFile(Dir + 's1.txt', 'a'#10'b'#10'c'#10'd'#10'e'#10);
  PutFile(Dir + 's2.txt', 'X'#10'b'#10'c'#10'Y'#10'e'#10);
  P.SetFiles(Dir + 's1.txt', Dir + 's2.txt');
  Pick('FMx.GoFirst', C, E, False);
  if C then Pick('FMx.GoFirst', C, E, True);
  CompareWait;
  Check('opens without selection', not P.View.HasSelection and (P.View.CurBlock < 0) and
    (P.View.Caret = 0) and not P.View.SelectedBlocks(A, B));
  P.View.Repaint;
  Check('cursor line at the bottom', (P.View.DetailText(hdLeft) = 'a') and (P.View.DetailText(hdRight) = 'X'));
  Pick('FMx.Deselect', C, E, False);
  Check('clear is off without selection', not E);
  Key(VK_RIGHT, [ssAlt]);
  Check('copy without selection does nothing', not P.HasPending);
  Key(VK_F8, []);
  Check('next is the first one', P.View.HasSelection and (P.View.CurBlock = 0));
  Key(VK_F8, []);
  Check('then the second', P.View.CurBlock = 1);
  Key(Ord('D'), [ssCtrl]);
  Check('Ctrl+D clears', not P.View.HasSelection and (P.View.CurBlock < 0) and (P.View.Caret = 3));
  P.View.Sync;
  Check('still clear after sync', P.View.CurBlock < 0);
  P.View.Context := 3;
  P.View.Context := -1;
  Check('still clear after context', not P.View.HasSelection and (P.View.Caret = 3));
  Key(VK_F8, []);
  Check('next from there', P.View.CurBlock = 1);
  Key(Ord('A'), [ssCtrl]);
  Check('select all', P.View.SelLast - P.View.SelFirst = P.View.Total - 1);
  Pick('FMx.Deselect', C, E, True);
  Check('menu clears', E and not P.View.HasSelection and (P.View.SelFirst = P.View.SelLast));
  ClickRow(0);
  Check('click selects', P.View.HasSelection and (P.View.CurBlock = 0));
  Key(Ord('D'), [ssCtrl]);
  ClickRow(3, True);
  Check('shift click after clear is one line', (P.View.SelFirst = 3) and (P.View.SelLast = 3) and (P.View.CurBlock = 1));
  Key(VK_RIGHT, [ssAlt]);
  Check('copy after click', P.HasPending);
  Key(Ord('Z'), [ssCtrl]);
  { A opcao, guardada para a proxima vez. }
  Pick('FMx.GoFirst', C, E, True);
  Check('option was off', not C);
  CompareWait;
  Check('option goes to the first', P.View.HasSelection and (P.View.CurBlock = 0));
  Panel := P;
  Second := TDiffMergePanel.Create(F);
  try
    Second.Parent := F;
    P := Second;
    Pick('FMx.GoFirst', C, E, False);
    Check('option is kept', C);
  finally
    P := Panel;
  P.ReviewSave := False;
    Second.Free;
  end;
  Pick('FMx.GoFirst', C, E, True);
  Pick('FMx.GoFirst', C, E, False);
  Check('option off again', not C);
end;

{ Barra com texto, posicao, menus, descricao na linha de estado e a marca [Modificado]. }
procedure TestToolbar;
var
  L: TAppLanguage;
  W, I: Integer;

  function Btn(const AText: string): TsSpeedButton;
  var
    J: Integer;
  begin
    for J := 0 to P.ControlCount - 1 do
      if (P.Controls[J] is TsSpeedButton) and (Pos(AText, TsSpeedButton(P.Controls[J]).Caption) > 0) then
        Exit(TsSpeedButton(P.Controls[J]));
    Check('button ' + AText, False);
    Result := nil;
  end;

  function Status(const AText: string): Boolean;
  var
    J: Integer;
  begin
    Result := False;
    for J := 0 to P.ControlCount - 1 do
      if (P.Controls[J] is TLabel) and (Pos(AText, TLabel(P.Controls[J]).Caption) > 0) and
        (P.Controls[J].Top > P.View.Top) then Exit(True);
  end;

  procedure Pick(const AKey: string);
  var
    M: TPopupMenu;
    I, J: Integer;
  begin
    for I := 0 to P.ComponentCount - 1 do
      if P.Components[I] is TPopupMenu then
      begin
        M := TPopupMenu(P.Components[I]);
        for J := 0 to M.Items.Count - 1 do
          if Pos(TrText(AKey), StringReplace(M.Items[J].Caption, '&', '', [rfReplaceAll])) = 1 then
          begin
            M.Items[J].Click;
            Exit;
          end;
      end;
    Check('menu item ' + AKey, False);
  end;

begin
  SetCurrentLanguage(alEnglish);
  P.ApplyLanguage;
  PutFile(Dir + 'n1.txt', 'a'#10'b'#10'c'#10'd'#10'e'#10'f'#10);
  PutFile(Dir + 'n2.txt', 'X'#10'b'#10'Y'#10'd'#10'Z'#10'f'#10);
  P.SetFiles(Dir + 'n1.txt', Dir + 'n2.txt');
  CompareWait;
  Check('position without selection', Btn('/ 3').Caption = #$2013' / 3 '#$25BE);
  Check('not modified', (P.ModifiedText(hdLeft) = '') and (P.ModifiedText(hdRight) = ''));
  Btn('Copy to the right').Click;
  Check('copy asks for a difference', not P.HasPending and Status(TrText('FMx.PickDiff')));
  Btn(TrText('FMx.Next')).Click;
  Check('next button', (P.View.CurBlock = 0) and (Btn('/ 3').Caption = '1 / 3 '#$25BE));
  Btn(TrText('FMx.Next')).Click;
  Btn(TrText('FMx.Prev')).Click;
  Check('previous button', P.View.CurBlock = 0);
  P.FillNavMenu;
  Pick('DiffX.Last');
  Check('last in the menu', (P.View.CurBlock = 2) and (Btn('/ 3').Caption = '3 / 3 '#$25BE));
  P.FillNavMenu;
  Pick('DiffX.First');
  Check('first in the menu', P.View.CurBlock = 0);
  Btn('Copy to the right').Perform(CM_MOUSEENTER, 0, 0);
  Check('status explains the button', Status(TrText('DiffX.ToRight') + ' (Alt'));
  Btn('Copy to the right').Click;
  Check('status back after the click', not Status(TrText('DiffX.ToRight') + ' (Alt'));
  Check('right modified', (P.ModifiedText(hdLeft) = '') and
    (P.ModifiedText(hdRight) = '[Modified] '#$2013' n2.txt'));
  P.FillCopyMenu;
  Pick('DiffX.AllLeft');
  Check('left modified by copy all', (P.ModifiedText(hdLeft) = '[Modified] '#$2013' n1.txt') and
    (P.ModifiedText(hdRight) = ''));
  for L := Low(TAppLanguage) to High(TAppLanguage) do
  begin
    SetCurrentLanguage(L);
    P.ApplyLanguage;
    for W in [1900, 1200, 800, 640] do
    begin
      F.Width := W;
      Pump;
      Check('bar right below the files ' + IntToStr(Ord(L)) + ' ' + IntToStr(W),
        Btn('/ 3').Top < P.PathEdit(hdLeft).Top + 3 * P.PathEdit(hdLeft).Height);
      CheckBar('modified ' + IntToStr(Ord(L)) + ' ' + IntToStr(W));
      Check('panes keep room ' + IntToStr(Ord(L)) + ' ' + IntToStr(W), P.View.Height > P.ClientHeight div 2);
    end;
  end;
  SetCurrentLanguage(alEnglish);
  P.ApplyLanguage;
  F.Width := 1200;
  for I := 1 to 2 do Key(Ord('Z'), [ssCtrl]);
  Check('undo clears the mark', (P.ModifiedText(hdLeft) = '') and (P.ModifiedText(hdRight) = ''));
  P.View.GotoDiff(-2);
  Key(VK_LEFT, [ssAlt]);
  Check('left modified', P.ModifiedText(hdLeft) <> '');
  Key(Ord('S'), [ssCtrl]);
  WaitJob;
  Check('save clears the mark', P.ModifiedText(hdLeft) = '');
  Key(VK_F8, []);
  P.FillCopyMenu;
  Pick('DiffX.ToRightNext');
  Check('copy and next', P.HasPending and (P.ModifiedText(hdRight) <> ''));
  P.ClearAll;
  Check('clear all removes the mark', P.ModifiedText(hdRight) = '');
  SetCurrentLanguage(alPortuguese);
  P.ApplyLanguage;
end;

procedure EditLine;
begin
  P.View.OnEditLine(P.View);
  Pump;
end;

function EditorOf: TEdit;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to P.View.ControlCount - 1 do
    if P.View.Controls[I] is TEdit then Result := TEdit(P.View.Controls[I]);
end;

procedure TestLineEdit;
var
  E: TEdit;
  Big: RawByteString;
  I: Integer;
  T: Cardinal;

  procedure Send(AKey: Word);
  begin
    E := EditorOf;
    if Assigned(E) then E.Perform(CN_KEYDOWN, AKey, 0);
    Pump(30);
  end;

begin
  PutFile(Dir + 'e1.txt', 'k1'#10'aaaa'#10'k2'#10'k3'#10);
  PutFile(Dir + 'e2.txt', 'k1'#10'bbbb'#10'k2'#10'k3'#10);
  P.SetFiles(Dir + 'e1.txt', Dir + 'e2.txt');
  CompareWait;
  P.View.Side := hdRight;
  P.View.GotoRow(1);
  EditLine;
  E := EditorOf;
  Check('editor opens', P.View.Editing and Assigned(E) and (E.Text = 'bbbb'));
  Check('editor inside', Assigned(E) and (E.Left >= P.View.Width div 2 - 60) and (E.Left + E.Width <= P.View.Width));
  E.Text := 'cccc';
  Send(VK_ESCAPE);
  Check('esc discards', not P.View.Editing and not (P.Model.PendingCount(hdRight) > 0));
  EditLine;
  EditorOf.Text := 'b'#$00E7'bb';
  Send(VK_DOWN);
  Check('down confirms and edits next', (P.Model.PendingCount(hdRight) > 0) and P.View.Editing and (EditorOf.Text = 'k2'));
  EditorOf.Text := 'K2 new';
  Send(VK_RETURN);
  Check('enter confirms', not P.View.Editing);
  Key(Ord('S'), [ssCtrl]);
  WaitJob;
  Check('edit saved', GetFile(Dir + 'e2.txt') = 'k1'#10'b'#$E7'bb'#10'K2 new'#10'k3'#10);
  Check('edit other side untouched', GetFile(Dir + 'e1.txt') = 'k1'#10'aaaa'#10'k2'#10'k3'#10);
  { Sair no meio da edicao vale como confirmar, antes de qualquer comando. }
  CompareWait;
  P.View.Side := hdLeft;
  P.View.GotoRow(3);
  EditLine;
  EditorOf.Text := 'k3 changed';
  P.View.GotoRow(0);
  Pump;
  Check('moving confirms', not P.View.Editing and (P.Model.PendingCount(hdLeft) > 0));
  P.Model.Undo;
  P.View.Sync;
  { Fechar com o campo aberto nao pode falhar. }
  Big := '';
  for I := 1 to 3000 do Big := Big + 'line ' + AnsiString(IntToStr(I)) + #10;
  PutFile(Dir + 'e1.txt', Big);
  CompareWait;
  P.View.GotoRow(0);
  EditLine;
  T := GetTickCount;
  P.View.EndEdit(False);
  Check('close quick', GetTickCount - T < 1000);
end;

procedure WaitKey;
var
  T: Cardinal;
begin
  T := GetTickCount;
  repeat
    Pump(20);
  until not P.KeyBusy or (GetTickCount - T > 20000);
end;

procedure TestKeyPanel;
var
  O: TKeyOptions;
  L: TAppLanguage;
  W, I, J: Integer;
  Ok: Boolean;
  C: TControl;
  Q: TRect;
  Buf: array[0..255] of Char;
  It: TLVItem;

  function Cell(AList: TListView; ARow, ACol: Integer): string;
  begin
    FillChar(It, SizeOf(It), 0);
    It.iSubItem := ACol;
    It.pszText := Buf;
    It.cchTextMax := Length(Buf);
    Buf[0] := #0;
    SendMessage(AList.Handle, LVM_GETITEMTEXT, ARow, LPARAM(@It));
    Result := Buf;
  end;

begin
  PutFile(Dir + 'c1.csv', 'id;name;value'#10'1;Ana;10,00'#10'2;Bia;20'#10'3;Caio;30'#10'4;Davi;40'#10);
  PutFile(Dir + 'c2.csv', 'id;name;value'#10'4;Davi;41'#10'2;Bia;20'#10'1;Ana;10,0'#10'5;Eva;50'#10);
  P.SetFiles(Dir + 'c1.csv', Dir + 'c2.csv');
  O := Default(TKeyOptions);
  O.Rules := TDiffRules.Default;
  O.Rules.Header := True;
  O.Rules.ByValue := True;
  O.Key := 'id';
  P.StartKeyCompare(O);
  WaitKey;
  Check('key mode', P.KeyMode and P.KeyPanel.Visible and not P.View.Visible);
  Check('key count', (P.KeyPanel.List.Items.Count = 3) and (P.KeyDiff.Same = 2));
  P.KeyPanel.Filter.ItemIndex := 1;
  P.KeyPanel.Filter.OnChange(nil);
  Pump(50);
  Check('key filter', P.KeyPanel.List.Items.Count = 1);
  Check('key cells', (Cell(P.KeyPanel.List, 0, 1) = '4') and (Cell(P.KeyPanel.List, 0, 2) = 'value') and
    (Cell(P.KeyPanel.List, 0, 3) = '5') and (Cell(P.KeyPanel.List, 0, 4) = '2'));
  Check('key detail', (P.KeyPanel.Detail.Items.Count = 3) and (Cell(P.KeyPanel.Detail, 2, 0) = 'value') and
    (Cell(P.KeyPanel.Detail, 2, 1) = '40') and (Cell(P.KeyPanel.Detail, 2, 2) = '41'));
  for L := Low(TAppLanguage) to High(TAppLanguage) do
  begin
    SetCurrentLanguage(L);
    P.ApplyLanguage;
    for W in [1200, 800, 640] do
    begin
      F.Width := W;
      Pump;
      Ok := True;
      for I := 0 to P.KeyPanel.ControlCount - 1 do
      begin
        C := P.KeyPanel.Controls[I];
        Ok := Ok and (C.Left >= 0) and (C.Left + C.Width <= P.KeyPanel.ClientWidth) and
          (C.Top + C.Height <= P.KeyPanel.ClientHeight);
        for J := 0 to I - 1 do
          if IntersectRect(Q, C.BoundsRect, P.KeyPanel.Controls[J].BoundsRect) then Ok := False;
      end;
      Check(Format('key layout %d %d', [Ord(L), W]), Ok);
    end;
  end;
  SetCurrentLanguage(alPortuguese);
  P.ApplyLanguage;
  F.Width := 1200;
  { Ir para a linha: compara por linhas e para nela. }
  P.KeyPanel.List.OnDblClick(nil);
  P.Model.WaitDone;
  Pump(500);
  Check('key goto', not P.KeyMode and P.View.Visible and (P.View.Side = hdLeft) and (LineAtCaret = 5));
  { Sair do modo por chave solta os arquivos. }
  P.Model.CloseViews;
  Check('files free', DeleteFile(Dir + 'c1.csv') and DeleteFile(Dir + 'c2.csv'));
end;

procedure TestTools;
var
  R: THdMergeRule;
  T: string;
  Ru: TDiffRules;
  Tm: Cardinal;
begin
  PutFile(Dir + 't1.txt', 'k1'#10'ERROR a 123.456.789-09'#10'k2'#10'info b'#10'k3'#10);
  PutFile(Dir + 't2.txt', 'k1'#10'ok a joao@example.com'#10'k2'#10'info c'#10'k3'#10);
  P.SetFiles(Dir + 't1.txt', Dir + 't2.txt');
  CompareWait;
  { IA: com e sem dados anonimos; nomes de arquivo ficam de fora. }
  T := P.AiText(False);
  Check('ai raw', (Pos('joao@example.com', T) > 0) and (Pos('- ERROR a', T) > 0) and (Pos('+ ok a', T) > 0));
  T := P.AiText(True);
  Check('ai anonymous', (Pos('joao@example.com', T) = 0) and (Pos('123.456.789-09', T) = 0) and
    (Pos('ERROR a', T) > 0) and (Pos('t1.txt', T) = 0));
  { Regra: so' as linhas com ERROR vem da esquerda. }
  R := Default(THdMergeRule);
  R.Text := 'error';
  R.Kinds := [hkChanged];
  P.StartRule(R, htLeft);
  WaitJob;
  Check('rule taken', (P.Model.Blocks[0].Take = htLeft) and (P.Model.Blocks[1].Take = htNone));
  Check('rule legend', P.Model.KindCounts[hkPending] = 1);
  P.Model.Undo;
  P.View.Sync;
  Check('rule undo', P.Model.KindCounts[hkPending] = 0);
  { Regras de coluna: recompara. }
  Ru := TDiffRules.Default;
  Ru.Ignore := '2';
  Ru.Delim := ' ';
  P.SetRules(Ru);
  P.Model.WaitDone;
  Pump(400);
  Check('rules applied', P.Model.Options.Rules.Active);
  P.SetRules(TDiffRules.Default);
  P.Model.WaitDone;
  Pump(400);
  { Base comum: um lado mudou cada linha; o resto e' decidido. }
  PutFile(Dir + 'b0.txt', 'k1'#10'one'#10'k2'#10'two'#10'k3'#10'three'#10);
  PutFile(Dir + 'b1.txt', 'k1'#10'ONE'#10'k2'#10'two'#10'k3'#10'left'#10);
  PutFile(Dir + 'b2.txt', 'k1'#10'one'#10'k2'#10'TWO'#10'k3'#10'right'#10);
  P.SetFiles(Dir + 'b1.txt', Dir + 'b2.txt');
  CompareWait;
  P.StartBase(Dir + 'b0.txt');
  WaitJob;
  Check('base merged', P.Model.HasBase and (P.Model.KindCounts[hkPending] = 2) and
    (P.Model.KindCounts[hkConflict] = 1) and (P.Model.Blocks[P.View.CurBlock].Kind = hkConflict));
  while P.Model.PendingCount(hdLeft) + P.Model.PendingCount(hdRight) > 0 do P.Model.Undo;
  { Patch: o resultado e' outro arquivo e aparece ao lado. }
  PutFile(Dir + 'p1.txt', 'a'#10'b'#10'c'#10);
  PutFile(Dir + 'p.patch', '--- a'#10'+++ b'#10'@@ -1,3 +1,4 @@'#10' a'#10'-b'#10'+B'#10'+B2'#10' c'#10);
  P.SetFiles(Dir + 'p1.txt', '');
  P.StartPatch(Dir + 'p.patch', Dir + 'p2.txt');
  WaitJob;
  P.Model.WaitDone;
  Tm := GetTickCount;
  repeat Pump(50) until (P.Model.State = hsDone) or (GetTickCount - Tm > 5000);
  Pump(200);
  Check('patch result', GetFile(Dir + 'p2.txt') = 'a'#10'B'#10'B2'#10'c'#10);
  Check('patch original', GetFile(Dir + 'p1.txt') = 'a'#10'b'#10'c'#10);
  Check('patch compared', (P.Model.State = hsDone) and (P.Model.DiffTotal = 1) and
    SameText(P.PathEdit(hdRight).Text, Dir + 'p2.txt'));
end;

{ Long lines: the sample shows where they differ, and no personal data cut in half. }
procedure TestAiLong;
var
  X: string;
  T: string;
  I: Integer;
begin
  X := '';
  for I := 1 to 400 do X := X + 'word' + IntToStr(I) + ' ';
  PutFile(Dir + 'l1.txt', RawByteString('k'#10 + X + 'mail joao.silva.souza@example.com LEFTHERE ' + X + #10'z'#10));
  PutFile(Dir + 'l2.txt', RawByteString('k'#10 + X + 'mail joao.silva.souza@example.com RIGHTHERE ' + X + #10'z'#10));
  P.SetFiles(Dir + 'l1.txt', Dir + 'l2.txt');
  CompareWait;
  T := P.AiText(False);
  Check('long line shows the difference', (Pos('LEFTHERE', T) > 0) and (Pos('RIGHTHERE', T) > 0) and
    (Pos(#$2026' ', T) > 0) and (Length(T) < 1500));
  T := P.AiText(True);
  Check('long line anonymous', (Pos('LEFTHERE', T) > 0) and (Pos('silva', T) = 0) and (Pos('example.com', T) = 0));
end;

procedure TestExport;
var
  O: TDxOptions;
  A: RawByteString;
begin
  PutFile(Dir + 'e1.txt', 'k1'#10'old'#10'k2'#10'gone'#10'k3'#10);
  PutFile(Dir + 'e2.txt', 'k1'#10'new'#10'k2'#10'k3'#10'added'#10);
  P.SetFiles(Dir + 'e1.txt', Dir + 'e2.txt');
  CompareWait;
  O := TDxOptions.Default;
  P.StartExportLines(O, Dir + 'e.out.txt');
  WaitJob;
  A := #$EF#$BB#$BF + UTF8Encode('[' + TrText('FMx.Legend.Changed') + '] - 2: old'#13#10'[' + TrText('FMx.Legend.Changed') +
    '] + 2: new'#13#10'[' + TrText('FMx.Legend.OnlyLeft') + '] - 4: gone'#13#10'[' + TrText('FMx.Legend.OnlyRight') +
    '] + 5: added'#13#10);
  Check('export both', GetFile(Dir + 'e.out.txt') = A);
  O.Split := True;
  O.Format := dfPlain;
  P.StartExportLines(O, Dir + 'e.out.txt');
  WaitJob;
  Check('export split', (GetFile(Dir + 'e.out_left.txt') = 'old'#10'gone'#10) and
    (GetFile(Dir + 'e.out_right.txt') = 'new'#10'added'#10));
  O.Sides := [hdRight];
  O.Kinds := [hkOnlyRight];
  P.StartExportLines(O, Dir + 'e.out.txt');
  WaitJob;
  Check('export only added', GetFile(Dir + 'e.out.txt') = 'added'#10);
  Check('export in the log', Pos('e.out.txt', TFmLog.Text) > 0);
end;

{ Back to an empty screen, from any state. }
procedure TestClear;
var
  O: TKeyOptions;
  R: TDiffRules;

  procedure Button;
  var
    I: Integer;
  begin
    for I := 0 to P.ControlCount - 1 do
      if (P.Controls[I] is TsSpeedButton) and (TsSpeedButton(P.Controls[I]).Caption = TrText('FMx.Reset')) then
      begin
        Check('clear enabled', P.Controls[I].Enabled);
        TsSpeedButton(P.Controls[I]).Click;
        Pump(50);
        Check('clear disabled when empty', P.Controls[I].Enabled = (P.PathEdit(hdLeft).Text <> ''));
        Exit;
      end;
    Check('clear button exists', False);
  end;

  procedure Empty(const AName: string);
  begin
    Check(AName + ' fields', (P.PathEdit(hdLeft).Text = '') and (P.PathEdit(hdRight).Text = ''));
    Check(AName + ' model', (P.Model.State = hsIdle) and (P.Model.Count = 0));
    Check(AName + ' view', (P.View.Total = 0) and (P.View.CurBlock < 0) and P.View.Visible);
    Check(AName + ' modes', not P.KeyMode and not P.KeyBusy and not P.KeyPanel.Visible and not P.HasPending);
    Check(AName + ' files free', DeleteFile(PChar(Dir + 'z1.txt')) and DeleteFile(PChar(Dir + 'z2.txt')));
  end;

  procedure Files;
  var
    I: Integer;
    A: RawByteString;
  begin
    A := 'id;v'#10;
    for I := 1 to 50000 do A := A + RawByteString(IntToStr(I)) + ';x'#10;
    PutFile(Dir + 'z1.txt', A);
    PutFile(Dir + 'z2.txt', StringReplace(string(A), '777;x', '777;y', [rfReplaceAll]));
    P.SetFiles(Dir + 'z1.txt', Dir + 'z2.txt');
  end;

begin
  Files;
  Button;
  Empty('only names');
  Files;
  R := TDiffRules.Default;
  R.ByValue := True;
  P.SetRules(R);
  P.FindText := 'x';
  CompareWait;
  { Only the differences, at the last one: the most stale position there is. }
  P.View.Context := 3;
  P.View.GotoDiff(2);
  Button;
  Empty('compared');
  Check('all lines again', P.View.Context < 0);
  Check('search forgotten', P.FindText = '');
  { It does not start by itself when the tab shows again. }
  P.AutoStart;
  Check('stays empty', P.Model.State = hsIdle);
  Files;
  CompareWait;
  Check('rules forgotten', not P.Model.Options.Rules.Active);
  Check('compares again', P.Model.DiffTotal > 0);
  { By key: result on the screen, and in the middle. }
  O := Default(TKeyOptions);
  O.Key := '1';
  P.StartKeyCompare(O);
  WaitKey;
  Check('key result', P.KeyMode);
  Button;
  Empty('key');
  Files;
  P.StartKeyCompare(O);
  Button;
  Empty('key running');
  Files;
  P.StartKeyCompare(O);
  WaitKey;
  Check('key again', P.KeyMode and (P.KeyDiff.State = hsDone));
  P.KeyPanel.OnBack(nil);
  P.Compare;
  Button;
  Empty('running');
  { Not saved: asks. }
  Files;
  CompareWait;
  P.View.GotoDiff(-2);
  Key(VK_RIGHT, [ssAlt]);
  Answers := 'n';
  Button;
  Check('no keeps everything', P.HasPending and (P.PathEdit(hdLeft).Text <> ''));
  Answers := 'y';
  Button;
  Empty('pending');
end;

function HeldFiles: Integer;
begin
  Result := Length(TDirectory.GetFiles(Dir, 'ff_undo_*'));
end;

{ Saves taken back and done again, from the keyboard, with the questions. }
procedure TestUndoSave;
var
  H: THook;
  A, B: RawByteString;
  Kept: string;
begin
  A := 'one'#10'two'#10'three'#10'four'#10;
  B := 'one'#10'TWO!'#10'three'#10'four'#10'five'#10;
  PutFile(Dir + 'u1.txt', A);
  PutFile(Dir + 'u2.txt', B);
  P.SetFiles(Dir + 'u1.txt', Dir + 'u2.txt');
  CompareWait;
  H := THook.Create;
  try
    P.OnFile := H.OnFile;
    P.AskUndo := True;
    P.UndoSaves := True;
    P.KeepBig := 0;
    P.View.GotoDiff(-2);
    Key(VK_RIGHT, [ssAlt]);
    Asked := '';                 { another part may have asked before }
    Key(Ord('S'), [ssCtrl]);
    WaitJob;
    Check('saved', GetFile(Dir + 'u2.txt') = 'one'#10'two'#10'three'#10'four'#10'five'#10);
    Check('small save asks nothing', Asked = '');
    Check('small save keeps no file', HeldFiles = 0);
    Check('released and reopened', H.Stages = '01');
    { No: nothing happens. }
    Answers := 'n';
    Key(Ord('Z'), [ssCtrl]);
    Check('asked before undo', Pos(TrText('FMx.UndoSaveAsk'), Asked) > 0);
    Check('answer no', (GetFile(Dir + 'u2.txt') <> B) and not P.HasPending);
    H.Stages := '';
    Answers := 'Y';
    Key(Ord('Z'), [ssCtrl]);
    WaitJob;
    Check('save undone', GetFile(Dir + 'u2.txt') = B);
    Check('released again', H.Stages = '01');
    Check('decision pending again', P.HasPending and P.Model.CanUndo);
    Check('not asked again', not P.AskUndo);
    Asked := '';
    Key(Ord('Y'), [ssCtrl]);
    WaitJob;
    Check('save redone', (GetFile(Dir + 'u2.txt') <> B) and not P.HasPending and (Asked = ''));
    { Undo the save and then the decision. }
    Key(Ord('Z'), [ssCtrl]);
    WaitJob;
    Key(Ord('Z'), [ssCtrl]);
    Check('back to the start', (GetFile(Dir + 'u2.txt') = B) and not P.HasPending);
    Key(Ord('Y'), [ssCtrl]);
    Key(Ord('Y'), [ssCtrl]);
    WaitJob;
    Check('and forward', (GetFile(Dir + 'u2.txt') <> B) and not P.HasPending);

    { Large: the question about the disk space. }
    PutFile(Dir + 'u2.txt', B);
    CompareWait;
    Check('new content, no undo', not P.Model.CanUndoSave);
    P.AskKeepBytes := 1;
    P.Model.UndoBytes := 0;
    P.View.GotoDiff(-2);
    Key(VK_RIGHT, [ssAlt]);
    Asked := '';
    Answers := 'n';
    Key(Ord('S'), [ssCtrl]);
    WaitJob;
    Check('asked to keep', Pos('u2.txt', Asked) > 0);
    Check('not kept', (HeldFiles = 0) and not P.Model.CanUndoSave and (GetFile(Dir + 'u2.txt') <> B));
    PutFile(Dir + 'u2.txt', B);
    CompareWait;
    P.View.GotoDiff(-2);
    Key(VK_RIGHT, [ssAlt]);
    Answers := 'Y';
    Key(Ord('S'), [ssCtrl]);
    WaitJob;
    Check('kept', (HeldFiles = 1) and P.Model.CanUndoSave and (P.KeepBig = 1));
    Kept := TDirectory.GetFiles(Dir, 'ff_undo_*')[0];
    Check('kept file is locked', not DeleteFile(PChar(Kept)) and (GetFile(Kept) = B));
    Key(Ord('Z'), [ssCtrl]);
    WaitJob;
    Check('kept file came back', (GetFile(Dir + 'u2.txt') = B) and (HeldFiles = 1));
    Key(Ord('Y'), [ssCtrl]);
    WaitJob;
    Check('and went again', GetFile(Dir + 'u2.txt') <> B);
    { The same files compared again: still possible. }
    CompareWait;
    Check('still possible after F5', P.Model.CanUndoSave);
    Key(Ord('Z'), [ssCtrl]);
    WaitJob;
    P.Model.WaitDone;
    Pump(400);
    Check('undone and compared', (GetFile(Dir + 'u2.txt') = B) and (P.Model.State = hsDone) and
      not P.Model.NeedRecompare and (P.Model.DiffTotal = 2));
    { Turned off. }
    P.UndoSaves := False;
    P.View.GotoDiff(-2);
    Key(VK_RIGHT, [ssAlt]);
    Key(Ord('S'), [ssCtrl]);
    WaitJob;
    Check('turned off', not P.Model.CanUndoSave and (HeldFiles = 0));
    P.UndoSaves := True;

    { Work in progress, with its Cancel button and the log link: every language and width. }
    PutFile(Dir + 'u2.txt', B);
    CompareWait;
    P.View.GotoDiff(-2);
    Key(VK_RIGHT, [ssAlt]);
    P.WaitAfterMs := 0;
    H.OnRelease :=
      procedure
      var
        L: TAppLanguage;
        W: Integer;
      begin
        Check('cancel shown', P.CancelButton.Visible and P.CancelButton.Enabled);
        for L := Low(TAppLanguage) to High(TAppLanguage) do
        begin
          SetCurrentLanguage(L);
          BidiApplyForm(F);
          for W in [1200, 800, 640] do
          begin
            F.Width := W;
            P.ApplyLanguage;
            CheckBar(Format('busy %d %d', [Ord(L), W]));
            Check('cancel inside', P.CancelButton.Top + P.CancelButton.Height <= P.ClientHeight);
          end;
        end;
      end;
    Key(Ord('S'), [ssCtrl]);
    WaitJob;
    H.OnRelease := nil;
    F.Width := 1200;
    SetCurrentLanguage(alPortuguese);
    BidiApplyForm(F);
    P.ApplyLanguage;
    Check('cancel gone', not P.CancelButton.Visible);
    Check('nothing left to answer', Answers = '');
  finally
    P.OnFile := nil;
    P.WaitAfterMs := 400;
    P.AskKeepBytes := Int64(1) shl 30;
    P.Model.UndoBytes := 64 * 1024 * 1024;
    P.KeepBig := 0;
    P.AskUndo := True;
    H.Free;
  end;
end;

{ Every operation can be stopped, by the button and by Esc, and Esc does not close the tab then. }
procedure TestCancel;
var
  L: TStringBuilder;
  A: RawByteString;
  I, N, Files: Integer;
  M: TfrmFastMerge;
  H: THook;
  Old: TDiffMergePanel;
  K: Word;
  O: TKeyOptions;
  T: Cardinal;
  Ru: THdMergeRule;

  function LogCount: Integer;
  begin
    Result := (Length(TFmLog.Text) - Length(StringReplace(TFmLog.Text, TrText('FMx.Cancelled'), '',
      [rfReplaceAll]))) div Length(TrText('FMx.Cancelled'));
  end;

  procedure Started(const AName: string);
  begin
    Pump(60);
    Check(AName + ' running', P.CancelButton.Visible);
    T := GetTickCount;
  end;

  procedure Ended(const AName: string);
  begin
    { Only the engine: the screen follows on its next tick. }
    while (P.KeyBusy or P.View.Busy or (P.Model.State = hsRunning)) and (GetTickCount - T < 10000) do Pump(10);
    Writeln(Format('  %s: %d ms', [AName, GetTickCount - T]));
    Pump(200);
    Check(Format('%s stopped soon (%d ms)', [AName, GetTickCount - T]), GetTickCount - T < 1500);
    Check(AName + ' button gone', not P.CancelButton.Visible);
    Check(AName + ' tab stays', H.Escapes = 0);
    Inc(N);
    Check(Format('%s in the log (%d of %d): %s', [AName, LogCount, N, TFmLog.Text]), LogCount = N);
    Check(AName + ' in the log in Portuguese', Pos('Searching', TFmLog.Text) = 0);
    N := LogCount;
  end;

  procedure Esc;
  begin
    K := VK_ESCAPE;
    THostKeys(M).KeyDown(K, []);
  end;

begin
  L := TStringBuilder.Create;
  for I := 1 to 6000000 do L.Append(I).Append(';some plain text to fill the file;').Append(I * 3).Append(#10);
  A := RawByteString(L.ToString);
  L.Free;
  PutFile(Dir + 'c1.txt', A);
  N := 0;
  for I := 1 to Length(A) do
    if A[I] = #10 then
    begin
      Inc(N);
      if N mod 3 = 0 then A[I - 1] := 'x';
    end;
  PutFile(Dir + 'c2.txt', A);
  PutFile(Dir + 'c.patch', '--- a/c1.txt'#10'+++ b/c1.txt'#10'@@ -5999000,1 +5999000,1 @@'#10 +
    '-5999000;some plain text to fill the file;17997000'#10'+new'#10);
  A := '';
  H := THook.Create;
  M := TfrmFastMerge.CreateHosted(nil, F, Dir + 'c1.txt');
  Old := P;
  try
    M.OnEscapeEmbedded := H.OnEscape;
    P := M.Panel;
    P.ReviewSave := False;
    P.WaitAfterMs := 0;
    P.PathEdit(hdRight).Text := Dir + 'c2.txt';
    TFmLog.Clear;
    N := 0;
    P.Compare;
    Started('compare');
    Esc;
    Ended('compare');
    Check('compare state', P.Model.State = hsStopped);
    P.Compare;
    Started('compare button');
    P.CancelButton.Click;
    Ended('compare button');
    O := Default(TKeyOptions);
    O.Key := '1';
    P.StartKeyCompare(O);
    Started('key');
    Esc;
    Ended('key');
    Check('key state', (P.KeyDiff.State = hsStopped) and not P.KeyMode);
    P.StartKeyCompare(O);
    WaitKey;
    Check('key done', P.KeyMode);
    { With the key result on the screen, another job. }
    P.KeyPanel.OnBack(nil);
    Files := Length(TDirectory.GetFiles(Dir, 'ff_*'));  { kept by other parts }
    P.StartPatch(Dir + 'c.patch', Dir + 'c3.txt');
    P.CancelButton.Click;
    T := GetTickCount;
    Ended('patch');
    Check('patch left nothing', not FileExists(Dir + 'c3.txt') and
      (Length(TDirectory.GetFiles(Dir, 'ff_*')) <= Files));
    CompareWait;
    Ru := Default(THdMergeRule);
    Ru.Text := 'not there';
    Ru.Kinds := [hkChanged, hkOnlyLeft, hkOnlyRight];
    P.StartRule(Ru, htLeft);
    Started('rule');
    Esc;
    Ended('rule');
    TFile.Copy(Dir + 'c1.txt', Dir + 'c0.txt', True);
    P.StartBase(Dir + 'c0.txt');
    Started('base');
    P.CancelButton.Click;
    Ended('base');
    P.FindText := 'nowhere at all';
    { Sem Key, que atende a tela antes de voltar: a busca le 280 MB em uns 60 ms, e terminaria
      antes do Esc. }
    K := VK_F3;
    P.View.OnCommandKey(P.View, K, []);
    Check('find running', P.CancelButton.Visible);
    T := GetTickCount;
    Esc;
    Ended('find');
    Esc;
    Check('idle Esc closes', H.Escapes = 1);
    Check(Format('log has the cancelled ones (%d)', [LogCount]), LogCount = 7);
  finally
    P := Old;
    M.Free;
    H.Free;
  end;
end;

procedure TestLog;
var
  T: string;
begin
  TFmLog.Clear;
  TFmLog.ToFile := False;
  PutFile(Dir + 'segredo1.txt', 'conteudo secreto'#10'b'#10);
  PutFile(Dir + 'segredo2.txt', 'conteudo secreto'#10'c'#10);
  P.SetFiles(Dir + 'segredo1.txt', Dir + 'segredo2.txt');
  CompareWait;
  Check('one line', Length(TFmLog.Text.Split([#13#10], TStringSplitOptions.ExcludeEmpty)) = 1);
  Check('names, no content', (Pos('segredo1.txt', TFmLog.Text) > 0) and (Pos('conteudo', TFmLog.Text) = 0));
  Check('no file unless asked', not FileExists(TFmLog.FilePath));
  P.FindText := 'secreto';
  Key(VK_F3, []);
  WaitJob;
  Check('searched text stays out', Pos('secreto', TFmLog.Text) = 0);
  TFmLog.ToFile := True;
  SetCurrentLanguage(alJapanese);
  CompareWait;
  SetCurrentLanguage(alPortuguese);
  Check('file written', FileExists(TFmLog.FilePath));
  if FileExists(TFmLog.FilePath) then
  begin
    T := TFile.ReadAllText(TFmLog.FilePath);
    Check('utf-8', (Copy(GetFile(TFmLog.FilePath), 1, 3) = #$EF#$BB#$BF) and (Pos(#$30, T) >= 0) and
      (Pos('segredo2.txt', T) > 0) and (Pos('?', T) = 0));
  end;
  TFmLog.Clear;
  Check('cleared', (TFmLog.Text = '') and not FileExists(TFmLog.FilePath));
  TFmLog.ToFile := False;
end;

procedure TestTexts;
var
  L: TAppLanguage;
  Now, Eng: TStringList;
  I: Integer;
  K, V: string;

  function Marks(const S: string): Integer;
  begin
    Result := (Length(S) - Length(StringReplace(S, '%s', '', [rfReplaceAll]))) div 2;
  end;

begin
  Now := TStringList.Create;
  Eng := TStringList.Create;
  try
    for L := Low(TAppLanguage) to High(TAppLanguage) do
    begin
      Now.Clear;
      SetCurrentLanguage(L);
      AddFastMergeTexts(
        procedure(ALang: TAppLanguage; const AKey, AText: string)
        begin
          if ALang = GetCurrentLanguage then Now.Add(AKey + #1 + AText);
        end);
      Check('107 texts ' + IntToStr(Ord(L)), Now.Count = 107);
      for I := 0 to Now.Count - 1 do
      begin
        K := Copy(Now[I], 1, Pos(#1, Now[I]) - 1);
        V := Copy(Now[I], Length(K) + 2, MaxInt);
        Check(Format('text %d %s', [Ord(L), K]), (TrText(K) = V) and (Marks(K) = Marks(V)) and (V <> '') and
          (Pos('?', StringReplace(V, '?', '', [])) = 0) and (Pos(#$FFFD, V) = 0));
      end;
    end;
  finally
    Now.Free;
    Eng.Free;
    SetCurrentLanguage(alPortuguese);
  end;
end;

{ --- setas, revisao, sessao, revisadas e aviso de disco --- }

procedure ClickAt(const R: TRect; ADouble: Boolean = False);
var
  X, Y: Integer;
begin
  X := (R.Left + R.Right) div 2;
  Y := (R.Top + R.Bottom) div 2;
  SendMessage(P.View.Handle, WM_MOUSEMOVE, 0, MakeLParam(X, Y));
  if ADouble then SendMessage(P.View.Handle, WM_LBUTTONDBLCLK, MK_LBUTTON, MakeLParam(X, Y))
  else SendMessage(P.View.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(X, Y));
  SendMessage(P.View.Handle, WM_LBUTTONUP, 0, MakeLParam(X, Y));
  Pump;
end;

{ Decisoes ao acaso, inclusive linhas editadas. }
procedure RandomDecisions;
var
  I, K: Integer;
  R: TDvRow;
begin
  for K := 1 to 6 do
    case Random(4) of
      0, 1:
        begin
          I := Random(P.Model.Count);
          P.Model.TakeBlocks(I, I, THdTake(Random(3)));
        end;
      2:
        begin
          P.View.Sync;
          if P.View.Resolve(Random(P.View.Total), R) then
            if (R.Kind = dvEqual) and (R.Line[hdLeft] > 0) then
              P.Model.EditLine(THdSide(Random(2)), -1, 0, R.Line[hdLeft], R.Line[hdRight], 'edited ' + IntToStr(K))
            else if (R.Kind = dvBlock) and (R.Line[hdLeft] > 0) then
              P.Model.EditLine(hdLeft, R.Block, R.BlockRow, 0, 0, 'EDITED ' + IntToStr(K));
        end;
      3:
        begin
          I := Random(P.Model.Count);
          P.Model.MarkSeen(I, I, True);
        end;
    end;
  P.View.Sync;
end;

function State: string;
var
  I: Integer;
  S: THdSide;
  B: THdBlock;
begin
  Result := Format('%d/%d/%d', [P.Model.Count, P.Model.DiffTotal, P.Model.DiffLines]);
  for I := 0 to P.Model.Count - 1 do
  begin
    B := P.Model.Blocks[I];
    Result := Result + Format('|%d%d%d%d', [Ord(B.Take), Ord(B.Seen), Ord(B.Trivial), Ord(B.Conflict)]);
    for S := hdLeft to hdRight do
    begin
      Result := Result + Format(',%d+%d@%d+%d', [B.Line[S], B.Count[S], B.Ofs[S], B.Len[S]]);
      if B.Edit[S] <> 0 then Result := Result + '=' + string(P.Model.EditText(B.Edit[S]));
    end;
    Result := Result + Format('~%d~%d+%d', [B.Moved, B.Base, B.BaseCount]);
  end;
end;

procedure RandomScreen(const A, B: string);
var
  L, R: RawByteString;
begin
  P.ClearAll;
  repeat until RandomPair(L, R) > 1;
  PutFile(A, L);
  PutFile(B, R);
  P.SetFiles(A, B);
  CompareWait;
end;

procedure TestGutter;
var
  I: Integer;
  Row, Tot: Int64;
  L, R: RawByteString;
  B: Integer;
begin
  L := '';
  R := '';
  for I := 1 to 60 do
  begin
    L := L + RawByteString('line ' + IntToStr(I) + ' left'#10);
    if I mod 10 = 5 then R := R + RawByteString('line ' + IntToStr(I) + ' right'#10)
    else R := R + RawByteString('line ' + IntToStr(I) + ' left'#10);
  end;
  PutFile(Dir + 'g1.txt', L);
  PutFile(Dir + 'g2.txt', R);
  P.SetFiles(Dir + 'g1.txt', Dir + 'g2.txt');
  CompareWait;
  P.View.GotoRow(0);
  P.View.ClearSelection;
  Pump(100);
  Check('gutter found', P.View.GutterAt((P.View.GutterRect(0, dgLeft).Left + P.View.GutterRect(0, dgLeft).Right) div 2,
    P.View.GutterRect(0, dgLeft).Top + 3, B) = dgLeft);
  Check('gutter block', B = 0);
  Check('no undo arrow yet', P.View.GutterRect(0, dgDrop).IsEmpty);
  Check('no arrow on equal lines', P.View.GutterAt(P.View.GutterRect(0, dgLeft).Left + 3, 2, B) = dgNone);
  ClickAt(P.View.GutterRect(0, dgRight));
  Check('arrow right', P.Model.Blocks[0].Take = htLeft);
  Check('nothing selected by the arrow', not P.View.HasSelection and (P.View.Caret = 0));
  Pump(50);
  Check('taken shows only undo', P.View.GutterRect(0, dgLeft).IsEmpty and not P.View.GutterRect(0, dgDrop).IsEmpty);
  ClickAt(P.View.GutterRect(1, dgLeft));
  Check('arrow left', P.Model.Blocks[1].Take = htRight);
  Pump(50);
  ClickAt(P.View.GutterRect(1, dgDrop));
  Check('undo this copy', P.Model.Blocks[1].Take = htNone);
  Pump(50);
  Check('modified mark', (P.ModifiedText(hdRight) <> '') and (P.ModifiedText(hdLeft) = ''));
  { O segundo clique de um duplo nao desfaz. }
  ClickAt(P.View.GutterRect(1, dgLeft));
  Pump(50);
  ClickAt(P.View.GutterRect(1, dgDrop), True);
  Check('double click keeps the copy', P.Model.Blocks[1].Take = htRight);
  P.Model.TakeBlocks(1, 1, htNone);
  P.View.Sync;
  Pump(50);
  ClickAt(P.View.GutterRect(2, dgSeen));
  Check('tick marks', P.Model.Blocks[2].Seen);
  Pump(50);
  ClickAt(P.View.GutterRect(2, dgSeen));
  Check('tick unmarks', not P.Model.Blocks[2].Seen);
  { Escondendo as revisadas, a tela nao pula para o cursor. }
  P.View.HideSeen := True;
  Tot := P.View.Total;
  P.View.GotoRow(0);
  for I := 1 to 5 do P.View.ScrollWheel(-WHEEL_DELTA);
  Pump(100);
  Row := P.View.GutterRect(3, dgSeen).Top;
  Check('block 3 on the screen', not P.View.GutterRect(3, dgSeen).IsEmpty);
  ClickAt(P.View.GutterRect(3, dgSeen));
  Pump(100);
  Check('tick keeps the place', P.View.GutterRect(3, dgSeen).Top = Row);
  Check('one row stays', P.View.Total = Tot);
  ClickAt(P.View.GutterRect(3, dgSeen));
  Check('hidden one comes back', not P.Model.Blocks[3].Seen);
  P.View.HideSeen := False;
  Key(Ord('S'), [ssCtrl]);
  WaitJob;
  L := GetFile(Dir + 'g2.txt');
  Check('arrow saved', (Pos('line 5 left', L) > 0) and (Pos('line 15 right', L) > 0));
end;

{ O mapa a' esquerda rola arrastando, como a barra. "scroll <a> <b>": mede com arquivos reais. }
procedure TestMap;
var
  A: TStringBuilder;
  I, H, Y: Integer;
  T, Worst, Sum: Int64;
  F1, F2: string;
  Fq, T0, T1: Int64;
  Top, Caret: Int64;

  procedure Mouse(AMsg: UINT; AKeys: WPARAM; AY: Integer);
  begin
    SendMessage(P.View.Handle, AMsg, AKeys, MakeLParam(10, Word(AY)));
  end;

begin
  F1 := ParamStr(2);
  F2 := ParamStr(3);
  if F2 = '' then
  begin
    F1 := Dir + 's1.txt';
    F2 := Dir + 's2.txt';
    A := TStringBuilder.Create;
    for I := 1 to 700000 do A.Append('line ').Append(I).Append(StringOfChar('0', 100)).Append(#13#10);
    PutFile(F1, RawByteString(A.ToString));
    A.Append('last'#13#10);
    PutFile(F2, RawByteString(A.ToString));
    A.Free;
  end;
  P.SetFiles(F1, F2);
  P.Compare;
  P.Model.WaitDone;
  Pump(500);
  Check('map: compared', P.Model.State = hsDone);
  P.View.GotoRow(0);
  Pump(50);
  H := P.View.Height * 2 div 3;
  Mouse(WM_LBUTTONDOWN, MK_LBUTTON, 2);
  Caret := P.View.Caret;
  Worst := 0;
  Sum := 0;
  QueryPerformanceFrequency(Fq);
  for I := 1 to 60 do
  begin
    { Pontos espalhados: nada fica aproveitado do passo anterior. }
    Y := 2 + (I * 37) mod (H - 2);
    Top := P.View.TopRow;
    QueryPerformanceCounter(T0);
    Mouse(WM_MOUSEMOVE, MK_LBUTTON, Y);
    QueryPerformanceCounter(T1);
    T := (T1 - T0) * 1000000 div Fq;
    Worst := Max(Worst, T);
    Inc(Sum, T);
    if P.View.TopRow = Top then Check('map: moved ' + IntToStr(I), False);
    Check('map: painted ' + IntToStr(I), not GetUpdateRect(P.View.Handle, nil, False));
  end;
  Writeln(Format('  map drag: average %d us, worst %d us', [Sum div 60, Worst]));
  Check('map: smooth', Sum div 60 < 60000);
  Check('map: the cursor stays', P.View.Caret = Caret);
  Mouse(WM_MOUSEMOVE, MK_LBUTTON, 5000);
  Check('map: end', P.View.TopRow > P.View.Total - 200);
  Mouse(WM_MOUSEMOVE, MK_LBUTTON, -500);
  Check('map: start', P.View.TopRow = 0);
  Mouse(WM_LBUTTONUP, 0, 2);
  Mouse(WM_MOUSEMOVE, 0, H);
  Check('map: released', P.View.TopRow = 0);
  { O botao solto fora da janela. }
  Mouse(WM_LBUTTONDOWN, MK_LBUTTON, 2);
  Top := P.View.TopRow;
  Mouse(WM_MOUSEMOVE, 0, H);
  Check('map: lost button', P.View.TopRow = Top);
  Mouse(WM_LBUTTONUP, 0, H);
  { O que aparece depois de saltos e' a linha certa. }
  for I := 1 to 40 do
  begin
    Top := 1 + Int64(Random(MaxInt)) mod P.Model.EndLine(hdLeft);
    if ParamStr(3) = '' then
      Check('map: right line', (Top > 700000) or
        (P.Model.ReadLines(hdLeft, Top, 1, 200)[0] = RawByteString('line ' + IntToStr(Top) + StringOfChar('0', 100))));
  end;
  P.ClearAll;
end;

{ As diferencas desenhadas no mapa: o clique vai exatamente a elas. }
procedure TestMarks;
const
  cLines = 200000;
  cAt: array[0..4] of Integer = (1, 50001, 50401, 120001, cLines);
var
  A, B: TStringBuilder;
  I, K, Y, H, Seen, Runs: Integer;
  T: string;
  R: TDvRow;
  Last: Int64;

  procedure Click(AY: Integer);
  begin
    SendMessage(P.View.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLParam(10, Word(AY)));
    { A mao treme. }
    SendMessage(P.View.Handle, WM_MOUSEMOVE, MK_LBUTTON, MakeLParam(10, Word(AY + 2)));
    SendMessage(P.View.Handle, WM_LBUTTONUP, 0, MakeLParam(10, Word(AY + 2)));
    Pump(20);
  end;

begin
  A := TStringBuilder.Create;
  B := TStringBuilder.Create;
  K := 0;
  for I := 1 to cLines do
  begin
    T := 'line ' + IntToStr(I);
    A.Append(T).Append(#10);
    if (K <= High(cAt)) and (I = cAt[K]) then
    begin
      T := T + ' changed';
      Inc(K);
    end;
    B.Append(T).Append(#10);
  end;
  PutFile(Dir + 'k1.txt', RawByteString(A.ToString));
  PutFile(Dir + 'k2.txt', RawByteString(B.ToString));
  P.SetFiles(Dir + 'k1.txt', Dir + 'k2.txt');
  CompareWait;
  Check('marks: five', P.Model.Count = 5);
  P.View.ClearSelection;
  Pump(50);
  H := P.View.Height;
  for I := 0 to High(cAt) do
  begin
    Y := 0;
    while (Y < H) and (P.View.MapRowAt(Y) <> cAt[I] - 1) do Inc(Y);
    Check('marks: drawn ' + IntToStr(I), (Y < H) or (I = 2));
    if Y >= H then Continue;   { 50401 divide o ponto com 50001 }
    Seen := 0;
    while (Y + Seen < H) and (P.View.MapRowAt(Y + Seen) = cAt[I] - 1) do Inc(Seen);
    Check('marks: easy to hit ' + IntToStr(I), Seen >= 3);
    SendMessage(P.View.Handle, WM_MOUSEMOVE, 0, MakeLParam(10, Y + Seen div 2));
    Check('marks: hand ' + IntToStr(I), P.View.Cursor = crHandPoint);
    Click(Y + Seen div 2);
    Check('marks: exact line ' + IntToStr(I), (P.View.Caret = cAt[I] - 1) and (P.View.CurBlock = I));
    Check('marks: on the screen ' + IntToStr(I), (P.View.TopRow <= P.View.Caret) and (P.View.TopRow > P.View.Caret - 60));
  end;
  { Longe das marcas: a linha proporcional, como antes. }
  Y := H div 8;
  Check('marks: nothing here', P.View.MapRowAt(Y) < 0);
  SendMessage(P.View.Handle, WM_MOUSEMOVE, 0, MakeLParam(10, Y));
  Check('marks: no hand', P.View.Cursor <> crHandPoint);
  Click(Y);
  Check('marks: plain place', (P.View.CurBlock < 0) and (P.View.Caret > cLines div 20));
  { Escondida entre as revisadas: sem desenho. }
  P.Model.MarkSeen(3, 3, True);
  P.View.HideSeen := True;
  Pump(50);
  Seen := 0;
  for I := 0 to H do
    if P.View.Resolve(P.View.MapRowAt(I), R) and (R.Block = 3) then Inc(Seen);
  Check('marks: hidden one is not drawn', Seen = 0);
  P.View.HideSeen := False;
  P.Model.MarkSeen(3, 3, False);
  { Muitas: continuam separadas. }
  A.Clear;
  B.Clear;
  for I := 1 to 120 do
  begin
    A.Append('same ').Append(I).Append(#10'left ').Append(I).Append(#10'also ').Append(I).Append(#10);
    B.Append('same ').Append(I).Append(#10'right ').Append(I).Append(#10'also ').Append(I).Append(#10);
  end;
  PutFile(Dir + 'k1.txt', RawByteString(A.ToString));
  PutFile(Dir + 'k2.txt', RawByteString(B.ToString));
  A.Free;
  B.Free;
  P.Compare;
  CompareWait;
  Pump(50);
  Last := -1;
  Runs := 0;
  for I := 0 to H do
    if (P.View.MapRowAt(I) >= 0) and (P.View.MapRowAt(I) <> Last) then
    begin
      Last := P.View.MapRowAt(I);
      Inc(Runs);
      Check('marks: a difference ' + IntToStr(I), P.View.Resolve(Last, R) and (R.Kind = dvBlock));
    end;
  Check('marks: all 120', Runs = 120);
  P.ClearAll;
  Pump(20);
  Check('marks: empty', P.View.MapRowAt(5) < 0);
end;

{ Copiar a selecao: em thread, com limite, sem percorrer o que so' existe do outro lado. }
procedure TestCopy;
const
  cGhost = 5000000;
  cBig = 30000;
var
  Got: string;
  Calls: Integer;
  L, R: RawByteString;
  I, K: Integer;
  T, W, X: Cardinal;
  B: TStringBuilder;
  Rows: TDvRow;
  Want: string;
  Row, A, Z: Int64;
  Bytes: TBytes;
  H: THook;

  procedure Select(const AFrom, ATo: Int64);
  begin
    P.View.SelectRows(AFrom, ATo);
  end;

  function Told(ACount: Integer): Boolean;
  var
    J: Integer;
  begin
    Result := False;
    for J := 0 to P.ComponentCount - 1 do
      if P.Components[J] is TLabel then
        Result := Result or (Pos(Format(TrText('DiffX.CopyLimit: %d'), [ACount]), TLabel(P.Components[J]).Caption) > 0);
  end;

  procedure Copy1;
  var
    N: Integer;
  begin
    N := Calls;
    Key(Ord('C'), [ssCtrl]);
    X := GetTickCount;
    while (Calls = N) and P.View.Busy and (GetTickCount - X < 20000) do Pump(10);
  end;

begin
  Calls := 0;
  P.OnCopied :=
    procedure(S: string)
    begin
      Got := S;
      Inc(Calls);
    end;
  { Igual ao jeito simples, linha por linha, nos dois lados, com e sem linhas escondidas. }
  for K := 1 to 30 do
  begin
    repeat until RandomPair(L, R) > 1;
    P.ClearAll;
    PutFile(Dir + 'c1.txt', L);
    PutFile(Dir + 'c2.txt', R);
    P.SetFiles(Dir + 'c1.txt', Dir + 'c2.txt');
    CompareWait;
    if K mod 3 = 0 then P.View.Context := 2 else P.View.Context := -1;
    P.View.HideSeen := K mod 5 = 0;
    if P.View.HideSeen then P.Model.MarkSeen(0, 0, True);
    P.View.Sync;
    A := Random(P.View.Total);
    Z := A + Random(P.View.Total - A);
    Select(A, Z);
    P.View.Side := THdSide(K and 1);
    Want := '';
    Row := A;
    while Row <= Z do
    begin
      if P.View.Resolve(Row, Rows) and (Rows.Line[P.View.Side] > 0) then
      begin
        Want := Want + string(P.Model.ReadLines(P.View.Side, Rows.Line[P.View.Side], 1, 1000)[0]);
        if Row < Z then Want := Want + #13#10;
      end;
      Inc(Row);
    end;
    I := Calls;
    Copy1;
    Check('copy: same text ' + IntToStr(K), (Calls = I + 1) and (Got = Want));
  end;
  P.ClearAll;
  { Milhoes de linhas so' na direita, selecionadas com o cursor na esquerda. }
  SetLength(Bytes, cGhost * 2 + 8);
  for I := 0 to cGhost - 1 do
  begin
    Bytes[2 + I * 2] := Ord('x');
    Bytes[3 + I * 2] := 10;
  end;
  Bytes[0] := Ord('a'); Bytes[1] := 10;
  I := cGhost * 2 + 2;
  Bytes[I] := Ord('b'); Bytes[I + 1] := 10; Bytes[I + 2] := Ord('c'); Bytes[I + 3] := 10;
  Bytes[I + 4] := Ord('d'); Bytes[I + 5] := 10;
  PutFile(Dir + 'c1.txt', 'a'#10'b'#10'c'#10'd'#10);
  TFile.WriteAllBytes(Dir + 'c2.txt', Bytes);
  Bytes := nil;
  P.SetFiles(Dir + 'c1.txt', Dir + 'c2.txt');
  CompareWait;
  P.View.SelectAll;
  P.View.Side := hdLeft;
  T := GetTickCount;
  Copy1;
  T := GetTickCount - T;
  Check('copy: other side skipped', TrimRight(Got) = 'a'#13#10'b'#13#10'c'#13#10'd');
  Check(Format('copy: other side is quick (%d ms)', [T]), T < 500);
  TFile.WriteAllText(Dir + 'p.ini', '[UserPrefs]'#13#10'ExportClipboardMaxLines=20000'#13#10);
  LoadUserPrefs(Dir + 'p.ini');
  Check('copy: 20000 lines allowed', PrefExportClipboardMaxLines = 20000);
  { Linhas demais: o limite, com aviso, e a tela livre. }
  B := TStringBuilder.Create;
  for I := 1 to cBig do B.Append(StringOfChar('k', 2000)).Append(I).Append(#10);
  PutFile(Dir + 'c1.txt', RawByteString(B.ToString));
  B.Append('end'#10);
  PutFile(Dir + 'c2.txt', RawByteString(B.ToString));
  B.Free;
  P.SetFiles(Dir + 'c1.txt', Dir + 'c2.txt');
  CompareWait;
  P.View.SelectAll;
  P.View.Side := hdLeft;
  I := Calls;
  W := 0;
  T := GetTickCount;
  Key(Ord('C'), [ssCtrl]);
  W := GetTickCount - T;
  while (Calls = I) and (GetTickCount - T < 30000) do
  begin
    X := GetTickCount;
    Pump(5);
    W := Max(W, GetTickCount - X);
  end;
  Writeln(Format('  big copy: %d ms, longest screen wait %d ms, %d chars', [GetTickCount - T, W, Length(Got)]));
  Check('copy: limit', (Calls = I + 1) and (Length(Got) > 1000000));
  Check('copy: limit is told', Told(20000));
  Check('copy: screen is free', W < 400);
  P.CopyMaxChars := 25000;
  Copy1;
  Check('copy: few characters', (Length(Got) <= 25100) and (Length(Got) > 22000) and
    Told(12));
  P.CopyMaxChars := 50 * 1024 * 1024;
  { Cancelar: a area de transferencia fica como estava. }
  H := THook.Create;
  P.OnWait := H.OnWait;
  P.WaitAfterMs := 0;
  H.CancelAt := 1;
  I := Calls;
  Key(Ord('C'), [ssCtrl]);
  WaitJob;
  Check('copy: cancelled', Calls = I);
  P.OnWait := nil;
  P.WaitAfterMs := 400;
  H.Free;
  { Durante a comparacao tambem vale, e fechar no meio nao falha. }
  P.View.SelectAll;
  Key(Ord('C'), [ssCtrl]);
  P.StopAll;
  Check('copy: closed in the middle', not P.View.Busy);
  P.OnCopied := nil;
  ResetUserPrefsToDefaults;
  P.ClearAll;
end;

{ Autocompletar dos caminhos. A lista do Windows so' abre no campo com foco, e fecha quando outro
  programa vem para a frente: se isso acontecer no meio de um roteiro, ou se alguem usar o teclado
  ou o mouse, ele recomeca. }
procedure TestPaths;
var
  M: TfrmFastMerge;
  H: THook;
  S: THdSide;
  E: uPathEdit.TEdit;
  D: string;
  Names: TStringList;
  Tries, Lost: Integer;
  Start: Cardinal;

  { Ha' quanto tempo alguem usou o teclado ou o mouse deste computador. }
  function InputAge: Cardinal;
  var
    L: TLastInputInfo;
  begin
    L.cbSize := SizeOf(L);
    GetLastInputInfo(L);
    Result := GetTickCount - L.dwTime;
  end;

  function KeysDown: string;
  var
    K: Integer;
  begin
    Result := '';
    for K := 8 to 254 do
      if GetKeyState(K) < 0 then Result := Result + IntToHex(K, 2) + ' ';
  end;

  procedure Note(const AName: string; AOk: Boolean);
  begin
    if AOk then Names.AddObject(AName, TObject(1))
    else Names.AddObject(Format('%s [%s] Esc %d, list %s, focus %s, lost %d, input %d ms ago, keys %s', [AName, StringReplace(E.Text, D, '', []), H.Escapes,
      BoolToStr(E.ListOpen, True), BoolToStr(GetFocus = E.Handle, True), H.Lost, InputAge, KeysDown]), nil);
  end;

  procedure TakeFocus;
  begin
    if GetFocus <> E.Handle then Winapi.Windows.SetFocus(E.Handle);
  end;

  procedure Press(AKey: Word);
  begin
    PostMessage(E.Handle, WM_KEYDOWN, AKey, 1);
    PostMessage(E.Handle, WM_KEYUP, AKey, LPARAM($C0000001));
    Pump(150);
    { Depois de comparar, o foco vai para o texto: isso e' do programa. }
    if GetFocus = 0 then Inc(H.Lost);
  end;

  procedure TypeText(const AText: string);
  var
    C: Char;
  begin
    TakeFocus;
    for C in AText do PostMessage(E.Handle, WM_CHAR, Ord(C), 1);
    Pump(100);
  end;

  function WaitList: Boolean;
  var
    T: Cardinal;
  begin
    T := GetTickCount;
    while not E.ListOpen and (GetFocus = E.Handle) and (GetTickCount - T < 5000) do Pump(50);
    Result := E.ListOpen;
    if GetFocus <> E.Handle then Inc(H.Lost);
  end;

  procedure Scenario;
  var
    Tick: Cardinal;
  begin
    M.Panel.ClearAll;
    H.Escapes := 0;
    E.SetFocus;
    TakeFocus;
    E.Text := D;
    E.SelStart := Length(D);
    Pump(200);
    Note('text alone opens nothing', not E.ListOpen);
    TypeText('arq');
    Note('list', WaitList);
    Press(VK_ESCAPE);
    Note('Esc closes the list', not E.ListOpen and (H.Escapes = 0));
    Note('typed text stays', E.Text = D + 'arq');
    TypeText('u');
    Note('list again', WaitList);
    Press(VK_DOWN);
    Note('whole path, accents', E.Text = D + 'arquivo ação.txt');
    Press(VK_ESCAPE);
    Pump(100);
    { Pasta: Enter entra nela. }
    E.Text := D + 'folder um';
    Press(VK_RETURN);
    Note('Enter goes into the folder', E.Text = D + 'folder um\');
    TypeText('s');
    Note('list in the folder', WaitList);
    Press(VK_DOWN);
    Note('file in the folder', E.Text = D + 'folder um\second.txt');
    Press(VK_ESCAPE);
    { Esc antes de a lista abrir: desiste dela, sem fechar a aba. }
    H.Escapes := 0;
    E.Text := D;
    E.SelStart := Length(D);
    Pump(50);
    TakeFocus;
    PostMessage(E.Handle, WM_CHAR, Ord('a'), 1);
    Press(VK_ESCAPE);
    Pump(300);
    Note('Esc before the list: tab stays', H.Escapes = 0);
    Note('Esc before the list: no list later', not E.ListOpen);
    Press(VK_ESCAPE);
    Note('Esc before the list: the next one closes', H.Escapes = 1);
    { Rede lenta: a procura ainda nao acabou, bem depois da ultima letra. Esc desiste dela, a lista
      nao abre atrasada, e o seguinte fecha. Sem Esc, a lista abre quando os nomes chegam. }
    uPathEdit.TEdit.SlowMs := 2500;
    try
      for var Esc := True downto False do
      begin
        E.Perform(CM_RECREATEWND, 0, 0);
        E.HandleNeeded;
        H.Escapes := 0;
        TakeFocus;
        E.Text := D;
        E.SelStart := Length(D);
        TypeText('a');
        if Esc then
        begin
          Pump(PATH_SEARCH_MS + 500);
          Note('slow: still searching', not E.ListOpen);
          Press(VK_ESCAPE);
          Note('slow: Esc keeps the tab', H.Escapes = 0);
          Pump(2000);
          Note('slow: no list later', not E.ListOpen);
          Press(VK_ESCAPE);
          Note('slow: the next one closes', H.Escapes = 1);
        end
        else
        begin
          Note('slow: the list opens in the end', WaitList);
          Press(VK_ESCAPE);
          Note('slow: Esc closes only the list', not E.ListOpen and (H.Escapes = 0));
        end;
      end;
      { Fechar a janela no meio da procura nao espera a rede. }
      E.Perform(CM_RECREATEWND, 0, 0);
      E.HandleNeeded;
      E.Text := D;
      E.SelStart := Length(D);
      TypeText('a');
      Tick := GetTickCount;
      E.Perform(CM_RECREATEWND, 0, 0);
      E.HandleNeeded;
      Note('slow: closing does not wait', GetTickCount - Tick < 1000);
    finally
      uPathEdit.TEdit.SlowMs := 0;
    end;
    { Ctrl+V conta como digitar: Esc antes da lista so' desiste dela; sem Esc, a lista abre. }
    H.PasteEdit := E;
    H.PasteText := D + 'arq';
    H.PasteOld := E.WindowProc;
    E.WindowProc := H.PasteProc;
    uPathEdit.TEdit.SlowMs := 2500;
    try
      for var Esc := True downto False do
      begin
        E.Perform(CM_RECREATEWND, 0, 0);
        E.HandleNeeded;
        { Esquece a letra do caso anterior: aqui so' a colagem conta. }
        Press(VK_ESCAPE);
        H.Escapes := 0;
        H.Pastes := 0;
        E.Text := '';
        TypeText(^V);
        Note('paste: text', (H.Pastes = 1) and (E.Text = D + 'arq'));
        if Esc then
        begin
          Press(VK_ESCAPE);
          Note('paste: Esc keeps the tab', H.Escapes = 0);
          Pump(3000);
          Note('paste: no list later', not E.ListOpen);
          Press(VK_ESCAPE);
          Note('paste: the next one closes', H.Escapes = 1);
        end
        else
        begin
          Note('paste: the list opens', WaitList);
          Press(VK_ESCAPE);
          Note('paste: Esc closes only the list', not E.ListOpen and (H.Escapes = 0));
        end;
      end;
    finally
      uPathEdit.TEdit.SlowMs := 0;
      E.WindowProc := H.PasteOld;
    end;
    { Nada parecido na pasta: passado o tempo da procura, um so' Esc fecha. }
    H.Escapes := 0;
    TakeFocus;
    E.Text := D;
    E.SelStart := Length(D);
    TypeText('zzz');
    Pump(2 * PATH_SEARCH_MS + 500);
    Press(VK_ESCAPE);
    Note('Esc without a list closes', H.Escapes = 1);
    { Um so' Enter: escolhe na lista e compara. }
    if S = hdRight then
    begin
      M.Panel.PathEdit(hdLeft).Text := D + 'arquivo ação.txt';
      E.Text := D + 'folder um\';
      E.SelStart := 999;
      TypeText('s');
      Note('list before Enter', WaitList);
      Press(VK_DOWN);
      { Sem o arquivo no campo, comparar abriria um aviso. }
      if E.Text = D + 'folder um\second.txt' then
      begin
        Press(VK_RETURN);
        Pump(500);
      end;
      Note('Enter compares', M.Panel.Model.State = hsDone);
      Note('list is gone', not E.ListOpen);
      M.Panel.ClearAll;
      M.Panel.PathEdit(hdLeft).Text := D + 'arquivo ação.txt';
      E.Text := D + 'folder um\second.txt';
      E.SetFocus;
      Press(VK_RETURN);
      Pump(500);
      Note('Enter with the list closed', M.Panel.Model.State = hsDone);
      E.SetFocus;
    end;
    { A janela refeita (skin, escala) continua com a lista. }
    E.Perform(CM_RECREATEWND, 0, 0);
    E.HandleNeeded;
    Note('still on after the window is remade', Assigned(E.Auto));
    H.Escapes := 0;
    Press(VK_ESCAPE);
    Note(Format('next Esc closes the tab (%d, list %s, model %d)', [H.Escapes, BoolToStr(E.ListOpen, True),
      Ord(M.Panel.Model.State)]), H.Escapes = 1);
  end;

begin
  D := Dir + 'auto\';
  ForceDirectories(D + 'folder um');
  PutFile(D + 'arquivo ação.txt', 'a'#10);
  PutFile(D + 'folder um\second.txt', 'b'#10);
  Names := TStringList.Create;
  H := THook.Create;
  M := TfrmFastMerge.CreateHosted(nil, F, '');
  try
    M.OnEscapeEmbedded := H.OnEscape;
    Application.OnDeactivate := H.OnDeactivate;
    Pump(100);
    for S := hdLeft to hdRight do
    begin
      E := M.Panel.PathEdit(S) as uPathEdit.TEdit;
      Check('path: skin name', E.ClassName = 'TEdit');
      Check('path: on', Assigned(E.Auto));
      Tries := 0;
      repeat
        Inc(Tries);
        Names.Clear;
        Lost := H.Lost;
        Start := GetTickCount;
        Scenario;
        { Shift ou uma letra de quem usa o computador, na janela do teste, tambem muda o resultado. }
        if InputAge < GetTickCount - Start then Inc(H.Lost);
      until (Names.IndexOfObject(nil) < 0) or (H.Lost = Lost) or (Tries = 5);
      for var I := 0 to Names.Count - 1 do
        Check('path: ' + Names[I], Names.Objects[I] <> nil);
      if Tries > 1 then Writeln(Format('  path: focus lost, or the computer in use: %d tries', [Tries]));
    end;
  finally
    Application.OnDeactivate := nil;
    M.Free;
    H.Free;
    Names.Free;
  end;
end;

{ AFrom..ATo: partes que rodam ao mesmo tempo, cada uma com o seu sorteio. }
procedure TestReview(AFrom, ATo: Integer);
var
  I, J, N, Seen: Integer;
  L1, R1, L2, R2: RawByteString;
  Cancel: Boolean;
  Skipped: Integer;
  V: TListView;
  K: Word;
  D: TForm;

  procedure Settle;
  var
    T: Cardinal;
  begin
    WaitJob;
    T := GetTickCount;
    repeat Pump(200) until (P.Model.State <> hsRunning) or (GetTickCount - T > 20000);
    Pump(200);
  end;

begin
  Cancel := False;
  Seen := 0;
  FmDlgProbe :=
    function(ADlg: TObject): Boolean
    var
      Q: Integer;
    begin
      Inc(Seen);
      D := TForm(ADlg);
      V := nil;
      for Q := 0 to D.ComponentCount - 1 do
        if D.Components[Q] is TListView then V := TListView(D.Components[Q]);
      V.HandleNeeded;
      N := V.Items.Count;
      Skipped := 0;
      for Q := 0 to N - 1 do
      begin
        Check('review row has text', (V.Items[Q].SubItems.Count = 3) and (V.Items[Q].SubItems[0] <> '') and
          (V.Items[Q].SubItems[1] + V.Items[Q].SubItems[2] <> ''));
        if (Random(2) = 0) and (Skipped < N - 1) then
        begin
          ListView_SetItemState(V.Handle, -1, 0, LVIS_SELECTED);
          ListView_SetItemState(V.Handle, Q, LVIS_SELECTED, LVIS_SELECTED);
          K := VK_SPACE;
          V.OnKeyDown(V, K, []);
          Inc(Skipped);
          Check('review box off', V.Items[Q].Caption[1] = #$2610);
        end;
      end;
      Result := not Cancel;
    end;
  try
    RandSeed := RandSeed + AFrom;
    for I := AFrom to ATo do
    begin
      RandomScreen(Dir + 'r1.txt', Dir + 'r2.txt');
      RandomDecisions;
      { Ultima linha sem quebra: grava e compara de novo; o que ficou volta depois. }
      if I mod 5 = 0 then
      begin
        L1 := GetFile(Dir + 'r1.txt');
        SetLength(L1, Length(L1) - 2);
        PutFile(Dir + 'r1.txt', L1 + 'z');
        PutFile(Dir + 'r2.txt', GetFile(Dir + 'r2.txt') + 'more'#13#10'last');
        P.ReviewSave := False;
        P.Model.TakeBlocks(0, P.Model.Count - 1, htNone);
        P.ClearAll;
        P.SetFiles(Dir + 'r1.txt', Dir + 'r2.txt');
        CompareWait;
        P.Model.TakeBlocks(P.Model.Count - 1, P.Model.Count - 1, htRight);
        P.Model.TakeBlocks(0, 0, htLeft);
        P.View.Sync;
      end;
      if P.Model.PendingCount(hdLeft) + P.Model.PendingCount(hdRight) = 0 then Continue;
      { O resultado de salvar tudo de uma vez, em copias. }
      L1 := GetFile(Dir + 'r1.txt');
      R1 := GetFile(Dir + 'r2.txt');
      P.ReviewSave := False;
      P.UndoSaves := True;
      Key(Ord('S'), [ssCtrl]);
      Settle;
      L2 := GetFile(Dir + 'r1.txt');
      R2 := GetFile(Dir + 'r2.txt');
      Check('saved something ' + IntToStr(I), (L1 <> L2) or (R1 <> R2));
      for J := 1 to 2 do
        if P.Model.CanUndoSave then
        begin
          Answers := 'y';
          Key(Ord('Z'), [ssCtrl]);
          Settle;
          Answers := '';
        end;
      Check('back to the start ' + IntToStr(I), (GetFile(Dir + 'r1.txt') = L1) and (GetFile(Dir + 'r2.txt') = R1));
      P.ReviewSave := True;
      Cancel := True;
      Key(Ord('S'), [ssCtrl]);
      Settle;
      Check('review cancelled ' + IntToStr(I), (GetFile(Dir + 'r1.txt') = L1) and (GetFile(Dir + 'r2.txt') = R1));
      Cancel := False;
      Key(Ord('S'), [ssCtrl]);
      Settle;
      Check(Format('unchecked stay pending %d (%d of %d)', [I, Skipped, N]),
        P.Model.PendingCount(hdLeft) + P.Model.PendingCount(hdRight) = Skipped);
      P.ReviewSave := False;
      Key(Ord('S'), [ssCtrl]);
      Settle;
      Check('in two steps = at once ' + IntToStr(I), (GetFile(Dir + 'r1.txt') = L2) and (GetFile(Dir + 'r2.txt') = R2));
    end;
    Check('review shown', Seen > ATo - AFrom);
  finally
    FmDlgProbe := nil;
    P.ReviewSave := False;
  end;
end;

{ A gravacao tira linhas acima do cursor e a tela bate no comeco do arquivo: desfazer volta a
  altura de antes, a nao ser que o usuario tenha andado. }
procedure TestTop;
var
  I: Integer;
  A, B: RawByteString;

  procedure Step(AKey: Char; const AName: string; const ACaret, ATop: Int64);
  var
    C: Cardinal;
  begin
    if AKey <> #0 then Key(Ord(AKey), [ssCtrl]);
    WaitJob;
    C := GetTickCount;
    repeat Pump(20) until (P.Model.State <> hsRunning) or (GetTickCount - C > 20000);
    Pump(150);
    Check(Format('top, %s: line %d, first %d', [AName, P.View.Caret, P.View.TopRow]),
      (P.View.Caret = ACaret) and (P.View.TopRow = ATop));
  end;

begin
  P.ReviewSave := False;
  P.AskUndo := False;
  P.UndoSaves := True;
  F.Height := 420;
  A := '';
  B := '';
  for I := 1 to 200 do
  begin
    A := A + RawByteString('text ' + IntToStr(I) + #10);
    if (I < 3) or (I > 7) then B := B + RawByteString('text ' + IntToStr(I) + #10);
  end;
  PutFile(Dir + 'p1.txt', A);
  PutFile(Dir + 'p2.txt', B);
  P.SetFiles(Dir + 'p1.txt', Dir + 'p2.txt');
  CompareWait;
  P.View.Context := -1;
  P.View.GotoRow(0);
  P.View.GotoRow(8);
  P.Model.TakeBlocks(0, 0, htRight);
  P.View.Sync;
  Step(#0, 'start', 8, 0);
  for I := 1 to 3 do
  begin
    Step('S', 'saved', 3, 0);
    Step('Z', 'undone', 8, 0);
    Step('Y', 'redone', 3, 0);
    Step('Z', 'undone again', 8, 0);
  end;
  { Cinco linhas abaixo da primeira da tela; gravado, so' cabem tres. }
  P.View.ScrollWheel(-120);
  Step(#0, 'scrolled', 8, 3);
  Step('S', 'saved scrolled', 3, 0);
  Step('Z', 'undone scrolled', 8, 3);
  Step('Y', 'redone scrolled', 3, 0);
  { O usuario andou depois de gravar: vale onde ele esta'. }
  P.View.GotoRow(4);
  Step('Z', 'undone after moving', 9, 5);
  P.Model.TakeBlocks(0, P.Model.Count - 1, htNone);
  P.ClearAll;
  P.AskUndo := True;
  F.Height := 700;
end;

{ Depois de gravar, desfazer e refazer a gravacao, o cursor segue a mesma linha, na mesma altura. }
procedure TestPlace(APart: Integer);
var
  I, J, N, Gone, Kept, Again: Integer;
  Row, Off: Int64;
  R: TDvRow;
  T: THdTake;
  Was: string;
  Picked: Boolean;
  BigA, BigB: RawByteString;

  function TextOf(S: THdSide; const ALine: Int64): string;
  var
    L: TArray<RawByteString>;
  begin
    Result := '-';
    if ALine < 1 then Exit;
    L := P.Model.ReadLines(S, ALine, 1, 200);
    if Length(L) > 0 then Result := string(L[0]);
  end;

  function Here: string;
  var
    X: TDvRow;
  begin
    if not P.View.Resolve(P.View.Caret, X) then Exit('nowhere');
    if (X.Kind = dvGap) then Exit('gap');
    Result := TextOf(hdLeft, X.Line[hdLeft]) + ' / ' + TextOf(hdRight, X.Line[hdRight]);
  end;

  procedure Settle;
  var
    C: Cardinal;
  begin
    WaitJob;
    C := GetTickCount;
    repeat Pump(20) until (P.Model.State <> hsRunning) or (GetTickCount - C > 20000);
    Pump(150);
  end;

  procedure Same(const AName: string);
  var
    Want, Last: Int64;
  begin
    { Com as iguais ocultas, a linha pode ficar escondida quando a diferenca vizinha some. }
    Check(Format('%s %d: line [%s] was [%s]', [AName, I, Here, Was]), (Here = Was) or
      ((Here = 'gap') and (P.View.Context >= 0) and (R.Kind = dvEqual) and (AName <> 'all undone')));
    Check(AName + ' selection ' + IntToStr(I), P.View.HasSelection = Picked);
    Last := Max(Int64(0), P.View.Total - 1);
    { As pontas do arquivo limitam a rolagem. }
    Want := P.View.Caret - Off;
    if (Want >= 0) and (P.View.TopRow <> Want) then
      Check(Format('%s %d: height %d, was %d', [AName, I, P.View.Caret - P.View.TopRow, Off]),
        P.View.TopRow + 60 > Last);
  end;

begin
  P.ReviewSave := False;
  P.AskUndo := False;
  P.UndoSaves := True;
  F.Height := 420;
  Gone := 0;
  Kept := 0;
  Again := 0;
  RandSeed := RandSeed + APart;
  if APart < 5 then
  for I := APart * 15 - 14 to APart * 15 do
  begin
    RandomScreen(Dir + 'p1.txt', Dir + 'p2.txt');
    if I mod 3 = 0 then P.View.Context := 2 else P.View.Context := -1;
    { O cursor em qualquer linha; o bloco dele, se houver, fica por decidir. }
    N := 0;
    repeat
      Row := Random(P.View.Total);
      Inc(N);
    until P.View.Resolve(Row, R) and (R.Kind <> dvGap) and ((R.Kind = dvBlock) or (I mod 4 = 0) or (N > 200));
    if R.Kind = dvBlock then Inc(Kept);
    for J := 0 to P.Model.Count - 1 do
      if J <> R.Block then
      begin
        case I mod 5 of
          0: T := htLeft;
          1: T := htRight;
        else
          T := THdTake(Random(3));
        end;
        P.Model.TakeBlocks(J, J, T);
      end;
    P.View.Sync;
    if P.Model.PendingCount(hdLeft) + P.Model.PendingCount(hdRight) = 0 then Continue;
    P.View.GotoRow(Row);
    Picked := I mod 7 <> 0;
    if not Picked then P.View.ClearSelection;
    Was := Here;
    if Was <> 'gap' then
    begin
      Off := P.View.Caret - P.View.TopRow;
      Key(Ord('S'), [ssCtrl]);
      Settle;
      Same('save');
      if (R.Kind = dvBlock) and Picked then Check('still the current difference ' + IntToStr(I), P.View.CurBlock >= 0);
      for J := 1 to 2 do
        if P.Model.CanUndoSave then
        begin
          Key(Ord('Z'), [ssCtrl]);
          Settle;
          Same('undo');
        end;
      Same('all undone');
      while P.Model.CanRedoSave do
      begin
        Key(Ord('Y'), [ssCtrl]);
        Settle;
        Same('redo');
      end;
    end;
    P.View.Context := -1;
    P.Model.TakeBlocks(0, P.Model.Count - 1, htNone);
  end;
  { A diferenca do cursor e' a gravada: fica nas linhas que ficaram. }
  Picked := True;
  if APart = 5 then
  for I := 1 to 20 do
  begin
    RandomScreen(Dir + 'p1.txt', Dir + 'p2.txt');
    P.Model.TakeBlocks(0, P.Model.Count - 1, htLeft);
    P.View.Sync;
    for J := 0 to P.Model.Count - 1 do
      if P.Model.Blocks[J].Count[hdLeft] > 0 then
      begin
        P.View.GotoRow(P.View.RowOfBlock(J));
        if Random(2) = 0 then Break;
      end;
    if not P.View.Resolve(P.View.Caret, R) or (R.Line[hdLeft] = 0) then Continue;
    Inc(Gone);
    Off := P.View.Caret - P.View.TopRow;
    Was := TextOf(hdLeft, R.Line[hdLeft]) + ' / ' + TextOf(hdLeft, R.Line[hdLeft]);
    Key(Ord('S'), [ssCtrl]);
    Settle;
    Same('saved one');
  end;
  { Arquivo sem quebra no fim: a gravacao compara tudo de novo e volta ao lugar. }
  if APart = 5 then
  for I := 1 to 3 do
  begin
    P.ClearAll;
    BigA := '';
    BigB := '';
    for J := 1 to 200 do
    begin
      if J mod 20 <> 0 then BigA := BigA + RawByteString('text ' + IntToStr(J) + #10);
      if J mod 50 = 10 then BigB := BigB + RawByteString('changed ' + IntToStr(J) + #10)
      else BigB := BigB + RawByteString('text ' + IntToStr(J) + #10);
    end;
    SetLength(BigA, Length(BigA) - 1);
    BigB := BigB + 'more 1'#10'more 2'#10;
    PutFile(Dir + 'p1.txt', BigA);
    PutFile(Dir + 'p2.txt', BigB);
    P.SetFiles(Dir + 'p1.txt', Dir + 'p2.txt');
    CompareWait;
    for J := 0 to P.Model.Count - 1 do
      if J <> 8 then P.Model.TakeBlocks(J, J, htRight);
    P.View.Sync;
    P.View.GotoRow(P.View.RowOfBlock(8));
    Picked := True;
    Was := Here;
    Off := P.View.Caret - P.View.TopRow;
    N := P.Model.Version;
    Key(Ord('S'), [ssCtrl]);
    Settle;
    if P.Model.Version > N + 1 then Inc(Again);
    Same('compared again');
    Check('compared again: current ' + IntToStr(I), P.View.CurBlock >= 0);
    P.Model.TakeBlocks(0, P.Model.Count - 1, htNone);
  end;
  Writeln(Format('  kept %d, saved %d, compared again %d', [Kept, Gone, Again]));
  Check('all cases seen', ((APart < 5) and (Kept > 5)) or ((Gone > 10) and (Again = 3)));
  P.ClearAll;
  P.AskUndo := True;
  F.Height := 700;
end;

procedure TestSession;
var
  I: Integer;
  Old: string;
  Row: Int64;
  L1, R1, L2, R2, B: RawByteString;
begin
  for I := 1 to 25 do
  begin
    RandomScreen(Dir + 's1.txt', Dir + 's2.txt');
    RandomDecisions;
    P.View.HideSeen := Odd(I);
    if I mod 3 = 0 then P.View.Context := 3 else P.View.Context := -1;
    P.View.GotoDiff(-2);
    Row := P.View.Caret;
    Old := State;
    P.StartSaveSession(Dir + 's.ffmerge');
    WaitJob;
    Check('session keeps the screen', State = Old);
    { Tudo guardado: limpar nao pergunta (uma pergunta aqui terminaria o teste). }
    Check('nothing to lose', P.ConfirmDiscard);
    P.ClearAll;
    P.PathEdit(hdLeft).SetFocus;
    Check('cleared', P.Model.Count = 0);
    P.View.OnDropFile(hdLeft, Dir + 's.ffmerge');
    WaitJob;
    Check('same state ' + IntToStr(I), State = Old);
    Check('same screen ' + IntToStr(I), (P.View.HideSeen = Odd(I)) and (P.View.Caret = Row) and
      (P.View.Context = IfThen(I mod 3 = 0, 3, -1)));
    { O controle ativo da janela, e nao o foco do Windows: outro programa pode estar na frente. }
    Check('keys go to the panes', F.ActiveControl = P.View);
    Check('paths back', SameText(P.PathEdit(hdLeft).Text, Dir + 's1.txt') and
      SameText(P.PathEdit(hdRight).Text, Dir + 's2.txt'));
    P.View.HideSeen := False;
    P.View.Context := -1;
    CheckRows('session ' + IntToStr(I));
    { Salvar depois de retomar da' o mesmo que salvar direto. }
    L1 := GetFile(Dir + 's1.txt');
    R1 := GetFile(Dir + 's2.txt');
    Key(Ord('S'), [ssCtrl]);
    WaitJob;
    P.Model.WaitDone;
    Pump(400);
    L2 := GetFile(Dir + 's1.txt');
    R2 := GetFile(Dir + 's2.txt');
    P.ClearAll;
    PutFile(Dir + 's1.txt', L1);
    PutFile(Dir + 's2.txt', R1);
    Check('decisions written ' + IntToStr(I), (L1 <> L2) or (R1 <> R2) or (Pos('ED', Old) + Pos('|1', Old) + Pos('|2', Old) = 0));
  end;
  { Arquivo mudado: avisa e a tela fica como estava. }
  RandomScreen(Dir + 's1.txt', Dir + 's2.txt');
  P.StartSaveSession(Dir + 's.ffmerge');
  WaitJob;
  P.ClearAll;
  RandomScreen(Dir + 'x1.txt', Dir + 'x2.txt');
  PutFile(Dir + 's2.txt', GetFile(Dir + 's2.txt') + 'one more');
  Old := State;
  Answers := 'y';
  P.StartOpenSession(Dir + 's.ffmerge');
  WaitJob;
  Pump(400);
  Check('told which file changed', (Answers = '') and (Pos('s2.txt', Asked) > 0));
  Check('screen untouched', (State = Old) and SameText(P.PathEdit(hdLeft).Text, Dir + 'x1.txt'));
  { Estragada em qualquer ponto: nunca abre, nunca quebra. }
  RandomDecisions;
  P.StartSaveSession(Dir + 'bad.ffmerge');
  WaitJob;
  B := GetFile(Dir + 'bad.ffmerge');
  Old := State;
  for I := 1 to 25 do
  begin
    L1 := B;
    if I mod 4 = 0 then SetLength(L1, Random(Length(B)))
    else
    begin
      Row := 1 + Random(Length(B));
      L1[Row] := AnsiChar(Ord(L1[Row]) xor (1 + Random(255)));
    end;
    PutFile(Dir + 'bad.ffmerge', L1);
    Answers := 'y';
    P.StartOpenSession(Dir + 'bad.ffmerge');
    WaitJob;
    Pump(350);
    Check('damaged session ' + IntToStr(I), (Answers = '') and (Pos(TrText('FMx.SesBad'), Asked) > 0) and (State = Old));
  end;
  Answers := '';
  { Tres arquivos: a base volta junto. }
  P.ClearAll;
  PutFile(Dir + 'b0.txt', 'k1'#10'one'#10'k2'#10'two'#10'k3'#10'three'#10);
  PutFile(Dir + 'b1.txt', 'k1'#10'ONE'#10'k2'#10'two'#10'k3'#10'left'#10);
  PutFile(Dir + 'b2.txt', 'k1'#10'one'#10'k2'#10'TWO'#10'k3'#10'right'#10);
  P.SetFiles(Dir + 'b1.txt', Dir + 'b2.txt');
  CompareWait;
  P.StartBase(Dir + 'b0.txt');
  WaitJob;
  Old := State;
  P.StartSaveSession(Dir + 's.ffmerge');
  WaitJob;
  P.ClearAll;
  P.StartOpenSession(Dir + 's.ffmerge');
  WaitJob;
  Check('base back', P.Model.HasBase and (State = Old) and SameText(P.Model.BasePath, Dir + 'b0.txt'));
  Check('base text', P.Model.BaseText(6, 100) = 'three');
  P.ClearAll;
end;

procedure TestSeen;
var
  I, N: Integer;
  Seen: string;

  function Marks: string;
  var
    Q: Integer;
  begin
    Result := '';
    for Q := 0 to P.Model.Count - 1 do Result := Result + IntToStr(Ord(P.Model.Blocks[Q].Seen));
  end;

begin
  for I := 1 to 15 do
  begin
    RandomScreen(Dir + 'v1.txt', Dir + 'v2.txt');
    P.View.HideSeen := I mod 3 = 0;
    P.View.GotoDiff(-2);
    N := 0;
    { Espaco marca e avanca ate' acabar. }
    while (P.Model.DoneCount < P.Model.SeenTotal) and (N < 1000) do
    begin
      Key(VK_SPACE, []);
      Inc(N);
      Check('one more', P.Model.DoneCount = N);
    end;
    Check('space goes through all ' + IntToStr(I), N = P.Model.Count);
    if P.View.HideSeen then
    begin
      P.View.Context := -1;
      Check('hidden = one row each', P.View.Total < P.Model.EndLine(hdLeft) + P.Model.EndLine(hdRight));
      Check('none to visit', not P.View.GotoDiff(-2));
      P.View.HideSeen := False;
    end;
    CheckRows('seen ' + IntToStr(I));
    { Espaco de novo desmarca. }
    P.View.GotoDiff(-2);
    Key(VK_SPACE, []);
    Check('space unmarks', not P.Model.Blocks[0].Seen);
    { F5 com os mesmos arquivos mantem as marcas. }
    Seen := Marks;
    CompareWait;
    Check('marks after F5 ' + IntToStr(I), Marks = Seen);
    { Proxima pula as revisadas. }
    P.View.GotoRow(0);
    P.View.ClearSelection;
    Key(VK_F8, []);
    Check('next skips the reviewed', P.View.CurBlock = 0);
    { Outro arquivo: pergunta antes de perder. }
    if I = 1 then
    begin
      Answers := 'n';
      Check('asks before losing marks', not P.ConfirmDiscard and (Pos(TrText('FMx.SeenLost'), Asked) > 0));
    end;
    P.ClearAll;
    Check('clear', P.Model.SeenMarks = 0);
  end;
end;

{ Um milhao de diferencas: nada pode parecer travado. }
procedure TestBig;
var
  A, B: TStringBuilder;
  I, N: Integer;
  T: Cardinal;
  C: THdDecisions;
  Old: Int64;
  Ask: Boolean;

  procedure Took(const AName: string; AMax: Cardinal);
  begin
    T := GetTickCount - T;
    Writeln(Format('  %s: %d ms', [AName, T]));
    Check(Format('%s fast enough (%d ms)', [AName, T]), T <= AMax);
    T := GetTickCount;
  end;

begin
  A := TStringBuilder.Create;
  B := TStringBuilder.Create;
  for I := 1 to 1000000 do
  begin
    A.Append('same line ').Append(I).Append(#10'left ').Append(I).Append(#10);
    B.Append('same line ').Append(I).Append(#10'right ').Append(I).Append(#10);
  end;
  PutFile(Dir + 'm1.txt', RawByteString(A.ToString));
  PutFile(Dir + 'm2.txt', RawByteString(B.ToString));
  A.Free;
  B.Free;
  P.SetFiles(Dir + 'm1.txt', Dir + 'm2.txt');
  CompareWait;
  Writeln('  blocks: ', P.Model.Count);
  Check('a million', P.Model.Count > 900000);
  T := GetTickCount;
  P.Model.TakeBlocks(0, P.Model.Count - 1, htLeft);
  P.View.Sync;
  P.ReviewSave := False;
  Pump;
  Took('take all', 1500);
  P.Model.MarkSeen(0, P.Model.Count div 2, True);
  P.View.Sync;
  Pump;
  Took('mark half', 1000);
  P.View.HideSeen := True;
  Pump;
  P.View.HideSeen := False;
  Pump;
  Took('hide and show', 1500);
  FmDlgProbe :=
    function(ADlg: TObject): Boolean
    begin
      Result := False;
    end;
  Ask := True;
  ReviewChanges(F, P.Model, True, True, Ask);
  FmDlgProbe := nil;
  Took('review window', 2000);
  C := P.Model.TakeDecisions(True);
  N := Length(C);
  Took('keep decisions', 2000);
  P.Model.TakeBlocks(0, P.Model.Count - 1, htNone);
  T := GetTickCount;
  Check('all decisions fit', P.Model.ApplyDecisions(C) = 0);
  Check('all are back', (N = P.Model.Count) and (P.Model.PendingCount(hdRight) = N));
  Took('put them back', 3000);
  C := nil;
  P.StartSaveSession(Dir + 'm.ffmerge');
  WaitJob;
  Took('save session', 15000);
  Writeln('  session bytes: ', Length(GetFile(Dir + 'm.ffmerge')));
  Old := P.Model.DiffTotal;
  P.ClearAll;
  T := GetTickCount;
  P.StartOpenSession(Dir + 'm.ffmerge');
  WaitJob;
  Took('open session', 15000);
  Check('session of a million', (P.Model.DiffTotal = Old) and (P.Model.PendingCount(hdRight) = N));
  P.ClearAll;
end;

procedure TestDisk;
var
  T: Cardinal;

  function Notice(AWant: Boolean): Boolean;
  begin
    T := GetTickCount;
    repeat Pump(50) until ((P.DiskText <> '') = AWant) or (GetTickCount - T > 6000);
    Result := (P.DiskText <> '') = AWant;
  end;

  function Btn(const ACaption: string): TButton;
  var
    I: Integer;
  begin
    Result := nil;
    for I := 0 to P.DiskPanel.ControlCount - 1 do
      if (P.DiskPanel.Controls[I] is TButton) and (TButton(P.DiskPanel.Controls[I]).Caption = ACaption) then
        Result := TButton(P.DiskPanel.Controls[I]);
  end;

  procedure Layout(AWidth: Integer);
  var
    I: Integer;
    A, B: TControl;
    J: Integer;
  begin
    F.Width := AWidth;
    Pump(50);
    for I := 0 to P.DiskPanel.ControlCount - 1 do
    begin
      A := P.DiskPanel.Controls[I];
      Check('notice inside ' + IntToStr(AWidth), (A.Left >= 0) and (A.Top >= 0) and
        (A.Left + A.Width <= P.DiskPanel.ClientWidth) and (A.Top + A.Height <= P.DiskPanel.ClientHeight));
      for J := I + 1 to P.DiskPanel.ControlCount - 1 do
      begin
        B := P.DiskPanel.Controls[J];
        Check('notice apart ' + IntToStr(AWidth), not TRect.Intersect(A.BoundsRect, B.BoundsRect).IntersectsWith(A.BoundsRect));
      end;
    end;
    Check('panes under the notice', P.View.Top >= P.DiskPanel.Top + P.DiskPanel.Height);
  end;

begin
  PutFile(Dir + 'k1.txt', 'a'#10'b'#10);
  PutFile(Dir + 'k2.txt', 'a'#10'c'#10);
  P.SetFiles(Dir + 'k1.txt', Dir + 'k2.txt');
  CompareWait;
  Pump(1200);
  Check('quiet when nothing changed', P.DiskText = '');
  PutFile(Dir + 'k2.txt', 'a'#10'cc'#10);
  Check('notice', Notice(True) and (Pos('k2.txt', P.DiskText) > 0) and (Pos('k1.txt', P.DiskText) = 0));
  Layout(1200);
  Layout(800);
  Layout(520);
  F.Width := 1200;
  Btn(TrText('FMx.CompareAgain')).Click;
  P.Model.WaitDone;
  Check('gone after comparing', Notice(False));
  Pump(1200);
  Check('stays gone', P.DiskText = '');
  { A propria gravacao nao avisa. }
  P.Model.TakeBlocks(0, 0, htLeft);
  P.View.Sync;
  Key(Ord('S'), [ssCtrl]);
  WaitJob;
  Pump(1200);
  Check('own save is not a change', P.DiskText = '');
  PutFile(Dir + 'k1.txt', 'other'#10);
  Check('notice left', Notice(True) and (Pos('k1.txt', P.DiskText) > 0));
  Btn(TrText('FMx.Ignore')).Click;
  Pump(1200);
  Check('ignored', P.DiskText = '');
  CompareWait;
  System.SysUtils.DeleteFile(Dir + 'k1.txt');
  Check('deleted file', Notice(True));
  P.ClearAll;
  Check('cleared', P.DiskText = '');
end;

procedure SaveForm(AForm: TCustomForm; const AName: string);
var
  B: TBitmap;
  G: TPngImage;
begin
  B := TBitmap.Create;
  G := TPngImage.Create;
  try
    B.SetSize(AForm.Width, AForm.Height);
    B.Canvas.Lock;
    PrintWindow(AForm.Handle, B.Canvas.Handle, 0);
    B.Canvas.Unlock;
    G.Assign(B);
    G.SaveToFile(IncludeTrailingPathDelimiter(ParamStr(2)) + AName + '.png');
  finally
    G.Free;
    B.Free;
  end;
end;

procedure CheckIn(ABox: TWinControl; AScroll: Boolean; const Name: string);
var
  I, J: Integer;
  C: TControl;
  Q, M: TRect;
  Ok, Cut: Boolean;
  Cv: TBitmap;
begin
  Ok := True;
  Cut := False;
  Cv := TBitmap.Create;
  try
    Cv.Canvas.Font.Assign(TPanel(ABox).Font);
    for I := 0 to ABox.ControlCount - 1 do
    begin
      C := ABox.Controls[I];
      if not C.Visible then Continue;
      Ok := Ok and (C.Left >= 0) and (C.Left + C.Width <= ABox.ClientWidth) and
        (AScroll or (C.Top + C.Height <= ABox.ClientHeight));
      for J := 0 to I - 1 do
        if ABox.Controls[J].Visible and IntersectRect(Q, C.BoundsRect, ABox.Controls[J].BoundsRect) then Ok := False;
      M := Rect(0, 0, C.Width, 0);
      if C is TLabel then
      begin
        DrawText(Cv.Canvas.Handle, PChar(TLabel(C).Caption), -1, M, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
        Cut := Cut or (M.Bottom > C.Height) or (M.Right > C.Width);
      end
      else if C is TButton then
        Cut := Cut or (Cv.Canvas.TextWidth(TButton(C).Caption) + 8 > C.Width)
      else if C is TCheckBox then
      begin
        M.Right := C.Width - 20;
        DrawText(Cv.Canvas.Handle, PChar(TCheckBox(C).Caption), -1, M, DT_CALCRECT or DT_WORDBREAK);
        Cut := Cut or (M.Bottom > C.Height + 1);
      end;
    end;
  finally
    Cv.Free;
  end;
  Check('dialog fits ' + Name, Ok);
  Check('dialog text ' + Name, not Cut);
end;

{ As quatro janelas em todos os idiomas: nada cortado nem sobreposto, com 800x600 e tela grande. }
procedure TestDialogs(AShots: Boolean);
var
  L: TAppLanguage;
  Name: string;
  Small: Boolean;
  Ru: TDiffRules;
  Ko: TKeyOptions;
  Me: THdMergeRule;
  Tk: THdTake;
  T, T0: string;
  Seen: Integer;
  LogOn: Boolean;
  Cn: TDxCounts;
  Kd: THdKind;
  Ex: TDxOptions;

begin
  Ru := TDiffRules.Default;
  Ru.Ignore := '3';
  Ru.Tolerance := 0.01;
  Ko := Default(TKeyOptions);
  Ko.Rules := Ru;
  Ko.Key := 'id';
  Me := Default(THdMergeRule);
  Me.Text := 'erro';
  Me.Kinds := [hkChanged];
  PutFile(Dir + 'd1.txt', 'x'#10'a1 '#9'text'#10'y'#10'only'#10'z'#10);
  PutFile(Dir + 'd2.txt', 'x'#10'b1 text'#10'y'#10'z'#10);
  P.SetFiles(Dir + 'd1.txt', Dir + 'd2.txt');
  CompareWait;
  P.Model.TakeBlocks(0, 0, htRight);
  P.Model.TakeBlocks(1, 1, htLeft);
  FmDlgProbe :=
    function(ADlg: TObject): Boolean
    var
      D: TForm;
      I: Integer;
    begin
      Result := True;
      Inc(Seen);
      D := TForm(ADlg);
      D.Position := poDesigned;
      if Small then D.ClientWidth := 340;
      if Small then D.ClientHeight := 260;
      D.Left := -4000;
      D.HandleNeeded;
      if AShots then
      begin
        ShowWindow(D.Handle, SW_SHOWNOACTIVATE);
        D.Visible := True;
        Pump(150);
        SaveForm(D, 'dlg_' + Name);
      end;
      Check('dialog direction ' + Name, (TWinControl(D.Controls[1]).BiDiMode = bdRightToLeft) = BidiIsRtl);
      for I := 0 to D.ControlCount - 1 do
        CheckIn(TWinControl(D.Controls[I]), D.Controls[I] is TScrollBox, Name);
    end;
  try
    for L := Low(TAppLanguage) to High(TAppLanguage) do
    begin
      if AShots and not (L in [alPortuguese, alArabic]) then Continue;
      SetCurrentLanguage(L);
      for Small := False to True do
      begin
        T := AppLanguageCode(L) + '_' + IntToStr(Ord(Small));
        T0 := T;
        Name := T + '_rules';
        EditDiffRules(F, Ru);
        Name := T + '_key';
        EditKeyOptions(F, ['id;nome;valor;data', '1;Ana;10,00;01/02/2026'], Ko);
        Name := T + '_rule';
        Tk := htLeft;
        EditMergeRule(F, Me, Tk,
          function(const ARule: THdMergeRule): string
          begin
            Result := 'x';
          end);
        Name := T + '_ai';
        ConfirmAiText(F,
          function(A: Boolean): string
          begin
            Result := P.AiText(A);
          end, T);
        Name := Copy(Name, 1, Length(Name) - 2) + 'export';
        FillChar(Cn, SizeOf(Cn), 0);
        for Kd := hkChanged to hkIgnored do
        begin
          Cn[Kd, hdLeft] := 123456789;
          Cn[Kd, hdRight] := 1234567890;
        end;
        Ex := TDxOptions.Default;
        EditExport(F, Cn, True, Ex);
        Check('export options kept ' + Name, (Ex.Kinds = TDxOptions.Default.Kinds) and (Ex.Format = dfMarked) and
          (Ex.Sides = [hdLeft, hdRight]) and not Ex.Split);
        Name := StringReplace(Name, '_export', '_log', []);
        LogOn := False;
        ShowFmLog(F, LogOn);
        Name := T0 + '_review';
        LogOn := True;
        ReviewChanges(F, P.Model, True, True, LogOn);
      end;
    end;
    if not AShots then Check('dialogs seen', Seen = 420);
  finally
    FmDlgProbe := nil;
    SetCurrentLanguage(alPortuguese);
  end;
end;

type
  TShotHook = class
    class procedure Take(const APath: string; AStage: Integer);
  end;

class procedure TShotHook.Take(const APath: string; AStage: Integer);
begin
  if AStage <> 0 then Exit;
  P.CancelButton.Update;
  RedrawWindow(F.Handle, nil, 0, RDW_INVALIDATE or RDW_ALLCHILDREN or RDW_UPDATENOW);
  Shot('andamento_800');
end;

procedure ToolShots;
var
  O: TKeyOptions;
  L, R: string;
  I, V: Integer;
begin
  L := 'id;cliente;valor;data'#10;
  R := L;
  for I := 1 to 300 do
  begin
    V := I * 37;
    if I mod 31 <> 0 then L := L + Format('%d;Cliente %d;%d,50;2026-05-01'#10, [I, I, V]);
    V := (301 - I) * 37 + Ord(I mod 9 = 0);
    if I mod 47 <> 0 then R := R + Format('%d;Cliente %d;%d,50;2026-05-01'#10, [301 - I, 301 - I, V]);
  end;
  PutFile(Dir + 'pedidos.csv', UTF8Encode(L));
  PutFile(Dir + 'pedidos_novo.csv', UTF8Encode(R));
  while P.Model.PendingCount(hdLeft) + P.Model.PendingCount(hdRight) > 0 do P.Model.Undo;
  P.SetFiles(Dir + 'pedidos.csv', Dir + 'pedidos_novo.csv');
  P.ApplyLanguage;
  O := Default(TKeyOptions);
  O.Rules := TDiffRules.Default;
  O.Rules.Header := True;
  O.Key := 'id';
  F.SetBounds(-4000, 0, 800, 560);
  P.StartKeyCompare(O);
  WaitKey;
  Shot('chave_800');
  P.KeyPanel.OnBack(nil);
  CompareWait;
  P.View.GotoRow(3);
  P.View.Side := hdRight;
  EditLine;
  Shot('edicao_800');
  P.View.EndEdit(False);
  { Trabalho em andamento: barra, Cancelar e log. }
  P.WaitAfterMs := 0;
  P.OnFile := TShotHook.Take;
  P.View.GotoDiff(-2);
  Key(VK_RIGHT, [ssAlt]);
  Key(Ord('S'), [ssCtrl]);
  WaitJob;
  P.OnFile := nil;
  Shot('gravado_800');
  TestDialogs(True);
end;

begin
  ReportMemoryLeaksOnShutdown := False;
  Application.Initialize;
  { Outra semente no segundo parametro: "DiffPanelTest place1 8". }
  RandSeed := 20261227 + StrToIntDef(ParamStr(2), 0);
  SetTimer(0, 0, 300, @WatchModal);
  { Em "shots" e "map" o segundo parametro e' um caminho: so' a semente entra no nome. }
  Dir := Format('%sdpt_files_%s_%d\', [ExtractFilePath(ParamStr(0)), ParamStr(1), StrToIntDef(ParamStr(2), 0)]);
  { Uma execucao interrompida deixa a pasta: cada uma comeca do zero. }
  if TDirectory.Exists(Dir) then TDirectory.Delete(Dir, True);
  ForceDirectories(Dir);
  { Preferencias so' desta execucao: o teste desliga a revisao, e isso nao pode passar para outra. }
  TDiffMergePanel.PrefsFile := Dir + 'DiffMerge.ini';
  SetCurrentLanguage(alPortuguese);
  F := TForm.CreateNew(nil);
  F.Position := poDesigned;
  { Fora da tela: nao atrapalha quem estiver usando o computador. }
  F.SetBounds(-4000, 0, 1200, 700);
  P := TDiffMergePanel.Create(F);
  P.Parent := F;
  P.Align := alClient;
  Check('review is on by default', P.ReviewSave);
  P.ReviewSave := False;
  DiffWatchMs := 200;
  P.ApplyLanguage;
  ShowWindow(F.Handle, SW_SHOWNOACTIVATE);
  F.Visible := True;
  Pump;
  try
    { Partes independentes, para rodar ao mesmo tempo; sem parte, todas. }
    if ParamStr(1) = 'shots' then
    begin
      Shots;
      F.Width := 1200;
      SetCurrentLanguage(alPortuguese);
      P.ApplyLanguage;
      BidiApplyForm(F);
      ToolShots;
    end
    else
    begin
      if Part('colors') then
      begin
        TestInline;
        TestExtraLine;
        TestRtl;
        TestVersions;
      end;
      if Part('rows') then TestRows;
      if Part('merge') then
      begin
        TestMerge;
        TestPartial;
        TestPathGuard;
      end;
      if Part('wait') then
      begin
        TestWait;
        TestHost;
      end;
      if Part('legend') then TestLegend;
      if Part('select') then TestSelect;
      if Part('toolbar') then TestToolbar;
      if Part('edit') then TestLineEdit;
      if Part('key') then TestKeyPanel;
      if Part('tools') then TestTools;
      if Part('tools') then TestAiLong;
      if Part('export') then TestExport;
      if Part('clear') then TestClear;
      if Part('undo') then TestUndoSave;
      if Part('gutter') then TestGutter;
      if Part('map') then TestMap;
      if Part('copy') then TestCopy;
      if Part('marks') then TestMarks;
      if Part('paths') then TestPaths;
      for var Q := 0 to 4 do
        if Part('review' + IntToStr(Q + 1)) then TestReview(Q * 6 + 1, Q * 6 + 6);
      if Part('top') then TestTop;
      for var Q := 1 to 5 do
        if Part('place' + IntToStr(Q)) then TestPlace(Q);
      if Part('session') then TestSession;
      if Part('seen') then TestSeen;
      if Part('big') then TestBig;
      if Part('disk') then TestDisk;
      if Part('cancel') then TestCancel;
      if Part('log') then TestLog;
      if Part('texts') then TestTexts;
      if Part('dialogs') then TestDialogs(False);
    end;
  except
    on E: Exception do
    begin
      Writeln('EXCEPTION ', E.ClassName, ' ', E.Message);
      Inc(Fails);
    end;
  end;
  P.StopAll;
  F.Free;
  TDirectory.Delete(Dir, True);
  Writeln(Format('DiffPanelTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
