# Teste temporário de deploy do FastFile no Azure

**Atualizado:** 24 de novembro de 2026  
**Objetivo:** subir o build Win64 (`src\Build\Win64`) em uma VM Windows na nuvem por **algumas horas**, validar se o executável abre e funciona em máquina limpa, e **apagar tudo** para não pagar hora ociosa.  
**Sistema:** FastFile só roda em Windows — a VM precisa ser Windows (cliente ou Server com Desktop Experience).  
**Pasta de origem do build:** `C:\Hamden\Sistemas\Backend\delphi\delphi10_4_2\FastFile\src\Build\Win64`

---

## 1. Por que Azure (e não Contabo) neste cenário

O uso pretendido é:

1. Ligar a máquina por poucas horas.
2. Copiar o pacote, testar, corrigir e subir de novo se precisar.
3. Remover o ambiente.
4. Se um dia precisar de novo, **criar outra** máquina (não manter a anterior “parada”).

| Provedor | Modelo de cobrança | Serve para “algumas horas e apagar”? |
|---|---|---|
| **Azure** | Por segundo/hora enquanto a VM está **ligada**; crédito gratuito US$ 200 / 30 dias | **Sim** — apague o **grupo de recursos** no fim |
| **Kamatera** | Por minuto/hora; apagar zera o compute | **Sim** — alternativa se não quiser conta Azure |
| **Contabo** | Contrato **mensal** (mínimo 1 mês), pago adiantado | **Não** — algumas horas já fecham o mês; cancelar só evita a **renovação** seguinte |

**Regra crítica no Azure:** só **Parar** a VM corta CPU; disco e IP público **continuam** no faturamento. Para zerar: **Excluir o grupo de recursos**.

---

## 2. Especificação recomendada da VM

| Item | Valor |
|---|---|
| Grupo de recursos | `rg-fastfile-test` |
| Nome da VM | `vm-fastfile-test` |
| Região | **Brazil South** (São Paulo) — RDP mais usável do Brasil |
| Imagem | **Windows 11 Pro** (64-bit, Gen 2). Se a assinatura não listar: **Windows Server 2022 Datacenter – Azure Edition** com Desktop Experience |
| Tamanho | **Standard_B2s** (2 vCPU, 4 GiB) |
| Disco do SO | SSD Standard, ≥ 64 GB |
| Autenticação | Usuário + senha (ex.: usuário `fastfile`) |
| Porta | RDP **3389** (idealmente só no seu IP público) |
| Evitar | `B1s` (1 GB RAM) — Windows 11 / Server Desktop fica inutilizável |
| Evitar | imagem **Server Core** — sem área de trabalho |

**Licenciamento Windows 11:** contas trial / free do Azure costumam liberar imagens de cliente Windows para **dev/test**. Em produção corporativa há regras de Multitenant Hosting; para este laboratório de deploy, o trial costuma bastar. Se Windows 11 não aparecer, use Windows Server com Desktop Experience.

