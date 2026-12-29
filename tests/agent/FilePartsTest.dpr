program FilePartsTest;

{ Motor de Partes iguais e Mesclar arquivos: regras de divisao, reuniao byte a byte,
  cabecalho/rodape na codificacao do arquivo, BOM, quebras que faltam e cancelamento. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Diagnostics,
  uFileParts;

var
  Checks, Fails: Integer;
  Dir: string;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
end;

procedure Put(const AFile: string; const B: RawByteString);
var
  F: TFileStream;
begin
  F := TFileStream.Create(AFile, fmCreate);
  try
    if B <> '' then F.WriteBuffer(B[1], Length(B));
  finally
    F.Free;
  end;
end;

function Get(const AFile: string): RawByteString;
var
  B: TBytes;
begin
  B := TFile.ReadAllBytes(AFile);
  SetString(Result, PAnsiChar(B), Length(B));
end;

function Enc(const S, AEnc: string; ABom: Boolean): RawByteString;
var
  E: TEncoding;
  B: TBytes;
begin
  if AEnc = 'u8' then E := TEncoding.UTF8
  else if AEnc = 'le' then E := TEncoding.Unicode
  else if AEnc = 'be' then E := TEncoding.BigEndianUnicode
  else E := TEncoding.GetEncoding(1252);
  B := E.GetBytes(S);
  if ABom then B := E.GetPreamble + B;
  SetString(Result, PAnsiChar(B), Length(B));
end;

function Text(ALines: Integer; const AEol: string; AEndBreak: Boolean): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to ALines do
  begin
    if I mod 7 <> 0 then { linhas em branco tambem }
      Result := Result + 'linha ' + IntToStr(I) + ' '#$E7#$E3#$E9' ' + StringOfChar('x', I * 13 mod 60);
    if (I < ALines) or AEndBreak then Result := Result + AEol;
  end;
end;

function Joined(L: TStrings): RawByteString;
var
  S: string;
begin
  Result := '';
  for S in L do Result := Result + Get(S);
end;

procedure RoundTrip(const AName, AEnc, AEol: string; ABom, AEndBreak: Boolean);
var
  Src, Dest, T: string;
  Orig: RawByteString;
  O: TPartOptions;
  P: TPartPlan;
  L: TStringList;
  Rule: TPartRule;
  Exact: Boolean;
  I: Integer;
  Cut: Boolean;
begin
  Src := Dir + AName + '.txt';
  Dest := Dir + AName + '.out';
  T := Text(204, AEol, AEndBreak);
  Orig := Enc(T, AEnc, ABom);
  Put(Src, Orig);
  L := TStringList.Create;
  try
    for Rule := Low(TPartRule) to High(TPartRule) do
      for Exact := False to True do
      begin
        L.Clear;
        O := TPartOptions.Default(10);
        O.Rule := Rule;
        O.MaxLines := 17;
        O.MaxBytes := 700;
        O.Exact := Exact;
        P := PlanParts(Src, O);
        WriteParts(Src, O, P, L);
        T := AName + '/' + IntToStr(Ord(Rule)) + '/' + BoolToStr(Exact, True);
        Check(T + ' count', (L.Count = P.Count) and (P.Ends[P.Count - 1] = Length(Orig)));
        if Rule in [prEqualLines, prEqualSize] then Check(T + ' 10', P.Count = 10);
        if Rule = prMaxLines then
          Check(T + ' lines', (P.Count = 12) and (P.Lines = 204) and (P.PartLines(0) = 17) and (P.PartLines(11) = 17));
        if Rule = prEqualLines then
          Check(T + ' eq', (P.PartLines(0) = 21) and (P.PartLines(4) = 20));
        if Rule = prMaxSize then
          for I := 0 to L.Count - 1 do Check(T + ' limit', Length(Get(L[I])) <= 700);
        if Exact then Check(T + ' bytes', Joined(L) = Orig);
        JoinParts(L, Dest, False);
        if Exact or not AEndBreak then
          Check(T + ' join', Get(Dest) = Orig)
        else
          { Fora do modo exato, a ultima quebra do arquivo nao e' gravada. }
          Check(T + ' join', Get(Dest) + Enc(AEol, AEnc, False) = Orig);
        { Nenhuma linha cortada: cada parte abre como arquivo proprio na mesma codificacao. }
        Cut := False;
        if not Exact and ABom then
          for I := 0 to L.Count - 1 do
            if Copy(Get(L[I]), 1, 2) <> Copy(Orig, 1, 2) then Cut := True;
        Check(T + ' bom', not Cut);
        for I := 0 to L.Count - 1 do System.SysUtils.DeleteFile(L[I]);
      end;
  finally
    L.Free;
  end;
end;

procedure HeaderFooter(const AEnc: string; ABom: Boolean);
var
  Src: string;
  O: TPartOptions;
  L: TStringList;
  P: TPartPlan;
begin
  Src := Dir + 'hf_' + AEnc + '.csv';
  Put(Src, Enc('id;nome'#10'1;a'#$E1#10'2;b'#10'3;c'#10, AEnc, ABom));
  L := TStringList.Create;
  try
    O := TPartOptions.Default(2);
    O.Header := 'cabe'#$E7'alho'#13#10'x';
    O.Footer := 'fim'#$E3;
    O.RepeatFirstLine := True;
    P := PlanParts(Src, O);
    WriteParts(Src, O, P, L);
    Check('hf1 ' + AEnc, Get(L[0]) = Enc('cabe'#$E7'alho'#10'x'#10'id;nome'#10'1;a'#$E1#10'fim'#$E3#10, AEnc, ABom));
    Check('hf2 ' + AEnc, Get(L[1]) = Enc('cabe'#$E7'alho'#10'x'#10'id;nome'#10'2;b'#10'3;c'#10'fim'#$E3#10, AEnc, ABom));
    { Reunir sem repetir os nomes das colunas. }
    L.Clear;
    O := TPartOptions.Default(2);
    O.RepeatFirstLine := True;
    WriteParts(Src, O, PlanParts(Src, O), L);
    JoinParts(L, Src + '.out', True);
    Check('hf join ' + AEnc, Get(Src + '.out') = Enc('id;nome'#10'1;a'#$E1#10'2;b'#10'3;c', AEnc, ABom));
  finally
    L.Free;
  end;
end;

function Merged(const D, S: RawByteString; AAt, AFrom, ATo: Int64; ASkip, AFix: Boolean): RawByteString;
var
  P: TMergePieces;
  O: TFileStream;
begin
  Put(Dir + 'd.txt', D);
  Put(Dir + 's.txt', S);
  P := PlanMerge(Dir + 'd.txt', Dir + 's.txt', AAt, AFrom, ATo, ASkip, AFix);
  O := TFileStream.Create(Dir + 'm.txt', fmCreate);
  try
    WritePieces(Dir + 'd.txt', Dir + 's.txt', P, O);
    Check('pieces size', O.Size = PiecesBytes(P));
  finally
    O.Free;
  end;
  Result := Get(Dir + 'm.txt');
end;

procedure Merge;
var
  B: RawByteString;
begin
  B := Enc('', 'u8', True);
  Check('m end', Merged('a'#10'b', 'c'#10'd', MaxInt, 0, MaxInt, False, True) = 'a'#10'b'#10'c'#10'd');
  Check('m end raw', Merged('a'#10'b', 'c'#10'd', MaxInt, 0, MaxInt, False, False) = 'a'#10'bc'#10'd');
  Check('m beg', Merged('a'#10'b', 'c'#10'd', 0, 0, MaxInt, False, True) = 'c'#10'd'#10'a'#10'b');
  Check('m mid', Merged('a'#13#10'b'#13#10, 'c', 3, 0, MaxInt, False, True) = 'a'#13#10'c'#13#10'b'#13#10);
  Check('m skip', Merged('h'#10'1'#10, 'h'#10'2'#10, MaxInt, 0, MaxInt, True, True) = 'h'#10'1'#10'2'#10);
  Check('m skip only', Merged('h'#10'1'#10, 'h'#10, MaxInt, 0, MaxInt, True, True) = 'h'#10'1'#10);
  Check('m range', Merged('a'#10, '1'#10'2'#10'3', MaxInt, 2, 4, False, True) = 'a'#10'2'#10);
  Check('m bom beg', Merged(B + 'a'#10, B + 'b'#10, 0, 0, MaxInt, False, True) = B + 'b'#10'a'#10);
  Check('m bom end', Merged(B + 'a'#10, B + 'b'#10, MaxInt, 0, MaxInt, False, True) = B + 'a'#10'b'#10);
  Check('m bom skip', Merged(B + 'h'#10'a'#10, B + 'h'#10'b'#10, MaxInt, 0, MaxInt, True, True) = B + 'h'#10'a'#10'b'#10);
  Check('m empty dest', Merged('', B + 'b'#10, 0, 0, MaxInt, False, True) = B + 'b'#10);
  Check('m empty src', Merged('a', '', 0, 0, MaxInt, False, True) = 'a');
end;

procedure Refuse(const AName: string; const ASrc: string; const O: TPartOptions);
begin
  try
    PlanParts(ASrc, O);
    Check(AName, False);
  except
    on E: Exception do Check(AName, E.Message <> '');
  end;
end;

procedure Limits;
var
  O: TPartOptions;
  S, Dest: string;
  L: TStringList;
  P: TPartPlan;
  N: Integer;
  Ok: Boolean;
begin
  S := Dir + 'lim.txt';
  Put(S, 'aaaa'#10 + StringOfChar(AnsiChar('b'), 5000) + #10'cc'#10);
  O := TPartOptions.Default(4);
  Refuse('few lines', S, O);
  O.Rule := prEqualSize;
  Refuse('few cuts', S, O);
  O := TPartOptions.Default(0);
  O.Rule := prMaxLines;
  O.MaxLines := 1;
  O.MaxParts := 2;
  Refuse('too many', S, O);
  O.Rule := prMaxSize;
  O.MaxBytes := 100;
  O.MaxParts := 100;
  P := PlanParts(S, O);
  { Linha maior que o limite fica inteira na parte dela. }
  Check('long line', (P.Count = 3) and (P.PartBytes(0) = 5) and (P.PartBytes(1) = 5001));
  { Cancelar nao deixa partes, e o destino da reuniao fica como estava. }
  L := TStringList.Create;
  try
    N := 0;
    Ok := False;
    try
      WriteParts(S, O, P, L, nil, function: Boolean
        begin
          Inc(N);
          Result := N > 3;
        end);
    except
      on E: EFilePartsCancelled do Ok := True;
    end;
    Check('cancel', Ok and (L.Count = 0) and (ExistingParts(S, '') = nil));
    WriteParts(S, O, P, L);
    Check('existing', Length(ExistingParts(S, '')) = 3);
    Dest := Dir + 'keep.txt';
    Put(Dest, 'old');
    Ok := False;
    try
      JoinParts(L, Dest, False, nil, function: Boolean
        begin
          Result := True;
        end);
    except
      on E: EFilePartsCancelled do Ok := True;
    end;
    Check('join cancel', Ok and (Get(Dest) = 'old'));
  finally
    L.Free;
  end;
end;

{ Blocos de 1 MB: quebras e linhas que cruzam a borda. }
procedure Big;
var
  S: string;
  B: TStringBuilder;
  I: Integer;
  O: TPartOptions;
  P: TPartPlan;
  L: TStringList;
  Rule: TPartRule;
  Wide: Boolean;
  Orig: RawByteString;
  W: TStopwatch;
begin
  S := Dir + 'big.txt';
  L := TStringList.Create;
  B := TStringBuilder.Create;
  try
    for I := 1 to 120000 do
      B.Append(I).Append(StringOfChar('z', I mod 97)).Append(#13#10);
    for Wide := False to True do
    begin
      if Wide then Orig := Enc(B.ToString, 'be', True) else Orig := Enc(B.ToString, 'u8', False);
      Put(S, Orig);
      for Rule := Low(TPartRule) to High(TPartRule) do
      begin
        L.Clear;
        O := TPartOptions.Default(7);
        O.Rule := Rule;
        O.MaxLines := 33333;
        O.MaxBytes := 1500000;
        O.Exact := True;
        W := TStopwatch.StartNew;
        P := PlanParts(S, O);
        if Rule in [prEqualLines, prMaxLines] then Check('big lines', P.Lines = 120000);
        WriteParts(S, O, P, L);
        Check('big ' + IntToStr(Ord(Rule)), Joined(L) = Orig);
        for I := 0 to L.Count - 2 do
          Check('big cut', Copy(Get(L[I]), Length(Get(L[I])) - 3, 4) =
            Copy(Orig, Length(Orig) - 3, 4)) ;
      end;
    end;
  finally
    B.Free;
    L.Free;
  end;
end;

procedure Speed(const AFile: string);
var
  O: TPartOptions;
  P: TPartPlan;
  Rule: TPartRule;
  W: TStopwatch;
begin
  for Rule := Low(TPartRule) to High(TPartRule) do
  begin
    O := TPartOptions.Default(10);
    O.Rule := Rule;
    O.MaxLines := 1000000;
    O.MaxBytes := Int64(500) * 1024 * 1024;
    W := TStopwatch.StartNew;
    P := PlanParts(AFile, O);
    Writeln('plan rule ', Ord(Rule), ': ', P.Count, ' parts, lines ', P.Lines, ', ', W.ElapsedMilliseconds, ' ms');
  end;
end;

begin
  try
    if ParamCount > 0 then
    begin
      Speed(ParamStr(1));
      Exit;
    end;
    Dir := TPath.Combine(TPath.GetTempPath, 'ff_parts_' + IntToStr(GetCurrentProcessId)) + '\';
    ForceDirectories(Dir);
    try
      RoundTrip('u8_crlf', 'u8', #13#10, False, True);
      RoundTrip('u8_lf', 'u8', #10, False, False);
      RoundTrip('u8_bom', 'u8', #10, True, True);
      RoundTrip('ansi_cr', 'ansi', #13, False, True);
      RoundTrip('le_crlf', 'le', #13#10, True, True);
      RoundTrip('be_lf', 'be', #10, True, False);
      HeaderFooter('u8', False);
      HeaderFooter('u8', True);
      HeaderFooter('le', True);
      Merge;
      Limits;
      Big;
    finally
      TDirectory.Delete(Dir, True);
    end;
  except
    on E: Exception do
    begin
      Writeln('FAIL ', E.ClassName, ': ', E.Message);
      Inc(Fails);
    end;
  end;
  Writeln(Format('FilePartsTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
