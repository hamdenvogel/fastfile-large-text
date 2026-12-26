# Integração do OneDrive no FastFile

**Data:** 25 de dezembro de 2026
**Versão de referência:** FastFile Professional 3.0.5.280
**Natureza:** pesquisa de produto e recorte de demanda. Não é especificação de build.
**Fonte analisada:** `C:\Hamden\Sistemas\Backend\delphi\delphi10_4_2\OneDrive_2024-03-14\Component Demos\OneDrive_demo\OneDrive_demo`
**Relacionados:** `Docs/EVOLUCOES_SUGERIDAS_FASTFILE.md`, `Docs/COMPETITIVE_LANDSCAPE_FASTFILE.md`, `src/ARQUITETURA_TECNICA_FASTFILE.md`

Este documento registra a conversa de 25/12/2026 sobre integrar o OneDrive ao FastFile: o que o demo da Astonsoft entrega, como o FastFile trabalha hoje, o encaixe recomendado, as ideias por prioridade, o que deixar de fora, a configuração obrigatória antes de usar a API e o tratamento de erros e logs para a aplicação não travar.

---

## 1. Premissa: o motor continua local

O FastFile abre, indexa, edita, pesquisa e exporta **caminho Windows**. Agente, diagnóstico, merge e grep exigem arquivo em disco (`FileExists`, `TFileStream`, MMF). Não há cliente de nuvem no produto.

O encaixe certo é tratar o OneDrive como **origem e destino de arquivos locais**. O motor continua lendo disco (índice de linhas + MMF). O demo serve como cliente Microsoft Graph, não como tela para copiar.

Arquivo de vários GB precisa ir para disco. MMF, índice, Tail, grep e o agente não leem um stream HTTP.

Há dois mundos OneDrive no Windows:

| Mundo | O que é | O que o FastFile já faz |
|---|---|---|
| Cliente de sincronização | A nuvem aparece como pasta (`%OneDrive%`, `%OneDriveCommercial%`) | Abre o arquivo se estiver hidratado no disco |
| API Graph | Arquivo só online, outra máquina, SharePoint, “Shared with me” sem sync local | Nada |

A pasta local cobre quem já sincroniza. A API cobre o restante.

---

## 2. O que o demo entrega

Componente comercial **OneDrive Delphi Component** (Astonsoft Ltd. / sync-components.com). Licença: uso nos projetos de quem adquiriu o componente. Contato no README: `support@sync-components.com`.

Na mesma pasta `Component Demos` estão também os demos **Google Drive** e **Dropbox** da mesma empresa, com API parecida (listar, baixar, upload resumable, token).

### 2.1 Arquivos do demo OneDrive

| Arquivo | Papel |
|---|---|
| `OneDrive.pas` | Componente `TOneDrive` (~3 mil linhas). Graph `https://graph.microsoft.com/v1.0` |
| `Main.pas` / `Main.dfm` | Explorador: árvore, upload, download, busca, proxy |
| `SelectFolderDialog.*` | Escolha de pasta remota para mover/copiar |
| `SharingForm.*` | Link de compartilhamento (leitura ou edição) |
| `MessageDialog.*` | Detalhe do item |
| `RefreshToken.ini` | Token, Client ID e proxy em texto puro ao lado do exe |
| `ResumableUploads.ini` | Sessões de upload incompletas |
| `_OneDrive.log` | Log HTTP do Indy |
| `libeay32.dll`, `ssleay32.dll` | OpenSSL 1.0 para o Indy |
| `OneDriveDemo.dproj` | Projeto Win32, Delphi 10.4 |

`{$DEFINE DEMO}` está comentado neste fonte. A trial da Astonsoft exige o IDE Delphi (`DebugHook`) e encerra o processo fora dele. Confirmar licença de redistribuição antes de embutir no FastFile.

### 2.2 API útil para o FastFile

- Login OAuth com `ClientID` + `RefreshToken`; redirect `https://login.microsoftonline.com/common/oauth2/nativeclient`
- Escopos: `Files.ReadWrite` (ou `Files.ReadWrite.AppFolder`) + `offline_access` + `User.Read` + `Sites.ReadWrite.All`
- Listar pasta, “Shared with me” e o drive raiz do SharePoint
- Busca por texto (`FindByText`) e por id (`FindByID`)
- Download para `TStream`, inclusive **por intervalo de bytes** (`RangeStart` / `RangeEnd`) e retomada
- Upload simples (até 4 MB) e **upload/update resumable** em fragmentos (o demo usa 9600 × 1024 bytes)
- Criar pasta, renomear, mover, copiar, apagar
- Link de compartilhamento (`Share`)
- Cota (`GetTotalQuota`, `GetUsedQuota`, `GetRemainingQuota`)
- Proxy HTTP/SOCKS, limite de velocidade, cancelamento, progresso

`TODFileInfo` expõe id, drive id, nome, tamanho, datas, pasta e compartilhado.

### 2.3 O que o demo faz na tela e o FastFile não deve copiar

O `Main.dfm` é um gerenciador de arquivos: conectar, criar pasta, renomear, mover, copiar, apagar, miniatura, Client ID editável, checkbox de pasta do app. No FastFile isso compete com o Explorer e desvia do produto (abrir, buscar, editar e exportar arquivo enorme).

O download do demo grava o arquivo inteiro no caminho escolhido pelo `TSaveDialog` e mostra “Downloaded”. Não abre o arquivo num editor.

---

## 3. Como o FastFile trabalha hoje

