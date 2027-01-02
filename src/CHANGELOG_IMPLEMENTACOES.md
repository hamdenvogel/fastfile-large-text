# FastFile — Relatório de Implementações

**Data:** 2 de janeiro de 2027  
**Projeto:** FastFile (Delphi 7 / Delphi 10.4.2 Win64)  
**Pasta:** `FileReadThread-2\Src` (host D10: `delphi10_4_2\FastFile\src`)  
**Versão publicada actual:** **`3.0.5.333`** — pastas do OneDrive, Dropbox e Google Drive, e aviso antes de baixar arquivos que estão só na nuvem. A entrega **3.0.5.332**: FastMerge e pedidos à IA mais rápidos; testes escolhidos pelas units alteradas. A entrega **3.0.5.331**: linhas repetidas e textos frequentes em arquivos de qualquer tamanho, detecção de UTF-16 corrigida e mais velocidade. A entrega **3.0.5.330**: correções nas rotinas que gravam arquivos (dividir acima de 4 GB, substituir tudo, dividir por padrão) e mais velocidade. A entrega **3.0.5.329**: mensagens que apareciam em inglês em todos os idiomas, agora traduzidas. A entrega **3.0.5.328**: mensagens de erro padronizadas, log de todas as abas e janelas, e tela livre durante as tarefas. A entrega **3.0.5.327** foi interna: scripts de teste em `tools`. A entrega **3.0.5.326** também foi interna: teste de colar um caminho no FastMerge. A entrega **3.0.5.325**: no FastMerge, Esc durante a procura de caminhos não fecha a aba, mesmo em rede lenta. A entrega **3.0.5.324**: no FastMerge, Esc logo depois de digitar um caminho não fecha mais a aba. A entrega **3.0.5.323**: lista de arquivos já comparados ao lado do programa. A entrega **3.0.5.322**: histórico de edições e `.delta` em pastas próprias, ao lado do programa. A entrega **3.0.5.321**: sessões salvas em pasta própria, `fastfile_sessions`, ao lado do programa. A entrega **3.0.5.320**: preferências do FastMerge e das abas Dividir, Unir e Converter guardadas ao lado do programa, como as demais. A entrega **3.0.5.319** foi interna: cada execução dos testes do FastMerge usa as próprias preferências. A entrega **3.0.5.318**: no FastMerge, desfazer uma gravação perto do começo ou do fim do arquivo devolve a tela exatamente ao lugar de antes. A entrega **3.0.5.317**: botões e campos de todas as telas explicados em um cartão, e opções de exibição em Preferências. As entregas **3.0.5.313–316**: no FastMerge, copiar o texto selecionado não trava mais a tela (316), o mapa de posição marca cada diferença e o clique vai à linha exata (315), os campos de arquivo completam o caminho ao digitar (314) e o mapa de posição rola arrastando (313). A entrega **3.0.5.312** fez o cursor continuar na mesma diferença depois de salvar. A entrega **3.0.5.311** corrigiu o FastMerge com skin. A entrega **3.0.5.310** trouxe o FastMerge com setas entre os painéis, revisão antes de salvar, sessões, diferenças revisadas e aviso de arquivo alterado no disco. As entregas **3.0.5.306** (FastMerge com botões com texto e marca [Modificado]), **3.0.5.305** (FastMerge abre sem nada selecionado), **3.0.5.304** (FastMerge com as mesmas diferenças do WinMerge), **3.0.5.303** (editar várias linhas selecionadas de uma vez), **3.0.5.302** (o programa inteiro em janelas pequenas, 800x600), **3.0.5.301** (converter codificação e fim de linha de vários arquivos ou de uma pasta), **3.0.5.300** (padrão de arquivos novos, conversão em segundo plano e avisos de perda), **3.0.5.292–299** (FastMerge, arquivos recentes, dividir e mesclar, Localizar e Filtro, barra personalizável), **3.0.5.291** (diff de dois arquivos), **3.0.5.281–290** (receitas de macro Python, IA, SQL com join, varreduras paralelas, proteção de arquivos gigantes), **3.0.5.275–280** (UTF-16, ribbon, Recent Files, seleção suave) e anteriores permanecem no histórico, sem repetição.

---

## ★ FastFile 3.0.5.333 (atual) — pastas do OneDrive, Dropbox e Google Drive (02/01/2027)

- **Atalhos:** Arquivo → Pastas sincronizadas da nuvem e um botão na aba Arquivos recentes. As pastas do OneDrive e do Dropbox aparecem também na escolha de pastas do agente e do diagnóstico (`FindCloudFolders` em `uCloudFiles.pas`).
- **Arquivo que está só na nuvem:** antes, a leitura fazia o Windows baixar tudo sem aviso, com a tela parada. Agora o FastFile informa o tamanho, pergunta e baixa com progresso e Cancelar, que responde mesmo com a rede parada (`CloudReady` em `uCloudUi.pas`). Vale para abrir, FastMerge, Compare/Merge, mesclar e reunir partes, converter, agente, diagnóstico e grep. Até 10 MB, baixa sem perguntar.
- **Pastas inteiras:** uma pergunta só, com a quantidade e o tamanho, para incluir ou seguir sem esses arquivos. Comparar pastas e `glob` não baixam nada.
- **Corrigido:** a varredura de pastas pulava todo ponto de reanálise, e por isso podia ignorar arquivos da nuvem. Agora só atalhos e junções são pulados (`IsLinkEntry`).
- **Corrigido:** na aba Arquivos recentes, os botões de baixo não acompanhavam a largura da janela, e Fechar podia ficar cortado.
- **Preferência nova:** perguntar antes de baixar arquivos grandes que estão só na nuvem (`AskCloudDownload`).
- **Limitação:** o disco virtual do Google Drive não informa se o conteúdo já está no computador; a pergunta diz isso.
- **Teste novo:** `CloudFilesTest` registra uma pasta temporária na API de arquivos da nuvem do Windows e cria arquivos "somente online" de verdade: conteúdo byte a byte, cancelamento com a rede parada, falha do serviço, posições acima de 4 GB e os 30 idiomas.
- **Documento:** `Docs/ONEDRIVE_INTEGRACAO_FASTFILE.md` passou a cobrir os três serviços. Login, download e envio direto pelas APIs ainda não existem.

## ★ FastFile 3.0.5.332 — velocidade (01/01/2027)

- **FastMerge:** cada arquivo aberto reservava e zerava 12 MB, mesmo com poucos bytes. Agora a memória de leitura acompanha o tamanho do arquivo (`THdReader.Need`). As partes do `HugeDiffTest` medidas ficaram de 1,7 a 5 vezes mais rápidas.
- **Pedido para a IA:** o texto era montado letra por letra, copiando tudo a cada letra; 500 mil letras passavam de 4 minutos (`JsonEscapeWide`).
- **Testes:** os cinco mais demorados rodam em partes independentes e começam primeiro. `tools/run_tests.ps1 -Changed` roda só os testes das units alteradas (`tools/changed_tests.ps1`), com `-Deep`, `-Since` e `-List`. Os arquivos de 4 GB ficam em pasta compactada.

## ★ FastFile 3.0.5.331 — ferramentas em arquivos acima de 4 GB (01/01/2027)

- **Excluir linhas repetidas e extrair textos frequentes:** motor novo, sem telas, em `uLineStats.pas`. A memória usada tem limite e o resto vai para arquivos temporários. O motor antigo cortava linhas maiores que 2 MB, perdia o BOM, descartava linhas em branco e, em arquivos de até 8 MB, tratava maiúsculas e minúsculas como iguais. Agora as linhas que ficam saem com os mesmos bytes, e linha em branco vale como texto.
- **Codificação:** arquivos com muitos zeros (log pré-alocado, arquivo esparso) eram lidos como UTF-16. Caracteres zerados não contam mais na detecção.
- **Character Code Value:** valor errado acima de 2 GB (posição em 32 bits).
- **Descaracterizar:** os dados das threads ficavam na mesma linha de cache e oito threads podiam ser mais lentas que uma; a busca do fim da janela também ficou mais rápida. Com um antivírus ou o indexador do Windows ainda segurando o arquivo recém-gravado, a rotina espera até 3 segundos em vez de falhar na hora.
- **Contagem e índice em UTF-16/32:** os caracteres sem quebra passam de uma vez (`uProgressiveLineScan.pas`).
- **Testes:** `BigFileToolsTest` (arquivo esparso de 4,1 GB: índice, contagem, linhas repetidas, patch, descaracterizar, FastMerge e UTF-16), novas partes do `RewriteTest` e o modelo comum `uBigTestFile.pas`. Os scripts apagam o que sobrou de execuções anteriores.

## ★ FastFile 3.0.5.330 — rotinas que gravam arquivos (01/01/2027)

- **Corrigido, arquivos acima de 4 GB:** dividir por linhas e em partes iguais podia parar antes do fim e informar sucesso, com partes faltando. O que restava ler era convertido para 32 bits. O mesmo limite estava na contagem de linhas, na contagem exata do Zero Scan, no índice de arquivos UTF-16 e nas ferramentas de `uEmEditorFeatures`.
- **Substituir tudo:** cancelar gravava o arquivo com parte das trocas, e agora o original fica intacto. Texto que se repete (`--`, `aa`) podia ser trocado duas vezes a cada 1 MB. Em UTF-16, a ocorrência precisa começar em um caractere. Sem diferenciar maiúsculas, acentos funcionam em todas as codificações. Em arquivos maiores que a janela de leitura, cada ocorrência refazia a pré-carga de 128 MB e a tarefa parecia travada.
- **Substituir tudo, modo segmentado removido:** ele terminava sempre em erro, porque mantinha o original aberto. A passagem única serve para qualquer tamanho e não perde ocorrências entre duas partes.
- **Dividir por padrão e operações com regex:** UTF-16, acentos, linhas maiores que 4 MB (gravavam fora da memória) e quebras de linha mantidas como no original. Extrair com regex sempre terminava em erro. Expressão inválida mostra a mensagem padrão.
- **Cabeçalho e rodapé das partes:** na codificação do arquivo; em UTF-16 saíam ilegíveis, e o cabeçalho ficava antes do BOM. Cancelar ou falhar não deixa a parte pela metade.
- **Velocidade:** em 4,1 GB, excluir linhas passou de 87 s para 18 s, e mesclar `.delta` de 88 s para 21 s (com a conferência do teste).
- **Testes novos:** `RewriteTest` (resultado comparado byte a byte, com janelas de 64 KB) e `BigFileWriteTest` (arquivo esparso de 4,1 GB, com linhas em volta de 2 GB e de 4 GB).

## ★ FastFile 3.0.5.329 — traduções que faltavam e testes do FastMerge (01/01/2027)

- **Corrigido:** apareciam em inglês em todos os idiomas: "Pesquisando no arquivo..." do FastMerge (na espera e no log), linha longa demais para editar, busca que exige diferenciar maiúsculas, posição ainda não indexada, falha ao ler linhas para exportar e o nome da operação "teste".
- **Técnico:** `Edit.LineTooLong`, `Find.NeedCase` e `test` em `uI18nAppLog`; as outras usam textos que já existiam.
- **Testes, falhas ocasionais do `DiffPanelTest`:** as partes dividiam o mesmo `DiffPairs.txt`, e agora cada uma roda na sua pasta; a parte `session` dependia do foco do Windows; `merge` não esperava o antivírus ou o indexador soltar o arquivo; em `cancel`, a busca às vezes terminava antes do cancelamento. `cancel` mede tempos e passou a rodar sozinha, no fim.

## ★ FastFile 3.0.5.328 — mensagens de erro, log comum e esperas (01/01/2027)

- **Mensagens de erro:** uma frase curta no idioma da tela (não encontrado, acesso negado, em uso, disco cheio, rede, memória, leitura/gravação ou geral), com o caminho para o detalhe. Classe, endereço e texto do Windows vão só para o log.
- **Log comum:** **Ajuda > Ver log** e **Ver log...** no menu de contexto de cada aba. Registra operações, tempo, resultado, avisos e erros; filtra por aba e por problemas; copia, limpa e abre a pasta. Nunca guarda o conteúdo dos arquivos. Em disco (`fastfile_temp\FastFile.log`), só com a opção de Preferências, desligada de início.
- **Erros contornados em silêncio:** 178 pontos que não deixavam rastro agora registram no log.
- **Eventos durante as tarefas:** com o "carregando" na tela, cliques, teclas, roda do mouse e fechar são descartados; mover e minimizar continuam, e Esc vale como Cancelar.
- **Corrigido, perda de dados em arquivos acima de 128 MB:** ao excluir, editar ou mesclar linhas, a linha que ficava entre duas janelas de leitura (a cada 128 a 512 MB, conforme o tamanho do arquivo) podia perder o começo. Vale para as três rotinas que regravam o arquivo inteiro: `BatchDeleteLinesByMMF`, `TEditFileThread` e `TMergeDeltaThread`. Linhas maiores que a janela também são tratadas.
- **Excluir linhas:** pode ser cancelado; o arquivo só é trocado no fim, e a lista continua na tela. Muito mais rápido: 775 MB e 15 milhões de linhas em 11 s, antes cerca de 4 min.
- **Exportar para a aba:** usa o "carregando" padrão, com Cancelar. **Corrigido:** saía a linha seguinte à marcada.
- **Sem pausas:** lista de pastas em Selecionar pasta, limpeza do histórico, prévia da mesclagem por regra, Extrair em textos grandes e parada das macros e do assistente Python.
- **Configurações:** cada arquivo que falta é recriado com o valor padrão, sem depender dos outros; se a pasta não permitir gravar, o programa avisa e usa os padrões. `DiffMerge.ini`, `ToolTabs.ini` e as preferências do `ASkin.ini` também.
- **Técnico:** `uAppErrors`, `uAppLog`, `uInputGuard`, `uAsyncWork`, `uI18nAppLog` (17 textos em 30 idiomas) e `ShowAppLog` (`uFastMergeDlgs`).
- **Testes:** `AppLogTest`, que inclui excluir, editar e mesclar com janelas de 64 KB (`MMFTestViewChunk`), para a borda cair no meio de muitas linhas.

## ★ FastFile 3.0.5.327 — scripts de teste em `tools` (01/01/2027)

- **`tools\build_test.cmd NomeDoTeste`:** compila um teste de `tests\agent` ou `tests\i18ndump`.
- **`tools\run_diffpanel_tests.ps1`:** compila o `DiffPanelTest` e roda as partes em paralelo, com resumo no fim. Aceita `-Parts`, `-Parallel`, `-TimeoutSec` e `-NoBuild`. A lista de partes vem do fonte.
- **`tests\i18ndump\build_tests.cmd`:** passou a incluir o `SettingsPathTest`.
- Nada muda para o usuário.

## ★ FastFile 3.0.5.326 — teste de colar um caminho no FastMerge (01/01/2027)

- **Testes:** a parte `paths` do `DiffPanelTest` cobre o Ctrl+V nos campos de arquivo: colar abre a lista de sugestões, e um Esc antes de ela abrir só desiste da procura. O texto é fornecido pelo próprio teste; a área de transferência do computador não é lida nem alterada.
- **Falhas ocasionais:** uma tecla de quem usa o computador, como Shift, chegando à janela do teste muda o resultado do Esc. O roteiro recomeça quando há uso do teclado ou do mouse, e cada falha mostra o texto, o foco e as teclas pressionadas.
- Nada muda para o usuário.

## ★ FastFile 3.0.5.325 — FastMerge: Esc nos campos de arquivo em rede lenta (01/01/2027)

- **Corrigido:** o primeiro Esc só desistia da lista de sugestões até 1 segundo depois da última letra; em rede mais lenta, ele ainda fechava a aba. Agora o programa sabe se a procura continua em andamento, sem limite de tempo: o primeiro Esc desiste dela, a lista não abre atrasada, e o seguinte fecha a aba.
- **Colar um caminho** (Ctrl+V) conta como digitar.
- **Sem travar:** a procura continua em outra thread; fechar a aba no meio dela não espera a rede.
- **Técnico:** `TPathNames` (`uPathEdit.pas`), entre o autocompletar do Windows e a lista de nomes (`IEnumString` e `IACList2`).
- **Testes:** parte `paths` do `DiffPanelTest`, com rede lenta simulada (`TEdit.SlowMs`).

## ★ FastFile 3.0.5.324 — FastMerge: Esc nos campos de arquivo (01/01/2027)

- **Corrigido:** quem procura as sugestões de caminho é o Windows, e a lista demora um pouco para abrir, mais ainda em rede ou pasta grande. Um Esc nesse intervalo fechava a aba. Agora, até 1 segundo depois da última letra, o primeiro Esc só desiste da lista; o seguinte fecha a aba.
- **Técnico:** `Searching` e `PATH_SEARCH_MS` (`uPathEdit.pas`).
- **Testes:** a parte `paths` do `DiffPanelTest` falhava às vezes porque o Windows só abre a lista no campo com foco, e outro programa vinha para a frente. Agora ela percebe isso e recomeça o roteiro. Casos novos para o Esc antes de a lista abrir.

## ★ FastFile 3.0.5.323 — lista de arquivos já comparados fora de `fastfile_temp` (01/01/2027)

- **Mudou de lugar:** `DiffPairs.txt`, a lista que o FastMerge oferece no botão **▼** de cada lado, fica ao lado do `FastFile.exe`. A existente é movida ao abrir o programa.
- **Limpar a lista** apaga também uma cópia antiga que tenha sobrado em `fastfile_temp`, para ela não voltar.
- **Continuam em `fastfile_temp`:** índices de linhas, logs e cópias de trabalho.
- **Técnico:** `DIFF_PAIRS_FILE` (`UnConsts.pas`), `uDiffVersions.pas` e `FastFileMoveKeptFilesOutOfTemp` (`uFastFilePaths.pas`).
- **Testes:** `SettingsPathTest`, `MruFileTest` e `DiffPanelTest`.

## ★ FastFile 3.0.5.322 — histórico de edições e `.delta` fora de `fastfile_temp` (01/01/2027)

- **Histórico de edições:** a pasta `FastFileSessionHistory` passou para o lado do `FastFile.exe`.
- **`.delta`** (linhas digitadas na aba Unir linhas): passaram para `fastfile_deltas`, também ao lado do programa.
- **Nada se perde:** tudo é movido ao abrir o programa. A pasta do histórico muda inteira ou não muda: se algum arquivo dela estiver em uso, ela continua valendo onde está até a próxima abertura. Havendo arquivos repetidos nos dois lugares, valem os novos, e os antigos ficam onde estão.
- **Continuam em `fastfile_temp`:** índices de linhas, logs, cópias de trabalho e a lista de arquivos já comparados.
- **Técnico:** `FASTFILE_DELTAS_DIR` (`UnConsts.pas`); `EnsureFastFileSessionHistoryDir`, `FastFileDeltaPath` e `FastFileMoveKeptFilesOutOfTemp` (`uFastFilePaths.pas`).
- **Testes:** `SettingsPathTest`, `MruFileTest`, `MultiEditTest` e `AgentBigWriteTest`.

## ★ FastFile 3.0.5.321 — sessões salvas fora de `fastfile_temp` (01/01/2027)

- **Pasta própria:** as sessões (`.ffsession`: linha, filtro, marcadores, codificação) passaram de `fastfile_temp` para `fastfile_sessions`, ao lado do `FastFile.exe`.
- **Nada se perde:** ao abrir, o programa move todas as sessões de uma vez, e também o `DiffMerge.ini` e o `ToolTabs.ini`, que antes só saíam de lá quando a tela deles abria. Uma sessão em uso por outro programa continua valendo onde está e é movida depois. Se a mesma sessão existir nos dois lugares, vale a da pasta nova, e a antiga fica onde está.
- **Continuam em `fastfile_temp`:** índices de linhas, histórico de edições, deltas, logs e a lista de arquivos já comparados.
- **Técnico:** `FASTFILE_SESSIONS_DIR` (`UnConsts.pas`), `FastFileSessionPath` e `FastFileMoveKeptFilesOutOfTemp` (`uFastFilePaths.pas`), chamada em `TfrmMain.FormCreate`.
- **Testes:** `SettingsPathTest`.

## ★ FastFile 3.0.5.320 — preferências ao lado do programa (01/01/2027)

- **Mudou de lugar:** `DiffMerge.ini` (FastMerge) e `ToolTabs.ini` (abas Dividir, Unir e Converter) saíram de `fastfile_temp` e ficam ao lado do `FastFile.exe`, como os outros `.ini`. Limpar `fastfile_temp` não apaga mais essas escolhas.
- **Nada se perde:** o arquivo que já existe em `fastfile_temp` é movido na primeira vez que a tela correspondente abre. Se outro programa o estiver usando, continua valendo onde está e é movido depois. Se já houver um ao lado do programa, vale esse.
- **Técnico:** `FastFileSettingsPath` (`uFastFilePaths.pas`), usada por `uDiffMergePanel.pas` e `uToolTabUi.pas`.
- **Testes:** `SettingsPathTest` (novo).

## ★ FastFile 3.0.5.319 — testes do FastMerge com preferências próprias (01/01/2027)

- **Corrigido no teste:** o `DiffPanelTest` desliga a revisão antes de salvar e gravava isso em `fastfile_temp/DiffMerge.ini`, comum a todas as execuções; a seguinte, ou outra em paralelo, falhava em "review is on by default". Agora cada execução usa um arquivo na própria pasta, que é recriada no início, mesmo depois de uma execução interrompida.
- **Técnico:** `TDiffMergePanel.PrefsFile` (`uDiffMergePanel.pas`); vazio, como no programa, continua sendo `fastfile_temp/DiffMerge.ini`. Nada muda para o usuário.

## ★ FastFile 3.0.5.318 — FastMerge: desfazer a gravação volta à mesma posição da tela (01/01/2027)

- **Corrigido:** quando salvar tirava ou incluía linhas perto do começo ou do fim do arquivo, a borda do arquivo mudava a altura do cursor na tela; ao desfazer, o cursor voltava à linha certa, mas a tela ficava algumas linhas deslocada. Agora a altura original é lembrada e volta ao desfazer ou refazer. Só a rolagem era afetada, nunca os dados gravados.
- **Quem rolou ou moveu o cursor depois de salvar** continua onde está: a altura lembrada só vale se nada mudou.
- **Técnico:** `TDiffMergeView.KeepPlace` e `BackToPlace` (`uDiffMergeView.pas`); sem custo que dependa do tamanho do arquivo.
- **Testes:** parte `top` (nova) do `DiffPanelTest`, que também aceita outra semente no segundo parâmetro (`DiffPanelTest place1 8`). Resolve as 4 falhas de altura (`undo` e `all undone`, casos 10 e 34) da execução completa.

## ★ FastFile 3.0.5.317 — cartão que explica os controles e opções em Preferências (01/01/2027)

- **Cartão em todas as telas:** parar o mouse em um botão ou campo abre o mesmo cartão da lista de recentes: ícone do próprio botão, nome, o que faz e atalho. Não abre quando só repetiria o que o botão já mostra, nem em controles sem explicação.
- **Textos novos:** botões da barra principal (antes a dica só dizia o atalho), skin, escala, Desenvolvedor IA e "Carregar o conteúdo atual" em Unir linhas.
- **"Dicas das linhas" saiu da tela** e virou duas opções em **Opções > Preferências**: a linha inteira quando o mouse para sobre ela (padrão desligado, mantém a escolha de antes) e a explicação dos botões e campos (padrão ligado). Antes, uma só caixa controlava as duas coisas.
- **Linha inteira:** também usa o cartão e fecha quando a lista rola ou o mouse sai da linha.
- **Quebra de linha e Assistente IA:** continuam na tela e também em Preferências. A quebra de linha agora é lembrada entre aberturas e vale para todo arquivo; **Carregar sessão** ainda traz a da sessão salva.
- **Corrigido em árabe e hebraico:** as dicas dos controles nunca abriam, porque a janela era travada e repintada inteira a cada 400 ms; agora só quando há algo novo a espelhar (`NeedsPass`, `uBidiLayout.pas`).
- **Corrigido:** as dicas de busca, início e fim da aba Ler ficavam em inglês; e o exemplo de data de Preferências mostrava "Â·".
- **Menu de dicas:** desativar as dicas continua desligando os cartões dos controles.
- **30 idiomas**, direita para esquerda incluído; F1 `FF_HELP.RecentFeaturesBlock22`.
- **Técnico:** `uHintCard.pas` (novo, chamado por `Application.OnShowHint`), `uMruIconTip.pas`, `uI18nHintCards.pas`, `uUserPrefs.pas` (`[UIPrefs]`: `ShowControlHints`, `ShowLineHoverHints`, `WordWrap`, `ShowAssistantPanel`).
- **Testes:** `HintCardTest` (novo) e `MruFileTest`.

## ★ FastFile 3.0.5.316 — FastMerge: copiar a seleção em segundo plano (31/12/2026)

- **Copiar (Ctrl+C):** ler e juntar o texto roda em thread, com porcentagem e **Cancelar**; cancelar mantém o que já estava na área de transferência. Antes, tudo rodava na tela.
- **Linhas que só existem do outro lado:** o bloco é pulado de uma vez, em vez de linha por linha.
- **Limites:** o número de linhas de Preferências (padrão 500, máximo 20.000) e 50 milhões de caracteres; ao parar no limite, a linha de estado diz quantas linhas foram copiadas.
- **Medido:** 20.000 linhas de 2.000 caracteres em 343 ms, com a tela parada no máximo 62 ms.
- **Medido com dois arquivos esparsos de 200 GB** (18 milhões de linhas, 4 diferenças, NVMe): comparar em 5 min 58 s, com pico de 427 MB de memória e a tela parada no máximo 63 ms; ir de uma diferença a outra em até 62 ms; arrastar o mapa a 43 ms por passo; salvar uma diferença do mesmo tamanho em 0,3 s. Arquivos cheios desse tamanho não foram medidos.
- **Técnico:** `CopyText`/`ReadCopy` (`uDiffMergePanel.pas`), `SelectRows` (`uDiffMergeView.pas`).
- **Testes:** `DiffPanelTest` parte `copy`.

## ★ FastFile 3.0.5.315 — FastMerge: diferenças marcadas no mapa (31/12/2026)

- **Marcas:** cada diferença isolada tem pelo menos 3 pontos de altura no mapa, que ficou mais largo; antes, uma linha em um arquivo grande era um traço de 1 ponto. Entre diferenças vizinhas continua um vão, e a atual fica por cima.
- **Clique:** em cima da marca (ou até 2 pontos ao lado), vai exatamente à diferença; fora dela, à linha proporcional. O arraste só começa depois de alguns pontos, para o tremor da mão não tirar a tela do lugar.
- **Mouse em cima:** cursor de mão e "Diferença X de Y" na linha de estado.
- **Técnico:** `LoadMarks`/`MapRowAt` (`uDiffMergeView.pas`), com busca binária por ponto do mapa: o custo não depende do tamanho do arquivo.
- **Testes:** `DiffPanelTest` parte `marks`.
- **Sync:** `APPLICATION_VERSION` **3.0.5.315**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock21`, ampliado) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.314 — FastMerge: rolagem rápida e autocompletar dos caminhos (31/12/2026)

- **3.0.5.314 — Autocompletar:** os dois campos de arquivo sugerem pastas e arquivos com o caminho completo, como no WinMerge. As setas escolhem, **Enter** compara, **Esc** fecha só a lista; **Enter** em uma pasta entra nela. Quem procura os nomes é o Windows, em outra thread.
- **3.0.5.313 — Mapa de posição:** arrastar no mapa à esquerda rola a tela, como a barra de rolagem; antes, só o clique funcionava. O cursor não sai do lugar durante o arraste.
- **3.0.5.313 — Velocidade:** cada salto lia 8 MB de cada arquivo; agora lê blocos de 256 KB. Mapa, barra e roda do mouse desenham na hora. Medido com dois arquivos de 2,76 GB: de 17 ms para 9 ms por salto.
- **Técnico:** `uPathEdit.pas` (`IAutoComplete2`, `ACListISF`); `ScrollTo`/`FMapDrag` (`uDiffMergeView.pas`); `THdReader.Chunk` (`uHugeDiff.pas`).
- **Testes:** `DiffPanelTest` partes `map` e `paths`; `map <arquivo1> <arquivo2>` mede com arquivos reais.
- **Sync:** `APPLICATION_VERSION` **3.0.5.314**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock21`, em `uI18nMergeFlow`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.312 — FastMerge: o cursor fica na mesma diferença depois de salvar (31/12/2026)

- **Depois de salvar:** o cursor, a seleção e a altura da tela acompanham as linhas, mesmo quando a gravação elimina ou acrescenta linhas acima. Antes, o cursor ficava no mesmo número de linha da tela e perdia a diferença atual.
- **Desfazer e refazer a gravação:** mesma regra.
- **Quando a gravação exige comparar de novo:** ao terminar, a tela volta ao lugar, a não ser que o usuário já tenha escolhido outra linha.
- **Técnico:** `THdSpot`/`Spots` (`uHugeDiff.pas`) seguem três lugares durante a gravação, com busca binária; `KeepPlace`/`BackToPlace` (`uDiffMergeView.pas`).
- **Testes:** `DiffPanelTest` partes `place1` a `place5`.

## ★ FastFile 3.0.5.311 — FastMerge: correções vistas no programa com skin (31/12/2026)

- **Cores:** a marca **[Modificado]** e a faixa de arquivo alterado no disco perdiam o fundo com o skin; agora se desenham sozinhas (`TDiffTag`, `TDiffNotice`).
- **Sessão:** ao abrir, o foco vai para os painéis; Espaço, F7 e F8 valem na hora.
- **Revisão antes de salvar:** as caixinhas marcada e desmarcada têm o mesmo tamanho.
- **Verificação:** sessão e revisão testadas no executável com skin e, no motor, com dois arquivos de 2,4 GB.

## ★ FastFile 3.0.5.310 — FastMerge: setas, revisão, sessões, revisadas e aviso de disco (31/12/2026)

- **3.0.5.307 — Setas entre os painéis:** ◄ e ► ao lado de cada diferença copiam com um clique, sem selecionar antes e sem rolar a tela. Depois de copiada, um ✕ desfaz só aquela cópia.
- **3.0.5.307 — Revisão antes de salvar:** lista virtual com lado, linha, tipo, antes e depois. O que for desmarcado não é gravado e continua pendente. Pode ser desligada em Opções. Se a gravação exigir comparar de novo, as decisões que ficaram voltam sozinhas.
- **3.0.5.308 — Sessões (`.ffmerge`):** Ferramentas > Salvar sessão guarda a comparação, as decisões não salvas, as linhas editadas, as marcas de revisada e a base de três arquivos. Abrir a sessão (ou soltar o arquivo na tela) continua sem comparar de novo. O arquivo tem soma de conferência; se um dos arquivos comparados mudou, o programa diz qual e não abre nada.
- **3.0.5.309 — Diferenças revisadas:** Espaço ou o ✓ entre os painéis marca e vai para a próxima; progresso na linha de estado; menu **2 / 15 ▾** para ocultar as revisadas ou limpar as marcas. As marcas continuam ao comparar de novo os mesmos arquivos.
- **3.0.5.310 — Aviso de arquivo alterado no disco:** faixa com **Comparar de novo** e **Ignorar**. Lê só tamanho e data, em thread própria.
- **Tradução:** "Arquivo direito" em árabe e hebraico dizia "arquivo correto"; corrigido.
- **Desempenho:** com 1 milhão de diferenças, revisar, salvar e abrir a sessão levam menos de 1 s cada (parte `big` do `DiffPanelTest`).
- **Verificação:** partes novas do `DiffPanelTest`: `gutter`, `review1`–`review5`, `session`, `seen`, `disk` e `big`.
- **Sync:** `APPLICATION_VERSION` **3.0.5.310**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock20`, em `uI18nMergeFlow`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.306 — FastMerge: navegação mais clara e marca [Modificado] (31/12/2026)

- **Botões com texto:** Anterior, Próxima, Copiar para a esquerda, Copiar para a direita, Desfazer, Refazer e Trocar os lados. Antes eram só símbolos, e a descrição sumia com as dicas do programa desligadas.
- **Menos botões:** dos dez de navegar e copiar ficaram seis. **2 / 15 ▾** mostra a diferença atual e o total e leva à primeira ou à última. **Copiar mais ▾** reúne copiar e ir para a próxima, copiar só as linhas selecionadas e copiar tudo. Os atalhos não mudaram.
- **Linha de estado:** explica o botão sob o mouse, também com as dicas desligadas. Copiar sem uma diferença selecionada agora avisa o que fazer.
- **[Modificado] – arquivo:** marca em destaque acima de cada lado com alterações por salvar. Some ao salvar ou desfazer.
- **Janelas estreitas:** os grupos de botões não se dividem ao quebrar a linha; Desfazer, Refazer e Trocar ficam só com o símbolo quando falta espaço.
- **Verificação:** parte `toolbar` do `DiffPanelTest` (nova), nos 30 idiomas e em 4 larguras.
- **Sync:** `APPLICATION_VERSION` **3.0.5.306**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock19`, em `uI18nMergeAlign`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.305 — FastMerge abre sem nada selecionado (30/12/2026)

