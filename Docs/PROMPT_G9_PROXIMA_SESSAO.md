Continue o FastFile (Delphi 10.4.2, Win64), em c:\Hamden\Sistemas\Backend\delphi\delphi10_4_2\FastFile. Responda em português.

ESTADO ATUAL
- Versão 3.0.5.290, commit a27b112, no main e no GitHub. A única alteração local é este arquivo, Docs/PROMPT_G9_PROXIMA_SESSAO.md. Não descarte alterações do repositório.
- Depois da release 3.0.5.290 (256e720) entraram, em 27/12/2026:
  - aa9bbe2: o histórico da sessão mantém o antes/depois quando há filtro de data.
  - 3a73976: no Instant Open, macro Python e Tail usam o índice progressivo; seleção pequena em arquivo de 1 GB ou mais mostra o resultado no painel; o resultado do painel pode ser salvo em arquivo.
  - a27b112: .gitignore das sobras de teste.
- Os testes e o build do a27b112 já foram rodados por mim.
- Os itens 1 a 7 e G1 a G8 de Docs/EVOLUCOES_AI_PENDENTES.md estão concluídos. O próximo é o G9, que o documento marca como "só com pedido": este é o pedido.
- Leia antes de começar: Docs/EVOLUCOES_AI_PENDENTES.md (premissas, G1 a G9, "Restrições para qualquer evolução" e "Pendências menores e notas") e .cursor/rules/i18n-14-idiomas.mdc.

PREMISSAS DO PRODUTO
1. CRUD de arquivos de qualquer tamanho (ex.: 50 GB, 200 GB) com eficiência, rapidez e qualidade.
2. Tudo traduzido nos 30 idiomas, com acentos e codificação corretos.

TAREFA: G9, CAMADA DE EDIÇÕES COM CONSOLIDAÇÃO POSTERIOR
Problema: mudar o tamanho de uma linha no começo regrava o arquivo inteiro (projeção do documento: cerca de 15 min em 100 GB). Objetivo: mostrar a edição na hora, guardá-la com segurança e consolidar o arquivo depois, em uma passada.

NESTA SESSÃO, SÓ O DESENHO. Não altere o código do programa. Pode criar protótipo ou medição fora de src, na pasta temporária.

1. Levantamento. Liste, com arquivo e linha, todas as rotinas que leem ou gravam o arquivo aberto ou dependem do índice: visualização, editar, inserir, apagar, mesclar, substituir, desfazer, busca e filtro, SQL, exportação, dividir, comparar, Tail, macro Python, Agente IA, Diagnóstico IA, Instant Open e totais por bloco. Veja o que já dá para reaproveitar, como uFastLineEdit.pas (FastCommitRanges, os diários e RecoverInterruptedFastEdits), uLineLocator.pas, uProgressiveLineIndex.pas e uBlockTotals.pas.

2. Desenho. Compare no máximo duas ou três alternativas e recomende uma. Defina:
   - A estrutura das edições pendentes: linhas trocadas, inseridas e apagadas, a conversão entre linha mostrada e posição no arquivo, e o uso de memória com muitas edições.
   - O diário em disco: formato, onde fica, quando é gravado e como se recupera após queda do programa ou de energia.
   - A consolidação: quando ocorre (pedido do usuário, ao fechar, em segundo plano), espaço livre necessário, progresso, cancelamento e falha no meio. O arquivo original nunca pode ficar danificado.
   - Mudança externa: o que fazer se outro programa alterar o arquivo com edições pendentes. Nunca aplicar edições sobre um arquivo diferente.
   - Desfazer/refazer e histórico da sessão.
   - UTF-8, UTF-16, CRLF/LF, linha muito longa e última linha sem quebra.
   - Quando usar a camada e quando manter a gravação direta, que já é rápida perto do fim do arquivo ou quando o tamanho não muda.

3. Comportamento de cada função com edição pendente. Para cada rotina do levantamento, escolha: enxerga as edições, consolida antes ou recusa com aviso. Nenhuma pode ler o arquivo antigo em silêncio.

4. O que o usuário vê: aviso de edições pendentes, Consolidar agora, Descartar, e o que acontece ao fechar o arquivo ou o programa. Deixe claro que outros programas veem o arquivo antigo até a consolidação.