- Abertura: `TOpenDialog` → `edtFileName` → `OpenFileStreams`. Política Instant Open / índice em `uFileOpenPolicy.pas`.
- Temporários: `fastfile_temp` via `uFastFilePaths.pas`.
- Export e arquivos gerados: `uExportDialog.pas`, `uExportDoneDlg.pas`.
- Agente e diagnóstico: fontes são arquivos ou pastas locais (`uAgentTools.pas`, `uAgentWorkspace.pas`, `uAgentHubWorkspace.pas`).
- HTTPS atual: WinInet, sem DLL extra de SSL (`uFastFileAIClient.pas` e download de plugins em `MainUnit.pas`).
- Plataforma padrão: Win64.
- UI: textos novos nos 30 idiomas.

O FastFile **já abre** um arquivo que esteja na pasta OneDrive local, desde que o conteúdo esteja no disco. Falta detectar placeholder “somente online”, avisar que a abertura vai hidratar o arquivo inteiro, e oferecer atalhos para essa pasta.

A paisagem competitiva (`Docs/COMPETITIVE_LANDSCAPE_FASTFILE.md`) deixa FTP de fora do checklist de IDE. OneDrive aqui não é FTP de editor genérico: é abrir e devolver log/CSV de produção que já vive na nuvem da empresa.

---

## 4. Encaixe recomendado

Fluxo da API:

1. Conectar na conta Microsoft.
2. Escolher o arquivo remoto.
3. Baixar para cache local (`fastfile_temp` ou `FastFileCloud\OneDrive\...`).
4. Abrir esse caminho com o mesmo `OpenFileStreams` / Instant Open de hoje.
5. Depois de exportar, anonimizar, split ou Aceitar no agente, oferecer **enviar de volta** com `UploadResumable` / `UpdateResumable`.

Fluxo da pasta local (fase 0, sem Graph):

1. Detectar `%OneDrive%` e `%OneDriveCommercial%`.
2. Atalho em Abrir, Recentes, agente e diagnóstico.
3. Se o arquivo for placeholder somente online, avisar que a abertura baixa o arquivo inteiro.

Desenho interno sugerido, se a API entrar: interface `ICloudStore` (conectar, listar, baixar, enviar). OneDrive primeiro. Google Drive e Dropbox depois, na mesma casca, porque os três demos da Astonsoft têm o mesmo formato.

Trabalhar no **cache** e só então enviar o arquivo fechado evita conflito com o cliente de sincronização. Se o usuário abrir o arquivo **dentro** da pasta OneDrive local e o FastFile reescrever com temp + swap, o OneDrive pode ver o arquivo como alterado no meio da operação.

---

## 5. Ideias, da mais útil para a mais ampla

### 5.1 Fase 0 — pasta OneDrive local, sem Graph

Detectar as pastas OneDrive da máquina. Atalhos em Abrir / Recentes / escolher pasta do agente e do diagnóstico. Aviso de arquivo somente online (`FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS` / offline). Pouco código. Cobre quem já sincroniza.

### 5.2 Abrir do OneDrive (primeira entrega de API)

Menu Arquivo → Abrir do OneDrive. Árvore simples, filtro `.log` / `.txt` / `.csv` / `.sql`, tamanho e data. Download com progresso, cancelamento e retomada (o demo já retoma se o arquivo local for menor que o remoto). Depois abre no FastFile como qualquer arquivo local.

Checar espaço em disco (`uDiskSpaceCheck`) e cota antes de baixar dezenas de GB.

### 5.3 Cache com identidade remota

Guardar `driveId`, `itemId`, tamanho, `eTag` / `Modified` e o caminho local. Reabrir o mesmo item sem baixar de novo se nada mudou. No MRU, mostrar “OneDrive · pasta · nome”, não só o temp.

### 5.4 Enviar o resultado

No diálogo de arquivo gerado (`uExportDoneDlg`) e após split / merge / export / anonimizar: “Enviar ao OneDrive”. Sempre resumable acima de 4 MB. Checar `GetRemainingQuota` antes de um upload grande.

### 5.5 Ida e volta com conflito

Se o arquivo aberto veio da nuvem, depois da gravação atômica local perguntar se atualiza o remoto. Se o `Modified` remoto mudou desde o download, avisar e oferecer baixar de novo, salvar como cópia ou sobrescrever. Isso respeita o modelo atual: gravar só depois de revisão. Diagnóstico continua só leitura. Agente continua gravando só após Aceitar; o envio à nuvem é um passo a mais, também confirmado.

### 5.6 Recorte de arquivo enorme (diferencial FastFile)

`Download(..., RangeStart, RangeEnd)` permite baixar só o **final** de um log de 20 GB e abrir em Instant Open / Tail, sem puxar o arquivo inteiro. Também dá para baixar um intervalo de bytes e trabalhar só nesse trecho. O demo baixa o arquivo completo; o FastFile ganharia aqui.

Alinha com a evolução já sugerida de “abrir trecho do arquivo” em `Docs/EVOLUCOES_SUGERIDAS_FASTFILE.md`.

### 5.7 OneDrive como pasta de trabalho do agente e do diagnóstico

Baixar uma pasta (ou os arquivos escolhidos) para o cache e apontar as fontes do agente/hub para esses caminhos locais. Continua tudo em disco; a nuvem só alimenta a lista. Tetos `MaxFiles` / `MaxReadLines` / `MaxSearchHits` permanecem. Nunca mandar o arquivo inteiro à IA.

### 5.8 Compartilhar o export

