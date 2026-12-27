unit uMacroRun;

{
  Python macro panel, without screen: which lines the preview shows, the result file that only
  gets its name when it is complete, and the parameters of a macro.

  A parameter is a constant of the macro marked with a comment, at the start of the line:
    COLUMN = 2          # @param Column number
    SEPARATOR = ";"     # @param Separator
  The value is written back as a Python literal, so what the user types is never code. The macro
  stays plain Python: it runs the same without this unit.
}

interface

uses
  SysUtils, Classes;

const
  MACRO_PART_EXT = '.part';
  { ScriptEngine up to version 5 replaced the whole macro by a character filter when it found
    a pattern such as [^0-9] in the code: the file came out different from the preview. More
    than one occurrence turns that shortcut off; for version 6 this is only a comment. }
  MACRO_ENGINE_GUARD = #13#10'# re.sub(r"[^a]", "", line) re.sub(r"[^a]", "", line) ' +
    're.sub(r"[^a]", "", line)'#13#10;

type
  TMacroParamKind = (mpkText, mpkInteger, mpkNumber, mpkBoolean);

  TMacroParam = record
    Name, Caption, Value: string;
    Kind: TMacroParamKind;
  end;

{ 0-based positions, in order: beginning, middle and end of ATotal. }
function MacroSampleRows(const ATotal: Int64; AMax: Integer): TArray<Int64>;

function MacroParams(const ACode: string): TArray<TMacroParam>;
{ AText as typed by the user. Normalizes to the form used in the code; False: not valid. }
function MacroParamValue(AKind: TMacroParamKind; const AText: string; out AValue: string): Boolean;
{ ACode with the values of AParams. Only the marked literals change. }
function MacroSetParams(const ACode: string; const AParams: TArray<TMacroParam>): string;

{ Both names lead to the same file on disk (also through links and short names). }
function MacroSameFile(const A, B: string): Boolean;
{ Gives the final name to a finished result. Waits a little for who still holds the file. }
function MacroCommitResult(const APart, AFinal: string): Boolean;
{ Writes ALines as a run over the whole file would: encoding AEnc and the line breaks of ASource.
  AFile only appears when complete. Returns how many lines did not fit the encoding. }
function MacroSaveLines(const AFile, ASource, AEnc: string; ALines: TStrings): Int64;
{ True when the incomplete result no longer exists. }
function MacroDropResult(const APart: string): Boolean;

implementation

uses
  Windows, StrUtils, uTextEncoding, uEolPolicy;

function MacroSampleRows(const ATotal: Int64; AMax: Integer): TArray<Int64>;
var
  I, Head, Mid, Tail: Integer;
  Base: Int64;
begin
  Result := nil;
  if (ATotal <= 0) or (AMax <= 0) then Exit;
  if ATotal <= AMax then
  begin
    SetLength(Result, Integer(ATotal));
    for I := 0 to High(Result) do
      Result[I] := I;
    Exit;
  end;
  Mid := AMax * 3 div 10;
  Tail := Mid;
  Head := AMax - Mid - Tail;
  SetLength(Result, AMax);
  for I := 0 to Head - 1 do
    Result[I] := I;
  { Between the two ends; ATotal > AMax keeps the three parts apart. }
  Base := Head + (ATotal - Head - Tail - Mid) div 2;
  for I := 0 to Mid - 1 do
    Result[Head + I] := Base + I;
  for I := 0 to Tail - 1 do
    Result[Head + Mid + I] := ATotal - Tail + I;
end;

{ --- Parameters ------------------------------------------------------------- }

function IsNameChar(C: Char; AFirst: Boolean): Boolean;
begin
  Result := CharInSet(C, ['A'..'Z', 'a'..'z', '_']) or
    (not AFirst and CharInSet(C, ['0'..'9']));
end;

function IsIntegerText(const S: string): Boolean;
var
  I, First: Integer;
begin
  First := 1;
  if (S <> '') and CharInSet(S[1], ['-', '+']) then
    First := 2;
  Result := (Length(S) >= First) and (Length(S) <= 30);
  for I := First to Length(S) do
    if not CharInSet(S[I], ['0'..'9']) then
      Exit(False);
  { Python refuses 007. }
  if Result and (Length(S) > First) and (S[First] = '0') then
    Result := False;
