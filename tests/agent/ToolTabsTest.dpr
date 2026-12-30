program ToolTabsTest;

{ Abas de dividir, mesclar arquivos e mesclar linhas, sem o programa principal: em todos os
  idiomas e em varios tamanhos, nada pode ficar cortado, sobreposto ou fora do cartao.
  "ToolTabsTest 0|1|2|3" testa so' uma aba (para rodar todas ao mesmo tempo); 3 e' a de
  converter, com a janela de novo arquivo.
  "ToolTabsTest shots <pasta> [aba]" grava fotos em alguns idiomas. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, System.IOUtils,
  System.Math, System.UITypes, Winapi.CommCtrl, Vcl.Menus, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics, Vcl.ComCtrls,
  Vcl.Imaging.pngimage, sCheckbox, sRadioButton,
  uI18n, uBidiLayout, uFileParts, uToolTabUi, uFilePartsTabs, uMergeLinesTab,
  uFileFormatConvert, uConvertBatch, uConvertTab, uNewFileDlg;

function PrintWindow(Wnd: HWND; DC: HDC; Flags: UINT): BOOL; stdcall; external user32;

const
  { Area da aba, nao da janela: 800x600, 1024x768, 1366x768, 1920x1080 e uma janela pequena. }
  SIZES: array[0..4] of TSize = ((cx: 776; cy: 330), (cx: 1000; cy: 500), (cx: 1340; cy: 520),
    (cx: 1896; cy: 840), (cx: 470; cy: 300));

type
  TToolHack = class(TToolTabForm);
  TCtlHack = class(TControl);

  TReader = class
    function ReadLine(const ALine: Int64; out AText: string): Boolean;
  end;

var
  Checks, Fails: Integer;
  Dir, Where: string;
  Host: TForm;
  Reader: TReader;

function TReader.ReadLine(const ALine: Int64; out AText: string): Boolean;
begin
  AText := IntToStr(ALine) + ';alfa;beta';
  Result := True;
end;

procedure Check(AOk: Boolean; const AWhat: string);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  if Fails <= 60 then Writeln('FALHA: ', Where, ': ', AWhat);
end;

function NameOf(C: TControl): string;
begin
  Result := C.ClassName + ' "' + Copy(TCtlHack(C).Text, 1, 40) + '"';
end;

procedure CheckInside(P: TWinControl);
var
  I, J, W, H: Integer;
  A, B: TControl;
  R: TRect;
  C: TBitmap;
begin
  C := TBitmap.Create;
  try
    for I := 0 to P.ControlCount - 1 do
    begin
      A := P.Controls[I];
      if not A.Visible or (A is TPaintBox) then Continue;
      Check((A.Left >= 0) and (A.Top >= 0) and (A.BoundsRect.Right <= P.ClientWidth) and
        (A.BoundsRect.Bottom <= P.ClientHeight), Format('fora do cartao: %s em %d,%d %dx%d de %dx%d (janela %d)',
        [NameOf(A), A.Left, A.Top, A.Width, A.Height, P.ClientWidth, P.ClientHeight, Host.ClientWidth]));
      for J := I + 1 to P.ControlCount - 1 do
      begin
        B := P.Controls[J];
        if not B.Visible or (B is TPaintBox) then Continue;
        Check(not IntersectRect(R, A.BoundsRect, B.BoundsRect), 'sobreposto: ' + NameOf(A) + ' e ' + NameOf(B));
      end;
      if (A is TButton) or (A is TCustomLabel) or (A is TsCheckBox) or (A is TsRadioButton) then
      if TCtlHack(A).Text <> '' then
      begin
        C.Canvas.Font.Assign(TCtlHack(A).Font);
        W := A.Width;
        if (A is TsCheckBox) or (A is TsRadioButton) then Dec(W, 20);
        if A is TButton then
          Check(C.Canvas.TextWidth(StripHotkey(TButton(A).Caption)) + 8 <= W, 'texto cortado: ' + NameOf(A))
        else
        begin
          R := Rect(0, 0, W, 0);
          H := DrawText(C.Canvas.Handle, PChar(TCtlHack(A).Text), -1, R, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
          Check((H <= A.Height) and (R.Right <= W + 1), 'texto cortado: ' + NameOf(A));
        end;
      end;
    end;
  finally
    C.Free;
  end;
end;

procedure CheckForm(F: TToolTabForm);
var
  I, J: Integer;
  B: TScrollBox;
  R: TRect;
begin
  { Botoes sempre na ultima faixa, com o resumo logo acima. }
  for I := 0 to F.ControlCount - 1 do
    if F.Controls[I].Visible and (F.Controls[I].Align = alBottom) then
      if F.Controls[I] is TToolStrip then
        Check(F.Controls[I].BoundsRect.Bottom < F.ClientHeight, 'resumo abaixo dos botoes')
      else
        Check(F.Controls[I].BoundsRect.Bottom = F.ClientHeight, Format('botoes fora do fim: %s em %d,%d %dx%d de %dx%d (janela %dx%d)',
          [NameOf(F.Controls[I]), F.Controls[I].Left, F.Controls[I].Top, F.Controls[I].Width, F.Controls[I].Height,
          F.ClientWidth, F.ClientHeight, Host.ClientWidth, Host.ClientHeight]));
  B := TToolHack(F).Body;
  Check(B.Height >= 40, Format('area util com %d px', [B.Height]));
  for I := 0 to B.ControlCount - 1 do
  begin
    Check((B.Controls[I].Left >= 0) and (B.Controls[I].BoundsRect.Right <= B.ClientWidth), 'cartao fora da largura');
    for J := I + 1 to B.ControlCount - 1 do
      Check(not IntersectRect(R, B.Controls[I].BoundsRect, B.Controls[J].BoundsRect), 'cartoes sobrepostos');
    CheckInside(TWinControl(B.Controls[I]));
  end;
  CheckInside(TToolHack(F).BtnOk.Parent);
  for I := 0 to F.ComponentCount - 1 do
    if (F.Components[I] is TListView) and (F is TConvertTab) then
      Check(ListView_GetItemCount(TListView(F.Components[I]).Handle) = Length(TConvertTab(F).Items), 'lista de arquivos')
    else if F.Components[I] is TListView then
      Check(ListView_GetItemCount(TListView(F.Components[I]).Handle) = TMergeLinesTab(F).Count, 'lista vazia');
end;

procedure Pump;
var
  M: TMsg;
begin
  while PeekMessage(M, 0, 0, 0, PM_REMOVE) do
  begin
    TranslateMessage(M);
    DispatchMessage(M);
  end;
end;

procedure Shot(const AName: string);
var
  B: TBitmap;
  P: TPngImage;
begin
  B := TBitmap.Create;
  P := TPngImage.Create;
  try
    Host.Repaint;
    Pump;
    B.SetSize(Host.ClientWidth, Host.ClientHeight);
    B.Canvas.Lock;
    PrintWindow(Host.Handle, B.Canvas.Handle, 1);
    B.Canvas.Unlock;
    P.Assign(B);
    P.SaveToFile(AName);
  finally
    P.Free;
    B.Free;
  end;
end;

procedure Fill(F: TToolTabForm; AVariant: Integer);
var
  L: TMergeLinesTab;
  I: Integer;
begin
  if F is TConvertTab then
  begin
    { 0: vazia; 1: com arquivos. }
    if AVariant = 1 then
      TConvertTab(F).AddPaths([Dir + '\origem.csv', Dir + '\destino.csv', Dir + '\origem.part001.csv']);
    F.Relocalize;
    Exit;
  end;
  if F is TSplitPartsTab then
    TSplitPartsTab(F).SourcePath := Dir + '\origem.csv'
  else if F is TMergeFilesTab then
  begin
    TMergeFilesTab(F).DestPath := Dir + '\destino.csv';
    if AVariant = 1 then
      TMergeFilesTab(F).SourcePath := Dir + '\origem.csv'
    else
      TMergeFilesTab(F).SourcePath := Dir + '\origem.part001.csv';
  end
  else
  begin
    L := TMergeLinesTab(F);
    L.FilePath := Dir + '\origem.csv';
    L.OnReadLine := Reader.ReadLine;
    L.SetLine(5, '5;alfa;beta');
    for I := 1 to 6 do L.SetLine(I * 100, IntToStr(I) + ';novo;texto');
    L.TotalLines := 550;
  end;
  { Marca as caixas: e' o estado com mais controles visiveis. }
  if AVariant = 1 then
    for I := 0 to F.ComponentCount - 1 do
      if (F.Components[I] is TsCheckBox) and TsCheckBox(F.Components[I]).Enabled and
         not (F is TSplitPartsTab) then
        TsCheckBox(F.Components[I]).Checked := True;
  if (F is TMergeFilesTab) and (AVariant = 1) then
    TMergeFilesTab(F).SourcePath := Dir + '\origem.csv';
  F.Relocalize;
end;

function NewTab(AKind: Integer): TToolTabForm;
begin
  case AKind of
    0: Result := TSplitPartsTab.CreateTool(Host);
    1: Result := TMergeFilesTab.CreateTool(Host);
    3: Result := TConvertTab.CreateTool(Host);
  else
    Result := TMergeLinesTab.CreateTool(Host);
  end;
  TToolHack(Result).ResetOptions;
  Result.Parent := Host;
  Result.Align := alClient;
  Result.Visible := True;
end;

procedure Write(const AName, AText: string);
begin
  TFile.WriteAllText(Dir + '\' + AName, AText, TEncoding.UTF8);
end;

procedure RunAll(const AShots: string; AOnly: Integer);
var
  K, V, S: Integer;
  F: TToolTabForm;
  L: TAppLanguage;
begin
  for K := 0 to 3 do
    if (AOnly < 0) or (AOnly = K) then
    for V := 0 to 1 do
    begin
      F := NewTab(K);
      Fill(F, V);
      for L := Low(TAppLanguage) to High(TAppLanguage) do
      begin
        if (AShots <> '') and not (L in [alEnglish, alPortuguese, alGerman, alArabic]) then Continue;
        SetCurrentLanguage(L);
        BidiSyncApplication;
        F.Relocalize;
        for S := 0 to High(SIZES) do
        begin
          Host.ClientWidth := SIZES[S].cx;
          Host.ClientHeight := SIZES[S].cy;
          Pump;
          Where := Format('%s/%d %s %dx%d', [F.ClassName, V, AppLanguageCode(L), SIZES[S].cx, SIZES[S].cy]);
          CheckForm(F);
          if AShots <> '' then
            Shot(Format('%s\%d%d_%s_%d.png', [AShots, K, V, AppLanguageCode(L), SIZES[S].cx]));
        end;
      end;
      F.Free;
    end;
end;

{ Janela de novo arquivo: mesmas regras, em todos os idiomas. }
procedure NewFileDialog(const AShots: string);
var
  L: TAppLanguage;
  C: TNewFileChoice;
  D: TForm;
  I, J: Integer;
  B: TBitmap;
  P: TPngImage;
begin
  C.Path := Dir + '\novo.txt';
  C.Enc := 'UTF-16 LE';
  C.Eol := lekUnix;
  C.SetDefault := False;
  for L := Low(TAppLanguage) to High(TAppLanguage) do
  begin
    if (AShots <> '') and not (L in [alEnglish, alPortuguese, alGerman, alArabic]) then Continue;
    SetCurrentLanguage(L);
    BidiSyncApplication;
    Where := 'novo arquivo ' + AppLanguageCode(L);
    D := CreateNewFileDialog(Host, C);
    try
      D.Position := poDesigned;
      D.Left := -3000;
      D.Show;
      Pump;
      for I := 0 to D.ControlCount - 1 do
      begin
        Check((D.Controls[I].BoundsRect.Bottom <= D.ClientHeight) and
          (D.Controls[I].BoundsRect.Right <= D.ClientWidth), 'fora da janela');
        CheckInside(TWinControl(D.Controls[I]));
      end;
      for I := 0 to D.ComponentCount - 1 do
        if D.Components[I] is TComboBox then
        begin
          J := TComboBox(D.Components[I]).ItemIndex;
          Check((J = 2) or (J = 1), 'escolha inicial: ' + IntToStr(J));
        end;
      if AShots <> '' then
      begin
        B := TBitmap.Create;
        P := TPngImage.Create;
        try
          B.SetSize(D.Width, D.Height);
          PrintWindow(D.Handle, B.Canvas.Handle, 2);
          P.Assign(B);
          P.SaveToFile(AShots + '\novo_' + AppLanguageCode(L) + '.png');
        finally
          P.Free;
          B.Free;
        end;
      end;
    finally
      D.Free;
    end;
  end;
end;

procedure Behaviour;
var
  S: TSplitPartsTab;
  M: TMergeFilesTab;
  L: TMergeLinesTab;
  O: TPartOptions;
  A, B: Int64;
  Src: TStringList;
  N, Ignored: Integer;
begin
  Where := 'comportamento';
  SetCurrentLanguage(alPortuguese);
  S := TSplitPartsTab(NewTab(0));
  Fill(S, 0);
  O := S.Options;
  Check((O.Rule = prEqualLines) and (O.Parts = 2) and not O.Exact, 'padrao da divisao');
  Check(Pos('origem.csv', S.SourcePath) > 0, 'origem da divisao');
  S.Free;

  M := TMergeFilesTab(NewTab(1));
  Fill(M, 0);
  Check(M.JoinWhole = Dir + '\origem.csv', 'reconhece as partes: ' + M.JoinWhole);
  Check(not M.SaveToNew, 'juntar partes ja grava em arquivo novo');
  M.SourcePath := '';
  Check(M.SelfMerge and (M.SourcePath = M.DestPath), 'sem origem: o arquivo nele mesmo');
  M.SourcePath := Dir + '\origem.csv';
  Check((M.JoinWhole = '') and not M.SelfMerge, 'origem comum');
  Check((M.LineRange(A, B) = '') and (A = 0) and (B = 0), 'sem intervalo');
  Check(M.FixBreaks, 'quebra que falta: ligada por padrao');
  M.InsertMode := 2;
  Check(M.InsertMode = 2, 'posicao');
  M.Free;

  L := TMergeLinesTab(NewTab(2));
  Src := TStringList.Create;
  try
    L.OnReadLine := Reader.ReadLine;
    Src.Text := '10: dez: com dois pontos'#13#10'3: tres'#13#10'sem numero'#13#10'7'#9'sete'#13#10 +
      '3: tres de novo'#13#10'0: zero'#13#10'8:   recuo';
    N := L.AddLines(Src, Ignored);
    Check((N = 5) and (Ignored = 2) and (L.Count = 4), Format('importa: %d %d %d', [N, Ignored, L.Count]));
    Src.Clear;
    L.SaveTo(Src);
    Check(Src.Text = '3: tres de novo'#13#10'7: sete'#13#10'8:   recuo'#13#10'10: dez: com dois pontos'#13#10,
      'ordem e texto: ' + Src.Text);
    L.TotalLines := 7;
    Check(L.BeyondCount = 2, 'linhas alem do fim');
  finally
    Src.Free;
    L.Free;
  end;
end;

var
  Txt: string;
  I: Integer;
begin
  Reader := TReader.Create;
  Dir := TPath.Combine(TPath.GetTempPath, 'ff_tooltabs_' + IntToStr(GetCurrentProcessId));
  ForceDirectories(Dir);
  try
    try
      Txt := '';
      for I := 1 to 500 do Txt := Txt + IntToStr(I) + ';alfa;beta'#13#10;
      Write('origem.csv', Txt);
      Write('origem.part001.csv', Txt);
      Write('origem.part002.csv', Txt);
      Write('destino.csv', Txt);
      Application.Initialize;
      Host := TForm.CreateNew(nil);
      Host.Left := -3000;
      Host.Position := poDesigned;
      Host.Font.Name := 'Segoe UI';
      Host.Font.Size := 9;
      ShowWindow(Host.Handle, SW_SHOWNOACTIVATE);
      Host.Visible := True;
      if ParamStr(1) = 'shots' then
      begin
        RunAll(ParamStr(2), StrToIntDef(ParamStr(3), -1));
        if StrToIntDef(ParamStr(3), 3) = 3 then NewFileDialog(ParamStr(2));
      end
      else
      begin
        Behaviour;
        RunAll('', StrToIntDef(ParamStr(1), -1));
        if StrToIntDef(ParamStr(1), 3) = 3 then NewFileDialog('');
      end;
      Host.Free;
    except
      on E: Exception do
      begin
        Inc(Fails);
        Writeln(E.ClassName, ': ', E.Message, ' em ', Where);
      end;
    end;
  finally
    TDirectory.Delete(Dir, True);
    Reader.Free;
  end;
  Writeln(Format('%d verificacoes, %d falhas', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