- **Ao comparar:** a tela fica no começo do arquivo, sem diferença atual, como no WinMerge. Todas aparecem em amarelo até um clique ou uma navegação (F7/F8, Alt+setas, legenda).
- **Opções > Ir para a primeira diferença ao comparar:** volta ao jeito anterior. Vem desligada e fica guardada entre sessões.
- **Limpar seleção (Ctrl+D):** em Opções e no botão direito. Tira a seleção de linhas e a diferença atual, sem sair do lugar.
- **Sem seleção:** os botões ◄ e ► e Ctrl+C não fazem nada; Ctrl+Alt+← / → vai para a próxima diferença sem copiar.
- **Verificação:** parte `select` do `DiffPanelTest` (nova).
- **Sync:** `APPLICATION_VERSION` **3.0.5.305**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock18`, em `uI18nMergeAlign`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.304 — FastMerge igual ao WinMerge (30/12/2026)

- **Corrigido:** entre linhas repetidas, o FastMerge podia mostrar as diferenças em lugares diferentes do WinMerge. Exemplo: 2 linhas inseridas à direita e 2 removidas à esquerda apareciam como 1 inserida, 1 alterada e 1 sem par. O alinhamento próprio deu lugar ao algoritmo do GNU diff, o mesmo do WinMerge.
- **Destaque dentro da linha:** em códigos longos sem espaços, um trecho só, do primeiro ao último caractere trocado, como no WinMerge. Antes, cada campo trocado tinha o seu.
- **O que muda na tela:** uma linha editada no meio de linhas idênticas pode aparecer como removida num ponto e inserida em outro. É o que o WinMerge mostra; a versão 3.0.5.297 tentava evitar isso.
- **Arquivos grandes:** até 64 MB por lado, a comparação é feita de uma vez. Acima disso, segue por janelas, com memória limitada; em trechos muito repetitivos, um bloco ou outro ainda pode ficar deslocado em relação ao WinMerge.
- **Velocidade:** dois arquivos de 2,9 GB em cerca de 4 s, como antes. Arquivos com quase tudo diferente e poucos valores repetidos levam mais tempo (700 mil linhas: de 0,7 s para 3,8 s), e **Esc** cancela na hora.
- **Verificação:** respostas do próprio WinMerge 2.16 guardadas em `tests/agent/ref/winmerge_pairs.txt` e conferidas pelo `HugeDiffTest`. Além disso, 1560 pares aleatórios comparados com o GNU diff, sem divergência. `HugeDiffTest pairs <pasta>` lista as diferenças de vários pares.
- **Sync:** `APPLICATION_VERSION` **3.0.5.304**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock17`, em `uI18nMergeAlign`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.303 — Editar várias linhas de uma vez (30/12/2026)

- **Editar linhas selecionadas (Ctrl+Shift+Y):** no botão direito da lista, em **Ferramentas > Linhas** e no botão **Editar linhas**. As linhas podem ser seguidas ou salteadas.
- **Editor:** cada linha mostra o seu número no arquivo. Linhas a mais ou a menos são contadas enquanto se digita. Antes de gravar, uma prévia mostra o antes e o depois.
- **Limite próprio:** **Opções > Preferências > Limites de linhas**, com padrão **100** e faixa de 1 a 10000; um valor fora da faixa é recusado com aviso. Antes, valia o limite geral de 1000 linhas, que continua para copiar, limpar, exportar e perguntar à IA.
- **Arquivos grandes:** todas as linhas são gravadas em uma só passada, com um único desfazer. Na abertura instantânea (Zero Scan) o arquivo não é mais regravado inteiro.
- **Proteção:** antes de abrir o editor são verificados arquivo somente leitura, índice, mudança externa e codificação. Linhas com mais de 256 KB ou com caracteres de controle, e seleções acima de 16 MB, são recusadas, sem gravar texto cortado. Caracteres que não cabem na codificação do arquivo são avisados.
- **Corrigido:**
  - O desfazer dessas edições dizia que linhas coladas seriam removidas.
  - Cancelar a gravação de várias linhas deixava o arquivo fechado.
  - Nos temas escuros, o texto do editor de linha ficava quase ilegível.
  - A prévia das alterações tinha uma grande área vazia no alto.
  - Os avisos de valor inválido nas Preferências tinham o título em inglês.
- **Verificação:** `MultiEditTest` (novo): gravar e desfazer em ANSI, UTF-8 e UTF-16, com CRLF e LF, textos nos 30 idiomas e a tela em inglês, português, alemão e árabe. No programa: editar, desfazer e refazer 4 linhas de um arquivo de 6 milhões de linhas na abertura instantânea, comparando os bytes. Não foi testado com um arquivo de 50 GB ou mais.
- **Sync:** `APPLICATION_VERSION` **3.0.5.303**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock16`, em `uI18nMultiEdit`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.302 — Janelas pequenas, a partir de 800x600 (30/12/2026)

- **Barras compactas:** em janelas baixas, a faixa de botões fica sem os ícones grandes e a barra do arquivo ocupa menos linhas. Em janelas maiores nada muda.
- **Abas e painéis:** o que não cabe rola, e nada fica cortado:
  - **Assistente IA:** a pergunta, os botões e a resposta não apareciam em janelas baixas. Agora o painel rola e vai até a resposta ao enviar.
  - **Agente IA:** as ações que não cabem vão para o menu **Mais**.
  - **Desenvolvedor IA**, **Diagnóstico**, **Histórico**, **Dividir**, **Localizar arquivos**, **Tail** e **Macro Python**: rolagem, textos em duas linhas e botões que mudam de linha.
  - **Painéis laterais:** quando não sobra lugar para a lista do arquivo, abrir um painel fecha o assistente; abrir o assistente fecha o Tail ou a Macro Python. A preferência de abrir o assistente ao iniciar não muda.
  - **Tail:** os exemplos só abrem sozinhos se a lista do arquivo continuar com espaço.
- **Diálogos:** Localizar e substituir, Descaracterizar dados, limite de tamanho e contagens se ajustam ao texto de cada idioma.
- **Barra de status e registro de tempo:** textos longos terminam em "…", com o texto inteiro na dica.
- **Da direita para a esquerda (árabe, hebraico):** o conteúdo com rolagem e os rótulos criados depois não saem mais do lugar.
- **Corrigido:**
  - Abrir um arquivo pequeno em janela pequena podia travar a tela por cerca de 25 s.
  - No modo CSV, os arquivos de abertura instantânea mostravam a linha inteira na primeira coluna.
  - Acentos que faltavam em textos em português e alemão.
- **Verificação:** abas e diálogos abertos com área de trabalho simulada de 800x560 e, em português, também de 1024x728 e em janela maximizada. Idiomas vistos em imagem: português e, no todo ou em parte, alemão, árabe, russo, grego, vietnamita e hindi. Não foi usado um monitor real de 800x600.
- **Sync:** `APPLICATION_VERSION` **3.0.5.302**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock15`, em `uI18nSmallScreen`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.301 — Converter vários arquivos, prévia e cópia `.bak` (30/12/2026)

- **Converter codificação e final de linha (Ctrl+Alt+F)**, em **Editar**, **Ferramentas** e nos menus da barra de status (`uConvertTab`, motor em `uConvertBatch`):
  - Aceita arquivos ou uma pasta, com subpastas e máscara; também arrastando. Arquivos binários são reconhecidos e ficam de fora.
  - Codificação e fim de linha na mesma passada. A codificação atual é detectada ou escolhida; um BOM vale sempre mais.
  - Substitui os originais, com cópia `.bak` opcional (`.bak2`, `.bak3`… se já existir), ou grava em outra pasta, mantendo as subpastas.
  - Mostra o resultado de cada arquivo e salva um **relatório CSV**. Um arquivo com erro não interrompe os outros.
  - Arquivos grandes são convertidos um por vez, com porcentagem e **Cancelar**; os pequenos (até 2 MB), em paralelo.
  - O arquivo aberto também pode ser convertido: reabre sozinho.
- **Prévia:** codificação, contagem de CRLF, LF e CR, e as linhas que perderiam caracteres, com o número da linha e os caracteres. Não grava nada.
- **Perda de caracteres:** por padrão o arquivo não é alterado e a tela diz quantos caracteres seriam perdidos.
- **Conversão rápida pelo menu:** opção de manter a cópia `.bak`; o aviso de perda mostra as primeiras linhas afetadas.
- **Novo arquivo (Ctrl+N):** janela própria com nome, codificação e fim de linha, e a opção de usá-los como padrão.
- **Finais de linha misturados:** um aviso acima da barra de status, uma vez por arquivo, indica onde corrigir. A detecção lê trechos espalhados pelo arquivo, e não só o começo.
- **Corrigido:**
  - Com o padrão em CR, uma linha inserida em arquivo de quebras misturadas podia se juntar à seguinte.
  - A aba Mesclar arquivos mostrava o padrão, e não "mistos", nesses arquivos.
- **Medido (NVMe, 8 núcleos):** 400 arquivos pequenos em cerca de 1 s; 2 GB de CRLF para LF em 8,5 s e de UTF-8 para ANSI em 11,9 s. Arquivos de 50 e 200 GB não foram medidos.
- **Testes:** `ConvertBatchTest` (novo) e a tela nova em `ToolTabsTest`, em todos os idiomas e em vários tamanhos.
- **Sync:** `APPLICATION_VERSION` **3.0.5.301**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock14`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.300 — Codificação e fim de linha (30/12/2026)

- **Arquivos novos (Ctrl+N):** a codificação e o fim de linha de **Opções** agora valem de fato. Antes, o fim de linha era sempre LF, "UTF-8" e "UTF-8 BOM" criavam o mesmo arquivo, e gravar a primeira linha de um arquivo vazio dava erro. O arquivo vazio abre com uma linha pronta para editar.
- **Codificação padrão:** também **UTF-16 LE/BE**, **conjuntos de caracteres** por região e **ANSI** com o nome da página de código do Windows. **Usar também em arquivos existentes só com ASCII** vem desligado; não vale para UTF-16.
- **Converter codificação ou fim de linha:**
  - Roda em segundo plano, em todos os núcleos, com porcentagem e **Cancelar**. A memória não cresce com o tamanho do arquivo.
  - Grava numa cópia ao lado do arquivo e só troca no fim. Cancelar, falhar ou faltar espaço mantém o original.
  - Avisa antes de trocar se houver caracteres sem equivalente ou trechos inválidos: quantidade e primeira linha.
  - Na abertura instantânea, o arquivo reabre sem reindexar, se não houver edições a desfazer.
- **Editar:** um caractere que a codificação do arquivo não tem é recusado, com o caminho para converter. Antes virava "?". Também é recusado gravar com uma visualização incompatível com o arquivo.
- **Corrigido:**
  - O BOM sumia, ou ia para o meio do arquivo, ao editar, inserir ou excluir a linha 1.
  - Acento só depois dos primeiros 16 KB fazia o arquivo UTF-8 abrir como ANSI.
  - Caracteres de 2 a 4 bytes na divisa dos blocos eram danificados na conversão (Shift-JIS, GBK, GB18030, pares substitutos).
  - Linhas de UTF-16 LE e UTF-32 LE apareciam embaralhadas depois de editar ou converter.
  - Ir para uma posição acima de 2 GB podia calcular errado o início da linha.
  - UTF-32: 2 milhões de caracteres levavam 291 s para converter.
- **Medido (NVMe, 8 núcleos):** 2 GB de UTF-8 para ANSI em 9,3 s, CRLF para LF em 12,5 s e UTF-8 para UTF-16 em 34,8 s, limitado pelo disco. Na tela, um arquivo de 3 GB. Arquivos de 50 e 200 GB não foram medidos.
- **Idiomas:** textos novos nos **30 idiomas**; nomes dos conjuntos de caracteres traduzidos; acentos que faltavam nesses menus em 10 idiomas; "TB" estava como "tuberculose" em chinês.
- **Testes:** `EncodingTest` (novo): todas as codificações do menu, nos dois sentidos, comparadas byte a byte com a RTL. Duas verificações de `DiffPanelTest` deixaram de depender da ordem das partes.
- **Sync:** `APPLICATION_VERSION` **3.0.5.300**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock13`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.299 (interna) — FastMerge: limpar, exportar só as diferenças e relatório mais rápido (29/12/2026)

- **Limpar**, ao lado de Comparar: volta a tela ao início (arquivos, diferenças, resultado por chave, regras, filtro e busca). Pergunta se houver alterações por salvar. Nenhum arquivo muda no disco; as preferências e o log ficam. Também encerra a possibilidade de desfazer gravações.
- **Ferramentas → Exportar somente as diferenças** (também no botão direito): lado esquerdo, direito, ambos em um arquivo ou um arquivo para cada lado; por tipo (alterada, só na esquerda, só na direita, movida, conflito, ignorada), com a contagem de linhas.
  - Formatos: só as linhas, como estão no arquivo; linhas com tipo, lado e número; CSV.
  - O tipo é por linha: num bloco alterado, as linhas sem par contam como só daquele lado.
  - Cancelar ou falhar não toca no arquivo que já existia.
- **Relatório (patch):** 1,2 GB de 37 s para 3,4 s; com 2 milhões de diferenças, de 45 s para 13 s. Mesmo conteúdo.
- **Mesclar por regra com texto:** de 30 s para 7 s em 1,2 GB de diferenças. Mesmo resultado.
- O progresso dos dois agora é em bytes: um único bloco de vários GB não fica mais parado em 0%.
- **Resumo com IA:** em linhas longas, mostra o trecho onde elas diferem, e não só o começo. Lê no máximo 1 MB por amostra, mesmo com linhas enormes.
- **Correção:** comparar de novo, saindo do resultado por chave, podia dar erro ao redesenhar a tela.
- Textos nos **30 idiomas**. Testes novos: `HugeDiffTest export`, `DiffPanelTest export | clear`.

## ★ FastFile 3.0.5.298 (interna) — FastMerge: mais rápido, cancelar, desfazer gravação e log (29/12/2026)

- **Comparar por chave, cerca de 6 vezes mais rápido:** usa todos os núcleos. Dois arquivos de 200 MB: de 3,05 s para cerca de 0,5 s. Dois arquivos de 5 GB: 19,6 s (522 MB/s).
- **Menos disco e memória nessa comparação:** com pouca memória livre, lê os arquivos duas vezes e guarda só os registros que importam. A pasta temporária só é usada se ainda assim faltar memória. Limite por arquivo: 2 TB.
- **Aplicar patch:** cerca de 2 vezes mais rápido (350 MB: de 1,1 s para 0,57 s). Trechos intactos são copiados em blocos.
- **Cancelar:** botão ao lado da barra de progresso em comparar, comparar por chave, localizar, salvar, exportar, regra, três vias, patch e desfazer gravação. **Esc** cancela primeiro; só fecha a aba se nada estiver em andamento.
- **Desfazer e refazer a gravação:** depois de esgotar as decisões, **Ctrl+Z** devolve o arquivo no disco à versão anterior, com as alterações de volta como não salvas. **Ctrl+Y** grava de novo. Até 20 gravações, uma por arquivo.
  - Pergunta antes, com **Não perguntar novamente**. **Opções → Permitir desfazer gravações** liga e desliga; **Voltar a perguntar...** repõe as perguntas.
  - Na maioria dos casos guarda só os bytes trocados. Quando mais de 64 MB são substituídos (ou mais de 256 MB entram), a versão anterior fica inteira no disco; a partir de 1 GB, o programa pergunta antes e mostra o espaço livre.
  - A versão guardada some ao fechar a aba ou comparar outros arquivos. Se o programa cair, é apagada na próxima vez que o FastMerge abrir.
  - Com a cópia `.bak` ligada, é ela que volta.
  - Se o arquivo mudar por fora, o desfazer é recusado.
- **Log:** link discreto **Log ▾** no canto inferior direito. Mostra as operações da sessão: hora, arquivos, tamanhos, tempo, velocidade e resultado. Nunca o conteúdo dos arquivos nem o texto procurado. Só vai para o disco (`fastfile_temp\FastMerge.log`, até 2 MB e um anterior) se **Gravar o log em arquivo** for ligado.
- Textos nos **30 idiomas**. Testes novos: `HugeDiffTest undo1..undo4`, `DiffPanelTest undo | cancel | log`, `FastMergeToolsTest keymodes`.

## ★ FastFile 3.0.5.297 (interna) — FastMerge: mais formas de comparar e mesclar (29/12/2026)

### FastMerge: legenda, chave, regras, patch, três arquivos e resumo com IA

- **Legenda das cores** embaixo dos painéis, com a quantidade de cada tipo. Clicar num tipo vai para a próxima diferença dele. **Opções → Mostrar legenda de cores** liga e desliga.
- **Editar no próprio painel** (Enter ou duplo clique), sem janela. **Enter** confirma, **Esc** cancela, **↑ ↓** confirma e edita a linha seguinte.
- **Blocos movidos** têm cor própria. Botão direito → **Ir para a outra ponta do bloco movido**.
- Menu novo **Ferramentas**:
  - **Comparar por chave:** CSV ou largura fixa, registros em qualquer ordem. Mostra os registros alterados e os que só existem de um lado, campo a campo; filtra por tipo e exporta CSV.
  - **Regras de colunas e valores:** ignorar colunas, datas e horas; comparar números pelo valor (10,00 = 10,0); aceitar uma diferença numérica. Não são guardadas entre sessões, e a linha de estado avisa quando estão ativas.
  - **Mesclar por regra:** copia só as linhas que contêm um texto ou expressão, por tipo e lado, com pré-visualização e contagem. Um único **Ctrl+Z** desfaz.
  - **Mesclar em três vias:** com um arquivo base comum, decide sozinho o que só um lado mudou e marca os conflitos. A linha da base aparece no rodapé dos painéis.
  - **Aplicar patch** no arquivo da esquerda. O resultado é sempre outro arquivo, e os dois são comparados em seguida.
  - **Resumir diferenças com IA:** mostra o texto antes de enviar, com dados pessoais anonimizados por padrão. A resposta é só texto: nenhuma linha do arquivo é lida como comando.
- **Limites:** a comparação por chave mostra e exporta, mas não mescla; cada registro é uma linha (sem quebra de linha entre aspas); a lista guarda até 2 milhões de registros diferentes.
- Textos nos **30 idiomas**. Testes: `FastMergeToolsTest` (novo), `DiffPanelTest` e `HugeDiffTest`, todos divididos em partes que rodam ao mesmo tempo.

### FastMerge: linha alterada entre linhas repetidas

- **Corrigido:** uma linha alterada no meio de linhas idênticas aparecia como "removida" num ponto e "inserida" mais abaixo. Agora aparece como uma linha alterada, como no WinMerge.
- **Corrigido:** uma linha inserida antes de muitas linhas repetidas não gera mais uma segunda diferença no fim delas.
- **Linhas excluídas ou inseridas juntas** entre linhas repetidas formam um bloco só, como no WinMerge.
- **Destaque dentro da linha:** em dados de largura fixa (sem espaços), só os caracteres trocados são marcados, não a linha inteira. Textos comuns continuam por palavra.
- **Linha que sobra** num bloco alterado (2 linhas trocadas por 3): texto em laranja claro, como no WinMerge.
- `HugeDiffTest diff <arquivo1> <arquivo2>` lista as diferenças, só lendo os arquivos.

## ★ FastFile 3.0.5.296 (interna) — Arquivos recentes (29/12/2026)

### Lista de recentes: operações com o arquivo e "Fale com a IA"

- **Corrigido:** com "Dicas das linhas" ligado, a dica dos ícones aparecia no fim da lista. Agora fica junto do ponteiro, nesta lista e nos outros controles altos (listas, grades, textos).
- **Cartão dos ícones:** com "Dicas das linhas" desligado, parar 2 segundos num ícone da lista abre um pequeno cartão com o nome, o que ele faz e o arquivo. Com a opção ligada, a dica continua como era; com as dicas em "Desativado" no menu, nada aparece.
- **Menu de operações** em cada arquivo: botão **⋮**, botão direito ou tecla de menu. Abrir, fale com a IA, duplicar (**Ctrl+D**), renomear (**F2**), comparar no FastMerge, histórico, dividir, mesclar, perguntar sobre o conteúdo, fixar, abrir pasta, copiar caminho, propriedades, remover da lista e mover para a Lixeira.
- **Duplicar:** cria "nome-001.ext" (próximo número livre) na mesma pasta, com progresso, cancelamento e verificação de espaço. Nunca sobrescreve. A cópia entra nos recentes e no histórico dos dois arquivos, e o FastMerge já a sugere do outro lado.
- **Renomear:** vale também para o arquivo aberto. Histórico, pares do FastMerge, índice de linhas, fixado e recentes acompanham o nome novo.
- **Lixeira:** sempre pergunta; o arquivo aberto é recusado.
- **Fale com a IA** (ícone da varinha): "quero renomear este arquivo para 'x.txt'" → faz, responde e pergunta se pode abrir. Pedidos simples são entendidos sem internet, nos 30 idiomas. Os outros vão para a IA só com a mensagem, o nome e o tamanho do arquivo. Nome sugerido pela IA e Lixeira só com confirmação.
- **Histórico da sessão:** cópia e troca de nome aparecem ao abrir, sem marcar "mostrar tudo".
- Textos nos **30 idiomas**. Teste novo: `MruFileTest`.

### Pergunta ao escolher um arquivo e lista de recentes

- **"Deseja ler / carregar agora?"** aparece sempre que um arquivo é escolhido: lista de recentes, botão de pasta do campo, caminho digitado ou colado, menu Abrir e Ctrl+O. Antes só o menu e o Ctrl+O perguntavam; nos outros casos o nome ficava no campo e nada era lido. A pergunta mostra tamanho e pasta.
- **Sempre abrir sem perguntar:** opção na própria pergunta. Para voltar a perguntar: **Preferências > Exibição > Perguntar antes de abrir o arquivo escolhido**.
- **Caminho digitado ou colado:** a pergunta vem após uma pausa de cerca de 1 segundo, se o arquivo existir. Se o nome for o início de outro ("dados" e "dados.csv"), espera **Enter** ou a saída do campo. Aspas de "Copiar como caminho" são aceitas. O disco é consultado em segundo plano, sem travar com rede lenta.
- **Enter**, **F5**, duplo clique na aba de recentes e arrastar o arquivo continuam lendo direto, sem pergunta.
- **Lista de recentes:** fixar no topo (o fixado não sai pelo limite de 25), abrir a pasta, tamanho e última abertura em cada linha, aviso no arquivo que não existe mais. Caminho completo digitado na busca pode ser aberto dali.
- **Enter na busca** abre o primeiro resultado, em todas as listas de recentes do programa.
- Fechar a lista com um clique no campo deixa o cursor nele, pronto para digitar.
- **Corrigido:** "Open file" aparecia como "Arquivo aberto" (e equivalentes em 13 idiomas) em botões que abrem o arquivo.
- Textos nos **30 idiomas**. Teste novo: `OpenFileFlowTest`.

## ★ FastFile 3.0.5.295 (interna) — Dividir em partes, Mesclar arquivos e Mesclar linhas: telas novas (28/12/2026)

- **Mesmo desenho nas três telas:** passos numerados no topo, cartões por assunto, resumo do que vai acontecer (tamanho, partes, pasta, espaço livre) com avisos, e rodapé igual: **Prévia**, **Restaurar padrões**, **Fale com a IA**, **Confirmar** e **Cancelar**. Em janela estreita os cartões ficam em uma coluna, com rolagem.
- **Comum às três:** prévia que pode ser copiada, soltar arquivo na tela, opções lembradas entre usos, Esc cancela. **Mesclar arquivos** e **Mesclar linhas** podem salvar em um arquivo novo, sem mudar o original.
- **Dividir em partes:** por número de linhas, por tamanho, por tamanho máximo ou por máximo de linhas em cada parte; escolhas rápidas (2 a 50); repetir a primeira linha em todas as partes; cópia exata byte a byte; pasta de saída.
- **Mesclar arquivos:** trocar os lados, não copiar a primeira linha da origem, pôr a quebra de linha que faltar entre os dois arquivos, aviso de codificação diferente. "Após a linha" funciona para qualquer destino, não só o arquivo aberto.
- **Mesclar linhas:** lista com conteúdo atual e novo lado a lado e situação de cada linha; carregar o conteúdo atual; importar e exportar ("12: texto novo"); limpar todos; aviso para linha além do fim do arquivo.
- **Corrigido ao dividir e juntar:** juntar partes colava a última linha de uma com a primeira da outra e perdia linhas em branco; cabeçalho e rodapé saíam em ANSI e antes do BOM; cancelar perdia o destino existente ou deixava partes pela metade; partes antigas a mais entravam na junção.
- **Corrigido ao mesclar:** inserir no fim colava linhas quando faltava a quebra final; o BOM da origem ficava no meio do arquivo; intervalos em UTF-16 saíam errados.
- **Zoom da leitura:** a fonte podia crescer ou diminuir um ponto a cada recarga depois de mesclar. Agora fica como estava.
- Textos nos **30 idiomas**. Testes novos: `FilePartsTest` e `ToolTabsTest` (30 idiomas, 5 tamanhos de janela, sem corte nem sobreposição).

## ★ FastFile 3.0.5.294 (interna) — Localizar e Filtro (28/12/2026)

### Voltar ao início na busca e no filtro; filtro na Abertura instantânea

- **Voltar ao início:** botão novo nos painéis **Localizar** e **Filtro**. Na busca, recomeça do byte zero e vai à primeira ocorrência; a lista de ocorrências, se aberta, volta à página 1 sem pesquisar de novo. No filtro, vai à primeira linha filtrada.
- **Filtro na Abertura instantânea:** funciona, e a mensagem "Filter is not available with the progressive index yet." não aparece mais. Se as linhas ainda estiverem sendo contadas, o filtro espera e roda sozinho.
- **Memória:** os resultados ficam em disco e vêm em blocos de 100 mil (**Continuar** traz mais, até 5 milhões). **Continuar** mantém a posição na lista.
- **Lista filtrada longa:** sem word wrap, cada mudança lia todos os resultados do disco (cerca de 35 s com 200 mil; agora cerca de 1 s). Acima de 5.000 resultados, o JSON não é expandido na lista filtrada.
- **Regex** no filtro funciona sem índice de linhas. O filtro e a lista de ocorrências sem índice leem UTF-16 e UTF-32 corretamente; antes erravam a partir da segunda linha.
- Na Abertura instantânea, o filtro volta sozinho depois de editar ou excluir uma linha.
- Na pergunta "criar o índice agora?", **Sim** agora executa a busca ou o filtro pedido quando o índice termina; antes o pedido se perdia. **Cancelar** não deixa mais o filtro em espera.
- Textos nos **30 idiomas**; teste `OccurrenceScanTest` ampliado.

### Ocorrências: uma linha na lista para cada ocorrência

- **Mostrar todas na lista** agora traz cada ocorrência, com linha e coluna. Antes, uma linha com 4 ocorrências aparecia uma vez só. O total também passa a contar ocorrências.
- Cada item mostra o texto em volta da ocorrência, e o clique vai para ela. **Próximo/Anterior** continuam a partir dali.
- **Memória:** as posições ficam em disco (16 bytes por ocorrência) e a lista lê 40 por vez. **Copiar** tudo é recusado acima de 64 milhões de caracteres, com aviso para salvar em arquivo; vale também para o filtro.
- **Copiar** e **Exportar** gravam cada linha uma vez, mesmo com várias ocorrências nela.
- Com word wrap, se a linha for mais alta que a página, ela mostra o trecho da ocorrência. A moldura da ocorrência anterior não fica mais na tela.
- Filtrar um arquivo indexado logo depois de listar ocorrências não lê mais os resultados antigos.
- Arquivo novo na pasta do programa: `temp_find_pos.bin` (temporário). Teste `OccurrenceScanTest`.

## ★ FastFile 3.0.5.293 (interna) — Leitura e edição de linhas (28/12/2026)

### Word wrap com altura por linha

- **Cada linha ocupa só a altura do seu conteúdo.** Antes todas ficavam com a altura da maior linha visível. O texto ganhou espaço entre as linhas, e um traço separa uma linha do arquivo da outra.
- O texto quebra pela largura real em pixels e mantém os espaços e o recuo. Linha maior que a página termina em "…".
- Clique, seleção, setas, copiar e excluir tratam a linha inteira, em qualquer parte dela. **PgDn/PgUp** não pulam linhas, e **End** mostra a última linha inteira.
- O realce da busca e as marcas de espaços aparecem no trecho certo, também em linhas quebradas.
- Vale também com **filtro** e no modo **Selecionar**, juntos ou separados. Com filtro, a barra vertical passa a rolar os resultados por página, e a seleção de várias linhas fica limitada à página, como na lista sem filtro. No modo **Selecionar**, o Windows limita cada item a 255 px (cerca de 11 linhas de texto na fonte padrão); acima disso o texto termina em "…".
- Código: `uWrapRows` (quebra) e o mapa de linhas da lista em `MainUnit`; teste `WrapRowsTest`.

### Editar uma linha e gravar várias

- **Abertura instantânea:** se o conteúdo editado tiver mais de uma linha (Enter ou texto colado), **Confirmar** pergunta: **Sim** grava X linhas a partir da linha editada; **Não** junta tudo em uma; **Cancelar** volta ao editor com o texto intacto. Antes o editor fechava e a edição era perdida.
- **Desfazer/refazer:** um Ctrl+Z desfaz as X linhas de uma vez, também fora da Abertura instantânea, onde só a primeira voltava e as outras sobravam no arquivo.
- **Histórico de sessão:** mostra a edição da primeira linha e a inserção das outras.
- Linhas em branco no fim do conteúdo são descartadas. A quebra automática (word wrap) é só visual e nunca entra no arquivo.
- Em perguntas com Sim/Não/Cancelar, **Esc** agora vale Cancelar; antes respondia Não.
- Texto nos **30 idiomas**; testes `LineEditorBreaksTest`, `SplitLineTest` e `FastEditGrowTest`.

## ★ FastFile 3.0.5.292 (interna) — Barra principal e aba FastMerge (27–28/12/2026)

### Barra principal personalizável

- **Arrastar:** os botões da barra principal mudam de lugar com o mouse. Um traço azul mostra onde o botão vai entrar; **Esc** cancela. Arrastar não conta como clique, e a barra rola sozinha quando não cabe na janela.
- **Botão direito na barra:** mover para a esquerda, direita, início ou fim; ocultar; mostrar ou ocultar botões; travar a posição; restaurar o padrão. Os mesmos comandos da barra ficam em **Opções → Barra principal**.
- A ordem, os botões ocultos e a trava são gravados na hora em `ASkin.ini` (`[MainToolbar]`) e valem ao reabrir. Botão oculto continua no menu e no atalho; o último visível não pode ser oculto.
- Botões criados em versões futuras entram ao lado do vizinho padrão, sem perder a ordem do usuário.
- Textos nos **30 idiomas**. Em árabe e hebraico a barra começa na borda direita, e esquerda/direita são as da tela.
- Código: `uToolbarOrder` (ordem, sem interface) e `uMainToolbar` (arraste, menus, gravação); teste `MainToolbarTest`.

### Botões da barra principal só navegam

- Clicar em um botão marcado (✓), ou usar o atalho dele, mostra a aba já aberta, como ela está; antes fechava. Sem ✓, abre a aba. Para fechar: o **X** da aba.
- **Macro Python** segue a mesma regra: volta ao painel aberto, que fecha no próprio **X**.
- Os atalhos de mesclar arquivos, partes iguais, extrair partes, padrão/regex e histórico não reabrem mais a aba **Ler** quando a aba pedida já está aberta.
- **FastMerge:** ao voltar para a aba, não sobram mais restos da tela anterior entre os botões.

### FastMerge em aba própria

- O diff de dois arquivos virou a aba **FastMerge**, com botão, ícone e atalho próprios (**Ctrl+Alt+H**, `uFastMergeUI`). O nome não é traduzido; a descrição, sim, nos **30 idiomas**.
- A aba e o botão antigos passam a se chamar **Histórico de sessão** (**Ctrl+Shift+H**), que é o que ficou neles.
- Assistente: pedir para comparar arquivos abre o FastMerge; `show_tab_history` abre o histórico.
- `gen_rtl_i18n.py` gera sempre o mesmo resultado para chaves que só diferem em maiúsculas.

## ★ FastFile 3.0.5.291 — Diff de dois arquivos de qualquer tamanho (27/12/2026)

