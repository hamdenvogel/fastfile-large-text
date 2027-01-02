# Integração do OneDrive no FastFile

**Criado em:** 25/12/2026 (3.0.5.280)
**Revisado em:** 02/01/2027 (3.0.5.332)
**Situação:** pesquisa de produto. Nada foi implementado.
**Regras do projeto:** `CLAUDE.md`. Se este documento divergir dele, vale o `CLAUDE.md`.
**Demo analisado:** `C:\Hamden\Sistemas\Backend\delphi\delphi10_4_2\OneDrive_2024-03-14\Component Demos\OneDrive_demo\OneDrive_demo`

A primeira versão foi escrita pelo modelo Grok 4.7. Nesta revisão, as afirmações foram conferidas no código do FastFile, no código do demo e na documentação da Microsoft. O que mudou está na seção 11; o que ainda não foi confirmado, na seção 10.

---

## 1. Recomendação

1. **O OneDrive é origem e destino de arquivos; o motor continua local.** O arquivo é baixado para o disco, aberto pelo motor atual e, se o usuário quiser, o resultado é enviado de volta.
2. **Começar pela pasta OneDrive do Windows** (etapa 1). Não depende de cadastro na Microsoft nem de licença.
3. **Não embutir o componente do demo.** Escrever um cliente próprio e pequeno em WinInet, que o FastFile já usa, com o demo apenas como referência (motivos na seção 3).
4. **Adiantar a abertura de um trecho remoto** (etapa 3): ver o final de um log de 50 GB baixando só alguns MB é o maior diferencial para o público do FastFile.

### Etapas

| Etapa | Entrega | Cadastro na Microsoft |
|---|---|---|
| **1. Pasta local** | Atalhos da pasta OneDrive e aviso de arquivo "somente online" | Não |
| **2. Abrir do OneDrive** | Conectar, listar, baixar com retomada, abrir, reaproveitar o que já foi baixado | Sim |
| **3. Abrir um trecho** | Final do arquivo ou intervalo, sem baixar o resto, somente leitura | Sim |
| **4. Enviar** | Enviar arquivo gerado; atualizar o remoto com aviso de conflito | Sim |
| **5. Depois, só com pedido** | SharePoint, link de compartilhamento, pasta para o agente e o diagnóstico, Google Drive, Dropbox | Sim |

Cada etapa é uma entrega separada. A 3 depende da 2; a 4 também.

### Fora do escopo

- Gerenciador de nuvem: criar pasta, renomear, mover, apagar e miniaturas. O Explorer já faz isso.
- Copiar as telas do demo (`Main.pas`, `Main.dfm`).
- Pedir Client ID, segredo ou token ao usuário.

---

## 2. Como o FastFile está hoje

Não há nenhum código de OneDrive nem detecção de arquivo "somente online" em `src/`. Um arquivo da pasta OneDrive abre como qualquer outro, mas, se não estiver no disco, a leitura dispara o download pelo Windows sem aviso.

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

---

## 3. Por que não embutir o componente do demo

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

### Tokens na pasta do demo

`RefreshToken.ini` guarda o token em texto puro, e `_OneDrive.log` tem tokens gravados (116 linhas com `Bearer` e 30 com `refresh_token`). Recomendado, independentemente da integração:

1. Remover o acesso do aplicativo de exemplo na conta Microsoft usada no teste.
2. Apagar os dois arquivos.
3. Não copiar essa pasta para o repositório nem compartilhá-la.

---

## 4. Etapa 1: pasta OneDrive do Windows

**O que entrega**

- Atalho para cada pasta OneDrive encontrada, pessoal e de trabalho, em Abrir e em Recentes.
- Aviso antes de abrir arquivo "somente online", com nome, tamanho e espaço livre, e as opções Baixar e abrir ou Cancelar.
- Download feito em segundo plano, com progresso e Cancelar, antes de o motor abrir o arquivo.

**Como fazer**

- Pastas: variáveis `OneDrive`, `OneDriveConsumer` e `OneDriveCommercial`. Com mais de uma conta de trabalho, as variáveis não bastam; verificar o registro do cliente OneDrive.
- **Detectar pelo atributo do arquivo, não pela pasta.** `FILE_ATTRIBUTE_RECALL_ON_DATA_ACCESS` (`$00400000`) indica que o conteúdo não está todo no disco. Isso cobre também a Área de Trabalho e os Documentos sincronizados, e outros serviços que usem o mesmo recurso do Windows. `FILE_ATTRIBUTE_OFFLINE` (`$00001000`) é um sinal complementar.
- A consulta do atributo não baixa o arquivo; ler o conteúdo, sim.
- Baixar lendo o arquivo em blocos, na thread de trabalho. Ao cancelar, parar de ler; o que o Windows já baixou fica com ele.
- **Nunca deixar o MMF provocar o download na thread da tela:** a janela ficaria parada até o bloco chegar.

**Operações em pasta inteira**

