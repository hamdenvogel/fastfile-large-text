# Evoluções pendentes: Agente IA e Diagnóstico IA

**Data:** 26 de dezembro de 2026
**Versão de referência:** FastFile Professional 3.0.5.290
**Natureza:** o que ficou de fora depois da implementação do histórico, mais a prioridade de arquivos gigantes. Não é especificação de build.
**Andamento:** atualizar este checklist a cada item concluído.

---

## Premissas/Focos principais do FastFile

1. Manter sempre o foco do produto de realizar o CRUD dos arquivos com qualquer tamanho (ex.: 50 GB, 200 GB etc.) com eficiência, rapidez e qualidade.
2. Tudo deverá ser traduzido para os 30 idiomas suportados pela aplicação, mantendo também a codificação dos caracteres correta para todos eles.

---

## Resumo

Em 23 de dezembro de 2026 entrou o pacote **histórico + recorte visível** nas abas Agente IA e Diagnóstico IA. O restante da lista de evolução dessas duas abas continua pendente.

**Andamento atual:** itens 1 a 6 concluídos. Em 24/12/2026 entraram na prioridade os itens de arquivos gigantes, antes do item 7; o G1 foi concluído no mesmo dia. O G2, o G3, o G4, o G5, o G6 e o G7 foram concluídos em 25/12/2026, e o G8, em 26/12/2026. O item 7, último deste ciclo, foi concluído no mesmo dia e depois reforçado (seção 7, "Reforço"). **Não há item pendente neste ciclo**; falta a conferência na tela descrita na seção 7.

---

## Checklist de andamento

Marque `[x]` quando o item estiver no código, traduzido nos 30 idiomas e compilado em Win64.

### Já feito

- [x] Histórico das execuções nas abas Agente IA e Diagnóstico IA (lista, detalhe, restaurar, exportar, limpar)
- [x] Registro de pedido, fontes, arquivos listados, ferramentas, propostas, decisões, fases e achados
- [x] Recorte visível abaixo do pedido (limites e arquivos listados)
- [x] Diagnóstico somente leitura; agente grava só depois de Aceitar
- [x] Validação do nome do certificado na chamada de IA, com opção explícita para ignorar o CN
- [x] 1. Achado clicável: abrir o arquivo na linha da evidência
- [x] 2. Botão **Continuar no Agente IA**, com fontes, achado e pedido preenchidos; id do achado gravado no histórico
- [x] 3. Gateway configurável / IA local (mesmo contrato `prompt` → `resposta`; Ollama pelo campo de modelo)
- [x] 3b. Tetos do agente visíveis nas Preferências (`MaxFiles`, `MaxReadLines`, `MaxSearchHits`)
- [x] 4. Diagnóstico de log: contar ERROR/WARN, intervalo de linhas, sugerir filtro
- [x] 4b. Achados de privacidade com contagem e amostra mascarada no relatório exportado
- [x] 4c. Modo **Comparar pastas** com inventário lado a lado, sem IA
- [x] 4d. Retomar só o especialista em que o diagnóstico parou
- [x] 5. SQL com join simples de dois CSV, em streaming e com prévia
- [x] 6. Pausar o prazo de Aceitar enquanto a prévia é lida

### Pendente (prioridade)

**Primeiro: não danificar nem errar**
- [x] G1. Índice esparso lido como denso (acima de 2 GB): mesclar após a linha N, exportações e macro do Tail
- [x] G2. Edição que aumenta o arquivo no editor principal: recuperação completa
- [x] G3. Agente: não ler com índice antigo
- [x] G4. Linha única muito longa no leitor comum

**Depois: velocidade**
- [x] G5. Leitor em blocos paralelos, aplicado à contagem de texto
- [x] G6. Varreduras de log e de privacidade no leitor novo, sem parar em 2 minutos
- [x] G7. SQL no leitor novo, extraindo só as colunas usadas; arquivo sem cabeçalho e log de acesso de servidor web
- [x] G8. Totais por bloco guardados junto do índice

**Em seguida**
- [x] 7. Macro Python aceita como receita reutilizável

### Deixar para depois (fora deste ciclo)

- [ ] G9. Camada de edições com consolidação posterior

- [ ] Agente que grava sozinho, sem Aceitar
- [ ] Diagnóstico que edita
- [ ] JOIN completo, pivot e SQL com subconsulta
- [ ] Dezenas de formatos oficiais de log
- [ ] Timeline por thread no estilo lnav
- [ ] Chat genérico no lugar das ferramentas locais

---

## O que já foi feito (não refazer)

- Histórico das execuções: lista, detalhe, restaurar pedido, exportar e limpar.
- Registro de pedido, fontes, arquivos listados, ferramentas, propostas, decisões, fases e achados.
- Recorte visível abaixo do pedido: limites de arquivos, linhas e ocorrências; depois da varredura, quantos arquivos entraram.
- Diagnóstico somente leitura; agente grava só depois de Aceitar.
- Validação do nome do certificado na chamada de IA, com opção explícita para ignorar o CN.
- Achado clicável: o clique no achado (lista, Enter ou linha do relatório) abre **Ler Arquivo** na linha da evidência.
- Continuar no Agente IA: o botão na aba de achados leva ao agente as mesmas fontes, as opções de varredura do diagnóstico e um pedido pronto; o histórico do agente guarda a execução e o achado de origem.
- Gateway configurável / IA local: endereço e modelo em Preferências > Conexão da IA, válidos para todas as chamadas de IA do programa.
- Tetos do agente visíveis nas Preferências: `MaxFiles`, `MaxReadLines` e `MaxSearchHits`, com aviso de que arquivo grande é amostrado.
- Diagnóstico de log: o FastFile conta ERROR/WARN por arquivo, aponta o trecho com mais ocorrências e sugere um filtro, aplicado pelo botão **Filtrar linhas**.
- Achados de privacidade: o FastFile conta e-mail, CPF, CNPJ, cartão e telefone por arquivo, mostra amostras mascaradas e mascara também os textos da IA no relatório.
- Comparar pastas: na aba Diagnóstico IA, o modo lista duas pastas lado a lado (extensão, tamanho e arquivos só de um lado), sem IA e sem gravar.
- Retomar o diagnóstico: depois de uma parada ou falha, o botão **Retomar** executa só os especialistas que faltam e refaz o resumo, sem repetir o que já terminou.
- SQL com join simples: `SELECT` com `JOIN` ou `LEFT JOIN` cruza dois CSV pela chave, em streaming, e mostra uma prévia; nada é gravado.
- Pausar o prazo: o botão **Pausar prazo**, ao lado de **Aceitar tudo** e na prévia ampliada, para a contagem sem aceitar nem gravar nada. A confirmação avisa se o arquivo mudou depois da proposta.

Arquivos principais do que já entrou: `src/uAgentRunHistory.pas`, `src/uAgentRunHistoryDlg.pas`, `src/uAgentWorkspace.pas`, `src/uAgentHubWorkspace.pas`, `src/uAgentLoop.pas`, `src/uAgentHub.pas`, `src/uAgentHubModel.pas`, `src/uFastFileAIClient.pas`, `src/uUserPrefs.pas`, `src/uPrefsDialog.pas`, `src/uAgentPrefs.pas`, `src/uAgentLogScan.pas`, `src/uAgentPrivacyScan.pas`, `src/uAgentFolderCompare.pas`, `src/uAgentSql.pas`, `src/uAgentDecision.pas`.

---

## Prioridade sugerida do que falta

| Ordem | Evolução | Aba | Checklist |
|---|---|---|---|
| 1 | Achado clicável: abrir o arquivo na linha da evidência | Diagnóstico | item 1 |
| 2 | Botão **Continuar no Agente IA**, com fontes e pedido preenchidos | Diagnóstico → Agente | item 2 |
| 3 | Gateway configurável / IA local | as duas | itens 3 e 3b (concluídos) |
| 4 | Diagnóstico de log: nível, hora, pico de ERROR | Diagnóstico | itens 4 a 4d (concluídos; o 4 não agrupa por hora) |
| 5 | SQL com join simples de dois CSV, ainda com prévia | Agente | item 5 (concluído) |
| 6 | Pausar o prazo de Aceitar enquanto a prévia é lida | Agente | item 6 (concluído) |
| 7 | Índice esparso lido como denso acima de 2 GB | programa | G1 |
| 8 | Edição que aumenta o arquivo: recuperação completa | programa | G2 |
| 9 | Agente: não ler com índice antigo | Agente | G3 |
| 10 | Linha única muito longa no leitor comum | agente e diagnóstico | G4 (concluído) |
| 11 | Leitor em blocos paralelos (contagem, log, privacidade, SQL) | as duas | G5, G6 e G7 (concluídos); G8 |
| 12 | Macro Python aceita como receita reutilizável | Agente | item 7 (concluído) |