- **Motor (`uHugeDiff`):** compara, mescla e grava com memória limitada. Alinha as linhas por janelas e guarda pontos conhecidos a cada ~1 MB. Medido: par real de 4,6 GB em 17 s; pares **esparsos** de 50 GB (61 a 103 s) e de 400 GB (592 s, pico de 422 MB), só no motor. Arquivos reais e cheios acima de 4,6 GB não foram medidos.
- **Painel (`uDiffMergePanel`, `uDiffMergeView`, `uDiffVersions`):** abre com o arquivo atual e as versões conhecidas dele. Copia bloco, linhas selecionadas ou todas as diferenças; edita linha; desfaz e refaz; relatório em HTML ou patch.
- **Gravação:** nada é gravado até **Salvar**. Uma única passada, no próprio lugar quando o tamanho não muda. Falha ou cancelamento mantém o original; arquivo alterado em disco depois da comparação é recusado. Fechar a aba ou o programa com alterações pendentes pede confirmação.
- **Operações demoradas:** salvar, salvar cópia, relatório e localizar mostram o aviso de espera com porcentagem e **Cancelar**. Comparar mantém a tela livre, com barra de progresso e botão **Parar**.
- **Localizar:** varredura em blocos com SSE2; a linha só é contada depois do achado. Em 1 GB: cerca de 200 → 2.200 MB/s com o arquivo em memória; cerca de 1.300 MB/s lendo do disco (NVMe), para baixo.
- **Abertura instantânea:** macros Python e Tail usam o índice progressivo; o resultado do painel pode ser salvo em arquivo, com a codificação e as quebras de linha da origem.
- **Histórico de sessão:** o antes/depois continua visível com filtro de data.
- **Árabe e hebraico:** 18 textos danificados foram refeitos; os painéis do diff mantêm o lado esquerdo e o direito.
- **Sync:** `APPLICATION_VERSION` **3.0.5.291**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock12`) nos **30 idiomas** e metadados do executável.

## ★ FastFile 3.0.5.290 — Receitas de macro Python e execução completa mais segura (26/12/2026)

- **Receitas:** guardar a macro aceita com nome e descrição; buscar, duplicar, renomear, exportar e importar. Abrir uma receita só põe o código no painel; a prévia continua obrigatória (`uMacroRecipes`, `uMacroRecipesDlg`).
- **Parâmetros:** constantes marcadas com `# @param` são pedidas antes do uso; o valor entra como literal, nunca como código (`uMacroRun`).
- **Execução completa:** o usuário escolhe o arquivo de saída, com conferência de espaço em disco. O resultado só recebe o nome final quando está completo; cancelar, erro ou parada do motor não deixa arquivo pela metade. Avisa se o arquivo de origem mudou. A prévia usa linhas do início, do meio e do fim quando há índice válido.
- **Correção:** macro com um padrão como `[^0-9]` podia gravar um arquivo diferente da prévia na execução em todas as linhas. O código enviado também protege os motores antigos.
- **`ScriptEngine` versão 6:** leitura do início ao fim em blocos de 4 MB; mantém codificação e quebras de linha. Medido em 376 MB com índice esparso: maiúsculas 4 → 37 MB/s, filtro 4 → 125 MB/s, só dígitos 39 → 198 MB/s. Não medido em 50 ou 200 GB. O EXE fica fora do Git e precisa ser publicado no servidor de download.
- **Árabe e hebraico:** traduzidos os textos que ainda caíam no inglês, entre eles o bloco F1 da 3.0.5.280. O parágrafo do Assistente na F1 passou a dizer 30 idiomas e teve a acentuação corrigida. Cinco blocos antigos da F1 (painel Ler, tela inicial, indexação Win64, chat de arquivo e EmEditor) tiveram acentos e sinais de "+" repostos nos idiomas em que faltavam.
- **Sync:** `APPLICATION_VERSION` **3.0.5.290**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock11`) nos **30 idiomas** e metadados de `FastFile.dproj`.

## ★ FastFile 3.0.5.289 (interno) — Comparar, histórico de sessão e formatos regionais (26/12/2026)

- Comparar: **F7** e **F8** vão para a diferença anterior e a próxima, com mapa das diferenças da faixa atual.
- Histórico de sessão: restaurar o estado anterior de uma linha (EDT, DEL e INS com o texto completo), com confirmação.
- Mesclar arquivos com passos numerados e resumo no histórico. Preferências → **Formatos regionais**: datas, horas e separador de milhar conforme o Windows, o idioma do aplicativo ou personalizado (`uAppLocale`).

## ★ FastFile 3.0.5.288 (interno) — Totais por bloco (26/12/2026)

- Contagens de log, de privacidade e de texto repetidas não releem o arquivo; em log que só cresceu, a leitura parte da última quebra de linha (`uBlockTotals`). Vão para o disco só números, posições e hashes.
- Em 4 GB, a segunda varredura de log caiu para milissegundos.

## ★ FastFile 3.0.5.287 (interno) — Leitura paralela e SQL (25/12/2026)

- Leitor em blocos paralelos (`uBlockLineScan`) na contagem de texto, no log, na privacidade e no SQL. Em 4 GB: contagem 47,6 → 3,2 s; log 53,5 → 7,7 s; privacidade 126,5 → 33,8 s; `GROUP BY` 352,5 → cerca de 16 s.
- As varreduras de log e privacidade não param mais em 2 minutos; **Usar contagem parcial** encerra antes, se o usuário quiser.
- SQL em arquivo sem cabeçalho (`c1`, `c2`...) e em log de acesso web (Common e Combined). Números inteiros longos (CNPJ, cartão, chave) são comparados com exatidão.

## ★ FastFile 3.0.5.286 (interno) — Arquivos gigantes: linha certa e arquivo íntegro (25/12/2026)

- Índice esparso ou antigo é conferido antes do uso em exportações, mesclagem, macro do Tail e leituras do agente (`uLineLocator`). Na dúvida, o arquivo é lido desde o início ou a operação é recusada.
- Edição que aumenta o arquivo: falha, cancelamento ou queda no meio devolve o original.
- Linha acima de 16 MB é cortada com aviso nas contagens, no SQL e nas varreduras.
- Agente: apagar um intervalo é uma operação só, e o índice sai pronto na mesma gravação.

## ★ FastFile 3.0.5.285 (interno) — Diagnóstico e agente com trabalho local (24/12/2026)

- Contagem de ERROR/WARN com filtro sugerido; contagem de e-mail, CPF, CNPJ, cartão e telefone com amostras mascaradas; **Comparar pastas** sem IA; **Retomar** só os especialistas que faltam.
- SQL com `JOIN` ou `LEFT JOIN` de dois CSV, com prévia e sem gravar. **Pausar prazo** para a contagem de Aceitar enquanto a prévia é lida.
- Preferências: servidor de IA próprio ou Ollama, validação do certificado e tetos do agente (arquivos, linhas e ocorrências).

## ★ FastFile 3.0.5.284 (interno) — Histórico das execuções de IA (23/12/2026)

- Agente IA e Diagnóstico IA guardam pedido, fontes, ferramentas, propostas, decisões e achados; dá para rever, restaurar o pedido, exportar e limpar.
- Clicar em um achado abre o arquivo na linha. **Continuar no Agente IA** leva as fontes e um pedido pronto; nada é enviado antes de **Enviar**.

## ★ FastFile 3.0.5.283 (interno) — Desenvolvedor IA (30/11/2026)

- Aba **Desenvolvedor IA** (Ctrl+Alt+B; `uSourceLabWorkspace`): gerar fonte com IA, validar a sintaxe, corrigir, gravar ou exportar. O código nunca é executado.
- Validação de sintaxe também para PHP (`php -l`) e C/C++ (`gcc/g++` ou MSVC), com as ferramentas instaladas no PC.

## ★ FastFile 3.0.5.282 (interno) — Contagem exata na abertura instantânea e visualização de log (30/11/2026)

- Instant Open / Zero Scan: contagem exata de linhas em segundo plano, com percentual (`uZeroScanExactCount`); o arquivo fica somente leitura até terminar. Indicação do modo de abertura (Automático, Índice ou Zero Scan).
- Destaque da severidade do log na lista e pré-visualização de JSON somente leitura.

## ★ FastFile 3.0.5.281 (interno) — Edição rápida GB+ (crescimento 1× I/O) (28/11/2026)

- **`uFastLineEdit`:** crescimento (`Delta>0`) usa **shift com diário mínimo** (só a zona editada; truncate restaura); encolher escolhe shift/rewrite por custo; blocos **64 MB** (Win64) + `FILE_FLAG_SEQUENTIAL_SCAN`; índice do sufixo por **offsets deslocados** quando o nº de terminadores na zona não muda; telemetria `suffix`/`journal`/`mbps` no log `[EditFast]`.
- **`uLineIndexScan`:** `EmitShiftedTail` para copiar o resto do índice sem reler o ficheiro.
- **Fast path:** com `temp_ckpt` válido, remove `temp_blk.idx` em vez de recusar a edição rápida.
- **Testes:** `tests/agent/FastEditTest` (correcção + `bench N`); bench 1 GB: replace alongado na linha 1 ≈ 3,5 s (mode=shift, journal≈73 B) vs rewrite completo antigo.
- A recuperação da edição que aumenta o arquivo foi refeita na **3.0.5.286**.

## ★ FastFile 3.0.5.280 — Ribbon, sessão, seleção suave e UTF-16 (24/11/2026)

- UTF-16 LE: exibição e gravação com quebras reais; linha em branco final editável; Ctrl+V sem colar duas vezes.
- Ribbon: face ON creme + ✓; clique de novo fecha a aba; tiles quadrados.
- Recent Files: coluna **Salva**, botão na barra; **Fechar todas** no menu das abas.
- Seleção azul suave e marcadores pêssego (texto escuro); Ctrl+roda faz zoom só na aba activa; Shift+clique marca intervalo na lista e na checklist; pintura RTL das colunas corrigida.
- **Sync:** `APPLICATION_VERSION` **3.0.5.280**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock10`) nos **30 idiomas** e metadados de `FastFile.dproj`.

## ★ FastFile 3.0.5.279 (interno) — Marcadores suaves e Shift+intervalo (24/11/2026)

- Linhas marcadas com lavagem pêssego e texto escuro; Shift+clique selecciona um intervalo na ListView e na checklist; em RTL, chips Edit/Delete e rótulo da linha ficam na fatia correcta da coluna.

## ★ FastFile 3.0.5.278 (interno) — Fechar todas, seleção suave e zoom por aba (22/11/2026)

- Menu das abas com **Fechar todas** e dicas de restauro; selecção azul suave em vez do destaque do sistema; Ctrl+roda faz zoom só na aba activa; refresh da faixa de abas sem magenta preso.

## ★ FastFile 3.0.5.277 (interno) — Coluna de sessão em Recent Files (22/11/2026)

- Botão **Arquivos recentes** na barra; marcador **Salva** quando cursor/marcadores/filtros podem ser restaurados; hints para abrir / ainda sem sessão.

## ★ FastFile 3.0.5.276 (interno) — Toggles da ribbon (22/11/2026)

- Face ON creme, moldura quente e ✓ verde; clique num toggle ON fecha a aba; tiles quadrados mantêm as legendas legíveis.

## ★ FastFile 3.0.5.275 (interno) — UTF-16 LE round-trip (18/11/2026)

- Detecção correcta de encodings wide e EOL; gravação com quebras UTF-16 reais; linha em branco final editável; Ctrl+V no editor de linha deixa de colar duas vezes.

## ★ FastFile 3.0.5.274 — Search dock, Mais e RTL (18/11/2026)

- Find / Filter / Bookmarks empilham em acordeão com capa de carga; F3 não pisca a capa quando o Find já está aberto.
- Com painel aberto, botões da lista que não cabem vão para **Mais**; ao fechar os painéis a faixa volta ao normal.
- Diálogos de confirmação continuam clicáveis em RTL; após **Último**, **Primeiro** e páginas seguem a funcionar; o status de página do Occurrences acompanha o idioma.
- **Sync:** `APPLICATION_VERSION` **3.0.5.274**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock9`) nos **30 idiomas** e metadados de `FastFile.dproj`.

## ★ FastFile 3.0.5.273 (interno) — Navegação após Último (18/11/2026)

- **Primeiro** / página deixam de ficar presos no fim do arquivo após **Último**; a faixa mantém **Primeiro** inteiro na tela; a legenda de página do Occurrences atualiza na troca de idioma.

## ★ FastFile 3.0.5.272 (interno) — Diálogos RTL e coluna Linha # (18/11/2026)

- Sim/Não e OK recebem o clique em árabe/hebraico (e com bidi ligado). Ao sair do RTL, a coluna **Linha #** volta a caber o prefixo do idioma.

## ★ FastFile 3.0.5.271 (interno) — F3 sem flicker; Mais só com painéis (18/11/2026)

- F3 / Shift+F3 atualizam o status sem remontar o dock. O menu **Mais** só aparece enquanto Find/Filter/Marcadores estão visíveis.

## ★ FastFile 3.0.5.270 (interno) — Acordeão do Search Dock (18/11/2026)

- Com dois ou mais painéis, a coluna mostra capa de carga e empilha um corpo aberto de cada vez; ocultar todos restaura o layout.

## ★ FastFile 3.0.5.269 — 30 idiomas (finlandês e vietnamita) (04/11/2026)

- Finlandês (`fi`) e vietnamita (`vi`) ampliam a interface de 28 para **30 idiomas**. Ambos usam layout da esquerda para a direita; catálogo em `tools/i18n` emitido em `uI18nExtra.pas`.
- Combo de idiomas, bandeiras, detecção Windows e rótulos `language.option.*` nos 16 idiomas base (incl. AR/HE).
- **Sync:** `APPLICATION_VERSION` **3.0.5.269**, `HISTORY`, metadados de `FastFile.dproj` e documentação.

## ★ FastFile 3.0.5.268 — Ícone de Ler visível e correto (02/11/2026)

- O ícone no campo do caminho usa o mesmo desenho do botão **Ler** da barra (não o de abrir pasta) e fica numa janela própria, como o X, para não ficar escondido atrás do edit.
- **Sync:** `APPLICATION_VERSION` **3.0.5.268**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock8`) nos 28 idiomas e metadados de `FastFile.dproj`.

## ★ FastFile 3.0.5.267 (interno) — Ler a partir do campo do caminho (01/11/2026)

- Um ícone de **Ler** fica dentro de `edtFileName`, imediatamente à esquerda do X de limpar, e carrega o caminho mostrado nesse campo.

## ★ FastFile 3.0.5.266 (interno) — Guia de próximos passos mais baixo (01/11/2026)

- O painel do guia usa a largura do pai, mantém os botões numa só fila e baixa a altura (~74 px), para a lista do arquivo continuar visível.

## ★ FastFile 3.0.5.265 — Mais ações seguintes (01/11/2026)

- Cada atividade do guia oferece um conjunto maior de próximos passos (localizar, filtrar, exportar, dividir, mesclar, ler, comparar e as demais).
- **Sync:** `APPLICATION_VERSION` **3.0.5.265**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock7`) nos 28 idiomas e metadados de `FastFile.dproj`.

## ★ FastFile 3.0.5.264 (interno) — Próximos passos conforme a atividade (01/11/2026)

- O guia deixa de mostrar uma lista fixa. As ações acompanham o fluxo atual: localizar, filtrar, exportar, dividir, mesclar, ler, índice, comparar, deduplicar, script, ordenação CSV, grupos do grep, sessão ou substituir.

## ★ FastFile 3.0.5.263 (interno) — Reabrir o guia na lista (31/10/2026)

- Na faixa de ferramentas da lista, um botão à esquerda de **Copiar** abre o mesmo guia de próximos passos.

## ★ FastFile 3.0.5.262 (interno) — 28 idiomas na interface (31/10/2026)

- Tailandês, grego, norueguês (bokmål), sueco, dinamarquês e islandês ampliam a interface de 22 para **28 idiomas**. Os seis usam layout da esquerda para a direita. O catálogo fica em `tools/i18n` e é emitido em `uI18nExtra.pas`.

## ★ FastFile 3.0.5.261 — Preferências e reabertura do guia (31/10/2026)

- **Preferências:** reformulação visual do diálogo e botão **Mostrar guia agora**. O guia pode ser reaberto sem precisar ler outro arquivo.
- **Sync:** `APPLICATION_VERSION` **3.0.5.261**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock6`) nos 22 idiomas e metadados de `FastFile.dproj`.

## ★ FastFile 3.0.5.260 (interno) — Inicialização segura do guia (31/10/2026)

- O painel do guia é associado ao seu pai antes da criação dos controles filhos, evitando a exceção de leitura causada por um painel sem janela pai.

## ★ FastFile 3.0.5.259 (interno) — Layout estável do guia (31/10/2026)

- Removida a animação de redimensionamento repetida que causava cintilação, sobretudo na lista. O redesenho é suspenso durante a atualização do layout, e o painel recebeu um visual mais profissional.

## ★ FastFile 3.0.5.258 (interno) — Guia de próximos passos (30/10/2026)

- Após a leitura de um arquivo, o guia sugere ações como editar linhas, mesclar arquivos e perguntar à IA. A preferência **Não mostrar novamente** pode ser alterada em Preferências.
- O guia e as novas opções estão traduzidos nos **22 idiomas** da interface.

## ★ FastFile 3.0.5.257 (interno) — Menu de contexto e histórico de sessão (30/10/2026)

- O menu de contexto do editor acompanha o idioma selecionado. Os rótulos do histórico de sessão foram revisados para usar terminologia mais clara.

## ★ FastFile 3.0.5.256 (interno) — Divisão em partes iguais (30/10/2026)

- A divisão percorre blocos MMF e grava os trechos correspondentes sem carregar o arquivo inteiro em memória. Ao concluir, a aba de divisão permanece ativa.

## ★ FastFile 3.0.5.255 (interno) — 22 idiomas na interface (30/10/2026)

- Hindi, russo, coreano, neerlandês, turco e ucraniano completam a expansão de 16 para **22 idiomas**. Hindi usa layout da esquerda para a direita.

## ★ FastFile 3.0.5.254 (interno) — Partes iguais na barra (30/10/2026)

- O botão **Partes iguais** fica na barra principal, logo depois de **Mesclar arquivos**. O atalho continua **Ctrl+Shift+P** e abre a aba **Dividir arquivo em partes iguais**. O ícone é o de divisão vertical. A mesma ação segue em **Mais ferramentas**.
- **Sync:** `APPLICATION_VERSION` **3.0.5.254**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock5`), `FastFile.dproj`. O bloco F1 foi traduzido para os 16 idiomas então disponíveis.

## ★ FastFile 3.0.5.253 (interno) — Lista e menu no modo da direita para a esquerda (29/10/2026)

- Em árabe e hebraico, as colunas da lista do arquivo passam a ser lidas da direita. O número da linha fica na extremidade direita. O texto dentro de cada célula continua da esquerda para a direita.
- A lista de idiomas deixa de ser espelhada duas vezes. O nome e a bandeira alinham à direita e o menu alarga até o nome inteiro aparecer.

## ★ FastFile 3.0.5.252 (interno) — Bandeira ao lado do idioma (29/10/2026)

- A lista de idiomas mostra a bandeira do país principal ao lado do nome (Brasil, Portugal, Reino Unido, Espanha, França, Alemanha, Itália, Polônia, Romênia, Hungria, Tchéquia, Japão, China, Taiwan, Arábia Saudita, Israel). A caixa fechada na barra de status continua só com o nome.

## ★ FastFile 3.0.5.251 (interno) — Árabe e hebraico (29/10/2026)

- A interface passa a ter **16 idiomas**. Árabe e hebraico têm o catálogo traduzido em `uI18nRtl.pas`, gerado por `tools/gen_rtl_i18n.py` (com correções em `tools/rtl_overrides.py`). Escolher um desses idiomas liga o modo da direita para a esquerda.

## ★ FastFile 3.0.5.250 (interno) — Layout da direita para a esquerda (29/10/2026)

- `uBidiLayout` espelha cada formulário, os diálogos e os controles criados no código. As caixas de mensagem seguem a direção. O texto do arquivo, o código e os editores de dados brutos continuam da esquerda para a direita. O layout que posiciona pela esquerda corre dentro de `BidiLayoutScope` e é espelhado de novo ao sair.

## ★ FastFile 3.0.5.249 — Idiomas recentes e exemplos de regex (29/10/2026)

- **Lista de idiomas:** o combo segue o MRU do projeto (`LanguageMRU` no `ASkin.ini`). Os idiomas recentes ficam primeiro; digitar pesquisa; «mostrar os outros» abre o restante. A lista da skin fecha antes de carregar o idioma, para não deixar um retângulo azul sobre a janela.
- **Regex:** Filtro, editor de linha e o modal glob/grep mostram exemplos (`error|failure`, linha que começa com dígito, data). **Perguntar à IA** propõe um padrão e não o executa. O filtro usa regex VBScript (sem lookbehind); o editor de linha usa regex do Delphi.
- **Sync:** `APPLICATION_VERSION` **3.0.5.249**, `HISTORY`, F1 (`FF_HELP.RecentFeaturesBlock4`), `FastFile.dproj`. Textos novos nos 14 idiomas.

## ★ FastFile 3.0.5.248 (interno) — Limites visíveis nas Opções (28/10/2026)

- **Opções → Preferências**, secção de limites, com o padrão escrito no próprio campo. Valor vazio ou inválido volta ao padrão. A roda do mouse rola a página.
- **Padrões:** descaracterizar **1000** (seleção ou intervalo; o arquivo inteiro não usa esse teto), mesclar **1000**, traduzir **40**, área de transferência **500**, exportar para arquivo **100000**, inserir **2000**, dividir por arquivos **100**, partes iguais ou fração **1000**.
- A tela que usa o limite mostra o número (anonimizar, mesclar, traduzir, inserir, dividir, exportar). Uma seleção acima do teto de descaracterizar ainda abre o diálogo, com a nota do limite.

## ★ FastFile 3.0.5.247 (interno) — Dividir por linhas: prévia e ferramentas (28/10/2026)

- A aba mostra De/Até, uma amostra curta e um estado vazio quando não há arquivo. A faixa de ferramentas é a mesma da lista: copiar, limpar, exportar, traduzir e descaracterizar.
- Gravar o intervalo percorre o arquivo original e escreve um arquivo novo. O intervalo não é montado como lista na memória.

## ★ FastFile 3.0.5.246 (interno) — Sugestões glob/grep e Perguntar à IA (27/10/2026)

- Os comandos recentes usam a lista MRU do projeto (pesquisar, remover um, limpar tudo) em `mru_search_cmd.ini`. Um pedido vazio não mostra mais o nome do controle.
- Exemplos novos: CSV na pasta, logs em subpastas, `?`, `--limit`, maiúsculas, OU, inverter, palavra inteira, grupos nomeados, marcadores e `--mark`.
- **Perguntar à IA** abre ao lado da página ativa.

## ★ FastFile 3.0.5.245 (interno) — Barras Localizar, Filtro e Marcadores (26/10/2026)

- As três barras abrem compactas. Uma alça na base muda a altura. **Fechar** fica ao lado de **Limpar**.

## ★ FastFile 3.0.5.244 — Colunas, grupos do grep e sessão (24/10/2026)

- **Grelha por delimitador:** o modo CSV/colunas (Ctrl+Alt+V) já lia cada linha pelo índice. Clique num cabeçalho de coluna ordena essa coluna: a ordem fica num índice temporário (`ff_csv_order.idx`), o ficheiro original não é carregado nem reescrito. Números ordenam como número. Esc cancela. Clicar em **Line #** limpa a ordenação. O mesmo clique inverte a direção sem reler o ficheiro.
- **grep com grupos nomeados:** `grep -E "(?<ip>...).*(?<status>...)"` (também `(?P<name>...)`) mostra uma tabela com uma coluna por grupo, na mesma leitura por blocos, com página e cancelamento. Copiar inclui os grupos.
- **`.ffsession`:** além do ficheiro, da linha e dos marcadores, grava o filtro activo (texto) e a codificação de visualização. Ao reabrir, o filtro volta e a linha é reposta quando o filtro termina.
- **IA:** o agente ordena a vista delimitada (`sort_csv_column` / `clear_csv_sort`), pede `grep -E` com grupos nomeados e grava ou reabre a `.ffsession` com filtro e codificação. O assistente reconhece os mesmos pedidos. «O que posso fazer?» lista ordenação e sessão. O menu e o botão direito têm «perguntar à IA» sobre as colunas e sobre a sessão; o `grep` tem o mesmo botão sobre a tabela de resultados.
- **Sync:** `APPLICATION_VERSION` **3.0.5.244**, `HISTORY`, F1, `FastFile.dproj`.

## ★ FastFile 3.0.5.243 — Arquivo opcional e busca limitada em arquivos gigantes (23/10/2026)

- **Arquivo opcional:** `grep "casa"` e `glob "*.txt"` usam primeiro o campo de nome do arquivo da janela principal, mesmo com outro arquivo carregado. Na ausência dele: arquivo atual, depois fontes selecionadas. Um campo não vazio inválido gera erro, sem fallback silencioso.
- **Arquivo explícito:** um único caminho após o padrão (`grep "casa" "C:\dados\arquivo grande.txt"`), absoluto ou relativo ao diretório de trabalho. Verifica existência, arquivo regular e acesso de leitura, carrega pelo fluxo existente e só então executa. Comandos editados no modal usam a mesma ponte; falha/cancelamento de carga descarta a execução pendente. Diretórios, operandos vazios/com curingas e vários arquivos são recusados.
- **GB+:** leitura em blocos de 64K caracteres decodificados, posições/linhas de 64 bits, cancelamento entre blocos, prévias/resultados limitados. `grep` para no limite solicitado e informa resultado parcial, não total exato. Uma linha acima de **16.777.216 caracteres decodificados** gera erro explícito; não é um limite do tamanho do arquivo. `glob` só examina caminhos.
- **Validação:** parser/codificações/CR-LF nos limites de bloco, capacidade de linha e erro de excesso; autorização das ferramentas IA; integração VCL (campo padrão, troca de arquivo, comando editado e inválidos); arquivo **esparso de 80 GiB** para offsets, glob, grep com limite e cancelamento, além da abertura pela interface em **Instant Open**. Não é benchmark nem certificação de leitura integral de 80 GiB. A política de abertura/indexação existente é preservada; modo indexado pode varrer o arquivo antes da busca. Compilação integral Win64 aprovada. IA remota não chamada nos testes: provedor injetado.
- **Sync:** `APPLICATION_VERSION`, `HISTORY` (`miVersionHistoryClick`), F1, `FastFile.dproj` (build/FileVersion/ProductVersion **243 / 3.0.5.243**) e documentação. Ajuda F1 reutiliza `SearchCommandHelp` e o fluxo traduzido `SearchCmd.WorkflowHelp`, sem duplicar regras do modal; 14 idiomas. Referência de índice/checkpoints: [DOC_INDICE_CKPT_EXEMPLO.md](DOC_INDICE_CKPT_EXEMPLO.md), cujo exemplo medido da .239 permanece histórico.

## ★ FastFile 3.0.5.242 (interno) — Acessos diretos e superfícies IA (23/10/2026)

- Digitar apenas `grep` ou `glob` abre o modal com exemplos/sugestões sem iniciar busca nem exigir fontes. **Localizar/Ocorrências**, **Filtro/Grep** e **Marcadores** têm botões separados dos dois comandos, sem diálogo de entrada intermediário.
- Assistente e agente abrem comandos digitados localmente, sem chamar provedor; listas «O que posso fazer?» incluem os recursos. Diagnóstico usa suas próprias fontes/configurações, admite `search_command` somente leitura e restringe inventário a glob; recusa `--mark`/`--bookmarks`. Ferramentas do modelo não ampliam fontes com um operando explícito.
- Regressões dos seis botões, entradas Assistente/agente/diagnóstico e layouts nos 14 idiomas a 600/800/1200 pixels lógicos.

## ★ FastFile 3.0.5.241 (interno) — Ajuda IA dentro do modal (23/10/2026)

- Pedido em linguagem natural, **Gerar com IA**, explicação, comando editável e até três sugestões; ambiguidades pedem esclarecimento. Gerar nunca executa: o usuário revisa e usa **Executar comando**.
- Reutiliza o gateway FastFile em worker. Envia somente pedido/comando atual, não conteúdo dos arquivos ou lista de fontes. JSON/comandos/regex validados, erros visíveis e descarte seguro após parar/fechar (aguarda resposta/timeout do gateway). Exemplos e comandos manuais continuam disponíveis sem IA.

## ★ FastFile 3.0.5.240 (interno) — Comandos glob/grep compartilhados (23/10/2026)

- `uSearchCommands` / `uSearchCommandDialog`: `glob` encontra nomes/caminhos (`* ? **`); `grep` busca conteúdo literal sensível a caixa por padrão, com PCRE opcional. Dialeto interno, sem shell, pipes ou executáveis externos; preserva pesquisas de texto simples.
- Modal cancelável/paginado, Abrir/Copiar, adicionar marcadores e pesquisar linhas já marcadas (arquivo aberto indexado). Previews limitados, limite global de resultados, limites de trabalho/recursão PCRE e leitura compatível com codificação. Contratos IA, exemplos, ajuda e mensagens nos 14 idiomas.

## ★ FastFile 3.0.5.239 — Diagnóstico IA (outubro/2026)

- **v3.0.5.239 (versão anterior):** **Diagnóstico IA** (barra de ferramentas, menu **Ferramentas**, **Ctrl+Alt+U**): revisão somente leitura de ficheiros e pastas. Especialistas de inventário, estrutura, conteúdo, SQL, privacidade e ações. Percurso Discovery → Plan → Delegate → Evaluate → Aggregate → Synthesize. Nada é gravado; as edições continuam no **Agente IA**. «O que posso fazer?» nesta aba (também F1). Units: `uAgentHub`, `uAgentHubModel`, `uAgentDiscovery`, `uAgentHubWorkspace`. F1 ganha **`FF_HELP.RecentFeaturesBlock3`** (14 idiomas) e os atalhos Ctrl+Alt+G / U / E / D. Sync **HISTORY** / README / ROADMAP / `DOC_ZS_ATALHOS.md` / `DOCUMENTACAO_MODELOS_IA.md`.

## ★ FastFile 3.0.5.238 (interno) — Pastas e «O que posso fazer?» (outubro/2026)

- **v3.0.5.238 (interno):** Seletor de pastas do agente e do diagnóstico (`uFolderPickDlg`): várias pastas de unidades diferentes, com recentes. Lista **«O que posso fazer?»** (`uAICapabilitiesDlg`) no Assistente, no Agente IA e no Diagnóstico IA — um exemplo por capacidade; **Usar exemplo** ou **Perguntar à IA**; F1 nessas abas abre a mesma lista. O botão Cancelar do overlay de carregamento usa o visual do overlay (`uFfOverlayButton`).

## ★ FastFile 3.0.5.237 (interno) — Agente: perfil, alvos e macro Python (outubro/2026)

- **v3.0.5.237 (interno):** `describe_files` (`uAgentDescribe`) resume cada ficheiro (tamanho, data, codificação, fim de linha, delimitador ou largura fixa, amostras) sem o ler por inteiro. O pedido pode indicar os ficheiros por nome, posição («os dois últimos», «arquivo 2»), tipo ou «todos menos o último», nos 14 idiomas (`uAgentTargets`). Macro Python em cada linha após Aceitar, com prévia das primeiras linhas; a saída fica no painel de macro e o ficheiro original não é alterado.

## ★ FastFile 3.0.5.236 (interno) — Validar código-fonte (outubro/2026)

- **v3.0.5.236 (interno):** JSON, HTML e SQL são verificados dentro do FastFile (só a estrutura). Java, Go e C# usam o compilador já instalado neste PC (`javac`, `gofmt`, `csc`). O código do utilizador não é executado (`uSourceValidators`). Ajuda **«Código-fonte com IA»** (`uSourceCodeHelpDlg`): o que a IA gera, que linguagens são validadas, o ciclo corrigir-com-IA e que compiladores este PC tem.

## ★ FastFile 3.0.5.235 (interno) — Extrair e prévia do Python (outubro/2026)

- **v3.0.5.235 (interno):** No editor de linha, **Extrair** (`uLineExtract`): dígitos, letras, e-mails, datas, colunas, CPF, CNPJ ou uma expressão regular própria, da seleção ou da linha inteira; prévia ao vivo; pedir um padrão à IA. A macro Python mostra uma amostra curta (ok / ignorada / erro) antes de gerar a saída completa (`uScriptRunPreview`).

## ★ FastFile 3.0.5.234 (interno) — Índice de linhas em paralelo no Win64 (outubro/2026)

- **v3.0.5.234 (interno):** No Win64, ficheiros a partir de **128 MB** são indexados em paralelo (`uLineIndexScan`, `LINE_INDEX_PARALLEL_ENABLED`): workers varrem blocos com SSE2 e um mapa de bits das quebras de linha; a thread chamadora grava o índice em ordem. A memória fica limitada a poucos mapas de bloco, qualquer que seja o tamanho. Abaixo de 128 MB, e no Win32, a varredura continua sequencial (SWAR). Temporários de índice sem teto de RAM (`TTemporaryFileStream`). Ver `DOC_TREADFILETHREAD_EXECUTE.md`.

## ★ FastFile 3.0.5.233 (interno) — Edição rápida de linhas grandes (outubro/2026)

- **v3.0.5.233 (interno):** Inserir, substituir e apagar em ficheiros a partir de **32 MB** usam o índice de linhas já existente (`uFastLineEdit`). Texto do mesmo tamanho grava no lugar; um sufixo curto desloca-se dentro do ficheiro; nos outros casos um temporário no mesmo volume é renomeado por cima do original. Os índices são reconstruídos na mesma passagem. Um diário (`.ffj`) repõe o ficheiro se a aplicação parar a meio (recuperado no arranque). Antes de gravar as linhas selecionadas, uma lista antes/depois mostra só o que muda (`uLinesChangePreview`).

## ★ FastFile Professional — nome do produto (outubro/2026)

- **Marca:** o produto passa a apresentar-se como **FastFile Professional** (edição Professional / Profissional). Novas constantes **`UnConsts.APPLICATION_EDITION`** (`'Professional'`) e **`APPLICATION_DISPLAY_NAME`** (`'FastFile Professional'`), usadas no título da janela principal, barra de título, logótipo do ecrã vazio, **Sobre**, ecrã de boas-vindas e `Application.Title`. `APPLICATION_FULLNAME` = `'Professional editor for huge text files'`. Metadados do executável (`FileDescription` / `ProductName`) = **FastFile Professional**. **`APPLICATION_NAME`** continua `'FastFile'` porque é também a secção `[FastFile]` do `ASkin.ini` (configurações existentes preservadas). README, README técnico, apresentação e roadmap actualizados.

## ★ FastFile 3.0.5.232 — Agente de IA: prazo para decidir e respostas mais seguras (outubro/2026)

- **v3.0.5.232 (Current / Atual):** **`UnConsts.APPLICATION_VERSION`** **`3.0.5.232`**. As edições propostas pelo agente aguardam **20 s** por **Aceitar / Rejeitar / Aceitar todas** (configurável em **Opções → Preferências**, 5..600 s; valor vazio/inválido é recusado e volta ao padrão). Distintivo de tempo com ícone (normal / urgente / expirado); a contagem pausa enquanto há uma confirmação aberta; ao expirar, as propostas são descartadas e o pedido tem de ser refeito.
- **v3.0.5.232 (interno):** Botões que actuam sobre itens (Aceitar, Rejeitar, Aceitar todas e barras de prompt, fontes e resposta) só ficam activos quando há conteúdo — reavaliados em cada alteração da lista ou do texto (`UpdateEditButtons` / `UpdateToolButtons` / `AnswerChange`). **Substituir tudo** conta as ocorrências antes: 0 ocorrências = nada é proposto e a resposta diz isso. O agente nunca afirma uma alteração que não foi colocada na fila (mensagem honesta «Nada foi alterado nem proposto…», 14 idiomas). Respostas do agente e de «Fale com a IA» no **idioma da interface** (`AssistantLangPromptName` movido para `uI18n`). Parser aceita `"tool":{"replace_all":{...}}` (teste `tests/agent/ParseShapeTest`). Janela de ficheiros gerados com rótulo traduzido **«Pasta:» / «Ficheiro:»**. Correcção: após dividir o ficheiro aberto a lista principal volta a mostrar as linhas. F1 ganha o bloco **`FF_HELP.RecentFeaturesBlock2`** (14 idiomas). Sync **HISTORY** / README / ROADMAP / `DOC_ZS_ATALHOS.md` / `DOCUMENTACAO_MODELOS_IA.md` / `DOC_AGENTE_IA_CHECKLIST_TESTES.md` (secções 1.4.1 e 1.6).

## ★ FastFile 3.0.5.231 (interno) — Agente de IA: SQL, correspondência exacta e ficheiros gerados (outubro/2026)

- **v3.0.5.231 (interno):** O pedido pode ser **SQL** ou linguagem natural em qualquer dos 14 idiomas: `SELECT` com `WHERE` / `GROUP BY` / `ORDER BY` / `SUM` / `COUNT` em ficheiros delimitados; `UPDATE` / `DELETE` / `INSERT` / `ALTER TABLE` viram propostas; SQL digitado directamente corre sem IA (**`uAgentSql`**). «Total: N registo(s) encontrado(s)» quando se aplica. Palavra inteira («não parcial», «exacto») vs procura parcial reconhecida nos 14 idiomas (**`uAgentMatchIntent`**). Janela **«Ficheiro(s) gerado(s) com sucesso»** (**`uExportDoneDlg`**): abrir no FastFile, abrir pasta, copiar caminho(s); também após dividir / exportar; **«Último ficheiro gerado»** (menu + barra da Resposta). Lista de fontes com MRU **Recentes** (procurar, excluir, limpar tudo). Painel do Assistente com modo **«Agente»**.

## ★ FastFile 3.0.5.230 (interno) — Agente sobre o core + layout (outubro/2026)

- **v3.0.5.230 (interno):** Edições aceites usam as rotinas de streaming do core (**`uAgentPatch`**; ficheiros de vários GB, progresso e Cancelar). Pré-visualização das edições propostas: antes / depois realçado, paginada (segura em RAM), duplo clique para zoom; textos cortados mostram o texto completo ao passar o rato, com Copiar. Ficheiros **UTF-16** lidos correctamente pelas ferramentas do agente. Legendas cortadas alargadas em todos os forms (`FfFitCaptions`); o layout acompanha mudanças de resolução / escala do Windows em execução (`WM_DISPLAYCHANGE`).

## ★ FastFile 3.0.5.229 (interno) — Novo: agente de IA sobre ficheiros (outubro/2026)

- **v3.0.5.229 (interno):** Barra de ferramentas, menu **Ferramentas** e **Ctrl+Alt+G**: 1) escolher ficheiros / pastas (máscara, profundidade, máx. ficheiros, filtro), 2) descrever o pedido, 3) rever: **Resposta**, **Edições propostas**, **Prompt revisto**, **Ficheiros encontrados**. Nada é gravado antes de Aceitar. Ferramentas: contar, procurar, ler, editar / inserir / excluir linhas, anonimizar e acções do core (substituir tudo, dividir, exportar, filtrar, marcadores…). MRU de pedidos recentes (procurar, excluir 1..N, limpar tudo; INI). Barras com Novo, Limpar, Copiar, Perguntar à IA, Traduzir, Sugerir. Overlay de carregamento com progresso e Cancelar. Units: `uAgentWorkspace`, `uAgentLoop`, `uAgentProtocol`, `uAgentTools`, `uAgentActions`, `uAgentBridge`, `uAgentPrefs`.

## ★ FastFile 3.0.5.228 (interno) — Histórico de sessão: detalhe do evento (outubro/2026)

- **v3.0.5.228 (interno):** Duplo clique (ou Enter) num evento da sessão (**`uHistLineDetailDlg`**): linhas completas antes / depois, alteração anterior / seguinte (**F3 / Shift+F3**), comparação campo a campo (delimitador detectado automaticamente) e resumo do evento. Copiar ou exportar um, os seleccionados ou todos os eventos de uma vez (TXT / CSV / JSON).

## ★ FastFile 3.0.5.227 (interno) — Anonimizar dados (outubro/2026)

- **v3.0.5.227 (interno):** Clique direito na lista ou menu **Ferramentas**: linhas seleccionadas (**Ctrl+Alt+D**) ou o ficheiro inteiro (**`uAnonymize`** / **`uAnonymizeDialog`**). Valores privados viram valores falsos do mesmo tipo e tamanho (números, datas, e-mails, códigos, nomes); colunas, delimitador, ignorar cabeçalho e palavras a manter; pré-visualização antes de aplicar; desfazer / refazer. Gravado no próprio ficheiro — rápido em qualquer tamanho. O histórico de sessão mostra antes / depois por linha; clique direito **«Remover anonimização do histórico»** (linha N ou todas).

## ★ FastFile 3.0.5.226 (interno) — PPI personalizado e retradução (outubro/2026)

- **v3.0.5.226 (interno):** Botão **PPI personalizado** na barra de ferramentas: escolhe a escala da interface em execução, sincronizado com o combo de zoom da barra de estado; item **«Restaurar padrão»** e PPI padrão nas Preferências; a janela permanece dentro do ecrã após redimensionar. A troca de idioma também traduz os textos já visíveis.

## ★ FastFile 3.0.5.225 (interno) — BOM UTF-8, mensagens de tempo traduzidas e sync de docs (setembro/2026)

- **v3.0.5.225 (interno):** **`UnConsts.APPLICATION_VERSION`** **`3.0.5.225`**. Mensagens de tempo («Time to execute that operation» e afins) passam por `TrText` em 14 idiomas. 17 units gravadas em **UTF-8 com BOM** (Biblioteca, uAssistantPipelineStore, uCompareMergeUI, uFastFileAIPythonMacroHelp, uFastFileAIScreenHelp, uFastFileAssistantCatalog, uFastFileAssistantMap, uFastFileAssistantRAG, uFilterBar, uMMF_utf8, UnConsts, UnReadFileThread_utf8, UnUtils, uWelcomeScreen, uLineEditor, uHistChangedIndex, uFileSessionHistory) — sem acentos/setas/símbolos corrompidos em nenhum idioma (backup em `backup_bom_20260927_193156`).
- **v3.0.5.225 (interno):** F1 ganha o bloco traduzido **`FF_HELP.RecentFeaturesBlock`** (marcador `MK_HELP_RECENT`, 14 idiomas); `FF_HELP.AssistantBlock` → v3.0.5.225. Sync **HISTORY** / README / ROADMAP / `DOC_ZS_ATALHOS.md` / `DOCUMENTACAO_MODELOS_IA.md`.

## ★ FastFile 3.0.5.224 (interno) — Histórico de sessão: checkboxes, ordenar e filtro de datas (setembro/2026)

- **v3.0.5.224 (interno):** Em **Comparar / unir → Histórico de sessão**: listas **Eventos da sessão** e **Linhas alteradas** com checkboxes, **Selecionar todos** (estado parcial) e **excluir 1..N**; menu **Ordenar** (linha ↑/↓, data mais recente/mais antiga); **filtro por período** com `TsDateEdit` do AlphaSkins (De/Até; padrão = 1.º dia do mês até hoje; Esc limpa o campo; preenche «Até» automaticamente; no diário marca «Mostrar todo o histórico»); **Exportar TXT/CSV** e **Perguntar à IA** sobre os itens marcados. Lista de linhas alteradas em dois níveis (linha + data/hora); o item seleccionado mantém a **cor da legenda** (borda + negrito, sem fundo escuro). Filtros aplicam-se só aos itens visíveis. Novas chaves i18n `Hist.Tool.Sort*`, `Hist.SortMenu.*`, `Hist.DateFilter.*`, `Hist.ChangedLinesFiltered` (14 idiomas). `uHistChangedIndex`: `THistDateQuery` / `HciParseDateQuery` / `HciStampMatches`.

## ★ FastFile 3.0.5.223 (interno) — Editor de linha renovado (setembro/2026)

- **v3.0.5.223 (interno):** Inserir antes/depois abre **em branco**, com botões para trazer o conteúdo da **linha anterior (Alt+↑)** / **seguinte (Alt+↓)**; **Limpar** (Ctrl+Shift+Del); barra completa de **Procurar / Substituir** (Ctrl+F, Ctrl+H, F3, **F4** substituir, **Shift+F4** substituir todos, regex); pesquisa vazia bloqueada e substituição vazia pede confirmação; erros/resultados em caixas de mensagem (`FastFileMsg*`); **Desfazer/Refazer** (Ctrl+Z / Ctrl+Y); **Perguntar à IA** (Ctrl+Shift+A); **Ctrl+Enter** confirma, **Esc** cancela; atalhos visíveis nas legendas e botões dimensionados ao texto.

## ★ FastFile 3.0.5.222 (interno) — Abas reordenáveis, Opções e correcção da edição (setembro/2026)

- **v3.0.5.222 (interno):** **Arrastar e soltar** para reordenar as abas abertas (ordem gravada no INI; cursor de arraste). Diálogo **Opções** (`uUserPrefs` / `uPrefsDialog`, secção `[UserPrefs]`): tamanhos dos MRU (filtro, assistente, abas), atraso/limites da dica de linha e tamanho do trecho gravado no histórico — vazio/inválido volta ao padrão. Correcção: editar linha já não falha nem deixa a ListView em branco.

## ★ FastFile 3.0.5.221 (interno) — Diff: scroll sincronizado + aplicar rápido (setembro/2026)

- **v3.0.5.221 (interno):** Aba **Diff entre dois arquivos**: as duas listas rolam em sincronia; legendas traduzidas. **`uMergeApply`**: aplicar esquerda ↔ direita numa única passagem em thread, cancelável — copia bytes crus, só reconstrói a região entre a primeira e a última alteração (escrita no próprio ficheiro até 64 MB; caso geral temporário + `ReplaceFile` atómico); diário gravado num único append. Rápido mesmo em ficheiros de 50 GB.

## ★ FastFile 3.0.5.220 (interno) — Histórico de comparar/unir reformulado (setembro/2026)

- **v3.0.5.220 (interno):** Realce da **substring alterada**, espaçamento revisto, lista **Linhas alteradas** paginada (**`uHistChangedIndex`**: índice em thread, ~35 bytes por linha, vai para disco acima de 1M entradas — seguro em RAM), selecção sincronizada com o diário, **MRU** de ficheiros com histórico de merge, limpar lista / MRU com confirmação, ocultar/mostrar listas (duplo clique nos títulos), painéis **dockáveis** por arraste.

## ★ FastFile 3.0.5.219 (interno) — CR+LF / LF / CR em todas as rotinas (setembro/2026)

- **v3.0.5.219 (interno):** **`uEolPolicy`**: detecção de fim de linha por amostra (64 KB, cache por caminho + tamanho + data); indexação/percurso usa LF ou CR (Mac clássico); linhas novas gravadas com o EOL do ficheiro (misto/desconhecido → EOL padrão). Aplicado a indexar, procurar, editar, inserir, unir e exportar.

## ★ FastFile 3.0.5.218 (interno) — Arranque com muitas abas + troca de idioma (setembro/2026)

- **v3.0.5.218 (interno):** Arranque mais rápido ao restaurar muitas abas (mensagem «a aplicação pode parecer travada» traduzida). Troca de idioma mais rápida e **cancelável** no overlay (Cancelar já não congela). Texto do pipeline do Assistente deixa de ficar corrompido após trocar a partir do chinês. Várias correcções de tradução nos 14 idiomas.

## ★ FastFile 3.0.5.217 (interno) — Histórico em ficheiros enormes + exportar por legenda (setembro/2026)

- **v3.0.5.217 (interno):** **`uHistPagedPreview`**: pré-visualização paginada do histórico (índice esparso de offsets a cada 1024 linhas em thread, cache LRU de páginas, índice `.lidx` reutilizado em disco) — seguro em RAM para qualquer tamanho. **Ctrl+roda do rato** rola a lista do histórico. **Exportar por legenda**: Inseridas / Excluídas / Editadas / Desfazer, um ou vários tipos num único ficheiro.

## ★ FastFile 3.0.5.216 (interno) — Host Delphi 10.4: arquitectura + layout (setembro/2026)

- **v3.0.5.216 (interno):** `ARQUITETURA_TECNICA_FASTFILE.md` actualizado para o host Delphi 10.4.2; correcção de controlos sobrepostos na janela principal.

## ★ FastFile 3.0.5.215 (interno) — Guarda de excepções + watchdog (setembro/2026)

- **v3.0.5.215 (interno):** **`uFastFileAppGuard`**: guarda global de excepções VCL (log + mensagem segura, sem reentrância). **`uFastFileWatchdog`**: detecta UI sem heartbeat e pressão de memória; regista, alerta e cancela threads cooperativas (limiar maior durante operações pesadas).

## ★ FastFile 3.0.5.214 (interno) — Barra de marcadores, mensagens e Opções (setembro/2026)

- **v3.0.5.214 (interno):** **`uBookmarkBar`** (Ctrl+B): barra dockada com lista de marcadores, salto por clique, Anterior/Seguinte, remover um, limpar todos, Exportar/Copiar, ocultar/flutuar. **`uFastFileMsgDlg`**: caixas de mensagem profissionais (gradiente suave, cantos arredondados; `FastFileMsgInfo/Warn/Error/Success/YesNo`). Piloto do diálogo **Opções** (`uUserPrefs` / `uPrefsDialog`). **`uMruFind`**: procura parcial nos MRU + itens «Mais» / «Limpar tudo».

## ★ FastFile 3.0.5.213 (interno) — Detectar e converter EOL / codificação (setembro/2026)

- **v3.0.5.213 (interno):** **`uFileFormatConvert`**: detecção de fim de linha (Windows / Unix / Mac / misto) e de codificação; conversão em streaming ao estilo Notepad++ (UTF-8 com/sem BOM, UTF-16, ANSI).

## ★ FastFile 3.0.5.212 (interno) — Pipeline AI-First pós-acção (setembro/2026)

- **v3.0.5.212 (interno):** **`uAssistantPostAction`**: após procurar, filtrar, exportar, dividir, unir, comparar, etc., o Assistente oferece «E agora?» com chips contextuais + rascunho de pergunta IA. **`uAssistantPipelineStore`**: ponte em memória + disco (`assistant_pipeline.bridge`) com últimas actividades, factos e turnos do chat para continuar de onde parou.

## ★ FastFile 3.0.5.211 (interno) — Barra de ocorrências + galeria de pesquisa (setembro/2026)

- **v3.0.5.211 (interno):** **`uFindOccurrencesBar`**: após Ctrl+F, barra dockada com Anterior/Seguinte (Shift+F3 / F3), lista paginada e clicável de ocorrências e «Carregar mais» a partir do disco. **`UnitPopupFileSearchGallery`**: galeria «Ferramentas de pesquisa» na barra do ficheiro (mesmo visual de «Mais ferramentas»).

## ★ FastFile 3.0.5.210 (interno) — Lazy-load i18n + sync de docs (setembro/2026)

- **v3.0.5.210:** **`UnConsts.APPLICATION_VERSION`** **`3.0.5.210`**. No arranque, `uI18n` preenche só **inglês + idioma activo** (INI / Windows); os restantes carregam na primeira troca do combo. `PutNV` usa allow-list de ponteiros (sem `TStringList.Tag`). Sync **HISTORY** / F1 **`FF_HELP.AssistantBlock`** / README / ROADMAP / `DOC_ZS_ATALHOS.md` / `DOCUMENTACAO_MODELOS_IA.md`.
- **v3.0.5.210 (interno):** correcções de compile (literais >255, concatenação `#13#10 +`); remoção de bloco duplicado em `uI18n.pas`.