Grep, agente, diagnóstico e comparação de pastas podem baixar centenas de arquivos sem querer. Antes de começar, contar os que estão "somente online", mostrar a quantidade e o tamanho total e perguntar: incluir ou pular. O padrão é pular e registrar no log. Conferir também os recursos que leem o início dos arquivos em listas e prévias.

**Gravar na pasta sincronizada**

O FastFile grava em um temporário e troca pelo original. Testar se o OneDrive mantém o histórico de versões e não cria cópia em conflito. Se houver erro de arquivo em uso, usar a mensagem padronizada e manter o original intacto.

---

## 5. Etapa 2: abrir do OneDrive

### 5.1 Fluxo

1. Arquivo → Abrir do OneDrive. Se não houver conta conectada, oferecer o login.
2. Lista de pastas e arquivos com nome, tamanho e data, e busca. A lista vem em páginas (`@odata.nextLink`) e aparece aos poucos.
3. Conferir o espaço em disco para o arquivo e para o índice de linhas.
4. Baixar em segundo plano, com progresso, velocidade e Cancelar.
5. Conferir e só então abrir, pelo mesmo caminho de um arquivo local.
6. Em Recentes, mostrar "OneDrive · pasta · nome", e não o caminho do cache.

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

## 6. Etapa 3: abrir um trecho

O usuário escolhe "últimos N MB" ou um intervalo. O FastFile baixa apenas esses bytes, com `Range`, para um arquivo de trecho no cache.

- **Somente leitura**, com uma faixa fixa na tela: "Trecho de *arquivo*: bytes X a Y de Z". O trecho nunca pode ser enviado por cima do original.
- **Número das linhas:** o real não é conhecido. Mostrar a numeração do trecho e dizer isso na faixa.
- **Bordas:** descartar a primeira linha se vier cortada, exceto quando o trecho começa no byte 0. Se não houver quebra no trecho inteiro, oferecer ampliar.
- **Codificação:** o BOM fica no início do arquivo. Baixar também os primeiros 64 KB para detectar a codificação. Em UTF-16, alinhar o início em 2 bytes; em UTF-8, não cortar um caractere.
- **CSV:** usar esses primeiros 64 KB também para obter o cabeçalho.
- **Mais dados:** botões para carregar o bloco anterior e o seguinte. Conferir o `eTag` antes: se o arquivo mudou, recarregar.

O recurso conversa com "Abrir um trecho ou as últimas N linhas" de `Docs/EVOLUCOES_SUGERIDAS_FASTFILE.md`. A tela deve ser a mesma para arquivo local e remoto.

---

## 7. Etapa 4: enviar

**Onde aparece:** na janela de arquivo gerado (exportar, dividir, mesclar, anonimizar) e, para arquivo que veio do OneDrive, depois de salvar. Sempre com confirmação. O agente continua gravando só após Aceitar, e o envio é um passo separado. O diagnóstico continua somente leitura.

**Regras do envio em partes** (`createUploadSession`)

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

### 8.1 Cadastro do FastFile (antes da etapa 2)

