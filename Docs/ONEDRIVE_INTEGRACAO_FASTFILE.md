# Integração do OneDrive, do Dropbox e do Google Drive no FastFile

**Criado em:** 25/12/2026 (3.0.5.280), só para o OneDrive
**Revisado em:** 02/01/2027 (3.0.5.333), para os três serviços
**Situação:** etapa 1 implementada na 3.0.5.333. As etapas 2 a 5 dependem do cadastro do FastFile em cada serviço (seção 8.1).
**Regras do projeto:** `CLAUDE.md`. Se este documento divergir dele, vale o `CLAUDE.md`.
**Fontes analisados:** demos e componentes da Astonsoft, em `delphi10_4_2\OneDrive_2024-03-14\Component Demos`, `delphi10_4_2\OneDriveSrc` e `delphi10_4_2\GoogleDriveSrc`

A primeira versão foi escrita pelo modelo Grok 4.7. Nesta revisão, as afirmações foram conferidas no código do FastFile, no código dos demos e na documentação da Microsoft, do Dropbox e do Google. O que mudou está na seção 11; o que ainda não foi confirmado, na seção 10.

---

## 1. Recomendação

1. **A nuvem é origem e destino de arquivos; o motor continua local.** O arquivo é baixado para o disco, aberto pelo motor atual e, se o usuário quiser, o resultado é enviado de volta. Assim FastMerge, edição, inserção de linhas, busca, divisão e todas as outras funções servem aos três serviços sem adaptação.
2. **Uma base comum e um adaptador por serviço.** Login, fila, retomada, cache, erros, log e telas são os mesmos; só mudam os endereços e as regras de cada API (seção 2.1).
3. **Não embutir os componentes dos demos.** Escrever um cliente próprio e pequeno em WinInet, que o FastFile já usa, com os demos apenas como referência (motivos na seção 3).
4. **Abrir só um trecho de um arquivo remoto** (etapa 5) é o maior diferencial para o público do FastFile: ver o final de um log de 50 GB baixando alguns MB.

### Etapas

| Etapa | Entrega | Cadastro do FastFile no serviço | Situação |
|---|---|---|---|
| **1. Pastas sincronizadas** | Atalhos das pastas dos três serviços e aviso de arquivo "somente online" | Não | **Feita (3.0.5.333)** |
| **2. Base comum e OneDrive** | Assistente de conexão, listar, baixar com retomada, abrir, enviar, conflito | Microsoft | A fazer |
| **3. Dropbox** | O mesmo, pelo adaptador do Dropbox | Dropbox | A fazer |
| **4. Google Drive** | O mesmo, com a escolha de arquivos no navegador | Google | A fazer |
| **5. Abrir um trecho** | Final do arquivo ou intervalo, sem baixar o resto, somente leitura, nos três | Os mesmos | A fazer |

Cada etapa é uma entrega separada. A 3, a 4 e a 5 dependem da base feita na 2. SharePoint, link de compartilhamento e pasta remota para o agente ficam para depois, só com pedido.

### Fora do escopo

- Gerenciador de nuvem: criar pasta, renomear, mover, apagar e miniaturas. O Explorer já faz isso.
- Copiar as telas do demo (`Main.pas`, `Main.dfm`).
- Pedir senha, segredo ou token ao usuário. O Client ID só é pedido no modo avançado do assistente (seção 8.2).

---

## 2. Como o FastFile está hoje

A etapa 1 está pronta: `src/uCloudFiles.pas` (pastas, situação do arquivo e download, sem telas), `src/uCloudUi.pas` (pergunta, progresso e Cancelar) e `src/uI18nCloud.pas` (textos nos 30 idiomas). Não há ainda nenhum código de login nem das APIs.

O que já existe e deve ser reaproveitado:

| Necessidade | O que usar |
|---|---|
| Trabalho em segundo plano com progresso e Cancelar | `RunUiWork` e `WaitThreadUi` (`src/uAsyncWork.pas`), sobre `TfrmSmoothLoading` (`src/uSmoothLoading.pas`) |
| Bloquear cliques e scroll durante a rotina | `src/uInputGuard.pas`, já acionado por `RunUiWork` |
| Mensagem de erro padronizada e traduzida | `UserErrorText`, `UserOsErrorText`, `EUserError` (`src/uAppErrors.pas`) |
| Log com "Ver log" | `TAppLog` (`src/uAppLog.pas`), no padrão de `TFmLog` |
| Espaço em disco | `ConfirmDiskSpaceForPaths` (`src/uDiskSpaceCheck.pas`) |
| HTTPS sem DLL extra | WinInet, como em `src/uFastFileAIClient.pas` |
| Criptografar o token | DPAPI (`CryptProtectData`), como em `src/uBlockTotals.pas`; hoje as funções são internas da unit e precisam ir para uma unit comum |
| Configurações ao lado do executável | `FastFileSettingsPath` (`src/uFastFilePaths.pas`), `src/uUserPrefs.pas`, `src/uPrefsDialog.pas` |
| Ler JSON | `System.JSON`, já usado em outras units |
| Oferecer o envio | Janela de arquivo gerado, `src/uExportDoneDlg.pas` |