---

## 1. Achado clicável

Concluído. O clique no achado abre **Ler Arquivo** na linha da evidência, no mesmo fluxo do `grep`. A lista da aba de achados, Enter e o clique na linha do relatório com caminho ou id fazem o mesmo. O diagnóstico continua só leitura.

## 2. Continuar no Agente IA

Concluído. Na aba de achados, o botão **Continuar no Agente IA** leva o achado selecionado, as mesmas fontes e as opções de varredura do diagnóstico, com um pedido pronto. Há três pedidos: anonimizar e-mails, anonimizar os dados pessoais do achado ou conferir e corrigir. O trecho da evidência não vai no pedido, e o título e a recomendação vão mascarados.

O botão só preenche a aba do agente. Nada é enviado antes de **Enviar**, nem gravado antes de **Aceitar**. Se o agente estiver ocupado, a passagem é recusada com aviso.

No histórico, a execução do agente grava `origin_run` e `origin_finding`, desde que o pedido enviado ainda cite o id do achado. A execução do diagnóstico registra que o achado seguiu para o agente.

Teste: `tests/agent/HubContinueTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`.

## 3. Gateway configurável / IA local

Concluído o item 3. Em **Preferências > Conexão da IA** há dois campos, válidos para todas as chamadas de IA do programa:

- **Endereço do servidor de IA:** em branco usa o serviço do FastFile, como antes. Com um endereço, os pedidos vão só para ele. O contrato é o mesmo: `{"prompt": ...}` → `{"resposta": ...}`.
- **Modelo (Ollama):** preenchido, o pedido leva também `model`, `stream: false` e `options.num_ctx`, e a resposta vem em `response`. Exemplo de endereço: `http://localhost:11434/api/generate`.

Garantias com endereço próprio: falha, endereço inválido ou redirecionamento nunca levam o pedido ao serviço do FastFile. `http` fora deste computador pede confirmação. Endereço local não passa pelo proxy do Windows. O tempo limite é de 5 minutos. **Restaurar padrões** não apaga o servidor.

Não há autenticação (chave ou token) para o servidor próprio.

INI: `AiServerUrl` e `AiServerModel`, em `[UserPrefs]`. Teste: `tests/agent/AiServerTest.dpr`, com servidor simulado, executado por `tests\i18ndump\build_tests.cmd`. Ainda não testado com um Ollama real.

## 3b. Tetos do agente visíveis nas Preferências

Concluído. Em **Preferências > Agente IA** aparecem os três tetos que já existiam no INI (`AgentWorkspace`):

- **Máx. de arquivos listados** (`MaxFiles`, 1 a 20000, padrão 400)
- **Linhas por leitura** (`MaxReadLines`, 5 a 200, padrão 60)
- **Ocorrências por busca** (`MaxSearchHits`, 1 a 50, padrão 25)

O aviso deixa claro que arquivo grande é amostrado: cada leitura envia no máximo esse número de linhas, cada busca no máximo esse número de ocorrências, e o arquivo inteiro nunca vai à IA. Os tetos valem para o agente e para o diagnóstico.

**Restaurar padrões** preenche os três campos com o padrão; **OK** grava. A máscara, a profundidade e a opção de subpastas não são alteradas. Depois de OK, as abas Agente IA e Diagnóstico IA atualizam o máximo de arquivos e o recorte visível.

O agente e o diagnóstico passam a ler `MaxReadLines` e `MaxSearchHits` do INI. Antes, a leitura das opções partia dos padrões e o envio do agente regravava 60 e 25.

## 4. Diagnóstico de log

Concluído o item 4. Quando o plano inclui o especialista de conteúdo, o FastFile lê os arquivos de log em streaming, antes da IA, e conta as linhas com a mesma regra que colore a lista (`uLogSeverity`: palavras inteiras ERROR/FATAL e WARN/WARNING; linha com os dois níveis conta como ERROR).

- **Quais arquivos:** pelo nome (`.log`, `.err`, `.out`, `.trace`, `app.log.1`, `app.log.2026-12-24`, `syslog`...) e `.txt` ou sem extensão cujas primeiras linhas pareçam log. A máscara da aba continua valendo: a padrão não lista `app.log.1` nem `.out`. Arquivo compactado ou binário não é lido.
- **Achados `LOG-001`...:** um por arquivo, até 10, os com mais ERROR primeiro. Trazem contagem, primeira e última linha e o trecho de até 100 linhas com mais ocorrências, que é a linha aberta no clique. O relatório mostra o total de todos os arquivos lidos.
- **Filtro sugerido:** `\berror\b|\bfatal\b` ou `\bwarn\b|\bwarning\b`. O botão **Filtrar linhas**, na aba de achados, abre o arquivo e aplica o filtro. Só muda a exibição.
- **O que vai à IA:** só números, caminhos e intervalos de linhas. O especialista de conteúdo recebe a instrução de ler o trecho indicado para achar a causa, sem recontar.
- **Sem limite de tempo** desde o G6: a linha de status mostra o percentual, e o botão **Usar contagem parcial** encerra a contagem antes. O que ficou parcial ou sem leitura aparece em *Limitations*.

Não agrupa por hora.

Corrigido junto: a leitura da resposta da IA parava no primeiro objeto da lista. Só a primeira tarefa do plano e o primeiro achado de cada especialista eram aproveitados.

Teste: `tests/agent/HubLogScanTest.dpr`, com um diagnóstico completo contra servidor simulado, executado por `tests\i18ndump\build_tests.cmd`. O botão **Filtrar linhas** ainda não foi testado na tela.

## 4b. Achados de privacidade

Concluído. Quando o plano inclui o especialista de privacidade, o FastFile lê os arquivos de texto listados em streaming, antes da IA, e conta os dados pessoais.

- **O que conta:** e-mail; CPF, CNPJ (também o alfanumérico) e cartão, só com dígito verificador válido; telefone, só formatado (`+55 11 98765-4321`, `(11) 98765-4321`, `11 98765-4321`, `415-555-0132`).
- **Número sem pontuação:** CPF, CNPJ e cartão só com dígitos entram na conta se os válidos forem pelo menos 5% (CPF e CNPJ) ou 30% (cartão) dos números com o mesmo formato no arquivo. Assim, uma coluna de ids não vira coluna de CPF.
- **Achados `PII-001`...:** um por arquivo, até 10, os com mais ocorrências primeiro. Trazem a contagem por tipo, a primeira e a última linha e até 3 amostras mascaradas (`j***@***.com`, `***.***.***-25`, os 4 últimos dígitos do cartão). O clique abre a primeira linha do tipo mais frequente. CPF ou cartão é gravidade alta; só CNPJ é baixa; o resto é média.
- **Relatório:** a seção de dados pessoais traz o total de todos os arquivos lidos e a regra de contagem.
- **Textos da IA:** título, descrição, recomendação, resumos e o pedido passam pela mesma máscara. No achado de privacidade, o trecho citado fica só com a primeira letra de cada palavra. O histórico usa a mesma máscara.
- **O que a contagem envia à IA:** só números, caminhos e linhas. O especialista ainda pode ler janelas do arquivo, como antes, e essas linhas vão sem máscara. Ele recebe a instrução de procurar o que o FastFile não conta (nomes, endereços, dados de saúde, senhas) e de nunca copiar o valor completo.
- **Sem limite de tempo** desde o G6, como no log. O que ficou parcial, binário ou sem leitura aparece em *Limitations*.

Limites conhecidos: nomes e endereços não são contados, e um nome escrito pela IA no título ou na descrição só depende da instrução. Caminhos de arquivo não são mascarados. O resultado do `grep` pedido no diagnóstico também não. Telefone sem formatação não é contado.

Velocidade: ver a medição de 4 GB no G6.

