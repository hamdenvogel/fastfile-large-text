# Sempre traduzir para os 30 idiomas

Todo texto novo ou alterado que o usuário vê (captions, hints, mensagens, status, diálogos, itens de menu, ajuda, itens de "O que posso fazer?", legendas de propostas do agente) deve ser registrado nos 30 idiomas no mesmo trabalho, nunca só em inglês ou português.

Idiomas, nesta ordem: EN, PT-BR, ES, FR, DE, IT, PL, PT-PT, RO, HU, CS, JA, ZH-CN, ZH-TW, AR, HE, HI, RU, KO, NL, TR, UK, TH, EL, NB, SV, DA, IS, FI, VI.

Os idiomas AR e HE (da direita para a esquerda) ficam em `src/uI18nRtl.pas`, gerado por `tools/gen_rtl_i18n.py`. Atualize as traduções locais e emita com `python tools\gen_rtl_i18n.py --emit`; não envie código ou textos da aplicação a serviços externos de tradução.

HI, RU, KO, NL, TR, UK, TH, EL, NB, SV, DA, IS, FI e VI ficam em `tools/i18n/*.json`, emitidos offline em `src/uI18nExtra.pas` por `python tools\gen_extra_i18n.py`. Tailandês, grego, norueguês (bokmål, código `nb`), sueco, dinamarquês, islandês, finlandês (`fi`) e vietnamita (`vi`) seguem o mesmo caminho. Hindi usa devanágari e é da esquerda para a direita, assim como os outros treze; não os inclua em `IsRtlLanguage`.

Ao adicionar texto novo, traduza os 14 primeiros com `Set14`, atualize AR/HE e recompile `tests\i18ndump\build.cmd`. Atualize o catálogo com `python tools\gen_extra_i18n.py --catalog`, revise os textos alterados e acrescente as traduções nos quatorze JSON. A impressão SHA-256 deve corresponder ao catálogo revisado. O gerador rejeita entradas ausentes e parâmetros, separadores ou quebras de linha alterados; não preencha lacunas com inglês.

## Como

- No código, use chaves: `TrText('Area.Chave')` ou `Format(TrText('Area.Chave'), [...])`; nunca literal solto na UI.
- Em `src/uI18n.pas` (UTF-8 com BOM), crie ou estenda um procedimento `Add*Translations` com o `Set14` local e registre-o no fim de `FillTranslationDataBody` (antes de `AddTranslationGapFill`). A última registração vence.
- Cada literal Delphi tem no máximo 255 caracteres/bytes: divida com `+`. Apóstrofo vira `''`.
- Mantenha os mesmos `%s`/`%d` em todos os idiomas.
- Itens de `AICaps.Item.*` usam o formato `'Descrição|Exemplo'`.

```pascal
Set14('Agent.Macro.SelectedOnly',
  'selected lines only', 'somente as linhas selecionadas', 'solo las líneas seleccionadas',
  'lignes sélectionnées uniquement', 'nur ausgewählte Zeilen', 'solo le righe selezionate',
  'tylko zaznaczone linie', 'apenas as linhas selecionadas', 'doar liniile selectate',
  'csak a kijelölt sorok', 'jen vybrané řádky', '選択した行のみ', '仅选中的行', '僅選取的行');
```

## Não precisa traduzir

- Textos enviados só para a IA (prompts do agente, saída de ferramentas `error=`/`ok=`), logs e comentários.
- Documentos internos `.md` (escritos em português).

## Antes de terminar

Confira que nenhuma chave nova ficou sem tradução nos 30 idiomas, que o BOM do `uI18n.pas` continua e que nenhum literal passa de 255. Rode `python tools\gen_extra_i18n.py --check` e os testes de localização antes de terminar.
