# Evoluções sugeridas para o FastFile

**Data:** 23 de dezembro de 2026
**Versão de referência:** FastFile Professional 3.0.5.280
**Natureza:** sugestões de produto. Não é especificação de build.

---

## Resumo

O FastFile já abre, filtra, edita e automatiza arquivos de vários GB sem carregar tudo na RAM. O que falta está em quatro frentes: virar produto vendável, fechar fluxos de log e CSV de produção, aumentar a confiança em ambiente corporativo e manter o código evolutivo.

## O que já existe (não refazer)

- Bookmarks, filtro, sessão por arquivo e modo somente leitura.
- Aviso de arquivo alterado no disco antes de gravar.
- Ordenação CSV por coluna, com os nomes das colunas fixos no cabeçalho da lista.
- Extração de colunas no editor de linha.
- Abertura instantânea (Zero Scan) e Shift+End para ir à última linha.
- Destaque de ERROR/WARN e prévia JSON na própria lista.
- Diagnóstico IA somente leitura, agente que só grava após Aceitar e anonimização com prévia.
- Interface em 30 idiomas, com árabe e hebraico da direita para a esquerda.

---

## Prioridade sugerida

| Ordem | Evolução | Seção |
|---|---|---|
| 1 | Corrigir a validação do certificado na chamada de IA | 4.1 |
| 2 | Instalador, assinatura de código, site e benchmarks | 1 |
| 3 | Abrir trecho do arquivo e abrir `.gz` | 2 |
| 4 | Extração do `MainUnit` e regressão automática | 5 |
| 5 | Campos de log e histograma | 2 |
| 6 | Join de CSV e exportação de colunas | 3 |
| 7 | IA local ou gateway configurável | 4.2 |

---

## 1. Embalar para vender

O motor já compete com editores de arquivo enorme. Sem instalador, assinatura e prova pública, cada recurso novo fica só na ferramenta interna.

- **Instalador** (Inno Setup): EXE, skins, atalhos, desinstalação limpa e associação opcional de `.log` e `.txt`.
- **Assinatura Authenticode:** sem ela o SmartScreen alerta ou bloqueia a primeira instalação.
- **Trial e licença**, usando o hardware ID que já existe em `unHardwareInformation`.
- **Política de privacidade** publicada.
- **Site alinhado à versão atual:** o `Docs/website-en/SITE_HANDOFF.md` ainda se refere à 3.0.5.274.
- **Benchmarks de 1, 5 e 10 GB** (abrir, filtrar, substituir tudo), com máquina e método publicados.

## 2. Fluxos de log

| Evolução | Por que importa |
|---|---|
| **Abrir um trecho ou as últimas N linhas** | A abertura instantânea já evita a contagem inicial; falta escolher o intervalo e trabalhar só nele. |
| **Abrir `.gz` e `.bz2`** | Log rotacionado chega compactado. Primeira fase: descompactar para um temporário e abrir. |
| **Formato de log e campos** | Detectar syslog, access log, JSONL ou linha iniciada por data; filtrar por nível, hora e origem. |
| **Histograma temporal** | Mostra picos de ERROR/WARN em arquivos grandes; um clique leva à linha. |
| **Prévia XML na área visível** | A prévia atual trata JSON, mas não XML. |

Tudo deve operar sobre o índice e a janela visível, sem gravar nada sem revisão.

## 3. CSV para analista e DBA

- **Join simples** de dois CSV por uma chave, em streaming e com prévia.
- **Exportar as colunas escolhidas** para um arquivo novo, sem alterar o original. A extração hoje fica no editor de linha.

Pivot completo e preenchimento automático ao estilo Excel podem esperar.

## 4. Confiança em empresa

### 4.1 Validação do certificado na chamada de IA

Em `src/uFastFileAIClient.pas`, a requisição HTTPS ao gateway de IA usa sempre a opção `INTERNET_FLAG_IGNORE_CERT_CN_INVALID`. Com ela, um certificado válido emitido para **outro** domínio é aceito, o que facilita a interceptação do que é enviado à IA.

A opção foi colocada para tolerar proxies e antivírus que inspecionam o tráfego.

**Sugestão:** validar o nome do certificado por padrão. Se algum cliente precisar da tolerância, oferecê-la como opção explícita, desligada, com aviso na tela.

### 4.2 IA local

O endereço do gateway é fixo (`FASTFILE_AI_GATEWAY_HOST`, em `src/UnConsts.pas`). Empresas que não enviam dados de produção para a nuvem precisam de:

- endereço configurável (Ollama ou gateway interno);
- limite de linhas e caracteres visível antes do envio.

## 5. Manutenção do código

`src/MainUnit.pas` tem cerca de 72 mil linhas. Em agosto de 2026 eram cerca de 42 mil. É o maior risco técnico.

Extrair por blocos, mantendo `frmMain` como orquestrador:

1. Tail e macro Python.
2. Script Engine.
3. CSV (modo, ordenação e cabeçalho).
4. Barra Ler e layout.
5. Ligação com o Assistente e o Agente.

Junto com isso, uma regressão mínima em Win64 após cada build: abrir um arquivo de teste, ir a uma linha, filtrar, substituir tudo, cancelar e fechar sem deixar `temp.txt`.

O changelog cita testes em `tests/`, mas na cópia local não foram encontrados projetos nem scripts nessa pasta. Vale confirmar se estão versionados.

## 6. Deixar para depois

- LSP, outline, abas como em IDE e realce de sintaxe no arquivo inteiro.
- Linha do tempo por operação ou thread, no estilo do lnav.
- Pivot completo de CSV.
- Reescrita do formulário em MVVM.
- Modo de linha de comando completo.

Essas ideias empurram o produto para editor geral. O nicho é arquivo de produção enorme, edição segura, Python e IA com aceite.

---

## Restrições para qualquer evolução

- Trabalhar sobre índice e janela; nunca carregar o arquivo inteiro.
- Manter a revisão antes de gravar.
- Registrar todo texto novo nos 30 idiomas.

## Documentos relacionados

- `src/ROADMAP_COMERCIAL_FASTFILE.md`
- `src/MELHORIAS_FASTFILE.md`
- `Docs/COMPETITIVE_LANDSCAPE_FASTFILE.md`
- `Docs/EMEDITOR_COMPETITIVE_FASTFILE.md`
- `Docs/LNAV_INSIGHTS_FASTFILE.md`
- `Docs/ONEDRIVE_INTEGRACAO_FASTFILE.md`