Teste: `tests/agent/HubPrivacyScanTest.dpr`, com um diagnóstico completo contra servidor simulado que devolve valores completos de propósito, executado por `tests\i18ndump\build_tests.cmd`. Ainda não conferido na tela nem com a IA real.

## 4c. Comparar pastas

Concluído. Na aba Diagnóstico IA, a opção **Comparar pastas** lista duas pastas lado a lado, sem IA e sem gravar.

- **Como usar:** incluir exatamente duas pastas na lista de fontes (a primeira é o lado esquerdo) e marcar **Comparar pastas**. O pedido é opcional. O botão passa a **Comparar**. Os especialistas da IA ficam desligados enquanto o modo está marcado.
- **O que compara:** a mesma máscara, profundidade, subpastas e `MaxFiles` da aba, em cada pasta. Os arquivos são casados pelo caminho relativo. O tamanho vem da entrada do diretório; o conteúdo não é lido.
- **Relatório:** totais de cada lado, tabela de extensões (arquivos e bytes de cada lado), arquivos só à esquerda, só à direita e o mesmo caminho com tamanho diferente. Até 80 caminhos por lista.
- **Achados `CMP-001`...:** até 8 por tipo. O clique abre o arquivo. O diagnóstico continua só leitura.
- **Limite:** se a lista de uma pasta for cortada em `MaxFiles`, o relatório avisa e não declara as pastas iguais.

Ainda não conferido na tela.

Teste: `tests/agent/HubFolderCompareTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. O teste aponta o servidor de IA para um endereço morto e confirma que a comparação mesmo assim termina.

## 4d. Retomar o especialista

Concluído. Se o diagnóstico for parado ou um especialista falhar, a aba mostra o que não terminou e o botão **Retomar**, ao lado de **Parar**.

- **O que executa:** só os especialistas interrompidos, com falha ou não iniciados, começando pelo interrompido, e depois o resumo. Se só faltou o resumo, executa só o resumo.
- **O que mantém:** o pedido, as fontes, as opções, a lista de arquivos, o plano, as contagens de log e de privacidade já concluídas e os resultados prontos. Mudar o pedido ou as opções na tela não afeta a retomada; para isso, envie um diagnóstico novo.
- **Nova falha:** se a nova tentativa falhar sem achados, os achados anteriores do especialista continuam. Dá para retomar de novo.
- **Relatório:** o anterior fica na tela até o novo ficar pronto. O retomado diz em *Limitations* o que foi executado nesta parte, e a duração soma as partes.
- **Histórico:** a retomada é uma execução nova, com `resumed_from` apontando para a anterior. A anterior registra em qual execução foi retomada.

Mudou junto: **Parar** agora encerra o diagnóstico no especialista em andamento. Antes, a execução seguia até o resumo.

Limites: a retomada fica só na memória. Fechar o programa ou enviar outro diagnóstico a descarta, e o histórico não a recupera. Parar antes de o plano ficar pronto não deixa nada para retomar. A lista de arquivos não é refeita: arquivo criado depois da primeira parte não entra. O modo **Comparar pastas** não tem retomada.

Teste: `tests/agent/HubResumeTest.dpr`, contra servidor simulado, executado por `tests\i18ndump\build_tests.cmd`. Ainda não conferido na tela nem com a IA real.

## 5. SQL com join simples

Concluído. O SQL do agente cruza dois CSV por uma coluna-chave e mostra uma prévia. Só `SELECT`: nada é gravado e nenhuma proposta é criada. Vale para o SQL digitado no pedido (sem IA), para o SQL escrito pela IA e para o especialista de SQL do diagnóstico, que continua só leitura.

- **Sintaxe:** `FROM a [x] [INNER | LEFT [OUTER]] JOIN b [y] ON x.chave = y.chave` ou `USING (chave)`, com `WHERE`, `GROUP BY`, `HAVING`, `ORDER BY` e `LIMIT` como antes. Os dois arquivos precisam estar entre as fontes. Se o nome servir para mais de um, o FastFile pede o caminho completo.
- **Streaming:** um arquivo é lido linha a linha. Do outro ficam na memória só a chave e as colunas usadas na consulta. No `INNER JOIN` fica na memória o menor arquivo; no `LEFT JOIN`, sempre o arquivo do `JOIN`. O teto estimado é de 1024 MB em Win64 e 400 MB em Win32; acima dele a consulta para com erro explicado.
- **Chave:** comparada como texto, sem diferenciar maiúsculas. Número inteiro ignora zeros à esquerda (`007` = `7`). Chave vazia não casa com nada. Os arquivos podem ter separador e codificação diferentes.
- **Prévia:** até 200 linhas na resposta; a IA recebe no máximo 100 (80 no diagnóstico). O total é exato. A resposta mostra a chave usada, as linhas lidas e sem correspondência de cada arquivo e um aviso quando há chaves repetidas nos dois, porque as linhas se multiplicam.

Limites: uma chave e dois arquivos. `RIGHT`, `FULL` e `CROSS JOIN`, terceiro arquivo, `AND`/`OR` ou função no `ON` e subconsulta são recusados com orientação. O resultado do join não é salvo em arquivo.

Velocidade medida neste PC: 300 MB (9,5 milhões de linhas) contra um arquivo de 200 mil linhas, com soma por cidade, em 53 s e pico de 103 MB de memória.

Teste: `tests/agent/AgentSqlJoinTest.dpr`, com agente e diagnóstico contra servidor simulado, executado por `tests\i18ndump\build_tests.cmd`. `AgentSqlJoinTest.exe bench <MB>` repete a medição. Ainda não conferido na tela nem com a IA real.

## 6. Pausar o prazo de Aceitar

Concluído. Enquanto há edições propostas, o botão **Pausar prazo** fica ao lado de **Aceitar tudo** e também na prévia ampliada (duplo clique). O prazo padrão continua em 20 s.

- **Pausado:** a contagem para, sem limite de tempo, e o aviso mostra os segundos que restam. As propostas esperam. Nada é aceito, rejeitado ou gravado pela pausa.
- **Retomar prazo:** a contagem continua de onde parou. Se zerar, as propostas são descartadas, como antes.
- **Várias propostas:** aceitar ou rejeitar uma mantém a pausa para as restantes, com o prazo cheio.
- **Fim da pausa:** acaba quando não há mais propostas. Um pedido novo descarta as propostas e começa sem pausa. Fechar o programa também as descarta.
- **Histórico:** a execução registra `time-paused` e `time-resumed`, com os segundos que restavam.

Entrou junto: se o arquivo mudou depois da proposta, a confirmação de **Aceitar** e de **Aceitar tudo** avisa que os números de linha podem apontar para outro texto, e a prévia é refeita. Antes, a mudança só era percebida durante a gravação. O aviso não bloqueia: um log que ainda está crescendo sempre o mostra. A gravação feita pelo próprio agente não conta como mudança. Ações do core (macro, substituir tudo) não têm esse aviso.

Teste: `tests/agent/AgentPauseTest.dpr`, com o relógio isolado e a aba real do agente, executado por `tests\i18ndump\build_tests.cmd`. `AgentPauseTest.exe shot <pasta> alGerman ...` salva imagens da aba com o prazo pausado. Ainda não conferido dentro do FastFile em uso normal.

## Arquivos gigantes: gravação do agente depois de Aceitar

Concluído em 24/12/2026, a pedido, fora da numeração do checklist. Não há texto novo na tela.

- **Apagar intervalo:** uma remoção de N linhas é uma operação só. A memória não depende da quantidade de linhas.
- **Achar a linha:** a gravação salta pelo índice de linhas, só quando ele descreve exatamente o arquivo (caminho, tamanho e data). Índice ausente, antigo ou de outro arquivo não é usado; nesse caso o arquivo é lido desde o início, como antes.
- **Gravar (a partir de 32 MB):** mesmo tamanho, no próprio arquivo; alteração na metade final, desloca o fim com cópia de recuperação; alteração na metade inicial, arquivo temporário e troca. Uma falha ou um cancelamento no meio devolve o arquivo original.
- **Índice depois de gravar:** sai pronto na mesma passada, e a tela principal reabre o arquivo sem reindexar.
- **Histórico:** o intervalo apagado registra a primeira linha e a quantidade, sem o texto das linhas. Uma linha só continua com o texto.

Medido neste PC, arquivo de 4 GB com 48,5 milhões de linhas, recém-gravado, pico de 187 MB de memória:

| Operação | Antes | Agora |
|---|---|---|
| Trocar a última linha, mesmo tamanho | 2,75 s | 0,66 s |
| Trocar uma linha perto do fim, outro tamanho | 2,3 s | 0,14 s |
| Inserir uma linha a 1 milhão de linhas do fim | não medido | 0,6 s |
| Apagar 12 milhões de linhas no meio | não medido | 31 s |
| Trocar a linha 2, outro tamanho | 118 s (4 GB) | 27 s (3 GB) |
| Trocar perto do fim, sem índice | não medido | 3,2 s |

Limites que continuam:

- Mudar o tamanho de uma linha no começo regrava o arquivo inteiro. O tempo cresce com o tamanho do arquivo, e o temporário precisa de espaço livre equivalente ao arquivo.
- A contagem de texto, as varreduras de log e de privacidade e o SQL leem o arquivo inteiro.

O que falta em arquivos gigantes está nos itens G1 a G9, mais abaixo. A falha do editor principal (G2) foi corrigida em 25/12/2026.

Teste: `tests/agent/AgentBigWriteTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. `AgentBigWriteTest.exe bench <MB>` repete a medição. Ainda não conferido na tela.