Depois do upload, `Share` gera o link e copia para a área de transferência. Útil para mandar um CSV anonimizado. Deixar edição no link desligada por padrão.

### 5.9 SharePoint / “Shared with me”

O componente já lista os dois. Faz sentido depois, para log de equipe. A primeira versão pode ficar só no OneDrive pessoal/comercial do usuário.

### 5.10 Mesma casca para Google Drive e Dropbox

Vale depois do OneDrive estável. Não misturar os três na primeira entrega.

---

## 6. O que deixar de fora no começo

- Copiar `Main.pas` / `Main.dfm` (criar pasta, mover, apagar, miniaturas, Client ID na tela).
- Ler GB por HTTP sem gravar em disco.
- Gerenciador de nuvem completo dentro do FastFile.
- Google Drive e Dropbox na mesma entrega do OneDrive.
- SharePoint na primeira versão da API.
- `UseAppFolder = True` como padrão: limita à pasta do app e esconde o OneDrive real do usuário. Serve para um modo mais restrito, não para “abrir o log que já está na nuvem”.

---

## 7. Cuidados técnicos, de segurança e de licença

| Ponto | Por quê importa no FastFile |
|---|---|
| `RefreshToken` em INI ao lado do exe | Token de conta em texto puro. O demo já grava isso em `RefreshToken.ini`. No FastFile: Credential Manager ou DPAPI. Não versionar token. |
| `ClientID` do demo | App de exemplo da Astonsoft. Produção pede registro próprio no Azure / Entra ID. |
| Login com `TWebBrowser` (IE) | Frágil em Windows atual. Melhor navegador do sistema ou WebView2. Redirect `nativeclient` ou localhost. |
| Indy + `libeay32.dll` / `ssleay32.dll` | FastFile já faz HTTPS com WinInet e evita DLL de SSL extra. Avaliar WinInet / WinHTTP / `THTTPClient` antes de puxar OpenSSL 1.0. O download do componente, em RTL ≥ 34, já usa `THTTPClient` para o conteúdo; o restante ainda passa pelo Indy. |
| Projeto demo em Win32 | FastFile padrão é Win64. Compilar e testar o cliente em Win64. |
| `{$DEFINE DEMO}` | Confirmar licença de redistribuição. Trial exige o IDE. |
| Escopo `Files.ReadWrite` + SharePoint | Pedir o mínimo: leitura para abrir; escrita só quando o usuário enviar. |
| TLS | O componente força TLS 1.2 no Indy. Microsoft Graph exige TLS atual; não baixar para TLS 1.0. |
| Log HTTP | `_OneDrive.log` pode gravar cabeçalhos. No FastFile, log de nuvem sem token e sem corpo de arquivo. |
| Arquivo gigante | Upload simples recusa acima de 4 MB. Sempre resumable. Download com retomada. Cancelar no meio não pode deixar o FastFile a achar que o cache está completo. |
| Placeholder local | Abrir arquivo somente online hidrata o arquivo inteiro. Avisar tamanho e espaço. |
| Gravação atômica na pasta sincronizada | Preferir cache + envio explícito. Se o usuário editar o arquivo na pasta OneDrive local, o aviso de arquivo alterado no disco continua valendo. |
| i18n | Todo texto novo de UI nos 30 idiomas, no mesmo trabalho. |
| Textos só para a IA, logs e este `.md` | Sem tradução de UI. |

O `RefreshToken.ini` do demo contém um token de sessão. Não copiar esse arquivo para o repositório do FastFile. Se essa pasta de demos for compartilhada, revogar o token na conta Microsoft.

A prioridade atual do repositório continua sendo arquivos gigantes (`Docs/EVOLUCOES_AI_PENDENTES.md`, G5 em diante). OneDrive rende mais como **abrir e devolver arquivo de produção** e menos como um segundo Explorer dentro do FastFile.

---

## 8. Ordem sugerida

| Ordem | Entrega | Graph? |
|---|---|---|
| 0 | Atalhos da pasta OneDrive local + aviso de arquivo somente online | Não |
| 1 | Conta Microsoft; abrir remoto → cache → Ler | Sim |
| 2 | Cache com identidade remota e MRU | Sim |
| 3 | Enviar export / arquivo gerado, com resumable e cota | Sim |
| 4 | Atualizar o remoto depois de salvar, com detecção de conflito | Sim |
| 5 | Tail / recorte por Range em log gigante | Sim |
| 6 | Fontes do agente e do diagnóstico | Sim |
| 7 | SharePoint, link de compartilhamento | Sim |
| 8 | Google Drive e Dropbox na mesma casca `ICloudStore` | Outros demos |

A fase 0 pode entrar sozinha. As fases 1 a 3 formam o mínimo útil da API: abrir, reconhecer o que já baixou, devolver o resultado.

---

## 9. Configuração e requisitos obrigatórios

A integração tem dois modos. A fase 0 (pasta local) não pede conta de desenvolvedor. A API Graph pede registro no Microsoft Entra ID **antes** do primeiro login.

Não existe **API KEY** neste fluxo. O componente Astonsoft autentica com OAuth 2.0: `ClientID` + login do usuário + `RefreshToken`. Colocar uma “chave de API” no FastFile seria o modelo errado. **Client secret** também fica de fora: aplicativo desktop é cliente público; o segredo não pode ir no `.exe`.

### 9.1 Fase 0 — pasta OneDrive local (sem Graph)

Obrigatório na máquina do usuário:

| Requisito | Detalhe |
|---|---|
| Pasta OneDrive visível | `%OneDrive%` (pessoal) e/ou `%OneDriveCommercial%` (trabalho/escola). Sem o cliente de sincronização, essas variáveis podem estar vazias. |
| Arquivo hidratado **ou** aviso | Placeholder “somente online” precisa baixar o conteúdo antes do MMF. Sem espaço em disco, a abertura falha. |
| Permissão de leitura no caminho | O FastFile abre caminho Windows, como qualquer outro arquivo. |

Não é obrigatório: Azure, Client ID, token, internet no momento da leitura (se o arquivo já estiver no disco).

### 9.2 Quem configura o quê

| Papel | O que faz | Quando |
|---|---|---|
| Quem publica o FastFile | Registra o aplicativo no Entra ID, guarda o Client ID no produto, confirma licença Astonsoft ou reimplementa o Graph | Uma vez, antes de distribuir a API |
| Administrador da empresa (conta trabalho/escola) | Concede consentimento das permissões Graph, libera proxy/firewall | Antes do primeiro login corporativo |
| Usuário do FastFile | Entra com a conta Microsoft, escolhe arquivo, autoriza o app | No primeiro uso da API; depois o refresh token renova a sessão |

O usuário final **não** cola Client ID, secret nem token na tela. O demo mostra o Client ID editável; no FastFile isso fica nas Preferências só em modo de suporte, ou embutido no produto.

### 9.3 Registro do aplicativo (obrigatório para a API)

