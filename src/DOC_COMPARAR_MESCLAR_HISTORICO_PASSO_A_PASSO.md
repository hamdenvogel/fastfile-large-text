# FastFile — FastMerge e histórico da sessão (guia passo a passo)

Este documento descreve, em sequência, como funcionam o diff entre dois ficheiros, a colorização nas listas, a aplicação da **mesclagem** em disco e a pré-visualização do registro da sessão na aba do histórico.

**Unidades principais:** `uHugeDiff.pas` (motor do diff), `uDiffMergeView.pas` (os dois painéis), `uDiffMergePanel.pas` (barra, menus, gravação), `uDiffVersions.pas` (outras versões do arquivo), `uFastMergeUI.pas` (aba FastMerge), `uCompareMergeUI.pas` (aba do histórico), `uFileSessionHistory.pas`.

---

## Parte A — Abrir as abas e carregar dados

### Passo 1 — Duas abas, dois botões

- **FastMerge** (**Ctrl+Alt+H**): comparação e mesclagem no estilo do WinMerge, com as diferenças nos mesmos lugares (Partes B, C e E). O nome é igual nos 30 idiomas.
- **Histórico da sessão** (**Ctrl+Shift+H**): registro da sessão e pré-visualização do arquivo com cores (Parte D).

As duas ficam na barra principal e em **Ferramentas → Dividir / mesclar**. Com a aba já aberta, o botão só volta para ela; para fechar, use o **X** da aba.

### Passo 2 — Arquivos preenchidos

O lado **esquerdo** recebe o arquivo aberto na janela principal (`edtFileName`). O **direito** recebe o último arquivo comparado com ele, se ainda existir. Se os dois somarem até 256 MB, a comparação começa sozinha ao abrir a aba.

Qualquer outro par pode ser escolhido: digitar o caminho e Enter, **Procurar...**, ou arrastar um ou dois arquivos sobre os painéis.

O botão **▼** de cada lado mostra: arquivos já comparados, arquivos parecidos na mesma pasta (`.bak`, cópias, datas, "v2") e arquivos com histórico da sessão. A lista de comparados fica só no computador (`fastfile_temp\DiffPairs.txt`) e pode ser limpa no mesmo menu.

---

## Parte B — Comparar arquivos de qualquer tamanho

1. `THugeDiff.Start` lê os dois arquivos em blocos, em uma thread, sem carregá-los inteiros na memória.
2. Trechos iguais são comparados por bytes. Nas diferenças entram Myers e âncoras de linhas únicas, em janelas que crescem conforme a necessidade.
3. Ficam na memória só os **blocos diferentes** e uma marca (linha, posição) a cada ~1 MB. A tela lê do disco apenas as linhas visíveis.
4. As diferenças já encontradas podem ser vistas durante a comparação. **Parar** mantém a parte comparada.
5. Acima de 4 milhões de blocos, os vizinhos são agrupados, e a linha de estado avisa.

**Opções:** espaços (comparar, ignorar quantidade, ignorar todos), linhas em branco, maiúsculas, tipo de quebra de linha, números e linhas que casam com uma expressão regular. A expressão não é guardada entre sessões, para não esconder diferenças sem querer.

---

## Parte C — A tela

- Mapa de posição à esquerda: clicar leva ao ponto do arquivo.
- Dois painéis com números de linha e divisória móvel. Embaixo, a linha atual dos dois lados.
- Cores: amarelo = diferença, vermelho = diferença atual, cinza = linha inexistente deste lado, claro = palavras alteradas, laranja = linha sem par, verde = cópia ainda não gravada, azul claro = bloco movido, rosa = conflito (três vias).
- **Ao comparar**, nada fica selecionado: todas as diferenças aparecem em amarelo até você clicar ou navegar. **Opções → Ir para a primeira diferença ao comparar** muda isso. **Limpar seleção** (Opções ou botão direito) tira a seleção.
- **Barra:** ▲ Anterior, **2 / 15 ▾** (posição; leva à primeira ou à última), ▼ Próxima, Copiar para a esquerda, Copiar para a direita e **Copiar mais ▾** (copiar e ir para a próxima, só as linhas selecionadas, tudo). A linha de estado explica o botão sob o mouse.
- **Setas entre os painéis:** ◄ e ► copiam a diferença ao lado com um clique; ✕ desfaz aquela cópia; ✓ marca como revisada.
- **Revisar antes de salvar:** a lista mostra antes e depois de cada alteração; o que for desmarcado continua pendente. Liga e desliga em **Opções**.
- **Espaço:** marca a diferença como revisada e vai para a próxima. No menu **2 / 15 ▾**: ocultar as revisadas e limpar as marcas.
- **Ferramentas > Salvar sessão / Abrir sessão:** guarda a comparação e as decisões em um arquivo `.ffmerge` para continuar depois, sem comparar de novo. Os arquivos comparados não podem ter mudado.
- **Aviso amarelo:** um dos arquivos mudou no disco depois da comparação. **Comparar de novo** ou **Ignorar**.
- **[Modificado] – arquivo**, acima de um lado: ele tem alterações ainda não salvas. Some ao salvar ou desfazer.
- **Legenda** embaixo dos painéis, com a quantidade de cada tipo. Clicar num tipo vai para a próxima diferença dele.
- **Edição no próprio painel:** Enter confirma, Esc cancela, ↑ ↓ confirma e edita a linha seguinte. Edita uma linha por vez; não insere linhas novas.
- **Mostrar só as diferenças** esconde as linhas iguais e deixa 3 de contexto.