## Prioridade: arquivos gigantes (G1 a G9)

Pedido de 24/12/2026: CRUD completo em arquivos de vários GB, com performance, qualidade e velocidade máxima. A integridade vem antes da velocidade. Na leitura feita no mesmo dia, várias rotinas do programa escolhem o índice com `ResolveWorkingLineIndexPath`, que acima de 2 GB devolve o índice esparso, e o leem como se fosse o índice denso, com um registro por linha.

Situação das falhas: G1, G2, G3 e G4 foram reproduzidas e corrigidas. Os tempos de 50 e 100 GB são projeção linear a partir das medições em 4 GB (o SQL, em 512 MB), com o arquivo recém-gravado. Não são promessa.

Projeção em 100 GB, antes do G5:

| Operação | Projeção | Observação |
|---|---|---|
| SQL `GROUP BY` | cerca de 2 h | corrigido no G7; ver a medição de 4 GB lá |
| Varredura de privacidade | cerca de 39 min | corrigido no G6; ver a medição de 4 GB lá |
| Contagem de texto | cerca de 26 min | corrigido no G5; ver a medição de 4 GB lá |
| Varredura de log | cerca de 13 min | corrigido no G6; ver a medição de 4 GB lá |
| Mudar o tamanho de uma linha no começo | cerca de 15 min | regrava o arquivo inteiro |

O arquivo de 4 GB chegou a ser lido a cerca de 450 MB/s, talvez com ajuda do cache. Nesse ritmo, ler 100 GB levaria uns 4 minutos. Era o alvo de G5, não uma garantia.

### G1. Índice esparso lido como denso

Concluído em 24/12/2026. Não há texto novo na tela.

- **O que era:** acima de 2 GB só existe `temp_ckpt.txt`, com um registro a cada 1024 linhas, e várias rotinas o liam como se houvesse um registro por linha.
- **Correção:** `src/uLineLocator.pas` é a única rotina que acha a linha. Reconhece o índice denso e o esparso e confere caminho, tamanho, data e quantidade de registros. A posição achada tem de vir logo depois de uma quebra de linha.
- **Sem índice válido:** as exportações leem desde o início; mesclar e a macro do Tail recusam e pedem F5.
- **Quem usa:** mesclar "após a linha N", exportar linhas, exportar o fim do arquivo, exportação de filtro, macro do Tail e macro Python nas linhas selecionadas.
- **Tail:** o índice agora continua junto com o log que cresce, também acima de 2 GB. Por isso a macro do Tail passa a rodar sozinha nas linhas novas de arquivos desse tamanho; antes não rodava.
- **Exportação de filtro acima de 2 GB:** passa a ler direto do arquivo, em vez de pedir linha por linha à tela. Linha que não pode ser lida para a exportação com erro.
- **Cancelar:** a exportação de linhas pode ser cancelada, e a saída incompleta é apagada.

Medido neste PC, 3 GB com 36,4 milhões de linhas, só com o índice esparso, arquivo recém-gravado:

| Operação | Antes | Agora |
|---|---|---|
| Posição para mesclar após a linha 1 | início da linha 1025 (errada) | certa; cerca de 1 ms por posição |
| Exportar as linhas 1 a 3 | 3072 linhas, erradas | 3 certas, 31 ms |
| Exportar as 3 últimas | 3 linhas, nenhuma certa | 3 certas, 16 a 31 ms |
| Exportar 100 mil linhas do meio | não medido | 100 mil certas, 46 ms |
| Exportar o fim, 1000 linhas | 1000 linhas, nenhuma certa | 1000 certas, cerca de 16 ms |
| Exportar as 3 últimas, sem índice | não terminou em 240 s | 2,8 a 4,5 s |
| Exportar o fim, 1000 linhas, sem índice | não medido | 2,2 a 3,7 s |

Medido também com índice denso, em 1,5 GB: exportar 1000 linhas do meio levava de 39 a 57 s; agora leva de 0,2 a 1,8 s. Com 100 mil linhas do meio, a versão antiga não terminou em 600 s; a nova leva de 0,03 a 1,5 s. Parte dessas medições rodou com outro teste em segundo plano. Exportar o fim com 1000 linhas ficou igual (cerca de 50 ms).

Teste: `tests/agent/AgentLineIndexTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. Compara com uma leitura sequencial em LF, CRLF, CR e UTF-16, com índice ausente, antigo, trocado ou com registros errados, com log que cresce e em arquivo acima de 2 GB. `AgentLineIndexTest.exe bench <MB>` repete a medição. O motor de script foi conferido à parte, em arquivo de 5000 linhas, com o índice esparso.

Ainda não conferido na tela: a janela de mesclar, o painel do Tail e a exportação de filtro. A exportação de filtro também não tem teste automático próprio; só a rotina que acha a linha foi testada.

Restos conhecidos, não corrigidos:

- **Dividir por padrão em arquivo grande:** `ReadNextLine`, de `TSplitByPatternThread` (`uSmoothLoading.pas`), chama `TMMFReader.PtrAt` a cada byte, e cada chamada refaz o aviso de pré-leitura de uma janela de até 512 MB (`KickPrefetch`, em `uMMF.pas`). Era a mesma chamada da exportação lenta com índice denso. Visto no código, não medido. A correção provável é avisar uma vez por janela.
- A macro Python em todas as linhas não depende mais do índice e avisa se o arquivo mudou (item 7, Reforço).
- Se a última linha do log chega pela metade e é completada depois, a macro do Tail não roda de novo nela. Já era assim.
- Edições que não renovam o índice (apagar várias linhas, mesclar) deixam a posição sem índice até o próximo F5.

### G2. Edição que aumenta o arquivo

Concluído em 25/12/2026. Não há texto novo na tela.

- **O que era:** em `uFastLineEdit.pas` (`Run` e `RunByteRanges`, modo `femShift` com crescimento), a recuperação guardava só o trecho editado, mas o sufixo era sobrescrito. Truncar devolvia o tamanho original e o conteúdo errado. O cancelamento no meio do deslocamento nem parava a gravação.
- **Reprodução (antes da correção), arquivo de 96 MB:** falha simulada depois de o sufixo começar a andar deixou o tamanho original e 67 108 743 bytes diferentes na linha 2, e 79 879 bytes diferentes perto do fim. A recuperação ao reabrir (`RecoverInterruptedFastEdits`) repetiu os mesmos números. O cancelamento deixou o arquivo 121 bytes maior.
- **Correção:** a linha passa a ser achada por `src/uLineLocator.pas`. Na metade inicial, temporário e troca; o original só muda no rename. Na metade final, o diário guarda o sufixo inteiro a partir da primeira alteração, no mesmo esquema que `FastCommitRanges` já usava para o agente. Sem espaço livre, o sufixo anda em blocos, cada um copiado antes de ser deslocado (diário `FFJ4`). Falha, cancelamento ou queda em qualquer etapa devolve o arquivo original, byte a byte.
- **Custo:** na metade final, cerca do dobro de gravação no trecho movido; na metade inicial, espaço livre do tamanho do arquivo.

Reproduzido neste PC, arquivo de 96 MB, falha e cancelamento no meio, e queda seguida de `RecoverInterruptedFastEdits`: o arquivo voltou igual ao original, byte a byte. `FastEditGrowTest`: 28 checks, 0 failures.

Medido neste PC, 512 MB com 6,7 milhões de linhas, índice esparso, arquivo recém-gravado:

| Operação | Antes | Depois |
|---|---|---|
| Inserir na linha 2 | 5734 ms | 1203 ms |
| Inserir 1000 linhas antes do fim | 1235 ms | 78 ms |
| Trocar a linha 2, mais longa | 2031 ms | 1062 ms |
| Trocar perto do fim, mais longa | 250 ms | 766 ms |

A metade inicial passou a regravar o arquivo; nesta medição ficou mais rápida que o deslocamento antigo, provavelmente com ajuda do cache. A metade final passou a gravar o diário do sufixo: perto do fim o trecho é curto, e o tempo subiu. Os tempos de 50 e 100 GB continuam projeção, não medição.

Teste: `tests/agent/FastEditGrowTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. `FastEditGrowTest.exe bench <MB>` repete a medição. Ainda não conferido na tela. O caminho sem espaço livre (blocos) não foi exercitado com o disco cheio.