Portal: [Microsoft Entra admin center](https://entra.microsoft.com/) → Identity → Applications → App registrations → New registration.

1. Nome, por exemplo `FastFile Professional`.
2. Tipos de conta, conforme o público:
   - só contas pessoais Microsoft;
   - só contas de trabalho/escola de um diretório;
   - **qualquer diretório e contas pessoais** — é o que combina com o endpoint `/common/` do componente.
3. Redirect URI: deixar vazio neste passo; configurar na plataforma.
4. Anotar o **Application (client) ID**. Esse valor substitui o Client ID do demo (`02fbd454-7925-4550-9ca6-9ed0923f7a32`), que é o app de exemplo da Astonsoft e **não** deve ir para produção.
5. Anotar o **Directory (tenant) ID** se o app for de um único diretório. Com `/common/`, o tenant do usuário vem no login.

Em **Authentication**:

1. Add a platform → **Mobile and desktop applications**.
2. Redirect URI **igual** ao que o código envia:
   - componente Astonsoft atual: `https://login.microsoftonline.com/common/oauth2/nativeclient` (navegador embutido);
   - se o FastFile passar a usar o navegador do sistema: `http://localhost` (a Microsoft recomenda isso para desktop com system browser).
3. Advanced settings → **Allow public client flows** = **Yes**.
4. Save.

Sem o redirect URI cadastrado, o login falha com erro de `redirect_uri`. Sem public client flows, a troca do código por token falha.

A Microsoft recomenda **PKCE** (`code_challenge` / `code_verifier`, método `S256`) em aplicativo desktop. O `GetTokens` deste `OneDrive.pas` **não** envia PKCE. Se o componente for usado como está, validar se o tenant ainda aceita esse fluxo. Se o cliente Graph for reimplementado, incluir PKCE.

### 9.4 Permissões Graph (obrigatório)

Em **API permissions** → Microsoft Graph → **Delegated** (o usuário entra; o app age em nome dele):

| Permissão | Uso no FastFile | Fase |
|---|---|---|
| `offline_access` | Refresh token; sem isso o usuário loga de novo a cada hora | 1 |
| `User.Read` | Nome e e-mail da conta conectada | 1 |
| `Files.Read` | Listar e baixar o OneDrive do usuário | 1, se a primeira entrega for só abrir |
| `Files.ReadWrite` | Enviar export, atualizar arquivo remoto | 3 em diante |
| `Files.Read.All` / `Files.ReadWrite.All` | “Shared with me” e arquivos de outros | 7, só se essa fase entrar |
| `Sites.Read.All` ou `Sites.ReadWrite.All` | Drive raiz do SharePoint | 7; o componente pede `Sites.ReadWrite.All` mesmo no login simples |

O componente, no login padrão, pede de uma vez:

`Files.ReadWrite offline_access User.Read Sites.ReadWrite.All`

Isso é mais amplo do que “abrir um log”. Pedir o mínimo na primeira entrega e só ampliar quando o envio ou o SharePoint existirem. Em conta corporativa, `Files.ReadWrite` e SharePoint costumam exigir **consentimento do administrador**. Sem esse consentimento o login volta `access_denied` ou 403.

`UseAppFolder` troca o escopo para `Files.ReadWrite.AppFolder`. Aí o app só vê a pasta do aplicativo, não o OneDrive inteiro. Não serve para abrir o log que o usuário já guarda na nuvem.

Não usar permissão **Application** (app-only, sem usuário). O FastFile é desktop interativo.

### 9.5 O que gravar no FastFile (e o que nunca gravar)

| Item | Onde | Segredo? |
|---|---|---|
| Client ID | Constante do produto ou Preferências de suporte | Não é senha; mesmo assim não usar o ID do demo |
| Tenant | `/common/` ou tenant fixo, conforme o registro | Não |
| Redirect URI | Constante, igual ao Entra ID | Não |
| Refresh token | Credential Manager ou DPAPI, por usuário Windows | **Sim** |
| Access token | Só em memória; dura cerca de 1 hora (`expires_in` = 3600) | **Sim** |
| Código de autorização | Só na troca imediata por token | **Sim** |
| Client secret | Não usar | — |
| Proxy (servidor, porta, usuário) | Preferências | Senha do proxy: DPAPI |
| Pasta de cache | `fastfile_temp` ou `FastFileCloud\OneDrive\` | Não; o conteúdo do arquivo de produção, sim |

O demo grava `RefreshToken`, `ClientID` e proxy em `RefreshToken.ini` ao lado do exe, em texto puro. O `_OneDrive.log` do demo registra o POST do token, o `access_token` e o `refresh_token` no corpo da resposta. Isso **não** pode ser o modelo do FastFile.

Botões obrigatórios na UI: Conectar, Desconectar (apaga o refresh token local) e estado “conectado como …”. Sem Client ID válido, o menu Abrir do OneDrive fica desligado e explica o que falta.

### 9.6 Requisitos da máquina e da rede

Obrigatório para a API:

- Windows com o FastFile **Win64**.
- Internet HTTPS para `login.microsoftonline.com` e `graph.microsoft.com`. O download do conteúdo redireciona para hosts da Microsoft (SharePoint / OneDrive); firewall corporativo precisa permitir esses destinos, não só o Graph.
- TLS 1.2 ou superior. O componente já força TLS 1.2 no Indy.
- Relógio do Windows correto (token e certificado).
- Espaço em disco para o arquivo baixado **e** para o índice / temporários do FastFile (`uDiskSpaceCheck`).
- Cota OneDrive livre antes de enviar (`GetRemainingQuota`). Graph devolve **507** se o `fileSize` do upload passa da cota.
- Proxy, se a empresa exigir: o componente aceita HTTP, SOCKS4 e SOCKS5. Sem proxy configurado, o login parece “sem internet”.
- Navegador para o login: o demo usa `TWebBrowser` (IE). Em Windows atual isso falha ou abre tela em branco. Requisito prático: WebView2 ou navegador do sistema.

Se o componente Astonsoft for embutido como está:

- Licença de redistribuição confirmada (`{$DEFINE DEMO}` exige o IDE).
- `libeay32.dll` e `ssleay32.dll` ao lado do exe, nas duas plataformas, **ou** troca do HTTP para WinInet/WinHTTP como o restante do FastFile.
- Compilar e testar o cliente em Win64.

Checklist antes do primeiro teste real:

1. App registrado, public client = Yes, redirect URI igual ao código.
2. Permissões delegadas adicionadas; admin consent se for tenant corporativo.
3. Client ID do FastFile no código; Client ID do demo fora.
4. Token só em DPAPI / Credential Manager.
5. Log sem `Authorization`, sem `code=`, sem `access_token`, sem `refresh_token`.
6. Download e upload em thread, com Cancelar.
7. Arquivo de teste pequeno e um arquivo maior que 4 MB (força resumable).
8. Conta pessoal **e**, se for o público, uma conta trabalho com e sem consentimento.

---

## 10. Erros, logs e handle seguro

A regra: falha de OneDrive **não derruba** o FastFile, **não trava** a janela e **não corrompe** o arquivo local nem o cache. O motor de leitura/edição continua igual; a nuvem é uma operação a mais, cancelável.

### 10.1 O que o demo faz hoje (não copiar)

- `ConnectBtnClick` captura a exceção, muda o rótulo para `Not connected` e **relança** (`raise`). Qualquer falha de login sobe para a VCL.
- Os outros botões (download, upload, apagar) **não** têm `try/except`. A exceção do componente aparece como diálogo cru ou derruba o fluxo.
- Login, listagem e transferência rodam na **thread da UI**, com `Application.ProcessMessages`. Download de vários GB congela a janela.
- Timeout do componente: conexão 60 s, leitura 180 s. Sem thread, a UI fica presa até estourar.
- Cancelar vira `Exception.Create('Cancelled')`.
- Fechar o navegador de login vira `Exception.Create('Authorization failed')`.
- 401/403: o componente zera o access token e **tenta uma vez**. Se o refresh também falhar, a exceção sobe.
- Refresh com HTTP 4xx: o `GetTokens` engole o erro e cai no login interativo, sem dizer que a sessão expirou.
- Log Indy (`LogFileName := '_OneDrive.log'`) grava cabeçalhos e corpos, inclusive tokens.
- Mensagens do componente em inglês fixo: `empty name`, `invalid characters`, `Can not directly upload files larger than 4 Mb`, `Fragment size MUST be a multiple of 320 KiB`.

O FastFile já tem guarda global (`uFastFileAppGuard`: log + MessageBox, sem reentrância) e log assíncrono (`LogAsync` em `ThreadFileLog.pas`, arquivo de runtime em `fastfile_temp`). A nuvem deve **tratar o erro na origem** e só deixar a guarda global como rede de segurança.

### 10.2 Handle obrigatório na implementação

Toda chamada Graph (conectar, listar, baixar, enviar, cota) segue o mesmo contrato:

1. Rodar em **thread de trabalho**, nunca no clique da UI. Overlay no estilo `uSmoothLoading`, com progresso e **Cancelar**.
2. Envolver a chamada em `try/except`. Capturar `Exception`. Não relançar para a UI.
3. Devolver um resultado tipado, por exemplo: `ok`, `cancelled`, `auth`, `network`, `http`, `disk`, `quota`, `conflict`, `config`. A UI mostra texto traduzido; o log guarda o código.
4. No `finally`: soltar stream, reabilitar botões, fechar overlay, marcar cache incompleto se o download não terminou.
5. Timeout explícito. Estouro de tempo = erro de rede, UI livre, opção Tentar de novo.
6. Um único trabalho de nuvem por vez, ou fila. Dois downloads no mesmo cache corrompem o arquivo.
7. Token refresh no máximo **uma** vez por operação. Segunda 401 = pedir login de novo, sem loop.
8. 429 e 503: esperar o `Retry-After` (segundos). Sem o cabeçalho, espera crescente (por exemplo 2, 4, 8… até um teto). No máximo poucas tentativas. Retry agressivo piora o bloqueio.
9. 5xx no meio do upload resumable: repetir **o mesmo fragmento**, não recomeçar o arquivo se a sessão ainda vale.
10. Cancelar: sinalizar a thread, desconectar HTTP, apagar ou marcar o parcial, **não** abrir o arquivo no FastFile.
11. Exceção na thread volta para a UI por `Synchronize` / mensagem Windows, no mesmo padrão das outras operações pesadas. Nada de `ShowMessage` dentro da thread.
12. Texto de UI nos 30 idiomas. Log e código interno podem ficar em inglês.

Contrato sugerido (nomes ilustrativos):

```pascal
TCloudStatus = (csOk, csCancelled, csAuth, csNetwork, csHttp, csDisk,
  csQuota, csConflict, csConfig, csUnknown);

TCloudResult = record
  Status: TCloudStatus;
  HttpCode: Integer;
  GraphCode: string;   { error.code do JSON, ex.: itemNotFound }
  UserMessageKey: string;
  LogDetail: string;   { sem token }
end;
```

A UI nunca mostra `E.Message` cru do Indy ou do Graph. Mostra a chave traduzida. O detalhe técnico vai para o log.

### 10.3 Mapa de erros

| Situação | HTTP / origem | O que o FastFile faz | O que o usuário vê |
|---|---|---|---|
| Sem Client ID / app mal registrado | config local; `unauthorized_client`, redirect mismatch | Não abre o login; aponta Preferências / suporte | Integração OneDrive não está configurada |
| Usuário fechou o login | `Authorization failed` | `csAuth`; permanece desconectado | Login cancelado |
| Consentimento recusado ou admin não autorizou | `access_denied`, 403 | `csAuth`; não insiste | A conta não autorizou o FastFile. Peça ao administrador se for conta da empresa |
| Sessão expirada / refresh inválido | 401; refresh 4xx | Uma renovação; se falhar, pede login | Entre de novo na conta Microsoft |
| Sem permissão no item | 403 | `csAuth` | Sem permissão para este arquivo ou pasta |
| Item apagado ou id antigo no cache | 404 `itemNotFound` | Invalida o cache; oferece listar de novo | O arquivo não está mais no OneDrive |
| Nome já existe | 409 | `csConflict`; perguntar substituir, novo nome ou cancelar | Já existe um arquivo com esse nome |
| Nome inválido | `CheckName` do componente | Validar **antes** de enviar | Nome vazio ou com caractere não permitido |
| Arquivo > 4 MB no upload simples | exceção do componente | Sempre usar resumable acima de 4 MB | (não deve aparecer) |
| Fragmento fora da regra | tamanho não múltiplo de 320 KiB, ou > 60 MB | Usar 320 KiB × N; demo usa 9600 KiB | (erro interno; log) |
| Cota estourada | 507 | `csQuota`; não inicia upload | Espaço insuficiente no OneDrive |
| Disco local cheio | `uDiskSpaceCheck`, I/O | `csDisk`; não começa o download | Espaço insuficiente neste computador |
| Rede caiu / DNS / timeout | WinInet/Indy, 12002, 12007… | `csNetwork`; cache incompleto | Sem conexão. Tentar de novo |
| TLS / certificado | 12037, 12038, 12045, 12169 | Igual à IA: validar certificado; ignorar CN só com opção explícita | Falha de certificado seguro |
| Proxy | 407, timeout | Pedir proxy nas Preferências | O proxy recusou ou não respondeu |
| Throttling | 429, 503 + `Retry-After` | Esperar e repetir com teto | OneDrive pediu para aguardar. Tentando de novo… |
| Serviço instável | 500, 502, 504 | Retry limitado no mesmo fragmento | OneDrive indisponível no momento |
| Cancelar | flag do usuário | `csCancelled`; UI livre | Transferência cancelada |
| JSON inesperado | parse | `csUnknown`; não segue com token vazio | Resposta inválida do OneDrive |
| DLL OpenSSL ausente | Indy SSL | `csConfig` | Componente de conexão segura ausente |
| Trial Astonsoft fora do IDE | `Halt(1)` | Não distribuir build trial | (a aplicação nem deveria chegar aqui) |
| Arquivo local mudou no disco | aviso já existente | Manter o fluxo atual | Arquivo alterado no disco |
| Remoto mudou desde o download | `Modified` / eTag | `csConflict` | O arquivo na nuvem mudou. Baixar de novo, salvar cópia ou sobrescrever |

Códigos Graph vêm no JSON `error.code` / `error.message`. Usar `code` para decidir; `message` só no log, nunca como único texto da UI.

### 10.4 Download e upload sem deixar lixo

Download:

1. Checar espaço para o tamanho remoto + margem.
2. Gravar em arquivo parcial (`*.ffdl`), nunca direto no nome final do cache.
3. Só renomear para o nome final quando o tamanho bater com o remoto (ou com o intervalo pedido).
4. Falha ou cancelamento: apagar o parcial **ou** guardar para retomada, com flag “incompleto”.
5. MRU e `OpenFileStreams` só depois do passo 3.
6. Retomada: o demo já baixa a partir de `DStream.Position` se o arquivo local for menor. Conferir tamanho e id remoto antes de acrescentar bytes.

Upload:

1. Arquivo local fechado (gravação atômica já concluída).
2. Cota e espaço remoto.
3. Abaixo de 4 MB pode ser upload simples; acima, **sempre** resumable.
4. Fragmento múltiplo de 320 KiB e no máximo 60 MB. Sessão expira se ficar parada; cada fragmento renova o prazo.
5. Guardar a URL da sessão em arquivo protegido, não em INI ao lado do exe com o token.
6. Falha no meio: oferecer retomar; não apagar o arquivo local.
7. Sucesso: atualizar id, tamanho e data no cache.

Nunca abrir no editor um cache cujo download não fechou. Nunca dar o upload como feito se o último fragmento não confirmou.

### 10.5 Logs

Arquivo sugerido: `fastfile_temp\onedrive_ddmmyyyy.log`, via `LogAsync`, no mesmo estilo do download de plugins (`TRY` / `FAIL_*` / `SUCCESS`).

Cada linha: hora, operação, resultado, HTTP, `error.code`, duração, bytes, id do item **sem** o conteúdo do arquivo.

Registrar:

- início e fim de conectar, listar, baixar, enviar, desconectar;
- cancelamento;
- retry e tempo de espera do 429;
- caminho do cache e se ficou incompleto;
- falha de disco, cota, TLS, proxy.

Não registrar:

- `access_token`, `refresh_token`, código OAuth, cabeçalho `Authorization`;
- corpo do POST de token;
- senha de proxy;
- conteúdo do arquivo de produção;
- URL de upload pré-autenticada completa (ela autoriza o envio).

Mascarar query string: `code=`, `access_token=`, `refresh_token=`.

O log HTTP cru do Indy (`_OneDrive.log`) fica **desligado** por padrão. Só ligar em diagnóstico explícito, em pasta do usuário, e mesmo assim com máscara. O arquivo atual do demo contém tokens reais; não copiar esse log para o repositório.

Rotação: um arquivo por dia, como o log de runtime. Não crescer sem limite ao lado do exe.

Falha ao gravar o log **não** pode falhar a operação de nuvem. `LogAsync` já isola isso; o handle da nuvem não deve depender do disco de log.

### 10.6 UI durante a operação

- Overlay com fase: conectando, listando, baixando, enviando, aguardando o OneDrive.
- Progresso em bytes quando o tamanho for conhecido; senão, barra indeterminada.
- Cancelar sempre visível.
- Janela principal continua respondendo (mover, minimizar). Sem `ProcessMessages` em loop apertado.
- Ao terminar com erro: diálogo `uFastFileMsgDlg`, botão Tentar de novo quando fizer sentido, botão Copiar detalhe só com o texto já mascarado.
- Estado da conta na barra ou no menu: desconectado / conectado / sessão expirada.
- Fechar o FastFile no meio do download: cancelar a thread, não deixar o processo zumbi nem o parcial como se fosse o arquivo bom.

### 10.7 Testes mínimos de erro (antes de considerar a integração pronta)

- Login cancelado pelo usuário.
- Client ID inválido.
- Sem rede; cabo/Wi-Fi cai no meio de um download grande.
- Token revogado na conta Microsoft.
- 403 em pasta sem permissão.
- 404 em item apagado depois de entrar no MRU.
- Disco quase cheio antes do download.
- Cota OneDrive insuficiente antes do upload.
- Cancelar no meio do download e no meio do upload; reabrir o FastFile.
- Arquivo > 4 MB (caminho resumable).
- Dois cliques rápidos em Baixar.
- Proxy inválido.
- Certificado TLS inválido.
- Log gerado: buscar `access_token`, `refresh_token` e `Bearer` — tem de estar ausente.
- UI: durante download de arquivo grande, a janela move e o Cancelar responde.

---

## 11. Restrições para qualquer implementação

- Motor continua em disco: índice, MMF, Instant Open, gravação atômica.
- Download incompleto não entra no MRU como arquivo pronto.
- Diagnóstico permanece só leitura.
- Agente permanece com Aceitar; envio à nuvem também pede confirmação.
- Trabalhar sobre índice, amostra e janela; nunca mandar o arquivo inteiro à IA.
- Registrar todo texto novo nos 30 idiomas.
- Não embutir o Client ID nem o refresh token do demo.
- Não usar API KEY nem client secret neste fluxo desktop.
- Não gravar token em INI nem em log.
- Chamada Graph em thread, com Cancelar e `try/except` na origem.
- Confirmar licença Astonsoft (ou reimplementar o cliente Graph) antes de distribuir.
- Completar o checklist da seção 9.6 e os testes da seção 10.7 antes de ligar o menu na build de uso.

---

## 12. Próximo passo sugerido

Quando for implementar: recorte curto só da fase 0 **ou** só das fases 1–3 (escopo, pasta de cache, UI, i18n, Win64, registro Entra ID, onde gravar o token, mapa de erros, o que acontece com Instant Open e com arquivo somente online). Este arquivo é **pesquisa de produto**, não especificação de build.

Não misturar esta demanda com o checklist de G5–G8, salvo pedido explícito.

---

## Prompt para continuar em uma nova sessão

Copie o bloco abaixo para a próxima conversa:

```
Continuar a demanda de integração do OneDrive no FastFile.

Leia e siga o documento:
Docs/ONEDRIVE_INTEGRACAO_FASTFILE.md

Repositório:
c:\Hamden\Sistemas\Backend\delphi\delphi10_4_2\FastFile

Demo analisado (não copiar a UI nem os segredos):
C:\Hamden\Sistemas\Backend\delphi\delphi10_4_2\OneDrive_2024-03-14\Component Demos\OneDrive_demo\OneDrive_demo

Estado atual (25/12/2026):
- Só pesquisa de produto. Nada da integração OneDrive foi implementado no FastFile.
- O documento cobre: premissa (motor continua em disco), o que o demo Astonsoft entrega, encaixe recomendado (cache local + abrir no FastFile), ideias da fase 0 à 8, o que deixar de fora, configuração obrigatória (seção 9) e erros/logs/handle seguro (seção 10).
- Não existe API KEY neste fluxo. Desktop = cliente público OAuth: Client ID + login Microsoft + refresh token. Sem client secret.
- Fase 0 (pasta local %OneDrive% / %OneDriveCommercial%) não pede Entra ID. A API Graph pede registro do app antes do primeiro login.
- Client ID do demo (02fbd454-7925-4550-9ca6-9ed0923f7a32), RefreshToken.ini e _OneDrive.log NÃO entram no repositório do FastFile. O log do demo contém tokens.
- Prioridade atual do repositório continua sendo arquivos gigantes em Docs/EVOLUCOES_AI_PENDENTES.md (G5 em diante). Não misturar com G5–G8, salvo eu pedir.

Próximo passo, nesta ordem, salvo eu pedir outro:
1. Se eu ainda não tiver escolhido o recorte: perguntar se começamos pela fase 0 (atalhos da pasta OneDrive local + aviso de arquivo somente online) ou pelas fases 1–3 da API (conectar, abrir remoto → cache → Ler, cache/MRU, enviar export).
2. Antes de implementar, escrever um recorte curto da fase escolhida: escopo, UI, i18n nos 30 idiomas, Win64, pasta de cache, Instant Open, arquivo somente online. Se for API: registro Entra ID, onde gravar o token (DPAPI / Credential Manager), mapa de erros da seção 10.
3. Implementar só o recorte combinado. Não copiar Main.pas/Main.dfm. Não fazer gerenciador de nuvem (renomear, mover, apagar, miniaturas).
4. Motor continua em disco: índice, MMF, Instant Open, gravação atômica. Download incompleto não entra no MRU e não abre no editor.
5. Toda chamada Graph em thread, com overlay, Cancelar e try/except na origem. Falha de OneDrive não derruba nem trava o FastFile. Seguir as seções 10.2 a 10.7.
6. Log de nuvem sem Authorization, code=, access_token, refresh_token, senha de proxy e sem conteúdo do arquivo.
7. Diagnóstico continua só leitura. Agente continua gravando só após Aceitar. Envio à nuvem também pede confirmação.
8. Todo texto novo de UI nos 30 idiomas, conforme .cursor/rules/i18n-14-idiomas.mdc.
9. Não embutir o componente Astonsoft sem licença de redistribuição confirmada. Trial com {$DEFINE DEMO} exige o IDE. Avaliar WinInet/WinHTTP em vez de Indy + libeay32/ssleay32.
10. Pedir o mínimo de permissão Graph: leitura para abrir; Files.ReadWrite só quando houver envio. SharePoint e Shared with me ficam para a fase 7.
11. Compilar Win64. Rodar os testes de erro da seção 10.7 no recorte entregue.
12. Atualizar Docs/ONEDRIVE_INTEGRACAO_FASTFILE.md com o que foi feito e gerar o prompt da sessão seguinte.

Não fazer commit a menos que eu peça.
Não implementar Google Drive nem Dropbox nesta demanda, salvo eu pedir.
```

---

## Referências

- Demo OneDrive: `...\OneDrive_2024-03-14\Component Demos\OneDrive_demo\`
- Demo Google Drive: `...\Component Demos\Google_Drive_demo\`
- Demo Dropbox: `...\Component Demos\Dropbox_demo\`
- Astonsoft: http://www.sync-components.com/
- Registrar app: https://learn.microsoft.com/en-us/graph/auth-register-app-v2
- Desktop / public client: https://learn.microsoft.com/en-us/entra/identity-platform/scenario-desktop-app-configuration
- Redirect URI: https://learn.microsoft.com/en-us/entra/identity-platform/how-to-add-redirect-uri
- Código de autorização e PKCE: https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-auth-code-flow
- Upload session: https://learn.microsoft.com/en-us/graph/api/driveitem-createuploadsession?view=graph-rest-1.0
- Erros OneDrive: https://learn.microsoft.com/en-us/onedrive/developer/rest-api/concepts/errors?view=odsp-graph-online
- Throttling: https://learn.microsoft.com/en-us/sharepoint/dev/general-development/how-to-avoid-getting-throttled-or-blocked-in-sharepoint-online
- Arquitetura FastFile: `src/ARQUITETURA_TECNICA_FASTFILE.md`
- Evoluções sugeridas: `Docs/EVOLUCOES_SUGERIDAS_FASTFILE.md`
- Pendências do agente: `Docs/EVOLUCOES_AI_PENDENTES.md`
- Paisagem competitiva: `Docs/COMPETITIVE_LANDSCAPE_FASTFILE.md`
