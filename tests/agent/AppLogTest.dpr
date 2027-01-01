program AppLogTest;

{ Mensagens de erro padronizadas (uAppErrors), log comum (uAppLog, ShowAppLog), bloqueio dos eventos
  (uInputGuard), espera comum (uAsyncWork), preferencias recriadas e os textos nos 30 idiomas. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, System.IniFiles, System.IOUtils,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  uI18n, uAppLog, uAppErrors, uInputGuard, uFileFormatConvert, uSmoothLoading, uAsyncWork, uUserPrefs,
  uFastMergeDlgs, uMMF, uLineEditor;

type
  TSink = class(TComponent)
  public
    Clicks, Ticks: Integer;
    procedure Click(Sender: TObject);
    procedure Tick(Sender: TObject);
  end;

var
  Checks, Fails: Integer;
  Sink: TSink;

procedure TSink.Click(Sender: TObject);
begin
  Inc(Clicks);
end;

procedure TSink.Tick(Sender: TObject);
begin
  Inc(Ticks);
end;

procedure Check(AOk: Boolean; const AName: string);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

procedure Pump(AMs: Cardinal);
var
  T: UInt64;
begin
  T := GetTickCount64;
  repeat
    Application.ProcessMessages;
    CheckSynchronize;
    Sleep(5);
  until GetTickCount64 - T >= AMs;
end;

function Shown(const AProc: TProc; const AWhere: string): string;
begin
  Result := '';
  try
    AProc();
  except
    on E: Exception do Result := UserErrorText(E, AWhere);
  end;
end;

procedure TestErrors;
var
  S, F: string;
  H: TFileStream;
begin
  TAppLog.Clear;
  S := Shown(procedure begin raise Exception.Create('Access violation at address 00401234 in C:\secret\x.pas'); end, 'T1');
  Check(S.StartsWith(TrText('Err.Generic')), 'generico: ' + S);
  Check((Pos('secret', S) = 0) and (Pos('0040', S) = 0) and (Pos('Exception', S) = 0), 'sem detalhe: ' + S);
  Check(Pos('00401234', TAppLog.Text) > 0, 'o detalhe fica no log');
  Check(Pos('%', S) = 0, 'sem marcador: ' + S);
  S := Shown(procedure begin TFileStream.Create('C:\nao_existe_ff\x.txt', fmOpenRead).Free; end, 'T2');
  Check(S.StartsWith(TrText('Err.NotFound')), 'nao achado: ' + S);
  F := TPath.GetTempFileName;
  H := TFileStream.Create(F, fmOpenReadWrite or fmShareExclusive);
  try
    S := Shown(procedure begin TFileStream.Create(F, fmOpenRead).Free; end, 'T3');
    Check(S.StartsWith(TrText('Err.InUse')), 'em uso: ' + S);
  finally
    H.Free;
    System.SysUtils.DeleteFile(F);
  end;
  S := Shown(procedure begin raise EUserError.Create('Texto pronto'); end, 'T4');
  Check(S = 'Texto pronto', 'EUserError passa igual: ' + S);
  Check(UserOsErrorText(ERROR_DISK_FULL, 'T5').StartsWith(TrText('Err.DiskFull')), 'disco cheio');
  Check(UserOsErrorText(ERROR_ACCESS_DENIED, 'T6').StartsWith(TrText('Err.Denied')), 'negado');
  S := Shown(procedure begin raise Exception.Create('Not enough free disk space on C:'); end, 'T7');
  Check(S.StartsWith(TrText('Err.DiskFull')), 'falta de espaco: ' + S);
  S := UserAiErrorText('HTTP 401: {"error":"x"}');
  Check(Pos('401', S) = 0, 'IA sem protocolo: ' + S);
  Check(UserAiErrorText('HTTP 400 tool_use_failed') = 'HTTP 400 tool_use_failed', 'IA: o agente reconhece');
end;

procedure TestLog;
var
  T: array[0..3] of TThread;
  I, N: Integer;
  S: string;
begin
  TAppLog.Clear;
  TAppLog.Add('A', 'um');
  TAppLog.Add('B', 'dois', allWarn);
  TAppLog.Add('B', 'tres'#13#10'linha', allError);
  Check((Pos('um', TAppLog.Text('A')) > 0) and (Pos('dois', TAppLog.Text('A')) = 0), 'por area');
  Check((Pos('um', TAppLog.Text('', True)) = 0) and (Pos('tres linha', TAppLog.Text('', True)) > 0), 'so problemas');
  Check(Pos('A', TAppLog.Areas) > 0, 'areas');
  TAppLog.BeginOp('Operacao');
  Sleep(20);
  TAppLog.EndOp('OK');
  Check(Pos('Operacao | OK | 0', TAppLog.Text) > 0, 'operacao com tempo');
  for I := 0 to 3 do
  begin
    T[I] := TThread.CreateAnonymousThread(
      procedure
      var
        K: Integer;
      begin
        for K := 1 to 2000 do TAppLog.Add('T', 'linha ' + IntToStr(K));
      end);
    T[I].FreeOnTerminate := False;
    T[I].Start;
  end;
  for I := 0 to 3 do
  begin
    T[I].WaitFor;
    T[I].Free;
  end;
  S := TAppLog.Text;
  N := Length(S.Split([#13#10]));
  Check(N = 5001, 'limite de linhas: ' + IntToStr(N));
  TAppLog.Clear;
  for I := 1 to 10 do TAppLog.Silent('X', Exception(ExceptObject));
  Check(Length(TAppLog.Text.Split([#13#10])) = 4, 'erro repetido: no maximo 3');
  TAppLog.ToFile := True;
  TAppLog.Add('A', 'em disco');
  TAppLog.ToFile := False;
  Check(FileExists(TAppLog.FilePath) and (Pos('em disco', TFile.ReadAllText(TAppLog.FilePath)) > 0), 'em disco');
  TAppLog.Clear;
  Check(not FileExists(TAppLog.FilePath), 'limpar apaga o arquivo');
end;

function MakeForm(out B: TButton): TForm;
begin
  Result := TForm.CreateNew(nil);
  Result.SetBounds(-3000, 100, 300, 200);
  B := TButton.Create(Result);
  B.Parent := Result;
  B.SetBounds(10, 10, 100, 30);
  B.OnClick := Sink.Click;
  Result.Show;
end;

procedure ClickOn(B: TButton);
begin
  PostMessage(B.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLong(5, 5));
  PostMessage(B.Handle, WM_LBUTTONUP, 0, MakeLong(5, 5));
  Pump(60);
end;

procedure TestGuard;
var
  F, G: TForm;
  B, C: TButton;
begin
  F := MakeForm(B);
  try
    Sink.Clicks := 0;
    ClickOn(B);
    Check(Sink.Clicks = 1, 'sem bloqueio o clique chega');
    InputGuardEnter;
    try
      ClickOn(B);
      Check(Sink.Clicks = 1, 'bloqueado: o clique nao chega');
      PostMessage(F.Handle, WM_SYSCOMMAND, SC_CLOSE, 0);
      Pump(40);
      Check(F.Visible, 'bloqueado: nao fecha');
      G := MakeForm(C);
      try
        ClickOn(C);
        Check(Sink.Clicks = 2, 'janela aberta depois funciona');
      finally
        G.Free;
      end;
    finally
      InputGuardLeave;
    end;
    Check(not InputGuardActive, 'liberado');
    ClickOn(B);
    Check(Sink.Clicks = 3, 'depois o clique volta');
  finally
    F.Free;
  end;
end;

procedure TestWork;
var
  F: TForm;
  B: TButton;
  T: TTimer;
  Done, Seen: Boolean;
  S: string;
  Start: UInt64;
begin
  F := MakeForm(B);
  T := TTimer.Create(nil);
  try
    T.Interval := 50;
    T.OnTimer := Sink.Tick;
    Sink.Ticks := 0;
    Sink.Clicks := 0;
    Done := False;
    PostMessage(B.Handle, WM_LBUTTONDOWN, MK_LBUTTON, MakeLong(5, 5));
    PostMessage(B.Handle, WM_LBUTTONUP, 0, MakeLong(5, 5));
    RunUiWork('Teste',
      procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
      var
        I: Integer;
      begin
        for I := 1 to 20 do
        begin
          Sleep(50);
          AProgress(I, 20);
        end;
        Done := True;
      end);
    Check(Done, 'o trabalho terminou');
    Check(Sink.Ticks >= 8, 'a tela seguiu viva: ' + IntToStr(Sink.Ticks));
    Check(Sink.Clicks = 0, 'o clique durante o trabalho foi descartado');
    Check(not TfrmSmoothLoading.IsShowing and not InputGuardActive, 'tudo fechado no fim');

    S := '';
    try
      RunUiWork('Teste', procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
        begin
          raise Exception.Create('detalhe interno');
        end);
    except
      on E: Exception do
      begin
        S := E.Message;
        Check(E is EUserError, 'erro pronto para mostrar');
      end;
    end;
    Check((S <> '') and (Pos('interno', S) = 0), 'erro do trabalho: ' + S);

    { Cancelar: o botao da janela de espera, com a tela principal bloqueada. }
    Seen := False;
    Start := GetTickCount64;
    TThread.CreateAnonymousThread(
      procedure
      begin
        Sleep(700);
        TThread.Queue(nil,
          procedure
          begin
            Seen := TfrmSmoothLoading.IsShowing;
            if Assigned(InputGuardEscape) then PostMessage(B.Handle, WM_KEYDOWN, VK_ESCAPE, 0);
          end);
      end).Start;
    S := '';
    try
      RunUiWork('Teste', procedure(const AProgress: TConvertProgress; const ACancel: TConvertCancel)
        var
          I: Integer;
        begin
          for I := 1 to 200 do
          begin
            Sleep(50);
            if ACancel() then System.SysUtils.Abort;
          end;
        end);
    except
      on EAbort do S := 'abort';
    end;
    Check(Seen, 'a janela de espera apareceu');
    Check((S = 'abort') and (GetTickCount64 - Start < 5000), 'Esc cancelou');
    Check(not TfrmSmoothLoading.CancelRequested, 'o pedido de cancelar nao sobra');
  finally
    T.Free;
    F.Free;
  end;
end;

{ Excluir linhas: os dois metodos dao o mesmo resultado, e cancelar nao muda o arquivo. }
procedure TestDelete;
const
  cLines = 12000;
var
  Dir, F, Idx, Want, Err: string;
  Data, Ix, Exp: TStringBuilder;
  L: string;
  I, R, Pos1: Integer;
  Del: TArray<Int64>;
  N: Int64;
  Gone: TArray<Boolean>;
begin
  Dir := TPath.Combine(TPath.GetTempPath, 'ff_delete_test');
  TDirectory.CreateDirectory(Dir);
  F := TPath.Combine(Dir, 'dados.txt');
  Idx := TPath.Combine(Dir, 'indice.txt');
  RandSeed := 7;
  try
    for R := 0 to 11 do
    begin
      SetLength(Gone, 0);
      SetLength(Gone, cLines + 1);
      case R of
        0: Gone[1] := True;
        1: Gone[5000] := True;
        2: begin Gone[5000] := True; Gone[5001] := True; end;
        3: for I := 4990 to 10010 do Gone[I] := True;
        4: for I := 1 to cLines - 1 do Gone[I] := True;
        5: Gone[cLines] := True;
      else
        for I := 1 to cLines do Gone[I] := Random(R * R) = 0;
        Gone[2] := True;
      end;
      Data := TStringBuilder.Create;
      Ix := TStringBuilder.Create;
      Exp := TStringBuilder.Create;
      try
        Pos1 := 1;
        Del := nil;
        for I := 1 to cLines do
        begin
          L := StringOfChar(Chr(97 + I mod 26), Random(60)) + IntToStr(I);
          { A ultima linha sem quebra, nas rodadas impares. }
          if (I < cLines) or not Odd(R) then L := L + #13#10;
          Ix.Append(Format('%-18d', [Pos1])).Append(#13#10);
          Inc(Pos1, Length(L));
          Data.Append(L);
          if Gone[I] then Del := Del + [Int64(I)] else Exp.Append(L);
        end;
        Want := Exp.ToString;
        TFile.WriteAllText(F, Data.ToString, TEncoding.ANSI);
        TFile.WriteAllText(Idx, Ix.ToString, TEncoding.ANSI);
        TfrmSmoothLoading.RequestCancel;
        TrySegmentedBatchDelete(F, Idx, Del, 5000, Err);
        Check((Err <> '') and (TFile.ReadAllText(F, TEncoding.ANSI) = Data.ToString), Format('%d: por partes, cancelado', [R]));
        Check(not BatchDeleteLinesByMMF(F, Del, Err, N) and (TFile.ReadAllText(F, TEncoding.ANSI) = Data.ToString),
          Format('%d: direto, cancelado', [R]));
        TfrmSmoothLoading.ResetCancel;
        Check(TrySegmentedBatchDelete(F, Idx, Del, 5000, Err) and (Err = ''), Format('%d: por partes: %s', [R, Err]));
        Check(TFile.ReadAllText(F, TEncoding.ANSI) = Want, Format('%d: por partes, conteudo', [R]));
        TFile.WriteAllText(F, Data.ToString, TEncoding.ANSI);
        Check(BatchDeleteLinesByMMF(F, Del, Err, N) and (Err = ''), Format('%d: direto: %s', [R, Err]));
        Check(TFile.ReadAllText(F, TEncoding.ANSI) = Want, Format('%d: direto, conteudo', [R]));
      finally
        Data.Free;
        Ix.Free;
        Exp.Free;
      end;
    end;
  finally
    TfrmSmoothLoading.ResetCancel;
    TDirectory.Delete(Dir, True);
  end;
end;

{ As rotinas que regravam o arquivo leem por janelas. Uma linha no meio de duas janelas perdia o
  comeco; aqui a janela e' de 64 KB, com linhas maiores que ela. }
procedure TestViewEdges;
const
  cLines = 400;
var
  Dir, F, Err, Want, Got: string;
  L: array[1..cLines] of string;
  E: TEncoding;
  R, I, N, Target: Integer;
  Del: TArray<Int64>;
  Cnt: Int64;
  T: TMergeDeltaThread;
  H: THandle;
  D: TStringList;

  function All(ASkip, AChange: Integer; const AText: string): string;
  var
    B: TStringBuilder;
    I: Integer;
  begin
    B := TStringBuilder.Create;
    try
      for I := 1 to cLines do
        if I = AChange then B.Append(AText).Append(#13#10)
        else if (ASkip = 0) or (I mod ASkip <> 0) then B.Append(L[I]);
      Result := B.ToString;
    finally
      B.Free;
    end;
  end;

begin
  Dir := TPath.Combine(TPath.GetTempPath, 'ff_edges_test');
  TDirectory.CreateDirectory(Dir);
  F := TPath.Combine(Dir, 'dados.txt');
  MMFTestViewChunk := 65536;
  RandSeed := 11;
  D := TStringList.Create;
  try
    for R := 0 to 15 do
    begin
      if Odd(R) then E := TEncoding.Unicode else E := TEncoding.ANSI;
      for I := 1 to cLines do
      begin
        N := Random(3000);
        if I mod 97 = 0 then N := 70000 + Random(150000);
        L[I] := IntToStr(I) + StringOfChar(Chr(97 + I mod 26), N);
        if (I < cLines) or (R mod 4 < 2) then L[I] := L[I] + #13#10;
      end;
      TFile.WriteAllText(F, All(0, 0, ''), E);
      N := 3 + R;
      Del := nil;
      for I := 1 to cLines do
        if I mod N = 0 then Del := Del + [Int64(I)];
      Check(BatchDeleteLinesByMMF(F, Del, Err, Cnt) and (Err = ''), Format('%d: excluir: %s', [R, Err]));
      Want := All(N, 0, '');
      Got := TFile.ReadAllText(F, E);
      Check(Got = Want, Format('%d: excluir, conteudo (%d, %d)', [R, Length(Got), Length(Want)]));

      Target := 1 + Random(cLines - 2);
      if R < 4 then Target := 97;
      TFile.WriteAllText(F, All(0, 0, ''), E);
      Check(TEditFileThread.RunEditWait(F, otEdit, Target, 'texto novo', False, True), Format('%d: editar', [R]));
      Got := TFile.ReadAllText(F, E);
      Want := All(0, Target, 'texto novo');
      Check(Got = Want, Format('%d: editar %d, conteudo (%d, %d)', [R, Target, Length(Got), Length(Want)]));

      TFile.WriteAllText(F, All(0, 0, ''), E);
      D.Text := IntToStr(Target) + ': outro texto';
      D.SaveToFile(F + '.dlt', TEncoding.UTF8);
      T := TMergeDeltaThread.Create(F, F + '.dlt', True, False);
      H := 0;
      DuplicateHandle(GetCurrentProcess, T.Handle, GetCurrentProcess, @H, SYNCHRONIZE, False, 0);
      N := 0;
      while (WaitForSingleObject(H, 5) = WAIT_TIMEOUT) and (N < 3000) do
      begin
        CheckSynchronize;
        Inc(N);
      end;
      CheckSynchronize;
      CloseHandle(H);
      Got := TFile.ReadAllText(F, E);
      Want := All(0, Target, 'outro texto');
      Check(Got = Want, Format('%d: mesclar %d, conteudo (%d, %d)', [R, Target, Length(Got), Length(Want)]));
    end;
  finally
    D.Free;
    MMFTestViewChunk := 0;
    TDirectory.Delete(Dir, True);
  end;
end;

procedure TestPrefs;
var
  P: string;
  Ini: TIniFile;
begin
  P := TPath.Combine(TPath.GetTempPath, 'ff_prefs_test.ini');
  System.SysUtils.DeleteFile(P);
  LoadUserPrefs(P);
  Check(FileExists(P), 'preferencias recriadas');
  Ini := TIniFile.Create(P);
  try
    Check(Ini.ValueExists('UserPrefs', 'LogToFile') and not Ini.ReadBool('UserPrefs', 'LogToFile', True), 'padrao do log');
    Check(Ini.ValueExists('UserPrefs', 'EditMaxLines'), 'padrao dos limites');
  finally
    Ini.Free;
  end;
  SetPrefLogToFile(True);
  SaveUserPrefs(P);
  TAppLog.ToFile := False;
  LoadUserPrefs(P);
  Check(TAppLog.ToFile and PrefLogToFile, 'log em disco lembrado');
  SetPrefLogToFile(False);
  System.SysUtils.DeleteFile(P);
end;

procedure TestDialog;
var
  F: Boolean;
  Got: string;
  L, Old: TAppLanguage;
begin
  TAppLog.Clear;
  TAppLog.Add('Aba X', 'na aba X');
  TAppLog.Add('Aba Y', 'na aba Y');
  FmDlgProbe := function(D: TObject): Boolean
    var
      I: Integer;
    begin
      Got := '';
      for I := 0 to TForm(D).ComponentCount - 1 do
        if TForm(D).Components[I] is TMemo then Got := TMemo(TForm(D).Components[I]).Text;
      Result := True;
    end;
  F := False;
  ShowAppLog(nil, 'Aba X', F);
  Check((Pos('na aba X', Got) > 0) and (Pos('na aba Y', Got) = 0), 'so a aba: ' + Got);
  ShowAppLog(nil, '', F);
  Check((Pos('na aba X', Got) > 0) and (Pos('na aba Y', Got) > 0), 'todas: ' + Got);
  ShowAppLog(nil, 'Aba Z', F);
  Check(Got = TrText('FMx.LogEmpty'), 'aba sem registro: ' + Got);

  { Em cada idioma, nas larguras de 800x600 e menores: nenhum botao sobre o outro nem cortado. }
  Old := GetCurrentLanguage;
  FmDlgProbe := function(D: TObject): Boolean
    var
      F: TForm;
      I, J, W: Integer;
      B: array of TControl;
      R: TRect;
    begin
      Result := False;
      F := TForm(D);
      for W in [1000, 780, 560, 420] do
      begin
        F.ClientWidth := W;
        B := nil;
        for I := 0 to F.ComponentCount - 1 do
          if F.Components[I] is TButton then B := B + [TControl(F.Components[I])];
        Check(Length(B) = 5, 'botoes');
        for I := 0 to High(B) do
        begin
          Check((B[I].Left >= 0) and (B[I].BoundsRect.Right <= B[I].Parent.ClientWidth) and
            (B[I].Top >= 0) and (B[I].BoundsRect.Bottom <= B[I].Parent.ClientHeight),
            Format('%s %d: cortado %s', [AppLanguageCode(GetCurrentLanguage), W, TButton(B[I]).Caption]));
          for J := I + 1 to High(B) do
            Check(not IntersectRect(R, B[I].BoundsRect, B[J].BoundsRect), Format('%s %d: %s sobre %s',
              [AppLanguageCode(GetCurrentLanguage), W, TButton(B[I]).Caption, TButton(B[J]).Caption]));
        end;
      end;
    end;
  for L := Low(TAppLanguage) to High(TAppLanguage) do
  begin
    SetCurrentLanguage(L);
    ShowAppLog(nil, '', F);
  end;
  SetCurrentLanguage(Old);
  FmDlgProbe := nil;
end;

procedure TestLanguages;
const
  cKeys: array[0..29] of string = ('Err.Generic', 'Err.NotFound', 'Err.Denied', 'Err.InUse', 'Err.DiskFull',
    'Err.Network', 'Err.Memory', 'Err.ReadWrite', 'Err.SeeLog: %s %s', 'Err.Config: %s', 'AppLog.AllAreas',
    'AppLog.Area', 'AppLog.Problems', 'AppLog.HelpLog: %s', 'AppLog.HelpWait', 'AppLog.HelpConfig',
    'App.AlreadyRunning', 'FMx.Log', 'FMx.LogView', 'FMx.LogToFile', 'FMx.LogFolder', 'FMx.LogClear',
    'FMx.LogInfo', 'FMx.LogEmpty', 'FMx.LogCopy', 'FMx.Cancelled', 'Merge.FileChanged',
    'Hist.ClearTitle', 'Searching...', 'Exporting');
var
  L: TAppLanguage;
  K, V: string;
  Old: TAppLanguage;
begin
  Old := GetCurrentLanguage;
  for L := Low(TAppLanguage) to High(TAppLanguage) do
  begin
    SetCurrentLanguage(L);
    for K in cKeys do
    begin
      V := TrText(K);
      Check((V <> '') and ((L = alEnglish) or (V <> K)) and (Pos('?', V) = 0), AppLanguageCode(L) + ': ' + K + ' = ' + V);
    end;
  end;
  SetCurrentLanguage(Old);
end;

begin
  Application.Initialize;
  Sink := TSink.Create(nil);
  try
    TestErrors;
    TestLog;
    TestGuard;
    TestWork;
    TestDelete;
    TestViewEdges;
    TestPrefs;
    TestDialog;
    TestLanguages;
  except
    on E: Exception do
    begin
      Inc(Fails);
      Writeln('FAIL ', E.ClassName, ': ', E.Message);
    end;
  end;
  Sink.Free;
  Writeln(Format('AppLogTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
