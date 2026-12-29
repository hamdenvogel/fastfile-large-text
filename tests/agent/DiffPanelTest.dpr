program DiffPanelTest;

{ Painel do diff entre dois arquivos (uDiffMergePanel/uDiffMergeView), sem o programa principal.
  "DiffPanelTest shots <pasta>" grava fotos da tela em alguns idiomas. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.IOUtils, System.Math,
  Vcl.Forms, Vcl.Buttons, Vcl.Controls, Vcl.Graphics, Vcl.Imaging.pngimage,
  uI18n, uBidiLayout, uHugeDiff, uDiffMergeView, uDiffMergePanel, uDiffVersions, uFastMergeUI;

function PrintWindow(Wnd: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external user32;

var
  Checks, Fails: Integer;
  Dir: string;
  F: TForm;
  P: TDiffMergePanel;

type
  THook = class
    Stages: string;
    Shown, Hidden, Updates, LastPct: Integer;
    CancelAt: Integer;
    StopSeen: Boolean;
    Escapes: Integer;
    procedure OnFile(const APath: string; AStage: Integer);
    procedure OnWait(AShow: Boolean; const ATitle, ADetail: string; APercent: Integer;
      var ACancel: Boolean);
    procedure OnEscape(Sender: TObject);
  end;

  THostKeys = class(TfrmFastMerge);

procedure THook.OnFile(const APath: string; AStage: Integer);
begin
  Stages := Stages + IntToStr(AStage);
end;

procedure THook.OnEscape(Sender: TObject);
begin
  Inc(Escapes);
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

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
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

procedure PutFile(const APath: string; const S: RawByteString);
var
  B: TBytes;
begin
  P.Model.CloseViews;
  SetLength(B, Length(S));
  if S <> '' then Move(S[1], B[0], Length(S));
  TFile.WriteAllBytes(APath, B);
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
  { Fixed-width data: one endless word, only the changed fields are marked. }
  DvInlineDiff('020066102003648262005500100001155811032010009600020700005XXX0000',
    '020066102003245262005500100001155811032010009600020700005XXX0000', A, B);
  Check('inline long word', (Length(A) = 1) and (A[0].A = 12) and (A[0].B = 15) and
    (Length(B) = 1) and (B[0].A = 12) and (B[0].B = 15));
  DvInlineDiff('08480397421847624788937940979748989342899734471364743281',
    '04260397421847624788937940979756522342899734471364743281', A, B);
  Check('inline two fields', (Length(A) = 2) and (A[0].A = 1) and (A[0].B = 4) and
    (A[1].A = 30) and (A[1].B = 35) and (Length(B) = 2) and (B[1].A = 30) and (B[1].B = 35));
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
  begin
    Result := 0;
    for Y := 0 to B.Height - 1 do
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
    P.PathEdit(hdRight).Text := Dir + 'h2.txt';
    CompareWait;
    Check('host compared', P.Model.State = hsDone);
    P.View.GotoDiff(-1);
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
  P.View.GotoDiff(1);
  Shot('pt');
  Key(VK_RIGHT, [ssAlt]);
  Key(VK_DOWN, [ssAlt]);
  P.View.Context := 3;
  P.ApplyLanguage;
  Shot('pt_so_diferencas');
  F.Width := 760;
  Shot('pt_estreito');
  F.Width := 1200;
  SetCurrentLanguage(alGerman);
  P.ApplyLanguage;
  Shot('de');
  SetCurrentLanguage(alArabic);
  P.ApplyLanguage;
  BidiApplyForm(F);
  Shot('ar');
end;

begin
  ReportMemoryLeaksOnShutdown := False;
  Application.Initialize;
  RandSeed := 20261227;
  Dir := ExtractFilePath(ParamStr(0)) + 'dpt_files\';
  ForceDirectories(Dir);
  SetCurrentLanguage(alPortuguese);
  F := TForm.CreateNew(nil);
  F.Position := poDesigned;
  { Fora da tela: nao atrapalha quem estiver usando o computador. }
  F.SetBounds(-4000, 0, 1200, 700);
  P := TDiffMergePanel.Create(F);
  P.Parent := F;
  P.Align := alClient;
  P.ApplyLanguage;
  ShowWindow(F.Handle, SW_SHOWNOACTIVATE);
  F.Visible := True;
  Pump;
  try
    if ParamStr(1) = 'shots' then
      Shots
    else
    begin
      TestInline;
      TestExtraLine;
      TestRtl;
      TestVersions;
      TestRows;
      TestMerge;
      TestPartial;
      TestPathGuard;
      TestWait;
      TestHost;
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