Cuidados ao reaproveitar:

- **Certificado:** a opção `PrefAiIgnoreCertCnInvalid`, da IA, **não** vale para o OneDrive. Aqui o certificado é sempre validado, porque o token passa por essa conexão.
- **Limpeza:** `CleanupFastFileTempWorkFiles` apaga os arquivos de trabalho `ff_*.tmp` de `fastfile_temp`. Download parcial e cache não podem usar esse nome nem essa pasta (seção 5).
- **Índice de linhas:** é validado por caminho, tamanho e data. Uma nova versão baixada no mesmo caminho precisa gravar a data remota, para o índice antigo não ser aceito.

### 2.1 O que muda de um serviço para outro

| | OneDrive | Dropbox | Google Drive |
|---|---|---|---|
| Tamanho máximo por arquivo | 250 GB | 2 TB (2.199.019.061.248 bytes) | 5 TB; no Workspace, 750 GB enviados por dia e por usuário |
| Envio em partes | Múltiplo de 320 KiB, menor que 60 MiB | Até 150 MiB por pedido, múltiplo de 4 MiB, exceto a última | Múltiplo de 256 KiB; resposta 308 até a última |
| Validade da sessão de envio | Informada em `expirationDateTime` | 7 dias | 1 semana |
| Atualizar um arquivo existente | Sessão sobre o item | `WriteMode` `update` com o `rev` | `PATCH` para abrir a sessão, depois `PUT` |
| Descobrir conflito | `If-Match` com o `eTag`; responde 412 | `rev` diferente gera conflito (`strict_conflict`) | Sem `If-Match` documentado na v3: comparar `headRevisionId` antes de enviar |
| Conferir o conteúdo | Hash informado pelo serviço, conforme a conta | `content_hash` (SHA-256 dos SHA-256 de blocos de 4 MB) | `md5Checksum` ou `sha256Checksum` |
| Baixar um intervalo | `Range` na `downloadUrl` | `Range` a confirmar; link temporário vale 4 horas | `alt=media` com `Range` |
| Serviço ocupado | 429 e 503, com `Retry-After` | 429, com `Retry-After` | 403 ou 429, com espera crescente |
| Sem espaço na conta | 507 | `insufficient_space` | Erro de cota |

O limite de cada serviço é avisado **antes** do envio, com a sugestão de dividir o arquivo.

No Google Drive, comparar a versão antes de enviar não fecha a janela entre a conferência e o envio. Por isso o padrão ali é salvar como cópia quando houver dúvida.

### 2.2 Editar e comparar arquivos da nuvem

- Todas as funções trabalham na cópia local. Nos três serviços não é possível trocar só uma linha no servidor: mudar uma linha de um arquivo de 50 GB exige reenviar os 50 GB, cerca de 1h10 a 100 Mbps.
- Por isso as alterações são acumuladas, e o envio é um só, no fim, quando o usuário pedir.
- No FastMerge, cada lado pode vir de um serviço diferente ou do disco. Os dois são baixados antes de comparar, e o resultado vai para onde o usuário escolher.
- Nas pastas sincronizadas da etapa 1 não há envio pelo FastFile: ao salvar, o programa do serviço envia.

---

## 3. Por que não embutir os componentes dos demos

### OneDrive

O demo usa o **OneDrive Delphi Component**, da Astonsoft (`OneDrive.pas`, cerca de 3 mil linhas). Ele cobre login, lista, busca, download, upload em partes, cota e compartilhamento. Serve para consulta, mas tem problemas que atingem diretamente as premissas do FastFile. Os itens abaixo vêm da leitura do código; o demo não foi executado.

