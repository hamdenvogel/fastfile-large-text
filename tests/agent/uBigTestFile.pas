unit uBigTestFile;

{ Arquivo esparso de mais de 4 GB para os testes: grupos de linhas de texto no comeco, no fim e em
  volta de 2 GB e de 4 GB, com linhas de ate' 410 MB de zeros entre eles. Ocupa menos de 1 MB. }

interface

uses
  System.SysUtils, System.Classes;

const
  cMB = Int64(1024) * 1024;
  cGB = 1024 * cMB;
  cPerGroup = 1000;
  { Cada linha de zeros tem menos de 512 MB, o limite do FastMerge e do patch. }
  cGroups = 12;
  cAt2G = 5;
  cAt4G = 10;

type
  { Uma linha: zeros e depois o texto, com a quebra. }
  TLine = record
    Zeros: Int64;
    Text: RawByteString;
  end;
  TModel = TArray<TLine>;
  TTextOf = reference to function(AGroup, ALine: Integer): string;

var
  Checks, Fails: Integer;
  Dir, F: string;
  M: TModel;
  { UTF-16 LE com BOM. }
  Wide: Boolean;
  { nil: o texto padrao. }
  TextOf: TTextOf;

procedure Check(const AName: string; AOk: Boolean);
procedure Wait(const AName: string; T: TThread);
function Part(const AName: string): Boolean;
procedure Build;
function Bytes(const S: string): RawByteString;
{ O arquivo APath e' exatamente as linhas AFrom..ATo do modelo? }
procedure Same(const AName, APath: string; AFrom, ATo: Integer);
{ Linhas espalhadas pelos grupos: antes e depois de cada posicao critica. }
function Spread(APerGroup: Integer): TArray<Int64>;
procedure Run(const AName: string; AProc: TProc);
{ Cria a pasta do teste e confere o espaco livre. }
procedure StartTest(const AFolder: string; const ANeed: Int64);
procedure EndTest(const AName: string);

implementation

uses
  Winapi.Windows, System.IOUtils, System.Math;

var
  ZeroBuf: TBytes;

function Part(const AName: string): Boolean;
begin
  Result := (ParamCount = 0) or (ParamStr(1) = AName);
end;

procedure Check(const AName: string; AOk: Boolean);
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Fails);
  Writeln('FAIL ', AName);
  Flush(Output);
end;

procedure Wait(const AName: string; T: TThread);
var
  H: THandle;
  R: DWORD;
  T0: UInt64;
begin
  H := 0;
  DuplicateHandle(GetCurrentProcess, T.Handle, GetCurrentProcess, @H, SYNCHRONIZE, False, 0);
  T0 := GetTickCount64;
  repeat
    R := WaitForSingleObject(H, 5);
    CheckSynchronize;
  until (R <> WAIT_TIMEOUT) or (GetTickCount64 - T0 > 300000);
  Check(AName + ' terminou', R = WAIT_OBJECT_0);
  CloseHandle(H);
end;

function Bytes(const S: string): RawByteString;
var
  B: TBytes;
begin
  if Wide then B := TEncoding.Unicode.GetBytes(S) else B := TEncoding.ANSI.GetBytes(S);
  SetLength(Result, Length(B));
  if B <> nil then Move(B[0], Result[1], Length(B));
end;

{ O modelo e o arquivo esparso com o mesmo conteudo. }
procedure Build;
const
  cStarts: array[0..cGroups - 1] of Int64 = (0, 410 * cMB, 820 * cMB, 1230 * cMB, 1640 * cMB,
    2048 * cMB - 40000, 2460 * cMB, 2870 * cMB, 3280 * cMB, 3690 * cMB, 4096 * cMB - 40000,
    4200 * cMB);
var
  S: TFileStream;
  G, I: Integer;
  L: TLine;
  N: DWORD;
  Block: RawByteString;
  T: string;
begin
  M := nil;
  S := TFileStream.Create(F, fmCreate);
  try
    DeviceIoControl(S.Handle, $900C4, nil, 0, nil, 0, N, nil);
    for G := 0 to High(cStarts) do
    begin
      L.Zeros := cStarts[G] - S.Position;
      Block := '';
      for I := 1 to cPerGroup do
      begin
        if Assigned(TextOf) then
          T := TextOf(G, I)
        else
        begin
          T := Format('grupo %d linha %d', [G, I]);
          if I mod 9 = 0 then T := T + ' alvo';
          if I mod 7 = 0 then T := T + StringOfChar('x', I);
        end;
        if (G < High(cStarts)) or (I < cPerGroup) then T := T + #13#10;
        L.Text := Bytes(T);
        if Wide and (G = 0) and (I = 1) then L.Text := RawByteString(#$FF#$FE) + L.Text;
        M := M + [L];
        Block := Block + L.Text;
        if I = 1 then S.Position := S.Position + L.Zeros;
        L.Zeros := 0;
      end;
      S.WriteBuffer(Block[1], Length(Block));
    end;
  finally
    S.Free;
  end;
end;

procedure Same(const AName, APath: string; AFrom, ATo: Integer);
const
  cBuf = 4 * 1024 * 1024;
var
  S: TFileStream;
  Buf: TBytes;
  Have, At, N, I: Integer;
  Z: Int64;
  T: RawByteString;

  function Fill: Boolean;
  begin
    if At < Have then Exit(True);
    Have := S.Read(Buf[0], cBuf);
    At := 0;
    Result := Have > 0;
  end;

begin
  SetLength(Buf, cBuf);
  Have := 0;
  At := 0;
  S := TFileStream.Create(APath, fmOpenRead or fmShareDenyNone);
  try
    for I := AFrom to ATo do
    begin
      Z := M[I].Zeros;
      while Z > 0 do
      begin
        if not Fill then begin Check(Format('%s: acaba na linha %d', [AName, I + 1]), False); Exit; end;
        N := Integer(Min(Z, Int64(Have - At)));
        if not CompareMem(@Buf[At], @ZeroBuf[0], N) then
        begin
          Check(Format('%s: linha %d, perto de %d', [AName, I + 1, S.Position]), False);
          Exit;
        end;
        Inc(At, N);
        Dec(Z, N);
      end;
      T := M[I].Text;
      while T <> '' do
      begin
        if not Fill then begin Check(Format('%s: acaba na linha %d', [AName, I + 1]), False); Exit; end;
        N := Min(Length(T), Have - At);
        if not CompareMem(@Buf[At], @T[1], N) then
        begin
          Check(Format('%s: linha %d, perto de %d', [AName, I + 1, S.Position]), False);
          Exit;
        end;
        Inc(At, N);
        Delete(T, 1, N);
      end;
    end;
    Check(AName + ': sobra conteudo no fim', not Fill);
  finally
    S.Free;
  end;
end;

function Spread(APerGroup: Integer): TArray<Int64>;
var
  G, I: Integer;
begin
  Result := nil;
  for G := 0 to cGroups - 1 do
    for I := 1 to APerGroup do
      Result := Result + [Int64(G) * (Length(M) div cGroups) + I * ((Length(M) div cGroups) div (APerGroup + 1))];
end;

procedure Run(const AName: string; AProc: TProc);
var
  T: UInt64;
begin
  T := GetTickCount64;
  try
    AProc();
  except
    on E: Exception do Check(AName + ': ' + E.ClassName + ' ' + E.Message, False);
  end;
  Writeln(Format('  %s: %d ms', [AName, GetTickCount64 - T]));
  Flush(Output);
end;

procedure StartTest(const AFolder: string; const ANeed: Int64);
var
  Free: Int64;
  H: THandle;
  Fmt: Word;
  N: DWORD;
begin
  Dir := ExtractFilePath(ParamStr(0)) + AFolder + '\';
  if TDirectory.Exists(Dir) then TDirectory.Delete(Dir, True);
  ForceDirectories(Dir);
  { Pasta compactada: os zeros, quase todo o conteudo, nao vao para o disco. }
  H := CreateFile(PChar(ExcludeTrailingPathDelimiter(Dir)), GENERIC_READ or GENERIC_WRITE,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0);
  Fmt := 1;
  DeviceIoControl(H, $9C040, @Fmt, SizeOf(Fmt), nil, 0, N, nil);
  CloseHandle(H);
  F := Dir + 'grande.txt';
  SetLength(ZeroBuf, 4 * 1024 * 1024);
  Free := DiskFree(Ord(UpCase(Dir[1])) - 64);
  if Free >= ANeed then Exit;
  Writeln(Format('FAIL faltam %d GB livres no disco; livres: %d MB', [ANeed div cGB, Free div cMB]));
  Halt(1);
end;

procedure EndTest(const AName: string);
begin
  TDirectory.Delete(Dir, True);
  Writeln(Format('%s: %d checks, %d failures', [AName, Checks, Fails]));
  ExitCode := Ord(Fails > 0);
end;

end.