| Tecla | Ação |
|-------|------|
| F5 | Comparar |
| F7 / F8 ou Alt+↑ / Alt+↓ | Diferença anterior / seguinte |
| Alt+Home / Alt+End | Primeira / última diferença |
| Alt+← / Alt+→ | Copiar para a esquerda / direita |
| Ctrl+Alt+← / Ctrl+Alt+→ | Copiar e ir para a próxima |
| Ctrl+Z / Ctrl+Y | Desfazer / refazer as decisões e, depois delas, a última gravação |
| Ctrl+S | Salvar os lados alterados |
| Ctrl+F, F3, Shift+F3 | Localizar no lado atual |
| Ctrl+G | Ir para linha |
| Ctrl+A / Ctrl+D | Selecionar tudo / limpar a seleção |
| Enter ou duplo clique | Editar a linha |
| Esc | Cancelar o que estiver em andamento; parado, fechar a aba |

**Desfazer uma gravação:** o arquivo no disco volta à versão anterior e as alterações voltam como não salvas. O programa pergunta antes. Se só bytes foram guardados e o tamanho mudou, desfazer regrava o arquivo e leva um tempo parecido com o de salvar, ou maior; com a versão anterior inteira guardada, é imediato. Vale até fechar a aba ou comparar outros arquivos.

**Limpar** (ao lado de Comparar): recomeça com a tela vazia. Nenhum arquivo muda no disco, mas gravações anteriores não podem mais ser desfeitas.

**Log ▾** (canto inferior direito): operações da sessão, com tempos e resultados. **Gravar o log em arquivo** guarda também em disco.

---

## Parte C2 — Menu Ferramentas

| Ferramenta | O que faz |
|------------|-----------|
| Comparar por chave | Casa os registros pela chave, em qualquer ordem (CSV ou largura fixa). Lista, detalha por campo, filtra e exporta CSV; não mescla. |
| Regras de colunas e valores | Ignora colunas, datas e horas; compara números pelo valor; aceita uma diferença numérica. Valem até fechar a aba. |
| Mesclar por regra | Copia as linhas que contêm um texto ou expressão, por tipo e lado. **Pré-visualizar** conta antes de aplicar. |
| Mesclar em três vias | Usa um arquivo base comum: decide o que só um lado mudou e marca os conflitos. |
| Aplicar patch | Aplica um patch unificado no arquivo da esquerda e grava em outro arquivo. |
| Exportar somente as diferenças | Grava só as linhas diferentes: de um lado, de ambos em um arquivo ou em dois; por tipo; só o texto, com tipo/lado/número, ou CSV. |
| Resumir diferenças com IA | Envia quantidades e uma amostra, depois de você revisar o texto. |

Colunas: número, intervalo (`5-7`) ou nome do cabeçalho. Em largura fixa, posições (`1-10, 25-32`).

A comparação por chave só usa a pasta temporária quando falta memória, e apaga tudo no fim.

---

## Parte D — Aba “Histórico”: memo + lista colorida pelo registro da sessão

### Passo 1 — Registro da sessão em texto

O memo mostra o conteúdo do registro da sessão devolvido por **`FFHistoryJournalPath(caminhoDoFicheiroDeDados)`** (pasta `FastFileSessionHistory`, formato linha com campos separados por `|`).

### Passo 2 — Construir a pré-visualização (`BuildHistoryFilePreview`)