5. Etapas de implementação. Divida em partes pequenas, cada uma útil e segura sozinha, com o seu teste e os riscos. Compare sempre o resultado consolidado, byte a byte, com a gravação direta de hoje. Inclua queda simulada em cada ponto da consolidação.

6. Medição. Meça quanto custa hoje editar uma linha no começo, com arquivo de teste gerado, para servir de base. Informe o tamanho usado e separe o medido do projetado.

Entregue o desenho em Docs/G9_CAMADA_DE_EDICOES.md, com link a partir da seção G9 de Docs/EVOLUCOES_AI_PENDENTES.md. Não marque o G9 como [x]. No fim, liste as decisões que dependem de mim, com a sua recomendação em cada uma, e espere a minha aprovação antes de implementar.

REGRAS DO CÓDIGO (valem para o desenho e para a implementação futura)
- Diagnóstico é só leitura; o agente só grava após Aceitar. Nunca envie o arquivo inteiro à IA.
- Use índice e totais só se descreverem o arquivo atual (caminho, tamanho e data). Na dúvida, leia desde o início ou recuse.
- Falha ou cancelamento no meio de uma gravação devolve o arquivo original.
- Rotina nova que altera um arquivo do usuário chama BlockTotalsDrop (src/uBlockTotals.pas).
- Texto novo de UI entra nos 30 idiomas. Confira com o dump de tests\i18ndump e com gen_extra_i18n.py --check --runtime.
- MainUnit.pas e uTailMacro.pas estão em LF; os demais fontes, em CRLF. uI18n.pas e MainUnit.pas são UTF-8 com BOM. Preserve isso. Para patches de várias linhas, use um arquivo .py.
- Em Delphi, o literal #128 é lido como o sinal de euro: compare com Ord(C) < 128.
- Unit nova entra em src/FastFile.dpr e em src/FastFile.dproj.
- Não grave dados pessoais nem caminhos do usuário sem avisar antes. O diário de edições terá conteúdo do arquivo: trate isso no desenho.

TESTES E BUILD (quando a implementação for aprovada)
- Rode todos os testes de build_tests.cmd em segundo plano e o tools\build_main.cmd. Antes, remova a variável NoDefaultCurrentDirectoryInExePath, use o caminho completo do .cmd e confira o rc.
- Use filas simultâneas, cada uma com pastas próprias de exe e dcu, e o AiServerTest em fila separada. Teste novo entra em build_tests.cmd.
- Se um teste falhar, trate primeiro como efeito da sua alteração.
- Não meça desempenho enquanto a suíte roda.

FORA DO ESCOPO
- Não refaça o que está [x]. Não faça os outros itens de "Deixar para depois": agente que grava sem Aceitar, diagnóstico que edita, JOIN completo, pivot, subconsulta, outros formatos de log, timeline por thread e chat genérico.
- Também ficam de fora os restos de G1 (incluindo "Dividir por padrão"), G2, G6, G7, G8 e do item 7. Se algum atrapalhar o G9, aponte no desenho, sem corrigir.

GIT E PASTAS
- Não faça commit, push nem apague arquivos, pastas ou branches sem eu pedir. Pode apagar os arquivos temporários que você criar.
- Quando eu pedir commit, assine só no meu nome, sem linha de coautoria do Claude.
- Deixe como estão tests\i18ndump\g2edit, tests\i18ndump\g4long e a branch item7-macro-recipes.
- src/data-lake-duckdb-main (ScriptEngine.py e dist\ScriptEngine.exe, versão 6) fica fora do Git. Não apague nem recompile sem necessidade.
- Não mude o número da versão nem a Version History sem eu pedir.

PENDENTE COMIGO (não é tarefa sua)
- Publicar o ScriptEngine.exe versão 6 no servidor de download, se ainda não foi publicado.
- Conferir na tela a Version History, a ajuda F1 em alguns idiomas, os casos 12F.17 a 12F.32 de src/DOC_AGENTE_IA_CHECKLIST_TESTES.md e as mudanças de 27/12: filtro de data no histórico, macro e Tail no Instant Open, e salvar o resultado do painel.
