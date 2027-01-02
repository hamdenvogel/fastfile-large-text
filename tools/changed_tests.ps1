# Escolhe os testes pelas units alteradas. Usado por run_tests.ps1 (-Changed, -Since, -Deep).
# Uso direto: o teste cita a unit no uses. Com -Deep entram tambem os testes que citam uma unit que
# usa a alterada. Unit sem teste direto passa sozinha para esse segundo nivel.

function Get-UsedUnits([string]$Path) {
  $t = [IO.File]::ReadAllText($Path, [Text.Encoding]::GetEncoding(1252))
  $t = [regex]::Replace($t, '(?s)\{.*?\}|\(\*.*?\*\)|//[^\n]*', ' ')
  $t = [regex]::Replace($t, "'[^'\n]*'", ' ')
  foreach ($m in [regex]::Matches($t, '(?is)\buses\b(.*?);')) {
    foreach ($x in $m.Groups[1].Value.Split(',')) { if ($x.Trim()) { ($x.Trim() -split '\s+')[0].Split('.')[-1].ToLower() } }
  }
}

# Devolve .Tests, .Why (teste -> units) e .Notes (o que ficou sem teste ou so' com uso indireto).
function Get-ChangedTests([string]$Root, [string[]]$All, [string]$Since = 'HEAD', [switch]$Deep) {
  $files = @(git -C $Root diff --name-only $Since --) + @(git -C $Root ls-files --others --exclude-standard)
  if ($LASTEXITCODE) { throw "git nao leu as alteracoes desde $Since" }
  $files = @($files | Where-Object { $_ } | Select-Object -Unique)

  $uses = @{}   # unit -> units que ela usa
  foreach ($d in 'src', 'tests\agent', 'tests\i18ndump') {
    Get-ChildItem (Join-Path $Root $d) -Filter *.pas | ForEach-Object { $uses[$_.BaseName.ToLower()] = @(Get-UsedUnits $_.FullName) }
  }
  $tests = [ordered]@{}   # teste -> units que ele usa
  foreach ($t in $All) {
    foreach ($d in 'tests\agent', 'tests\i18ndump') {
      $p = Join-Path $Root "$d\$t.dpr"
      if (Test-Path $p) { $tests[$t] = @(Get-UsedUnits $p); break }
    }
  }

  $why = [ordered]@{}
  $notes = @()
  $add = { param($t, $u) if (-not $why.Contains($t)) { $why[$t] = @() }; $why[$t] += $u }
  foreach ($f in $files) {
    $name = [IO.Path]::GetFileNameWithoutExtension($f)
    $ext = [IO.Path]::GetExtension($f).ToLower()
    if ($f -match '^tests/.*\.dpr$') {
      if ($tests.Contains($name)) { & $add $name 'o proprio teste' } else { $notes += "${f}: nao esta' na lista de testes" }
      continue
    }
    if ($f -notmatch '^(src|tests)/' -or $ext -notin '.pas', '.dfm', '.inc') { continue }
    # A versao e o historico mudam em toda entrega e nao afetam rotina nenhuma.
    if ($name -eq 'UnConsts') {
      $code = @(git -C $Root diff -U0 $Since -- $f | Where-Object { $_ -match '^[+-](?![+-]{2} )' -and $_ -notmatch "^[+-]\s*('.*|APPLICATION_VERSION\b.*)?$" })
      if (-not $code) { continue }
    }
    $u = $name.ToLower()
    $direct = @($tests.Keys | Where-Object { $tests[$_] -contains $u })
    $via = @($uses.Keys | Where-Object { $uses[$_] -contains $u })
    $near = @($tests.Keys | Where-Object { $direct -notcontains $_ -and @($tests[$_] | Where-Object { $via -contains $_ }).Count })
    foreach ($t in $direct) { & $add $t $name }
    if ($Deep -or -not $direct) { foreach ($t in $near) { & $add $t "$name (indireto)" } }
    elseif ($near) { $notes += "${name}: mais $($near.Count) testes usam de forma indireta (-Deep inclui)" }
    if (-not $direct -and -not $near) { $notes += "${name}: nenhum teste usa esta unit" }
  }
  [pscustomobject]@{ Tests = @($why.Keys); Why = $why; Notes = @($notes | Select-Object -Unique) }
}