1. Lê-se até um limite de linhas do **ficheiro de dados** atual (streaming, como no diff).
2. Lê-se o **mesmo** ficheiro de registro da sessão linha a linha.
3. Linhas que começam por `#` ou estão vazias são ignoradas.
4. As restantes são **partidas por `|`** (`HistSplitPipeFields`).
5. Consoante a operação (**INS**, **EDT**, **DEL**, **RPLALL**):
   - para **INS/EDT/DEL** atualiza-se um “tag” por **número de linha** indicado no registro da sessão (última ocorrência ganha, ao percorrer em ordem);
   - para **RPLALL** pode marcar-se todas as linhas da pré-visualização com um tipo “bulk” (substituição global).

### Passo 3 — Cores na lista do histórico

Cada item guarda o tag em **`Item.Data`** e **`lvHistFileCustomDrawItem`** usa **`BrushForHistTag`** (esquema de cores **separado** do diff LCS).

**Nota:** os números de linha no registro da sessão são os da **altura da operação**. Depois de muitas inserções ou remoções, a cor por linha pode não refletir com precisão absoluta o estado histórico — é uma **pré-visualização orientada ao log**, não um replay completo do ficheiro.

---

## Parte E — Mesclar e salvar

1. Copiar um bloco, só as linhas selecionadas ou todas as diferenças apenas **marca** a decisão. Nada é gravado até **Salvar**.
2. Ao salvar, o arquivo é gravado em uma única passada: no próprio lugar quando o tamanho não muda, ou com troca de arquivo. Se falhar ou for cancelado antes da troca, o original permanece.
3. Se um arquivo mudou em disco depois da comparação, a gravação é recusada.
4. A codificação e a quebra de linha do destino são mantidas. Se algum caractere não existir nessa codificação, um aviso informa quantas linhas foram afetadas.
5. A gravação entra no histórico da sessão, e a janela principal reabre o arquivo se for o mesmo.
6. Fechar a aba ou o programa com alterações por salvar pede confirmação.

**Durante operações demoradas:** ao comparar, a tela continua livre e uma barra de progresso aparece no rodapé do painel. Ao salvar, salvar cópia, exportar relatório ou localizar, se a operação passar de 0,4 s, aparece o aviso de espera com porcentagem e **Cancelar**. Nos dois casos o botão **Comparar** passa a ser **Parar**.

**Também:** guardar uma cópia `.bak`, salvar o resultado em outro arquivo e exportar as diferenças em HTML ou patch.

**Limite:** uma linha *diferente* com mais de 512 MB interrompe a comparação com um aviso.

---

## Parte F — Ficheiros e constantes úteis

| Ficheiro | Papel |
|----------|--------|
| `uHugeDiff.pas` | Motor: comparação, decisões, desfazer, gravação, relatório |
| `uDiffMergeView.pas` | Desenho dos painéis, rolagem, seleção |
| `uDiffMergePanel.pas` | Comandos, menus, trabalhos em thread |
| `uDiffLegend.pas` | Legenda das cores |
| `uDiffRules.pas` | Regras de colunas e valores |
| `uDiffExport.pas` | Exportação só das diferenças |
| `uKeyDiff.pas` / `uKeyDiffPanel.pas` | Comparação por chave: motor e tela |
| `uPatchApply.pas` | Aplicação de patch |
| `uSaveUndo.pas` | Versão anterior guardada para desfazer uma gravação |
| `uFastMergeLog.pas` | Log das operações |
| `uFastMergeDlgs.pas` | Janelas do menu Ferramentas |
| `uI18nFastMerge.pas` | Textos nos 30 idiomas |
| `uDiffVersions.pas` | Pares comparados e arquivos parecidos |
| `uFastMergeUI.pas` | Aba FastMerge: teclas, idioma e aviso de espera |
| `uCompareMergeUI.pas` | Aba do histórico (ainda contém, escondida, a comparação antiga por faixa de linhas) |
| `uFileSessionHistory.pas` | Caminho e gravação do registro da sessão |
| `uSmoothLoading.pas` | `TEditFileThread.RunEditWait` e histórico de operações de linha |

Constantes típicas: limite de linhas na pré-visualização do histórico no código (`cHistPreviewMaxLines` ou nome semelhante).

---

## Glossário rápido

| Termo | Significado |
|--------|-------------|
| **Bloco** | Trecho seguido de linhas diferentes, com posição e quantidade em cada lado. |
| **Decisão pendente** | Cópia ou edição marcada na tela e ainda não gravada. |
| **CustomDraw** | Desenho manual da linha da lista com cores por `Kind` ou por tag de histórico. |
| **Mesclagem aplicada** | Alterações gravadas no ficheiro escolhido com as mesmas operações que o editor usa. |

---

*Documento gerado para acompanhar o código em `FileReadThread-2\Src`. Alinhar com `CHANGELOG_IMPLEMENTACOES.md` e versão em `UnConsts.pas` quando houver alterações de comportamento.*
