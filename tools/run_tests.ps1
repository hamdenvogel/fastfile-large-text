# Compila e roda os testes sem mostrar janelas e sem tomar o foco: da' para usar o computador.
#   powershell -ExecutionPolicy Bypass -File tools\run_tests.ps1                 todos
#   ... -Tests MruFileTest,AppLogTest    so' estes        ... -NoBuild   usa os .exe que ja' existem
#   ... -Changed                         so' os testes das units alteradas desde o ultimo commit
#       -Since <commit>  desde outro ponto   -Deep  inclui o uso indireto   -List  so' mostra a escolha
#   ... -Repeat 3                        repete cada um, para achar falhas ocasionais
# A lista vem de tests\i18ndump\build_tests.cmd. "Todos" termina com as partes do DiffPanelTest.
# O .exe de quem passou em todas as vezes e' apagado; com falha, ou com -KeepExe, ele fica.
# Cada teste roda na sua pasta (%TEMP%\fastfile_tests). Termina com codigo 1 se algum falhar.
param(
  [string[]]$Tests,
  [ValidateRange(1, 16)][int]$Parallel = 3,
  [ValidateRange(1, 50)][int]$Repeat = 1,
  [int]$TimeoutSec = 900,
  [switch]$NoBuild,
  [switch]$KeepExe,
  [switch]$Changed,
  [string]$Since = 'HEAD',
  [switch]$Deep,
  [switch]$List
)
# Os mais demorados: comecam primeiro e rodam em partes, cada uma em um processo.
$long = 'BigFileWriteTest', 'BigFileToolsTest', 'BlockTotalsTest', 'SqlBlockTest', 'HugeDiffTest'
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'hidden_process.ps1')
$bin = Join-Path $root 'tests\i18ndump'
$Tests = @($Tests | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
if (-not $Tests) {
  $cmd = Get-Content (Join-Path $bin 'build_tests.cmd') -Raw
  $Tests = @([regex]::Matches($cmd, '(\w+)\.dpr') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
  if ($Tests -notcontains 'DiffPanelTest') { $Tests += 'DiffPanelTest' }
  if ($Changed) {
    . (Join-Path $PSScriptRoot 'changed_tests.ps1')
    $pick = Get-ChangedTests $root $Tests $Since -Deep:$Deep
    foreach ($t in $pick.Tests) { Write-Host ("{0}: {1}" -f $t, ($pick.Why[$t] -join ', ')) }
    foreach ($n in $pick.Notes) { Write-Host "Atencao  $n" -ForegroundColor Yellow }
    Write-Host ("{0} de {1} testes pelas alteracoes desde {2}" -f $pick.Tests.Count, $Tests.Count, $Since)
    Write-Host ''
    $Tests = $pick.Tests
    if (-not $Tests) { exit 0 }
  }
}
if ($List) { if (-not $Changed) { $Tests }; exit 0 }
$panel = $Tests -contains 'DiffPanelTest'
$Tests = @($Tests | Where-Object { $_ -ne 'DiffPanelTest' })
$Tests = @($long | Where-Object { $Tests -contains $_ }) + @($Tests | Where-Object { $long -notcontains $_ })

# Os nomes das partes saem do fonte: uma parte nova entra sozinha. Varias linhas podem ter o mesmo nome.
function Get-Runs([string]$Test) {
  $parts = @('')
  if ($long -contains $Test) {
    $src = Get-Content (Join-Path $root "tests\agent\$Test.dpr") -Raw
    $parts = @([regex]::Matches($src, "(?m)^\s*if (?:Part|Wants?)\('(\w+)'\) then") | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    if (-not $parts) { throw "${Test}: nenhuma parte encontrada no fonte" }
  }
  foreach ($n in 1..$Repeat) { foreach ($p in $parts) { [pscustomobject]@{ Test = $Test; Part = $p; Name = (@($Test, $p, $n) | Where-Object { "$_" }) -join '.' } } }
}

Remove-OldTestRuns
$logs = Join-Path $env:TEMP ('fastfile_tests\tests_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + "_$PID")
New-Item -ItemType Directory -Force $logs | Out-Null
# O HugeDiffTest procura a referencia em ..\agent\ref.
Copy-Item (Join-Path $root 'tests\agent\ref') (Join-Path $logs 'agent\ref') -Recurse -Force
$watch = [Diagnostics.Stopwatch]::StartNew()
$failed = @()
$total = 0

# Compila e roda ao mesmo tempo: o teste entra na fila assim que o .exe fica pronto.
$toBuild = New-Object Collections.Queue (, $Tests)
$queue = New-Object Collections.Queue
if ($NoBuild) { $toBuild.Clear(); foreach ($t in $Tests) { Get-Runs $t | ForEach-Object { $queue.Enqueue($_) } } }
$builds = @()
$running = @()
try {
  while ($toBuild.Count -or $builds.Count -or $queue.Count -or $running.Count) {
    while ($toBuild.Count -and $builds.Count -lt 2) {
      $t = $toBuild.Dequeue()
      $log = Join-Path $logs "$t.build.log"
      $p = Start-HiddenProcess -Exe $env:ComSpec -Arguments "/c call `"$PSScriptRoot\build_test.cmd`" $t" -Dir $root -Log $log
      $builds += [pscustomobject]@{ Test = $t; Process = $p; Log = $log }
    }
    while ($queue.Count -and $running.Count -lt $Parallel) {
      $next = $queue.Dequeue()
      $run = $next.Name
      $t = $next.Test
      $total++
      $exe = Join-Path $bin "$t.exe"
      if (-not (Test-Path $exe)) { Write-Host "FALHOU  ${t}: falta $exe" -ForegroundColor Red; $failed += $run; continue }
      $dir = Join-Path $logs "run_$run"
      $own = New-TestFolder $dir $exe
      $arg = if ($t -eq 'LanguageTests') { "`"$root`"" } else { $next.Part }
      $log = Join-Path $logs "$run.log"
      $p = Start-HiddenProcess -Exe $own -Arguments $arg -Dir $dir -Log $log
      $running += [pscustomobject]@{ Test = $run; Process = $p; Log = $log; Dir = $dir; Start = Get-Date }
    }
    Start-Sleep -Milliseconds 200
    $still = @()
    foreach ($b in $builds) {
      if (-not $b.Process.HasExited) { $still += $b; continue }
      if ($b.Process.ExitCode -eq 0) { Get-Runs $b.Test | ForEach-Object { $queue.Enqueue($_) } }
      else {
        $failed += $b.Test
        Write-Host "FALHOU  $($b.Test): nao compilou" -ForegroundColor Red
        Get-Content $b.Log | Select-Object -Last 6 | ForEach-Object { Write-Host "        $_" }
      }
    }
    $builds = $still
    $still = @()
    foreach ($r in $running) {
      $sec = [int]((Get-Date) - $r.Start).TotalSeconds
      if (-not $r.Process.HasExited -and $sec -le $TimeoutSec) { $still += $r; continue }
      $why = ''
      if (-not $r.Process.HasExited) { $r.Process.Kill(); $why = "passou de $TimeoutSec s" }
      $r.Process.WaitForExit()
      if (-not $why -and $r.Process.ExitCode -ne 0) { $why = "codigo $($r.Process.ExitCode)" }
      $text = @(Get-Content $r.Log | Where-Object { $_.Trim() })
      if ($why) {
        $failed += $r.Test
        Write-Host "FALHOU  $($r.Test): $why" -ForegroundColor Red
        $text | Select-Object -Last 15 | ForEach-Object { Write-Host "        $_" }
      }
      else { Write-Host ("ok      {0} ({1} s) {2}" -f $r.Test, $sec, ($text | Select-Object -Last 1)) }
      Remove-TestFolder $r.Dir
    }
    $running = $still
  }
}
finally {
  # Ctrl+C: encerra so' o que foi aberto aqui.
  foreach ($r in @($running) + @($builds)) { if ($r -and -not $r.Process.HasExited) { $r.Process.Kill() } }
  Get-ChildItem $logs -Directory | ForEach-Object { Remove-TestFolder $_.FullName -Final }
}
if (-not $KeepExe) {
  foreach ($t in $Tests) { if (-not ($failed | Where-Object { ($_ -split '\.')[0] -eq $t })) { Remove-TestExe $bin $t } }
}
Write-Host ''
Write-Host ("{0} execucoes, {1} com falha, {2:mm\:ss}" -f $total, $failed.Count, $watch.Elapsed)
Write-Host "Registros: $logs"
if ($panel) {
  foreach ($n in 1..$Repeat) {
    $a = @{ Parallel = $Parallel; KeepExe = $KeepExe -or $n -lt $Repeat }
    if ($NoBuild -or $n -gt 1) { $a.NoBuild = $true }
    & (Join-Path $PSScriptRoot 'run_diffpanel_tests.ps1') @a
    if ($LASTEXITCODE) { $failed += "DiffPanelTest.$n" }
  }
}
if ($failed) { Write-Host "Com falha: $($failed -join ', ')"; exit 1 }
exit 0
