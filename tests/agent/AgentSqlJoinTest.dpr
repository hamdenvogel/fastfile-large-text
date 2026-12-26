program AgentSqlJoinTest;

{ SQL join of two delimited files: engine, file names, direct SQL and the sql tool of the agent and of the
  diagnosis. The AI is a mock server on this PC. Writes sample files to %TEMP% and removes them at the end.
  "AgentSqlJoinTest bench <MB>" only measures a join against a generated file of that size. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.JSON, Winapi.Windows, Winapi.ActiveX, Winapi.PsAPI,
  IdHTTPServer, IdContext, IdCustomHTTPServer, IdSocketHandle,
  uAgentSql, uAgentLoop, uAgentPatch, uAgentPrefs, uAgentProtocol, uAgentHubModel, uAgentHub, uUserPrefs, uI18n;

type
  TMock = class
    Server: TIdHTTPServer;
    { Replies in order; the last one repeats. }
    Replies: TStringList;
    Prompts: TStringList;
    constructor Create;
    destructor Destroy; override;
    procedure Handle(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
      AResponse: TIdHTTPResponseInfo);
    procedure Expect(const AReplies: array of string);
  end;

  TClient = class(TAgentLoopClient)
    Edits: Integer;
    LastTool: string;
    procedure Status(const AText: string); override;
    procedure QueueEdit(AEdit: TAgentEdit); override;
    procedure RunAfter(AEdit: TAgentEdit); override;
    procedure ToolRan(const ATool, AResult: string); override;
  end;

const
  CUSTOMERS = 'id;nome;cidade'#13#10'1;Ana;Recife'#13#10'2;Bruno;Natal'#13#10'3;Carla;Recife'#13#10 +
    '4;Davi;Olinda'#13#10;
  { other delimiter, zeros on the left, an unknown customer, an empty key and a quoted comma }
  SALES = 'venda,cliente_id,valor,"obs, geral"'#10'10,001,100.50,a'#10'11,1,49.50,"b, c"'#10'12,3,10,'#10 +
    '13,9,7,x'#10'14,,5,y'#10;

var
  Checks, Fails, Flag: Integer;
  Dir: string;
  Mock: TMock;

procedure Check(const Name: string; Value: Boolean);
begin
  Inc(Checks);
  if not Value then
  begin
    Inc(Fails);
    Writeln('FAIL: ', Name);
  end;
end;

procedure CheckInt(const Name: string; Got, Expected: Int64);
begin
  Check(Format('%s: got %d, expected %d', [Name, Got, Expected]), Got = Expected);
end;

procedure CheckText(const Name, Got, Expected: string);
begin
  Check(Name + ': got [' + Got + '], expected [' + Expected + ']', Got = Expected);
end;

procedure PutBytes(const AName: string; const B: TBytes);
var
  F: TFileStream;
begin
  ForceDirectories(ExtractFilePath(Dir + AName));
  F := TFileStream.Create(Dir + AName, fmCreate);
  try
    if Length(B) > 0 then
      F.WriteBuffer(B[0], Length(B));
  finally
    F.Free;
  end;
end;

procedure Put(const AName, AText: string);
begin
  PutBytes(AName, TEncoding.UTF8.GetBytes(AText));
end;

procedure RemoveTree(const ADir: string);
var
  SR: TSearchRec;
begin
  if FindFirst(ADir + '*', faAnyFile, SR) = 0 then
  try
    repeat
      if (SR.Name = '.') or (SR.Name = '..') then Continue;
      if (SR.Attr and faDirectory) <> 0 then
        RemoveTree(ADir + SR.Name + '\')
      else
        System.SysUtils.DeleteFile(ADir + SR.Name);
    until FindNext(SR) <> 0;
  finally
    System.SysUtils.FindClose(SR);
  end;
  RemoveDir(ExcludeTrailingPathDelimiter(ADir));
end;

function Join(const ASql: string; const AFrom: string = 'clientes.csv'; const AJoin: string = 'vendas.csv';
  AMaxRows: Integer = 200): TAgentSqlResult;
begin
  Result := AgentToolSql(Dir + AFrom, ASql, '', -1, AMaxRows, @Flag, Dir + AJoin);
end;

{ The result table with "/" between lines (trailing empty cells lose the last space), or the error line. }
function TableOf(const R: TAgentSqlResult): string;
begin
  if R.Ok then
    Result := StringReplace(R.Table, #13#10, ' / ', [rfReplaceAll])
  else
    Result := Copy(R.Text, 1, Pos(#13, R.Text + #13) - 1);
end;

procedure CheckError(const Name, ASql, AExpected: string);
var
  R: TAgentSqlResult;
begin
  R := Join(ASql);
  Check(Name + ': ' + TableOf(R), not R.Ok and (Pos(AExpected, R.Text) > 0));
end;

procedure EngineChecks;
var
  R, S: TAgentSqlResult;
begin
  R := Join('SELECT c.nome, v.valor FROM clientes c JOIN vendas v ON c.id = v.cliente_id ORDER BY v.venda');
  CheckText('inner join', TableOf(R), 'c.nome | v.valor / Ana | 100.50 / Ana | 49.50 / Carla | 10');
  CheckInt('two sides', Length(R.JoinSides), 2);
  if Length(R.JoinSides) = 2 then
  begin
    CheckText('from name', R.JoinSides[0].Name + '.' + R.JoinSides[0].Key, 'clientes.csv.id');
    CheckText('join name', R.JoinSides[1].Name + '.' + R.JoinSides[1].Key, 'vendas.csv.cliente_id');
    CheckInt('customers read', R.JoinSides[0].Rows, 4);
    CheckInt('customers without sales', R.JoinSides[0].Unmatched, 2);
    CheckInt('sales read', R.JoinSides[1].Rows, 5);
    CheckInt('sales without a customer', R.JoinSides[1].Unmatched, 2);
  end;
  Check('one key repeats on one side only', not R.JoinRepeats);

  S := Join('SELECT c.nome, v.valor FROM clientes c JOIN vendas v ON v.cliente_id = c.id ORDER BY v.venda');
  CheckText('ON in the other order', TableOf(S), TableOf(R));
  S := Join('SELECT c.nome, v.valor FROM vendas v INNER JOIN clientes c ON (c.id = v.cliente_id) ORDER BY v.venda',
    'vendas.csv', 'clientes.csv');
  CheckText('files in the other order', TableOf(S), TableOf(R));
  S := Join('SELECT clientes.nome, vendas.csv.valor FROM clientes JOIN vendas ON clientes.id = vendas.cliente_id ' +
    'ORDER BY venda');
  Check('file names as prefix', S.Ok and (Pos('Ana | 100.50', S.Table) > 0));
  S := Join('SELECT nome, valor FROM clientes JOIN vendas ON id = cliente_id ORDER BY venda');
  Check('no prefix needed', S.Ok and (S.TotalRows = 3));

  R := Join('SELECT c.nome, SUM(v.valor) AS total, COUNT(*) AS n FROM clientes c JOIN vendas v ' +
    'ON c.id = v.cliente_id GROUP BY c.nome HAVING total > 5 ORDER BY total DESC');
  CheckText('group by', TableOf(R), 'c.nome | total | n / Ana | 150 | 2 / Carla | 10 | 1');

  R := Join('SELECT c.nome, v.valor, v.line_no FROM clientes c LEFT JOIN vendas v ON c.id = v.cliente_id ' +
    'ORDER BY c.id, v.venda');
  CheckText('left join', TableOf(R), 'c.nome | v.valor | v.line_no / Ana | 100.50 | 2 / Ana | 49.50 | 3 / ' +
    'Bruno |  |  / Carla | 10 | 4 / Davi |  |');
  R := Join('SELECT nome FROM clientes c LEFT OUTER JOIN vendas v ON c.id = v.cliente_id ' +
    'WHERE v.cliente_id IS NULL ORDER BY nome');
  CheckText('customers without sales', TableOf(R), 'nome / Bruno / Davi');
  Check('line numbers of the FROM file', Pos(#10'line_numbers=3,5'#13, R.Text) > 0);
  CheckInt('rows of the where', R.MatchedRows, 2);

  R := Join('SELECT nome FROM clientes c LEFT JOIN vendas v ON c.id = v.cliente_id');
  Check('each line listed once', Pos(#10'line_numbers=2,3,4,5'#13, R.Text) > 0);

  R := Join('SELECT v."obs, geral", v.c1 FROM clientes c JOIN vendas v ON c.id = v.cliente_id WHERE v.venda = 11');
  CheckText('quoted name after the prefix', TableOf(R), 'v."obs, geral" | v.c1 / b, c | 11');
  R := Join('SELECT v.* FROM clientes c JOIN vendas v ON c.id = v.cliente_id WHERE v.venda = 12');
  CheckText('columns of one file', TableOf(R), 'venda | cliente_id | valor | obs, geral / 12 | 3 | 10 |');
  R := Join('SELECT * FROM clientes c JOIN vendas v ON c.id = v.cliente_id WHERE v.venda = 12');
  CheckText('columns of both', TableOf(R),
    'id | nome | cidade | venda | cliente_id | valor | obs, geral / 3 | Carla | Recife | 12 | 3 | 10 |');
  R := Join('SELECT v.line, c.line FROM clientes c JOIN vendas v ON c.id = v.cliente_id WHERE v.venda = 12');
  CheckText('whole lines', TableOf(R), 'v.line | c.line / 12,3,10, | 3;Carla;Recife');
  R := Join('SELECT DISTINCT cidade FROM clientes c JOIN vendas v ON c.id = v.cliente_id');
  CheckText('distinct', TableOf(R), 'cidade / Recife');

  R := Join('SELECT venda FROM clientes c JOIN vendas v ON c.id = v.cliente_id ORDER BY venda', 'clientes.csv',
    'vendas.csv', 2);
  Check('preview is capped, total is not', (R.ShownRows = 2) and (R.TotalRows = 3));
  R := Join('SELECT venda FROM clientes c JOIN vendas v ON c.id = v.cliente_id ORDER BY venda LIMIT 1 OFFSET 1');
  CheckText('limit and offset', TableOf(R), 'venda / 11');
end;

procedure KeyChecks;
var
  R: TAgentSqlResult;
begin
  { Codes that read as the same number are not the same key. }
  Put('hosts.csv', 'ip,nome'#10'10.0.0.1,a'#10'1E3,b'#10'12345678901234567890,c'#10'  Xy ,d'#10);
  Put('hits.csv', 'ip,n'#10'100.0.1,1'#10'1000,2'#10'12345678901234567891,3'#10'xY,4'#10'10.0.0.1,5'#10);
  R := Join('SELECT h.nome, x.n FROM hosts h JOIN hits x USING (ip) ORDER BY x.n', 'hosts.csv', 'hits.csv');
  CheckText('keys are text', TableOf(R), 'h.nome | x.n / d | 4 / a | 5');
  R := Join('SELECT ip FROM hosts h JOIN hits x USING (ip) WHERE n = 5', 'hosts.csv', 'hits.csv');
  CheckText('the shared key needs no prefix', TableOf(R), 'ip / 10.0.0.1');
  R := Join('SELECT * FROM hosts h JOIN hits x USING (ip) WHERE n = 5', 'hosts.csv', 'hits.csv');
  CheckText('equal names get the file', TableOf(R), 'h.ip | nome | x.ip | n / 10.0.0.1 | a | 10.0.0.1 | 5');

  Put('a.csv', 'k,x'#10'1,p'#10'1,q'#10'2,r'#10);
  Put('b.csv', 'k,x'#10'1,s'#10'1,t'#10'2,u'#10);
  R := Join('SELECT a.x, b.x FROM a JOIN b ON a.k = b.k', 'a.csv', 'b.csv');
  CheckInt('pairs of repeated keys', R.TotalRows, 5);
  Check('repeated keys are told', R.JoinRepeats and (Pos('rows multiply', R.Text) > 0));
  CheckText('pairs keep the file order', TableOf(R),
    'a.x | b.x / p | s / p | t / q | s / q | t / r | u');
  R := Join('SELECT x FROM a JOIN b ON a.k = b.k', 'a.csv', 'b.csv');
  Check('a name of both files needs the prefix', not R.Ok and (Pos('exists in both files', R.Text) > 0) and
    (Pos('a.x or b.x', R.Text) > 0));
  R := Join('SELECT p.x, q.x FROM a p JOIN a q ON p.k = q.k WHERE p.line_no < q.line_no', 'a.csv', 'a.csv');
  CheckText('a file with itself', TableOf(R), 'p.x | q.x / p | q');
  R := Join('SELECT COUNT(*) FROM a JOIN a ON a.k = a.k', 'a.csv', 'a.csv');
  Check('the same name twice needs aliases', not R.Ok and (Pos('alias', R.Text) > 0));

  { UTF-16 with BOM and accents on one side, UTF-8 on the other }
  PutBytes('u16.csv', TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(
    'C'#$00F3'digo;Descri'#$00E7#$00E3'o'#13#10#$00C1'1;L'#$00E1'pis'#13#10));
  Put('u8.csv', 'codigo,qtd'#10#$00E1'1,7'#10);
  R := Join('SELECT u.descricao, q.qtd FROM u16 u JOIN u8 q ON u.codigo = q.codigo', 'u16.csv', 'u8.csv');
  CheckText('two encodings', TableOf(R), 'u.descricao | q.qtd / L'#$00E1'pis | 7');

  Put('none.csv', 'cliente_id,z'#10'77,1'#10);
  R := Join('SELECT c.nome FROM clientes c JOIN none n ON c.id = n.cliente_id', 'clientes.csv', 'none.csv');
  Check('no key in common is told', R.Ok and (R.TotalRows = 0) and (Pos('no key was found', R.Text) > 0));
  R := Join('SELECT COUNT(*) AS n FROM clientes c JOIN none n ON c.id = n.cliente_id', 'clientes.csv', 'none.csv');
  CheckText('count of nothing', TableOf(R), 'n / 0');
  Put('empty.csv', '');
  R := Join('SELECT c.nome FROM clientes c JOIN empty e ON c.id = e.id', 'clientes.csv', 'empty.csv');
  Check('empty file is an error, not a result', not R.Ok);
end;

procedure ErrorChecks;
const
  F = 'SELECT c.nome FROM clientes c ';
var
  R: TAgentSqlResult;
  H: THandle;
  Err: string;
begin
  CheckError('right join', F + 'RIGHT JOIN vendas v ON c.id = v.cliente_id', 'use LEFT JOIN');
  CheckError('full join', F + 'FULL JOIN vendas v ON c.id = v.cliente_id', 'simple join of two files');
  CheckError('cross join', F + 'CROSS JOIN vendas v', 'simple join of two files');
  CheckError('comma join', F + ', vendas v WHERE c.id = v.cliente_id', 'simple join of two files');
  CheckError('three files', F + 'JOIN vendas v ON c.id = v.cliente_id JOIN x ON x.a = c.id', 'only two files');
  CheckError('two keys', F + 'JOIN vendas v ON c.id = v.cliente_id AND c.nome = v.venda', 'in WHERE');
  CheckError('not an equality', F + 'JOIN vendas v ON c.id > v.cliente_id', 'one equality');
  CheckError('function in ON', F + 'JOIN vendas v ON TRIM(c.id) = v.cliente_id', 'one column of each file');
  CheckError('no ON', F + 'JOIN vendas v', 'ON expected');
  CheckError('subquery', F + 'JOIN (SELECT * FROM vendas) v ON c.id = v.cliente_id', 'subqueries');
  CheckError('unknown key', F + 'JOIN vendas v ON c.id = v.nada', 'join key');
  CheckError('both keys of one file', F + 'JOIN vendas v ON c.id = c.nome', 'join key');
  CheckError('unknown column', 'SELECT v.nada FROM clientes c JOIN vendas v ON c.id = v.cliente_id',
    'vendas.csv does not have it');
  Check('changes take one file', not AgentSqlParses(
    'UPDATE clientes SET nome = 1 FROM vendas WHERE 1 = 1', Err));
  Check('delete with join', not AgentSqlParses(
    'DELETE FROM clientes JOIN vendas ON id = cliente_id', Err));

  R := AgentToolSql(Dir + 'clientes.csv', 'SELECT * FROM clientes c JOIN vendas v ON c.id = v.cliente_id', '', -1,
    10, @Flag);
  Check('no path for the joined file', not R.Ok and (Pos('after JOIN was not found', R.Text) > 0));

  { Locked by another program: an error, never "no match". }
  H := CreateFile(PChar(Dir + 'vendas.csv'), GENERIC_READ, 0, nil, OPEN_EXISTING, 0, 0);
  try
    R := Join('SELECT * FROM clientes c LEFT JOIN vendas v ON c.id = v.cliente_id');
    Check('locked file', not R.Ok);
  finally
    CloseHandle(H);
  end;

  Flag := 1;
  R := Join('SELECT * FROM clientes c JOIN vendas v ON c.id = v.cliente_id');
  Check('stopped', not R.Ok and (Pos('stopped by the user', R.Text) > 0));
  Flag := 0;

  R := Join('SELECT c.nome FROM clientes c WHERE c.id = 2');
  CheckText('one file still works', TableOf(R), 'c.nome / Bruno');
  CheckInt('no sides without a join', Length(R.JoinSides), 0);
  R := Join('SELECT c.* FROM clientes c WHERE c.id = 2');
  CheckText('alias.* with one file', TableOf(R), 'id | nome | cidade / 2 | Bruno | Natal');
end;

procedure PathChecks;
var
  L: TStringList;
  P, J, E: string;

  function Paths(const ASql: string; const AStart: string = ''): Boolean;
  begin
    P := AStart;
    Result := AgentSqlPaths(ASql, L, P, J, E);
  end;

begin
  L := TStringList.Create;
  try
    L.Add(Dir + 'clientes.csv');
    L.Add(Dir + 'vendas.csv');
    Check('by name', Paths('SELECT * FROM clientes c JOIN vendas.csv v ON c.id = v.x') and
      (P = L[0]) and (J = L[1]));
    Check('the sent path is not trusted over FROM',
      Paths('SELECT * FROM clientes c JOIN vendas v ON c.id = v.x', L[1]) and (P = L[0]) and (J = L[1]));
    Check('full path', Paths('SELECT * FROM "' + L[1] + '" v JOIN "' + L[0] + '" c ON c.id = v.x') and
      (P = L[1]) and (J = L[0]));
    Check('not selected', not Paths('SELECT * FROM clientes c JOIN outro o ON c.id = o.x') and
      (Pos('"outro"', E) > 0));
    Check('FROM not selected', not Paths('SELECT * FROM outro o JOIN vendas v ON o.id = v.x', L[0]) and
      (Pos('"outro"', E) > 0));
    Check('a path outside does not match by name',
      not Paths('SELECT * FROM clientes c JOIN "C:\fora\vendas.csv" v ON c.id = v.x'));
    Check('no join leaves the path alone', Paths('SELECT * FROM qualquer', L[1]) and (P = L[1]) and (J = ''));
    Check('invalid sql leaves the path alone', Paths('SELECT FROM', L[1]) and (P = L[1]));
    L.Add(Dir + 'sub\vendas.csv');
    Check('ambiguous', not Paths('SELECT * FROM clientes c JOIN vendas v ON c.id = v.x') and
      (Pos('more than one', E) > 0));
    Check('ambiguous FROM uses the sent path',
      Paths('SELECT * FROM vendas v JOIN clientes c ON c.id = v.x', L[2]) and (P = L[2]) and (J = L[0]));
  finally
    L.Free;
  end;
end;

{ --- agent and diagnosis ------------------------------------------------------------ }

constructor TMock.Create;
begin
  Replies := TStringList.Create;
  Prompts := TStringList.Create;
  Server := TIdHTTPServer.Create(nil);
  Server.OnCommandGet := Handle;
  with Server.Bindings.Add do
  begin
    IP := '127.0.0.1';
    Port := 18439;
  end;
  Server.Active := True;
end;

destructor TMock.Destroy;
begin
  Server.Active := False;
  Server.Free;
  Prompts.Free;
  Replies.Free;
  inherited;
end;

procedure TMock.Expect(const AReplies: array of string);
var
  S: string;
begin
  Prompts.Clear;
  Replies.Clear;
  for S in AReplies do
    Replies.Add(S);
end;

procedure TMock.Handle(AContext: TIdContext; ARequest: TIdHTTPRequestInfo;
  AResponse: TIdHTTPResponseInfo);
var
  Reader: TStreamReader;
  J: TJSONObject;
  A: string;
begin
  Reader := TStreamReader.Create(ARequest.PostStream, TEncoding.UTF8);
  try
    J := TJSONObject.ParseJSONValue(Reader.ReadToEnd) as TJSONObject;
    try
      Prompts.Add(J.GetValue<string>('prompt'));
    finally
      J.Free;
    end;
  finally
    Reader.Free;
  end;
  A := '';
  if Replies.Count > 0 then
  begin
    A := Replies[0];
    if Replies.Count > 1 then
      Replies.Delete(0);
  end;
  J := TJSONObject.Create;
  try
    J.AddPair('resposta', A);
    AResponse.ContentType := 'application/json';
    AResponse.CharSet := 'utf-8';
    AResponse.ContentText := J.ToJSON;
  finally
    J.Free;
  end;
end;

procedure TClient.Status(const AText: string);
begin
end;

procedure TClient.QueueEdit(AEdit: TAgentEdit);
begin
  Inc(Edits);
  AEdit.Free;
end;

procedure TClient.RunAfter(AEdit: TAgentEdit);
begin
  AEdit.Free;
end;

procedure TClient.ToolRan(const ATool, AResult: string);
begin
  LastTool := AResult;
end;

procedure AgentChecks;
const
  SQL = 'SELECT c.nome, SUM(v.valor) AS total FROM clientes c JOIN vendas v ON c.id = v.cliente_id ' +
    'GROUP BY c.nome ORDER BY total DESC';
var
  L: TStringList;
  C: TClient;
  Answer, Revised, Err: string;

  procedure Ask(const ARequest: string);
  begin
    AgentExecute(ARequest, L, DefaultAgentPrefs, C, Answer, Revised, Err);
  end;

begin
  L := TStringList.Create;
  C := TClient.Create;
  try
    C.CancelPtr := @Flag;
    L.Add(Dir + 'vendas.csv');
    L.Add(Dir + 'clientes.csv');

    Mock.Expect(['']);
    Ask(SQL);
    CheckInt('typed SQL does not call the AI', Mock.Prompts.Count, 0);
    Check('result in the answer', Pos('Ana | 150', Answer) > 0);
    Check('files and keys in the answer', Pos(Format(TrText('Agent.SqlJoin'),
      ['clientes.csv', 'id', 'vendas.csv', 'cliente_id']), Answer) > 0);
    Check('rows of each file', (Pos(Format(TrText('Agent.SqlJoinSide'), ['clientes.csv', 4, 2]), Answer) > 0) and
      (Pos(Format(TrText('Agent.SqlJoinSide'), ['vendas.csv', 5, 2]), Answer) > 0));
    Check('told as a preview', Pos(TrText('Agent.SqlJoinPreview'), Answer) > 0);
    Check('no repeat note', Pos(TrText('Agent.SqlJoinRepeat'), Answer) = 0);
    CheckInt('nothing proposed', C.Edits, 0);

    { The tool, with the path of the wrong file: the names in the statement decide. }
    Mock.Expect(['{"tool":"sql","path":"vendas.csv","sql":"' + SQL + '"}',
      '{"answer":"Ana leads.","prompt":"p","tool":""}']);
    Ask('total per customer');
    CheckText('no error', Err, '');
    Check('tool result', Pos('Ana | 150', C.LastTool) > 0);
    Check('answer and table', (Pos('Ana leads.', Answer) = 1) and (Pos('Ana | 150', Answer) > 0));
    Check('the prompt teaches the join', (Mock.Prompts.Count > 0) and
      (Pos('Simple join of two selected files', Mock.Prompts[0]) > 0));

    { A file that is not selected never gets read. }
    L.Delete(1);
    Mock.Expect(['{"answer":"clientes.csv is not selected.","prompt":"p","tool":""}']);
    Ask(SQL);
    Check('the AI explains the missing file', (Mock.Prompts.Count = 1) and
      (Pos('file "clientes" in the join is not one of the selected files', Mock.Prompts[0]) > 0));
    Check('no table', Pos('Ana | 150', Answer) = 0);
    Mock.Expect(['{"tool":"sql","path":"vendas.csv","sql":"' + SQL + '"}',
      '{"answer":"clientes.csv is not selected.","prompt":"p","tool":""}']);
    Ask('total per customer');
    Check('tool refuses it', Pos('error=file "clientes"', C.LastTool) = 1);
  finally
    C.Free;
    L.Free;
  end;
end;

procedure DiagnosisChecks;
var
  Roots: TStringList;
  Rep: THubReport;
  Opt: THubRunOptions;
  I: Integer;
  Seen: Boolean;
begin
  Roots := TStringList.Create;
  Rep := THubReport.Create;
  try
    Roots.Add(Dir + 'clientes.csv');
    Roots.Add(Dir + 'vendas.csv');
    Opt := DefaultHubRunOptions;
    Opt.Prefs := DefaultAgentPrefs;
    Opt.Request := 'customers without sales';
    Mock.Expect(['{"objective":"o","tasks":[{"agent":"sql","focus":"f"}]}',
      '{"tool":"sql","path":"' + StringReplace(Dir, '\', '\\', [rfReplaceAll]) + 'clientes.csv","sql":"SELECT ' +
      'c.nome FROM clientes c LEFT JOIN vendas v ON c.id = v.cliente_id WHERE v.cliente_id IS NULL"}',
      '{"summary":"s","confidence":0.9,"findings":[],"executiveSummary":"e"}']);
    AgentHubRun(Roots, Opt, @Flag, nil, Rep);
    Seen := False;
    for I := 0 to Mock.Prompts.Count - 1 do
      if (Pos('Bruno', Mock.Prompts[I]) > 0) and (Pos('rows_without_match=2', Mock.Prompts[I]) > 0) then
        Seen := True;
    Check('the SQL specialist can join', Seen);
  finally
    Rep.Free;
    Roots.Free;
  end;
end;

procedure UnchangedChecks;

  function Same(const AName, AText: string): Boolean;
  var
    S: TStringStream;
  begin
    S := TStringStream.Create('', TEncoding.UTF8);
    try
      S.LoadFromFile(Dir + AName);
      Result := S.DataString = AText;
    finally
      S.Free;
    end;
  end;

begin
  Check('the files did not change', Same('clientes.csv', CUSTOMERS) and Same('vendas.csv', SALES));
end;

{ --- bench -------------------------------------------------------------------------- }

procedure Bench(AMegabytes: Integer);
var
  F: TFileStream;
  B: TBytes;
  S: TStringBuilder;
  I, N: Integer;
  T: UInt64;
  R: TAgentSqlResult;
  M: TProcessMemoryCounters;
begin
  S := TStringBuilder.Create;
  try
    S.Append('id;nome;cidade'#10);
    for I := 1 to 200000 do
      S.Append(I).Append(';Cliente ').Append(I).Append(';Cidade ').Append(I mod 500).Append(#10);
    Put('bc.csv', S.ToString);
    F := TFileStream.Create(Dir + 'bv.csv', fmCreate);
    try
      N := 0;
      S.Clear;
      S.Append('venda;cliente_id;valor;obs'#10);
      while F.Size < Int64(AMegabytes) * 1024 * 1024 do
      begin
        for I := 1 to 50000 do
        begin
          Inc(N);
          S.Append(N).Append(';').Append(N mod 210000).Append(';').Append(N mod 1000).Append(',50;texto livre'#10);
        end;
        B := TEncoding.ASCII.GetBytes(S.ToString);
        F.WriteBuffer(B[0], Length(B));
        S.Clear;
      end;
    finally
      F.Free;
    end;
  finally
    S.Free;
  end;
  T := GetTickCount64;
  R := Join('SELECT c.cidade, SUM(v.valor) AS total FROM bc c JOIN bv v ON c.id = v.cliente_id GROUP BY c.cidade ' +
    'ORDER BY total DESC LIMIT 5', 'bc.csv', 'bv.csv');
  T := GetTickCount64 - T;
  M.cb := SizeOf(M);
  GetProcessMemoryInfo(GetCurrentProcess, @M, SizeOf(M));
  Writeln(Format('bench: %d MB, %d sales, ok=%s, %d ms, peak memory %d MB', [AMegabytes, N, BoolToStr(R.Ok, True), T,
    M.PeakWorkingSetSize div (1024 * 1024)]));
end;

var
  V: TUserPrefValues;
begin
  CoInitialize(nil);
  Dir := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) +
    'ff_sqljoin_' + IntToStr(GetCurrentProcessId) + '\';
  ForceDirectories(Dir);
  try
    try
      if ParamStr(1) = 'bench' then
      begin
        Bench(StrToIntDef(ParamStr(2), 100));
        Exit;
      end;
      Put('clientes.csv', CUSTOMERS);
      Put('vendas.csv', SALES);
      Put('sub\vendas.csv', SALES);
      EngineChecks;
      KeyChecks;
      ErrorChecks;
      PathChecks;
      Mock := TMock.Create;
      try
        V := GetUserPrefValues;
        V.AiServerUrl := 'http://127.0.0.1:18439/x';
        V.AiServerModel := '';
        SetUserPrefValues(V);
        AgentChecks;
        DiagnosisChecks;
      finally
        Mock.Free;
      end;
      UnchangedChecks;
    except
      on E: Exception do
        Check(E.ClassName + ': ' + E.Message, False);
    end;
  finally
    RemoveTree(Dir);
    CoUninitialize;
  end;
  Writeln(Format('AgentSqlJoinTest: %d checks, %d failures', [Checks, Fails]));
  if Fails > 0 then Halt(1);
end.
