# Roda as partes do DiffPanelTest ao mesmo tempo (uns 2 a 3 minutos; em sequencia, uns 8).
#   powershell -ExecutionPolicy Bypass -File tools\run_diffpanel_tests.ps1
#   ... -Parts paths,undo     so' estas partes
#   ... -Parallel 2           menos partes por vez (padrao 4)
#   ... -NoBuild              usa o .exe que ja' esta' em tests\i18ndump
# Cada parte roda na sua pasta (%TEMP%\fastfile_tests), para nao dividir arquivos com as outras.
# As janelas nao aparecem e nao tomam o foco: da' para usar o computador enquanto roda.
# Se tudo passar, o .exe e' apagado; com falha, ou com -KeepExe, ele fica.
# Termina com codigo 1 se alguma parte falhar. Cada execucao grava os registros em uma pasta nova.
param(
  [string[]]$Parts,
  [ValidateRange(1, 16)][int]$Parallel = 4,
  [int]$TimeoutSec = 300,
  [switch]$NoBuild,
  [switch]$KeepExe
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'hidden_process.ps1')
$bin = Join-Path $root 'tests\i18ndump'
$exe = Join-Path $bin 'DiffPanelTest.exe'

if (-not $NoBuild) {
  & (Join-Path $PSScriptRoot 'build_test.cmd') DiffPanelTest
  if ($LASTEXITCODE -ne 0) { exit 1 }
}
if (-not (Test-Path $exe)) { Write-Host "Falta $exe (rode sem -NoBuild)."; exit 1 }

# A lista vem do fonte: uma parte nova entra sozinha. "review" e "place" tem de 1 a 5.
$source = Get-Content (Join-Path $root 'tests\agent\DiffPanelTest.dpr') -Raw -Encoding UTF8
$known = @()
foreach ($m in [regex]::Matches($source, "if Part\('(\w+)'(\s*\+)?")) {
  $name = $m.Groups[1].Value
  if ($m.Groups[2].Success) { $known += 1..5 | ForEach-Object { "$name$_" } } else { $known += $name }
}
# As demoradas primeiro: no fim nao sobra uma so' rodando.
$slow = 'paths', 'review1', 'review2', 'review3', 'review4', 'review5', 'place1', 'place2', 'place3', 'place4', 'place5', 'big'
$known = @($known | Select-Object -Unique)
$all = @($slow | Where-Object { $known -contains $_ }) + @($known | Where-Object { $slow -notcontains $_ })
# Mede o tempo ate' o cancelamento: roda sozinha, no fim, sem outras ocupando o processador.
$alone = @('cancel')
if ($Parts) {
  # Com -File, "a,b" chega como um texto so'.
  $Parts = @($Parts | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
  $bad = @($Parts | Where-Object { $known -notcontains $_ })
  if ($bad) { Write-Host "Parte desconhecida: $($bad -join ', '). Existem: $($all -join ', ')"; exit 2 }
  $all = @($Parts | Select-Object -Unique)
}
$all = @($all | Where-Object { $alone -notcontains $_ }) + @($all | Where-Object { $alone -contains $_ })

Remove-OldTestRuns
$logs = Join-Path $env:TEMP ('fastfile_tests\diffpanel_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + "_$PID")
New-Item -ItemType Directory -Force $logs | Out-Null
$watch = [Diagnostics.Stopwatch]::StartNew()
$queue = New-Object Collections.Queue (, $all)
$running = @()
$checks = 0
$failed = @()
try {
  while ($queue.Count -or $running.Count) {
    while ($queue.Count -and $running.Count -lt $Parallel) {
      if ($running.Count -and ($alone -contains $queue.Peek())) { break }
      $part = $queue.Dequeue()
      $log = Join-Path $logs "$part.log"
      $dir = Join-Path $logs "run_$part"
      $own = New-TestFolder $dir $exe
      # A que mede tempo fica com a prioridade normal.
      $p = Start-HiddenProcess -Exe $own -Arguments $part -Dir $dir -Log $log -NormalPriority:($alone -contains $part)
      $running += [pscustomobject]@{ Part = $part; Process = $p; Log = $log; Dir = $dir; Start = Get-Date }
    }
    Start-Sleep -Milliseconds 200
    $still = @()
    foreach ($r in $running) {
      $late = ((Get-Date) - $r.Start).TotalSeconds -gt $TimeoutSec
      if (-not $r.Process.HasExited -and -not $late) { $still += $r; continue }
      $why = ''
      if (-not $r.Process.HasExited) { $r.Process.Kill(); $why = "passou de $TimeoutSec s" }
      $r.Process.WaitForExit()
      $text = @(Get-Content $r.Log)
      Remove-TestFolder $r.Dir
      $n = 0
      $end = $text | Select-String 'DiffPanelTest: (\d+) checks, (\d+) failures' | Select-Object -Last 1
      if ($end) { $n = [int]$end.Matches[0].Groups[1].Value; $checks += $n }
      elseif (-not $why) { $why = 'terminou antes do fim' }
      if (-not $why -and $r.Process.ExitCode -ne 0) { $why = "codigo $($r.Process.ExitCode)" }
      if ($why) {
        $failed += $r.Part
        Write-Host "FALHOU  $($r.Part): $why" -ForegroundColor Red
        $text | Where-Object { $_.Trim() } | Select-Object -Last 15 | ForEach-Object { Write-Host "        $_" }
      }
      else { Write-Host ("ok      {0} ({1})" -f $r.Part, $n) }
    }
    $running = $still
  }
}
finally {
  # Ctrl+C: encerra so' o que foi aberto aqui.
  foreach ($r in $running) { if (-not $r.Process.HasExited) { $r.Process.Kill() } }
  Get-ChildItem $logs -Directory -Filter 'run_*' | ForEach-Object { Remove-TestFolder $_.FullName -Final }
}
Write-Host ''
Write-Host ("{0} partes, {1} verificacoes, {2} com falha, {3:mm\:ss}" -f $all.Count, $checks, $failed.Count, $watch.Elapsed)
Write-Host "Registros: $logs"
if (-not $failed -and -not $KeepExe) { Remove-TestExe $bin 'DiffPanelTest' }
if ($failed) { Write-Host "Com falha: $($failed -join ', ')"; exit 1 }
