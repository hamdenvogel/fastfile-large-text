# FastFile Professional - Roadmap comercial

**Versao atual: 3.0.5.333 (02/01/2027).**

O documento completo e mantido em
[src/ROADMAP_COMERCIAL_FASTFILE.md](src/ROADMAP_COMERCIAL_FASTFILE.md).
A entrega **3.0.5.333** abre as pastas do OneDrive, do Dropbox e do Google Drive e pergunta antes de baixar arquivos que estão só na nuvem.
A entrega **3.0.5.332** acelera o FastMerge em arquivos pequenos e o envio de textos longos à IA.
A entrega **3.0.5.331** refaz excluir linhas repetidas e extrair textos frequentes para arquivos de qualquer tamanho, e acelera descaracterizar e a contagem em UTF-16.
A entrega **3.0.5.330** corrige as rotinas que gravam: dividir acima de 4 GB, substituir tudo e dividir por padrão, e acelera excluir, editar e mesclar linhas.
A entrega **3.0.5.329** traduz as últimas mensagens que apareciam em inglês em todos os idiomas.
A entrega **3.0.5.328** traz mensagens de erro curtas e traduzidas, log de todas as abas e janelas (Ajuda > Ver log), comandos bloqueados durante cada tarefa, com Cancelar, e arquivos de configuração recriados quando faltam. Também corrige a perda do começo de uma linha ao excluir, editar ou mesclar em arquivos acima de 128 MB, e acelera a exclusão de linhas.
A entrega **3.0.5.327** é interna: scripts para compilar um teste e para rodar os testes do FastMerge em paralelo.
A entrega **3.0.5.326** é interna: teste de colar um caminho nos campos de arquivo do FastMerge.
A entrega **3.0.5.325** faz o mesmo Esc valer por mais que a rede demore a responder.
A entrega **3.0.5.324** corrige o Esc nos campos de arquivo do FastMerge: logo depois de digitar, ele desiste da lista de sugestões em vez de fechar a aba.
A entrega **3.0.5.323** guarda a lista de arquivos já comparados ao lado do programa, e não mais em `fastfile_temp`.
A entrega **3.0.5.322** tira de `fastfile_temp` também o histórico de edições e os `.delta`, que passam a ficar ao lado do programa.
A entrega **3.0.5.321** guarda as sessões salvas em `fastfile_sessions`, ao lado do programa; limpar `fastfile_temp` não as apaga mais.
A entrega **3.0.5.320** guarda todas as preferências (`.ini`) ao lado do programa; limpar `fastfile_temp` não as apaga mais.
A entrega **3.0.5.319** é interna: os testes do FastMerge não compartilham mais preferências entre execuções.
A entrega **3.0.5.318** faz a tela do FastMerge voltar exatamente ao lugar de antes ao desfazer uma gravação perto do começo ou do fim do arquivo.
A entrega **3.0.5.317** explica os botões e campos de todas as telas em um cartão e leva as opções de exibição para Preferências.
A entrega **3.0.5.316** copia o texto selecionado do FastMerge em segundo plano, sem travar a tela.
A entrega **3.0.5.315** marca cada diferença no mapa de posição do FastMerge; o clique vai à linha exata.
A entrega **3.0.5.314** completa os caminhos dos arquivos do FastMerge durante a digitação.
A entrega **3.0.5.313** faz o mapa de posição do FastMerge rolar arrastando, com saltos mais rápidos.
A entrega **3.0.5.312** mantém o cursor do FastMerge na mesma diferença depois de salvar.
A entrega **3.0.5.311** corrige as cores do FastMerge com skin e o foco ao abrir uma sessão.
As entregas **3.0.5.307** a **3.0.5.310** trazem ao FastMerge as setas entre os painéis, a revisão antes de salvar, as sessões, as diferenças revisadas e o aviso de arquivo alterado no disco.
A entrega **3.0.5.306** põe texto nos botões do FastMerge e marca o lado com alterações por salvar.
A entrega **3.0.5.305** abre o FastMerge sem nada selecionado e traz a opção de limpar a seleção.
A entrega **3.0.5.304** faz o FastMerge mostrar as mesmas diferenças do WinMerge.
A entrega **3.0.5.303** permite editar várias linhas selecionadas de uma vez, também em
arquivos enormes de abertura instantânea. A entrega **3.0.5.302** ajusta o programa inteiro a janelas pequenas, a partir de
800x600. A entrega **3.0.5.301** traz a conversão de codificação e fim de linha de vários
arquivos ou de uma pasta, com prévia, cópia `.bak` e relatório. A entrega
**3.0.5.300** traz a codificação e o fim de linha padrão para arquivos
novos e a conversão em segundo plano com aviso de perda. As entregas internas
**3.0.5.292-299** cobrem o FastMerge, os arquivos recentes, dividir e mesclar,
Localizar, Filtro e a barra personalizável. A entrega **3.0.5.291** traz o diff de dois arquivos com mesclagem, para
arquivos de qualquer tamanho. As entregas internas **3.0.5.281-290** cobrem a contagem exata na abertura
instantânea, o Desenvolvedor IA, o histórico das execuções de IA, as contagens
locais de log e privacidade, o SQL com join, a proteção de arquivos gigantes,
as varreduras paralelas, F7/F8 em Comparar e as receitas de macro Python.
**3.0.5.275-280** cobrem UTF-16 LE fiável, toggles da
ribbon com face ON suave, coluna de sessão em Recent Files, Fechar todas,
seleção/marcadores suaves, zoom por aba e Shift+intervalo. **3.0.5.270-274**
cobrem o Search Dock em acordeão, o menu **Mais** só com painéis abertos,
diálogos RTL clicáveis e a navegação First/página após Último. **3.0.5.269**
amplia a interface para 30 idiomas. **3.0.5.266-268** cobrem o guia mais baixo
e o ícone de Ler no campo do caminho. **3.0.5.262-265** cobre os 28 idiomas e
os próximos passos por atividade. **3.0.5.255-261**, **3.0.5.250-254**,
**3.0.5.245-249** e **3.0.5.240-243** permanecem no histórico do documento
completo.

Este acesso na raiz aponta para a fonte unica do roadmap, evitando duas
copias divergentes. Veja tambem o [README](README.md) e o
[historico de implementacoes](src/CHANGELOG_IMPLEMENTACOES.md).
