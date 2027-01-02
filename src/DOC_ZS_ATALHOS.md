# FastFile — Atalhos e funcionalidades com Zero Scan activo (ON)

**Nome curto deste ficheiro:** `DOC_ZS_ATALHOS.md` (alias de `DOC_ZERO_SCAN_ATALHOS_E_FUNCIONALIDADES.md`)

**Documento de referência para utilizadores e QA**  
Versão de referência: **`3.0.5.333`** (FastFile 3.0.5; pastas do OneDrive, Dropbox e Google Drive **v3.0.5.333**; log de todas as abas e mensagens de erro padronizadas **v3.0.5.328**; cartão que explica os controles e opções de exibição em Preferências **v3.0.5.317**; FastMerge com mapa clicável, rolagem e autocompletar **v3.0.5.313–315**; FastMerge com setas, revisão, sessões e revisadas **v3.0.5.310**; FastMerge com botões com texto **v3.0.5.306**; FastMerge sem seleção ao abrir **v3.0.5.305**; FastMerge igual ao WinMerge **v3.0.5.304**; editar várias linhas **v3.0.5.303**; janelas pequenas **v3.0.5.302**; converter vários arquivos **v3.0.5.301**; codificação e fim de linha **v3.0.5.300**; FastMerge, recentes, busca e filtro **v3.0.5.292–299**; diff de dois arquivos **v3.0.5.291**; contagem exata, IA, arquivos gigantes e receitas **v3.0.5.281–290**; UTF-16, ribbon e seleção suave **v3.0.5.275–280**; Search Dock acordeão / Mais / RTL / navegação após Último **v3.0.5.270–274**; 30 idiomas **v3.0.5.269**; guia mais baixo e ícone de Ler **v3.0.5.266–268**; 28 idiomas e próximos passos **v3.0.5.262–265**; 22 idiomas e Preferências **v3.0.5.255–261**; RTL e Partes iguais **v3.0.5.250–254**; limites/regex **v3.0.5.245–249**; glob/grep **v3.0.5.240–244**; diagnóstico IA **v3.0.5.233–239**; agente IA **v3.0.5.226–232**; Find/Bookmarks **v3.0.5.211–225**; FilterBar v3.0.5.100, Zero Scan `2.1.7.25+`)
Ambiente: Delphi 7 / Win32 · Delphi 10.4.2 / Win64  
Código principal: `MainUnit.pas`, `uSmoothLoading.pas`, `uLineIndexScan.pas`, `uFastFileAssistant.pas`

> **Documentos relacionados**  
> - [DOC_ZERO_SCAN_CHECKLIST_TESTES.md](DOC_ZERO_SCAN_CHECKLIST_TESTES.md) — checklist marcável (passo a passo)  
> - [DOC_ZERO_SCAN_IMPACTOS_E_SEGMENTADO.md](DOC_ZERO_SCAN_IMPACTOS_E_SEGMENTADO.md) — matriz de impactos, níveis ZS-0..3, §13  
> - [DOC_ZERO_SCAN_OPERACOES_PORTABILIDADE.md](DOC_ZERO_SCAN_OPERACOES_PORTABILIDADE.md) — especificação técnica A–D, E1–E5  
> - [DOC_SEGMENTED_HEAVY_OPS.md](DOC_SEGMENTED_HEAVY_OPS.md) — Replace All / delete em lote (ortogonal ao Zero Scan)  
> - [README.md](README.md) — Force Zero Scan, F5, INI  

---

## Índice