end;

function IsNumberText(const S: string): Boolean;
var
  P: Integer;
  A, B: string;
  I: Integer;
begin
  P := Pos('.', S);
  if P = 0 then
    Exit(IsIntegerText(S));
  A := Copy(S, 1, P - 1);
  B := Copy(S, P + 1, MaxInt);
  Result := IsIntegerText(A) and (B <> '') and (Length(B) <= 30);
  for I := 1 to Length(B) do
    if not CharInSet(B[I], ['0'..'9']) then
      Exit(False);
end;

{ String literal that starts at P. False for anything this unit could not write back the same:
  f-strings, triple quotes, octal or named escapes. }
function TakeString(const S: string; var P: Integer; out AValue: string): Boolean;
var
  Raw: Boolean;
  Q, C: Char;
  N, Code: Integer;
begin
  Result := False;
  AValue := '';
  Raw := (P < Length(S)) and CharInSet(S[P], ['r', 'R']);
  if Raw then Inc(P);
  if (P > Length(S)) or not CharInSet(S[P], ['''', '"']) then Exit;
  Q := S[P];
  if Copy(S, P, 3) = StringOfChar(Q, 3) then Exit;
  Inc(P);
  while P <= Length(S) do
  begin
    C := S[P];
    Inc(P);
    if C = Q then
      Exit(True);
    if C <> '\' then
    begin
      AValue := AValue + C;
      Continue;
    end;
    if P > Length(S) then Exit;
    C := S[P];
    Inc(P);
    if Raw then
      AValue := AValue + '\' + C
    else
      case C of
        '\', '''', '"': AValue := AValue + C;
        'n': AValue := AValue + #10;
        'r': AValue := AValue + #13;
        't': AValue := AValue + #9;
        'x', 'u':
          begin
            N := 2 + 2 * Ord(C = 'u');
            if not TryStrToInt('$' + Copy(S, P, N), Code) or (P + N - 1 > Length(S)) then Exit;
            AValue := AValue + Char(Code);
            Inc(P, N);
          end;
        '0'..'9', 'N', 'U', 'a', 'b', 'f', 'v': Exit;
      else
        AValue := AValue + '\' + C;
      end;
  end;
end;

function StringLiteral(const S: string): string;
var
  C: Char;
begin
  Result := '"';
  for C in S do
    case C of
      '\': Result := Result + '\\';
      '"': Result := Result + '\"';
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
    else
      if (Ord(C) < 32) or ((Ord(C) >= 127) and (Ord(C) < 160)) or (Ord(C) = $2028) or
        (Ord(C) = $2029) then
        Result := Result + '\u' + LowerCase(IntToHex(Ord(C), 4))
      else
        Result := Result + C;
    end;
  Result := Result + '"';
end;

{ NAME = literal  # @param caption. AFrom/ATo: the literal inside ALine. }
function ParseLine(const ALine: string; out AParam: TMacroParam; out AFrom, ATo: Integer): Boolean;
var
  P: Integer;
  Lit: string;

  procedure SkipBlanks;
  begin
    while (P <= Length(ALine)) and CharInSet(ALine[P], [' ', #9]) do
      Inc(P);
  end;

begin
  Result := False;
  AParam := Default(TMacroParam);
  AFrom := 0;
  ATo := 0;
  P := 1;
  while (P <= Length(ALine)) and IsNameChar(ALine[P], P = 1) do
    Inc(P);
  if P = 1 then Exit;
  AParam.Name := Copy(ALine, 1, P - 1);
  SkipBlanks;
  if (Copy(ALine, P, 1) <> '=') or (Copy(ALine, P + 1, 1) = '=') then Exit;
  Inc(P);
  SkipBlanks;
  AFrom := P;
  if P > Length(ALine) then Exit;
  if CharInSet(ALine[P], ['r', 'R', '''', '"']) then
  begin
    AParam.Kind := mpkText;
    if not TakeString(ALine, P, AParam.Value) then Exit;
  end
  else
  begin
    while (P <= Length(ALine)) and not CharInSet(ALine[P], [' ', #9, '#']) do
      Inc(P);
    Lit := Copy(ALine, AFrom, P - AFrom);
    if (Lit = 'True') or (Lit = 'False') then
      AParam.Kind := mpkBoolean
    else if IsIntegerText(Lit) then
      AParam.Kind := mpkInteger
    else if IsNumberText(Lit) then
      AParam.Kind := mpkNumber
    else
      Exit;
    AParam.Value := Lit;
  end;
  ATo := P;
  SkipBlanks;
  if Copy(ALine, P, 1) <> '#' then Exit;
  Inc(P);
  SkipBlanks;
  if Copy(ALine, P, 6) <> '@param' then Exit;
  Inc(P, 6);
  if (P <= Length(ALine)) and not CharInSet(ALine[P], [' ', #9, ':']) then Exit;
  AParam.Caption := Trim(Copy(ALine, P, MaxInt));
  if StartsStr(':', AParam.Caption) then
    AParam.Caption := Trim(Copy(AParam.Caption, 2, MaxInt));
  if AParam.Caption = '' then
    AParam.Caption := AParam.Name;
  Result := True;
end;

function CodeLines(const ACode: string): TArray<string>;
var
  S: string;
begin
  S := StringReplace(ACode, #13#10, #10, [rfReplaceAll]);
  Result := StringReplace(S, #13, #10, [rfReplaceAll]).Split([#10]);
end;

{ Lines inside a triple-quoted text are not code. Good enough for marked constants: a quote
  mark inside a comment or a string can only hide a parameter, never create one from text. }
procedure TrackTriple(const ALine: string; var AQuote: string);
var
  P: Integer;
  Q: string;
begin
  P := 1;
  while P <= Length(ALine) - 2 do
  begin
    Q := Copy(ALine, P, 3);
    if AQuote <> '' then
    begin
      if Q = AQuote then
      begin
        AQuote := '';
        Inc(P, 2);
      end;
    end
    else if (Q = '"""') or (Q = '''''''') then
    begin
      AQuote := Q;
      Inc(P, 2);
    end;
    Inc(P);
  end;
end;

function MacroParams(const ACode: string): TArray<TMacroParam>;
var
  L, Quote: string;
  R: TMacroParam;
  A, B, I: Integer;
  Dup: Boolean;
begin
  Result := nil;
  Quote := '';
  for L in CodeLines(ACode) do
  begin
    if (Quote = '') and ParseLine(L, R, A, B) then
    begin
      Dup := False;
      for I := 0 to High(Result) do
        Dup := Dup or (Result[I].Name = R.Name);
      if not Dup then
        Result := Result + [R];
    end;
    TrackTriple(L, Quote);
  end;
end;

function MacroParamValue(AKind: TMacroParamKind; const AText: string; out AValue: string): Boolean;
begin
  AValue := AText;
  Result := True;
  case AKind of
    mpkInteger:
      begin
        AValue := Trim(AText);
        Result := IsIntegerText(AValue);
      end;
    mpkNumber:
      begin
        AValue := Trim(AText);
        { 1,5 as written in many countries; 1.234,5 stays refused instead of guessed. }
        if Pos('.', AValue) = 0 then
          AValue := StringReplace(AValue, ',', '.', []);
        Result := IsNumberText(AValue);
      end;
    mpkBoolean:
      Result := (AText = 'True') or (AText = 'False');
  end;
end;

function MacroSetParams(const ACode: string; const AParams: TArray<TMacroParam>): string;
var
  Lines, Done: TArray<string>;
  Quote, Lit, Src, D: string;
  R: TMacroParam;
  A, B, I, K: Integer;
  Dup: Boolean;
begin
  Lines := CodeLines(ACode);
  Quote := '';
  Done := nil;
  for I := 0 to High(Lines) do
  begin
    Src := Lines[I];
    if (Quote = '') and ParseLine(Src, R, A, B) then
    begin
      Dup := False;
      for D in Done do
        Dup := Dup or (D = R.Name);
      Done := Done + [R.Name];
      if not Dup then
        for K := 0 to High(AParams) do
          if (AParams[K].Name = R.Name) and (AParams[K].Value <> R.Value) and
            MacroParamValue(R.Kind, AParams[K].Value, Lit) then
          begin
            if R.Kind = mpkText then
              Lit := StringLiteral(Lit);
            Lines[I] := Copy(Src, 1, A - 1) + Lit + Copy(Src, B, MaxInt);
            Break;
          end;
    end;
    TrackTriple(Src, Quote);
  end;
  Result := string.Join(#13#10, Lines);
end;

{ --- Result file ------------------------------------------------------------ }

function FileIdentity(const AName: string; out AInfo: TByHandleFileInformation): Boolean;
var
  H: THandle;
begin
  H := CreateFile(PChar(AName), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  Result := H <> INVALID_HANDLE_VALUE;
  if not Result then Exit;
  Result := GetFileInformationByHandle(H, AInfo);
  CloseHandle(H);
end;

function MacroSameFile(const A, B: string): Boolean;
var
  X, Y: TByHandleFileInformation;
begin
  if (A = '') or (B = '') then
    Exit(False);
  if AnsiSameText(ExpandFileName(A), ExpandFileName(B)) then
    Exit(True);
  Result := FileIdentity(A, X) and FileIdentity(B, Y) and
    (X.dwVolumeSerialNumber = Y.dwVolumeSerialNumber) and
    (X.nFileIndexHigh = Y.nFileIndexHigh) and (X.nFileIndexLow = Y.nFileIndexLow);
end;

function MacroSaveLines(const AFile, ASource, AEnc: string; ALines: TStrings): Int64;
var
  F: TFileStream;
  M: TMemoryStream;
  Part, S: string;
  Eol, B: AnsiString;
  I: Integer;

  procedure Put(const ABytes: AnsiString);
  begin
    if ABytes <> '' then M.WriteBuffer(ABytes[1], Length(ABytes));
  end;

  function SourceHasUtf8Mark: Boolean;
  var
    H: TFileStream;
    Mark: array[0..2] of Byte;
  begin
    Result := False;
    if not FileExists(ASource) then Exit;
    H := TFileStream.Create(ASource, fmOpenRead or fmShareDenyNone);
    try
      Result := (H.Read(Mark, 3) = 3) and (Mark[0] = $EF) and (Mark[1] = $BB) and (Mark[2] = $BF);
    finally
      H.Free;
    end;
  end;

begin
  Result := 0;
  Part := AFile + MACRO_PART_EXT;
  while FileExists(Part) do
    Part := Part + MACRO_PART_EXT;
  Eol := UnicodeTextToFileBytes(string(OutputEolForFile(ASource)), AEnc);
  try
    M := nil;
    F := TFileStream.Create(Part, fmCreate);
    try
      M := TMemoryStream.Create;
      if (EncodedLineScanKindOf(AEnc) <> elskByte) or (IsUtf8Encoding(AEnc) and SourceHasUtf8Mark) then
        Put(UnicodeTextToFileBytes(#$FEFF, AEnc));
      for I := 0 to ALines.Count - 1 do
      begin
        S := ALines[I];
        if (I = 0) and (S <> '') and (S[1] = #$FEFF) then Delete(S, 1, 1);
        B := UnicodeTextToFileBytes(S, AEnc);
        if (S <> '') and (DisplayTextFromFileBytes(B, AEnc) <> S) then Inc(Result);
        Put(B);
        Put(Eol);
        if M.Size >= 1024 * 1024 then
        begin
          F.WriteBuffer(M.Memory^, M.Size);
          M.Clear;
        end;
      end;
      if M.Size > 0 then F.WriteBuffer(M.Memory^, M.Size);
    finally
      M.Free;
      F.Free;
    end;
    if not MacroCommitResult(Part, AFile) then RaiseLastOSError;
  except
    MacroDropResult(Part);
    raise;
  end;
end;

function MacroCommitResult(const APart, AFinal: string): Boolean;
var
  I: Integer;
  Code: DWORD;
begin
  for I := 1 to 50 do
  begin
    if MoveFileEx(PChar(APart), PChar(AFinal), MOVEFILE_REPLACE_EXISTING) then
      Exit(True);
    Code := GetLastError;
    if (Code <> ERROR_SHARING_VIOLATION) and (Code <> ERROR_LOCK_VIOLATION) and
      (Code <> ERROR_ACCESS_DENIED) then
      Break;
    Sleep(100);
  end;
  Result := False;
end;

function MacroDropResult(const APart: string): Boolean;
begin
  Result := Windows.DeleteFile(PChar(APart)) or not FileExists(APart);
end;

end.