No [Microsoft Entra](https://entra.microsoft.com/), em App registrations → New registration:

1. Nome do produto e contas "qualquer diretório e contas pessoais", que combina com o endereço `/common/`.
2. Plataforma **Mobile and desktop applications**, com a URI `http://localhost`. A Microsoft ignora a porta nesse caso, então o FastFile pode usar qualquer porta livre.
3. **Não** criar segredo: aplicativo desktop é cliente público.
4. **Allow public client flows:** o guia de desktop da Microsoft manda marcar Yes, mas associa a opção a fluxos que não usam URI de retorno. Testar o login com a opção desligada e só ligar se for necessário.
5. Avaliar a verificação de editor (*verified publisher*), que pesa na autorização em empresas.

O Client ID fica no código do FastFile e não é segredo. O Client ID do demo pertence à Astonsoft e não deve ser usado.

### 8.2 Login

Navegador padrão do usuário, código de autorização com **PKCE (S256)** e `state` aleatório. O FastFile escuta só em `localhost`, aceita uma resposta, confere o `state` e fecha a porta. A espera tem Cancelar e tempo máximo. Usar `prompt=select_account`, e não `login`, para não exigir a senha toda vez.

### 8.3 Permissões

| Etapa | Permissões delegadas |
|---|---|
| 2 e 3 | `Files.Read`, `User.Read`, `offline_access` |
| 4 | `Files.ReadWrite`, pedida só no primeiro envio |
| 5 | `Files.Read.All` ou `Sites.Read.All`, conforme o recurso |

Nas etapas 2 a 4, as permissões não exigem administrador por definição, mas cada empresa pode bloquear a autorização pelos usuários. Desde 2025, a configuração padrão da Microsoft restringe as permissões `Files.*.All` e `Sites.*.All` para aplicativos de terceiros. Por isso a etapa 5 deve esperar pedido de cliente.

### 8.4 Onde fica cada dado

| Dado | Local |
|---|---|
| Token de renovação | Arquivo ao lado do executável, criptografado com DPAPI |
| Token de acesso | Só na memória |
| Preferências (pasta, limite, perguntar antes de baixar) | `.ini` das preferências, com valores default, na tela de Preferências |
| Proxy | O do Windows, pelo WinInet |

- O DPAPI prende o token ao usuário do Windows. Se a pasta do FastFile for copiada para outro computador, basta conectar de novo.
- Cada renovação devolve um token novo: gravar o novo e apagar o anterior.
- Arquivo de token ausente ou inválido significa "desconectado", nunca erro na abertura do programa.
- **Desconectar** apaga o token local e pergunta se apaga também o cache.

---

## 9. Erros, log e testes

### 9.1 Regras

- Toda chamada roda fora da thread da tela, com Cancelar. Falha do OneDrive nunca trava, fecha o FastFile nem altera o arquivo original.
- Renovar o token uma vez por operação. Se falhar, pedir login; nunca abrir o navegador sem o usuário saber.
- 429 e 503: esperar o tempo de `Retry-After`; sem ele, espera crescente. Mostrar a espera e manter o Cancelar.
- Decidir pelo código HTTP e por `error.code`. O texto do serviço vai só para o log.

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

Usar `TAppLog`, na área "OneDrive", com "Ver log" na janela da lista e nas mensagens de erro. Registrar operação, tempo, bytes, código HTTP, `error.code`, novas tentativas e cancelamento.

Nunca registrar tokens, código de login, `Authorization`, `downloadUrl`, `uploadUrl` ou conteúdo de arquivo.

### 9.3 Testes

Seguem a premissa 12: em segundo plano, sem janelas visíveis, só os testes afetados e sem deixar arquivos. Um **servidor HTTP local de teste** simula o OneDrive, sem conta nem internet; para isso, o endereço base precisa ser configurável no teste.

- **Conteúdo:** comparação byte a byte no download, na retomada, no trecho e no envio, com arquivo vazio, sem quebra no fim e UTF-16.
- **Tamanho:** posições acima de 2 GB e 4 GB, com arquivo esparso e dados gerados pelo servidor.
- **Erro na primeira resposta:** 401, 404, 429 e 500 nunca viram conteúdo de arquivo. É o defeito encontrado no componente.
- **Intervalo ignorado:** resposta 200 a um pedido de `Range` é interrompida.
- **Queda e cancelamento** em qualquer ponto: original intacto e parcial nunca aberto.
- **Mudança remota** durante o download, entre a pausa e a retomada e antes do envio.
- **Token:** renovação, revogação e arquivo corrompido. Procurar tokens no log: nenhum pode aparecer.
- **Tela:** resposta durante o download, 30 idiomas e resoluções a partir de 800x600.

O teste final com contas reais, uma pessoal e uma de trabalho, é manual e depende do cadastro. A etapa 1 também precisa de conferência com o cliente OneDrive instalado.

---

## 10. Pendências

**Decisões do usuário**

1. Aprovar a etapa 1 como primeira entrega.
2. Confirmar o cliente próprio em WinInet no lugar do componente.
3. Definir quem será o dono do cadastro no Microsoft Entra (pessoa ou empresa).

**A confirmar durante o trabalho**

- Se o OneDrive entrega a leitura de um arquivo "somente online" aos poucos ou só depois de baixá-lo inteiro. Isso define a precisão do progresso e o efeito do Cancelar na etapa 1.
- Como listar várias contas OneDrive de trabalho no mesmo Windows.
- Qual hash o serviço devolve em cada tipo de conta.
- Se contas de trabalho aceitam `Files.Read` sem administrador na configuração padrão atual.
- O que substitui `sharedWithMe` para arquivos compartilhados por outras pessoas.
- Se o componente Astonsoft permite redistribuição, caso o cliente próprio seja descartado.

**Prioridade:** os itens G1 a G8 de arquivos gigantes estão concluídos, e o G9 só será feito com pedido (`Docs/EVOLUCOES_AI_PENDENTES.md`). O OneDrive não compete mais com eles.

---

## 11. O que mudou nesta revisão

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
| Abrir trecho na quinta posição | Etapa 3 |
| Sem cuidado com operações em pasta | Aviso antes de baixar muitos arquivos "somente online" |
| Prioridade G5 em diante | G1 a G8 concluídos |
| "Não fazer commit a menos que eu peça" | Vale a premissa 16 do `CLAUDE.md` |

---

## 12. Prompt para a próxima sessão

```
Implementar a etapa 1 da integração do OneDrive (pasta local e aviso de arquivo
"somente online"), conforme a seção 4 de Docs/ONEDRIVE_INTEGRACAO_FASTFILE.md.

- Seguir todas as premissas do CLAUDE.md.
- Reaproveitar as units da seção 2; não criar outro padrão de log, erro ou "carregando".
- Antes de codificar, conferir as pendências da seção 10 que afetam a etapa 1.
- Não iniciar as etapas 2 a 5.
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

Do projeto: `CLAUDE.md`, `Docs/REGRA_TRADUCAO_30_IDIOMAS.md`, `Docs/EVOLUCOES_SUGERIDAS_FASTFILE.md`, `Docs/EVOLUCOES_AI_PENDENTES.md`, `src/ARQUITETURA_TECNICA_FASTFILE.md`.