### G3. Agente com índice antigo

Concluído em 25/12/2026. Não há texto novo na tela.

- **O que era:** `AgentLineOffset` (`uAgentTools.pas`) conferia só o caminho e se o ponto caía em início de linha. Se outro programa alterava o arquivo e o tamanho do prefixo ficava igual, a leitura devolvia outra linha e a proposta podia apontar para o texto errado. A gravação depois de Aceitar já exigia caminho, tamanho e data (`ExactIndexLines`, em `uAgentPatch.pas`).
- **Reprodução (antes da correção):** prefixo de 310 bytes reescrito com mais linhas, mesmo tamanho. No arquivo pequeno, 26 checks e 6 falhas: a linha pedida vinha com o texto da linha antiga. Em 512 MB, a leitura do meio com índice denso ou esparso antigo levava 0 ms e devolvia `L7831557-...` no lugar de `L7831546-...`.
- **Correção:** a leitura passa por `src/uLineLocator.pas`. O índice só vale se o meta descreve o arquivo atual (caminho, tamanho e data) e a posição cai em início de linha. Sem índice válido, o arquivo é lido desde o início. Em log que só cresceu, o trecho já indexado é aceito depois de conferir que os inícios de linha desse trecho não mudaram; as linhas novas seguem a partir da última linha indexada. A conferência do prefixo fica em cache enquanto caminho, tamanho indexado, tamanho atual e data não mudam. `AgentLineOffset` não lê `temp.txt` nem `temp_ckpt.txt` direto.
- **Aceite:** `AgentStaleIndexTest`: 26 checks, 0 failures. Arquivo alterado por outro programa devolve a linha atual. Diagnóstico continua só leitura; o agente continua gravando só depois de Aceitar.

Medido neste PC, 512 MB com 15 663 114 linhas, arquivo recém-gravado. A leitura pede 60 linhas a partir do meio. Os tempos de índice válido incluem só `AgentReadRawLines`.

| Operação | Antes | Depois |
|---|---|---|
| Índice denso válido | 0 ms, linha certa | 0 ms, linha certa |
| Índice esparso válido | 0 ms, linha certa | 15 ms, linha certa |
| Sem índice | 406 ms, linha certa | 906 ms, linha certa |
| Índice denso antigo, prefixo reescrito | 0 ms, linha errada | 375 ms, linha certa |
| Índice esparso antigo, prefixo reescrito | 0 ms, linha errada | 422 ms, linha certa |
| Log que só cresceu, linha antiga | 16 ms, linha certa | 2844 ms na primeira leitura; 0 ms na seguinte, linha certa |

A primeira leitura do log que cresceu confere o prefixo indexado inteiro; a seguinte reusa essa conferência. Sem índice, o tempo muda com o cache do disco: as duas medições leram desde o início e acertaram a linha. Os tempos de 50 e 100 GB continuam projeção, não medição.

Teste: `tests/agent/AgentStaleIndexTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. `AgentStaleIndexTest.exe bench <MB>` repete a medição.

### G4. Linha única muito longa

Concluído em 25/12/2026.

- **O que era:** em `FastFileForEachRawLine` (`uFastFilePaths.pas`), o tamanho do buffer da linha dobrava em `Integer` e estourava depois de 1 GB. O leitor também copiava cada byte da linha para esse buffer. `FastFileCountLineContains` tinha o mesmo `EnsureLineCap`. Usam esses leitores a contagem de texto, o SQL e as varreduras de log e de privacidade.
- **Reprodução (antes da correção):** arquivo de 1 074 790 423 bytes, uma linha acima de 1 GB e depois uma linha curta. `FastFileForEachRawLine` não terminou em 180 s; a memória do processo ficou em 1054 MB. Arquivo com linhas normais: 16 checks, 0 falhas.
- **Correção:** teto explícito de 16 MB por linha (`FASTFILE_MAX_RAW_LINE_BYTES`). A linha maior é cortada nesse tamanho, o resto dela é pulado e a leitura segue. O `Integer` do buffer não dobra além do teto. Contagem, SQL, log e privacidade avisam. O diagnóstico continua só leitura; o agente continua gravando só depois de Aceitar.
- **Aceite:** `LongLineScanTest`: 34 checks, 0 falhas. O arquivo com a linha acima de 1 GB terminou com aviso; o de linhas normais deu o mesmo resultado de antes.

Medido neste PC, arquivo recém-gravado:

| Operação | Antes | Depois |
|---|---|---|
| Ler 256 MB, 7 066 000 linhas | 1500 ms | 1328 ms |
| Linha acima de 1 GB | não terminou em 180 s; 1054 MB | leitor 2031 ms, 2 linhas, aviso; pico 126 MB na gravação do arquivo de teste |

Os 126 MB incluem a gravação do arquivo de 1 GB; o buffer da linha fica em 16 MB. Os tempos de 50 e 100 GB continuam projeção, não medição. 

Teste: `tests/agent/LongLineScanTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. `LongLineScanTest.exe bench <MB>` repete a medição. Ainda não conferido na tela.

### G5. Leitor em blocos paralelos

Concluído em 25/12/2026. Não há texto novo na tela.

- **O que era:** a contagem de texto lia em uma só thread, copiava byte a byte e tratava uma linha por vez. Quando havia ocorrência, as amostras exigiam outra leitura, que ia até achar as primeiras linhas.
- **Correção:** `src/uBlockLineScan.pas`. Até 8 threads leem blocos de 2 MB, acham as quebras de linha e recebem as linhas inteiras do bloco sem cópia. A linha que cruza a fronteira é montada uma vez. Os resultados são juntados na ordem do arquivo, então os números de linha são exatos. As amostras saem da mesma leitura.
- **Quem usa:** a contagem e a busca de texto do agente (com ou sem maiúsculas exatas e palavra inteira) e `FastFileCountLineContains`, que também atende o assistente. `FastFileForEachRawLine` continua sequencial; o SQL deixou de usá-lo no G7.
- **Mantido:** teto de 16 MB por linha com aviso (G4) e cancelamento. O progresso e o cancelamento rodam na thread que chamou.
- **Mudou:** só é lido o tamanho que o arquivo tinha no início. Se ele encolher durante a leitura, a contagem é dada como interrompida. O total de linhas só é guardado se tamanho e data não mudaram.
- **Aceite:** `BlockReaderTest` compara com uma cópia do código anterior: ANSI, UTF-8, UTF-16 LE e BE, UTF-32 LE; LF, CRLF e CR; com e sem quebra final; blocos de 7 bytes a 2 MB; 1 e 8 threads; conteúdo aleatório; linha no teto e acima dele; cancelamento. 0 falhas.

Medido neste PC (i5-10210U, 4 núcleos, SSD NVMe), arquivo de 4 GB com 61 milhões de linhas, recém-gravado, sem limpar o cache do disco:

| Operação | Antes | Depois |
|---|---|---|
| Contar `ERROR` (3 milhões de linhas), com amostras | 47,6 s | 3,2 s |
| Texto que só existe na última linha, com amostra | não medido em 4 GB (22,7 s em 512 MB) | 3,8 s (0,3 s em 512 MB) |
| Maiúsculas exatas | não medido em 4 GB (18,9 s em 512 MB) | 19,3 s (3,3 s em 512 MB) |
| Palavra inteira | não medido em 4 GB (14,9 s em 512 MB) | 24,2 s (3,8 s em 512 MB) |