| Problema | Consequência |
|---|---|
| No Delphi 10.4, `Download` só trata erro HTTP na segunda tentativa, mas a primeira resposta com erro não provoca a segunda | Com 401, 404 ou 429, o texto do erro é gravado **como conteúdo do arquivo**, sem aviso |
| A retomada não confere se o servidor respondeu 206 nem se o arquivo remoto mudou | Pode juntar pedaços de versões diferentes ou repetir o arquivo inteiro no fim do parcial |
| `UpdateResumable` usa sempre `conflictBehavior = replace`, sem `eTag` | Sobrescreve a alteração feita por outra pessoa |
| Envia o cabeçalho `Authorization` em cada parte do upload | A Microsoft diz para não enviar; pode causar 401 |
| "Compartilhados comigo" usa `/me/drive/sharedWithMe` | API desativada: a Microsoft anunciou que deixaria de devolver dados após novembro de 2026 |
| Login com `TWebBrowser` (Internet Explorer), sem PKCE | Frágil no Windows atual e fora da recomendação de segurança |
| Pede `Sites.ReadWrite.All` em todo login | Permissão ampla demais para abrir um arquivo; em empresas, tende a exigir o administrador |
| Não trata 429 nem `Retry-After` | Falha quando o serviço pede para esperar |
| `CheckName` recusa `&`, `#`, `%`, `~`, `{` e `}` | Recusa nomes que o OneDrive atual aceita |
| Indy com `libeay32.dll` e `ssleay32.dll` (OpenSSL antigo) | Duas DLLs a mais para distribuir, sem suporte |
| O demo roda tudo na thread da tela, com `ProcessMessages` | Contraria as premissas 8 e 9 |
| Licença para "quem adquiriu o componente" | Precisa ser confirmada com a Astonsoft antes de distribuir |

### Google Drive e Dropbox

O fonte do componente do Google (`GoogleDrive.pas`) é igual ao do demo. Pela leitura do código:

- O envio manda o arquivo inteiro em um pedido só: sem partes e sem retomada.
- O download zera o destino a cada tentativa (`Stream.Size := 0`) e não usa `Range`: uma queda perde tudo o que já veio.
- SSL 2 e 3 habilitados, sem PKCE, e segredo do aplicativo obrigatório.

O fonte do componente do Dropbox não foi analisado. Ele não é necessário para o cliente próprio.

### Tokens nas pastas dos demos

Os demos guardam credenciais em texto puro: `RefreshToken.ini` e `_OneDrive.log` (116 linhas com `Bearer` e 30 com `refresh_token`), `RefreshToken.ini` e `_GoogleDrive.log` (34 e 11), e o segredo do aplicativo em `Session.ini` do Dropbox. Recomendado, independentemente da integração:

1. Remover o acesso dos aplicativos de exemplo nas contas usadas no teste.
2. Apagar esses arquivos.
3. Não copiar essas pastas para o repositório nem compartilhá-las.

---

## 4. Etapa 1: pastas sincronizadas (feita na 3.0.5.333)

**O que entrega**

- **Atalhos:** Arquivo → Pastas sincronizadas da nuvem e um botão na aba Arquivos recentes listam as pastas encontradas. As do OneDrive e do Dropbox aparecem também na escolha de pastas do agente e do diagnóstico; o Google Drive já aparecia ali como disco.
- **Aviso:** antes de ler um arquivo que está só na nuvem, o FastFile diz o nome e o tamanho e pergunta se pode baixar. Até 10 MB ele baixa direto. A pergunta pode ser desligada nela mesma ou nas Preferências (`AskCloudDownload`).
- **Download** em segundo plano, com progresso e Cancelar, depois de conferir o espaço em disco. O Cancelar responde mesmo com a rede parada.
- **Onde vale:** abrir e recarregar, FastMerge (os dois lados e a base), Compare/Merge, mesclar e reunir partes, converter vários arquivos, agente, diagnóstico e grep.
- **Pastas inteiras:** se houver arquivos só na nuvem, uma única pergunta mostra a quantidade e o tamanho: baixar e incluir, seguir sem eles (padrão) ou não começar. Comparar pastas e `glob` usam só nomes e tamanhos e não baixam nada.

**Como as pastas são encontradas**

| Serviço | Onde |
|---|---|
| OneDrive, pessoal e de trabalho | `HKCU\Software\Microsoft\OneDrive\Accounts\*\UserFolder` e as variáveis `OneDrive`, `OneDriveConsumer` e `OneDriveCommercial` |
| Dropbox | `info.json`, em `%LOCALAPPDATA%\Dropbox` ou `%APPDATA%\Dropbox` |
| Google Drive | Disco fixo com o nome "Google Drive" |

**Como o arquivo "somente online" é reconhecido**

