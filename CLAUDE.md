# Premissas do FastFile

Valem para toda tarefa, tanto funcionalidades novas quanto correções e ajustes. Todas têm o mesmo grau de importância.

## Durante o trabalho

1. **Arquivos de qualquer tamanho (50 GB, 200 GB, ilimitado).** O foco do produto é o CRUD de arquivos com eficiência, rapidez e qualidade. Toda funcionalidade deve funcionar com qualquer tamanho, responder muito bem e nunca travar.
2. **30 idiomas.** Tudo deve ser traduzido para os 30 idiomas suportados, com a codificação de caracteres correta em todos eles. Procedimento: `Docs/REGRA_TRADUCAO_30_IDIOMAS.md`.
3. **Responsividade.** As telas detectam a resolução do Windows (800x600, 1024x768, etc.) e se ajustam automaticamente, de forma dinâmica e fluida, sem cortar nem sobrepor nenhum componente.
4. **Padrão visual.** Toda tela criada ou ajustada segue o padrão do projeto (botões, layouts, etc.); nenhuma pode ficar diferente das outras.
5. **Configurações ao lado do executável.** Todo arquivo de configuração (`.ini`, etc.) fica no mesmo diretório do executável.
6. **Configurações recriadas quando faltam.** A aplicação funciona mesmo que algum desses arquivos, ou todos, não existam: ela os recria com os valores default. Esses valores são os mesmos da tela de preferências do menu de opções (`src/uPrefsDialog.pas`, `src/uUserPrefs.pas`), e toda configuração nova segue essa integração.
7. **Mensagens de "carregando".** Todas usam o padrão existente em `src/uSmoothLoading.pas` (`TfrmSmoothLoading`, `pbProgressBar`, etc.): assíncronas, com progresso e opção de cancelar.
8. **Nunca travar.** Todo processamento usa rotinas assíncronas. A tela continua visível, acessível e respondendo durante qualquer rotina, inclusive ao alternar com janelas de outras aplicações e ao ser reativada.
9. **Eventos bloqueados durante o processamento.** Enquanto uma rotina executa, os demais eventos (`onClick`, scroll, etc.) não podem ser acionados, para não interferir nela. Isso não contraria a premissa 8: a janela continua respondendo e o cancelar continua funcionando.
10. **Controle total de erros.** Todo erro é tratado. O usuário nunca vê erros internos (detalhes técnicos, código-fonte, dados sensíveis, etc.), apenas uma mensagem sucinta e padronizada.
11. **Log completo.** Toda funcionalidade tem gerenciamento completo de log, acessível por uma opção "Ver log", sempre no padrão já existente no FastMerge (`TFmLog` em `src/uFastMergeLog.pas`; `LogClick` e `ViewLog` em `src/uDiffMergePanel.pas`).
12. **Testes de qualidade, em segundo plano e sem telas.** Os testes conferem todas as premissas, principalmente (mas não só) a primeira, "Arquivos de qualquer tamanho", e o usuário continua usando o computador enquanto eles rodam.
    - **Qualquer tamanho:** toda rotina que lê ou grava arquivos é testada com arquivos grandes e nos limites: linhas que caem entre duas janelas de leitura, linhas maiores que a janela, posições acima de 2 GB e 4 GB e arquivo vazio ou sem quebra de linha no fim. Para não depender sempre de arquivos enormes, reduza a janela de leitura no teste (`MMFTestViewChunk` em `src/uMMF.pas`).
    - **Conteúdo:** compare o arquivo gravado inteiro com o esperado, byte a byte, e não só o tamanho ou a quantidade de linhas. Inclua as codificações e quebras de linha suportadas.
    - **Demais premissas:** confira também, quando se aplicar, tempo de resposta, cancelamento (o arquivo original fica intacto), erros, log, os 30 idiomas e as resoluções de tela.
    - **Confiáveis:** o teste de uma correção tem de falhar sem ela. Falha ocasional é investigada até a causa, e não apenas repetida até passar. Diga sempre o que não foi testado.
    - **Rápidos e eficientes:** cada teste termina no menor tempo possível, sem perder qualidade: sem esperas fixas, sem repetir preparação cara e com arquivos enormes esparsos ou janelas reduzidas em vez de gravar dezenas de GB. Meça o tempo e corrija o que estiver lento.
    - **Sem executáveis sobrando:** o executável de um teste, com os arquivos da compilação dele, é apagado assim que o teste passa sem erros. Enquanto o teste falha ou está sendo ajustado, o executável fica. Os scripts já fazem isso (`-KeepExe` mantém).
    - **Sem arquivos de teste sobrando:** todo arquivo criado ou usado só pelos testes (um arquivo de 4 GB, por exemplo, com as cópias, os temporários e as pastas dele) também é apagado no fim, depois que os testes passam, para não ocupar espaço no HD à toa. O teste usa uma pasta só dele, apaga cada arquivo grande assim que não precisa mais dele e apaga a pasta ao terminar; os scripts apagam o que restar, mesmo se o teste falhar ou for interrompido. Ao final do trabalho, confira que nada sobrou. Nunca apague arquivos do usuário.
    - **Pontuais:** cada demanda roda só os testes do que ela pode afetar, e não a suíte completa. `tools/run_tests.ps1 -Changed` escolhe pelas units alteradas (`-List` só mostra a escolha; `-Since <commit>` compara com outro ponto).
      - Mudança em unit comum (`uMMF`, `uTextEncoding`, `uFastLineSearch`, `uI18n`, etc.): acrescente `-Deep`, que inclui os testes que a usam de forma indireta.
      - Só textos ou documentos: nenhum teste de rotina; se mudou texto da tela, a conferência dos 30 idiomas.
      - **Suíte completa: só quando o usuário pedir explicitamente.** Antes de entregar uma versão a clientes, ou depois de mudança grande em unit comum, sugira rodá-la e espere a resposta; não rode por conta própria.
      - Diga no fim quais testes rodaram e o que ficou de fora.
    - Rode os testes de forma assíncrona, com `tools/run_tests.ps1` (`-Changed`, ou `-Tests Nome1,Nome2`; sem nada, a suíte completa) ou `tools/run_diffpanel_tests.ps1` (partes do FastMerge).
    - As janelas abrem em uma área de trabalho invisível (`tools/hidden_process.ps1`): não aparecem, não tomam o foco e não usam o teclado nem o mouse do usuário. Testes novos e a conferência do próprio FastFile seguem o mesmo caminho.
    - Só mostre uma janela na tela do usuário se não houver outro jeito, e avise antes.
    - Não ocupe todo o processador: prioridade baixa e poucas execuções ao mesmo tempo, como nesses scripts.

## Ao terminar cada trabalho

Faça estes passos sem esperar que sejam pedidos.

13. **Version history.** Atualize `miVersionHistoryClick` (`src/MainUnit.pas`) com tudo o que foi implementado recentemente, fazendo um merge para não duplicar o que já está lá e diluindo os updates nas versões internas. Atualize `src/CHANGELOG_IMPLEMENTACOES.md` de acordo.
14. **Versão e help.** Atualize `APPLICATION_VERSION` em `src/UnConsts.pas` e o help (F1) do sistema.
15. **Documentos e projeto.** Atualize:
    - `README.md`
    - `ROADMAP_COMERCIAL_FASTFILE.md` (o da raiz)
    - `DOCUMENTACAO_MODELOS_IA.md` (o da raiz)
    - `src/DOC_ZS_ATALHOS.md`
    - `src/FastFile.dproj`: `VerInfo_MajorVer`, `VerInfo_MinorVer`, `VerInfo_Release`, `VerInfo_Build` e as versões em `VerInfo_Keys`, iguais a `APPLICATION_VERSION`.
16. **Commit e push.** Sempre que terminar, faça commit e push, assinando tudo somente no nome do usuário (a identidade configurada no git), sem linha `Co-Authored-By` nem outra atribuição ao Claude.
