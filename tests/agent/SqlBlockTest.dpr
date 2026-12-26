program SqlBlockTest;

{ G7: the SQL on the parallel block reader must give the same text, table, changes and counters as the
  single pass it replaced. ref\uOldAgentSql.pas is a copy of the code before G7.

  SqlBlockTest                    all the checks
  SqlBlockTest edge | rand | join | change | web | stop | limit | num    one group
  SqlBlockTest bench MB           times both on a generated CSV of that size
  SqlBlockTest bench MB new       only the new one }

{$APPTYPE CONSOLE}

uses
  Windows, MMSystem, PsAPI, SysUtils, Classes, Math, uFastFilePaths, uTextEncoding, uBlockLineScan,
  uAgentSql, uAgentSqlRow,
  uOldAgentSql in '..\agent\ref\uOldAgentSql.pas';

const
  ENCS: array[0..6] of string = ('ascii', 'ansi', 'utf8', 'utf8bom', 'u16le', 'u16be', 'u32le');
  EOLS: array[0..2] of string = (#10, #13#10, #13);
  BLOCKS: array[0..3] of Integer = (7, 64, 1000, 2 * 1024 * 1024);

var
  Checks, Failures, Flag: Integer;
  Dir: string;

procedure Check(const AName: string; AOk: Boolean; const AInfo: string = '');
begin
  Inc(Checks);
  if AOk then Exit;
  Inc(Failures);
  if Failures <= 25 then
    Writeln('FAIL ', AName, #13#10, AInfo);
end;

function Encoded(const S: string; AEnc: Integer): TBytes;
var
  I: Integer;
begin
  case AEnc of
    0, 1: Result := TEncoding.ANSI.GetBytes(S);
    2: Result := TEncoding.UTF8.GetBytes(S);
    3: Result := TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(S);
    4: Result := TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(S);
    5: Result := TEncoding.BigEndianUnicode.GetPreamble + TEncoding.BigEndianUnicode.GetBytes(S);
  else
    SetLength(Result, 4 * (Length(S) + 1));
    FillChar(Result[0], Length(Result), 0);
    Result[0] := $FF;
    Result[1] := $FE;
    for I := 1 to Length(S) do
    begin
      Result[I * 4] := Lo(Ord(S[I]));
      Result[I * 4 + 1] := Hi(Ord(S[I]));
    end;
  end;
end;

procedure PutBytes(const AName: string; const B: TBytes);
var
  F: TFileStream;
begin
  F := TFileStream.Create(Dir + AName, fmCreate);
  try
    if Length(B) > 0 then
      F.WriteBuffer(B[0], Length(B));
  finally
    F.Free;
  end;
end;

procedure Put(const AName, AText: string; AEnc: Integer = 2);
begin
  PutBytes(AName, Encoded(AText, AEnc));
end;

function OldText(const R: uOldAgentSql.TAgentSqlResult): string;
var
  I: Integer;
begin
  Result := Format('%s|%s|%s|%d %d %s %d %d %s %s', [BoolToStr(R.Ok, True), R.Text, R.Table, R.TotalRows, R.ShownRows,
    BoolToStr(R.HasWhere, True), R.MatchedRows, R.ChangedLines, BoolToStr(R.JoinRepeats, True),
    BoolToStr(R.LongLineCut, True)]);
  for I := 0 to High(R.Changes) do
    Result := Result + Format('|%d-%d:%s', [R.Changes[I].LineStart, R.Changes[I].LineEnd, R.Changes[I].Text]);
  for I := 0 to High(R.Skipped) do
    Result := Result + Format('|skip %s %d', [R.Skipped[I].Expr, R.Skipped[I].Count]);
  for I := 0 to High(R.JoinSides) do
    Result := Result + Format('|side %s %s %d %d', [R.JoinSides[I].Name, R.JoinSides[I].Key, R.JoinSides[I].Rows,
      R.JoinSides[I].Unmatched]);
end;

function NewText(const R: uAgentSql.TAgentSqlResult): string;
var
  I: Integer;
begin
  Result := Format('%s|%s|%s|%d %d %s %d %d %s %s', [BoolToStr(R.Ok, True), R.Text, R.Table, R.TotalRows, R.ShownRows,
    BoolToStr(R.HasWhere, True), R.MatchedRows, R.ChangedLines, BoolToStr(R.JoinRepeats, True),
    BoolToStr(R.LongLineCut, True)]);
  for I := 0 to High(R.Changes) do
    Result := Result + Format('|%d-%d:%s', [R.Changes[I].LineStart, R.Changes[I].LineEnd, R.Changes[I].Text]);
  for I := 0 to High(R.Skipped) do
    Result := Result + Format('|skip %s %d', [R.Skipped[I].Expr, R.Skipped[I].Count]);
  for I := 0 to High(R.JoinSides) do
    Result := Result + Format('|side %s %s %d %d', [R.JoinSides[I].Name, R.JoinSides[I].Key, R.JoinSides[I].Rows,
      R.JoinSides[I].Unmatched]);
end;

{ The first place where they differ. }
function Differ(const A, B: string): string;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(A)) and (I <= Length(B)) and (A[I] = B[I]) do
    Inc(I);
  Result := '  old: ' + Copy(A, Max(1, I - 60), 200) + #13#10'  new: ' + Copy(B, Max(1, I - 60), 200);
end;

{ Both engines, the new one with each block size. AHeader: 1 or 0; -1 only where both detect the same. }
procedure Compare(const AFile, ASql: string; AHeader: Integer = 1; const AJoin: string = ''; AMax: Integer = 200;
  AFirstBlock: Integer = 0; const ADelim: string = '');
var
  O, N, J: string;
  B: Integer;
begin
  J := AJoin;
  if J <> '' then
    J := Dir + J;
  if ParamStr(2) = 'v' then
    Writeln(GetTickCount, ' old');
  O := OldText(uOldAgentSql.AgentToolSql(Dir + AFile, ASql, ADelim, AHeader, AMax, @Flag, J));
  for B := AFirstBlock to High(BLOCKS) do
  begin
    BlockScanDefaultBytes := BLOCKS[B];
    if ParamStr(2) = 'v' then
      Writeln(GetTickCount, ' ', BLOCKS[B], ' ', AFile, ' ', ASql);
    N := NewText(uAgentSql.AgentToolSql(Dir + AFile, ASql, ADelim, AHeader, AMax, @Flag, J));
    Check(Format('%s [%s] block %d', [ASql, AFile, BLOCKS[B]]), O = N, Differ(O, N));
  end;
  BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
end;

const
  SELECTS: array[0..44] of string = (
    'SELECT * FROM t',
    'SELECT * FROM t LIMIT 3',
    'SELECT * FROM t LIMIT 2 OFFSET 3',
    'SELECT line_no, line FROM t WHERE line_no BETWEEN 3 AND 9',
    'SELECT nome, valor FROM t WHERE cidade = ''recife''',
    'SELECT nome FROM t WHERE cidade <> ''Recife'' AND valor > 50',
    'SELECT COUNT(*) AS n, COUNT(valor) AS c, SUM(valor) AS s, AVG(valor) AS m, MIN(valor) AS a, MAX(valor) AS b FROM t',
    'SELECT cidade, COUNT(*) AS n, SUM(valor) AS s FROM t GROUP BY cidade',
    'SELECT cidade, SUM(valor) AS s, AVG(valor) AS m FROM t GROUP BY cidade ORDER BY s DESC, cidade',
    'SELECT cidade, MIN(nome) AS a, MAX(nome) AS b, MIN(data) AS c FROM t GROUP BY cidade HAVING COUNT(*) > 1',
    'SELECT cidade, nome, line_no, COUNT(*) AS n FROM t GROUP BY 1',
    'SELECT UPPER(cidade) AS u, YEAR(data) AS y, COUNT(*) AS n FROM t GROUP BY u, y ORDER BY n DESC, u, y',
    'SELECT valor, COUNT(*) AS n FROM t GROUP BY valor',
    'SELECT COUNT(DISTINCT cidade) AS n, COUNT(DISTINCT valor) AS v, SUM(DISTINCT valor) AS s FROM t',
    'SELECT cidade, COUNT(DISTINCT nome) AS n, SUM(DISTINCT valor) AS s, MIN(DISTINCT nome) AS m FROM t GROUP BY cidade',
    'SELECT DISTINCT cidade FROM t',
    'SELECT DISTINCT cidade, valor FROM t ORDER BY valor DESC, cidade LIMIT 7',
    'SELECT DISTINCT UPPER(nome) AS n FROM t WHERE valor IS NOT NULL',
    'SELECT id, valor FROM t ORDER BY valor',
    'SELECT id, valor FROM t ORDER BY valor DESC LIMIT 5',
    'SELECT id, nome FROM t ORDER BY nome, id DESC LIMIT 9',
    'SELECT id, UPPER(nome) AS n FROM t ORDER BY LENGTH(nome) DESC, 1 LIMIT 6',
    'SELECT id, data FROM t ORDER BY data DESC LIMIT 4 OFFSET 2',
    'SELECT id, misto FROM t ORDER BY misto LIMIT 12',
    'SELECT id, misto FROM t ORDER BY misto DESC, id',
    'SELECT misto, COUNT(*) AS n, MIN(misto) AS a, MAX(misto) AS b, SUM(misto) AS s FROM t GROUP BY misto',
    'SELECT SUM(misto) AS s, MIN(misto) AS a, MAX(nome) AS b FROM t',
    'SELECT id FROM t WHERE nome LIKE ''%an%''',
    'SELECT id FROM t WHERE nome LIKE ''a%'' OR nome LIKE ''_r%''',
    'SELECT id FROM t WHERE CONTAINS(line, ''nat'') AND NOT nome LIKE ''%x%''',
    'SELECT COUNT(*) AS n FROM t WHERE line LIKE ''%re%''',
    'SELECT id FROM t WHERE cidade IN (''Natal'', ''Olinda'', '''') AND valor BETWEEN 10 AND 5000',
    'SELECT id, c4, c9 FROM t WHERE c9 IS NULL LIMIT 4',
    'SELECT id FROM t WHERE obs IS NULL',
    'SELECT obs, COUNT(*) AS n FROM t GROUP BY obs ORDER BY n DESC, obs',
    'SELECT CASE WHEN valor > 100 THEN ''alto'' WHEN valor IS NULL THEN ''sem'' ELSE ''baixo'' END AS f, COUNT(*) AS n FROM t GROUP BY f',
    'SELECT COALESCE(nome, ''?'') || ''-'' || id AS k FROM t WHERE id % 3 = 1 ORDER BY id DESC LIMIT 8',
    'SELECT SUM(valor * 1.1) AS s, SUM(valor / 3) AS d FROM t WHERE valor >= 0.5',
    'SELECT ROUND(valor, 1) AS r, COUNT(*) AS n FROM t GROUP BY r ORDER BY r LIMIT 20',
    'SELECT nada FROM t',
    'SELECT COUNT(*) AS n FROM t WHERE valor = ''12'' OR valor = ''R$ 10,50''',
    'SELECT id FROM t WHERE valor = 1.5',
    'SELECT line_no FROM t WHERE nome = ''zzz''',
    'SELECT SPLIT_PART(data, ''-'', 2) AS m, COUNT(*) AS n FROM t GROUP BY m',
    'SELECT id, valor FROM t WHERE valor > 1E300 * 1E300');

  CHANGES: array[0..13] of string = (
    'UPDATE t SET valor = 0 WHERE cidade = ''Natal''',
    'UPDATE t SET nome = UPPER(nome), obs = ''a;"b"''',
    'UPDATE t SET c9 = line_no WHERE id < 5',
    'UPDATE t SET line = line_no || line WHERE nome IS NULL',
    'DELETE FROM t WHERE valor > 100',
    'DELETE FROM t WHERE line_no IN (2, 3, 7)',
    'TRUNCATE TABLE t',
    'INSERT INTO t (id, nome) VALUES (900, ''a;b''), (901, NULL)',
    'INSERT INTO t VALUES (1, 2, 3)',
    'ALTER TABLE t ADD COLUMN novo DEFAULT UPPER(nome)',
    'ALTER TABLE t ADD COLUMN novo DEFAULT line_no AFTER nome',
    'ALTER TABLE t DROP COLUMN cidade',
    'ALTER TABLE t RENAME COLUMN cidade TO "a;b"',
    'ALTER TABLE t DROP COLUMN nada');

  WORDS: array[0..17] of string = ('Recife', 'recife', 'RECIFE ', 'Natal', 'Olinda', '', ' ', 'S'#$E3'o Paulo',
    's'#$E3'o paulo', 'Jo'#$E3'o', '"Rio; de Janeiro"', '"a ""b"" c"', '"x"y', '"open', '  "q" ', 'Ana', 'Bruno', #9'tab');
  NUMS: array[0..21] of string = ('10', '10,50', '1.234,56', '1,234.56', 'R$ 10,50', '-3', '0,1', '0.2', '12', '12.0',
    '1.5', '1e3', '99999999999', '123456789,123456', '123456789012,5', '', 'abc', '5%', '+7', '.5', '-', '0,30');

function RandomFile(ALines: Integer; const AEol: string; AMixed, ALast: Boolean): string;
var
  S: TStringBuilder;
  I: Integer;
begin
  S := TStringBuilder.Create;
  try
    if Random(3) = 0 then
      S.Append(AEol);
    S.Append('id;nome;cidade;valor;data;misto;obs').Append(AEol);
    for I := 1 to ALines do
    begin
      if Random(15) = 0 then
      begin
        if Random(2) = 0 then
          S.Append('   ');
        S.Append(AEol);
        Continue;
      end;
      S.Append(I).Append(';').Append(WORDS[Random(Length(WORDS))]).Append(';');
      S.Append(WORDS[Random(7)]);
      if Random(12) > 0 then
      begin
        S.Append(';');
        if AMixed then
          S.Append(NUMS[Random(Length(NUMS))])
        else
          S.Append(Random(3000)).Append(',').Append(10 + Random(90));
        S.Append(Format(';%d-%.2d-%.2d;', [2020 + Random(6), 1 + Random(12), 1 + Random(28)]));
        if Random(2) = 0 then
          S.Append(NUMS[Random(Length(NUMS))])
        else
          S.Append(WORDS[Random(Length(WORDS))]);
        if Random(3) > 0 then
          S.Append(';').Append(WORDS[Random(Length(WORDS))]);
      end;
      if (I < ALines) or ALast then
        S.Append(AEol);
    end;
    Result := S.ToString;
  finally
    S.Free;
  end;
end;

procedure Edge;
var
  E, L, Q: Integer;
begin
  for E := 0 to High(ENCS) do
    for L := 0 to High(EOLS) do
    begin
      RandSeed := E * 10 + L;
      Put('t.csv', RandomFile(60, EOLS[L], L = 1, Odd(E)), E);
      for Q := 0 to High(SELECTS) do
        Compare('t.csv', SELECTS[Q], 1, '', 200, Ord(Q mod 3 > 0));
    end;
  { header given or not, other separators, no separator }
  Put('t.csv', '1;Ana;5'#10'2;Bia;7'#10);
  Compare('t.csv', 'SELECT c2, SUM(c3) AS s FROM t GROUP BY c2', 0);
  Put('t.csv', '1;2;5'#10'2;3;7'#10);
  Compare('t.csv', 'SELECT * FROM t', -1);
  Compare('t.csv', 'SELECT nope FROM t', -1);
  Put('t.csv', 'nome'#9'n'#10'Ana'#9'5'#10' '#9' '#10#9#10);
  Compare('t.csv', 'SELECT * FROM t', -1);
  Compare('t.csv', 'SELECT * FROM t', 1, '', 200, 0, 'tab');
  Put('t.csv', 'so texto'#10'Ana foi'#10#10'fim');
  Compare('t.csv', 'SELECT line, line_no FROM t WHERE line LIKE ''%a%''', -1);
  Compare('t.csv', 'INSERT INTO t VALUES (''x'')', -1);
  { a separator that is not ASCII }
  for E := 1 to High(ENCS) do
  begin
    Put('t.csv', 'id'#$A7'nome'#10'1'#$A7'Ana'#10'2'#$A7'"B'#$A7'c"'#10'3'#$A7'Jo'#$E3'o'#10, E);
    Compare('t.csv', 'SELECT nome, line, COUNT(*) AS n FROM t GROUP BY nome', 1, '', 200, 0, #$A7);
    Compare('t.csv', 'SELECT * FROM t', 1, '', 200, 0, #$A7);
  end;
  Put('t.csv', '');
  Compare('t.csv', 'SELECT COUNT(*) AS n FROM t', -1);
  Compare('t.csv', 'SELECT * FROM t', -1);
  Put('t.csv', #10' '#10);
  Compare('t.csv', 'SELECT COUNT(*) AS n FROM t', -1);
  Put('t.csv', 'a;b');
  Compare('t.csv', 'SELECT * FROM t', -1);
  Compare('t.csv', 'INSERT INTO t VALUES (1, 2)', -1);
  { broken UTF-8, zero bytes, half a surrogate pair, characters above U+FFFF }
  PutBytes('t.csv', BytesOf('a;b'#10) + TBytes.Create($C3, $A9, $3B, $C3, $28, 10, $E2, $82, $3B, $41, 10, $00, $3B, $42, 10,
    $F0, $9F, $98, $80, $3B, $31, 10, $EF, $BB, $BF, $41, $3B, $32, 10, $ED, $A0, $80, $3B, $33, 13, 13, 10));
  Compare('t.csv', 'SELECT a, b, line, LENGTH(a) AS n FROM t', 1);
  Compare('t.csv', 'SELECT a, COUNT(*) AS n FROM t GROUP BY a', 1);
  PutBytes('t.csv', TBytes.Create($FF, $FE) + TEncoding.Unicode.GetBytes('a;b'#13#10) +
    TBytes.Create($00, $D8, $3B, 0, $31, 0, 13, 0, 10, 0) + TBytes.Create($3D, $D8, $00, $DE, $3B, 0, $0A, $01, 13, 0, 10, 0) +
    TEncoding.Unicode.GetBytes(#$FEFF'x;'#$FFFE#13#10'fim;1'));
  Compare('t.csv', 'SELECT a, b, line, LENGTH(a) AS n FROM t', 1);
  { many rows to keep }
  RandSeed := 5;
  Put('t.csv', RandomFile(1800, #10, False, True));
  Compare('t.csv', 'SELECT id, valor FROM t ORDER BY valor LIMIT 5 OFFSET 1300', 1, '', 200, 1);
  Compare('t.csv', 'SELECT id, valor FROM t ORDER BY valor', 1, '', 1500, 1);
  { a line at the cap and above it }
  Put('t.csv', 'a;b'#10'1;' + StringOfChar('x', FASTFILE_MAX_RAW_LINE_BYTES + 5) + #10'2;y'#10);
  Compare('t.csv', 'SELECT a, LENGTH(b) AS n FROM t', 1, '', 200, 3);
end;

procedure RandomRuns;
var
  I, Q, K: Integer;
begin
  for I := 1 to 24 do
  begin
    RandSeed := 1000 + I;
    Put('t.csv', RandomFile(100 + Random(900), EOLS[I mod 2], Odd(I div 2), Odd(I)), I mod 6);
    for K := 1 to 14 do
    begin
      Q := Random(Length(SELECTS));
      Compare('t.csv', SELECTS[Q], 1, '', 1 + Random(200), 1);
    end;
  end;
end;

procedure Joins;
const
  F = ' FROM a x JOIN b y ON x.k = y.k';
  L = ' FROM a x LEFT JOIN b y ON x.k = y.k';
var
  I, N, E: Integer;
  S: TStringBuilder;

  function Key: string;
  begin
    case Random(6) of
      0: Result := '00' + IntToStr(Random(30));
      1: Result := '';
      2: Result := 'Cod' + IntToStr(Random(9));
      3: Result := 'cOD' + IntToStr(Random(9));
      4: Result := #$C1'rea' + IntToStr(Random(4));
    else
      Result := IntToStr(Random(30));
    end;
    if Random(20) = 0 then
      Result := AnsiLowerCase(Result);
  end;

begin
  S := TStringBuilder.Create;
  try
    for E := 0 to 5 do
      for I := 0 to 1 do
      begin
        RandSeed := E * 7 + I;
        S.Clear;
        S.Append('k,uf,peso'#10);
        for N := 1 to 60 do
          S.Append(Key).Append(',U').Append(Random(5)).Append(',').Append(Random(100)).Append('.').Append(Random(10)).Append(#10);
        Put('a.csv', S.ToString, E);
        S.Clear;
        S.Append('n;k;valor;nome'#13#10);
        for N := 1 to 20 + I * 180 do
          S.Append(N).Append(';').Append(Key).Append(';').Append(NUMS[Random(Length(NUMS))]).Append(';')
            .Append(WORDS[Random(Length(WORDS))]).Append(#13#10);
        Put('b.csv', S.ToString, (E + 2) mod 7);
        Compare('a.csv', 'SELECT *' + F, -1, 'b.csv');
        Compare('a.csv', 'SELECT *' + L, -1, 'b.csv');
        Compare('a.csv', 'SELECT x.uf, SUM(y.valor) AS s, COUNT(*) AS n, SUM(x.peso) AS p, COUNT(DISTINCT y.nome) AS d' + F +
          ' GROUP BY x.uf ORDER BY s DESC', -1, 'b.csv');
        Compare('a.csv', 'SELECT y.nome, x.uf, COUNT(*) AS n, MAX(x.peso) AS m' + L + ' GROUP BY y.nome, x.uf', -1, 'b.csv');
        Compare('a.csv', 'SELECT x.line, y.line, x.line_no, y.line_no' + L + ' WHERE x.line_no > 5 AND y.nome <> ''Ana''', -1, 'b.csv');
        Compare('a.csv', 'SELECT k, y.n' + F + ' WHERE y.nome LIKE ''%a%'' ORDER BY y.n DESC LIMIT 15', -1, 'b.csv');
        Compare('a.csv', 'SELECT DISTINCT x.uf, y.nome' + F + ' WHERE y.line LIKE ''%1%''', -1, 'b.csv');
        Compare('a.csv', 'SELECT x.uf' + L + ' WHERE y.k IS NULL', -1, 'b.csv');
        Compare('b.csv', 'SELECT COUNT(*) AS n FROM b y JOIN a x USING (k)', -1, 'a.csv');
      end;
  finally
    S.Free;
  end;
end;

procedure ChangeRuns;
var
  E, L, Q: Integer;
begin
  for E := 0 to High(ENCS) do
    for L := 0 to 1 do
    begin
      RandSeed := 300 + E * 10 + L;
      Put('t.csv', RandomFile(70, EOLS[L], L = 1, Odd(E)), E);
      for Q := 0 to High(CHANGES) do
        Compare('t.csv', CHANGES[Q], 1, '', 200, Ord(Q mod 2 > 0));
    end;
  RandSeed := 9;
  { more than 2000 blocks }
  Put('t.csv', RandomFile(6000, #10, False, True));
  Compare('t.csv', 'DELETE FROM t WHERE id % 2 = 0', 1, '', 200, 2);
end;

procedure LimitRuns;
var
  S: TStringBuilder;
  I: Integer;
begin
  S := TStringBuilder.Create;
  try
    S.Append('id;v'#10);
    for I := 1 to 520000 do
      S.Append(I).Append(';').Append(I mod 97).Append(#10);
    Put('t.csv', S.ToString);
    { groups beyond the limit, lines beyond the limit, many groups with values }
    Compare('t.csv', 'SELECT id, COUNT(*) AS n FROM t GROUP BY id', 1, '', 200, 3);
    Compare('t.csv', 'DELETE FROM t WHERE id > 5', 1, '', 200, 3);
    Compare('t.csv', 'SELECT id, SUM(v) AS s FROM t WHERE id <= 400000 GROUP BY id ORDER BY s DESC, id LIMIT 9', 1, '', 200, 3);
    Compare('t.csv', 'SELECT COUNT(DISTINCT id) AS n, SUM(DISTINCT v) AS s FROM t', 1, '', 200, 3);
    Compare('t.csv', 'SELECT DISTINCT id FROM t ORDER BY id DESC LIMIT 3', 1, '', 200, 3);
    { a join that multiplies rows: the parts are merged before their end }
    S.Clear;
    S.Append('v;w'#10);
    for I := 1 to 2000 do
      S.Append(I mod 97).Append(';0,').Append(I).Append(#10);
    Put('b.csv', S.ToString);
    S.Clear;
    S.Append('id;v'#10);
    for I := 1 to 450000 do
      S.Append(I).Append(';').Append(I mod 97 * Ord(I mod 3 = 0) + 500 * Ord(I mod 3 > 0)).Append(#10);
    Put('t.csv', S.ToString);
    Compare('t.csv', 'SELECT x.v, SUM(y.w) AS s, COUNT(*) AS n FROM t x JOIN b y ON x.v = y.v GROUP BY x.v', -1, 'b.csv', 200, 3);
  finally
    S.Free;
  end;
end;

{ --- web log, header line ------------------------------------------------------------- }

function NewTable(const AFile, ASql: string): string;
var
  R: uAgentSql.TAgentSqlResult;
begin
  R := uAgentSql.AgentToolSql(Dir + AFile, ASql, '', -1, 200, @Flag);
  if R.Ok then
    Result := StringReplace(R.Table, #13#10, ' / ', [rfReplaceAll])
  else
    Result := Copy(R.Text, 1, Pos(#13, R.Text + #13) - 1);
end;

procedure Same(const AName, AGot, AWant: string);
begin
  Check(AName, AGot = AWant, '  got: ' + AGot + #13#10'  want: ' + AWant);
end;

procedure WebLog;
const
  LOG = '10.0.0.1 - ana [12/Apr/2026:21:38:30 -0700] "GET /a/b?x=1&y=2 HTTP/1.1" 200 1500 "http://r/" "Moz (a; b)"'#10 +
    '10.0.0.2 - - [12/Apr/2026:21:38:31 -0700] "POST /c HTTP/1.0" 404 - "-" "say \"hi\" x"'#10 +
    '10.0.0.1 - - [13/Dec/2026:01:02:03 +0000] "-" 408 0 "-" "-"'#10#10 +
    '10.0.0.1 - - [13/Dec/2026:01:02:04 +0000] "GET /d HTTP/1.1" 200 500'#10 +
    'lixo no meio'#10 +
    '::1 - - [13/Dec/2026:01:02:05 +0000] "GET / HTTP/1.1" 200 7 "-" "curl"';
var
  E, B: Integer;
  R: uAgentSql.TAgentSqlResult;
begin
  for E := 0 to 5 do
    for B := 0 to High(BLOCKS) do
    begin
      Put('access_log', LOG, E);
      BlockScanDefaultBytes := BLOCKS[B];
      Same('lnav query', NewTable('access_log', 'SELECT c_ip, count(*), sum(sc_bytes) AS total FROM access_log ' +
        'WHERE c_ip IS NOT NULL GROUP BY c_ip ORDER BY total DESC;'),
        'c_ip | count(*) | total / 10.0.0.1 | 3 | 2000 / ::1 | 1 | 7 / 10.0.0.2 | 1 |');
      Same('all columns', NewTable('access_log', 'SELECT * FROM access_log WHERE line_no <= 2'),
        'c_ip | c_ident | cs_username | log_time | cs_method | cs_uri_stem | cs_uri_query | cs_version | sc_status | ' +
        'sc_bytes | cs_referer | cs_user_agent / 10.0.0.1 |  | ana | 2026-04-12 21:38:30 | GET | /a/b | x=1&y=2 | ' +
        'HTTP/1.1 | 200 | 1500 | http://r/ | Moz (a; b) / 10.0.0.2 |  |  | 2026-04-12 21:38:31 | POST | /c |  | HTTP/1.0 | ' +
        '404 |  |  | say \"hi\" x');
      Same('dates', NewTable('access_log', 'SELECT DATE(log_time) AS d, COUNT(*) AS n FROM x WHERE log_time IS NOT NULL ' +
        'GROUP BY d'), 'd | n / 2026-04-12 | 2 / 2026-12-13 | 3');
      Same('other lines', NewTable('access_log', 'SELECT line_no, line FROM x WHERE c_ip IS NULL'), 'line_no | line / 6 | lixo no meio');
    end;
  BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
  R := uAgentSql.AgentToolSql(Dir + 'access_log', 'DELETE FROM x WHERE sc_status = 404', '', -1, 200, @Flag);
  Check('delete by a log column', R.Ok and (R.ChangedLines = 1) and (R.Changes[0].LineStart = 2));
  R := uAgentSql.AgentToolSql(Dir + 'access_log', 'UPDATE x SET line = REPLACE(line, ''10.0.0.1'', ''x'') WHERE sc_status = 408',
    '', -1, 200, @Flag);
  Check('line of a log', R.Ok and (R.ChangedLines = 1) and (Pos('x - - [13/Dec', R.Changes[0].Text) = 1));
  R := uAgentSql.AgentToolSql(Dir + 'access_log', 'UPDATE x SET c_ip = ''x''', '', -1, 200, @Flag);
  Check('log column is not assigned', not R.Ok and (Pos('only the whole line', R.Text) > 0));
  R := uAgentSql.AgentToolSql(Dir + 'access_log', 'SELECT c_ip FROM x', '', -1, 200, @Flag);
  Check('told as a web log', R.Ok and R.WebLog and not R.NoHeader and (R.WebMissed = 1));
  Put('ips.csv', 'ip;dono'#10'10.0.0.1;Ana'#10);
  R := uAgentSql.AgentToolSql(Dir + 'access_log', 'SELECT i.dono, SUM(a.sc_bytes) AS s FROM access_log a JOIN ips i ' +
    'ON a.c_ip = i.ip GROUP BY i.dono', '', -1, 200, @Flag, Dir + 'ips.csv');
  Check('log joined with a CSV', R.Ok and (Pos('Ana | 2000', R.Table) > 0), R.Text);
end;

procedure HeaderLine;

  procedure Head(const AText: string; AHeader: Boolean);
  var
    R: uAgentSql.TAgentSqlResult;
  begin
    Put('h.csv', AText);
    R := uAgentSql.AgentToolSql(Dir + 'h.csv', 'SELECT COUNT(*) AS n FROM h', '', -1, 200, @Flag);
    Check('header of ' + AText, R.Ok and (R.NoHeader <> AHeader), R.Text);
  end;

begin
  Head('id;nome'#10'1;Ana'#10, True);
  Head('1;Ana;Recife'#10'2;Bia;Natal'#10, False);
  Head('10.0.0.1;83;ok'#10'10.0.0.2;8;ok'#10, False);
  Head('Ana;2026-01-02'#10'Bia;2026-01-03'#10, False);
  Head('nome;2023;2024'#10'Ana;10;20'#10, True);
  Head('nome;1;2;3'#10'Ana;10;20;30'#10, True);
  Head('nome;01/01/2024'#10'Ana;10'#10, True);
  Head('1;2'#10'3;4'#10, False);
  Head('nome;cidade'#10'Ana;Recife'#10, True);
  Same('first line counts', NewTable('h.csv', 'SELECT * FROM h'), 'nome | cidade / Ana | Recife');
  Put('h.csv', '66.249.66.91;83;x'#10'5.1.1.1;78;y'#10'66.249.66.91;1;z'#10);
  Same('no header', NewTable('h.csv', 'SELECT c1, SUM(c2) AS total FROM h GROUP BY c1 ORDER BY total DESC'),
    'c1 | total / 66.249.66.91 | 84 / 5.1.1.1 | 78');
end;

{ Long whole numbers: the old code took close ones for equal, so the expected results are written here. }
procedure LongNumbers;
const
  NFE = '3525061234567800019055001000000123100000012';
var
  B: Integer;
  R: uAgentSql.TAgentSqlResult;
begin
  for B := 0 to High(BLOCKS) do
  begin
    BlockScanDefaultBytes := BLOCKS[B];
    Put('n.csv', 'id;cnpj;cartao;nfe'#10 +
      '1;12345678000195;4111111111111112;' + NFE + '5'#10 +
      '2;12345678000190;4111111111111111;' + NFE + '4'#10 +
      '3;12345678000191;4111111111111113;' + NFE + '6'#10 +
      '4;12345678000190;04111111111111111;' + NFE + '4'#10);
    Same('cnpj =', NewTable('n.csv', 'SELECT id FROM n WHERE cnpj = 12345678000190'), 'id / 2 / 4');
    Same('cnpj = text', NewTable('n.csv', 'SELECT id FROM n WHERE cnpj = ''12345678000190'''), 'id / 2 / 4');
    Same('cnpj <>', NewTable('n.csv', 'SELECT id FROM n WHERE cnpj <> 12345678000190'), 'id / 1 / 3');
    Same('cnpj in', NewTable('n.csv', 'SELECT id FROM n WHERE cnpj IN (12345678000191, 5)'), 'id / 3');
    Same('cnpj between', NewTable('n.csv', 'SELECT id FROM n WHERE cnpj BETWEEN 12345678000191 AND 12345678000194'), 'id / 3');
    Same('cnpj order', NewTable('n.csv', 'SELECT id FROM n ORDER BY cnpj DESC, id'), 'id / 1 / 3 / 2 / 4');
    Same('card =', NewTable('n.csv', 'SELECT id FROM n WHERE cartao = 4111111111111111'), 'id / 2 / 4');
    Same('card group', NewTable('n.csv', 'SELECT cartao, COUNT(*) AS n FROM n GROUP BY cartao'),
      'cartao | n / 4111111111111112 | 1 / 4111111111111111 | 2 / 4111111111111113 | 1');
    Same('card max', NewTable('n.csv', 'SELECT MIN(cartao) AS a, MAX(cartao) AS b FROM n'),
      'a | b / 4111111111111111 | 4111111111111113');
    Same('nfe =', NewTable('n.csv', 'SELECT id FROM n WHERE nfe = ' + NFE + '4'), 'id / 2 / 4');
    Same('nfe >', NewTable('n.csv', 'SELECT id FROM n WHERE nfe > ' + NFE + '4'), 'id / 1 / 3');
    Same('nfe order', NewTable('n.csv', 'SELECT id FROM n ORDER BY nfe DESC LIMIT 2'), 'id / 3 / 1');
    Same('nfe distinct', NewTable('n.csv', 'SELECT COUNT(DISTINCT nfe) AS n, COUNT(DISTINCT cartao) AS c FROM n'), 'n | c / 3 | 3');
    R := uAgentSql.AgentToolSql(Dir + 'n.csv', 'DELETE FROM n WHERE cnpj = 12345678000195', '', -1, 200, @Flag);
    Check('delete one cnpj', R.Ok and (R.ChangedLines = 1) and (R.Changes[0].LineStart = 2), R.Text);
    R := uAgentSql.AgentToolSql(Dir + 'n.csv', 'UPDATE n SET nfe = ' + NFE + '9 WHERE nfe = ' + NFE + '6', '', -1, 200, @Flag);
    Check('update one nfe, every digit', R.Ok and (R.ChangedLines = 1) and (R.Changes[0].LineStart = 4) and
      (Pos(';' + NFE + '9', R.Changes[0].Text) > 0), R.Text);
    Put('n.csv', 'a;b'#10'-41111111111111112;1'#10'-41111111111111111;2'#10'0,1;3'#10'41111111111111111;4'#10'x;5'#10);
    Same('negative order', NewTable('n.csv', 'SELECT b FROM n WHERE b < 5 ORDER BY a'), 'b / 1 / 2 / 3 / 4');
    Same('decimals keep the tolerance', NewTable('n.csv', 'SELECT b FROM n WHERE a + 0.2 = 0.3'), 'b / 3');
  end;
  BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
end;

{ --- numbers, stop ---------------------------------------------------------------------- }

procedure Numbers;
var
  I, K: Integer;
  S: string;
  A: AnsiString;
  D, G: Double;
  F: TFormatSettings;
begin
  F := TFormatSettings.Create;
  F.DecimalSeparator := '.';
  RandSeed := 77;
  for I := 1 to 300000 do
  begin
    S := '';
    for K := 1 to 1 + Random(9) do
      S := S + Char(48 + Random(10));
    if Random(4) > 0 then
    begin
      S := S + '.';
      for K := 1 to 1 + Random(8) do
        S := S + Char(48 + Random(10));
    end;
    if Random(5) = 0 then
      S := '-' + S;
    A := AnsiString(S);
    if ReadPlainNum(PAnsiChar(A), Length(A), D) <> nrNumber then Continue;
    G := StrToFloat(S, F);
    if PInt64(@D)^ <> PInt64(@G)^ then
    begin
      Check('number ' + S, False);
      Exit;
    end;
  end;
  Check('numbers read bit by bit the same', True);
end;

procedure Stop;
var
  R: uAgentSql.TAgentSqlResult;
  H: THandle;
begin
  RandSeed := 4;
  Put('t.csv', RandomFile(20000, #10, False, True));
  Flag := 1;
  R := uAgentSql.AgentToolSql(Dir + 't.csv', 'SELECT COUNT(*) AS n FROM t', '', -1, 200, @Flag);
  Check('stopped before', not R.Ok and (Pos('stopped by the user', R.Text) > 0));
  Flag := 0;
  BlockScanDefaultBytes := 64;
  TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep(60);
      Flag := 1;
    end).Start;
  R := uAgentSql.AgentToolSql(Dir + 't.csv', 'SELECT x.id, SUM(y.valor * x.valor) AS s FROM t x JOIN t y ON x.cidade = y.cidade ' +
    'GROUP BY x.id', '', -1, 200, @Flag, Dir + 't.csv');
  Check('stopped in the middle', not R.Ok and (Pos('stopped by the user', R.Text) > 0), Copy(R.Text, 1, 200));
  Sleep(80);
  Flag := 0;
  BlockScanDefaultBytes := BLOCK_SCAN_BYTES;
  H := CreateFile(PChar(Dir + 't.csv'), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);
  R := uAgentSql.AgentToolSql(Dir + 't.csv', 'SELECT COUNT(*) AS n FROM t', '', -1, 200, @Flag);
  CloseHandle(H);
  Check('locked file is an error', not R.Ok and (Pos('could not read', R.Text) > 0), R.Text);
end;

{ --- bench ------------------------------------------------------------------------------- }

procedure Bench(AMB: Integer; ANewOnly: Boolean);
const
  Q: array[0..2] of string = (
    'SELECT cidade, COUNT(*) AS n, SUM(valor) AS total FROM t GROUP BY cidade ORDER BY total DESC',
    'SELECT COUNT(*) AS n, AVG(valor) AS m FROM t WHERE cidade = ''Recife'' AND valor > 500',
    'SELECT id, valor FROM t ORDER BY valor DESC LIMIT 20');
var
  F: TFileStream;
  B: TBytes;
  I: Integer;
  T: UInt64;
  O, N: string;
  M: TProcessMemoryCounters;
begin
  RandSeed := 1;
  B := Encoded(RandomFile(60000, #10, False, True), 2);
  F := TFileStream.Create(Dir + 't.csv', fmCreate);
  try
    while F.Size < Int64(AMB) * 1048576 do
      F.WriteBuffer(B[0], Length(B));
  finally
    F.Free;
  end;
  for I := 0 to High(Q) do
  begin
    T := GetTickCount64;
    N := NewText(uAgentSql.AgentToolSql(Dir + 't.csv', Q[I], '', 1, 200, @Flag));
    Writeln(Format('new %d ms  %s', [GetTickCount64 - T, Q[I]]));
    if ANewOnly then Continue;
    T := GetTickCount64;
    O := OldText(uOldAgentSql.AgentToolSql(Dir + 't.csv', Q[I], '', 1, 200, @Flag));
    Writeln(Format('old %d ms  same=%s', [GetTickCount64 - T, BoolToStr(O = N, True)]));
  end;
  M.cb := SizeOf(M);
  GetProcessMemoryInfo(GetCurrentProcess, @M, SizeOf(M));
  Writeln('peak MB ', M.PeakWorkingSetSize div 1048576);
end;

function Want(const AGroup: string): Boolean;
begin
  Result := (ParamCount = 0) or SameText(ParamStr(1), AGroup);
end;

var
  SR: TSearchRec;
begin
  Dir := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) + 'ff_sqlblock_' + IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(Dir);
  { the scanner waits with Sleep(1), 15 ms by default: too long for blocks of a few bytes }
  timeBeginPeriod(1);
  try
    try
      if SameText(ParamStr(1), 'bench') then
      begin
        Bench(StrToIntDef(ParamStr(2), 100), ParamStr(3) = 'new');
        Exit;
      end;
      if Want('num') then Numbers;
      if Want('num') then LongNumbers;
      if Want('edge') then Edge;
      if Want('rand') then RandomRuns;
      if Want('join') then Joins;
      if Want('change') then ChangeRuns;
      if Want('limit') then LimitRuns;
      if Want('web') then WebLog;
      if Want('web') then HeaderLine;
      if Want('stop') then Stop;
    except
      on E: Exception do
        Check(E.ClassName + ': ' + E.Message, False);
    end;
  finally
    if FindFirst(Dir + '*', faAnyFile, SR) = 0 then
    begin
      repeat
        if (SR.Attr and faDirectory) = 0 then
          SysUtils.DeleteFile(Dir + SR.Name);
      until FindNext(SR) <> 0;
      SysUtils.FindClose(SR);
    end;
    RemoveDir(ExcludeTrailingPathDelimiter(Dir));
  end;
  Writeln(Format('SqlBlockTest: %d checks, %d failures', [Checks, Failures]));
  if Failures > 0 then Halt(1);
end.