## ★ FastFile 3.0.5.209 (interno) — Chinês simplificado + tradicional (setembro/2026)

- **v3.0.5.209 (interno):** **13.º / 14.º** idiomas de UI — **Chinese (Simplified)** `zh-CN` e **Chinese (Traditional)** `zh-TW`; `Set14` / `RegexExamples_Set14`; combo + Assistente (简体中文 / 繁體中文); detecção `LANG_CHINESE`. Cobertura completa das tabelas `G*` / `GText*`.

## ★ FastFile 3.0.5.208 (interno) — PutNV O(n) no arranque (setembro/2026)

- **v3.0.5.208 (interno):** população i18n com **`PutNV`** (append O(1)) em vez de `TStringList.Values` (O(n²)); `CollapseDuplicateKeysKeepLast` + sort para lookup binário.

## ★ FastFile 3.0.5.207 (interno) — Japonês 12.º idioma (setembro/2026)

- **v3.0.5.207 (interno):** **Japanese** como 12.º idioma (`alJapanese` / `ja`); cobertura completa em `uI18n.pas` (Set12→Set12/JA, help, RegexExamples, opções de idioma).

## ★ FastFile 3.0.5.197 (interno) — Layout adaptativo a resolução/DPI (setembro/2026)

- **v3.0.5.197 (interno):** A janela principal, os painéis laterais (Assistente, Script Engine, AI/RAG, Tail) e os diálogos de juntar/dividir passam a caber na área de trabalho e a acompanhar o DPI do Windows (100–200%). O mínimo da janela deixa de ser maior que o ecrã; ao mudar de monitor ou de escala o layout reajusta.

## ★ FastFile 3.0.5.196 (interno) — Python no Assistente + memo da pergunta (setembro/2026)

- **v3.0.5.196 (interno):** O Assistente ganha o botão **Python** junto de Traduzir/Sugerir/Limpar/Copiar (segunda linha se não couber). Abre o Script Engine já existente, que aplica o Python às linhas selecionadas ou marcadas. O memo da pergunta e o contador de caracteres deixam de ficar cortados.

## ★ FastFile 3.0.5.195 (interno) — Filtro vazio = sem filtro (setembro/2026)

- **v3.0.5.195 (interno):** No edit do Filtro/Grep, apagar o padrão (OnChange ou Aplicar com campo vazio) mostra de novo todas as linhas, como o botão **Limpar**.

## ★ FastFile 3.0.5.194 (interno) — Botão Ler (F5) ao lado do MRU (setembro/2026)

- **v3.0.5.194 (interno):** Com `edtFileName` preenchido, aparece à esquerda do MRU um botão que lê o ficheiro (o mesmo que F5). Vazio ou “Select a file …” esconde o botão.

## ★ FastFile 3.0.5.193 (interno) — Motor 100% Unicode (setembro/2026)

- **v3.0.5.193 (interno):** Localizar, filtrar, substituir, editar e as varreduras do Assistente passam a converter o texto no **encoding do ficheiro** (UTF-8 / UTF-16 / UTF-32 / ANSI), sem truncar pela code page do Windows. A vista ganha UTF-32 LE/BE. A versão publicada continua `3.0.5.100`.

## ★ FastFile 3.0.5.192 (interno) — Restaurar visualização original em 11 idiomas (setembro/2026)

- **v3.0.5.192 (interno):** O menu/dica **Restaurar visualização original** passa a ter as 11 línguas da aplicação, com acentos correctos.

## ★ FastFile 3.0.5.191 (interno) — Traduzir/Limpar/Copiar na ListView (setembro/2026)

- **v3.0.5.191 (interno):** A ListView e o modo Select (checkbox) ganham no fundo os botões **Traduzir**, **Limpar** e **Copiar** no mesmo estilo do Assistente, a agir só sobre as linhas selecionadas ou assinaladas.

## ★ FastFile 3.0.5.190 (interno) — Filtro à esquerda + restaurar janela flutuante (setembro/2026)

- **v3.0.5.190 (interno):** O Filtro/Grep deixa de reservar a coluna do título à esquerda. Com o painel encaixado, ↗ e o menu de contexto oferecem **Restaurar janela flutuante** (última posição gravada).

## ★ FastFile 3.0.5.189 (interno) — Dock on só na faixa de origem (setembro/2026)

- **v3.0.5.189 (interno):** Soltar o painel flutuante já não o encaixa só porque está sobre a janela principal. Encaixa só com o cursor na faixa de origem (direita / topo). O primeiro soltar depois de desprender fica onde se largou.

## ★ FastFile 3.0.5.188 (interno) — Dock em qualquer ponto do painel (setembro/2026)

- **v3.0.5.188 (interno):** Arrastar o Filtro/Grep ou o Assistente a partir de qualquer zona do painel (título, fundos, rótulos) desprende; soltar em qualquer ponto da área de origem encaixa. Campos de texto, botões e splitters continuam a receber o clique.

## ★ FastFile 3.0.5.187 (interno) — Assistente dock off sem wrapper (setembro/2026)

- **v3.0.5.187 (interno):** Ao voltar do modo flutuante, o chat encaixa outra vez à direita do form (já não entra no wrapper) e reconstrói o título / pergunta / resposta.

## ★ FastFile 3.0.5.186 (interno) — Sem vazio sob o filtro + assistente ao reencaixar (setembro/2026)

- **v3.0.5.186 (interno):** O Filtro/Grep volta compacto ao encaixar (some o espaço em branco por baixo). O assistente recoloca o título no topo e zera as faixas vazias do wrapper depois do dock on/off.

## ★ FastFile 3.0.5.185 (interno) — Relayout do filtro + dock-on + splitters no wrapper (setembro/2026)

- **v3.0.5.185 (interno):** Ao voltar o Filtro/Grep para o form, o layout é reaplicado e o aviso idle deixa de duplicar o TextHint. Splitters de altura do assistente ficam no wrapper (cima = espaço de cima, baixo = espaço de baixo). Clique no título flutuante já não inicia arrasto imediato — ↙, duplo clique e soltar sobre a janela principal encaixam.

## ★ FastFile 3.0.5.184 (interno) — Borda fina, texto visível, dock-on e splitters (setembro/2026)

- **v3.0.5.184 (interno):** Faixa esquerda do Filtro/Grep mais fina. O texto de ajuda do padrão deixa de ser cortado (`TextHint` no campo). O assistente reencaixa de verdade (já não volta a soltar ao soltar na direita / × / duplo clique). Splitter de cima mexe no espaço de cima; o de baixo mexe no espaço de baixo.

## ★ FastFile 3.0.5.183 (interno) — Altura compacta + grips + dock-on (setembro/2026)

- **v3.0.5.183 (interno):** Filtro/Grep e bloco de pergunta do Assistente ficam mais baixos. Grips no topo e na base redimensionam a altura com o painel encaixado ou flutuante. O assistente reencaixa ao soltar na faixa direita ou com duplo clique no título.

## ★ FastFile 3.0.5.182 (interno) — Arrastar para desprender / encaixar (setembro/2026)

- **v3.0.5.182 (interno):** Arrastar o título do Assistente IA ou do Filtro/Grep desprende o painel; arrastar a janela de volta à borda original (direita / topo) encaixa de novo. A faixa verde indica a zona de encaixe.

## ★ FastFile 3.0.5.181 (interno) — i18n barra + Export dos modais (setembro/2026)

- **v3.0.5.181 (interno):** Merge lines / Split Files / Edit / Select e o botão `&Export...` (Sobre, Splash, histórico) passam a ter HU, PL, RO, CZ e PT-PT. O seed em inglês já não deixa esses rótulos em inglês.

## ★ FastFile 3.0.5.180 (interno) — Splitter de altura + painéis flutuantes (setembro/2026)

- **v3.0.5.180 (interno):** Filtro/Grep ganha splitter de altura. O assistente ganha splitter entre pergunta e resposta. Os dois painéis desprendem para janela flutuante (↗) e encaixam de novo (↙ ou fechar a janela). Posição e tamanho ficam no `ASkin.ini`.

## ★ FastFile 3.0.5.179 (interno) — Chrome do assistente no prompt (setembro/2026)

- **v3.0.5.179 (interno):** O × e o atalho `Ctrl+Alt+A` passam para a linha de «O que deseja fazer?», à direita do texto. O cabeçalho fica só com o título.

## ★ FastFile 3.0.5.178 (interno) — Alerta com contagem 10s (setembro/2026)

- **v3.0.5.178 (interno):** Aviso «Arquivo salvo» (assistente e export do script) ganha contador + barra de 10 s e some sozinho; o × continua a fechar na hora. Mensagens informativas (`ShowAppMessage`, ficheiro/pasta gravados, export concluído) usam o mesmo cartão.

## ★ FastFile 3.0.5.177 (interno) — Overlay ao trocar idioma (setembro/2026)

- **v3.0.5.177 (interno):** Troca de idioma abre o SmoothLoading com progressbar; título e etapas já no idioma novo (sem Cancel).

## ★ FastFile 3.0.5.176 (interno) — Francês: pente fino + acentos (setembro/2026)

- **v3.0.5.176 (interno):** Ao mudar o idioma, a barra de filtro (Contient / saisissez un motif…) e o tempo de leitura passam a ser retraduzidos. Acentos FR via `#nnn` (Édition, Temps de lecture, Détails, etc.).

## ★ FastFile 3.0.5.175 (interno) — Contador 500 sem cortar o texto (setembro/2026)

- **v3.0.5.175 (interno):** O 500 deixa de tapar a última linha (faixa própria sob o texto). Pergunta longa ganha barra de rolagem só quando não cabe — nada fica cortado.

## ★ FastFile 3.0.5.174 (interno) — Acentos do modal ? e chrome do assistente (setembro/2026)

- **v3.0.5.174 (interno):** Modal de formatos: «extensões», «Código-fonte» e equivalentes nos 11 idiomas. Rótulos visíveis (Traduzir/Sugerir/dicas/contador/aviso de arquivo) com a mesma acentuação.

## ★ FastFile 3.0.5.173 (interno) — Contador 500 no campo da pergunta (setembro/2026)

- **v3.0.5.173 (interno):** O 500 sai da barra de ferramentas e fica no canto do campo da pergunta. O `?` volta a ficar depois de Copiar, sem cobrir o botão nem o contador.

## ★ FastFile 3.0.5.172 (interno) — ? e contador 500 sem sobrepor (setembro/2026)

- **v3.0.5.172 (interno):** O `?` deixa o fluxo da esquerda e fica à esquerda do contador, com folga — já não cobre o 500.

## ★ FastFile 3.0.5.171 (interno) — Extensão inválida bloqueia o Enviar (setembro/2026)

- **v3.0.5.171 (interno):** Pedido de formato que o compose não grava (XLSX, etc.) é recusado no **Enviar**: diálogo + exit, sem mandar a pergunta à IA.

## ★ FastFile 3.0.5.170 (interno) — Formatos suportados (? + recusa) (setembro/2026)

- **v3.0.5.170 (interno):** Pedido de extensão que o compose não grava (ex. XLSX) deixa de cair em `.md`: abre um diálogo com os tipos suportados e a resposta no chat. O `?` ao lado de Copiar mostra a mesma lista.

## ★ FastFile 3.0.5.169 (interno) — Compose TXT não vira .md (setembro/2026)

- **v3.0.5.169 (interno):** «Gerar um arquivo em TXT» deixa de gravar `compose_*.md`. O token de formato `txt` / `.txt` escolhe a extensão `.txt` (o `.md` só fica como default quando nenhum formato é pedido).

## ★ FastFile 3.0.5.168 (interno) — Cartão de arquivo + Limpar/Copiar + 500 caracteres (setembro/2026)

- **v3.0.5.168 (interno):** O aviso «arquivo salvo» passa a cartão (faixa verde, ligações e ações na horizontal). Limpar e Copiar ficam na barra do Traduzir/Sugerir, no mesmo formato. O campo da pergunta tem limite de 500 caracteres com contador regressivo (Limpar volta a 500).

## ★ FastFile 3.0.5.167 (interno) — Prefixo + contains na mesma pergunta (setembro/2026)

- **v3.0.5.167 (interno):** «Quantas linhas iniciam com 231556 e quantas têm Bianca (parcial) e o total» deixa de responder só o prefixo. O host corre `count_line_prefixes` e `count_matching_lines` na mesma resposta (agulha estrutural: aspas ou token antes de `(parcial)`).

## ★ FastFile 3.0.5.166 (interno) — Aviso de arquivo salvo no painel (setembro/2026)

- **v3.0.5.166 (interno):** O balão flutuante some. Depois de gerar um ficheiro, o assistente mostra um painel fixo: título, **nome do ficheiro** (clique abre) e **pasta** (clique seleciona no Explorer), mais Abrir / Pasta / Copiar / Validar / Fechar.

## ★ FastFile 3.0.5.165 (interno) — MRU não fecha após o balão (setembro/2026)

- **v3.0.5.165 (interno):** Depois de gerar um ficheiro e clicar no balão, a lista de recentes abria e fechava no mesmo clique. O `ComboBox` nativo e o `Hide` no `MouseDown` do balão deixavam o clique atravessar. A caixa de recentes passa a ser um painel (como o botão MRU de ficheiros); o balão só desaparece no `MouseUp`.

## ★ FastFile 3.0.5.164 (interno) — MRU ancorado no combo (setembro/2026)

- **v3.0.5.164 (interno):** A lista de perguntas recentes deixa de abrir no canto superior esquerdo (`PopupParent` recriava a janela em 0,0). Fica debaixo do combo. Frases com `/` ou um caminho no meio já não são desenhadas como ficheiro (texto colado).

## ★ FastFile 3.0.5.163 (interno) — Balão legível + MRU que fica aberto (setembro/2026)

- **v3.0.5.163 (interno):** O balão «arquivo salvo» mede título e corpo com quebra de linha e abre **abaixo** da faixa (já não corta o texto). O dropdown de perguntas recentes ignora o clique do combo nativo e só fecha com um clique novo fora da lista.

## ★ FastFile 3.0.5.162 (interno) — Balão clicável (não VCL TBalloonHint) (setembro/2026)

- **v3.0.5.162 (interno):** O balão «arquivo salvo» deixa de ser `TBalloonHint` (cliques atravessam). Passa a ser uma janela própria: clique em qualquer sítio fecha; some também aos 10 s.

## ★ FastFile 3.0.5.161 (interno) — Balão «arquivo salvo»: clique fecha (setembro/2026)

- **v3.0.5.161 (interno):** O `TBalloonHint` da VCL devolve `HTTRANSPARENT`, por isso o clique atravessava o balão. Passa a interceptar o clique na janela do balão e fecha-o.

## ★ FastFile 3.0.5.160 (interno) — MRU: independente do balloon / AlphaControls (setembro/2026)

- **v3.0.5.160 (interno):** Clicar no balão «arquivo salvo» voltava a fechar o dropdown de recentes (o controlador AlphaControls trata deactivate/CM_CANCELMODE do balloon como clique fora). A lista MRU passa a `Show` próprio, só fecha com clique fora da janela, Escape ou escolha de item. O balloon é destruído ao clicar ou ao abrir o MRU.

## ★ FastFile 3.0.5.159 (interno) — MRU do chat: não fecha após Enviar (setembro/2026)

- **v3.0.5.159 (interno):** Depois do primeiro Enviar (overlay + hint/balloon «arquivo salvo»), o dropdown de perguntas recentes abria e fechava no mesmo clique. O bloqueio de fecho passa a aplicar-se **depois** do `ShowPopupForm` (quando o AlphaControls já tem o handler), cancela hints/balloon e ignora capture residual.

## ★ FastFile 3.0.5.158 (interno) — MRU: i18n completo nos 11 idiomas (setembro/2026)

- **v3.0.5.158 (interno):** Textos do dropdown MRU (título, procura parcial, limpar, sem resultados, mostrar mais, voltar aos 10, propriedades, remover) passam a ter acentos e formas completas em ES/FR/DE/IT/PL/RO/HU/CZ. Corrigido o typo checo `nedeavne`.

## ★ FastFile 3.0.5.157 (interno) — MRU do chat: remover item (setembro/2026)

- **v3.0.5.157 (interno):** O dropdown de perguntas recentes do Assistente passa a ter o mesmo botão de remover da lista MRU do `edtFileName` (ícone à direita; não apaga ficheiros). A lista e o INI actualizam de imediato.

## ★ FastFile 3.0.5.156 (interno) — Traduzir: Unicode e tradução completa (setembro/2026)

- **v3.0.5.156 (interno):** Romeno→português deixava `și`/`fișierul`/`explicațiile` e virava `?i` / `fi?ierul`. O Traduzir passa a exigir tradução **completa** para o idioma de destino e a decodificar `\uXXXX` em Unicode (letras que não cabem em Latin-1).

## ★ FastFile 3.0.5.155 (interno) — MRU do chat não fecha ao abrir (setembro/2026)

- **v3.0.5.155 (interno):** O dropdown de perguntas recentes do Assistente abria e fechava no mesmo clique (o combo nativo + o popup AlphaControls). Passa a ignorar o clique de abertura até o rato soltar.

## ★ FastFile 3.0.5.154 (interno) — I/O do Assistente = mesmo motor do F5, AI-first (setembro/2026)

- **v3.0.5.154 (interno):** A rapidez deixa de ser um atalho só para «contar linhas». Prefixo, contains e collect usam o leitor binário de 256 KB (como o F5). O total vem do índice do Ler ou do último scan (sem reler). **Sem** teste NL a decidir quando ser rápido.

## ★ FastFile 3.0.5.153 (interno) — Contagem do Assistente tão rápida quanto o Ler/F5 (setembro/2026)

- **v3.0.5.153 (interno):** `count_line_prefixes` / total de linhas do chat deixam de usar `ReadLn` Unicode (uma alocação por linha). Passam a ler o disco em blocos de 256 KB, como o Ler (F5). Perguntas com prefixos digitais não relêem o ficheiro inteiro **antes** de chamar a IA — a passagem local já devolve o total.

## ★ FastFile 3.0.5.152 (interno) — Chat: ficheiro obrigatório antes da IA; Traduzir ≠ Enviar (setembro/2026)

- **v3.0.5.152 (interno):** Se a pergunta é sobre um ficheiro (linhas, PDF, prefixos, «fișierul»/«esse arquivo») e `edtFileName` está vazio (e sem caminho na pergunta), o chat recusa **localmente** com `NoFileOpen` — não envia à IA para depois criticar. **Traduzir** só traduz o texto da pergunta: deixa de disparar Enviar (`Default=False`; Enter no menu de idioma não envia).

## ★ FastFile 3.0.5.151 (interno) — UnConsts: sidecars MRU / logs / Skins (setembro/2026)

- **v3.0.5.151 (interno):** Ficheiros ao lado do EXE que ainda estavam literais (`mru_*.ini`, `Assistant.log`, `icon_help.png`, `Skins`, `logo.bmp`, `ConsumerAI_Session_Debug.log`) passam a constantes em `UnConsts`.

## ★ FastFile 3.0.5.150 (interno) — UnConsts: pastas ConsumerRAG / Build (setembro/2026)

- **v3.0.5.150 (interno):** Nomes de pasta/ficheiro que estavam literais (`data`, `rag_workspace`, `Build`, `data-lake-duckdb-main`, `dist`) passam a constantes em `UnConsts`, no mesmo padrão de `FASTFILE_TEMP_DIR`.