1. [Quando o Zero Scan está ON](#1-quando-o-zero-scan-esta-on)  
2. [Legenda de estados](#2-legenda-de-estados)  
3. [Níveis ZS-0 a ZS-3](#3-niveis-zs-0-a-zs-3)  
4. [Atalhos gerais (menu / edição / navegação)](#4-atalhos-gerais)  
5. [Painel Read e barra de ferramentas](#5-painel-read)  
6. [Diálogos YES / NO / CANCEL](#6-dialogos-yes-no-cancel)  
7. [Ficheiros temporários por atalho](#7-ficheiros-temporarios)  
8. [Limitações residuais](#8-limitacoes)  
9. [Roteiro de testes — Zero Scan ON](#9-roteiro-testes)  
10. [Roteiro titã (ex.: 20 GB)](#10-roteiro-titan-20gb)  
11. [Regressão modo normal](#11-regressao-modo-normal)  
12. [Assistente IA (v3.0) — atalhos com foco no painel](#12-assistente-ia-v30-atalhos)  
13. [Painel Read — bloco em coluna, autofill e workspace vazio (v3.0.2+)](#13-painel-read-bloco-autofill-idle)  
14. [Win64, indexação SWAR e log de tempo (v3.0.3+)](#14-win64-indexacao-log)  
15. [Chat IA avançado (arquivo) em GB+, scroll dos chats e Ler (v3.0.4+)](#15-aichat-file-scroll-ler)  
16. [Assistente IA — compose, Limpar/Copiar e pasta fastfile_assistant (v3.0.5+)](#16-assistente-compose-305)
17. [FilterBar, status bar e count_matching (v3.0.5.100+)](#17-filterbar-status-count)
18. [Assistente IA — Validar fonte (v3.0.5.136+)](#18-assistente-validar-fonte)
19. [Ocorrências, marcadores, editor de linha e histórico de sessão (v3.0.5.211+)](#19-novidades-3-0-5-225)
20. [glob / grep, IA no modal e arquivos gigantes (v3.0.5.240–243)](#20-glob-grep)  
21. [Barras, limites, Dividir por linhas e regex (v3.0.5.245–249)](#21-limites-regex)  
22. [Direita para a esquerda e Partes iguais na barra (v3.0.5.250–254)](#22-bidi-partes)  
23. [Contagem exata, IA, arquivos gigantes e receitas (v3.0.5.281–290)](#23-gigantes-receitas)

---

## 20. glob / grep, IA no modal e arquivos gigantes (v3.0.5.240–243) {#20-glob-grep}

| Entrada | Comportamento com Zero Scan |
|---|---|
| Botões **grep** / **glob** em **Localizar/Ocorrências**, **Filtro/Grep** e **Marcadores** | Abrem o modal compartilhado, sem diálogo intermediário. |
| Apenas `grep` ou `glob` | Abre ajuda/exemplos e sugestões, sem iniciar varredura nem exigir fontes. |
| `grep "casa"` | Usa primeiro o campo de nome do arquivo principal; não depende de índice para ler o conteúdo. Se precisar abrir o arquivo, respeita a política de abertura atual. |
| `glob "*.txt"` | Mesma resolução de arquivo; compara o caminho, não o conteúdo. |
| `grep "casa" "C:\dados\arquivo grande.txt"` | Valida arquivo/acesso, carrega e só depois executa; caminho relativo usa o diretório de trabalho. Arquivo inválido gera erro, sem trocar silenciosamente a fonte. |
| **Gerar com IA** | Retorna explicação, comando editável e até três sugestões; exige revisão e **Executar comando**. Comando manual/exemplos funcionam sem rede. |
| **Parar** durante a busca | Cancelamento cooperativo entre blocos de leitura de 64K caracteres decodificados. |
| `--limit 1..10000` | Limite global (padrão 200); interrompe grep imediatamente e sinaliza resultado parcial, não total exato. |
| `grep --mark "casa"` / `grep --bookmarks "casa"` | **Exigem arquivo aberto indexado**; não usam linhas estimadas do Zero Scan como marcadores físicos. |

Sem operando, o campo principal tem prioridade sobre outro arquivo previamente
carregado e sobre as fontes do agente. Se vazio, usa arquivo atual e depois fontes
selecionadas. O diagnóstico mantém suas próprias fontes e é somente leitura;
ferramentas do modelo não ganham acesso a arquivos fora da seleção.

**Arquivos gigantes:** o comando lê blocos, não o arquivo inteiro em RAM.
Linhas individuais acima de **16.777.216 caracteres decodificados** produzem
erro explícito. CR/LF, UTF-8 e UTF-16 são tratados por caracteres decodificados;
UTF-32 é recusado por esse leitor. Regex tem limites de trabalho/recursão PCRE.

**Abertura ≠ busca:** com **Instant Open / Forçar Zero Scan**, a abertura evita
a indexação inicial. No modo automático/indexado pode ocorrer indexação completa
antes do comando; a busca não altera essa preferência. O mecanismo de checkpoints
permanece o descrito em [DOC_INDICE_CKPT_EXEMPLO.md](DOC_INDICE_CKPT_EXEMPLO.md).
F1 geral reutiliza a ajuda localizada dos comandos; F1 nas abas IA mantém a
lista contextual «O que posso fazer?».

**QA:** regressões do núcleo e VCL com arquivo esparso de **80 GiB** verificam
offsets de 64 bits, glob, grep com limite e cancelamento; a interface também é
testada em Instant Open. Não equivalem a uma medição de leitura integral de
80 GiB nem garantem navegação acima dos limites existentes da lista/marcadores.
Histórico incremental: **.240** comandos, **.241** IA no modal, **.242** acessos,
**.243** arquivo opcional/GB, **.244** ordenação de colunas e grupos nomeados.
[Guia completo e exemplos](README.md#internal-glob--grep-commands).

---

## 21. Barras, limites, Dividir por linhas e regex (v3.0.5.245–249) {#21-limites-regex}

| Entrada | Comportamento com Zero Scan |
|---|---|
| Localizar, Filtro e Marcadores | Abrem compactos. A alça da base muda a altura. **Fechar** fica ao lado de **Limpar**. |
| `mru_search_cmd.ini` | Comandos glob/grep recentes. Um pedido vazio não dispara varredura. |
| Dividir por linhas | A prévia mostra De/Até e uma amostra. Gravar percorre o arquivo e escreve outro; o intervalo não vira lista na memória. Sem índice denso, a localização da linha continua a varredura do arquivo. |
| Opções → limites | Descaracterizar 1000 (seleção ou intervalo; o arquivo inteiro não usa esse teto), mesclar 1000, traduzir 40, área de transferência 500, exportar 100000, inserir 2000, arquivos 100, partes 1000. Vazio ou inválido volta ao padrão. A roda do mouse rola a página. |
| Filtro e editor de linha | Exemplos de regex na própria tela. **Perguntar à IA** propõe um padrão e não o executa. |
| Combo de idiomas | Idiomas recentes primeiro (`LanguageMRU`). A lista fecha antes de carregar o idioma. |

Estes tetos limitam o que entra em memória numa ação da interface. Não mudam a política de abertura Instant Open / Zero Scan nem o teto de **16.777.216** caracteres decodificados de uma linha no glob/grep.

---

## 22. Direita para a esquerda e Partes iguais na barra (v3.0.5.250–254) {#22-bidi-partes}

| Entrada | Comportamento com Zero Scan |
|---|---|
| Árabe ou hebraico | Espelha formulários, diálogos e controles. O texto do arquivo e de cada célula continua da esquerda para a direita. A ordem das colunas da lista é só visual: o número da linha fica à direita. Não muda índice, varredura nem Instant Open. |
| Lista de idiomas | Bandeira ao lado do nome. O menu alarga para o nome não ficar cortado. |
| **Ctrl+Shift+P** / botão **Partes iguais** | Abre a aba Dividir arquivo em partes iguais. O botão fica na barra, logo depois de Mesclar arquivos. A divisão em partes iguais continua a percorrer o arquivo; não monta o arquivo inteiro como lista. |

---

## 23. Contagem exata, IA, arquivos gigantes e receitas (v3.0.5.281–290) {#23-gigantes-receitas}

| Entrada | Comportamento com Zero Scan |
|---|---|
| Abertura instantânea | Conta as linhas exatas em segundo plano e mostra o percentual. O arquivo fica somente leitura até terminar. |
| **Ctrl+Alt+B** | Desenvolvedor IA: gera fonte e valida a sintaxe, sem executar o código. Funciona também sem arquivo aberto. |
| **Ctrl+Alt+E** → **Receitas...** | Guarda e reabre macros Python, com parâmetros `# @param`. Sem índice válido, a prévia usa as primeiras linhas; com índice, usa início, meio e fim. A execução completa lê o arquivo uma vez, do início ao fim, e grava em um arquivo novo. |
| **Ctrl+Alt+G** / **Ctrl+Alt+U** | Histórico das execuções. Contagens de log e de dados pessoais em streaming, sem limite de tempo; repetidas, não releem o arquivo que não mudou. **Pausar prazo** no agente; **Retomar** e **Comparar pastas** no diagnóstico. |
| **F7** / **F8** em Comparar | Diferença anterior / próxima na faixa atual. |
| Exportar, mesclar após a linha N | Usam o índice só se ele descreve o arquivo atual. Sem índice válido, exportar lê desde o início; mesclar pede F5. |
| **FastMerge** (diff de dois arquivos) | Compara e mescla sem índice e sem carregar os arquivos inteiros; vale para qualquer tamanho. |

Ajuda F1: **`FF_HELP.RecentFeaturesBlock11`** e **`Block12`** (30 idiomas).

---

## 12. Assistente IA (v3.0) — atalhos com foco no painel {#12-assistente-ia-v30-atalhos}

Com o painel **IA → Assistente FastFile** aberto e o foco no memo do assistente, os atalhos do painel **Read** são reencaminhados para acções do ficheiro (não undo de texto do memo):

| Atalho | Acção (resumo) |
|--------|----------------|
| **Ctrl+H** | Substituir / Replace All |
| **Ctrl+L** | Filtro de linhas — **FilterBar** dockada (combo MRU, Aplicar/Continuar/Limpar/Ocultar; ver §17) |
| **Ctrl+Shift+L** | Exportar linhas filtradas |
| **Ctrl+F** | Localizar |
| **Ctrl+Z / Ctrl+Y** | Desfazer / refazer **edição do ficheiro** |
| **Ctrl+C / Ctrl+V** | Copiar selecção ou colar linhas no ficheiro |
| **Ctrl+Shift+Q** | Extrair parte do ficheiro |
| **Ctrl+Shift+F/K/P/M/J/H** | Outras acções whitelist (ver F1) |

Comandos em linguagem natural (ex.: «filtrar X e exportar para txt», «apagar última linha», «abrir o terceiro arquivo da lista» → ficheiro na posição N em **Arquivos recentes**; «quantas linhas contêm X» → **`count_matching_lines`**) podem executar localmente sem rede quando o padrão é reconhecido. Ver **`DOC_ASSISTENTE_IA_CHECKLIST_TESTES.md`** e F1 **`FF_HELP.AssistantBlock`**.

**Menu IA (não Zero Scan):** **Chat com IA** (**Ctrl+Shift+A**), **Chat Avançado com IA** (**Ctrl+Alt+R**) — requer ficheiro aberto na aba Read (caminho efectivo mesmo com `[READ ONLY]` na barra).

---

## 13. Painel Read — bloco em coluna, autofill e workspace vazio (v3.0.2+) {#13-painel-read-bloco-autofill-idle}

Funcionalidades **independentes do Zero Scan** (modo indexado e ZS ON):

| Gesto / atalho | Comportamento |
|----------------|---------------|
| **Ctrl/Alt + arrastar** na coluna **Conteúdo** (col. 2) | Seleção vertical em **bloco**; a largura segue o arrasto; **Ctrl+C** copia o bloco |
| **F11** com bloco activo | Estende a seleção até à borda direita do conteúdo |
| **F11** sem bloco | Alterna ecrã completo |
| **Arrastar para baixo** na coluna **Linha #** (sem Ctrl/Alt) | **Autofill** de linhas em branco (pré-visualização ao vivo) |
| Lista com **checkboxes** | Mesmas regras Ctrl/Alt na área de texto |

**Regressão corrigida em v3.0.2.2:** soltar o rato **não** estende mais o bloco até ao fim da linha — só **F11** faz essa extensão.

**Workspace vazio:** sem abas de documento visíveis, o centro mostra gradiente azul, logo FastFile, watermark grande e textos (título, subtítulo, copyright). Posição fixa ao abrir/fechar o assistente IA. Detalhe técnico: **`DOC_IDLE_LOGO_WORKSPACE.md`**. Ajuda F1: **`FF_HELP.ReadPanelBlock`**, **`FF_HELP.IdleWorkspaceBlock`**.

---

## 14. Win64, indexação SWAR e log de tempo (v3.0.3+) {#14-win64-indexacao-log}

Funcionalidades do **host Win64** e da **leitura indexada (F5)** — aplicam-se em modo normal e Zero Scan OFF (não alteram atalhos ZS):

| Item | Comportamento |
|------|----------------|
| **Build Win64** | `Build\Win64\FastFile.exe` (Delphi 10.4.2); Win32 em `Build\Win32\` |
| **F5 / Ler** | Scan SWAR de LF (8 bytes; wide 32 bytes se CPU tem AVX2) — `uLineIndexScan.pas` |
| **Ficheiros > 2 GB** | Só `temp_ckpt.txt` esparso (sem `temp.txt` denso) — política existente |
| **Barra de progresso** | Actualização suave ~22 Hz durante indexação rápida |
| **Log de tempo** | Canto superior direito — histórico de operações com duração (`AppendOperationTimerLog`) |
| **Scan paralelo** | Desligado por defeito (regressão I/O em índice esparso); sequencial SWAR activo |

Ajuda F1: **`FF_HELP.Win64IndexBlock`** (14 idiomas). Ver **`CHANGELOG_IMPLEMENTACOES.md`** secção **3.0.3.x**.  
Detalhe do pipeline F5 (`TMMFReader` + `TBufferedTextWriter`): **[DOC_INDEXACAO_F5_MMF_WRITER.md](DOC_INDEXACAO_F5_MMF_WRITER.md)**.

---

## 15. Chat IA avançado (arquivo) em GB+, scroll dos chats e Ler (v3.0.4+) {#15-aichat-file-scroll-ler}

Funcionalidades da barra IA e do painel Read — aplicam-se em modo normal e Zero Scan (não alteram os atalhos ZS):

| Item | Comportamento |
|------|----------------|
| **Ctrl+Alt+R** | **Chat IA avançado (arquivo)** — perguntas sobre o ficheiro aberto; abre rápido mesmo em GB+ |
| **Ficheiros grandes** | `ConsumerRAG.py` usa **FastTextRAG** (busca lexical em streaming) por defeito; ex.: TXT de **3,6 GB** abre em segundos, sem embeddings antecipados |
| **Indexação semântica** | Opcional (`--semantic-index`); só quando quiser embeddings completos (lento em ficheiros grandes) |
| **Cancelar carga / Fechar** | Ocultam o painel na hora; plugin (`ConsumerRAG.exe`) parado em segundo plano (`TerminateProcess` + espera 750 ms); botões sempre clicáveis |
| **Roda do rato / Ctrl+roda** | Sobre um painel de chat IA (SQL, Avançado, Assistente, Script) rola aquele histórico, **não** a lista principal nem o zoom |
| **Ler (Ctrl+1 / barra)** | Com um ficheiro já aberto, abre o seletor de ficheiros e carrega de imediato o escolhido |
| **Comparar/Mesclar** | Pré-visualização e histórico de sessão com acentuação correta (UTF-8 / ANSI / UTF-16 auto; registro da sessão em UTF-8) |
| **Botão Sobre** | Rótulo curto «Sobre» (`titlebar.about`, 14 idiomas) |

Ajuda F1: **`FF_HELP.AIChatFileBlock`** (14 idiomas). Ver **`CHANGELOG_IMPLEMENTACOES.md`** secção **3.0.4.x**.

---

## 16. Assistente IA — compose, Limpar/Copiar e pasta fastfile_assistant (v3.0.5+) {#16-assistente-compose-305}

| Item | Detalhe |
|------|---------|
| **Ctrl+Alt+A** | Painel Assistente IA |
| **Compose** | Pedidos do tipo «gere um resumo em Word/PDF/DOCX», «gere uma classe em Java…» → ficheiro em **`fastfile_assistant\`** (ao lado do EXE; **não** usa `fastfile_temp`) |
| **Limpar / Copiar** | Botões na linha Enviar / Executar ação — limpam ou copiam a resposta do chat |
| **Trava** | Recusa vírus/malware/formatar disco/comandos do SO; não grava `.exe`/`.bat`/`.vbs`/… |
| **Deploy** | Compose/gateway no `FastFile.exe`; `ConsumerAI.exe` / `ConsumerRAG.exe` / `ScriptEngine.exe` / `CodeCheck.exe` continuam opcionais ao lado |
| **Validar fonte** | Após compose (extensões suportadas) ou via chat — ver **§18** e [`DOC_ASSISTENTE_IA_VALIDAR_FONTE.md`](DOC_ASSISTENTE_IA_VALIDAR_FONTE.md) |

Ajuda F1: **`FF_HELP.AssistantBlock`** (14 idiomas). Ver **`CHANGELOG_IMPLEMENTACOES.md`** secção **3.0.5.x** / **3.0.5.210**.

---

## 17. FilterBar, status bar e count_matching (v3.0.5.100+) {#17-filterbar-status-count}

UX do filtro e da barra de estado — aplicam-se em modo normal e Zero Scan (não alteram os atalhos ZS em si):

| Item | Comportamento |
|------|----------------|
| **Ctrl+L** | Abre **FilterBar** dockada: combo de padrão, **Aplicar** / **Continuar** / **Limpar** / **Ocultar**, faixa **peek** para reexibir, status de hits |
| **MRU** | Últimos **20** padrões no dropdown; persistidos em `ASkin.ini` secção **`[FilterRecentPatterns]`** |
| **Status bar** | Clique em **Mode** / **Wrap** / **Tail** / **Filter** / **Marks** / **View** para activar/desactivar |
| **count_matching_lines** | Pedido ao assistente do tipo «quantas linhas contêm X» — contagem **local** contains/parcial (AI-first; host Delphi, sem ConsumerAI) |
| **Mais ferramentas** | Galeria com fundo azul suave em gradiente; pesquisa e **ESC** polidos |

Ver **`CHANGELOG_IMPLEMENTACOES.md`** secção **3.0.5.100** (internos **.91–.101**).

---

## 18. Assistente IA — Validar fonte (v3.0.5.136+) {#18-assistente-validar-fonte}

Checagem de **sintaxe apenas** (não interpreta / não corre o programa).

| Linguagens | Extensões |
|------------|-----------|
| Python | `.py` → `ScriptEngine.exe --validate` |
| JavaScript | `.js` / `.mjs` / `.cjs` → `CodeCheck.exe` |
| JSX | `.jsx` → `CodeCheck.exe` |
| TypeScript | `.ts` → `CodeCheck.exe` |
| TSX / React | `.tsx` → `CodeCheck.exe` |

| Como pedir | Detalhe |
|------------|---------|
| Botão **Validar** | No banner do ficheiro gerado (só se a extensão for validável) |
| Chat | `validar o fonte`, `validar C:\...\x.py`, `carregar o fonte pra validar` (diálogo filtrado) |
| Lista | `quais linguagens valida?` → resposta com a tabela acima |
| Action id | `validate_source` |
| Gate | Extensão verificada **antes** de abrir companion; constante `VALIDATABLE_SOURCE_EXTS` |

Documento completo (fluxo, i18n, deploy, QA): [`DOC_ASSISTENTE_IA_VALIDAR_FONTE.md`](DOC_ASSISTENTE_IA_VALIDAR_FONTE.md).

---

## 19. Ocorrências, marcadores, editor de linha e histórico de sessão (v3.0.5.211+) {#19-novidades-3-0-5-225}

Aplicam-se em modo normal; em Zero Scan valem as regras de §4 para Ctrl+F / F3 (a barra só lista ocorrências já encontradas).

### 19.1 Janela principal

| Atalho / acção | Comportamento |
|----------------|---------------|
| **Ctrl+F** | Após a pesquisa, abre a **barra de ocorrências** dockada: Anterior/Seguinte, lista paginada e clicável, **Carregar mais** (próxima página lida do disco) |
| **F3** / **Shift+F3** | Próxima / anterior ocorrência (também pelos botões da barra) |
| **Ctrl+B** | Marca/desmarca a linha e mostra a **barra de marcadores**: clique salta, Anterior/Seguinte, remover um, limpar todos, Exportar/Copiar, ocultar/flutuar |
| **Arrastar aba** | Reordena as abas abertas; a ordem é gravada no INI |
| **Opções** | Tamanhos dos MRU, atraso/limites da dica de linha, tamanho do trecho do histórico (`[UserPrefs]`; vazio = padrão) |

### 19.2 Editor de linha (inserir / duplicar / editar — Ctrl+Shift+I / U / E)

| Atalho | Acção |
|--------|-------|
| **Ctrl+F** / **Ctrl+H** | Procurar / Procurar e substituir no texto da linha |
| **F3** | Próxima ocorrência |
| **F4** / **Shift+F4** | Substituir / Substituir todos (substituição vazia pede confirmação) |
| **Alt+↑** / **Alt+↓** | Trazer o conteúdo da linha anterior / seguinte (inserir abre em branco) |
| **Ctrl+Z** / **Ctrl+Y** | Desfazer / Refazer |
| **Ctrl+Shift+Del** | Limpar o texto |
| **Ctrl+Shift+A** | Perguntar à IA sobre a linha |
| **Ctrl+A** / **Ctrl+C** / **Ctrl+V** | Selecionar tudo / Copiar / Colar |
| **Ctrl+Enter** / **Esc** | Confirmar / Cancelar |

### 19.3 Histórico de sessão (Ctrl+Shift+H)

| Acção | Comportamento |
|-------|---------------|
| **Checkboxes** | Em **Eventos da sessão** e **Linhas alteradas**; linha 0 = **Selecionar todos** (estado parcial); excluir 1..N |
| **Ordenar ▾** | Por linha (↑/↓) ou por data (mais recente / mais antiga) |
| **De / Até** | Filtro por período (datepicker AlphaSkins); padrão = 1.º dia do mês até hoje; **Esc** limpa o campo; «Até» preenche-se sozinho; no diário activa «Mostrar todo o histórico» |
| **Exportar** | TXT / CSV dos itens marcados; exportar por legenda (Inseridas / Excluídas / Editadas / Desfazer) |
| **Perguntar à IA** | Envia os itens marcados ao Assistente |
| **Ctrl+roda do rato** | Rola a lista do histórico |
| **Duplo clique no título** | Oculta / mostra a lista; painéis dockáveis por arraste |

### 19.4 FastMerge: comparar e mesclar dois arquivos (Ctrl+Alt+H)

| Tecla / acção | Comportamento |
|---------------|---------------|
| **F7** / **F8** | Diferença anterior / seguinte |
| **Alt+←** / **Alt+→** | Copiar a diferença para a esquerda / direita (só marca) |
| **Ctrl+S** | Salvar os lados alterados, em uma passada cancelável |
| **Enter** / **duplo clique** | Editar a linha no próprio painel: **Enter** confirma, **Esc** cancela, **↑ ↓** confirma e edita a linha seguinte |
| **Clicar em uma marca do mapa** | Ir exatamente àquela diferença |
| **Arrastar o mapa à esquerda** | Rolar a tela, como a barra de rolagem; o cursor fica onde está |
| **Digitar no campo do arquivo** | Sugere o caminho completo: **↓ ↑** escolhem, **Enter** compara (em uma pasta, entra nela), **Esc** fecha a lista |
| **Clique na legenda** | Próxima diferença daquele tipo |
| **Ferramentas ▾** | Comparar por chave, regras, mesclar por regra, três vias, aplicar patch, exportar só as diferenças, resumo com IA |
| **Limpar** | Recomeçar com a tela vazia; nada muda no disco |
| **Ctrl+Z** / **Ctrl+Y** | Desfazer / refazer as decisões e, depois delas, a última gravação (com pergunta) |
| **Log ▾** | Operações da sessão; gravar em arquivo é opcional |
| **Esc** | Cancelar o que estiver em andamento; parado, fechar a aba (com alterações por salvar, pede confirmação) |

### 19.4.1 Barra principal: organizar os botões

| Tecla / acção | Comportamento |
|---------------|---------------|
| **Arrastar um botão** | Muda o botão de lugar; o traço azul mostra o destino e **Esc** cancela |
| **Botão direito em um botão** | Mover, ocultar, mostrar ou ocultar botões, travar, restaurar o padrão |
| **Opções → Barra principal** | Marcar os botões visíveis, travar, restaurar o padrão |

Os atalhos continuam a funcionar com o botão oculto.

### 19.5 Histórico de sessão → detalhe do evento (v3.0.5.228)

| Tecla / acção | Comportamento |
|---------------|---------------|
| **Duplo clique** / **Enter** num evento | Abre o detalhe: linhas completas antes / depois, comparação campo a campo, resumo |
| **F3** / **Shift+F3** | Alteração seguinte / anterior |
| **Copiar / Exportar** | Um, os seleccionados ou todos os eventos (TXT / CSV / JSON) |

### 19.6 Anonimizar dados (v3.0.5.227)

| Tecla / acção | Comportamento |
|---------------|---------------|
| **Ctrl+Alt+D** | Anonimizar as linhas seleccionadas (também no clique direito da lista) |
| **Ferramentas → Anonimizar** | Linhas seleccionadas ou o ficheiro inteiro; pré-visualização antes de aplicar; desfazer / refazer |
| Clique direito no histórico | «Remover anonimização do histórico» (linha N ou todas) |

### 19.7 Agente de IA sobre ficheiros (v3.0.5.229–232)

| Tecla / acção | Comportamento |
|---------------|---------------|
| **Ctrl+Alt+G** | Abre o agente (também na barra de ferramentas e no menu Ferramentas) |
| **Aceitar / Rejeitar / Aceitar todas** | Decidir as edições propostas dentro do prazo (20 s por omissão; 5..600 s em Opções → Preferências); ao expirar, as propostas são descartadas |
| Botões sem itens | Desactivados até haver conteúdo (propostas, prompt, fontes, resposta) |
| **Duplo clique** na pré-visualização | Zoom do antes / depois |
| **Último ficheiro gerado** | Reabre o último ficheiro criado (menu + barra da Resposta) |

Ajuda F1: **`FF_HELP.RecentFeaturesBlock2`** (v3.0.5.226–232) + **`FF_HELP.RecentFeaturesBlock`** (14 idiomas). Ver **`CHANGELOG_IMPLEMENTACOES.md`** secções **3.0.5.211–232**.

### 19.8 Edição rápida, Extrair, índice paralelo (v3.0.5.233–235)

| Tecla / acção | Comportamento |
|---------------|---------------|
| Inserir / substituir / apagar (ficheiros ≥ 32 MB) | Usa o índice de linhas: no lugar, deslocar o sufixo ou reescrever. Diário `.ffj` repõe o ficheiro se a aplicação parar a meio |
| Antes de gravar linhas seleccionadas | Lista antes / depois só das linhas que mudam |
| Editor de linha → **Extrair** | Dígitos, e-mails, datas, colunas, CPF/CNPJ ou regex própria; prévia; pedir padrão à IA |
| Macro Python | Amostra curta (ok / ignorada / erro) antes da saída completa |
| F5 / abertura no Win64 (≥ 128 MB) | Índice de linhas em paralelo, memória limitada a mapas de bloco. Ver `DOC_TREADFILETHREAD_EXECUTE.md` |

### 19.9 Código-fonte, agente e Diagnóstico IA (v3.0.5.236–239)

| Tecla / acção | Comportamento |
|---------------|---------------|
| **Código-fonte com IA** | JSON / HTML / SQL no FastFile; Java / Go / C# com o compilador deste PC. O código não é executado |
| **Ctrl+Alt+G** (agente) | Além de 19.7: perfil de cada ficheiro; o pedido indica quais ficheiros (nome, posição, tipo, 14 idiomas); macro Python por linha após Aceitar, sem alterar o original |
| **O que posso fazer?** | Assistente, Agente IA e Diagnóstico IA. F1 nessas abas abre a lista. **Usar exemplo** / **Perguntar à IA** |
| **Ctrl+Alt+U** | Diagnóstico IA (barra e menu Ferramentas): somente leitura. Especialistas de inventário, estrutura, conteúdo, SQL, privacidade e ações. Edições no Agente IA |
| **Ctrl+Alt+E** | Painel de macro Python |

Ajuda F1: **`FF_HELP.RecentFeaturesBlock3`** (v3.0.5.233–239, 14 idiomas).

---

## 0. Regressão — modo indexado normal (não Zero Scan)

Toda a lógica nova está atrás de **`UsesProportionalZeroScanScroll`**  
(=`FZeroScanMode` **e** `HasLineSearchIndex = false`).

| Com `temp.txt` / `temp_ckpt` após F5 normal | Comportamento |
|---------------------------------------------|---------------|
| `UsesProportionalZeroScanScroll` | **false** |
| Shift+End, Ctrl+G | Caminho **antigo** (`gotoLine` / scroll indexado) |
| `GotoPhysicalLine1Based` / `DiscoverZeroScan…` | Saem logo ou delegam para `gotoLine` |
| `TryStartAutoIndexForSearch` | Retorna **false** (continua busca; não bloqueia) |

**Teste mínimo:** secção **B** do [checklist](DOC_ZERO_SCAN_CHECKLIST_TESTES.md) (Force Zero Scan OFF, ~80 MB, F5).

---

## 1. Quando o Zero Scan está ON {#1-quando-o-zero-scan-esta-on}

| Condição | Efeito na abertura |
|----------|-------------------|
| **View → Force Zero Scan Mode** marcado | Próxima abertura **instantânea** (sem `TReadFileThread` na abertura) |
| Ficheiro **> limite GB** (`MaxGbFileIndexed` no INI; padrao **50 GB**) | Instantâneo automático (política *Auto*) |
| Ficheiro **≤ limite GB** | Indexado (`temp.txt` / ckpt) em política *Auto* |
| **View → Open: always build line index** (`fopAlwaysIndex`) | Sempre indexa (ignora tamanho) |
| **Options → Open: always instant** (`fopAlwaysInstant`) | Sempre instantâneo |
| **F5** com Force Zero Scan ON | Reabre **instantâneo** (não indexa de novo) |

**Runtime:** `FZeroScanMode` activo e, inicialmente, **`HasLineSearchIndex = False`** (sem `temp.txt` / `temp_ckpt.txt` abertos) → scroll **proporcional** (`UsesProportionalZeroScanScroll`).

**Importante:** depois de **indexar sob demanda** (YES no diálogo) ou se existirem `temp.txt` / `temp_ckpt.txt` de sessão anterior, muitas funções passam a comportar-se como no **modo indexado** (ZS-2 / ZS-3), mesmo com Force Zero Scan ainda marcado no menu.

---

## 2. Legenda de estados {#2-legenda-de-estados}

| Símbolo | Significado |
|---------|-------------|
| **OK** | Funciona como no modo indexado (ou não depende do mapa de linhas) |
| **~** | Funciona com **limitações** (linha estimada, busca por bytes, scan lento) |
| **?** | Pode mostrar diálogo **indexar agora / continuar sem índice / cancelar** |
| **!** | Exige **`temp.txt` denso** (ou indexação completa) para comportamento pleno |
| **—** | **Inalterado** — operação em ficheiro ou UI que não usa índice denso na abertura |

*(Nas tabelas abaixo usam-se também ✅ ⚡ 📋 ⚠️ ➖ como na versão impressa.)*

---

## 3. Níveis ZS-0 a ZS-3 {#3-niveis-zs-0-a-zs-3}

| Nível | Ficheiros em disco (típico) | Scroll / linhas | Find / F3 | Filtro Ctrl+L | Ir para linha Ctrl+G |
|-------|----------------------------|-----------------|-----------|---------------|----------------------|
| **ZS-0** | Só ficheiro fonte | Proporcional; `totalLines` estimado (amostra 4 MB início+fim) | ? → **NO** = bytes + linha ~ na barra | **Stream** (`TFilterStreamThread`) | ~ estimativa + aviso na barra |
| **ZS-1** | + `temp_filter_hits.bin` | Idem ZS-0 na lista filtrada | Idem | Lista só hits | Idem |
| **ZS-2** | + `temp_ckpt.txt` (+ opcional `temp_blk.idx`) | Mais fiável; Find com hint 64 MB | Exacto após ckpt | Stream ou clássico se denso | ~ ou exacto conforme ckpt |
| **ZS-3** | + `temp.txt` denso | **Exacto** (`UsesProportionalZeroScanScroll = False`) | Motor clássico | `TFilterThread` (índice) | OK exacto |

---

## 4. Atalhos gerais (menu / edição / navegação) {#4-atalhos-gerais}

Alinhado à ajuda **F1** do FastFile. Coluna **ZS-0** = Zero Scan instantâneo **sem** índice. Coluna **Após índice** = após YES no diálogo ou `temp.txt`/`temp_ckpt` presentes.

### 4.1 Ficheiro, visualização e ajuda

| Atalho | Descrição (F1) | ZS-0 (sem índice) | Após índice (ZS-2/3) |
|--------|----------------|-------------------|----------------------|
| **Alt+letra** | Menu barra | — | — |
| **Ctrl+P** | Menu Opções | — | — |
| **Ctrl+O** | Abrir ficheiro | ~ instantâneo se Force ZS / &gt;40 GB / política instant | OK indexa (padrão *Auto*) se ≤40 GB |
| **Ctrl+R** | Ficheiros recentes | — | — |
| **Ctrl+Alt+R** | Sessão só leitura (Read) | — bloqueia gravações na aba Read | — |
| **Ctrl+W** | Word Wrap | — | — |
| **Encoding combo** | UTF-8 / ANSI / UTF-16 | — decode na ListView | — |
| **F1** | Ajuda | OK secção **ZERO SCAN / INSTANT OPEN** | — |

### 4.2 Pesquisa e navegação

| Atalho | Descrição (F1) | ZS-0 (sem índice) | Após índice |
|--------|----------------|-------------------|-------------|
| **Ctrl+F** | Procurar texto | ? **YES** = `BeginOnDemandLineIndex` · **NO** = `StartFindFromPos` por **bytes** · **CANCEL** = aborta | OK find clássico por linha |
| **Ctrl+H** | Procurar e substituir | ? mesmo diálogo no início; Replace **uma** linha usa contagem física até ao byte | OK |
| **F3** | Próxima ocorrência | ~ continua busca por bytes; status com byte + linha **~estimada** | OK |
| **Shift+F3** | Ocorrência anterior | ~ idem | OK |
| **Ctrl+G** | Ir para linha | OK linha **física** (scan); byte na barra | OK linha exacta |
| **Ctrl+Shift+G** | Ir para offset byte (1-based; `$` hex) | OK **`ScrollToFileBytePos`** — recomendado em ZS-0 | OK |
| **Esc** | Cancelar Find; senão limpar filtro/seleção | OK cancela thread de busca | OK |

### 4.3 Edição, clipboard, filtro

| Atalho | Descrição (F1) | ZS-0 (sem índice) | Após índice |
|--------|----------------|-------------------|-------------|
| **Ctrl+Z** | Undo | OK após edições na sessão | OK |
| **Ctrl+Y** | Redo | OK | OK |
| **Ctrl+C** / **Ctrl+Insert** | Copiar seleção | OK conteúdo da viewport | OK |
| **Ctrl+V** / **Shift+Insert** | Colar linhas no ficheiro | ? **`TryStartAutoIndexForMutation`**: YES / NO / CANCEL | OK |
| **Ctrl+L** | Filtro / Grep — **FilterBar** dockada (combo, Aplicar/Continuar/Limpar/Ocultar, peek, MRU 20) | ? pode pedir indexação; senão **`StartFilterStream`** → `temp_filter_hits.bin` | OK `StartFilter` clássico se `FIndexFileStream` |
| **Ctrl+Shift+L** | Exportar tail ou resultados filtrados | OK | OK |

> **Nota F1:** a ajuda diz *"View over index"* para o filtro; com Zero Scan puro o motor é **stream no ficheiro**, não bitmap por linha do `temp.txt`.

### 4.4 Bookmarks e extremos

| Atalho | Descrição (F1) | ZS-0 (sem índice) | Após índice / `temp_blk.idx` |
|--------|----------------|-------------------|------------------------------|
| **Ctrl+B** | Toggle bookmark | ~ linha da ListView; E4: **`FBookmarkBytes`** | OK |
| **F2** / **Shift+F2** | Próximo / anterior bookmark | ~ | OK |
| **Ctrl+Shift+B** | Limpar bookmarks | OK | OK |
| **Shift+Home** / **Shift+End** | Topo / fim do ficheiro | **Shift+End:** regressão na lista proporcional + contagem LF (≤256 MB sync; **>256 MB** thread com progresso) → `GotoPhysicalLine1Based` | OK |

### 4.5 Tail / Follow

| Atalho | Descrição (F1) | ZS-0 (sem índice) | Após índice |
|--------|----------------|-------------------|-------------|
| **Ctrl+T** | Tail / Follow | OK activa follow | OK |
| **Ctrl+Shift+T** | Pausar / retomar Tail | OK | OK |
| **Tail (timer)** | Novas linhas no fim | OK **E5:** sem `temp.txt`, conta `#10` no **delta**; pode append em `temp_ckpt.txt` | OK |

### 4.6 Modo Select (checklist)

| Atalho | Descrição (F1) | ZS-0 (sem índice) | Após índice |
|--------|----------------|-------------------|-------------|
| **Ctrl+Shift+S** | Select (checkboxes) | OK abre checklist | OK |
| Atalhos com foco na checklist | Mesmos atalhos Read | ~ delete em lote pode pedir índice | ! segmentado se `temp.txt` denso |

---

## 5. Painel Read e barra de ferramentas {#5-painel-read}

| Atalho | Descrição (F1) | Com Zero Scan ON |
|--------|----------------|------------------|
| **Ctrl+1** | Aba Read | — |
| **F5** | Read / carregar | ~ instantâneo se Force ZS / &gt;40 GB; senão indexação normal |
| **Ctrl+Shift+X** | Clear | — |
| **Ctrl+Shift+F** | Find in Files | — |
| **Ctrl+Shift+K** | Split Files | — |
| **Ctrl+Alt+P** | Split por padrão/regex | — |
| **Ctrl+Shift+M** | Merge linhas | — |
| **Ctrl+Shift+J** | Merge ficheiros | — |
| **Ctrl+Alt+F** | Converter codificação e final de linha de vários arquivos ou de uma pasta | Menu **Editar** |
| **Ctrl+Alt+H** | FastMerge: comparar e mesclar dois arquivos | Ver §19.4 |
| **Ctrl+Shift+H** | Histórico de sessão | Ver §19.3 |
| **Ctrl+Shift+P** | Partes iguais (LF-safe); botão na barra logo após Mesclar arquivos (v3.0.5.254) | — |
| **Ctrl+Shift+Q** | Extrair partes do arquivo (LF-safe) | — |
| **Ctrl+Shift+S** | Select | Ver §4.6 |
| **Ctrl+Num+** / **Ctrl+Num-** | Zoom fonte ListView | — |
| **Ctrl + roda** | Zoom fonte (ListView) | — |
| **Ctrl+Shift+I/U/E/D** | Inserir / duplicar / editar / apagar linha | ? `TryStartAutoIndexForMutation` |
| **Ctrl+Shift+O** | Export | — |
| **Ctrl+Shift+W** | Close (Return visível) | — |
| **Ctrl+Shift+A** | Chat com IA | — |
| **Ctrl+Alt+R** (toolbar) | Chat Avançado com IA | — *(não confundir com read-only)* |
| **Ctrl/Alt + arrastar** (col. conteúdo) | Seleção vertical em bloco | **OK** — largura do arrasto mantida no MouseUp (v3.0.2+) |
| **F11** (com bloco activo) | Estender bloco à largura total | **OK** — só quando F11 premido (não no soltar rato) |
| **F11** (sem bloco) | Ecrã completo | — |
| **Arrastar col. Linha #** (sem Ctrl/Alt) | Autofill linhas em branco | **OK** — pré-visualização; CSV = só delimitadores |
| **Duplo-clique** | Editar linha seleccionada | ? `editFile` |
| **Drag & Drop** | Abrir ficheiro | ~ mesma política que Ctrl+O / F5 |

---

## 6. Diálogos YES / NO / CANCEL {#6-dialogos-yes-no-cancel}

| Botão | Acção |
|-------|--------|
| **YES** | `BeginOnDemandLineIndex` — passagem completa no disco; cria `temp_ckpt.txt` e, conforme tamanho, `temp.txt` / `temp_blk.idx` |
| **NO** | Continua **sem** índice: busca por bytes, filtro stream, edição com contagem física lenta, etc. |
| **CANCEL** | Aborta a operação (Find, filtro, mutação) |

**Busca:** `TryStartAutoIndexForSearch` — **Ctrl+F**, **Ctrl+H**, **Ctrl+L**, **F3**.  
**Mutação:** `TryStartAutoIndexForMutation` — colar, inserir/duplicar/editar/apagar linha, duplo-clique.

---

## 7. Ficheiros temporários por atalho {#7-ficheiros-temporarios}

| Ficheiro | Criado por (típico) |
|----------|---------------------|
| `temp_ckpt.txt` | YES no diálogo; Tail E5; indexação sob demanda |
| `temp.txt` | Indexação sob demanda ou F5 sem Force ZS |
| `temp_blk.idx` | Indexação ZS sob demanda (E1, blocos 64 MB) |
| `temp_filter_hits.bin` | **Ctrl+L** em scroll proporcional (E2) |

Pasta: junto ao executável (`ExtractFilePath(ParamStr(0))`).

---

## 8. Limitações residuais (após v2.1.7.21+)

| Funcionalidade | Estado com Zero Scan ON (sem `temp.txt` denso) |
|----------------|------------------------------------------------|
| **Ctrl+G** | **OK** — salto por linha física (`GotoPhysicalLine1Based`, scan no ficheiro) |
| **Scroll / ListView** | **~** — roda/barra proporcionais até descobrir N; **Shift+End** conta linhas (≤256 MB) ou sonda binária na lista |
| **Delete em lote** | **OK** via MMF (`BatchDeleteLinesByMMF`); diálogo opcional para indexar; segmentado só com `temp.txt` |
| **Replace All** | **OK** streaming sem índice, em qualquer tamanho (uma passagem só desde a 3.0.5.330) |
| **Ajuda F1** | **OK** — secção ZERO SCAN / INSTANT OPEN |
| **Paridade 100%** | Indexar (YES) ou `temp.txt` denso — filtro clássico + segmentado pesado |

Detalhe: [DOC_ZERO_SCAN_IMPACTOS_E_SEGMENTADO.md](DOC_ZERO_SCAN_IMPACTOS_E_SEGMENTADO.md) §§3–9.

---

## 9. Roteiro de testes — Zero Scan ON {#9-roteiro-testes}

Checklist marcável completa: [DOC_ZERO_SCAN_CHECKLIST_TESTES.md](DOC_ZERO_SCAN_CHECKLIST_TESTES.md).

### 9.1 Preparação (qualquer tamanho)

| # | Passo | OK |
|---|--------|-----|
| P1 | Compilar a versão actual do FastFile. | ☐ |
| P2 | Opcional: apagar junto ao `.exe` — `temp.txt`, `temp_ckpt.txt`, `temp_blk.idx`, `temp_filter_hits.bin`. | ☐ |
| P3 | **View → Force Zero Scan Mode** — opcional (ficheiros ≥40 GB abrem instantâneo em política *Auto*). | ☐ |
| P4 | **F5** ou arrastar o ficheiro de teste. | ☐ |
| P5 | Abertura rápida; sem barra longa de indexação na abertura. | ☐ |
| P6 | Sem `temp.txt` logo após abrir (ZS-0 puro). | ☐ |

### 9.2 Ordem sugerida (~80 MB ou médio)

| # | Atalho | O que verificar | OK |
|---|--------|-----------------|-----|
| T1 | Scroll / roda | Linhas aproximadas na ListView | ☐ |
| T2 | **Shift+Home** | Topo da lista | ☐ |
| T3 | **Shift+End** | Fim real; barra pode actualizar `totalLines` | ☐ |
| T4 | **Ctrl+Shift+G** | Byte `1` ou `$` + hex — salto exacto | ☐ |
| T5 | **Ctrl+G** | Ex.: linha `1000` — linha física + byte na barra | ☐ |
| T6 | **Ctrl+F** → **NO** | Busca por bytes | ☐ |
| T7 | **F3** / **Shift+F3** | Próxima / anterior; status `byte … (~line …)` | ☐ |
| T8 | **Ctrl+L** | Filtro stream ou diálogo indexar | ☐ |
| T9 | **Esc** | Limpar filtro / cancelar Find | ☐ |
| T10 | **Ctrl+H** | Diálogo abre; Replace All sem índice prévio | ☐ |
| T11 | **Ctrl+F** → **YES** | Indexação sob demanda; depois F3 exacto | ☐ |
| T12 | **F1** | Secção ZERO SCAN no fim da ajuda | ☐ |

**Edição / delete:** usar **cópia** do ficheiro — **Ctrl+Shift+E**, **Ctrl+Z**, **Ctrl+Shift+S** + delete (poucas linhas).

---

## 10. Roteiro titã (ex.: 20 GB) {#10-roteiro-titan-20gb}

Ficheiros acima do limite GB (View → **Open: indexed file size limit**; padrão **50 GB**) entram em **abertura rápida**. O ficheiro de teste ~19 GB indexa por defeito. Se a indexação falhar, o programa pode oferecer abertura rápida e memorizar o ficheiro (menu **Open: build line index for this file** força nova indexação).

### 10.1 Abertura

| Esperado | OK |
|----------|-----|
| Abertura em segundos (não minutos de indexação) | ☐ |
| Mensagem / timer: “Instant Open (Zero Scan)” ou equivalente | ☐ |
| `UsesProportionalZeroScanScroll` activo (sem `temp.txt` / `temp_ckpt` no início) | ☐ |

### 10.2 Navegação (prioridade alta)

| Atalho | O que testar | Resultado esperado | OK |
|--------|----------------|-------------------|-----|
| Scroll / roda | Mover na lista | Linhas **aproximadas** | ☐ |
| **Shift+Home** | Início | Topo | ☐ |
| **Shift+End** | Fim do ficheiro | **1.ª vez pode demorar** (descobre última linha: sonda binária na lista em titãs); vai ao fim físico; scroll pode “encolher” | ☐ |
| **Ctrl+Shift+G** | Byte `1` ou offset hex (`$…`) | Salto **exacto** por byte — **recomendado** em 20 GB | ☐ |
| **Ctrl+G** | Linha grande (ex. `100000`) | Scan até linha física; byte na barra de status | ☐ |

### 10.3 Pesquisa

| Atalho | O que testar | Resultado esperado | OK |
|--------|----------------|-------------------|-----|
| **Ctrl+F** | Termo que **existe** | Diálogo **YES / NO / CANCEL** | ☐ |
| **Ctrl+F** → **NO** | Continuar sem indexar | Progresso na barra; match move a lista | ☐ |
| **F3** / **Shift+F3** | Após Ctrl+F (NO) | Próxima / anterior por bytes | ☐ |
| **Ctrl+F** → **YES** | Indexar 20 GB inteiro | **Muito lento** — só se quiser testar indexação completa | ☐ |

### 10.4 Filtro e ajuda

| Atalho | O que testar | OK |
|--------|----------------|-----|
| **Ctrl+L** | Padrão com **poucos** hits; pode criar `temp_filter_hits.bin` | ☐ |
| **Esc** | Limpar filtro activo | ☐ |
| **F1** | Secção **ZERO SCAN / INSTANT OPEN** | ☐ |

### 10.5 Substituição e edição (só em **cópia** do ficheiro)

| Atalho | O que testar | Nota em 20 GB | OK |
|--------|----------------|---------------|-----|
| **Ctrl+H** | Abrir diálogo | Não exige índice ao abrir | ☐ |
| **Ctrl+H** → Find Next (**NO**) | Busca | | ☐ |
| **Ctrl+H** → Replace **uma** | Uma ocorrência | Pode pedir indexar | ☐ |
| **Ctrl+H** → Replace **All** | Termo **raro** | Streaming; pode levar muito tempo | ☐ |
| Duplo-clique / **Ctrl+Shift+E** | Editar uma linha | Diálogo YES/NO/CANCEL | ☐ |
| **Ctrl+Shift+Y** / menu da lista | Editar as linhas selecionadas (até o limite das Preferências) | Número de cada linha, prévia, uma só gravação e um único desfazer | ☐ |
| **Ctrl+Z** | Undo após editar | | ☐ |
| **Ctrl+Shift+S** + delete | **2–5 linhas** marcadas | **NO** no diálogo indexar; MMF — não testar milhares de linhas | ☐ |

### 10.6 Tail (opcional)

| Atalho | O que testar | OK |
|--------|----------------|-----|
| **Ctrl+T** | Activar follow | ☐ |
| **Ctrl+Shift+T** | Pausar / retomar | ☐ |
| Append externo ao fim do ficheiro | Novas linhas na lista | ☐ |

### 10.7 Barra Read (independentes do mapa de linhas)

| Atalho | Funcionalidade | OK |
|--------|----------------|-----|
| **Ctrl+Shift+F** | Find in Files | ☐ |
| **Ctrl+Shift+K** | Split Files | ☐ |
| **Ctrl+Shift+P** | Partes iguais (LF-safe) | ☐ |
| **Ctrl+Shift+Q** | Extrair partes do arquivo | ☐ |
| **Ctrl+Shift+O** | Export | ☐ |
| **F5** | Reabrir (continua instantâneo com Force ZS) | ☐ |

### 10.8 Evitar no primeiro teste de 20 GB

| Operação | Motivo |
|----------|--------|
| **Ctrl+F** → **YES** (indexar tudo) | Uma passagem completa no disco — horas possíveis |
| **Delete em lote** grande sem indexar | MMF em 20 GB — usar poucas linhas só |
| **Replace All** em termo muito frequente | Milhões de ocorrências — disco e tempo |

### 10.9 Registo de falhas (20 GB)

| # | Atalho / passo | Esperado | Obtido |
|---|----------------|----------|--------|
| 1 | | | |
| 2 | | | |
| 3 | | | |

---

## 11. Regressão modo normal {#11-regressao-modo-normal}

Garantir que o modo indexado **não** regrediu (ver também §0).

| # | Passo | OK |
|---|--------|-----|
| R1 | **Force Zero Scan OFF** | ☐ |
| R2 | F5 em ficheiro **~80 MB** | ☐ |
| R3 | `temp.txt` / `temp_ckpt.txt` criados | ☐ |
| R4 | **Shift+End** / **Ctrl+G** — caminho indexado (`gotoLine`), sem scan longo de titã | ☐ |
| R5 | **Ctrl+F** / **Ctrl+L** — sem diálogo Zero Scan | ☐ |

---

## Histórico

| Data | Nota |
|------|------|
| 2026-05-23 | Documento inicial. |
| 2026-05-25 | Alias `DOC_ZS_ATALHOS.md`; âncoras ASCII para preview Markdown. |
| 2026-05-26 | Ctrl+G físico, Replace All sem índice obrigatório, delete lote + diálogo, F1 Zero Scan. |
| 2026-05-26 | §9–11: roteiros de teste QA, roteiro titã 20 GB, regressão. |
| 2026-06-02 | **v3.0.2.0:** §13 bloco coluna/autofill; tabela §5 F11/Ctrl+Alt; workspace vazio. |
| 2026-06-28 | **v3.0.3.0:** §14 Win64 + indexação SWAR + log de tempo; F1 `FF_HELP.Win64IndexBlock`. |
| 2026-07-16 | **v3.0.4.0:** §15 Chat IA avançado (arquivo) em GB+, scroll dos chats, Ler abre seletor, acentuação comparar/mesclar; F1 `FF_HELP.AIChatFileBlock`. |
| 2026-08-29 | **v3.0.5.0:** §16 Assistente compose (docs/código), Limpar/Copiar, `fastfile_assistant\`, trava de segurança; F1 `FF_HELP.AssistantBlock`. |
| 2026-09-06 | **v3.0.5.100:** §17 FilterBar dockada (MRU 20, Aplicar/Continuar/Limpar/Ocultar), toggles na status bar, `count_matching_lines`; Ctrl+L actualizado em §4.3 / §12. |
| 2026-09-09 | **v3.0.5.136–137:** §18 Validar fonte (Python/JS/JSX/TS/TSX); chat carregar/validar; `DOC_ASSISTENTE_IA_VALIDAR_FONTE.md`; `CodeCheck.exe`. |
| 2026-09-16 | **v3.0.5.210:** 14 idiomas UI (JA + zh-CN/zh-TW); lazy-load i18n; Version History / F1 / docs sync. |
| 2026-10-22 | **v3.0.5.233–239:** §19.8 edição rápida + Extrair + índice paralelo Win64; §19.9 código-fonte, perfil/alvos/macro do agente, «O que posso fazer?», Diagnóstico IA (Ctrl+Alt+U); F1 `FF_HELP.RecentFeaturesBlock3`. |
| 2026-12-26 | **v3.0.5.281–290:** §23 contagem exata na abertura instantânea; Desenvolvedor IA (Ctrl+Alt+B); histórico das execuções de IA; SQL com join; índices conferidos e edição recuperável; varreduras paralelas; F7/F8 em Comparar; receitas de macro Python; F1 `FF_HELP.RecentFeaturesBlock11` (30 idiomas). |
| 2027-01-02 | **v3.0.5.333:** Arquivo → Pastas sincronizadas da nuvem; abrir um arquivo que está só na nuvem pergunta antes de baixar (também no Zero Scan); nenhum atalho mudou. |
| 2027-01-01 | **v3.0.5.332:** FastMerge e pedidos à IA mais rápidos; nenhum atalho mudou. |
| 2027-01-01 | **v3.0.5.331:** linhas repetidas e textos frequentes em arquivos de qualquer tamanho; nenhum atalho mudou. |
| 2027-01-01 | **v3.0.5.330:** correções em dividir e substituir tudo; nenhum atalho mudou. |
| 2027-01-01 | **v3.0.5.329:** mensagens traduzidas; nenhum atalho mudou. |
| 2027-01-01 | **v3.0.5.328:** **Esc** durante uma tarefa com "carregando" vale como Cancelar; as demais teclas e cliques esperam. **Ajuda > Ver log** e **Ver log...** no menu de contexto da aba. |
| 2027-01-01 | **v3.0.5.327:** entrega interna (scripts de teste); atalhos sem mudança. |
| 2027-01-01 | **v3.0.5.326:** entrega interna (teste do Ctrl+V nos campos de arquivo do FastMerge); atalhos sem mudança. |
| 2027-01-01 | **v3.0.5.325:** FastMerge: **Esc** enquanto o Windows procura sugestões de caminho desiste da procura, por mais que a rede demore; o seguinte fecha a aba. |
| 2027-01-01 | **v3.0.5.324:** FastMerge: **Esc** em até 1 segundo depois de digitar um caminho desiste da lista de sugestões; o seguinte fecha a aba. |
| 2027-01-01 | **v3.0.5.323:** lista de arquivos já comparados ao lado do programa; atalhos sem mudança. |
| 2027-01-01 | **v3.0.5.322:** histórico de edições e `.delta` ao lado do programa; atalhos sem mudança. |
| 2027-01-01 | **v3.0.5.321:** sessões salvas em `fastfile_sessions`, ao lado do programa; atalhos sem mudança. |
| 2027-01-01 | **v3.0.5.320:** `DiffMerge.ini` e `ToolTabs.ini` ao lado do programa; atalhos sem mudança. |
| 2027-01-01 | **v3.0.5.319:** entrega interna (testes do FastMerge); atalhos sem mudança. |
| 2027-01-01 | **v3.0.5.318:** FastMerge: desfazer uma gravação (**Ctrl+Z**) perto do começo ou do fim do arquivo devolve a tela à mesma posição; atalhos sem mudança. |
| 2027-01-01 | **v3.0.5.317:** o cartão dos botões mostra o atalho; "Dicas das linhas" passou para **Opções > Preferências**; atalhos sem mudança; F1 `FF_HELP.RecentFeaturesBlock22` (30 idiomas). |
| 2026-12-31 | **v3.0.5.316:** FastMerge: **Ctrl+C** copia em segundo plano, com **Cancelar**; atalhos sem mudança. |
| 2026-12-31 | **v3.0.5.315:** FastMerge: clicar em uma marca do mapa à esquerda vai exatamente àquela diferença. |
| 2026-12-31 | **v3.0.5.313–314:** FastMerge: arrastar o mapa à esquerda rola a tela; nos campos de arquivo, **↓ ↑** escolhem na lista, **Enter** compara e **Esc** fecha só a lista; F1 `FF_HELP.RecentFeaturesBlock21` (30 idiomas). |
| 2026-12-31 | **v3.0.5.312:** FastMerge: depois de **Ctrl+S** (e de desfazer ou refazer a gravação), o cursor continua na mesma diferença; atalhos sem mudança. |
| 2026-12-31 | **v3.0.5.311:** FastMerge: depois de abrir uma sessão, Espaço, F7 e F8 já valem nos painéis; atalhos sem mudança. |
| 2026-12-31 | **v3.0.5.310:** FastMerge: **Espaço** marca a diferença como revisada e vai para a próxima (de novo: desmarca); na janela de revisão, **Espaço** marca ou desmarca as alterações selecionadas; F7/F8 pulam as revisadas; setas ◄ ► entre os painéis, sessões `.ffmerge` e aviso de arquivo alterado no disco; F1 `FF_HELP.RecentFeaturesBlock20` (30 idiomas). |
| 2026-12-31 | **v3.0.5.306:** FastMerge com botões com texto e marca [Modificado]; atalhos sem mudança (primeira/última e copiar e avançar também nos menus **2 / 15 ▾** e **Copiar mais ▾**); F1 `FF_HELP.RecentFeaturesBlock19` (30 idiomas). |
| 2026-12-30 | **v3.0.5.305:** FastMerge abre sem nada selecionado; **Ctrl+D** limpa a seleção no FastMerge; F1 `FF_HELP.RecentFeaturesBlock18` (30 idiomas). |
| 2026-12-30 | **v3.0.5.304:** FastMerge (**Ctrl+Alt+H**) mostra as diferenças nos mesmos lugares que o WinMerge; atalhos sem mudança; F1 `FF_HELP.RecentFeaturesBlock17` (30 idiomas). |
| 2026-12-30 | **v3.0.5.303:** editar várias linhas (**Ctrl+Shift+Y** e menu da lista), em uma só passada também na abertura instantânea (Zero Scan); F1 `FF_HELP.RecentFeaturesBlock16` (30 idiomas). |
| 2026-12-30 | **v3.0.5.302:** janelas pequenas (800x600); o modo CSV separa as colunas também na abertura instantânea (Zero Scan); F1 `FF_HELP.RecentFeaturesBlock15` (30 idiomas). |
| 2026-12-30 | **v3.0.5.301:** converter codificação e final de linha de vários arquivos (**Ctrl+Alt+F**), com prévia e `.bak`; na abertura instantânea o arquivo aberto é recarregado após a conversão; janela de novo arquivo (**Ctrl+N**); F1 `FF_HELP.RecentFeaturesBlock14` (30 idiomas). |
| 2026-12-30 | **v3.0.5.292–300:** FastMerge (**Ctrl+Alt+H**); filtro na abertura instantânea; novo arquivo (**Ctrl+N**) com codificação e fim de linha de Opções; conversão em segundo plano com **Cancelar**, reaberta sem reindexar na abertura instantânea; linhas UTF-16/32 corretas sem índice; F1 `FF_HELP.RecentFeaturesBlock13` (30 idiomas). |
| 2026-12-27 | **v3.0.5.291:** diff de dois arquivos com mesclagem; F1 `FF_HELP.RecentFeaturesBlock12` (30 idiomas). |
| 2026-11-24 | **v3.0.5.275–280:** UTF-16 LE round-trip; ribbon ON suave; Recent Files com sessão; Fechar todas; seleção/marcadores suaves; zoom por aba; Shift+intervalo; F1 `FF_HELP.RecentFeaturesBlock10` (30 idiomas). |
| 2026-11-18 | **v3.0.5.270–274:** Search Dock em acordeão; Mais só com painéis; diálogos RTL clicáveis; navegação First/página após Último; F1 `FF_HELP.RecentFeaturesBlock9` (30 idiomas). |
| 2026-11-04 | **v3.0.5.269:** finlandês e vietnamita (30 idiomas). |
| 2026-11-02 | **v3.0.5.266–268:** guia de próximos passos mais baixo; ícone de Ler no campo do caminho (à esquerda do X), com o desenho da barra; F1 `FF_HELP.RecentFeaturesBlock8`. |
| 2026-11-01 | **v3.0.5.262–265:** 28 idiomas (tailandês, grego, norueguês, sueco, dinamarquês, islandês); botão à esquerda de Copiar reabre o guia; próximos passos conforme a atividade, com mais ações seguintes; F1 `FF_HELP.RecentFeaturesBlock7`. |
| 2026-10-31 | **v3.0.5.255–261:** 22 idiomas; split por blocos MMF; guia de próximos passos, reabertura em Preferências e inicialização sem cintilação; F1 `FF_HELP.RecentFeaturesBlock6`. |
| 2026-10-08 | **v3.0.5.226–232:** §19.5 detalhe do evento do histórico (Enter, F3/Shift+F3), §19.6 anonimizar (Ctrl+Alt+D), §19.7 agente de IA (Ctrl+Alt+G, prazo para aceitar, botões por conteúdo); F1 `FF_HELP.RecentFeaturesBlock2`. |
| 2026-09-27 | **v3.0.5.211–225:** §19 barra de ocorrências (Ctrl+F/F3), barra de marcadores (Ctrl+B), abas reordenáveis, Opções, atalhos do editor de linha, histórico de sessão (checkboxes, ordenar, filtro De/Até, exportar, Perguntar à IA), diff sincronizado; F1 `FF_HELP.RecentFeaturesBlock`. |

---

*Implementação: `MainUnit.pas` (`ApplyReadPanelKey` ~35422, `TryStartAutoIndexForSearch` ~29975).*
