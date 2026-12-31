# Premissas do FastFile

Valem para toda tarefa, tanto funcionalidades novas quanto correções e ajustes. Todas têm o mesmo grau de importância.

## Durante o trabalho

1. **Arquivos de qualquer tamanho (50 GB, 200 GB, ilimitado).** O foco do produto é o CRUD de arquivos com eficiência, rapidez e qualidade. Toda funcionalidade deve funcionar com qualquer tamanho, responder muito bem e nunca travar.
2. **30 idiomas.** Tudo deve ser traduzido para os 30 idiomas suportados, com a codificação de caracteres correta em todos eles. Procedimento: `Docs/REGRA_TRADUCAO_30_IDIOMAS.md`.
3. **Responsividade.** As telas detectam a resolução do Windows (800x600, 1024x768, etc.) e se ajustam automaticamente, de forma dinâmica e fluida, sem cortar nem sobrepor nenhum componente.
4. **Padrão visual.** Toda tela criada ou ajustada segue o padrão do projeto (botões, layouts, etc.); nenhuma pode ficar diferente das outras.

## Ao terminar cada trabalho

Faça estes passos sem esperar que sejam pedidos.

5. **Version history.** Atualize `miVersionHistoryClick` (`src/MainUnit.pas`) com tudo o que foi implementado recentemente, fazendo um merge para não duplicar o que já está lá e diluindo os updates nas versões internas. Atualize `src/CHANGELOG_IMPLEMENTACOES.md` de acordo.
6. **Versão e help.** Atualize `APPLICATION_VERSION` em `src/UnConsts.pas` e o help (F1) do sistema.
7. **Documentos e projeto.** Atualize:
   - `README.md`
   - `ROADMAP_COMERCIAL_FASTFILE.md` (o da raiz)
   - `DOCUMENTACAO_MODELOS_IA.md` (o da raiz)
   - `src/DOC_ZS_ATALHOS.md`
   - `src/FastFile.dproj`: `VerInfo_MajorVer`, `VerInfo_MinorVer`, `VerInfo_Release`, `VerInfo_Build` e as versões em `VerInfo_Keys`, iguais a `APPLICATION_VERSION`.
8. **Commit e push.** Sempre que terminar, faça commit e push, assinando tudo somente no nome do usuário (a identidade configurada no git), sem linha `Co-Authored-By` nem outra atribuição ao Claude.