## ★ FastFile 3.0.5.149 (interno) — Chat: caminho na pergunta → edtFileName (setembro/2026)

- **v3.0.5.149 (interno):** Se a pergunta traz um caminho Windows completo, o host valida no disco e, se existir, copia para `edtFileName` (sem Ler ainda). Se o ficheiro não existir, o chat recusa e **não** chama a IA. Sem caminho na pergunta, o ficheiro do campo é o sujeito.

## ★ FastFile 3.0.5.148 (interno) — SmoothLoading visível no Enviar (setembro/2026)

- **v3.0.5.148 (interno):** O overlay do Assistente deixava de se ver: fade de **3,6 s** a partir de alpha **6** (janela e barra “fantasma”). Passa a aparecer **opaco de imediato**, com a barra mais alta e mais contraste.

## ★ FastFile 3.0.5.147 (interno) — Assistente 100% AI-first no Enviar (setembro/2026)

- **v3.0.5.147 (interno):** O chat **Enviar** deixa de interceptar NL (contagem de linhas, validar fonte, «leia o arquivo»). Perguntas compostas em qualquer dos 11 idiomas vão à IA — ex. *explica o ficheiro + quantas linhas + gera um PDF* → `compose_document`, com `lines=N` real no chat e no PDF. O host só completa path, `pdf`/`docx`/`odt`/`rtf`, aspas (nunca o nome `PI121106.txt`) e códigos numéricos. Não troca `compose_document` por contagem de prefixos.

## ★ FastFile 3.0.5.146 (interno) — Assistente: comandos iguais nos 11 idiomas (setembro/2026)

- **v3.0.5.146 (interno):** Pedido composto em romeno (`7157414` + total de linhas + PDF) deixava de ir à IA: o host via só `cate linii` (padrão PT) e respondia a contagem. `pdf`/`docx` e códigos numéricos longos passam a ser sinais **estruturais** (qualquer idioma da app), sem exigir «gera um PDF».

## ★ FastFile 3.0.5.145 (interno) — MRU: some se o ficheiro já não existe (setembro/2026)

- **v3.0.5.145 (interno):** Se o item dos recentes já não existe no disco, **propriedades** e **abrir/Ler** avisam e **removem só da lista MRU** (não apagam nada). O dropdown actualiza na hora.

## ★ FastFile 3.0.5.144 (interno) — MRU: glifos com tamanho fixo (setembro/2026)

- **v3.0.5.144 (interno):** Ícones do dropdown MRU deixam de usar `TsCharImageList.Draw` (bitmap maior na 1ª pintura, menor no hover). Passam a ser desenhados em caixa fixa `16px` (escalada) com FontAwesome + clip.

## ★ FastFile 3.0.5.143 (interno) — MRU: ícones estáveis e propriedades sem fechar (setembro/2026)

- **v3.0.5.143 (interno):** Ícones de propriedades/remover no dropdown MRU deixam de mudar de tamanho no hover. Clicar em **propriedades** mantém a lista aberta enquanto o diálogo do Windows está visível.

## ★ FastFile 3.0.5.142 (interno) — MRU edtFileName: propriedades e remover (setembro/2026)

- **v3.0.5.142 (interno):** No dropdown de ficheiros recentes (`edtFileName`), cada linha ganha dois ícones à direita: **propriedades** (diálogo do Windows do próprio ficheiro) e **remover da lista** (só o MRU / `mru_files.ini`, **não** apaga do disco). Filtro e perguntas do Assistente não mudam.

## ★ FastFile 3.0.5.141 (interno) — Massa Q1–20: mesmo erro «leia primeiro» (setembro/2026)

- **v3.0.5.141 (interno):** Pente fino **AI-first** (sem mapa Q1–20). `find_text` / `goto_line` / `apply_filter` partilham auto-Read se `edtFileName` tem path e o stream ainda não existe. Contagem de prefixos corre no disco (não precisa de Ler). Se a pergunta pede o total de linhas e o índice ainda é 0, conta LF no ficheiro. `salva em Word` é id de formato (como `pdf`), não o substantivo *word*. O resultado de `count_line_prefixes` inclui sempre o N do scan. PDF de filtro continua sem despejar metadados.

## ★ FastFile 3.0.5.140 (interno) — Filtro+PDF: auto-Ler e linhas reais (setembro/2026)

- **v3.0.5.140 (interno):** `apply_filter` com caminho em `edtFileName` deixa de pedir «Leia o arquivo primeiro» — faz o Read e aplica o filtro depois. O PDF de filtro+resumo **não** duplica criação/modificação/tamanho; o corpo é o resumo pedido e até 100 linhas que contêm o texto (scan em disco se o índice ainda não estiver pronto). `no máximo 100 registros` preenche `max_lines`.

## ★ FastFile 3.0.5.139 (interno) — Validar fonte: frases PT + diálogo filtrado (setembro/2026)

- **v3.0.5.139 (interno):** Chat *«quais linguagens que a aplicação valida?»* reconhecido (token `valida` sem espaço). *recarregar o/algum fonte* abre o diálogo. Filtro do OpenDialog **sem** `*.*` — só `.py/.js/.jsx/.ts/.tsx/.mjs/.cjs`; extensão recusada continua a listar as linguagens. `TryCatalogResolveAction` mapeia `validate_source`.

## ★ FastFile 3.0.5.138 (interno) — Assistente Enviar: progresso real no SmoothLoading (setembro/2026)

- **v3.0.5.138 (interno):** Ao clicar **Enviar**, a barra do overlay deixa de ir 0→100 em loop (marquee). Passa a **determinate**: fases WinInet (ligar / enviar / esperar modelo / receber), creep lento até 78% enquanto o modelo pensa (nunca volta a 0), e percentagem real no scan de ficheiro (`count_*`). `UpdateAssistantWait` já não reinicia a barra.

## ★ FastFile 3.0.5.136–137 (interno) — Validar fonte no Assistente (setembro/2026)

Documento: [`DOC_ASSISTENTE_IA_VALIDAR_FONTE.md`](DOC_ASSISTENTE_IA_VALIDAR_FONTE.md) · atalhos [`DOC_ZS_ATALHOS.md`](DOC_ZS_ATALHOS.md) §18.

- **v3.0.5.136 (interno):** Botão **Validar** após compose; `.py` via `ScriptEngine.exe --validate`; `.js`/`.jsx`/`.ts`/`.tsx`/`.mjs`/`.cjs` via `CodeCheck.exe`; URLs em `UnConsts`; timeout `CODECHECK_VALIDATE_TIMEOUT_MS`.
- **v3.0.5.137 (interno):** Chat `validate_source` / *carregar o fonte pra validar* (diálogo filtrado); gate `VALIDATABLE_SOURCE_EXTS` **antes** do companion; resposta *quais linguagens valida?*; i18n `Assistant.Validate.SupportedLanguages` (+ NeedPath / PickTitle / Cancelled); prompt regra **8v**.

| Pedido | Resultado esperado |
|--------|-------------------|
| Validar após gerar `.py` / `.tsx` | Relatório OK ou ERROR:linha |
| `carregar o fonte pra validar` | OpenDialog → sintaxe |
| Extensão não suportada | Lista Python/JS/JSX/TS/TSX |

**Deploy:** republicar `ScriptEngine.exe` (com `--validate`) e `CodeCheck.exe` no FTP `fastfile_executables/`.

---

## ★ FastFile 3.0.5.100 — FilterBar dockada, toggles na status bar, chrome do assistente e count_matching (setembro/2026)

