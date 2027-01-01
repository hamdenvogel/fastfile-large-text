unit uFastMergeLog;

{ Registro das operacoes do FastMerge: hora, operacao, arquivos, tamanhos, tempo e resultado.
  Nunca o conteudo dos arquivos. O desta sessao fica na memoria; em disco, so' se o usuario pedir.
  Usar na thread da interface. }

interface

type
  TFmLog = class
  public
    class procedure Add(const ALine: string); static;
    class function Text: string; static;
    class procedure Clear; static;
    class function FilePath: string; static;
    class var ToFile: Boolean;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, uFastFilePaths, uAppLog;

const
  cFile = 'FastMerge.log';
  cMaxLines = 2000;
  cMaxBytes = 2 * 1024 * 1024;      { acima disso o arquivo vira .old e comeca outro }

var
  GLines: TStringList;

class function TFmLog.FilePath: string;
begin
  Result := FastFileTempPath(cFile);
end;

class procedure TFmLog.Add(const ALine: string);
var
  L: string;
  H: THandle;
  B: TBytes;
  N: DWORD;
  Size: Int64;
begin
  L := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + '  ' +
    StringReplace(StringReplace(ALine, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
  { O log comum mostra o de todas as telas. }
  TAppLog.Add('FastMerge', ALine);
  while GLines.Count >= cMaxLines do GLines.Delete(0);
  GLines.Add(L);
  if not ToFile then Exit;
  { Um log que nao grava nunca pode atrapalhar a operacao. }
  try
    EnsureFastFileTempDir;
    { Acrescenta de uma vez: duas janelas do programa nao misturam linhas. }
    H := CreateFile(PChar(FilePath), FILE_APPEND_DATA, FILE_SHARE_READ or FILE_SHARE_WRITE or
      FILE_SHARE_DELETE, nil, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if H = INVALID_HANDLE_VALUE then Exit;
    try
      if not GetFileSizeEx(H, Size) then Size := 0;
      B := TEncoding.UTF8.GetBytes(L + #13#10);
      if Size = 0 then B := TEncoding.UTF8.GetPreamble + B;
      WriteFile(H, B[0], Length(B), N, nil);
    finally
      CloseHandle(H);
    end;
    if Size > cMaxBytes then
      MoveFileEx(PChar(FilePath), PChar(FilePath + '.old'), MOVEFILE_REPLACE_EXISTING);
  except
  end;
end;

class function TFmLog.Text: string;
begin
  Result := GLines.Text;
end;

class procedure TFmLog.Clear;
begin
  GLines.Clear;
  System.SysUtils.DeleteFile(FilePath);
  System.SysUtils.DeleteFile(FilePath + '.old');
end;

initialization
  GLines := TStringList.Create;

finalization
  FreeAndNil(GLines);

end.