- Pelo atributo do arquivo (`FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS`, `FILE_ATTRIBUTE_RECALL_ON_OPEN` ou `FILE_ATTRIBUTE_OFFLINE`), e não pela pasta. Isso cobre a Área de Trabalho sincronizada e outros serviços que usem o mesmo recurso do Windows. Consultar o atributo não baixa nada.
- **Limitação do Google Drive:** no disco virtual dele, todos os arquivos aparecem como se já estivessem no computador. O FastFile não tem como saber, então diz isso na pergunta, uma vez por arquivo em cada sessão.
- Pastas de rede ficam fora do aviso: ler dali não ocupa este computador.
- A varredura de pastas pulava todo ponto de reanálise, e os arquivos da nuvem são um deles. Agora só atalhos e junções são pulados.

**Testes:** `tests/agent/CloudFilesTest.dpr` faz o papel do serviço: registra uma pasta temporária na API de arquivos da nuvem do Windows e cria arquivos "somente online" de verdade. Ver na seção 10 o que só pode ser conferido com os programas dos serviços.

---

## 5. Etapas 2 a 4: abrir da nuvem

Os nomes de campos abaixo são os do OneDrive. Dropbox e Google Drive seguem o mesmo fluxo, com as diferenças da seção 2.1.

### 5.1 Fluxo

1. Arquivo → Abrir da nuvem, e o serviço. Se não houver conta conectada, oferecer o login.
2. Lista de pastas e arquivos com nome, tamanho e data, e busca. A lista vem em páginas (`@odata.nextLink`) e aparece aos poucos.
3. Conferir o espaço em disco para o arquivo e para o índice de linhas.
4. Baixar em segundo plano, com progresso, velocidade e Cancelar.
5. Conferir e só então abrir, pelo mesmo caminho de um arquivo local.
6. Em Recentes, mostrar "serviço · pasta · nome", e não o caminho do cache.

### 5.2 Download de qualquer tamanho

- Ler do item: `id`, `driveId`, nome, tamanho, `eTag`, data e `@microsoft.graph.downloadUrl`.
- Baixar pela `downloadUrl`, **sem** `Authorization`. Ela expira em minutos; se for recusada, pedir outra e continuar do mesmo ponto.
- O cabeçalho `Range` vai na `downloadUrl`, **não** em `/content`.
- Conferir o código HTTP **antes** de gravar qualquer byte. Ao pedir um intervalo, só aceitar 206 com o `Content-Range` esperado. Se vier 200, o servidor ignorou o intervalo: interromper, sem baixar o arquivo inteiro.
- Gravar em `*.ffpart`, com um registro ao lado: item, `eTag`, tamanho e posição. Só retomar se o `eTag` for o mesmo; senão, avisar e recomeçar.
- Ao final, conferir o tamanho e, se disponível, o hash informado pelo serviço. Só então renomear para o nome final.
- Posições e tamanhos sempre em `Int64`, inclusive ao ler `Content-Length` no WinInet.
- Um download por arquivo de cada vez.

### 5.3 Cache

- Pasta `fastfile_cloud`, ao lado do executável, com opção de outra pasta nas Preferências: um arquivo de 50 GB pode não caber naquele disco.
- Reabrir sem baixar se o `eTag` remoto for o mesmo.
- Preferências: limite de espaço e botão Limpar. Apagar primeiro os mais antigos, **nunca** um arquivo aberto ou alterado e ainda não enviado.
- O cache guarda dados do usuário em texto normal. Avisar nas Preferências e oferecer "apagar ao fechar".

---

## 6. Etapa 5: abrir um trecho

O usuário escolhe "últimos N MB" ou um intervalo. O FastFile baixa apenas esses bytes, com `Range`, para um arquivo de trecho no cache.

- **Somente leitura**, com uma faixa fixa na tela: "Trecho de *arquivo*: bytes X a Y de Z". O trecho nunca pode ser enviado por cima do original.
- **Número das linhas:** o real não é conhecido. Mostrar a numeração do trecho e dizer isso na faixa.
- **Bordas:** descartar a primeira linha se vier cortada, exceto quando o trecho começa no byte 0. Se não houver quebra no trecho inteiro, oferecer ampliar.
- **Codificação:** o BOM fica no início do arquivo. Baixar também os primeiros 64 KB para detectar a codificação. Em UTF-16, alinhar o início em 2 bytes; em UTF-8, não cortar um caractere.
- **CSV:** usar esses primeiros 64 KB também para obter o cabeçalho.
- **Mais dados:** botões para carregar o bloco anterior e o seguinte. Conferir o `eTag` antes: se o arquivo mudou, recarregar.

O recurso conversa com "Abrir um trecho ou as últimas N linhas" de `Docs/EVOLUCOES_SUGERIDAS_FASTFILE.md`. A tela deve ser a mesma para arquivo local e remoto.

---

## 7. Etapas 2 a 4: enviar