### Versão publicada
- **v3.0.5.100 (Current / Atual — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`3.0.5.100`**. **Ctrl+L** abre **FilterBar** dockada (combo de padrão, Aplicar/Continuar/Limpar/Ocultar, faixa peek, MRU dos últimos **20** filtros em `ASkin.ini` `[FilterRecentPatterns]`). Clique na status bar em **Mode/Wrap/Tail/Filter/Marks/View** faz toggle. **Assistente IA:** chrome suave, `TsPanel` + `SkinData.CustomColor`, tool **`count_matching_lines`** (contagem local contains/parcial, AI-first). Galeria **Mais ferramentas:** fundo azul suave em gradiente; pesquisa/ESC polidos. Sync de docs interno **.101**.

### Versões internas (diluídas, sem duplicar 3.0.5.0)
- **v3.0.5.91 (interno):** Assistente — UI remodelada (accent, header, limpar pergunta, Segoe UI; ESC limpa pergunta antes de fechar).
- **v3.0.5.92 (interno):** **`count_matching_lines`** AI-first — contagem contains/parcial local (evita ConsumerAI 500); IA escolhe a tool + `filter_text`.
- **v3.0.5.93 (interno):** Status bar Mode/Wrap/Tail/Filter/Marks/View — clique do rato faz toggle.
- **v3.0.5.94 (interno):** Assistente — superfície, accent, cards com borda suave, tipografia, badge de atalho, botões/status coloridos.
- **v3.0.5.95 (interno):** Assistente — `TsPanel` + `CustomColor` (AlphaSkins); accent 8 px e header contrastante.
- **v3.0.5.96 (interno):** Filtro/Grep (Ctrl+L) — barra dockada (Edit da string, Aplicar/Continuar/Limpar/Ocultar, peek, status de hits).
- **v3.0.5.97 (interno):** FilterBar — `BuildChrome` só após `Parent` (evita `EInvalidOperation` no Ctrl+L).
- **v3.0.5.98 (interno):** FilterBar — status em linha completa; i18n 11 idiomas (acentos `#nnn`).
- **v3.0.5.99 (interno):** FilterBar — dropdown MRU últimos 20 (`ASkin.ini`); i18n `FilterBar.Recent*` 11 idiomas.
- **v3.0.5.100 (interno):** Mais ferramentas — itens com gradiente azul suave (`$00E8F4FF`); FilterBar.Recent* confirmado.
- **v3.0.5.101 (interno):** Docs sync — `APPLICATION_VERSION` 3.0.5.100, CHANGELOG/README/ROADMAP/`DOC_ZS_ATALHOS`/`DOCUMENTACAO_MODELOS_IA`, F1 Filter+Assistant, i18n linha Ctrl+L.

### Como usar
| Item | Detalhe |
|------|---------|
| Filtro / Grep | **Ctrl+L** — FilterBar dockada; combo MRU; Aplicar / Continuar / Limpar / Ocultar |
| Status bar | Clique em Mode, Wrap, Tail, Filter, Marks ou View para alternar |
| Contar ocorrências | Assistente: «quantas linhas contêm X» → `count_matching_lines` (local) |
| Mais ferramentas | Itens com fundo azul suave; pesquisa e ESC melhorados |

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **3.0.5.91–101** / publicada **3.0.5.100**; **compose / trava / `fastfile_assistant`** permanecem na secção **3.0.5.0** seguinte.

---

## ★ FastFile 3.0.5.0 — Assistente IA: compose (docs/código), Clear/Copy, trava de segurança e pasta `fastfile_assistant` (agosto/2026)

### Versão publicada
- **v3.0.5.0 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`3.0.5.0`**. O **Assistente IA** (Ctrl+Alt+A) passa a **gerar ficheiros** (compose): resumo → Word/RTF/DOCX/ODT/PDF; código em várias linguagens (Python, JS/TS/React, Go, Java, C++, C#, …); classificador de intenção + mapa de capacidades com *anti-phrases* (resumo Word ≠ RAG; gerar `.py` ≠ Script Engine). Saída em **`fastfile_assistant\`** (não misturar com `fastfile_temp`). Botões **Limpar** / **Copiar** na resposta; mensagem de gravação só com caminho completo + linha em branco antes do tempo IA. **Trava de segurança:** recusa vírus/malware/formatar disco/shell do SO; bloqueia gravação de `.exe`/`.bat`/`.vbs`/etc.

### Versões internas (diluídas, sem duplicar 3.0.4.x)
- **v3.0.5.1 (interno):** **`compose_document`** — pipeline resumo→RTF; **`uFastFileAssistantIntent`**, Catalog (`UserWantsComposeSourceCode` / Word/PDF/ODT), Map ingest + anti-phrases; gateway JSON `resposta` (`uFastFileAIClient`).
- **v3.0.5.2 (interno):** **`uFastFileComposeExport.pas`** — RTF/DOCX/ODT/PDF; **`FASTFILE_ASSISTANT_OUT_DIR`** / `FastFileAssistantOutPath`; extensões multi-linguagem em `GuessComposeExtension`.
- **v3.0.5.3 (interno):** UI **Limpar** / **Copiar** (`LayoutInputControls`); **`ComposeSavedDetail`** só caminho; **`BuildReplyWithTiming`** com linha em branco antes do elapsed.
- **v3.0.5.4 (interno):** **`UserQuestionIsOutOfScopeOrHarmful`** alargado; **`IsForbiddenComposeExtension`**; prompts de compose recusam malware.
- **v3.0.5.5 (interno):** F1 **`FF_HELP.AssistantBlock`**; i18n **11 idiomas**; Version History + README + ROADMAP + `DOC_ZS_ATALHOS.md` + `DOCUMENTACAO_MODELOS_IA.md`.

### Internacionalização (11 idiomas)
- UI assistente: Limpar/Copiar, estados clipboard, compose salvo, trava de segurança, abrir em Word/PDF.
- F1: bloco Assistente actualizado (compose, pasta `fastfile_assistant`, segurança).
- Version History (`miVersionHistoryClick`) actualizado.

### Como usar
| Item | Detalhe |
|------|---------|
| Assistente IA | **Ctrl+Alt+A** — perguntar em linguagem natural |
| Resumo → documento | Ex.: «resumo … formato word / .docx / .pdf / .odt» |
| Gerar código | Ex.: «gere uma classe em Java…» → ficheiro em `fastfile_assistant\` |
| Limpar / Copiar | Botões entre Enviar e Executar ação |
| Segurança | Pedidos de vírus/formatar disco/shell são bloqueados |

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **3.0.5.x**; **3.0.4.0** e trilhos **3.0.4.1–6** permanecem na secção seguinte.

---

## ★ FastFile 3.0.4.0 — Chat IA avançado (arquivo) em GB+, scroll dos chats e correção de acentuação (julho/2026)

### Versão publicada
- **v3.0.4.0 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`3.0.4.0`**. **Chat IA avançado (arquivo)** (Ctrl+Alt+R) abre ficheiros de qualquer tamanho rapidamente — **`ConsumerRAG.py`** usa por predefinição **FastTextRAG** (busca lexical em streaming, sem embeddings antecipados), pelo que um **TXT de 3,6 GB** abre depressa; indexação semântica completa passa a ser **opcional** (`--semantic-index`). **Cancelar carga** / **Fechar** deixam de bloquear a UI. **Comparar/Mesclar** e histórico de sessão corrigem *mojibake* (acentuação). A **roda do rato** sobre qualquer painel de chat IA rola o próprio histórico. **Ler** (Ctrl+1) com ficheiro já aberto abre o seletor e carrega o novo ficheiro. Botão **Sobre** da barra encurtado (`titlebar.about`, 11 idiomas).

### Versões internas (diluídas, sem duplicar 3.0.3.x)
- **v3.0.4.1 (interno):** **`data-lake-duckdb-main/ConsumerRAG.py`** — **FastTextRAG** como modo predefinido (streaming lexical, sem embeddings imediatos); imports pesados (lancedb/numpy) preguiçosos; parâmetros de chunk/overlap/max-chunks e *overview budget*; lançamento a partir do Delphi deixa de forçar `--semantic-index`/`--keep-workspace`; progresso `%`/ETA na bridge; **`smoke_test_consumer_rag_exe.py`** timeout **300 s** (extração onefile a frio); correcções de empacotamento PyInstaller (`build_exe_consumer_rag.bat`).
- **v3.0.4.2 (interno):** **`MainUnit.pas`** — **`StopConsumerRAGProcess`** não bloqueante (`TerminateProcess` imediato, fecho de pipes, `WaitForSingleObject` 750 ms na thread leitora, liberta objecto se preso); **`ConsumerRAGCloseClick`** oculta o painel primeiro; **`ConsumerRAGCancelClick`** protege excepções em `StopConsumerRAGProcess` / `PurgeConsumerRAGTempData` e desactiva o botão; `FConsumerRAGCloseButton`/`FConsumerRAGCancelButton` `BringToFront`; `FConsumerRAGTitleLabel.Enabled := False` (não intercepta cliques).
- **v3.0.4.3 (interno):** **`uTextEncoding.pas`** — `RawBytesToDisplayString`, `DetectTextEncodingFromBytes`, `DetectTextFileEncoding`; **`uCompareMergeUI.pas`** — `ReadTextFileLineSlice` lê bytes como `AnsiString` (`SetString(seg, PAnsiChar(@Buf[AStart]), ALen)`), detecta encoding + salta BOM e converte para exibição (`DisplayTextFromFileBytes`); `ScanSessionJournalStream`/`StreamJournalTailLinesIntoList` usam `RawBytesToDisplayString`; **`uFileSessionHistory.pas`** — `FFAppendRawLine` escreve o registro de sessão em **UTF-8** (`UTF8Encode`).
- **v3.0.4.4 (interno):** **`ActionReadFileExecute`** — com ficheiro carregado abre `TOpenDialog` e carrega de imediato (`DoShowPanelReadFile` + `DoRead`); **`HwndInSideChatPanels`**, **`PointInSideChatPanels`**, **`TryScrollSideChatWheel`**; **`FormMouseWheel`** e **`ScriptMemoAppMessage`** encaminham `WM_MOUSEWHEEL` para o memo do chat sob o rato (RAG/SQL/Assistente/Script) antes de scroll/zoom da ListView; `btnSplash.Caption := Tr('titlebar.about', 'About')` (+ `MainUnit.dfm`).
- **v3.0.4.5 (interno):** F1 **`FF_HELP.AIChatFileBlock`**; i18n **11 idiomas** (`Open file`, `titlebar.about` já existente, `Cancel loading`/`Loading cancelled`/`Cancelled`/`Temporary RAG index cleared`, `AI Chat (SQL)`/`Advanced AI Chat (file)`); Version History + README + ROADMAP + `DOC_ZS_ATALHOS.md` + `DOCUMENTACAO_MODELOS_IA.md`.
- **v3.0.4.6 (interno):** **Script Engine** — Run Script respeita seleção da ListView (não força o ficheiro inteiro após filtro); diálogo **todas vs selecionadas** (só quando há seleção) + confirmação com contagem (`SCRIPT_ENGINE_SCOPE_PROMPT` / `CONFIRM_SEL` / `CONFIRM_ALL`, 11 idiomas); **Cancelar** no overlay chama `AbortScriptEngineRunOnCancel` (`TerminateProcess` + limpeza diferida `WM_USER+438`).

### Internacionalização (11 idiomas)
- F1: bloco **`FF_HELP.AIChatFileBlock`** (Chat IA avançado em GB+, cancelar/fechar sem travar, scroll dos chats, Ler abre seletor, acentuação em comparar/mesclar).
- UI: **`Open file`** (título do diálogo de Ler) traduzido; strings de cancelar/fechar RAG e nomes de menu Chat IA já cobertos.
- Version History (`miVersionHistoryClick`) actualizado.

### Como usar
| Item | Detalhe |
|------|---------|
| Chat IA avançado (arquivo) | **Ctrl+Alt+R** — perguntas sobre o ficheiro aberto; abre rápido mesmo em GB+ |
| Ficheiros grandes | FastTextRAG (streaming) por defeito; `--semantic-index` só quando quiser embeddings |
| Cancelar/Fechar | Painel oculta na hora; plugin parado em segundo plano |
| Scroll do chat | Roda (ou Ctrl+roda) sobre o painel de chat rola o histórico, não a lista |
| Ler (Ctrl+1) | Com ficheiro aberto, abre o seletor e carrega o escolhido |

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **3.0.4.x**; **3.0.3.0** e trilhos **3.0.3.1–5** permanecem na secção seguinte.

---

## ★ FastFile 3.0.3.0 — Host Win64, scan SWAR rápido e log de tempo (junho/2026)

### Versão publicada
- **v3.0.3.0 (Current / Atual — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`3.0.3.0`**. Port **Delphi 10.4.2 Win64** (`Build\Win64\FastFile.exe`) em paralelo com Win32; saída por plataforma + cópia `Skins\`; **log de operações** (canto superior direito) fiável no Win64 (`TListBox` + `AppendOperationTimerLog`); indexação **SWAR** (8 bytes; wide 32 bytes com AVX2) via **`uLineIndexScan.pas`**; barra de progresso **suave ~22 Hz** em leituras rápidas; scan paralelo com part-files **desligado** (`LINE_INDEX_PARALLEL_ENABLED=False`) após regressão em índice esparso (>2 GB).

### Versões internas (diluídas, sem duplicar 3.0.2.x)
- **v3.0.3.1 (interno):** **`FastFile.dproj`** / **`FastFile.dpr`** — plataforma Win64; `INVALID_HANDLE_VALUE`, mutex single-instance por arquitectura; `compile_verify_win64.bat`; `uSmoothLoading` ponteiro Win64 em scan.
- **v3.0.3.2 (interno):** build **Win32 → `Build\Win32\`**, **Win64 → `Build\Win64\`**; pre/post-build copia `Skins\` para pasta da plataforma.
- **v3.0.3.3 (interno):** **`MainUnit`** — `pnlTimerLog` + `TListBox` (substitui `TsMemo` AlphaControls no Win64); `AppendOperationTimerLog` centraliza escrita; log ao fim de `finishFileNameRead`.
- **v3.0.3.4 (interno):** **`uLineIndexScan.pas`** — `ScanBufferForLineFeeds` SWAR/wide; `TryParallelLineIndexScan` mantido mas desactivado; loop sequencial inline `ScanCardinalAt` em `TReadFileThread`.
- **v3.0.3.5 (interno):** **`PostReadProgress`** — throttle ~45 ms / catch-up permille; F1 **`FF_HELP.Win64IndexBlock`**; i18n **11 idiomas**; Version History + README + ROADMAP + `DOC_ZS_ATALHOS.md` + `DOCUMENTACAO_MODELOS_IA.md`.

### Internacionalização (11 idiomas)
- F1: bloco **`FF_HELP.Win64IndexBlock`** (host Win64, indexação SWAR, log de tempo, progresso suave).
- Version History (`miVersionHistoryClick`) actualizado.

### Como usar
| Item | Detalhe |
|------|---------|
| Build Win64 | Delphi 10.4 Sydney: `msbuild FastFile.dproj /p:Platform=Win64` ou `compile_verify_win64.bat` |
| Ler ficheiro (F5) | Scan SWAR rápido; ficheiros >2 GB só `temp_ckpt.txt` |
| Log de tempo | Canto superior direito — histórico de operações com duração |
| Progresso | Barra animada suave durante indexação (não salta em blocos de 8 MB) |

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **3.0.3.x**; **3.0.2.0** e trilhos **3.0.2.1–3** permanecem na secção seguinte.

---

## ★ FastFile 3.0.2.0 — Workspace vazio (logo) e seleção vertical em bloco (junho/2026)

### Versão publicada
- **v3.0.2.0 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`3.0.2.0`**. **Workspace vazio** com gradiente azul, logo FastFile + watermark em alta resolução (PNG 1200 px), textos centralizados, posição estável ao abrir/fechar assistente IA; **seleção vertical em bloco** (Ctrl/Alt+arrastar na coluna 2) mantém a largura escolhida ao soltar o rato — **F11** estende até ao fim da coluna só quando premido; i18n **11 idiomas** + F1 + docs.

### Versões internas (diluídas, sem duplicar 3.0.1.x)
- **v3.0.2.1 (interno):** **`MainUnit.pas`** — `IdleLogoBgFloat`, `PaintIdleLogoContent`, `ResolveBestIdleLogoPngPath` (escolhe maior PNG entre Build/Images), upscale Lanczos + cache `FIdleLogoPaintCache`, blend sem Mitchell 1:1, `IDLE_LOGO_PROCESS_REV` 30; PNG **`color1_icon_transparent_background.png`** 1200×867 em `Build\`.
- **v3.0.2.2 (interno):** correcção **regressão seleção vertical** — removido `ExpandColumnBlockSelectionToContentWidth` de `ListView1MouseUp`, `CheckListBox1MouseUp` e `SyncCheckListLayoutAfterSelectMode`; F11 mantém extensão opcional.
- **v3.0.2.3 (interno):** i18n **`FF_HELP.ReadPanelBlock`**, **`FF_HELP.IdleWorkspaceBlock`**; ajuda F1; **`DOC_IDLE_LOGO_WORKSPACE.md`**; sync README / ROADMAP / `DOC_ZS_ATALHOS.md` / `DOCUMENTACAO_MODELOS_IA.md`.

### Internacionalização (11 idiomas)
- F1: blocos **Read panel block/autofill** e **Idle workspace brand**.
- Version History (`miVersionHistoryClick`) actualizado.

### Como usar
| Item | Detalhe |
|------|---------|
| Workspace vazio | Abrir FastFile sem abas visíveis — logo + watermark + textos |
| Bloco vertical | Coluna conteúdo: **Ctrl** ou **Alt** + arrastar; **Ctrl+C** copia |
| Estender bloco | Com bloco activo: **F11** até largura total; sem bloco: **F11** = ecrã completo |
| Autofill | Coluna **Linha #**: arrastar para baixo (sem Ctrl/Alt) |

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **3.0.2.x**; **3.0.1.0** e trilhos **3.0.1.1–5** permanecem na secção seguinte.

---

## ★ FastFile 3.0.1.0 — Assistente (lista recentes), download de EXEs e Chat com IA (junho/2026)

### Versão publicada
- **v3.0.1.0 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`3.0.1.0`**. Comandos do assistente para **abrir o N.º ficheiro da lista de recentes** (`open_recent_file`, `recent_index`); correção de download automático de **ConsumerAI.exe**, **ConsumerRAG.exe** e **ScriptEngine.exe**; renomeação de UI **Chat com IA** / **Chat Avançado com IA** (11 idiomas); painéis Chat aceitam ficheiro aberto com sufixo `[READ ONLY]`; painel do assistente com **MemoReply** restaurado.

### Versões internas (diluídas, sem duplicar 3.0.0.x)
- **v3.0.1.1 (interno):** **`uFastFileAssistantCatalog.pas`** / **`uFastFileAssistant.pas`** — `ExtractRecentListIndexFromText`, `UserQuestionRefersToRecentFilesList`, `ApplyLocalIntentCorrection`; **`MainUnit`**: `AssistantCbGetRecentFilePathByListIndex`, `AssistantCbOpenRecentFileByIndex`, `open_recent_file` em `AssistantCbExecuteAction`; contexto `recent_N` em `AssistantCbGetContext`.
- **v3.0.1.2 (interno):** **`uFastFileExternalExe.pas`** — cookie PyInstaller corrigido (`MEI` + bytes binários); `IsValidDownloadedCompanionExe` (PyInstaller ou PE ≥ 4 MB); **`MainUnit.DownloadExecutableDirect`** — timeouts 1 h, erros WinInet explícitos, 3.ª tentativa **URLMon** (`URLDownloadToFile`).
- **v3.0.1.3 (interno):** i18n — menus **AI Chat** / **Advanced AI Chat** (11 langs); mensagens RAG/Chat, ajuda F1 (`Help shortcut:*`, `FF_HELP.AssistantBlock`); **`DOC_ZS_ATALHOS.md`**; remoção de sufixos `(C)`/`(A)` nos títulos de menu.
- **v3.0.1.4 (interno):** **`ResolveConsumerSourceFilePath`** — `CurrentEffectiveFilePath` + `fFileName` para iniciar Chat com IA / Chat Avançado sem falso “ficheiro inválido”.
- **v3.0.1.5 (interno):** **`uFastFileAssistant.pas`** — `MemoReply`, `PnlReply`, `ApplyAssistantSoftChrome`, `RefreshFastFileAssistantSurface`; **`Assistant.Error.RecentListOutOfRange`** (11 langs).

### Internacionalização (11 idiomas)
- `AI Chat`, `Advanced AI Chat`, títulos de painel com atalhos, mensagens de download/erro de motor, lista recentes fora de intervalo, bloco F1 do assistente actualizado.

### Como usar
| Item | Detalhe |
|------|---------|
| Assistente | Ex.: «quero ler o terceiro arquivo da lista» → abre a 3.ª linha de **Arquivos recentes** |
| Menu IA | **Chat com IA** (Ctrl+Shift+A), **Chat Avançado com IA** (Ctrl+Alt+R) |
| Download | EXEs em `hvogel.com.br/fastfile_executables/`; log em `Build\FastFile_Download.log` |

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **3.0.1.x**; o marco **3.0.0.0** e trilhos **3.0.0.1–7** permanecem na secção seguinte.

---

## ★ FastFile 3.0.0.0 — Marco de versão 3.0 (maio/2026)

### Versão publicada
- **v3.0.0.0 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`3.0.0.0`**. **Chegámos finalmente à versão 3.0** — consolidação do produto: assistente IA operacional maduro (comandos locais + gateway), reorganização do menu **Ferramentas/Sessão/Opções**, ferramentas **EmEditor** em ficheiros GB+, paridade **Zero Scan**, i18n **11 idiomas**, constantes de ficheiros temporários centralizadas.

### Versões internas (diluídas, sem duplicar o histórico 2.1.7.x)
- **v3.0.0.1 (interno):** **`uFastFilePaths.pas`** — caminhos `TEMPFILE`, `TEMP_CKPT_FILE`, `temp_filter_hits.bin`, scratch edit/merge junto ao EXE; **`UnConsts`** documenta nomes; correcção **`SysUtils.FindClose`** vs `Windows.FindClose`.
- **v3.0.0.2 (interno):** **`uFastFileAssistant.pas`** / **`uFastFileAssistantCatalog.pas`** — plano local alargado: filtrar+exportar, substituir tudo, dividir partes iguais, extrair 1/N, exportar intervalo ou linhas com texto; erros visíveis em **`TryHandleLocalSendQuery`** (sem falha silenciosa).
- **v3.0.0.3 (interno):** apagar linha com **filtro activo** — **`AssistantCbDeletePhysicalLine`** (linha física); **`uSmoothLoading`**: refresco da ListView após edição mesmo com **`FQuietFinish`**.
- **v3.0.0.4 (interno):** exportar filtrado / correspondências — thread para conjuntos grandes; preferência exportar para **.txt**; limites de área de transferência.
- **v3.0.0.5 (interno):** i18n assistente — mensagens locais, popup colar linhas, apagar linha, exportar/substituir/dividir (**`Set11`**, 11 idiomas, acentuação).
- **v3.0.0.6 (interno):** atalhos no painel do assistente — paridade com painel Read (**Ctrl+H/L/F**, **Ctrl+Shift+L/Q**, **Ctrl+Z/Y** desfazer ficheiro, **Ctrl+C/V**); bloco **F1** **`FF_HELP.AssistantBlock`** actualizado (v3.0).
- **v3.0.0.7 (interno):** merge do trilho **v2.1.7.29–31** (menu, **`uEmEditorFeatures`**, whitelist +12 acções do assistente) — detalhes mantidos nas secções **2.1.7.29/30/31** abaixo, não repetidos aqui linha a linha.

### Internacionalização (11 idiomas)
- Ajuda F1: **`FF_HELP.AssistantBlock`** (v3.0, atalhos com foco no assistente).
- Assistente: **`Assistant.Local.*`**, **`Assistant.Status.*`**, **`Assistant.Popup.PasteLinesFile`**, erros de validação local.

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas o salto **3.0** e trilhos **3.0.0.1–7**; o conteúdo equivalente já descrito em **v2.1.7.29–31** permanece nas secções seguintes como histórico pré-3.0.

### Como usar (Assistente v3.0)
| Item | Detalhe |
|------|---------|
| Menu | **IA → Assistente FastFile...** |
| Texto | Ex.: «filtrar linhas com X e exportar para txt», «substituir tudo A por B», «apagar última linha», «dividir em 3 partes» |
| Atalhos | Com foco no painel do assistente: mesmos atalhos do Read (**Ctrl+H**, **Ctrl+L**, **Ctrl+Shift+L**, **Ctrl+Z/Y**, etc.) |
| Versão | **Ajuda → Histórico de versões** destaca **VERSION 3.0** |

---

## Atualização incremental — Assistente: mais ações na whitelist (maio/2026) — trilho 2.1.7.31 (pré-3.0)

### Versão publicada
- **v2.1.7.31 (Anterior — incorporado em 3.0.0.0):** assistente com **+12 ações**: filtro (`open_filter`, `apply_filter`, `clear_filter`), exportar, deduplicar linhas, strings frequentes, checkboxes, ir para linha, código do caractere, abas merge, word wrap; parâmetros `filter_text`, `line_no`; contexto `lines=` / `filter_active=` / `tail_active=`.

---

## Atualização incremental — Assistente IA operacional Fases 2–4 (maio/2026)

### Versão publicada
- **v2.1.7.30 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.7.30`**; assistente **AI → Assistente FastFile** com JSON `explain`/`execute`/`unknown`, cadeias `actions[]` (ex.: abrir ficheiro e dividir em N partes após fim da leitura), acções adicionais (substituir, tail, comparar, extrair subset de partes), RAG leve por tópicos F1 (`uFastFileAssistantRAG.pas`), log opcional `Assistant.log` (`AssistantLog=1`), i18n 11 idiomas, secção F1 e Version History.

### Como usar
| Item | Detalhe |
|------|---------|
| Menu | **AI → Assistente FastFile...** |
| Arranque | `AssistantShowOnStartup=1` em `ASkin.ini` (predefinido) |
| Log | `AssistantLog=1` na secção `[FastFile]` |
| Testes | `DOC_ASSISTENTE_IA_CHECKLIST_TESTES.md` |

---

## Atualização incremental — Reorganização do menu, ferramentas EmEditor e análise GB+ (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.29 (Current / Atual — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.7.29`**; **`MainUnit.pas`**: barra de menus reorganizada — **Ferramentas** (Filtro/análise, Dividir/mesclar, Linhas, Tail, Automação, Exportar/limpar), **Sessão** (somente leitura, gravar/carregar sessão), **Opções** reduzido (apenas desempenho / ops. segmentadas); **`RebuildMainMenu`** + ícones; **`uI18n.AddCommonTranslationsMainMenuReorg`** (11 idiomas, acentuação corrigida).
- **v2.1.7.30 (interno):** **`uEmEditorFeatures.pas`** + **`FastFile.dpr`**: **Valor do código do caractere** (menu Visualizar); **Extrair strings frequentes** e **Excluir linhas duplicadas** (Ferramentas › Filtro e análise); diálogos e handlers em **`MainUnit`**.
- **v2.1.7.31 (interno):** desempenho em ficheiros **20–50 GB** sem congelar a UI — varredura **MMF** (`ScanFileLinesMMF`, buffer 8 MB); frequências com **buckets** + spill (> 8 MB); deduplicação com **`TDiskKeySet`** (hash encadeado em disco, offsets **Int64**); thread **`TEmEditorStatsThread`**; barra de progresso com **GB | MB/s | ~ETA** (~120 ms).
- **v2.1.7.32 (interno):** **`ConfirmDiskSpaceForPaths`** antes de reescrever ficheiro (dedup); **`AddCommonTranslationsEmEditorFeatures`** + bloco **F1** **`FF_HELP.EmEditorBlock`**; atalhos de menu **Alt+F,E,V,T,S,O** (11 idiomas); versão **F1** usa **`APPLICATION_VERSION`**.

### Internacionalização (11 idiomas)
- Menu: `Menu.Tools`, `Menu.Tools.*`, `Menu.Session`, `Menu.Options.Performance`.
- EmEditor: `Character Code Value...`, `Extract Frequent Strings...`, `Delete Duplicate Lines...`, `CharCode.*`, `EmEditor.*` (progresso, modos CSV, dedup, mensagens).
- Ajuda F1: `FF_HELP.EmEditorBlock`; texto da barra de menus actualizado (Tools / Session).

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **v2.1.7.29**–**.32**; Zero Scan / extrair partes **v2.1.7.25**–**.28** permanecem abaixo.

### Como usar (Ferramentas › Filtro e análise)
| Acção | Resultado |
|--------|-----------|
| **Visualizar › Valor do código do caractere** | Unicode U+, decimal, UTF-8 e offset na linha seleccionada (sem scan do ficheiro) |
| **Extrair strings frequentes** | Gera CSV `string,count`; modos linha/palavra/célula CSV; progresso em ficheiros GB+ |
| **Excluir linhas duplicadas** | Mantém a 1.ª ocorrência; chave linha inteira ou coluna CSV; confirma espaço em disco |

---

## Atualização incremental — Zero Scan (atalhos), extrair partes e última linha (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.25 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.7.25`**; **`MainUnit.pas`**: portabilidade **Zero Scan** sem índice denso — **Ctrl+G** linha física (`GotoPhysicalLine1Based`); **Ctrl+F/H** sem bloqueio de índice no arranque; **Replace All** em streaming; delete em lote via MMF; secção **F1** Zero Scan; regressão quando existe `temp.txt` (`UsesProportionalZeroScanScroll` = false). Documentação: **`DOC_ZS_ATALHOS.md`**, checklist **`DOC_ZERO_SCAN_CHECKLIST_TESTES.md`**.
- **v2.1.7.26 (interno):** ao sair da aplicação remove **`temp.txt`** + **`temp_ckpt.txt`** (`CleanupFastFileLineIndexFiles` em `FormClose` / `ShutdownApplicationWork`); constante **`TEMP_CKPT_FILE`** em **`UnConsts.pas`**.
- **v2.1.7.27 (interno):** **Extrair partes do arquivo** (**Ctrl+Shift+Q**, antes “fração”) — menu/aba/diálogo nos **11 idiomas**; ficheiros `basename.parte_1_de_8.ext` (`SplitFilePart.FilenamePart` / `FilenameOf`); diálogo de sucesso com scroll (`ShowSplitExportResultDialog`); **Zero Scan** passa contagem física à thread; **`RestoreViewAfterSplitExport`** + **`ReopenFileStreamsOnly`** repõe ListView após exportar com ficheiro aberto.
- **v2.1.7.28 (interno):** **Shift+End** em Zero Scan — **`DiscoverZeroScanLastPhysicalLine1Based`**: sonda regressiva na lista proporcional + **`TZeroScanDiscoverLastLineThread`** (`FastFileCountLinesLf` com progresso para ficheiros **> 256 MB**, ex. 20 GB); modo **checkbox** incluído; **`PhysicalLine1BasedForListLine0`** evita varredura O(ficheiro) no mapa proporcional; **`ZeroScan.DiscoveringLastLine`** i18n.

### Internacionalização (11 idiomas)
- Extrair partes: `E&xtract file parts...`, `Extract file parts from file`, `SplitFileFraction.*`, `SplitFilePart.FilenamePart` / `FilenameOf`, `SplitFileFraction.ResultTitle`.
- Zero Scan última linha: **`ZeroScan.DiscoveringLastLine`**.

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **v2.1.7.25**–**.28**; Tail macro / split LF / script engine **v2.1.7.21**–**.24** permanecem abaixo.

### Como usar (Zero Scan + partes)
| Acção | Resultado |
|--------|-----------|
| **Shift+End** (Zero Scan, sem `temp.txt`) | 1.ª vez: progresso “localizar última linha”; depois vai ao fim físico |
| **Ctrl+Shift+Q** | Exporta partes LF-safe; nomes traduzidos; ListView reposta se o fonte estava aberto |
| **Sair do FastFile** | Apaga `temp.txt` e `temp_ckpt.txt` na pasta do EXE |

---

## Atualização incremental — Tail macro Python, split por linhas e script engine GB+ (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.21 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.7.21`**; **`uTailMacro.pas`** + **`MainUnit.pas`**: painel **Tail macro (Python)** (Opções); **`transform(line, ctx)`** via **ScriptEngine** modo **LINE**; exemplos laterais + **Falar com a IA**; definições em **`ASkin.ini`** (`TailMacro`).
- **v2.1.7.22 (interno):** macro Tail em ficheiros GB+ — flush em lote no stdin do ScriptEngine, fila chunked, saída silenciosa em ficheiro; **Reprocessar linhas novas** (**Ctrl+Shift+R**); incluir resultados no export Tail (**Ctrl+Shift+L**); **`uTailExportDialog.pas`** traduzido nos **11 idiomas**; opções de caminho de resultados no painel.
- **v2.1.7.23 (interno):** **`TSplitEqualPartsThread`** / **`FastFileCountLinesLf`**: divisão em partes iguais por **contagem de linhas** (fronteiras **LF**, sem cortar registo a meio); progresso **`SplitEqualParts.CountingLines`** + i18n.
- **v2.1.7.24 (interno):** Script engine modo ficheiro grande — índice esparso **`temp_ckpt.txt`**, saída directa **`OUTFILE`** em disco (memo leve); mensagem **`Large file mode enabled...`** + aviso **`SCRIPT_ENGINE_UPDATE_FOR_OUTFILE`** (ENGINE_VERSION 5+); **`uI18n`**: pacote Tail macro / export / script output nos **11 idiomas** + **`Create blank lines`**.

### Internacionalização (11 idiomas)
- Tail macro: painel, estados, reprocessar, export, exemplos, erros (**`AddCommonTranslationsPythonMacroExamples`** / blocos Tail em **`uI18n.pas`**).
- Export Tail: **`uTailExportDialog`** via **`TrText`** + **`Set11`**.
- Split partes iguais: **`SplitEqualParts.CountingLines`**; inserção múltipla: **`Create blank lines`**, **`Insert multiple lines`**.

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **v2.1.7.21**–**.24**; autofill/CSV/delete **v2.1.7.17**–**.20** e script engine **v2.1.7.13**–**.16** permanecem abaixo.

### Como usar Tail macro Python
| Acção | Resultado |
|--------|-----------|
| **Ctrl+T** (Tail ON) + Opções → **Macro tail (Python)...** | Abre painel lateral; activar **Usar macros Python em linhas novas** |
| Cada linha nova no fim do ficheiro | **`transform(line, ctx)`** executada via ScriptEngine |
| **Ctrl+Shift+R** | Reprocessa linhas novas da sessão Tail actual |
| **Ctrl+Shift+L** | Export Tail; opcionalmente inclui resultados da macro |

---

## Atualização incremental — Autofill de linhas, CSV pós-edição, undo e delete (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.17 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.7.17`**; **`MainUnit.pas`**: **autofill estilo EmEditor** — arrastar para baixo na coluna **Linha #** (sem Ctrl/Alt) insere linhas em branco com pré-visualização; **Ctrl/Alt** na coluna de conteúdo mantém seleção vertical em bloco; **`BuildBlankInsertLineContent`** gera linhas CSV com delimitadores vazios quando **Ctrl+Alt+V** está activo.
- **v2.1.7.18 (interno):** **Ctrl+Z / Ctrl+Y** para blocos de autofill (`Op=3`, `BatchKind=1`); registro de sessão **`BAUT`** em **`uFileSessionHistory.pas`** / aba merge **`uCompareMergeUI.pas`**; **`RecordBatchInsertForUndo`** preserva contagem de linhas vazias (não aplica `TrimTrailingEmptyClipboardLines`); **`RestoreBatchInsertLinesFromUndo`** para redo.
- **v2.1.7.19 (interno):** **`RestoreCsvModeAfterPostEdit`** após reload pós-edição — restaura **`CsvMode`**, **`CsvHasHeader`**, **`CsvHideHeaderRow`** da sessão sem re-detectar cabeçalho sobre linhas `;;;` inseridas; **`LineLooksDelimiterOnly`** ignora linhas só-delimitador na detecção CSV; **`EndRead`** chama restore em vez de **`DetectAndApplyCsvMode`** cego.
- **v2.1.7.20 (interno):** **`ApplyPostBatchDeleteRefresh`** descarta **`temp.txt`** obsoleto após delete MMF (reconstrói só **`temp_ckpt.txt`**) — ListView correcta sem **F5**; entrada **Recent files** removida automaticamente se ficheiro não existe (**`MainUnit`**, **`uWelcomeScreen`**); **`uI18n`**: cadeias autofill/BAUT com acentuação nos **11 idiomas** + **`File not found:`** + legenda do registro de sessão no merge.

### Internacionalização (11 idiomas)
- Autofill: status, confirmação undo/redo, notas do registro de sessão (**`AddCommonTranslationsUndoSearchSessionPart1/Part2`**); **`File not found:`**; legenda **`Logged: INS/EDT/DEL, BINS/BAUT/BDEL...`** na aba histórico/merge.

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **v2.1.7.17**–**.20**; script engine **v2.1.7.13**–**.16** e undo assíncrono **v2.1.7.11**–**.12** permanecem abaixo.

### Como usar autofill de linhas
| Acção | Resultado |
|--------|-----------|
| Arrastar **Linha #** para baixo (sem Ctrl/Alt) | Insere N linhas em branco após a linha de ancoragem |
| **Ctrl+Z** / **Ctrl+Y** | Desfaz/refaz o bloco inteiro (após reload terminar) |
| **Ctrl+Alt+V** (CSV) | Linhas novas com células vazias alinhadas às colunas |
| **Del** em linhas seleccionadas | Delete em lote; ListView actualiza sem **F5** |

---

## Atualização incremental — Script engine, exemplos Python e distribuição (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.13 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.7.13`**; **`ScriptEngine.py`**: progresso por bytes em **RUNFILE** (`PROGRESS:` com detalhe *Byte scan*); **`uSmoothLoading.pas`**: barra de progresso actualiza em ficheiros GB+ (`BeginScriptEngineProgress`, `UpdateProgressWithDetail`, `PostProgressWithDetailFromWorker`); **`lblDetail`** legível no fundo azul (`ApplyDetailLabelLook`); correcções de layout do modal de carregamento e botão cancelar (`LayoutCancelButton` usa `Canvas` do form no Delphi 7).
- **v2.1.7.14 (interno):** painéis de exemplos macro Python/Tail via **`TrText`** (`PY_MACRO_EX_01`…`10`, `SCRIPT_ENGINE_EXAMPLES_HEADER`/`DOC`); correcção de mojibake (`ï¿½` → ` - `); títulos didácticos Regex IA; **`uI18n.pas`**: `AddCommonTranslationsPythonMacroExamples` + `AddCommonTranslationsUndoSearchSessionPart1/Part2` (limite de constantes locais do compilador D7).
- **v2.1.7.15 (interno):** **`EnsureExecutableAvailable`** / **`ResolveExecutableUrl`**: descarrega **`ScriptEngine.exe`**, **`ConsumerAI.exe`**, **`ConsumerRAG.exe`** de `http://hvogel.com.br/fastfile_executables/` só quando o ficheiro local não existe; mensagens de transferência nos **11 idiomas**.
- **v2.1.7.16 (interno):** **Ctrl+Alt+E** sem ficheiro na listview: **`ShowTab(tabReadFile)`** antes de mostrar o painel; **`SetFocus`** só com **`CanFocus`** (corrige **`EInvalidOperation`** *Cannot focus a disabled or invisible window*).

### Internacionalização (11 idiomas)
- Chaves novas: **`PY_MACRO_EX_*`**, **`SCRIPT_ENGINE_EXAMPLES_*`**, **`Running script over file lines...`**, **`SCRIPT_ENGINE_OVERLAY_START`**, mensagens de **download** de executáveis, entradas Regex didácticas em **`AddCommonTranslationsRegexExamplesPart4`** (ver **`uI18n.pas`**).

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **v2.1.7.13**–**.16**; undo/redo, split/IA e smooth loading anteriores permanecem nas secções abaixo.

---

## Atualização incremental — Undo/Redo estável e confirmação (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.11 (Anterior - host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.7.11`**; **`MainUnit.pas`** + **`uSmoothLoading.pas`**: **edição e undo/redo assíncronos** (`TEditFileThread.Create` em vez de **`RunEditWait`** na thread da UI — elimina congelamento em ficheiros grandes); **`ApplyEditWithUndo`** com **`CommitPendingEditUndoIfNeeded`** em **`FinishThread`**; **`StartAsyncUndoRedo`** + **`CommitPendingUndoRedoIfNeeded`** (pilha atualizada só após gravação em disco); **`RefreshFile`** → **`BeginReadSilent`** + **`FFreshFileRead`** preserva a pilha após editar/desfazer (F5 / nova leitura continua a limpar); **`RecordForUndo`** apenas após sucesso (ex.: colar); **`UndoRedoBusy`** bloqueia sobreposição de operações.
- **v2.1.7.12 (interno):** confirmação **Sim/Não** antes de **Ctrl+Z** / **Ctrl+Y** com mensagem por tipo de operação (inserir/editar/apagar, pré-visualização do texto); **`uI18n.pas`**: **`AddCommonTranslationsUndoSearchSession`** — confirmações, **`Undo failed.`**, **`Redo failed.`**, **`Replace failed.`**, **`Another edit or undo is still in progress...`** nos **11 idiomas**.

### Internacionalização (11 idiomas)
- Ver **v2.1.7.12**; trilho **v2.1.7.10** mantém mensagens de estado e busca (sem repetir aqui).

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **v2.1.7.11**–**.12**; busca/read-only e undo inicial estão em **v2.1.7.9**–**.10** abaixo.

### Como usar Undo/Redo
| Atalho | Ação |
|--------|------|
| **Ctrl+Z** | Pede confirmação, depois desfaz a última edição registada |
| **Ctrl+Y** ou **Ctrl+Shift+Z** | Pede confirmação, depois refaz |
| Menu **Editar** / popup | **Undo** / **Redo** |

Regista: editar/inserir/apagar linha, colar, substituir simples (Ctrl+H). **Não** regista: Substituir tudo, split, regex em massa. Requer sessão **gravável** (**Ctrl+Alt+R**). Aguarde o overlay de edição terminar antes de novo undo.

---

## Atualização incremental — Busca, sessão read-only e Undo/Redo (inicial) (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.9 (Anterior — host FastFile):** **`CurrentEffectiveFilePath`** (remove sufixo ` [READ ONLY]`) — corrige **Ctrl+F** / **Ctrl+H** / tail em sessão só leitura; busca **ignore case** (BMH) + **F3** na mesma linha; realce na coluna **Conteúdo**; **`SessionBlocksMutation`** bloqueia substituição em read-only; pilha **Undo/Redo** (até **100**); **Ctrl+Z** / **Ctrl+Y** / **Ctrl+Shift+Z**.
- **v2.1.7.10 (interno):** **`uI18n`**: **`Nothing to undo`**, **`Undo:`** / **`Redo:`**, **`Found at line %d`**, etc. (11 idiomas).

### Merge aplicado (sem duplicidade)
- Estabilidade assíncrona e confirmação: ver **v2.1.7.11**–**.12** acima; **não** repetir o pacote **Split v2.1.7.7**–**.8** na secção seguinte.

---

## Atualização incremental — Split embutido: modo, barra de IA e i18n (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.7 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** referência **`2.1.7.7`**; **`MainUnit.pas`**: aba embutida **Split by Pattern/Regex** com **`TComboBox` cmbMode** (índice **0** = partes iguais, **1** = padrão/regex), **`LblEqualParts`** + **`TsSpinEdit` SpnEqualParts**; correcção de **access violation** em **Preview** / **Confirm** (`Frm.cmbMode` inexistente); **Confirm** no modo regex passa a usar **`roSplit`**; **`ApplySplitPatternHostedMetrics`**: âncora do memo de exemplos **sem** linha de botões no **`TScrollBox`**; protecção de altura mínima do memo; botões **Sugerir exemplos com a IA** e **Falar com a IA** como **`TButton`** na **barra inferior fixa** (`PnlBottom` altura **80**), fora do scroll (pintura fiável com **AlphaSkins**); larguras dos botões ajustadas quando a barra é estreita; **`HISTORY`** (`miVersionHistoryClick`) + docs sincronizados.
- **v2.1.7.8 (interno):** **`uI18n.pas`**: títulos curtos da secção de sugestões IA no memo e texto do banner alinhados; novas chaves **`Split / process mode:`** e **`Number of parts:`** com **`RegexExamples_Set11`** nos **11 idiomas**.

### Internacionalização (11 idiomas)
- Entradas novas listadas em **v2.1.7.8**; demais chaves de IA / exemplos Regex mantêm-se nas entregas **v2.1.7.5**–**.6**.

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **v2.1.7.7**–**.8**; **não** repetir o pacote **v2.1.7.3**–**.6** na secção seguinte.

---

## Atualização incremental — Split por padrão / Regex + assistente IA (gateway) (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.6 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** referência de build **`2.1.7.6`**; **`CHANGELOG_IMPLEMENTACOES.md`** + **`HISTORY`** (`miVersionHistoryClick`) + **`README.md`** + **`ROADMAP_COMERCIAL_FASTFILE.md`** + **`DOCUMENTACAO_MODELOS_IA.md`**. Consolida os incrementos internos **v2.1.7.3**–**v2.1.7.5** num único número de build publicado antes de **v2.1.7.7**.
- **v2.1.7.5 (interno):** **`uI18n.pas`**: chave **`AI_PROMPT_RULES_P3`** (pedido explícito de linhas `Regex:` na resposta); chaves **`AI_SPLIT_VALIDATION_PASTE_HDR`**, **`AI_SPLIT_VALIDATION_REJECT_HDR`**, **`AI_SPLIT_VALIDATION_NONE_PASTE`**; revisão de acentuação/codificação nos **11 idiomas** onde aplicável.
- **v2.1.7.4 (interno):** novo **`uVBScriptRegex.pas`** (**`NormalizeRegexPatternForVBScript`**, **`TryCompileVBScriptRegexPattern`**); **`MainUnit.pas`** passa a consumir a unidade partilhada; **`uFastFileAIScreenHelp.pas`**: apêndice na resposta do gateway com bloco **pronto para colar** no campo Pattern (padrões normalizados aceites pelo **VBScript.RegExp**) + secção opcional de sugestões rejeitadas; **`FastFile.dpr`**: **`uVBScriptRegex`** no uses.
- **v2.1.7.3 (interno):** **`MainUnit.pas`** / **`TMergeFilesDialogForm`**: botão **Preview** na aba embutida **Split file by Pattern/Regex**; **`SplitByPatternTabPreviewClick`** (prévia de partes iguais vs. amostra regex), alinhado ao comportamento do modal.

### Internacionalização (11 idiomas)
- Novas entradas **`RegexExamples_Set11`** / **`TrText`** listadas acima; mensagens de pré-visualização e UI relacionadas reutilizam chaves existentes (ex.: **`Preview`**) já traduzidas.

### Merge aplicado (sem duplicidade)
- Esta secção cobre apenas **Split/Regex + IA**; **não** repetir o pacote **Smooth loading** **v2.1.7.1**/**v2.1.7.2** documentado na secção seguinte.

---

## Atualização incremental — Overlay Smooth Loading / progresso (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.2 (Anterior — Smooth loading track):** **`UnConsts.APPLICATION_VERSION`** referência histórica **`2.1.7.2`**; **`uSmoothLoading.pas`** / **`.dfm`**: controlo **Cancelar** como **`TBitBtn`** (hit-test fiável com **AlphaBlend** / janela em camadas); **`ApplyCancelButtonLook`** (tipografia estilo link; compatível com Delphi 7 sem propriedades `Flat`/`Color` no `TBitBtn`); **`CancelRequested`** (`GDownloadCancelled`) consultado em laços principais (**`TReadFileThread`**, **`TEditFileThread`**, **`TMergeDeltaThread`**, replace-all); encerramento seguro na leitura (**`FinishThreadExecution`**) e feedback na edição (**`Synchronize(FinishThread)`**); **`TrText('Cancelling...')`** nos **11 idiomas** em **`uI18n.pas`**.
- **v2.1.7.1 (Anterior):** **`uSmoothLoading`**: área cliente maior (~760×720) limitada à área de trabalho do monitor primário (**`SPI_GETWORKAREA`**); cantos arredondados (**`HRGN`** + recorte na pintura + contorno **`Windows.RoundRect`**); fade-in em alpha com **smoothstep** e duração mais longa; **`PostMessage`** para reaplicar região após exibição; reposicionamento do cancel face à barra de progresso.

### Internacionalização (11 idiomas)
- Nova chave **`Cancelling...`** em **`uI18n.pas`** (ao lado das entradas base de **`Cancel`**), com codificação segura para ANSI / caracteres acentuados por idioma.

### Merge aplicado (sem duplicidade)
- Esta entrada cobre apenas o overlay de progresso **Smooth loading**; **não** repetir o bloco **Big Data / Zero Scan** já documentado em **v2.1.7.0** abaixo.

---

## Visão Geral

Este documento foi consolidado com merge de histórico para evitar duplicidade entre blocos descritivos e o histórico in-app (`miVersionHistoryClick`).

As entregas recentes de **busca, navegação, split por arquivos/linhas, atalhos, otimizações de I/O, empacotamento standalone, evolução do bridge/painel de IA, paginação SQL no ConsumerAI, modal de mesclar linhas (delta), divisão do arquivo em partes aproximadamente iguais (LF), gravação atómica com deteção de alteração externa e limite de segurança em substituir tudo, About/ajuda, ir para offset em bytes, filtro (prefixo / contém / regex), duplicar linha no menu e mnemónicos no Localizar e substituir, substituir tudo opcional por segmentos de linhas, exclusão em lote em modo segmentado, menus Tools/Dialogs (ícones e atalhos alinhados às Opções), atalhos Ctrl+Alt+R / Ctrl+R / Ctrl+W, menu **Visualizar** (View) com **Selecionar** e **zoom da lista**, marcadores no popup Tools, modal **detalhes do ficheiro** na barra de estado (texto alargado, ESC, i18n), modal **Comparar / mesclar + histórico** (diff, histórico, i18n a 11 línguas), **recarregar histórico** (barra de progresso alinhada ao trabalho, overlay sem topmost, multitarefa), **tail/follow com pausa e contador de pendentes**, **destaque de bookmark em azul + fonte branca**, **navegação precisa em word-wrap + checklist (Ctrl+G/F2/Shift+F2)**, **polimento da aba de Arquivos Recentes**, **diff assíncrono com modo rápido dinâmico para ficheiros grandes** e **correções de alinhamento no diff por faixa + insert em EOF quando alvo=linha 0** foram diluídas em versões internas sequenciais `v2.1.6.15` a `v2.1.6.74`; o refinamento do overlay de progresso **Smooth loading** aparece em **`v2.1.7.1`** / **`v2.1.7.2`**; o pacote **Split por padrão / Regex + assistente IA (gateway)** aparece na secção incremental **`v2.1.7.3`**–**`v2.1.7.6`**; o endurecimento da **aba embutida** (modo, **Preview/Confirm**, barra fixa de botões IA, **`roSplit`**, i18n de rótulos) aparece em **`v2.1.7.7`** / **`v2.1.7.8`**; **busca, sessão read-only e Undo/Redo** em **`v2.1.7.9`** / **`v2.1.7.10`**; **script engine, exemplos Python, download de executáveis e abertura do painel macro sem ficheiro** em **`v2.1.7.13`**–**`v2.1.7.16`**; **autofill de linhas, CSV pós-edição, undo BAUT e refresh pós-delete** em **`v2.1.7.17`**–**`v2.1.7.20`**; **Tail macro Python, split partes iguais por contagem de linhas e script engine modo ficheiro grande** em **`v2.1.7.21`**–**`v2.1.7.24`**.

---

## Atualização incremental — Arquitetura Big Data 16TB e Zero Scan (maio/2026)

### Versões internas (diluídas)
- **v2.1.7.0 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** referência de lançamento **`2.1.7.0`**; **`MainUnit.pas`**: implementação do modo **"Force Zero Scan Mode (Ultra Large Files)"** no menu **Visualizar**, permitindo a abertura instantânea (0 segundos) de arquivos de escala titânica (ex: 2 Terabytes) burlando a `TReadFileThread` e substituindo a contagem de linhas por um limite virtual matemático de 2.000.000.000 para mapeamento do `TListView`; **Proteção Airbag 32-bits**: implementação de desarme automático da thread ao atingir o teto de 2 bilhões de linhas para prevenir Integer Overflow, ativando automaticamente o bypass; **Motor SWAR**: limpeza e restauração de throughput do laço de varredura (atingindo picos de 1.4+ GB/s em *hot reads*); correção de bug no menu dinâmico da UI através da técnica de "Backing Field" (`FForceZeroScan: Boolean`), isolando o estado booleano nativo contra o engine de skins `AlphaControls` (garantindo a renderização do checkmark); **Correção de UI**: "Total de caracteres" na barra de status agora usa `FileSize` diretamente, marcando a contagem de bytes sem penalidade de I/O.
- **v2.1.6.74 (Anterior - host FastFile):** mantém as rotinas do painel de macro Python detalhadas na seção seguinte.

### Internacionalização (11 idiomas)
- **`uI18n.pas`** atualizado com chaves e textos traduzidos para a nova feature **"Force Zero Scan Mode (Ultra Large Files)"** em PT-BR, PT-PT, EN, ES, FR, DE, IT, PL, RO, HU, CS (garantindo codificação Windows-1250/ANSI safe).
- Mensagens do Airbag de Memória devidamente traduzidas.

### Merge aplicado (sem duplicidade)
- Esta entrada foca exclusivamente no salto arquitetural para Big Data (limites de 32-bits vencidos), não repetindo as entregas do fluxo de scripts.

---

## Atualização incremental — Painel de macro Python, atalhos e estabilidade ConsumerAI (maio/2026)

### Versões internas (diluídas)
- **v2.1.6.74 (Current / Atual - host FastFile):** **`UnConsts.APPLICATION_VERSION`** atualizado para **`2.1.6.74`**; **`MainUnit.pas`**: atalhos de edição no painel de macro Python robustecidos no ponto mais confiável de captura (`Application.OnMessage`) para os 3 memos (Ctrl+C/Ctrl+Insert, Ctrl+V/Shift+Insert, Ctrl+A/Ctrl+T), com roteamento por `HWND` e mensagens Win32 (`WM_COPY`, `WM_PASTE`, `EM_SETSEL`); **otimização de performance** no fluxo ScriptEngine para ficheiros grandes (batch maior no reader, append em bloco no memo de saída, redução de chatter de protocolo em `RUNFILE`, rebuild do `ScriptEngine.exe`); **UX** do painel de macro: título movido para barra superior dedicada e sincronismo automático dos radio buttons de escopo com o modo **Select/checked lines**; **estabilidade ConsumerAI**: correção de crash "thread error: identificador inválido" em fechar painel e destruir aplicação (lifetime explícito da thread de leitura: `FreeOnTerminate=False` + `WaitFor/FreeAndNil` seguro).
- **v2.1.6.73 (Anterior - host FastFile):** mantém os ajustes de consistência do Compare/Merge por faixa + insert em EOF já detalhados na secção seguinte.

### Internacionalização (11 idiomas)
- **`uI18n.pas`** validado para as novas labels do painel de macro (`Python Macro Integration`, `All visible lines`, `Selected / checked lines only`, `Apply to:`, `Script Examples`, etc.).
- A ajuda (F1) ganhou internacionalização explícita para as linhas novas de atalho **Ctrl+Insert** e **Shift+Insert** usando `TrText` + chaves em 11 idiomas.

### Merge aplicado (sem duplicidade)
- Esta entrada consolida apenas os deltas de macro panel / ScriptEngine / ConsumerAI e i18n da ajuda, sem repetir os blocos já registados em **`.73`** e anteriores.

---

## Atualização incremental — Correções de consistência no Compare/Merge (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.73 (Current / Atual - host FastFile):** **`UnConsts.APPLICATION_VERSION`** atualizado para **`2.1.6.73`**; **`uCompareMergeUI.pas`**: no diff por faixa, leitura com lookahead (`FF_DIFF_RANGE_LOOKAHEAD`) e poda final para a janela pedida, reduzindo falsos blocos de diferença no fim do scroll após inserções/remoções no início da faixa; **`uSmoothLoading.pas`** (`TEditFileThread`): para `otInsert` sem âncora de linha (caso `TargetLine=0` ou além do EOF), conteúdo passa a ser anexado no fim do arquivo em vez de ser perdido; comportamento de apply left↔right mais previsível nos cenários de linhas sem correspondente.
- **v2.1.6.72 (Anterior - host FastFile):** mantém o pacote do diff assíncrono + fast mode dinâmico + semântica visual/cores já consolidado na seção seguinte.

### Merge aplicado (sem duplicidade)
- Esta entrada cobre apenas os dois ajustes finais de consistência (tail falso em faixa e insert EOF para linha 0), sem repetir os blocos de **`.72`**.

---

## Atualização incremental — Diff assíncrono + fast mode dinâmico (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.72 (Anterior - host FastFile):** **`UnConsts.APPLICATION_VERSION`** atualizado para **`2.1.6.72`**; **`uCompareMergeUI.pas`**: execução de diff em worker thread dedicado (`TDiffWorkerThread`) com barra de progresso não bloqueante (`WM_FF_DIFF_PROGRESS_FLUSH`) e reabilitação segura de UI; introdução de `RunDiffSync` para fluxos internos de apply-merge que precisam do resultado imediatamente, mantendo o botão de diff assíncrono para o utilizador; estratégia de desempenho para ficheiros grandes com limiar dinâmico por execução (`FFComputeDynamicForceRangeBytes`) e fallback automático para diff por faixa quando fast mode está ativo; novo checkbox explícito **Fast mode for large files** na aba de diff, com caption em MB atualizado conforme os ficheiros selecionados; melhoria semântica da visualização de diff (linhas ausentes mostram número em branco em vez de `0`) e correção de cores/legenda para manter coerência: **amarelo = adicionado à direita**, **vermelho = removido da esquerda**; **`MainUnit.pas`**: itens CSV movidos de **Options** para **View** (CSV/Column mode + header as data), alinhando organização de menu ao comportamento de visualização; **`uI18n.pas`** + docs sincronizados.
- **v2.1.6.71 (Anterior - host FastFile):** mantém a rodada de exclusão em lote responsiva + migração do Compare/Merge modal para `tabMerge` já consolidada na seção seguinte.

### Merge aplicado (sem duplicidade)
- Esta entrada concentra apenas o delta de desempenho/UX do diff e organização de menu CSV, sem repetir o pacote entregue em **`.71`** (delete responsivo + tabMerge embutido).

---

## Atualização incremental — Exclusão em lote responsiva + Compare/Merge em aba (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.71 (Anterior - host FastFile):** **`UnConsts.APPLICATION_VERSION`** atualizado para **`2.1.6.71`**; **`MainUnit.pas`** + **`uSmoothLoading.pas`**: exclusão de linhas selecionadas em lote executada em worker thread (incluindo rota segmentada), com espera responsiva no main thread (`MsgWaitForMultipleObjects` + `ProcessMessages` + `CheckSynchronize`), eliminando congelamento da UI durante o processamento; progresso do modal de exclusão atualizado de forma thread-safe (`PostProgressFromWorker`) e pintura inicial forçada; texto duplicado em preto removido. **OCP aplicado:** fluxo original de `TReadFileThread` preservado, com extensão específica (`TReadFileThreadNoUI` + `BeginReadSilent`) para recarga pós-operação sem overlay extra. **`uCompareMergeUI.pas`** + **`MainUnit.pas`** + **`MainUnit.dfm`**: tela **Compare / merge + history** migrada do modal para a nova aba `tabMerge` (modo embutido), mantendo componentes e funções; ação de menu passa a abrir/focar a aba. **`uI18n`/UI:** caption da `tabMerge` ligado a `TrText('Compare / merge + session history')` (11 idiomas) e textos de menu/ajuda ajustados para semântica de aba.
- **v2.1.6.70 (Anterior - host FastFile):** mantém o polimento da aba inicial de Arquivos Recentes (visual + i18n + ordenação de tabs) já consolidado na seção seguinte.

### Merge aplicado (sem duplicidade)
- Esta entrada concentra apenas o delta da rodada atual (delete responsivo + migração modal→tab + alinhamento i18n/versionamento), sem repetir os blocos já documentados em **`.61`–`.70`**.

---

## Atualização incremental — Hub de Arquivos Recentes (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.70 (Current / Atual - host FastFile):** **`UnConsts.APPLICATION_VERSION`** atualizado para **`2.1.6.70`**; **`MainUnit.pas`**: aba Recent Files com refinamento visual (selecao mais suave sem fundo azul persistente), alinhamento/reajuste da grade para leitura mais limpa e traducao do botao **Close** + tagline; nova acao de menu em **Visualizar (grupo View do menu contextual da lista)** para abrir a tela de Arquivos Recentes; regra de ordenacao de abas: quando `WelcomeScreenShow=1`, a aba Recent Files permanece como primeira (`PageIndex=0`), e quando desativada (`WelcomeScreenShow=0`) essa regra nao e forçada; **`uI18n.pas`**: traducao da tagline e do novo item de menu para os 11 idiomas e ajuste de acentuacao do texto da checkbox em PT-BR/PT-PT.

### Merge aplicado (sem duplicidade)
- Esta entrada cobre apenas o refinamento da tela inicial de Arquivos Recentes e sincronia de i18n/menu/docs; os blocos de Tail/Bookmarks/Compare-Merge permanecem nas entradas **`.61`-.69** sem duplicacao.

---

## Atualização incremental — Tail/Follow, bookmarks e navegação em word-wrap (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.69 (Current / Atual - host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.6.69`**; **`CHANGELOG_IMPLEMENTACOES.md`** + **`HISTORY`** (`miVersionHistoryClick`) + docs técnicas atualizados. **`MainUnit.pas`**: Tail/Follow com status de pausa/retomada e contador de linhas pendentes; destaque visual de bookmarks em **ListView** e **checklist** (fundo azul + fonte branca); nova rota de navegação com âncora configurável para manter seleção precisa em Word Wrap; F2/Shift+F2 com centralização de contexto e clamp correto no modo filtrado + checklist; bloqueio de recálculo dinâmico de altura quando a ListView está oculta (evita desvio de offset/visibleItems). **`uI18n.pas`**: traduções das novas mensagens de Tail e bookmark para os 11 idiomas.
- **v2.1.6.68 (Anterior - host FastFile):** mantém as entregas de Compare/Merge registradas abaixo (sem duplicação).

### Merge aplicado (sem duplicidade)
- Esta entrada agrega apenas o delta funcional de navegação/word-wrap/checklist, Tail/Follow e visual de bookmarks. As entregas de Compare/Merge da trilha **`.61`-.68** permanecem nas seções já consolidadas.

---

## Atualização incremental — Recarregar histórico (Comparar/mesclar): progresso, responsividade, F1 (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.68 (Anterior - host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.6.68`**; **`CHANGELOG_IMPLEMENTACOES.md`** + **`HISTORY`** (`miVersionHistoryClick`) atualizados; **`uCompareMergeUI.pas`**: popup-menu do diff refinado (linhas verdes/iguais mostram apenas **Copiar seleção** + **Ir para linha...**; linhas diferentes mostram apenas **Copiar** + o **Aplicar** no sentido correto); correção de modo virtual/`OwnerData` para popup e pintura (usar `FDiffRows[Item.Index]` em vez de `Item.Data`, evitando linhas falsamente verdes e menus errados no diff de arquivo completo); mensagem **"There is no difference between the files."** com acentos restaurados e corrigida para os **11 idiomas**; **`MainUnit.pas`**: **ESC** fecha a aplicação quando `pgMain.Visible = False`.
- **v2.1.6.67 (Anterior - host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.6.67`**; **`CHANGELOG_IMPLEMENTACOES.md`** + **`HISTORY`** (`miVersionHistoryClick`); **`uCompareMergeUI.pas`**: menus de contexto dinamicos (**Apply left to right** / **Apply right to left**) ativados apenas nas linhas com diferencas (`ffdkChange`, `ffdkInsert`, `ffdkDelete`); sync visual de ListView durante a aplicacao de mesclagem (resolvido problema de *flickering* atraves de `WM_SETREDRAW`); calculo correto de offset para evitar loops O(N^2). **`uSmoothLoading.pas`**: correcoes criticas na `TEditFileThread` incluindo `AIsRawContent = True` (evita double-encoding que corrompia as linhas) e leitura total de EOF sem quebra de linha (evitando truncamento do ultimo registro no merge). Traducoes completas destas funcoes nos 11 idiomas via **`uI18n.pas`**.
- **v2.1.6.66 (Anterior — host FastFile):** **`UnConsts.APPLICATION_VERSION`** **`2.1.6.65`**; **`CHANGELOG_IMPLEMENTACOES.md`** + **`HISTORY`** (`miVersionHistoryClick`); **`MainUnit.ShowHelpDialog`**: marcadores **`<<<FF_HELP_COMPARE_MERGE_RELOAD_1>>>`** e **`<<<FF_HELP_COMPARE_MERGE_RELOAD_2>>>`** com **`TrText`** nas **duas** linhas de ajuda (progresso em duas fases + overlay / Alt+Tab) nos **11 idiomas** via **`uI18n.AddCommonTranslationsCompareMerge`** (`Set11`). *Não repetir* aqui o detalhe técnico já listado em **`.63`–`.64`** nem o pacote i18n completo do diálogo em **`.62`**.
- **v2.1.6.64:** **`uSmoothLoading.pas`**: overload **`ShowLoading(const Msg; AStayOnTop: Boolean)`** (predefinição **`True`**); **`uCompareMergeUI.pas`**: reload com **`ShowLoading(..., False)`** + **`BringToFront`**; **`HistPumpUIMessagesAndYield`** (`Application.ProcessMessages` + **`MsgWaitForMultipleObjects`**, 5 ms, **`QS_ALLINPUT`**); segundo argumento **`THandle`** local (Delphi 7 não aceita **`nil`** em **`var`**); **`SyncApply`** em fatias de **12** linhas / **12** itens; **`Sleep`** periódico nos loops de carateres da worker; **`SetSmoothProgress`** com **`Sleep(2)`**; **`SyncPumpPostedProgress`** usa o mesmo *pump+yield*.
- **v2.1.6.63:** **`THistoryReloadThread` / `uCompareMergeUI`**: escala de progresso **0–54%** fases em thread (cauda do registro de sessão, filtro, preview, scan de cores) e **55–99%** aplicação na UI (memo + lista); remoção de saltos prematuros para **~96–98%** antes do trabalho pesado na main; **throttle** de **`PostMessage`** (`WM_FF_HIST_PROGRESS_FLUSH`); progresso da cauda a cada **256 KiB**; campos **`FHistReloadProgLastFlushTick` / `FHistReloadProgLastPosted`**.

### Merge aplicado (sem duplicidade)
- A trilha **`.62`** abaixo mantém o registo do **Set11 completo** do modal Comparar/mesclar; **`.63`–`.65`** documentam só o **reload do histórico**, overlay e ajuda F1, sem reenumerar cada chave `TrText` do diálogo.

---

## Atualização incremental — Comparar / mesclar + histórico (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.62:** **`uI18n.pas`** — **`AddCommonTranslationsCompareMerge`**: rotina interna **`Set11`** (11 parâmetros por idioma) substitui o antigo **`X`** (que deixava **ES/FR/DE/IT/PL/RO/HU/CZ** com texto inglês); **todas** as chaves `TrText` do diálogo Comparar/mesclar + histórico passam a ter tradução explícita nos **onze** idiomas; **pt-BR** reforça **«mesclar»** em rótulos/mensagens; guia **`DOC_COMPARAR_MESCLAR_HISTORICO_PASSO_A_PASSO.md`** alinhado ao vocabulário; sincronia de documentação com a série **`.61`** (versão publicada do EXE na época: **`2.1.6.62`**). *Não repetir* o detalhe de UI já descrito em **`.61`**.
- **v2.1.6.61:** **`uCompareMergeUI`** + **`.dfm`**: segunda aba — colunas **Text** alargadas; rótulos com espaçamento; **Sync scroll** por defeito; **menus de contexto** nas duas `TListView`; primeira aba — **`lvHistFile`** + cores pelo registro de sessão (**INS/EDT/DEL/RPLALL**); **`ExecuteModal`**: **`Boolean`** → **`RefreshFile`** quando o ficheiro gravado coincide com o aberto na janela principal; **`TouchHistoryIfSameFile`**; **`TabSheetDiff`** na declaração da classe; correções **`uLineDiffCore`** (acesso DP), **`Buf`/`BUF`** no slice de leitura. **`uI18n`**: **pt-BR** *arquivo* / **pt-PT** *ficheiro* onde aplicável; bloco «extras» (pré-visualização + contexto) já nos **11** idiomas — complementado em **`.62`** com o restante do diálogo.

## Atualização incremental — Menu View, detalhes do ficheiro e alinhamento de versão (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.60:** alinhamento de versão/changelog do host (entregas **`.58`–`.59`** documentadas nas entradas seguintes).
- **v2.1.6.59:** **`BuildLoadedFileDetailsText`** + **`ShowDetailsPopup`**: painel da barra de estado com metadados alargados (caminho, tamanho em disco, datas, linhas/carateres/offset máximo, codificações, opções de sessão e de vista, modo de lista, resumo de leitura); janela maior; título **`TrText('File details')`**; **ESC** fecha (**`KeyPreview`** + **`DetailsPopupKeyDown`**); **OK** como botão predefinido (**Enter**); **`uI18n`**: chaves do bloco «detalhes do ficheiro» + **`Text copied to clipboard!`** nos **11 idiomas**.
- **v2.1.6.58:** Menu principal **&View** (**Alt+V**): **Word wrap** e **marcadores** saem de **Opções** para **Visualizar**; **Selecionar (lista de checkbox)** só em **Visualizar** (removido de **Opções**); **Zoom in/out (lista)** no **Visualizar** (**Ctrl+Num+** / **Ctrl+Num-**) e no **popup da ListView**; **popup Tools** da title bar: **`EnsureToolsPopupBookmarkExtras`** entre **Word wrap** e **só leitura**; **`TrText('&View')`** nos **11 idiomas**; **F1**: **Alt+V**, atalhos de zoom da lista.

### Merge aplicado (sem duplicidade)
- **`.57`** continua a documentar apenas **i18n modo segmentado**, **Dialogs** / **pt-PT**, memo do histórico e **`titlebar.tools`** (secção seguinte); **não** duplicar aqui o texto de **`.55`–`.56`** (Tools/popup/atalhos).

---

## Atualização incremental — i18n e rótulos da barra de título (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.57:** **`uI18n`**: chave **`Dialogs`** (submenu do título **Dialogs** / `SysSubMenu`) nos 11 idiomas; **`&Version History` / `Version History`** para **pt-PT**; cabeçalho **`FastFile - Version History`** no memo do histórico via **`TrText`** + **`StringReplace`**; linhas de ajuda e menu já entregues em **.56** e **.55** consolidadas na documentação; **`sSkinManager1GetMenuExtraLineData`**: legenda extra do popup **Tools** com **`Tr('titlebar.tools')`**.

---

## Atualização incremental — Atalhos e paridade do popup da lista (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.56:** **`ApplyReadPanelKey`**: **Ctrl+Alt+R** alterna sessão só leitura; **Ctrl+R** apenas com **Ctrl** (lista MRU); **Ctrl+W** apenas com **Ctrl** (word wrap); **`ShowHelpDialog`**: linha **Ctrl+Alt+R** via placeholder + **`TrText`**; itens de menu / popup / bloco Tools com o mesmo **`ShortCut`** onde aplicável; popup da **ListView**: **Tail / Follow**, **Exportar resultados filtrados**, ícone de só leitura alinhados ao menu **Opções**.

---

## Atualização incremental — Menu Tools, ícones e limpeza de itens demo (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.55:** **`PopupMenu1`**: bloco dinâmico **FastFile** (word wrap, só leitura, modo segmentado pesado, tail, filtro, exportar filtrados) inserido antes do separador final; **`BuildMenuBitmapImageList`**: **`FMenuBitmapImages`** também em **`PopupMenu1`** e **`PopupDialogs`**; **`ApplySkinRelatedPopupMenuIcons`**; **`PopupMenu1Popup`**: sincronização de **Checked** (incl. filtro ativo); **Opções** + popup da lista: item **modo segmentado**; **`.dfm`**: remoção de **Allow animation**, **Change BidiMode** nos menus (mantém **`sSpeedButton10`** / **`changeBidiMode`**); remoção de **C2** em **PopupDialogs**; **`FormShow`**: após INI no **`chkSegmentedHeavyOps`**, **`chkSegmentedHeavyOpsClick`** para alinhar menus; **`LocalizeTopToolbar`**: **`SysSubMenu.Caption`** via **`TrText('Dialogs')`**.

### Merge aplicado (sem duplicidade)
- **v2.1.6.54–.53** permanecem como registo técnico de **exclusão em lote segmentada** e **Replace All segmentado** (checkbox + INI **`SegmentHeavyOps`**); a trilha **.55–.60** cobre UX/menus/atalhos/i18n (incl. **View**, **detalhes do ficheiro**, **Tools** com marcadores) sem repetir bullets de merge de ficheiros ou de threads onde já documentados acima.

---

## Atualização incremental — Exclusão em lote segmentada (mesmo checkbox) — 2.1.6.54 (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.54:** **`uSmoothLoading.TrySegmentedBatchDelete`**: com o mesmo **`SegmentHeavyOps`** ativo, **Eliminar linhas (lote)** em ficheiros com mais de uma parte (~250k linhas) gera saída por segmentos (linhas a manter), concatena em temporário **`bdel`** e **`TryRenameTempOverTarget`**; se o segmentado não se aplicar (ou índice em falta), mantém-se o caminho clássico em **`DeleteFromStream`**; **`uI18n`**: hint do checkbox alargado (11 idiomas).

---

## Atualização incremental — Substituir tudo por segmentos de linhas (opcional) — 2.1.6.53 (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.53:** **`MainUnit`**: checkbox **Line-segmented processing for heavy operations** (**desligado** por predefinição), persistência **`SegmentHeavyOps`** em `ASkin.ini`; **`TReplaceAllThread`**: modo segmentado — partes alinhadas ao índice `temp.txt` (~250k linhas por parte), ficheiros temporários `ff_rseg_*.tmp`, substituição por parte com threads internas (`FreeOnTerminate` controlado), junção por concatenação e **`TryRenameTempOverTarget`** no ficheiro original; aviso no diálogo **Substituir tudo** e hint quando o modo está ativo; **`uI18n`**: chaves nos 11 idiomas.

---

## Atualização incremental — Grandes ficheiros / limites 32-bit (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.52:** **`TailAppendNewLines`**: leitura do delta de crescimento em **chunks de 64 MiB** para não passar `Int64` truncado a `Integer` em `GetMem`/`TStream.Read` (Delphi 7); **`TFilterThread`**: cálculo do bitset em **`Int64`** — se `(linhas+7) div 8` **> MaxInt**, não aloca e falha com mensagem traduzida; **`uMMF.PtrAt`**: aritmética de ponteiro via **`PAnsiChar`** em vez de `Integer(FViewPtr)`; **`uI18n`**: chave para a mensagem de limite do filtro (11 idiomas).

---

## Atualização incremental — i18n PL/CZ (Localizar e substituir / duplicar) — 2.1.6.51 (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.51:** **`UnConsts.APPLICATION_VERSION`** + histórico in-app + este changelog; **`uI18n.pas`**: correção de literais **Windows-1250** nas chaves **Find &Next**, **&Replace**, **Replace A&ll**, **&Close**, **D&uplicate line** para **polaco** (`Zamień` / «substituir tudo») e **checo** (`další`, `vše`, `Zavřít`, `řádek`).

---

## Atualização incremental — Duplicar linha, Localizar e substituir (mnemónicos) e versão 2.1.6.50 (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.50:** **`UnConsts.APPLICATION_VERSION`** + histórico in-app (`miVersionHistoryClick`) + este changelog; **Opções** e **popup da lista**: item **D&uplicate line** a seguir a **Inserir linha**, atalho **Ctrl+Shift+U** e `miDuplicateLineClick` → `editFile(otDuplicate)` (mesmo fluxo do modal do duplo clique); **Ajuda (F1)**: linha de atalho Ctrl+Shift+U e nota **Alt+N/R/L/C** no diálogo Localizar e substituir; **`uFindReplace.dfm`**: `Find &Next`, `&Replace`, `Replace A&ll`, `&Close`; **`uI18n.pas`**: chaves `TrText` para esses botões e para **D&uplicate line** nos **11 idiomas**.

---

## Atualização incremental — Filtro regex COM, busca, replace-all, encoding e linhas longas (abril/2026)

### Versões internas (diluídas, agregadas 2.1.6.48–49)
- **v2.1.6.49:** **`TFilterThread`**: `CoInitialize` / `CoUninitialize` na thread ao usar **VBScript.RegExp** (corrige *CoInitialize não foi chamado*); mensagem **`Could not initialize COM for the regex filter.`** com i18n.
- **v2.1.6.48:** **Filtro** (`Ctrl+L`): modos prefixo, contém e **regex**; progresso `Filtering … / … lines`; **busca** (`TFindInFileThread`): progresso em bytes também na direção inversa; **Esc** cancela busca em curso; **Substituir tudo**: texto de confirmação alargado, overlay **`lblDetail`** (bytes + substituições), título *streaming*; **encoding**: nota `[Save note]` no hint do combo; **`GetLineContent`**: limite de pré-visualização **256 KB** e mensagem com dois totais em bytes; **i18n** e **F1** atualizados para filtro/regex.

---

## Atualização incremental — Sessão só leitura, encoding na vista e linhas longas (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.47:** **`UnConsts.APPLICATION_VERSION`** + histórico in-app + este changelog; **sessão só leitura** (`FFileSessionReadOnly`): item em **Opções** e no popup da lista, desativa Editar/Eliminar/Mesclar linhas/Dividir e bloqueia `editFile`, eliminação em lote, localizar-substituir (substituir / substituir tudo), undo/redo, merge de ficheiros, merge delta, split por ficheiros/linhas e split em partes iguais quando o ficheiro aberto é o mesmo; **`UpdateInfoPanels`**: dicas extra no combo de encoding (vista por defeito vs forçada); **`GetLineContent`**: rodapé com bytes totais quando a linha excede o limite de pré-visualização; **i18n (11 idiomas)** para as novas cadeias.

---

## Atualização incremental — About, ajuda, offset em bytes, filtro-prefixo e i18n (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.46:** alinhamento de **`UnConsts.APPLICATION_VERSION`**, **`CHANGELOG_IMPLEMENTACOES.md`** e histórico in-app (`miVersionHistoryClick`); **i18n (11 idiomas)** para linhas injetadas na ajuda (F1), estados da barra de estado do filtro (`Filter cleared.` / `Filtering...` / `Filter: %d/%d` / `Ready`), mensagem «linha fora do filtro» em `gotoLine`, correção do acelerador PL em **Ir para offset em bytes**.
- **v2.1.6.45:** segundo passo do **Filter / Grep**: `MessageDlg` escolhe **prefixo de linha** vs **contém em qualquer sítio**; `TFilterMatchMode` + `TFilterThread`; `StartFilter` com modo; caixa de diálogo traduzida para os 11 idiomas.
- **v2.1.6.44:** **Ir para offset em bytes** (`DoGotoByteOffset`, `Line0BasedForFileByte1Based`, busca binária no índice), atalho **Ctrl+Shift+G**, itens de menu/popup, `GetLineStartOffset` com índice **`Int64`**.
- **v2.1.6.43:** **Sobre o FastFile**: «Desenvolvido por», «Email de contacto», prefixo de data de compilação com `TrText`, `lblDevelopedBy`, ajuste de layout (`UnFormAboutFF` + `.dfm`); **Ajuda (F1)**: remoção da linha final de marketing; `<<<FF_HELP_*>>>` em `HELP_TEXT` + `StringReplace` com `TrText` em `ShowHelpDialog`.

### Merge aplicado (sem duplicidade)
- As entradas **v2.1.6.43–.46** complementam **v2.1.6.42** (secção seguinte — gravação segura / stale / i18n associado) e **v2.1.5.6** (About histórico): a evolução do About/contacto/developer encontra-se detalhada em **.43**; a linha antiga do About em **v2.1.5.6** permanece como registo histórico da primeira entrega de metadados.

---

## Atualização incremental — Gravação segura, ficheiro stale e i18n (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.42:** `uI18n.pas` — mensagens novas (pesquisa em ficheiros, alteração em disco, espaço em disco, erros de rename atómico, limite de substituir tudo) nos **11 idiomas** (ver também secção «About, ajuda…» acima para o contexto agregado da série .42–.46).
- **v2.1.6.41:** `MainUnit.pas` — snapshot de tamanho + `ftLastWriteTime` após carregar; invalidação ao fechar streams; `EnsureOpenFileNotStaleForMutate` antes de caminhos que alteram o ficheiro; barra de estado com progresso em **bytes** na pesquisa em ficheiros (`TFindInFileThread`).
- **v2.1.6.40:** `UnUtils.pas` — `GetFileSizeAndWriteTime`, `SameFileSizeAndWriteTime`, `TryRenameTempOverTarget`, `VolumeHasMinFreeBytes` (API `GetDiskFreeSpaceExA` declada localmente); `uSmoothLoading.pas` — verificação de espaço livre antes de threads pesadas, finalize atómico, `REPLACE_ALL_MATCH_LIMIT` (5M), correção de estrutura `try/except/finally` em `TMergeDeltaThread`; `RegressionTests/test_snapshot_logic.py` + `README.txt`.

### Merge aplicado (sem duplicidade)
- Esta trilha **complementa** `v2.1.6.37`–`v2.1.6.39` (split em partes iguais) sem repetir bullets do histórico in-app; o detalhe por versão encontra-se em `miVersionHistoryClick` (`MainUnit.pas`).

---

## Atualização incremental — Split em partes iguais (LF) + UX (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.39:** mensagens de **conclusão profissionais** (`Dialogs.ShowMessage`) com chaves `SplitEqualParts.SuccessFormat`, `FailureFormat`, `CancelledOrIncomplete` e `LogSummary` traduzidas nos **11 idiomas**; resumo no `mmTimer`. **Modal:** `ClientHeight` maior, label explicativo com `WordWrap`, altura fixa e alinhamento à esquerda; botões reposicionados. **Menu:** correção de aceleradores PT/ES/PT-PT/RO (`&iguais` / `&iguales` / `&egale`) para evitar “iiguais”.
- **v2.1.6.38:** alvo por **bytes** com ajuste ao próximo **LF** (sem cortar linha no fim da parte); saída `<nome>.partNNN<ext>` na pasta do fonte; validações (vazio, abertura, linhas ≥ partes); `CloseFileStreams` se o arquivo dividido for o aberto na aba Read; correção de tipo **`Integer(SpnParts.Value)`** (Delphi 7).
- **v2.1.6.37:** nova **`TSplitEqualPartsThread`** em `uSmoothLoading.pas` com **`TfrmSmoothLoading`** (mesmo padrão do merge); item **Opções → Dividir arquivo em partes iguais**; modal runtime estilo merge (`ShowSplitEqualPartsDialog`, `TsFilenameEdit`, 2..1000 partes); primeiras chaves **i18n** do fluxo.

### Merge aplicado (sem duplicidade)
- Esta trilha **não substitui** o histórico de split por **linhas/arquivos** (`TSplitFileThread`, v2.1.6.17–.21): é recurso **complementar** (partes de tamanho semelhante em bytes com cortes em LF).
- O histórico in-app (`miVersionHistoryClick`) e este changelog foram atualizados em conjunto; a versão publicada do EXE segue **`UnConsts.APPLICATION_VERSION`** (atualmente **`2.1.7.25`** — ver secções acima).

---

## Atualização incremental — ConsumerAI bridge + prompt flow + onefile (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.36:** modal **Mesclar linhas** (`uDeltaEditor`): `FormResize` alinha `edtContent` pela largura real dos botões (sem sobrepor Add/Update), `BringToFront` após show/resize, botões Add/Update e Delete mais largos. **ConsumerAI_LanceDB:** muitos números em “linhas específicas” passam a usar temp table + `JOIN` (evita `IN` gigante). Bridge: presets de teto para `SELECT` sem `LIMIT`, presets de tamanho de página na paginação, token `0` em `BRIDGE_MERGE_INSERT_POS`, documentação em `BRIDGE_DELPHI_INPUT_MAP`.
- **v2.1.6.35:** **ConsumerAI_LanceDB — query loop:** `SELECT`/`WITH` sem `LIMIT` solicita teto de linhas (`BRIDGE_MERGE_SQL_FETCH_CAP`) e envolve em subselect; se o retorno enche o teto, paginação/export usam o SELECT completo no DuckDB (`sql_derived_select`, `export_sql_derived_to_txt`). Truncagem de linhas longas na view paginada (`PAGINATE_MAX_ROW_CHARS`). Aviso para resultados muito grandes já carregados na memória.
- **v2.1.6.34:** **ConsumerAI_LanceDB — busca/substituição:** contagem com `COUNT(*)`; pré-visualização com no máximo 10 linhas; listagem paginada via `WHERE` + `LIMIT/OFFSET` e export filtrado com `COPY`; `replace_in_table` não carrega mais todos os matches só para contar.
- **v2.1.6.33:** **ConsumerAI_LanceDB — bridge + paginação:** laço de `paginate_results` em modo bridge com `BRIDGE_MERGE_PAGINATE` e números de página opcionais; prompt de tamanho de página com presets; helpers `_build_search_where_clause`, `export_sql_filtered_to_txt` e extensões de `paginate_results` com `sql_where`.
- **v2.1.6.32:** limpeza do painel ConsumerAI após experimentos de UI, preservando o fluxo manual de input como caminho ativo e ajustando a altura da área `Awaiting input`.
- **v2.1.6.31:** endurecimento do protocolo Delphi do ConsumerAI: `PROMPT` vazio passa a reutilizar o último prompt válido, limpeza do transcript/status e remoção de logs ruidosos em runtime.
- **v2.1.6.30:** hotfix no leitor stdout do bridge Delphi para despachar prompts parciais sem `LF` usando `PeekNamedPipe`, permitindo que prompts de `input(...)` do Python cheguem antes da resposta do usuário.
- **v2.1.6.29:** atualização do bridge Python em `ConsumerAI_LanceDB.py`: `BridgeConsole.input()` roteado para `bridge_input()`, prompt inicial em frozen mode migrado para caminho bridge-aware e extração de opções ampliada para tokens entre aspas.
- **v2.1.6.28:** refatoração da pipeline Delphi de prompt com `ApplyPromptUI`, helpers de estado e reforço de compatibilidade Delphi 7 para a sessão manual de pergunta/resposta no painel IA.
- **v2.1.6.27:** groundwork do bridge ConsumerAI no painel Delphi, com parsing de metadados de prompt e sincronização de estado por pergunta.
- **v2.1.6.26:** correção de layout do header do painel IA (sobreposição no botão Close) com redistribuição de largura dos botões + label de título dedicada; botão `Send` passou a obedecer estado do input (`OnChange`, vazio => desabilitado).
- **v2.1.6.25:** migração de `ConsumerAI_LanceDB.py` para arquitetura de proxy AWS Lambda (mesmo modelo do `ConsumerAI.py`), removendo dependência de chave local embutida no EXE.
- **v2.1.6.24:** limpeza de branding no runtime (mensagens sem exposição de `LanceDB`), novas chaves i18n de status/bridge e desativação de escrita no `ConsumerAI_Bridge_Debug.log`.
- **v2.1.6.23:** hotfix Windows no build onefile do `ConsumerAI_LanceDB.exe`: remoção de `--strip` no PyInstaller após falha de `_ssl`/`libssl` que quebrava chamadas HTTPS do Groq (`Groq / AI Error: DLL load failed while importing _ssl`).
- **v2.1.6.22:** slimming controlado do `build_exe_lancedb.bat`, reduzindo o tamanho do executável standalone com exclusão de stacks opcionais pesados de ML/testes e manutenção dos imports necessários de `pandas`/`pyarrow` em modo frozen.

### Implementações realizadas (extensão abril/2026 — v2.1.6.33–36)
- **Mesclar linhas (delta):** correção de layout e Z-order no formulário `TfrmDeltaEditor` para o botão Add/Update não “misturar” com o campo Content até um resize manual; largura dos botões aumentada.
- **ConsumerAI — memória e UI em conjuntos grandes:** busca com paginação e export no servidor; query principal com teto configurável quando falta `LIMIT`; visualização de muitas linhas específicas sem montar SQL `IN` enorme.
- **Bridge Delphi:** novos tokens de merge documentados e presets para paginação e teto de linhas em `SELECT`.

### Implementações realizadas (bloco bridge anterior — mantido)
- **Entrega de prompts sem quebra de linha:** o leitor Delphi do bridge passou a liberar texto parcial de prompt quando o Python escreve `input(...)` sem `CR/LF`, evitando que a UI só receba a pergunta depois da resposta do usuário.
- **Pipeline robusta de prompt no Delphi:** consolidação de `ApplyPromptUI`, fallback para `FConsumerAILastPrompt` quando `PROMPT` chega vazio e sincronização refinada entre `OUTPUT`/`PROMPT` no bridge.
- **Ajustes de layout do painel IA:** aumento da altura da área `Awaiting input`, ajuste do `InputHost` e limpeza da UI experimental para manter apenas o input manual no container do painel.
- **Bridge Python orientado a opções reais:** `BridgeConsole.input()` passou a emitir via `bridge_input()`, o prompt inicial em frozen mode usa caminho compatível com bridge e a extração de opções foi ampliada para grupos e tokens entre aspas.
- **Metadados de prompt no bridge:** o Python extrai opções do prompt e as envia como metadados internos do bridge; no Delphi, essa informação passou a integrar a camada de estado do prompt mesmo com o fluxo manual mantido como interface ativa.
- **UX do painel IA aprimorada:** correção de sobreposição visual no header, título desacoplado do caption do painel e ativação/desativação coerente dos atalhos com o estado da entrada.
- **Fluxo de input mais seguro:** `Send` não dispara com input vazio e o campo de resposta passa a ser habilitado/desabilitado de forma coerente ao estado da sessão.
- **Migração de integração de IA para proxy:** substituição de chamada direta ao provedor por endpoint Lambda com token de proxy, alinhando o fluxo de credenciais ao padrão já usado no projeto.
- **Mensagens e telemetria local:** remoção de termos técnicos de armazenamento nas mensagens ao usuário e desativação de log de debug local do bridge por padrão.
- **Slim do onefile standalone:** limpeza do comando PyInstaller para manter apenas dependências necessárias ao fluxo principal LanceDB/DuckDB/Groq, removendo carga de pacotes opcionais como `torch`, `transformers`, `sentence_transformers`, `sklearn`, `scipy`, `tensorflow` e derivados.
- **Preservação de compatibilidade em runtime:** mantidos os imports/metadata necessários para `lancedb`, `lance`, `pyarrow`, `pyarrow.dataset` e dependências de inicialização do `pandas` em executável frozen.
- **Hotfix de SSL no Windows:** identificado que `--strip` corrompia DLLs PE relevantes (`libssl-3.dll`, `libcrypto-3.dll`, `_ssl.pyd`) no build Windows; a flag foi removida para restaurar o fluxo de IA via Groq.
- **Validação pós-build:** `ConsumerAI_LanceDB.exe -h` revalidado com sucesso após os ajustes, confirmando inicialização e help do executável standalone.

### Merge aplicado (sem duplicidade)
- Esta seção consolida as mudanças recentes de bridge/UX/painel IA, transporte de prompt sem `LF`, endurecimento do fluxo manual de entrada, empacotamento do utilitário `ConsumerAI_LanceDB` e as entregas **v2.1.6.33–v2.1.6.36** (paginação SQL, teto em `SELECT`, modal delta) em uma trilha única de versões internas do host FastFile. **Não** inclui **v2.1.6.37–v2.1.6.39** (split em partes iguais — ver seção dedicada acima); a versão publicada do EXE segue **`UnConsts.APPLICATION_VERSION`**.
- O utilitário Python expõe histórico próprio em `VERSION` / `hist` (**2.0.1.4** alinhado a esta rodada de entregas).
- As seções históricas de UI/Read/Split do FastFile permanecem inalteradas e sem sobreposição funcional com este bloco.

---

## Atualização incremental — Read/Split produtividade e robustez (abril/2026)

### Versões internas (diluídas)
- **v2.1.6.21:** bugfix de `TSplitFileThread` para separar caminho do arquivo fonte e diretório de saída (`FOutputDir`), com ajuste dos dois chamadores.
- **v2.1.6.20:** execução de split por linhas (`btnExecuteSplitFileByLinesClick`) com validações de faixa/saída e sincronização de limites no `tabSplitFileShow`.
- **v2.1.6.19:** otimizações em leitura indexada (`GetLineContent`, `GetLineStartOffset`, `ListView1Data`) com redução de seeks/reads e menos alocações.
- **v2.1.6.18:** atalhos `Ctrl+Home` e `Ctrl+End` para navegação rápida (topo/final), com hints/ajuda atualizados.
- **v2.1.6.17:** integração completa do split por arquivos no projeto `Src` via `btnExecuteSplitFileByFilesClick` + `TSplitFileThread`.
- **v2.1.6.16:** robustez visual no `gotoLine` com `ListView_SetSelectionMark` e `ListView_EnsureVisible`.
- **v2.1.6.15:** busca direta via `btnSearchClick` usando `edtSearch.Text` e Enter no campo de busca apontando para a ação de busca.

### Merge aplicado (sem duplicidade)
- Os itens acima foram consolidados no histórico in-app e neste changelog com granularidade por versão interna.
- Quando houver descrição extensa da mesma entrega em seções antigas, considerar esta seção como a referência principal de rastreabilidade por versão.

---

## Atualização incremental — Merge Files + Hotfixes (março/2026)

### Contexto
Nesta etapa, o foco foi entregar o recurso de **Merge files** (incluir arquivo origem no destino) no padrão arquitetural do FastFile, com modal próprio, validações, i18n e execução em thread com progresso.

### Versões internas (diluídas)
- **v2.1.5.9:** entrega funcional completa de Merge files (menu, modal, validações, thread, progresso e recarga do destino).
- **v2.1.5.8:** hotfix de lock do arquivo destino (remoção de validação excessivamente restritiva + fechamento preventivo de streams internos antes do merge).
- **v2.1.5.7:** hotfix de modal runtime (`CreateNew`) e isolamento de drag and drop somente no ciclo de vida do modal.

### Implementações realizadas
- **Menu e navegação:** novo item no menu Options para acionar o merge de arquivos.
- **Modal de merge:**
  - seleção de arquivo origem por picker, entrada manual ou drag and drop;
  - modos de inserção: inicio, apos linha especificada, fim do arquivo;
  - botoes Confirm/Cancel e fechamento por ESC.
- **Validações críticas:**
  - destino em `edtFileName.Text` obrigatorio e existente;
  - origem obrigatoria, existente e diferente do destino;
  - linha valida no modo "apos linha" (faixa `1..totalLines-1`) e resolucao segura do offset via indice.
- **Execucao em thread (`uSmoothLoading.pas`):**
  - nova `TMergeFilesThread` com UI de loading e atualizacao de progresso;
  - merge com arquivo temporario + rename atomico de resultado;
  - recarga automatica do arquivo destino ao final (via `RefreshFile`/`TReadFileThread`).
- **i18n completa:**
  - traducao do item de menu, labels do modal e mensagens de processo/erro para os idiomas da aplicacao.

### Hotfixes aplicados
- **Lock indevido no destino:**
  - removido pre-check com `share exclusive` que bloqueava o proprio fluxo;
  - merge passou a fechar streams internos da UI antes da thread para evitar auto-lock.
- **Resource not found no modal:**
  - troca de `Create` por `CreateNew` no formulario runtime sem DFM.
- **Drag and drop sem efeito colateral:**
  - habilitado apenas no handle do modal e desligado ao fechar;
  - sem impacto no drag and drop da tela principal.

---

## Atualização incremental — i18n e Version History / Historico de Versoes (março/2026)

### Contexto
Nesta etapa, o foco foi consolidar internacionalização completa da UI (menus, tabs e controles internos), corrigir estabilidade de renderização em Delphi 7 (ANSI) e atualizar o histórico de versões exibido no aplicativo, mantendo a versão final atual.

### Versões registradas no histórico in-app
- **v2.1.5.6:** About FastFile usa metadados centralizados (`APPLICATION_NAME`, `APPLICATION_FULLNAME`, `APPLICATION_DEVELOPER`), exibe bitness na versão (`32-bit/64-bit`) e adiciona e-mail clicável via `mailto` com ajuste de layout do label.
- **v2.1.5.5:** caption do About padronizado com a mesma chave i18n do menu/toolbar e botão Close do Splash migrado para `TrText('Close')`.
- **v2.1.5.4:** comportamento de `ESC` ampliado para fechar abas ativas (Read/Find) quando a tecla não é consumida por contexto interno.
- **v2.1.5.3:** fallback de hints alterado de nomes técnicos de componentes para textos amigáveis ao usuário.
- **v2.1.5.2:** expansão de cobertura de hints contextuais nas áreas Read, Find Files e Split File.
- **v2.1.5.1:** revisão de acentuação/terminologia PT e harmonização EN para termos de Find/Search.
- **v2.1.0.5:** pacote de idiomas atualizado e cobertura ampla de tradução em UI.
- **v2.1.4.3:** estabilização crítica de captions RO/CS e ajuste de mapeamento para botão de leitura.
- **v2.1.4.2:** correções de chaves `TrText` com variantes exatas (incluindo espaços finais) e refatoração para limites do Delphi 7.
- **v2.1.4.1:** limpeza de encoding em captions de menu e estabilização de literais de tradução.

### Implementações realizadas
- **About FastFile (metadados e contato):**
  - Dados institucionais agora são lidos de constantes centralizadas em `UnConsts`.
  - Linha de versão passou a exibir arquitetura (`vX.X.X.X  (32-bit/64-bit)`).
  - E-mail de contato clicável no About (`mailto`) com reposicionamento dinâmico para evitar sobreposição visual.
- **Pacote de idiomas:** removido Japonês; adicionados **Polonês, Português (Portugal), Romeno, Húngaro e Tcheco**.
- **Cobertura de tradução ampliada:**
  - Menus principais (`&File`, `&Edit`, `&Options`, `&Help` e itens internos).
  - Tabs principais e subtabs (`tabFindFiles`, `tabSplitByLines`, `tabSplitByFiles`, etc.).
  - Componentes internos de tabs (labels, checkboxes, botões e captions de colunas).
- **Runtime localization:** textos hardcoded de execução/diálogos/progresso migrados para `TrText(...)` em pontos críticos do `MainUnit.pas`.
- **Inicialização de idioma:** quando o INI estiver sem idioma definido, o app passa a usar o **idioma padrão do Windows**.
- **Robustez Delphi 7:**
  - Ajustes para evitar erro **Too many local constants** em blocos extensos de tradução.
  - Segmentação em helpers de inicialização de i18n para manter estabilidade de compilação.
- **Correção de chave faltante:** inclusão de mapeamento para `Read` (impactando `btnShowTabReadFile`).
- **Correções de chave exata:** inclusão de variantes com espaço final (ex.: `Shortcut: ` e `Replaced on line `) para eliminar gaps de lookup.
- **Version History in-app:** atualização e diluição dos updates recentes em versões internas `v2.1.5.1` até `v2.1.5.6`, mantendo rastreabilidade por entrega.

### Estabilidade de caracteres (RO/CS)
- Foi aplicada estratégia de **overrides finais ASCII-safe** para captions críticos em Romeno/Tcheco, priorizando exibição estável em ambiente ANSI do Delphi 7.
- O ajuste usa a regra de inicialização **last assignment wins**, garantindo que os valores finais estáveis prevaleçam sobre entradas anteriores.

### Arquivos impactados nesta etapa
| Arquivo | Alteração principal |
|---|---|
| `MainUnit.pas` | Localização runtime com `TrText`, ajuste de inicialização de idioma por default do Windows, atualização do bloco `HISTORY` |
| `uI18n.pas` | Expansão de dicionários para novos idiomas, cobertura de menus/tabs/controles, correções de chaves exatas, overrides finais de estabilidade RO/CS |

### Resultado de QA (conversa atual)
- Auditoria de cobertura `TrText(...)` para PL/RO/HU/CS: **0 faltantes**.
- Correção pontual adicional: título de menu **Arquivo** em Romeno (`&File`) estabilizado para evitar caractere desformatado.

---

## Atualização incremental — Visual Word Wrap, Export, Encoding e Line Editor (março/2026)

### Contexto
Esta etapa adicionou word wrap puramente visual na ListView (sem reindexar), corrigiu o export para usar a contagem real do índice, melhorou o UX do editor de linha e introduziu detecção e conversão de encoding (UTF-8 → ANSI) via nova unit `uTextEncoding.pas`. Uma nova UI de seleção de encoding foi adicionada ao status bar no estilo Notepad++.

### Versões internas (diluídas)
- **v2.1.0.6 (2026-03-30):** word wrap visual com `DT_WORDBREAK` na coluna Content (sem reindexar); altura da linha via `FWordWrapRowImages` (TImageList dummy); atalho `Ctrl+W`; fix de MRU (`Ctrl+R`) para caminhos inexistentes (remoção automática + mensagem).
- **v2.1.6.1 (2026-03-30):** fix do Export — usa `IndexFileLineCount` (total real indexado) em vez de `Items.Count` do virtual list; offsets com `Abs()` para segmentos de offset negativo; overlay `slmExportLines` sincronizado.
- **v2.1.6.2 (2026-03-30):** `uLineEditor` — caixa de confirmação Sim/Não antes de aplicar inserir/editar/excluir, descrevendo a operação e o número da linha; botão padrão é **Não** (`MB_DEFBUTTON2`).
- **v2.1.6.3 (2026-03-30):** nova unit `uTextEncoding.pas` — detecção BOM + heurística estatística nos primeiros 16 KB; conversão UTF-8 → Unicode → CP_ACP em `GetLineContent`; fallback ANSI/Latin-1 para arquivos sem padrões UTF-8; `MessageBoxW` no editor de linha para diacríticos PT.
- **v2.1.6.4 (2026-03-30):** `comboViewEncoding` no último painel do `sStatusBar1` (filho do control); opções DEFAULT/UTF-8/ANSI/UTF-16 LE/BE; layout dinâmico via `LayoutViewEncodingCombo` em resize/show/skin; hook `HookedStatusBarWndProcForCombo` para compatibilidade com AlphaSkins (`CBN_CLOSEUP`); hint resume encoding detectado + vista atual.

### Implementações realizadas

- **Word wrap visual:** renderização da coluna Content com `DT_WORDBREAK` em `ListView1AdvancedCustomDrawSubItem`; altura da linha controlada por `FWordWrapRowImages` (TImageList dummy, sem alterar o índice do arquivo). Busca highlight desativada nesse modo para evitar conflito de draw de linha única vs. múltipla.
- **Atalho e MRU:** `Ctrl+W` alterna o checkbox de word wrap com hint e linha na ajuda (F1). `Ctrl+R` valida existência do caminho; caminhos inválidos são removidos de `FRecentFiles` e do `mru_files.ini` com mensagem informativa.
- **Export corrigido:** `TExportFileThread` e overlay `slmExportLines` agora usam `frmMain.IndexFileLineCount` (total real indexado). Offsets passam por `Abs()` para compatibilidade com segmentos com offset negativo no arquivo de índice.
- **Editor de linha (UX):** `uLineEditor` exibe caixa Sim/Não descrevendo a operação (inserir/editar/excluir) e o número da linha antes de aplicar; botão padrão é **Não** (`MB_DEFBUTTON2`) para prevenir alterações acidentais.
- **Encoding detection:** `uTextEncoding.pas` detecta UTF-8 por BOM ou por análise estatística dos primeiros 16 KB. `GetLineContent` em `uMMF.pas` converte UTF-8 → Unicode → CP_ACP para display correto em ANSI/Delphi 7. Arquivos sem padrões UTF-8 ficam como ANSI/Latin-1.
- **Encoding combo:** `comboViewEncoding` inserido como filho do painel final de `sStatusBar1`, posicionado dinamicamente por `LayoutViewEncodingCombo` em resize/show/troca de skin. Hook `HookedStatusBarWndProcForCombo` intercepta `CBN_CLOSEUP` para compatibilidade com AlphaSkins. Hint resume encoding detectado + modo de vista atual. Opção `DEFAULT (detected)` segue a detecção automática.

### Arquivos impactados nesta etapa
| Arquivo | Alteração principal |
|---|---|
| `MainUnit.pas` | Word wrap draw, `Ctrl+W`, MRU fix, export fix, encoding combo layout e hook |
| `uLineEditor.pas` | Caixa de confirmação Sim/Não com `MB_DEFBUTTON2` |
| `uTextEncoding.pas` | **Nova unit** — detecção BOM/heurística e conversão UTF-8 → CP_ACP |
| `uMMF.pas` | `GetLineContent` com conversão UTF-8 → Unicode → CP_ACP |

---

## Atualização incremental — Merge Files Line Range (março/2026)

### Contexto
Extensão do workflow de Merge Files para suportar cópia de apenas um intervalo específico de linhas do arquivo de origem, sem copiar o arquivo inteiro. Inclui UI dedicada no modal, 13 caminhos de validação e i18n completa em todos os 11 idiomas suportados.

### Versões internas (diluídas)
- **v2.1.6.5 (2026-03-31):** line-range mode no merge modal: checkbox de ativação, campos "Da linha:"/"Até a linha:", 13 caminhos de validação, `CountLinesInFile()`, extensão de `TMergeFilesThread` com `FFromLine`/`FToLine` e `GetSourceLineOffset()`, e 209 novas traduções em `uI18n.pas` (19 chaves × 11 idiomas).

### Implementações realizadas

- **UI do modal:** checkbox _"Copiar apenas um intervalo específico de linhas do arquivo de origem"_; campos numéricos **"Da linha:"** e **"Até a linha:"** habilitados condicionalmente ao checkbox.
- **`CountLinesInFile()`:** função helper que conta o total de linhas do arquivo de origem via leitura sequencial antes de executar a validação do intervalo.
- **Validações (13 caminhos):**
  - Campos vazios: From line vazio, To line vazio.
  - Número inválido: From line não numérico, To line não numérico.
  - Valor mínimo: From line < 1, To line < 1.
  - Ordem: From line > To line.
  - Arquivo: arquivo de origem não encontrado, falha ao contar linhas.
  - Limites: From line excede total de linhas, To line excede total de linhas.
  - Erros de execução: erro na validação do intervalo, falha ao substituir destino, falha no rename final.
- **`TMergeFilesThread`:** recebe `FFromLine` / `FToLine` no construtor; no modo line-range usa `GetSourceLineOffset()` para navegar ao offset de início pelo índice e interrompe a leitura ao atingir o offset de término, sem ler o arquivo inteiro.
- **i18n:** 19 chaves novas × 11 idiomas = **209 traduções** adicionadas em `AddRuntimeDialogProgressTranslations()` no `uI18n.pas`. Idiomas: EN, PT-BR, ES, FR, DE, IT, PL, PT-PT, RO, HU, CS.

### Arquivos impactados nesta etapa
| Arquivo | Alteração principal |
|---|---|
| `MainUnit.pas` | Enum `mfmLineRange`, `CountLinesInFile()`, UI modal com checkbox/inputs, validações |
| `uSmoothLoading.pas` | `TMergeFilesThread` com `FFromLine`/`FToLine`, `GetSourceLineOffset()` |
| `uI18n.pas` | 209 novas traduções em `AddRuntimeDialogProgressTranslations()` |

---

## Atualização incremental — Bind de ícones dos menus (março/2026)

### Contexto
Nesta etapa, o foco foi vincular os itens do menu principal e do submenu de contexto (botão direito na ListView e na CheckListBox da ListView) a bitmaps externos por semântica de função, com fallback seguro para evitar regressão visual quando um arquivo não existir.

### Versões internas (diluídas)
- **v2.1.6.6 (2026-03-31):** infraestrutura runtime de ícones adicionada (`FMenuBitmapImages` + `FMenuIconIndexByName`), resolução dinâmica de pasta (`ResolveMenuBitmapDir`) e bind por nome com fallback de índice em `BuildClassicMainMenu` e `BuildListViewPopupMenu`.
- **v2.1.6.7 (2026-03-31):** hotfix de `invalid image size` no carregamento: normalização de BMP para 16x16 via `StretchBlt` em bitmap intermediário com máscara `clFuchsia` antes de `AddMasked`.
- **v2.1.6.8 (2026-03-31):** mapeamento migrado para `Images\ImagesII\glyphspro\glyphspro\16x16\hot` e atualização dos nomes semânticos dos arquivos (ex.: `search.bmp`, `search and replace.bmp`, `word wrap.bmp`, `save as.bmp`, etc.).
- **v2.1.6.9 (2026-03-31):** ajuste fino solicitado: `About FastFile` com a mesma figurinha de `Help` e `Exit` usando `Exit.bmp`.

### Implementações realizadas

- **Infraestrutura de bind por nome:** menus deixaram de depender apenas de índices fixos; agora usam resolução por arquivo (`MenuIconIndex('nome.bmp', fallback)`).
- **Escopo coberto:** menu principal (`File/Edit/Options/Help`) e popup compartilhado entre `ListView` e `CheckListBox` (modo Select).
- **Resolução de diretório robusta:** busca da pasta de ícones subindo níveis a partir da pasta do executável para suportar layouts de execução diferentes.
- **Robustez de carregamento:** qualquer bitmap fora de 16x16 é redimensionado antes de entrar no `TImageList`, eliminando exceção de tamanho inválido.
- **Ajustes finais de UX visual:** harmonização de ícones em `Help`/`About` e padronização de `Exit.bmp` para saída.

### Arquivos impactados nesta etapa
| Arquivo | Alteração principal |
|---|---|
| `MainUnit.pas` | Resolver de diretório de ícones, carga/redimensionamento de BMP, binds semânticos no menu principal e popup, ajustes finos de ícones |

---

## Atualização incremental — Painel lateral de IA no Read (março/2026)

### Contexto
Nesta etapa, o botão `btnConsumerAIClick` passou a abrir um painel lateral dinâmico de IA, dividindo espaço com a ListView no `pnlCenter` usando o `splListview`. Também foram aplicados hotfixes visuais e de robustez de criação de controles.

### Versões internas (diluídas)
- **v2.1.6.10 (2026-03-31):** criação dinâmica de painel lateral de IA (`FConsumerAIPanel`) alinhado à direita, com header, área de conteúdo e botão `Close`; integração com `splListview`; checklist do modo Select reparent para `pnlCenter` para coexistência correta do layout.
- **v2.1.6.11 (2026-03-31):** redução de flicker na abertura/fechamento do painel via batching de layout (`DisableAlign/EnableAlign`) e redraw (`WM_SETREDRAW`) na área central/ListView, com repintura final controlada.
- **v2.1.6.12 (2026-03-31):** hotfix de `Control has no parent window` com ajuste da ordem de inicialização dos controles dinâmicos (definir `Parent` antes de propriedades que podem forçar handle).

### Implementações realizadas

- **Painel IA dinâmico:** métodos `EnsureConsumerAIPanel`, `ShowConsumerAIPanel`, `HideConsumerAIPanel` e `ConsumerAICloseClick` adicionados em `MainUnit.pas`.
- **Abertura por botão:** `btnConsumerAIClick` agora aciona a exibição do painel lateral em vez de permanecer vazio/comentado.
- **Divisão de espaço com ListView:** painel fixado em `alRight` dentro de `pnlCenter`, separado pelo `splListview` (comportamento solicitado: ListView ao centro e painel IA na lateral direita).
- **Fechamento por botão:** botão `Close` no header oculta o painel sem destruir estrutura, permitindo reabertura rápida.
- **Estabilidade visual e de janela:** mitigação de flicker e correção da exceção de parent window em cenários Delphi 7 + AlphaSkins.

### Arquivos impactados nesta etapa
| Arquivo | Alteração principal |
|---|---|
| `MainUnit.pas` | Painel IA dinâmico lateral, integração com splitter/layout do Read, botão Close, anti-flicker e hotfix de parent window |

---

## Atualização incremental — Refinos do painel IA (popup, repaint e i18n) (março/2026)

### Contexto
Esta etapa refinou a experiência do painel de IA: correção visual dos 4 botões rápidos com sobreposição de caption, novo menu de contexto no transcript e cobertura total de tradução para os textos de runtime do recurso.

### Versões internas (diluídas)
- **v2.1.6.13 (2026-03-31):** hotfix de repaint dos botões rápidos, menu de contexto no transcript (Selecionar tudo/Copiar/Exportar transcrição) e i18n completa dos textos do painel IA e mensagens de bridge.
- **v2.1.6.14 (2026-04-01):** refinamento i18n do painel IA para PT-BR/PT-PT com acentuação ANSI-safe (`#nnn`), inclusão explícita da chave `Send` para os 11 idiomas e reaplicação do caption do botão `Send` ao exibir o painel.

### Implementações realizadas

- **Hotfix visual dos botões rápidos:** troca para `TsButton` e reforço de ciclo de redraw (`Realign`, `Invalidate`, `Update`) para eliminar sobreposição de texto até hover.
- **Menu de contexto no transcript:** adicionados itens de popup com estado dinâmico (habilita/desabilita por seleção/conteúdo):
  - `Select all`
  - `Copy`
  - `Export transcript`
- **i18n completa do recurso IA:** textos do painel, status e erros de bridge convertidos para `TrText(...)` e registrados em todos os 11 idiomas suportados em `uI18n.pas`.
- **Consistência de runtime:** captions e labels do painel são reaplicados ao abrir/exibir, garantindo atualização correta após troca de idioma.

### Arquivos impactados nesta etapa
| Arquivo | Alteração principal |
|---|---|
| `MainUnit.pas` | Hotfix de repaint dos quick buttons, popup no transcript, handlers de copiar/selecionar/exportar, reaplicação de captions localizadas |
| `uI18n.pas` | Novas chaves e traduções do painel IA/bridge em todos os idiomas |

---

## 1. Botão de Busca (`btnSearch`) — Busca Direta pelo Texto

### Problema
O botão `btnSearch` não tinha evento `OnClick` atribuído. A busca exigia uso de `InputBox` (caixa de diálogo), o que era lento e pouco prático.

### Solução
- **Novo procedimento `btnSearchClick`** em `MainUnit.pas`:
  - Lê o texto diretamente de `edtSearch.Text` (sem `InputBox`).
  - Na primeira chamada, busca a partir do início do arquivo (posição 0).
  - Em chamadas subsequentes (como o F3), continua a busca a partir da última posição encontrada.
  - Define `FFindText` e `FFindCaseSensitive` e chama `StartFindFromPos`.
- **`edtSearchKeyPress`** foi atualizado: ao pressionar Enter no campo de busca, agora chama `btnSearchClick(Self)` em vez de `btnRead.Click`.
- **DFM:** Adicionado `OnClick = btnSearchClick` e `Hint = 'Search (Enter in search box)'` ao `btnSearch`.

### Arquivos alterados
| Arquivo | Alteração |
|---|---|
| `MainUnit.pas` | Declaração e implementação de `btnSearchClick`; alteração em `edtSearchKeyPress` |
| `MainUnit.dfm` | `OnClick` e `Hint` do `btnSearch` |

---

## 2. Seleção Visual na `gotoLine`

### Problema
O procedimento `gotoLine` atribuía `ListView1.ItemIndex`, mas isso não garantia que o item ficasse visualmente selecionado e visível no ListView virtual.

### Solução
- Adicionada variável `TargetVisibleIdx`.
- Chamadas à API do Windows:
  - `ListView_SetSelectionMark` — marca o item como selecionado visualmente.
  - `ListView_EnsureVisible` — scrolla o ListView para que o item fique visível na tela.

### Arquivos alterados
| Arquivo | Alteração |
|---|---|
| `MainUnit.pas` | Procedimento `gotoLine` aprimorado |

---

## 3. Divisão por Arquivos (`tabSplitByFiles`) — Merge de Lógica

### Problema
O botão `btnExecuteSplitFileByFiles` não tinha funcionalidade. A lógica já existia no arquivo `UnReadFileThread.pas` (pasta pai), no procedimento `btnExecuteFilesClick`, mas não estava integrada ao projeto `Src`.

### Solução
- **Novos tipos em `uSmoothLoading.pas`:**
  - `TSplitEntry` — record com campos `ID`, `FileName`, `SourceLine`, `TargetLine`.
  - `TSplitEntryArray` — `array of TSplitEntry`.
  - `TSplitFileThread` — thread completa para divisão de arquivos.
- **`TSplitFileThread` implementa:**
  - Construtor que recebe o caminho do arquivo fonte, diretório de saída, array de entradas e contagem.
  - `Execute` que usa `TMMFReader` (leitura mapeada em memória) + `TFileStream` (leitura do índice) + `TBufferedTextWriter` (escrita com buffer de 4 MB).
  - Progresso atualizado via `Synchronize` a cada 1024 linhas.
  - Tratamento de erros com `LogAsync` e exibição via `ShowMessage`.
  - Métodos sincronizados: `SyncShowLoading`, `SyncHideLoading`, `SyncSetProgress`, `SyncProgress`, `SyncError`, `SyncFinish`.
- **Novo procedimento `btnExecuteSplitFileByFilesClick`** em `MainUnit.pas`:
  - Lê os dados do dataset `clFiles` (campos `ID`, `Filename`, `SourceLine`, `TargetLine`).
  - Valida que SourceLine ≤ TargetLine e que os campos não estão vazios.
  - Monta o `TSplitEntryArray` e cria a thread.
- **DFM:** Adicionado `OnClick = btnExecuteSplitFileByFilesClick`.

### Arquivos alterados
| Arquivo | Alteração |
|---|---|
| `uSmoothLoading.pas` | Tipos `TSplitEntry`, `TSplitEntryArray`, classe `TSplitFileThread` (declaração + implementação completa ~180 linhas) |
| `MainUnit.pas` | Declaração e implementação de `btnExecuteSplitFileByFilesClick` |
| `MainUnit.dfm` | `OnClick` do `btnExecuteSplitFileByFiles` |

---

## 4. Atalhos de Teclado para `btnUp` e `btnDown`

### Problema
Os botões `btnUp` (ir ao topo) e `btnDown` (ir ao final) só podiam ser acionados por clique com o mouse.

### Solução
- **`FormKeyDown`** em `MainUnit.pas`:
  - `Ctrl+Home` → chama `btnUpClick` (vai para a primeira linha).
  - `Ctrl+End` → chama `btnDownClick` (vai para a última linha).
- **Texto de ajuda** atualizado para incluir os novos atalhos.
- **DFM:** Adicionados `Hint` aos botões:
  - `btnUp`: `Hint = 'Go to top (Ctrl+Home)'`
  - `btnDown`: `Hint = 'Go to bottom (Ctrl+End)'`

### Arquivos alterados
| Arquivo | Alteração |
|---|---|
| `MainUnit.pas` | `FormKeyDown` com tratamento de `Ctrl+Home`/`Ctrl+End`; texto de ajuda |
| `MainUnit.dfm` | `Hint` em `btnUp` e `btnDown` |

---

## 5. Otimização de Performance

### Problema
As funções de leitura do arquivo e do índice faziam múltiplos `Seek` e `Read` por chamada, e usavam alocação dinâmica de strings desnecessariamente.

### Otimizações realizadas

#### 5.1. `GetLineContent`
- **Antes:** 2 chamadas separadas de `Seek` + `Read` para ler os offsets da linha atual e da próxima.
- **Depois:** Uma única chamada `Seek` + `Read` de 40 bytes (2 registros de 20 bytes consecutivos).
- **Buffer:** Trocada alocação dinâmica (`string`) por buffer em stack: `OffsetBuf: array[0..39] of AnsiChar`.

#### 5.2. `GetLineStartOffset`
- **Antes:** Alocação dinâmica de string para o offset.
- **Depois:** Buffer em stack: `OffsetBuf: array[0..19] of AnsiChar`.

#### 5.3. `ListView1Data`
- Adicionado early exit se `FSourceFileStream` não estiver atribuído.
- Pré-construção do conteúdo antes de atribuir aos `SubItems`, evitando processamento desnecessário.

### Impacto
Redução significativa de chamadas ao sistema de arquivos e de alocações no heap, resultando em scroll mais suave e resposta mais rápida em arquivos grandes.

### Arquivos alterados
| Arquivo | Alteração |
|---|---|
| `MainUnit.pas` | `GetLineContent`, `GetLineStartOffset`, `ListView1Data` |

---

## 6. Divisão por Linhas (`tabSplitByLines`)

### Problema
A aba `tabSplitByLines` existia no form mas não tinha funcionalidade implementada para o botão de execução.

### Solução
- **Novo procedimento `btnExecuteSplitFileByLinesClick`** em `MainUnit.pas`:
  - Lê os valores de `spnFromSplitByLine` (linha inicial) e `spnToSplitByLine` (linha final).
  - Lê o nome do arquivo de saída de `edtOutputSplitByLineText`.
  - Valida os inputs (arquivo existe, linhas válidas, nome de saída não vazio).
  - Resolve o diretório de saída: usa o caminho do arquivo de saída se especificado, senão usa o diretório do arquivo fonte.
  - Cria uma entrada `TSplitEntry` única e chama `TSplitFileThread.Create`.
- **`tabSplitFileShow`** atualizado para definir `MinValue` e `MaxValue` dos spin edits (`spnFromSplitByLine`, `spnToSplitByLine`) baseado no total de linhas do arquivo carregado.
- **DFM:** Adicionado `OnClick = btnExecuteSplitFileByLinesClick`.

### Arquivos alterados
| Arquivo | Alteração |
|---|---|
| `MainUnit.pas` | Declaração e implementação de `btnExecuteSplitFileByLinesClick`; `tabSplitFileShow` |
| `MainUnit.dfm` | `OnClick` do `btnExecuteSplitFileByLines` |

---

## 7. Correção de Bug — `TSplitFileThread` (Caminho de Saída)

### Problema identificado durante verificação
O `TSplitFileThread` usava `FOriginalFileName` para **duas finalidades distintas**:
1. Abrir o arquivo fonte via `TMMFReader.Create(FOriginalFileName)`.
2. Derivar o diretório de saída via `ExtractFilePath(FOriginalFileName) + FEntries[e].FileName`.

Isso significava que, se o chamador passasse um caminho diferente do arquivo real (por exemplo, para direcionar a saída a outro diretório), o `TMMFReader` falharia ao tentar abrir o arquivo.

### Solução
- Adicionado campo `FOutputDir: String` à classe `TSplitFileThread`.
- Construtor atualizado para receber o parâmetro `AOutputDir` separadamente.
- `Execute` agora usa `FOutputDir + FEntries[e].FileName` para o caminho de saída.
- `FOriginalFileName` é usado **exclusivamente** para abrir o arquivo fonte.
- Ambos os chamadores (`btnExecuteSplitFileByFilesClick` e `btnExecuteSplitFileByLinesClick`) atualizados para passar os parâmetros corretos.

### Arquivos alterados
| Arquivo | Alteração |
|---|---|
| `uSmoothLoading.pas` | Campo `FOutputDir`, construtor, `Execute` |
| `MainUnit.pas` | Ambos os chamadores de `TSplitFileThread.Create` |

---

## Resumo das Dependências

O `TSplitFileThread` utiliza componentes já existentes no projeto:

| Componente | Arquivo | Função |
|---|---|---|
| `TMMFReader` | `uMMF.pas` | Leitura de arquivo via memory-mapped file |
| `TBufferedTextWriter` | `UnBufferedTextWriter.pas` | Escrita em buffer de 4 MB |
| `LogAsync` | `ThreadFileLog.pas` | Log assíncrono de erros |
| `ForceDeleteFile` | `uSmoothLoading.pas` | Remoção segura de arquivos |
| `TfrmSmoothLoading` | `uSmoothLoading.pas` | UI de loading com barra de progresso |
| `INDEX_REC_SIZE` | `MainUnit.pas` | Constante = 20 (tamanho do registro no índice) |

---

## Arquitetura do Índice de Linhas

Para referência, o FastFile mantém um arquivo de índice (`temp.txt`) onde cada linha do arquivo fonte é representada por um registro de 20 bytes:

```
[18 chars: offset em texto] + [2 bytes: padding (CR+LF)]
```

- **Offset**: posição em bytes do início da linha no arquivo fonte (1-based no arquivo, convertido para 0-based na leitura com `StartOffset - 1`).
- **Leitura**: `Seek(LineIndex * 20)` + `Read(18 bytes)` → `StrToInt64` → posição no arquivo fonte.
- **Constante**: `INDEX_REC_SIZE = 20`.

---

## Tabela Resumo de Alterações por Arquivo

| Arquivo | Qtd. de alterações | Principais mudanças |
|---|---|---|
| `MainUnit.pas` | ~12 edições | 3 novos procedimentos, 3 otimizações, atalhos de teclado, ajuda, correções |
| `MainUnit.dfm` | ~5 edições | `OnClick` e `Hint` em 5 botões |
| `uSmoothLoading.pas` | ~6 edições | Novos tipos (`TSplitEntry`, `TSplitEntryArray`), classe `TSplitFileThread` completa (~180 linhas), campo `FOutputDir` |

---

## Word wrap visual no ListView — v2.1.0.6 / v2.1.6.1 / v2.1.6.2 / v2.1.6.3 / v2.1.6.4 (março/2026)

### Objetivo
Quebra de linha **só visual** na coluna **Content**, sem reindexar o arquivo (`FastWordWrapAtivo` permanece desligado nesse modo).

### Abordagem
- **`TImageList` “dummy”** (`FWordWrapRowImages`) em `SmallImages` com altura ~4 linhas (`ApplyWordWrapRowHeight`) para o ListView aumentar a altura da linha.
- **`ListView1AdvancedCustomDrawSubItem`**: na coluna 1 (Content), `Windows.DrawText` com `DT_WORDBREAK` + cores de seleção/bookmark.
- **`ListView1Data`**: ordem normal `Line #` | `Content`; `Item.ImageIndex := 0` quando o wrap visual está ativo (para alinhar com o `SmallImages`).
- **Destaque de busca** no modo wrap visual: desativado na coluna Content (o desenho de uma linha só conflita com o texto quebrado).

### Ajustes adicionais (MRU e atalho)
- **Arquivos recentes (Ctrl+R):** se o caminho escolhido não existir mais, mensagem em português + remoção da entrada em `FRecentFiles` e gravação do `mru_files.ini`.
- **Word wrap:** atalho **Ctrl+W** alterna o checkbox; hint no `chkWordWrap` e linha na ajuda (F1).

### Exportação (`btnExport`) e editor de linha (março/2026)
- **Export:** `TExportFileThread` passava `ListView1.Items.Count` (linhas **visíveis** no virtual list) como limite; corrigido para o total indexado (`totalLines` / `IndexFileLineCount`). Offsets do índice passam a usar **`Abs`** como em `GetLineContent` (segmentos negativos no índice). Overlay `slmExportLines` usa `frmMain.IndexFileLineCount`.
- **`uLineEditor`:** ao confirmar, caixa **Sim/Não** descrevendo a operação (inserir/editar/excluir) e linha; **Não** como botão por omissão (`MB_DEFBUTTON2`).
- **Codificação (Delphi 7 / ANSI):** nova unit `uTextEncoding.pas` — confirmação do editor com **`MessageBoxW`** e textos PT em **UTF-8 literal**; `GetLineContent` usa conversão **UTF-8 → Unicode → CP_ACP** quando o ficheiro é detectado como UTF-8 (BOM ou heurística nos primeiros 16 KB). Sem BOM, ficheiros só ASCII ou Latin-1 válido sem sequências UTF-8 ficam como **ANSI**.
- **Exibição dinâmica (estilo Notepad++):** combo **`comboViewEncoding`** no **último painel da `sStatusBar1`** (filho do control), posicionado por **`LayoutViewEncodingCombo`** em resize/show/skin — evita duplicar com texto no painel. Opção **`DEFAULT (detected)`** segue a detecção; força **UTF-8**, **ANSI**, **UTF-16 LE/BE** só na **ListView**. **Hook** `HookedStatusBarWndProcForCombo` na status bar para **`CBN_CLOSEUP`** (skins / mesmo item). *Hint* do combo resume ficheiro detectado + vista.
- ~~Clique no painel para ciclar encoding~~ removido: uso direto do combo no painel.