**Custo aproximado (referência 2026):** `B2s` + Windows na ordem de **US$ 0,05–0,10/hora** conforme região (Brazil South costuma ser mais cara que East US). Algumas horas cabem no crédito de US$ 200. Confira sempre o [calculador / preços Azure](https://azure.microsoft.com/pt-br/pricing/details/virtual-machines/windows/).

---

## 3. Conta Azure (uma vez)

1. Abra [https://azure.microsoft.com/pt-br/free](https://azure.microsoft.com/pt-br/free) → **Experimente gratuitamente**.
2. Conta Microsoft + telefone + cartão (validação; com crédito e recurso apagado, o uso curto não deve gerar cobrança além do crédito).
3. Portal: [https://portal.azure.com](https://portal.azure.com).
4. Confirme que existe uma assinatura ativa (ex.: **Azure subscription 1** / gratuita).

---

## 4. Criar a máquina virtual

1. Portal → buscar **Máquinas virtuais** → **Criar** → **Máquina virtual do Azure**.
2. Aba **Básico**:

   | Campo | Valor |
   |---|---|
   | Grupo de recursos | Novo: `rg-fastfile-test` |
   | Nome da máquina virtual | `vm-fastfile-test` |
   | Região | Brazil South |
   | Opções de disponibilidade | Nenhuma redundância de infraestrutura necessária |
   | Tipo de segurança | Trusted launch (padrão) |
   | Imagem | Windows 11 Pro **ou** Windows Server 2022 Datacenter Azure Edition (Desktop) |
   | Tamanho | `Standard_B2s` (Ver todos os tamanhos se precisar) |
   | Autenticação | Senha |
   | Nome de usuário | `fastfile` (ou outro) |
   | Senha | ≥ 12 caracteres; anotar em local seguro |
   | Portas de entrada públicas | Permitir selecionadas → **RDP (3389)** |

3. **Discos:** SO SSD Standard.
4. **Rede:** NSG permitindo RDP; se possível restringir ao seu IP.
5. **Revisar + criar** → **Criar** (~3–5 min).
6. Aguarde status **Em execução**.

Opcional: em **Gerenciamento**, configure **desligamento automático** (ex.: 19:00 horário de Brasília) como rede de segurança — ainda assim, no fim dos testes **exclua o grupo de recursos**.

---

## 5. Pacote a enviar (não só o `.exe`)

O FastFile espera recursos **ao lado do executável** (skins, INIs, bitmaps, etc.). Ver também `src/ARQUIVOS_EXTERNOS_FASTFILE.md`.

### 5.1 Pacote mínimo (abrir UI / deploy básico)

Incluir a partir de `src\Build\Win64`:

- `FastFile.exe`
- `ASkin.ini`
- `logo.bmp`
- `texture.bmp`
- `files.xml`
- `folders.xml`
- `FastFileAgent.ini` (se existir)
- pasta `Skins\`

**Não precisa** (para smoke test de abrir o app): `*.rsm`, logs, `AgentHistory`, `fastfile_temp`, pastas de teste/auditoria, `_bridge_test_*`.

### 5.2 Pacote completo (assistente IA / Python / RAG)

Além do mínimo:

- `ConsumerAI.exe`
- `ConsumerRAG.exe`
- `ScriptEngine.exe`
- pastas auxiliares exigidas pelos consumidores (ex.: `fastfile_assistant\`), se o fluxo de IA depender delas

O pacote completo passa facilmente de **~500 MB**. Para as primeiras horas, comece pelo **mínimo**.

### 5.3 Script PowerShell — zip mínimo na Área de Trabalho

Execute no PC de desenvolvimento:

```powershell
$src = "C:\Hamden\Sistemas\Backend\delphi\delphi10_4_2\FastFile\src\Build\Win64"
$dst = "$env:USERPROFILE\Desktop\FastFile_Win64_deploy.zip"

$items = @(
  "FastFile.exe",
  "ASkin.ini",
  "logo.bmp",
  "texture.bmp",
  "files.xml",
  "folders.xml",
  "FastFileAgent.ini",
  "Skins"
)

$temp = Join-Path $env:TEMP "FastFile_deploy_pack"
Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
New-Item $temp -ItemType Directory | Out-Null
foreach ($i in $items) {
  $p = Join-Path $src $i
  if (Test-Path $p) {
    Copy-Item $p (Join-Path $temp $i) -Recurse -Force
  } else {
    Write-Warning "Ausente (ignorado): $i"
  }
}
Compress-Archive -Path "$temp\*" -DestinationPath $dst -Force
Remove-Item $temp -Recurse -Force
Get-Item $dst | Select-Object FullName, @{N='MB';E={[math]::Round($_.Length/1MB,1)}}
```

Resultado esperado: `Desktop\FastFile_Win64_deploy.zip` (~70–100 MB, conforme skins).

---

## 6. Conectar por RDP e copiar o pacote

1. Portal → VM `vm-fastfile-test` → **Conectar** → **Baixar arquivo RDP**.
2. Abra o `.rdp` → **Mostrar opções** → **Recursos locais** → **Mais…** → marque a unidade onde está o zip (ex.: `C:`).
3. Conecte com o usuário/senha criados.
4. No Explorer da VM, abra `\\tsclient\C` (ou a unidade compartilhada) → copie o zip para a **Área de Trabalho** da VM → extraia.
5. Execute `FastFile.exe`.
6. Se o **SmartScreen** bloquear: **Mais informações** → **Executar assim mesmo** (esperado sem assinatura Authenticode).

### 6.1 Checklist de validação de deploy

- [ ] Abre a partir de pasta gravável (Área de Trabalho / Documentos).
- [ ] Skins / logo carregam.
- [ ] Abre um `.txt` / log de teste e navega.
- [ ] **Usuário não administrador:** criar usuário comum na VM, colocar em **Usuários da Área de Trabalho Remota**, logar com ele e repetir.
- [ ] Se possível, testar também a partir de `C:\Program Files\...` — o FastFile grava `temp.txt`, MRUs e logs **junto ao .exe**; pasta protegida sem escrita é falha clássica de deploy.
- [ ] Anotar mensagem de erro / log (`Log_FastFile*.txt` ou equivalente) se falhar.

Cada correção no PC: gerar novo zip → substituir na VM → repetir. Não é necessário manter a VM entre dias de trabalho.

---

## 7. Encerrar e zerar custo

1. Portal → **Grupos de recursos** → `rg-fastfile-test`.
2. **Excluir grupo de recursos** → digite o nome para confirmar.
3. Confirme que VM, disco, IP e NSG sumiram.

| Ação | CPU | Disco / IP |
|---|---|---|
| Fechar só a janela RDP | Continua cobrando | Continua |
| **Parar** / desalocar VM | Para | **Continua** (barato, mas acumula) |
| **Excluir grupo de recursos** | Zero | Zero |

Quando precisar de novo: criar **outra** VM pelo mesmo procedimento (não há “retomar” a antiga após exclusão — e é isso que se quer para não pagar ociosidade).

---

## 8. Alternativas (mesmo padrão ligar → testar → apagar)

| Opção | Quando usar | Observação |
|---|---|---|
| **Kamatera** Windows Server ~2 vCPU / 4 GB | Sem conta Azure; cobrança horária clara (~US$ 0,05/h referência) | Sem DC no Brasil; latência RDP um pouco pior |
| **AWS Lightsail / EC2** Windows | Já tem conta AWS | Lightsail 4 GB ~mensal; EC2 `t3.medium` Windows ~US$ 0,06/h (região barata) |
| **VirtualBox local** | Sem nuvem; Windows 10 Home neste PC **não** tem Windows Sandbox/Hyper-V | Snapshot “limpa”; ISO oficial Microsoft |

**Não usar** anúncios baratos de “RDP Windows 10 compartilhado”: imagem suja, sem controle, inválido para validar deploy.

---

## 9. Resumo operacional

```text
1. Conta Azure free → portal.azure.com
2. VM B2s Windows (Brazil South) no grupo rg-fastfile-test
3. Zip mínimo de src\Build\Win64 (exe + Skins + recursos)
4. RDP com unidade local mapeada → copiar → extrair → executar
5. Testar como usuário comum + pasta Program Files se possível
6. Excluir o grupo de recursos inteiro
7. Repetir do zero só quando precisar de novo
```

---

## 10. Referências internas

- `src/ARQUIVOS_EXTERNOS_FASTFILE.md` — o que o exe espera em disco  
- `src/ROADMAP_COMERCIAL_FASTFILE.md` — instalador Inno Setup, Authenticode / SmartScreen  
- `src/README.md` — builds Win32 / Win64 e pastas `Skins\` por plataforma  

**Portais:**

- Conta gratuita: [https://azure.microsoft.com/pt-br/free](https://azure.microsoft.com/pt-br/free)  
- Portal: [https://portal.azure.com](https://portal.azure.com)  
- Preços Windows VMs: [https://azure.microsoft.com/pt-br/pricing/details/virtual-machines/windows/](https://azure.microsoft.com/pt-br/pricing/details/virtual-machines/windows/)