O pico de memória do leitor novo foi de 46 MB. Os 62,6 s da medição anterior eram de outro arquivo de 4 GB; a comparação direta é a de 47,6 s, feita no mesmo arquivo. Parte do ganho pode vir do cache: em um arquivo maior que a memória ou em disco lento, o limite é o disco. Não há medição de 50 ou 100 GB.

Teste: `tests/agent/BlockReaderTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. `BlockReaderTest.exe bench <MB> one` repete a medição. Ainda não conferido na tela.

### G6. Varreduras de log e de privacidade

Concluído em 25/12/2026.

- **O que era:** `AgentLogScan` e `AgentPrivacyScan` liam em uma só thread e paravam em 2 minutos. O resultado de arquivo grande saía parcial.
- **Correção:** cada varredura é uma classe derivada de `TBlockLineScanner` (`TLogBlockScanner` e `TPrivacyBlockScanner`). Cada thread guarda só os achados do seu bloco, e a junção segue a ordem do arquivo. O trecho de até 100 linhas com mais ocorrências continua exato quando cruza a fronteira de dois blocos.
- **Limite de 2 minutos:** retirado. A linha de status mostra o percentual do arquivo em leitura; o percentual não vai para o histórico.
- **Contagem parcial, se o usuário quiser:** o botão **Usar contagem parcial** aparece ao lado de **Parar** só durante a contagem. Ele encerra a varredura em curso e segue o diagnóstico com o que foi lido. O relatório avisa até que linha a contagem foi e quantos arquivos ficaram de fora. Se o log e a privacidade forem contados, cada um tem o seu botão no seu momento. **Parar** continua cancelando tudo.
- **Mantido:** teto de 16 MB por linha com aviso (G4), diagnóstico só leitura, e a IA recebe só números e intervalos.
- **Mudou:** só é lido o tamanho que o arquivo tinha no início. Se ele encolher durante a leitura, entra na lista dos não lidos.
- **No leitor do G5:** uma parada no meio da linha que cruza blocos não deixa mais essa linha contada pela metade; e o cancelamento passa a funcionar também com uma só thread.
- **Textos:** 2 novos e 3 alterados, nos 30 idiomas.
- **Aceite:** `BlockScanTest`, 1466 checks, 0 falhas, contra uma cópia do código anterior (`tests/agent/ref`): ANSI, UTF-8, UTF-16 LE e BE, UTF-32 LE; LF, CRLF e CR; blocos de 2 bytes a 2 MB; conteúdo aleatório e com unidades quebradas; linha no teto e acima dele; cancelamento e parcial no meio do arquivo.

Medido neste PC (i5-10210U, 4 núcleos, SSD NVMe), arquivo de 4 GB com 60,9 milhões de linhas, 3 milhões com ERROR, 1,75 milhão com WARN, e-mail e CPF. Arquivo recém-gravado, sem limpar o cache do disco. "Antes" é o código anterior sem o limite de 2 minutos:

| Operação | Antes | Depois |
|---|---|---|
| Varredura de log | 53,5 s | 7,7 s |
| Varredura de privacidade | 126,5 s (o limite cortaria em 120 s) | 33,8 s |

O "antes" foi medido em outra execução, com um arquivo gerado do mesmo modo e de conteúdo igual; os resultados bateram. O pico de memória do leitor novo foi de 46 MB. Em 200 arquivos pequenos, o log levou 203 ms (antes 328 ms) e a privacidade, 157 ms (antes 125 ms). Em UTF-16 e UTF-32 a decodificação ainda disputa memória entre as threads; o resultado foi conferido, a velocidade não foi medida. Não há medição de 50 ou 100 GB.

Teste: `tests/agent/BlockScanTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. `BlockScanTest.exe bench <MB>` repete a medição; `edge`, `enc` e `stop` rodam só um grupo. O botão e o percentual ainda não foram conferidos na tela.

### G7. SQL

Concluído em 25/12/2026. Junto entrou o pedido de consultar log por SQL, como o lnav ("Query Logs Using SQL").

- **O que era:** o SQL lia em uma só thread, montava o texto de cada linha e separava todas as colunas, mesmo as não usadas.
- **Correção:** `TSqlScanner` (`src/uAgentSql.pas`) deriva de `TBlockLineScanner`. Cada thread filtra e agrega o seu bloco, e a junção segue a ordem do arquivo. `src/uAgentSqlRow.pas` separa só as colunas usadas, direto nos bytes da linha. Vale para `SELECT`, `UPDATE`, `DELETE`, `INSERT`, `ALTER` e para o join.
- **Mesmo resultado:** a soma e a média são refeitas na ordem das linhas, então os decimais são idênticos. A ordem dos grupos e o `LIMIT` sem `ORDER BY` também não mudam. Quando a ordenação mistura números e textos, ou tem números muito grandes, a consulta relê o arquivo guardando a ordem exata.
- **Campo entre aspas com quebra de linha:** continua não suportado, como antes: cada linha física é um registro.
- **Mantido:** teto de 16 MB por linha com aviso (G4), cancelamento, limites de grupos e de linhas alteradas, `UPDATE` e `DELETE` só depois de Aceitar.
- **Arquivo sem cabeçalho:** é reconhecido quando a primeira e a segunda linha têm número, data ou IP na mesma coluna. As colunas são `c1`, `c2`, `c3`... e a primeira linha conta como dado. A resposta avisa. Se todas as colunas forem texto, não há como saber: a primeira linha é tratada como cabeçalho. A IA pode mandar `"header":false`; no SQL digitado ainda não há como informar isso.
- **Mudou por causa disso:** um arquivo como `1;Ana;Recife` / `2;Bruno;Natal` antes perdia o primeiro registro, lido como cabeçalho.
- **Log de acesso de servidor web:** formatos Common e Combined (Apache, Nginx). Colunas com os nomes do lnav: `c_ip`, `c_ident`, `cs_username`, `log_time`, `cs_method`, `cs_uri_stem`, `cs_uri_query`, `cs_version`, `sc_status`, `sc_bytes`, `cs_referer`, `cs_user_agent`. A consulta do site do lnav roda sem mudança. A linha fora do formato fica com as colunas vazias, e a resposta diz quantas são. Nesse log, `UPDATE` só altera `line`.
- **Fora:** outros formatos de log (inclusive com o nome do host na frente) e as barras coloridas do lnav.
- **Mudou:** arquivo que não pôde ser lido agora dá erro; antes, a falha de leitura em um arquivo só passava em silêncio.
- **Textos:** 3 novos, nos 30 idiomas.
- **Aceite:** `AgentSqlJoinTest`, 86 checks, 0 falhas. `SqlBlockTest`, 5583 checks, 0 falhas, contra uma cópia do código anterior (`tests/agent/ref/uOldAgentSql.pas`): ANSI, UTF-8, UTF-16 LE e BE, UTF-32 LE; LF, CRLF e CR; blocos de 7 bytes a 2 MB; aspas, linhas em branco, bytes inválidos, conteúdo aleatório, joins, alterações, limites, linha acima do teto e cancelamento.

Medido neste PC (i5-10210U, 4 núcleos, SSD NVMe), sem limpar o cache do disco. CSV de 4,3 GB com 65,6 milhões de linhas; o de 512 MB tem 8,2 milhões:

| Operação | Antes | Depois |
|---|---|---|
| `GROUP BY` com `COUNT` e `SUM`, 4 GB | 352,5 s | 15,4 e 16,1 s |
| `WHERE` com média, 4 GB | não medido (28,5 s em 512 MB) | 13,0 s (1,9 s em 512 MB) |
| `ORDER BY` com as 20 maiores, 4 GB | não medido (47,2 s em 512 MB) | 23,2 s (2,9 s em 512 MB) |
| Join com 200 mil clientes, 4 GB | não medido (33,6 s em 512 MB) | 18,9 s (2,8 s em 512 MB) |
| Consulta do lnav em log web de 512 MB, 4,5 milhões de linhas | não existia | 2,2 s |

O pico de memória foi de 56 MB no `GROUP BY` e de 91 MB no join (antes, 30 MB e 83 MB). Projeção linear, não medição: `GROUP BY` em 100 GB em cerca de 6 a 7 minutos, se o disco mantiver o ritmo. Muitos grupos distintos usam mais memória. UTF-16 teve o resultado conferido, não a velocidade.