**Onde aparece:** na janela de arquivo gerado (exportar, dividir, mesclar, anonimizar) e, para arquivo que veio da nuvem, depois de salvar. Sempre com confirmação. O agente continua gravando só após Aceitar, e o envio é um passo separado. O diagnóstico continua somente leitura.

**Regras do envio em partes no OneDrive** (`createUploadSession`; as dos outros estão na seção 2.1)

| Regra | Valor |
|---|---|
| Tamanho de cada parte | Múltiplo de 320 KiB e **menor** que 60 MiB; recomendado de 5 a 10 MiB |
| Ordem | Sequencial |
| `Authorization` | Só ao criar a sessão; nunca ao enviar as partes |
| Retomar | `GET` na `uploadUrl` e seguir `nextExpectedRanges` |
| 404 na sessão | Sessão perdida: recomeçar o envio |
| 416 | O serviço já tem essa parte: consultar o que falta |
| 5xx ou queda da rede | Repetir a mesma parte, com espera crescente |
| Sem cota | Com `fileSize` informado, o serviço responde 507 e não cria a sessão |
| Envio simples | Até 250 MB; a Microsoft recomenda partes acima de 10 MiB |

Usar sempre o envio em partes, exceto para arquivo vazio, simplifica o código.

**Limite de tamanho:** o OneDrive aceita até **250 GB por arquivo**. O FastFile não tem limite, então o aviso aparece antes do envio, com a sugestão de dividir o arquivo.

**Conflito:** enviar `If-Match` com o `eTag` do download. Se o remoto mudou, o serviço responde 412, e o usuário escolhe: salvar como cópia (padrão), baixar a versão nova ou sobrescrever.

**Arquivo local estável:** abrir sem permitir gravação por outros durante o envio, ou conferir tamanho e data antes de concluir. A `uploadUrl` autoriza o envio sozinha: guardar com DPAPI e nunca registrar no log.

---

## 8. Conta, permissões e segurança

São duas coisas diferentes:

- **Cadastro do FastFile:** feito **uma vez**, por quem publica o programa, em cada serviço. Gera o Client ID, que identifica o FastFile e não dá acesso a nenhum arquivo.
- **Conta do usuário:** cada usuário entra com a própria conta, no navegador dele, e recebe o **próprio token**. A senha é digitada só na página do serviço; o FastFile nunca a vê.

### 8.1 Cadastro do FastFile (antes das etapas 2, 3 e 4)