**Números grandes, corrigido em 25/12/2026, a pedido:** o SQL tomava como iguais números de 13 dígitos ou mais e muito próximos. `WHERE cnpj = 12345678000190` também trazia `12345678000195`, inclusive em `UPDATE` e `DELETE`.

- **Comparação:** números inteiros são comparados exatamente, com qualquer quantidade de dígitos (CNPJ, cartão, chave de NF-e). Vale para `=`, `<>`, `<`, `>`, `IN`, `BETWEEN`, `CASE` e `ORDER BY`.
- **Agrupamento:** `GROUP BY`, `DISTINCT` e `COUNT(DISTINCT)` usavam 15 dígitos e juntavam números diferentes. Agora cada número tem o seu grupo.
- **Gravação:** um número longo escrito no comando, como `SET chave = 12345678901234567`, mantém todos os dígitos na proposta.
- **Decimais:** a tolerância continua, para que `0.1 + 0.2 = 0.3` seja verdadeiro.
- **Limite que continua:** contas e `SUM`, `AVG`, `MIN` e `MAX` usam `Double`: acima de cerca de 9 quatrilhões (16 dígitos) o resultado é arredondado. Para a maior chave, use `ORDER BY chave DESC LIMIT 1`.
- **Ordenação mais lenta:** `ORDER BY` em coluna que mistura texto e número (por exemplo, CSVs emendados com o cabeçalho repetido) ou com inteiros de 16 dígitos ou mais usa o caminho exato: 38,8 s em 512 MB com cabeçalhos repetidos, contra 2,9 s na coluna só de números.

Teste: `tests/agent/SqlBlockTest.dpr`, executado por `tests\i18ndump\build_tests.cmd` (cerca de 3 minutos). `SqlBlockTest.exe bench <MB>` compara os tempos; `edge`, `rand`, `join`, `change`, `limit`, `web`, `num` e `stop` rodam só um grupo. Os avisos novos ainda não foram conferidos na tela, nem com a IA real.

### G8. Totais por bloco

Concluído em 26/12/2026. Não há texto novo na tela.

- **O que era:** cada consulta de log, de privacidade ou de contagem de texto relia o arquivo inteiro, mesmo sem nenhuma mudança.
- **Correção:** `src/uBlockTotals.pas`. Depois de uma varredura completa, os contadores de cada bloco de cerca de 64 MB e o restante do resultado vão para `fastfile_temp\block_totals`, um arquivo pequeno por tipo de contagem. A consulta repetida relê só a última linha, se ela não tiver quebra. Em log que só cresceu, a leitura segue a partir da última quebra de linha. `FastFileRunBlockScan` faz isso sozinho para quem informa `TotalsKey`; o SQL não informa.
- **Última linha e trecho de 100 linhas:** os totais param sempre na última quebra de linha, então a linha incompleta é contada de novo e pode crescer. As últimas ocorrências são guardadas pela posição, e o trecho com mais ocorrências continua exato quando cruza esse ponto.
- **Quando valem:** mesmo tamanho e mesma data. Se o arquivo ficou maior, valem só se o começo, o fim e as amostras de todos os blocos (4 KB a cada 16 MB) continuam iguais. Em qualquer outro caso, ou em dúvida, o arquivo é varrido inteiro.
- **Por que não a conferência do G3:** ela relê todo o trecho antigo, o que levaria mais tempo que a própria contagem, e não percebe uma troca de mesmo tamanho.
- **Limite conhecido:** se outro programa trocar bytes no meio sem mudar a quantidade, fora das amostras, e o arquivo crescer antes da consulta seguinte, a troca não é percebida. Sem o crescimento, a data denuncia a mudança. Quando é o próprio FastFile que edita, os totais do arquivo são descartados.
- **Não são guardados:** contagem parcial, cancelada ou com linha cortada em 16 MB; arquivo menor que 16 MB; arquivo alterado durante a leitura.
- **Dado pessoal:** só vão para o disco números, posições e hashes. O trecho do log e as amostras mascaradas são relidos do arquivo original. O texto buscado entra só em um hash com chave, e a chave é protegida pelo Windows para o usuário atual.
- **Contagem de texto:** cada texto, com suas opções, tem o seu arquivo. A pasta fica limitada a 300 arquivos e 32 MB; os mais antigos saem primeiro.
- **Falhas:** arquivo de totais corrompido ou pasta sem acesso levam à varredura completa, sem erro para o usuário.
- **Varredura de log:** o laço que procura ERROR, FATAL e WARN passou a usar uma tabela. Sem isso, a compilação nova estava cerca de 45% mais lenta em 512 MB.
- **Aceite:** `BlockTotalsTest`, 9137 checks, 0 falhas, sempre contra a varredura completa: ANSI, UTF-8, UTF-16 LE e BE, UTF-32 LE; LF, CRLF e CR; arquivo que cresceu, encolheu, foi trocado ou mudou no meio com o mesmo tamanho; última linha sem quebra; log aberto por outro programa; mudança durante a leitura; totais corrompidos; cancelamento e parcial. Três defeitos introduzidos de propósito foram detectados pelo teste.

Medido neste PC (i5-10210U, 4 núcleos, SSD NVMe), arquivo de 4 GB recém-gravado, sem limpar o cache do disco. A máquina oscilou muito, por isso a primeira consulta aparece em faixa:

| Operação | Primeira, antes | Primeira, depois | Segunda | Depois de crescer 10 MB |
|---|---|---|---|---|
| Varredura de log | 8,4 a 14,6 s | 11,1 e 12,4 s | 7 e 8 ms | 143 ms |
| Contagem de `ERROR` | 3,0 a 6,4 s | 4,0 a 5,4 s | 8 a 11 ms | 148 ms |
| Varredura de privacidade | 51,7 s (uma medição) | 55,5 e 63,3 s | 10 e 17 ms | 270 ms |

Nessas faixas não dá para afirmar diferença na primeira consulta. A comparação mais estável foi em 512 MB, todo em cache, alternando as versões e com os totais desligados (medianas): log 1,25 s antes e 1,12 s depois; texto 0,44 e 0,45 s; privacidade 4,89 e 4,84 s. Ela mede o leitor, sem o custo de gravar os totais. Os três arquivos de totais somaram 18 KB, e o pico de memória ficou em 47 MB.

Projeção, não medição: em 100 GB, a segunda consulta deve continuar em milissegundos, porque só confere as pontas. A conferência do log que cresceu lê cerca de 6400 amostras: perto de 1 s em SSD e 1 minuto ou mais em disco rígido. A medição não cobre arquivo fora do cache nem disco rígido.

Teste: `tests/agent/BlockTotalsTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`. `BlockTotalsTest.exe bench <MB>` compara os tempos; `enc`, `grow`, `bad`, `stop` e `rules` rodam só um grupo. Ainda não conferido na tela.

### G9. Camada de edições (só com pedido)

Mudar o tamanho de uma linha no começo regrava o arquivo, e no NTFS isso não tem como ser evitado. A ideia é mostrar a edição na hora e consolidar o arquivo depois, em uma passada. Até a consolidação, outros programas veriam o arquivo antigo. É mudança grande em todo o CRUD e fica fora deste ciclo, salvo pedido explícito.

## 7. Macro Python reutilizável

Concluído em 26/12/2026.

- **Como usar:** o painel de macro Python ganhou uma barra com **Receitas...** e **Salvar como receita...**. Depois de Aceitar a macro do agente, ela já está no painel: basta salvá-la. O nome sugerido é a descrição dada pelo agente. Uma macro escrita à mão no painel também pode ser salva.
- **Onde fica:** `%APPDATA%\FastFile\MacroRecipes`, um arquivo de texto UTF-8 por receita. Os outros dados das abas continuam ao lado do executável.
- **O que é gravado:** nome, data e código. O caminho do arquivo de origem não é gravado. Se o nome ou o código parece ter dado pessoal, caminho de arquivo ou o nome do arquivo aberto, um aviso pede confirmação antes de gravar.
- **Reutilizar:** a receita abre no painel e o programa pergunta se deve mostrar a prévia no arquivo aberto. A prévia já executa o código da macro, em até 200 linhas de amostra; por isso só roda com o Sim. Rodar em todas as linhas pede outra confirmação. Com o Não, o código só fica no painel. `Ctrl+Z` traz de volta o que estava no editor. Sem arquivo aberto, nada é executado.
- **Receita com problema:** cada arquivo tem um SHA-256 do conteúdo. Receita corrompida ou editada por fora aparece na lista com (!), mas o código não é mostrado nem aberto; só dá para apagar. A de versão futura também não abre, e não é renomeada nem substituída. O SHA-256 detecta dano e edição, mas não é assinatura: quem recalcular o valor passa.
- **Nome:** o arquivo recebe um nome gerado, então qualquer nome de receita serve, mesmo com caracteres proibidos no Windows. São recusados nome vazio, com quebra de linha ou com mais de 80 caracteres. Nome repetido, sem diferenciar maiúsculas, pergunta se deve substituir.
- **Pasta sem acesso:** mostra a pasta e a mensagem do Windows. A gravação é feita em um arquivo ao lado e trocada no fim, então uma falha mantém a receita anterior.
- **O que o painel já salvava:** só os pedidos recentes à IA (`PyMacroAIRecent.txt`), sem o código. Nada foi duplicado.
- **Corrigido junto:** se o painel de macro já estava aberto, Aceitar uma macro do agente fechava o painel em vez de mostrá-lo.
- **Aceite:** `MacroRecipeTest`, 175 checks, 0 falhas: gravar, listar, abrir, renomear, apagar, reler em outro processo, nome repetido e inválido, arquivo corrompido, cortado, editado, enorme e de versão futura, arquivo em uso ou somente leitura, pasta sem escrita, sem leitura ou que não pode ser criada, e os avisos.

Arquivos: `src/uMacroRecipes.pas`, `src/uMacroRecipesDlg.pas`, `src/MainUnit.pas`. Teste: `tests/agent/MacroRecipeTest.dpr`, executado por `tests\i18ndump\build_tests.cmd`.

### Reforço (26/12/2026)

**Defeito corrigido.** Até a versão 5, o `ScriptEngine` trocava a macro inteira por um filtro de caracteres quando o código continha um padrão como `[^0-9]`, só na execução em todas as linhas. O arquivo saía diferente da prévia, sem erro. Na versão 6, o atalho só vale quando a macro inteira é essa limpeza, e o resultado é o mesmo da prévia. O FastFile também acrescenta um comentário ao código enviado, que desliga o atalho nos motores antigos (painel e Tail).

**Arquivos gigantes.** O motor lê o arquivo uma vez, do início ao fim, em blocos de 4 MB, sem depender do índice na execução completa. Antes, acima de 2 GB, copiava até 266 KB por linha para achar a próxima quebra. Medido em um arquivo de 376 MB com índice esparso, linhas de 94 bytes, em `ScriptEngine.py` (a versão 5 foi medida em 400 mil linhas nas três primeiras macros):

| Macro | Versão 5 | Versão 6 |
|---|---|---|
| Maiúsculas | 4 MB/s | 37 MB/s |
| Filtro de linhas | 4 MB/s | 125 MB/s |
| Um campo + `re.sub` | 4 MB/s | 20 MB/s |
| Só os dígitos da linha | 39 MB/s | 198 MB/s |

Não foi medido com arquivo de dezenas de GB nem em disco rígido.

- **Mesmo formato da origem:** codificação (UTF-8, UTF-16, UTF-32 e página de código), marca inicial e quebra de linha. Linha acima de 256 KB não é mais cortada; acima de 256 MB vira erro da linha. Caractere que não existe na codificação é contado e avisado.
- **Resultado inteiro ou nenhum:** grava em `nome.part` e só recebe o nome no fim. Cancelar, erro ou motor encerrado apaga a parte. O programa pergunta nome e pasta, confere o espaço em disco e não aceita o próprio arquivo aberto.
- **Arquivo que mudou:** antes da prévia e da execução, avisa e oferece ler de novo. Log que só cresceu não gera aviso.
- **Prévia:** 80 linhas do início, 60 do meio e 60 do fim. Sem índice válido, usa as primeiras, para não ler o arquivo todo.
- **Motor que para sozinho:** a tela mostrava "processando" para sempre; agora informa o erro. `print()`, `input()` e `exit()` na macro não atrapalham mais a comunicação.
- **Parâmetros:** constante no início da linha, fora de `transform`, com `# @param`: `COLUNA = 2  # @param Número da coluna`. Aceita texto, número, `True` e `False`. Ao abrir a receita, o programa pergunta os valores; **Parâmetros...** faz o mesmo no painel. O valor digitado entra como literal, nunca como código. A IA foi instruída a usar essa forma.
- **Receitas:** descrição, busca, duplicar, exportar uma ou todas e importar. Receita com descrição é gravada na versão 2 do formato; sem descrição, continua na 1. Importar confere o arquivo, não executa e não substitui: nome repetido ganha um número.

**Motor.** `ScriptEngine.exe` versão 6 gerado em `src/data-lake-duckdb-main/dist` e copiado para `src/Build/Win64`. A pasta do motor não está no Git; a versão anterior ficou em `ScriptEngine_v5_backup.py` e `dist/ScriptEngine_v5_backup.exe`. O servidor de download precisa receber a versão 6.

Testes novos: `tests/agent/MacroRunTest.dpr` e `tests/agent/test_script_engine.py` (também roda com o executável, pela variável `SCRIPT_ENGINE_EXE`). Unidade nova: `src/uMacroRun.pas`.

Ainda não conferido na tela: os casos 12F.17 a 12F.32 de `src/DOC_AGENTE_IA_CHECKLIST_TESTES.md`.

---

## Deixar para depois

- G9. Camada de edições com consolidação posterior.
- Agente que grava sozinho, sem Aceitar.
- Diagnóstico que edita.
- JOIN completo, pivot e SQL com subconsulta.
- Dezenas de formatos oficiais de log.
- Timeline por thread no estilo lnav.
- Chat genérico no lugar das ferramentas locais.

O nicho continua sendo arquivo de produção enorme, leitura por índice e escrita só depois da revisão.

---

## Restrições para qualquer evolução

- Trabalhar sobre índice, amostra e janela; nunca mandar o arquivo inteiro à IA.
- Índice só vale se descrever o arquivo atual (caminho, tamanho e data). Na dúvida, ler desde o início ou recusar; nunca adivinhar a posição da linha.
- Em arquivo gigante, falha ou cancelamento no meio de uma gravação devolve o arquivo original.
- Diagnóstico permanece só leitura.
- Agente permanece com Aceitar.
- Registrar todo texto novo nos 30 idiomas.
- Ao concluir um item: marcar o checklist, atualizar o andamento no resumo e recompilar Win64.

## Documentos relacionados

- `Docs/EVOLUCOES_SUGERIDAS_FASTFILE.md`
- `Docs/LNAV_INSIGHTS_FASTFILE.md`
- `src/DOC_AGENTE_IA_CHECKLIST_TESTES.md`

---

## Pendências menores e notas

- Restos do G8, só com pedido: conferir na tela a segunda consulta e o log que cresceu; medir com o arquivo fora do cache e em disco rígido.
- Restos do G7, só com pedido: conferir na tela os avisos de arquivo sem cabeçalho e de log web, e a IA real usando essas colunas; informar "sem cabeçalho" no SQL digitado; medir UTF-16; outros formatos de log.
- Restos do G6, só com pedido: conferir na tela o botão e o percentual; medir UTF-16.
- Restos do G1, só com pedido: dividir por padrão chama PtrAt a cada byte (provavelmente muito lento em arquivo grande, não medido).
- Restos do G2, só com pedido: conferir na tela a edição que aumenta um arquivo grande; o caminho em blocos sem espaço livre não foi exercitado com o disco cheio.
- Resto do item 7: conferir na tela os casos 12F.17 a 12F.32 do checklist de testes; publicar o `ScriptEngine.exe` versão 6 no servidor. Ficaram para depois: receitas na aba Tail, várias receitas em sequência ou em vários arquivos, e bloquear o acesso da macro a disco e rede.

---

## Próxima sessão

O ciclo terminou com o item 7. O que sobrou está em "Deixar para depois" e em "Pendências menores e notas", e só entra com pedido. O prompt usado no item 7 está no histórico do git (commit 30eb2a5).