**Microsoft**, no [Microsoft Entra](https://entra.microsoft.com/), em App registrations → New registration:

1. Nome do produto e contas "qualquer diretório e contas pessoais", que combina com o endereço `/common/`.
2. Plataforma **Mobile and desktop applications**, com a URI `http://localhost`. A Microsoft ignora a porta nesse caso, então o FastFile pode usar qualquer porta livre.
3. **Não** criar segredo: aplicativo desktop é cliente público.
4. **Allow public client flows:** o guia de desktop da Microsoft manda marcar Yes, mas associa a opção a fluxos que não usam URI de retorno. Testar o login com a opção desligada e só ligar se for necessário.
5. Avaliar a verificação de editor (*verified publisher*), que pesa na autorização em empresas.

**Dropbox**, no App Console: aplicativo com PKCE, sem segredo no programa. Em desenvolvimento, aceita até 500 usuários; ao passar de 50, há duas semanas para obter a aprovação de produção.

**Google**, no Google Cloud: cliente do tipo *Desktop app* e tela de consentimento. Ler qualquer arquivo da conta (`drive`, `drive.readonly`) é permissão restrita: exige verificação, repetida todo ano, e sem ela há o limite de 100 usuários. A permissão `drive.file` não tem essa exigência e vale para os arquivos que o usuário escolher na janela do próprio Google. **Recomendado: `drive.file`.**

O Client ID fica no código do FastFile e não é segredo. O do demo pertence à Astonsoft e não deve ser usado.

### 8.2 Assistente de conexão

Um assistente único, nos 30 idiomas, com uma etapa por tela:

1. **Escolher o serviço.**
2. **Entender as permissões:** o que o FastFile poderá e não poderá fazer.
3. **Entrar no navegador:** o assistente abre a página do serviço e espera, com Cancelar e tempo máximo. O token chega sozinho; não há nada para copiar.
4. **Testar a conexão:** mostra a conta e o espaço disponível.
5. **Concluir:** pasta do cache e limite de espaço, com os valores default.

Dois modos:

| Modo | Para quem | O que pede |
|---|---|---|
| **Entrar com minha conta** (padrão) | Todos | Só o login |
| **Usar meu próprio cadastro** (avançado) | Empresas que só liberam aplicativos próprios | O Client ID da empresa, com o passo a passo de como criá-lo em cada serviço |

**Login, nos três:** navegador padrão do usuário, código de autorização com **PKCE (S256)** e `state` aleatório. O FastFile escuta só neste computador, aceita uma resposta, confere o `state` e fecha a porta.

- **Microsoft:** `http://localhost` e `prompt=select_account`, para não exigir a senha toda vez.
- **Dropbox:** `token_access_type=offline`. Permite também copiar e colar um código, útil se a porta local estiver bloqueada.
- **Google:** `http://127.0.0.1` com porta livre. Navegador embutido é proibido. O segredo do cliente desktop existe, mas o Google não o trata como secreto. Com `drive.file`, a escolha dos arquivos abre no navegador (`trigger_onepick=true`, `prompt=consent`), e os escolhidos voltam em `picked_file_ids`.

### 8.3 Permissões

| Serviço | Abrir | Enviar |
|---|---|---|
| OneDrive | `Files.Read`, `User.Read`, `offline_access` | `Files.ReadWrite`, pedida só no primeiro envio |
| Dropbox | `files.metadata.read`, `files.content.read` | `files.content.write` |
| Google Drive | `drive.file` | `drive.file` |

No OneDrive, essas permissões não exigem administrador por definição, mas cada empresa pode bloquear a autorização pelos usuários. Desde 2025, a configuração padrão da Microsoft restringe as permissões `Files.*.All` e `Sites.*.All` para aplicativos de terceiros. Por isso SharePoint e arquivos compartilhados por outras pessoas devem esperar pedido de cliente.

### 8.4 Onde fica cada dado

| Dado | Local |
|---|---|
| Conta e token de renovação de cada serviço | `OneDrive.ini`, `Dropbox.ini` e `GoogleDrive.ini`, ao lado do executável, recriados se faltarem; o token é criptografado com DPAPI |
| Token de acesso | Só na memória |
| Preferências (pasta, limite, perguntar antes de baixar) | `.ini` das preferências, com valores default, na tela de Preferências |
| Proxy | O do Windows, pelo WinInet |

- O DPAPI prende o token ao usuário do Windows. Se a pasta do FastFile for copiada para outro computador, basta conectar de novo.
- Na Microsoft, cada renovação devolve um token novo: gravar o novo e apagar o anterior.
- No Google, o token de renovação vence em 7 dias enquanto o cadastro estiver em teste, e em 6 meses sem uso. Há o limite de 100 tokens por conta e aplicativo.
- Arquivo de token ausente ou inválido significa "desconectado", nunca erro na abertura do programa.
- **Desconectar** apaga o token local e pergunta se apaga também o cache.

---

## 9. Erros, log e testes

### 9.1 Regras

- Toda chamada roda fora da thread da tela, com Cancelar. Falha do serviço nunca trava, fecha o FastFile nem altera o arquivo original.
- Renovar o token uma vez por operação. Se falhar, pedir login; nunca abrir o navegador sem o usuário saber.
- 429 e 503: esperar o tempo de `Retry-After`; sem ele, espera crescente. Mostrar a espera e manter o Cancelar.
- Decidir pelo código HTTP e por `error.code`. O texto do serviço vai só para o log.

Nas mensagens abaixo, o nome do serviço conectado entra no lugar de "OneDrive".

| Situação | O que o usuário vê |
|---|---|
| Sem rede, tempo esgotado | Sem conexão com o OneDrive. Tentar de novo? |
| Login cancelado | Nada, ou "Login cancelado" |
| Sessão expirada (401) | Entre de novo na conta Microsoft |
| Sem permissão (403) ou bloqueio da empresa | A conta não tem permissão. Na conta da empresa, fale com o administrador |
| Arquivo não existe mais (404) | O arquivo não está mais no OneDrive |
| Arquivo mudou (412) | O arquivo mudou no OneDrive, com as opções da seção 7 |
| Cota cheia (507) | Espaço insuficiente no OneDrive |
| Disco cheio | Aviso de espaço já existente |
| Serviço ocupado (429, 503) | O OneDrive pediu para aguardar |
| Certificado inválido | Não foi possível confirmar a segurança da conexão |
| Outros | Mensagem padronizada de `uAppErrors` |

Todos os textos seguem `Docs/REGRA_TRADUCAO_30_IDIOMAS.md`.

### 9.2 Log

Usar `TAppLog`, na área "Cloud", com "Ver log" na janela da lista e nas mensagens de erro. Registrar operação, tempo, bytes, código HTTP, `error.code`, novas tentativas e cancelamento.

Nunca registrar tokens, código de login, `Authorization`, `downloadUrl`, `uploadUrl` ou conteúdo de arquivo.

### 9.3 Testes

Seguem a premissa 12: em segundo plano, sem janelas visíveis, só os testes afetados e sem deixar arquivos. Um **servidor HTTP local de teste** simula os três serviços, sem conta nem internet; para isso, o endereço base precisa ser configurável no teste.

- **Conteúdo:** comparação byte a byte no download, na retomada, no trecho e no envio, com arquivo vazio, sem quebra no fim e UTF-16.
- **Tamanho:** posições acima de 2 GB e 4 GB, com arquivo esparso e dados gerados pelo servidor.
- **Erro na primeira resposta:** 401, 404, 429 e 500 nunca viram conteúdo de arquivo. É o defeito encontrado no componente.
- **Intervalo ignorado:** resposta 200 a um pedido de `Range` é interrompida.
- **Queda e cancelamento** em qualquer ponto: original intacto e parcial nunca aberto.
- **Mudança remota** durante o download, entre a pausa e a retomada e antes do envio.
- **Token:** renovação, revogação e arquivo corrompido. Procurar tokens no log: nenhum pode aparecer.
- **Tela:** resposta durante o download, 30 idiomas e resoluções a partir de 800x600.

O teste final com contas reais, de cada serviço, é manual e depende do cadastro.

---

## 10. Pendências

**Do usuário, antes de cada etapa**

1. Etapa 2: cadastrar o FastFile no Microsoft Entra e informar o Client ID.
2. Etapa 3: cadastrar no Dropbox e informar o App key.
3. Etapa 4: cadastrar no Google Cloud e informar o Client ID.
4. Definir se o dono dos cadastros é pessoa ou empresa.

**A conferir na etapa 1, com os programas dos serviços**

- **OneDrive:** um arquivo "somente online" real. No computador de desenvolvimento há a pasta, mas nenhum arquivo nessa situação. O progresso depende de o OneDrive entregar a leitura aos poucos ou só no fim; nos dois casos o FastFile mostra o que já ocupa espaço no disco.
- **Dropbox:** não está instalado. A leitura do `info.json` foi testada só com textos de exemplo.
- **Salvar na pasta sincronizada:** o FastFile grava em um temporário e troca pelo original. Falta conferir se o serviço mantém o histórico de versões e não cria cópia em conflito.

**A confirmar durante as etapas 2 a 5**

- Se o Dropbox aceita `Range` no download; a página da API não documenta.
- Qual hash o OneDrive devolve em cada tipo de conta.
- Se contas de trabalho aceitam `Files.Read` sem administrador na configuração padrão atual.
- O que substitui `sharedWithMe` para arquivos compartilhados por outras pessoas.

**Prioridade:** os itens G1 a G8 de arquivos gigantes estão concluídos, e o G9 só será feito com pedido (`Docs/EVOLUCOES_AI_PENDENTES.md`). A nuvem não compete mais com eles.

---

## 11. O que mudou

**Na 3.0.5.333:** o documento passou a cobrir Dropbox e Google Drive, com a comparação dos serviços (2.1), o uso com edição e FastMerge (2.2), o assistente em dois modos (8.2) e um `.ini` por serviço (8.4). A ordem das etapas mudou, e a etapa 1 foi implementada.

**Na revisão da versão original:**

| Antes | Agora |
|---|---|
| Embutir o componente ou reescrever, em aberto | Cliente próprio recomendado, com os defeitos do componente listados |
| "401/403: o componente tenta mais uma vez" | Não vale para o download no Delphi 10.4, que grava o erro como arquivo |
| Envio simples até 4 MB | 4 MB é o limite do componente; o da Microsoft é 250 MB |
| Partes de até 60 MB | Menores que 60 MiB, com 5 a 10 MiB recomendados |
| `Range` aplicado pelo `Download` do componente | `Range` na `downloadUrl`, com conferência do 206 |
| "Compartilhados comigo" na fase 7 | A API usada pelo componente foi desativada |
| Conflito pela data de modificação | `eTag` com `If-Match` |
| Sem limite de tamanho citado | 250 GB por arquivo no OneDrive |
| `Files.ReadWrite` costuma exigir administrador | Não exige por definição; a restrição padrão atinge `*.All` |
| Redirecionamento `nativeclient` ou localhost | Navegador padrão com `http://localhost` e PKCE |
| Log próprio em `fastfile_temp`, com `LogAsync` | `TAppLog`, com "Ver log" |
| Cache em `fastfile_temp` | `fastfile_cloud`, com pasta configurável e limite |
| Sem cuidado com operações em pasta | Aviso antes de baixar muitos arquivos "somente online" |
| Prioridade G5 em diante | G1 a G8 concluídos |
| "Não fazer commit a menos que eu peça" | Vale a premissa 16 do `CLAUDE.md` |

---

## 12. Prompt para a próxima sessão

```
Implementar a etapa 2 da integração com a nuvem (base comum, assistente de conexão
e OneDrive), conforme as seções 2, 5, 7, 8 e 9 de Docs/ONEDRIVE_INTEGRACAO_FASTFILE.md.
Client ID do FastFile na Microsoft: <informar>

- Seguir todas as premissas do CLAUDE.md.
- Reaproveitar as units da seção 2; não criar outro padrão de log, erro ou "carregando".
- Separar a base comum do adaptador do serviço: Dropbox e Google Drive vêm depois.
- Não iniciar as etapas 3 a 5.
- Ao terminar, atualizar a situação e as pendências neste documento.
```

---

## Referências

Consultadas em 02/01/2027:

- [Envio em partes](https://learn.microsoft.com/en-us/graph/api/driveitem-createuploadsession?view=graph-rest-1.0) e [envio simples](https://learn.microsoft.com/en-us/graph/api/driveitem-put-content?view=graph-rest-1.0)
- [Download e intervalos](https://learn.microsoft.com/en-us/graph/api/driveitem-get-content?view=graph-rest-1.0)
- [Desativação do sharedWithMe](https://learn.microsoft.com/en-us/graph/api/drive-sharedwithme?view=graph-rest-1.0)
- [Limites do OneDrive](https://support.microsoft.com/en-us/office/restrictions-and-limitations-in-onedrive-and-sharepoint-64883a5d-228e-48f5-b3d2-eb39e07630fa)
- [Login com código e PKCE](https://learn.microsoft.com/en-us/entra/identity-platform/v2-oauth2-auth-code-flow), [aplicativo desktop](https://learn.microsoft.com/en-us/entra/identity-platform/scenario-desktop-app-configuration) e [URI de retorno](https://learn.microsoft.com/en-us/entra/identity-platform/reply-url)
- [Tokens de renovação](https://learn.microsoft.com/en-us/entra/identity-platform/refresh-tokens)
- [Permissões do Graph](https://learn.microsoft.com/en-us/graph/permissions-reference) e [autorização pelos usuários](https://learn.microsoft.com/en-us/entra/identity/enterprise-apps/configure-user-consent)
- [Restrição padrão de 2025 (MC1097272)](https://mc.merill.net/message/MC1097272), reprodução do aviso da Microsoft por terceiros
- [Limite de chamadas (429)](https://learn.microsoft.com/en-us/graph/throttling)
- [Atributos de arquivo](https://learn.microsoft.com/en-us/windows/win32/fileio/file-attribute-constants) e [arquivos sob demanda](https://learn.microsoft.com/en-us/windows/win32/cfapi/build-a-cloud-file-sync-engine)
- Dropbox: [login](https://docs.dropboxapi.com/dropbox-api/docs/oauth), [envio em partes](https://docs.dropboxapi.com/dropbox-api/api-reference/user-endpoints/files/upload-session-start), [download](https://docs.dropboxapi.com/dropbox-api/api-reference/user-endpoints/files/download), [hash do conteúdo](https://docs.dropboxapi.com/dropbox-api/docs/technical-reference/content-hash), [erros](https://docs.dropboxapi.com/dropbox-api/docs/error-handling), [guia do desenvolvedor](https://docs.dropboxapi.com/dropbox-api/docs/developer-resources/developer-guide) e [limites](https://help.dropbox.com/sync/upload-limitations)
- Google: [login em aplicativo desktop](https://developers.google.com/identity/protocols/oauth2/native-app), [envio](https://developers.google.com/workspace/drive/api/guides/manage-uploads), [download](https://developers.google.com/workspace/drive/api/guides/manage-downloads), [permissões](https://developers.google.com/workspace/drive/api/guides/api-specific-auth), [escolha de arquivos no navegador](https://developers.google.com/workspace/drive/picker/guides/overview-desktop) e [limites](https://knowledge.workspace.google.com/admin/drive/storage-and-upload-limits-for-google-workspace)

Do projeto: `CLAUDE.md`, `Docs/REGRA_TRADUCAO_30_IDIOMAS.md`, `Docs/EVOLUCOES_SUGERIDAS_FASTFILE.md`, `Docs/EVOLUCOES_AI_PENDENTES.md`, `src/ARQUITETURA_TECNICA_FASTFILE.md`.
