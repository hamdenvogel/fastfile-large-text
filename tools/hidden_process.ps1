# Abre programas em uma area de trabalho do Windows que nao aparece: as janelas nao vao para a tela,
# nao tomam o foco e nao recebem o teclado nem o mouse de quem esta' usando o computador.
#   . tools\hidden_process.ps1
#   $p = Start-HiddenProcess -Exe C:\x\Teste.exe -Arguments 'a b' -Dir C:\x -Log C:\x\saida.log
#   $p.WaitForExit(); $p.ExitCode
# Cada programa tem a sua area, entao um nao tira o foco do outro. Ela some quando o programa termina.
if (-not ('FastFileTests.Hidden' -as [type])) {
  Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;
namespace FastFileTests {
  public static class Hidden {
    [StructLayout(LayoutKind.Sequential)] struct SA { public int n; public IntPtr sd; public int inherit; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct SI {
      public int cb; public string r1, desktop, title; public int x, y, xs, ys, xc, yc, fill, flags;
      public short show, r2; public IntPtr r3, hin, hout, herr; }
    [StructLayout(LayoutKind.Sequential)] struct PI { public IntPtr hp, ht; public int pid, tid; }
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateDesktop(string name, IntPtr dev, IntPtr mode, int flags, uint access, IntPtr sa);
    [DllImport("user32.dll")] static extern bool CloseDesktop(IntPtr h);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateFile(string name, uint access, uint share, ref SA sa, uint mode, uint attr, IntPtr t);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcess(string app, string cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags,
      IntPtr env, string dir, ref SI si, out PI pi);
    [DllImport("kernel32.dll")] static extern uint ResumeThread(IntPtr h);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    static int count;
    public static Process Start(string exe, string args, string dir, string log, bool low) {
      string name = "FastFileTests_" + Process.GetCurrentProcess().Id + "_" + (++count);
      IntPtr desk = CreateDesktop(name, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000, IntPtr.Zero);
      if (desk == IntPtr.Zero) throw new Win32Exception();
      var sa = new SA(); sa.n = Marshal.SizeOf(sa); sa.inherit = 1;
      IntPtr o = new IntPtr(-1), i = new IntPtr(-1);
      try {
        o = CreateFile(log, 0x40000000, 3, ref sa, 2, 0x80, IntPtr.Zero);
        if (o == new IntPtr(-1)) throw new Win32Exception();
        i = CreateFile("NUL", 0x80000000, 3, ref sa, 3, 0, IntPtr.Zero);
        var si = new SI(); si.cb = Marshal.SizeOf(si); si.desktop = "WinSta0\\" + name;
        si.flags = 0x100; si.hin = i; si.hout = o; si.herr = o;
        PI pi;
        // CREATE_NO_WINDOW | CREATE_SUSPENDED | prioridade abaixo do normal ou normal
        uint f = 0x08000004u | (low ? 0x4000u : 0x20u);
        if (!CreateProcess(exe, "\"" + exe + "\" " + args, IntPtr.Zero, IntPtr.Zero, true, f, IntPtr.Zero, dir,
            ref si, out pi)) throw new Win32Exception();
        var p = Process.GetProcessById(pi.pid);
        IntPtr keep = p.Handle;   // sem isto, ExitCode fica vazio
        ResumeThread(pi.ht);
        // A area so' existe enquanto alguem a usa: fecha a nossa referencia quando o programa termina.
        p.EnableRaisingEvents = true;
        p.Exited += delegate { CloseDesktop(desk); };
        CloseHandle(pi.ht); CloseHandle(pi.hp);
        return p;
      } catch { CloseDesktop(desk); throw; }
      finally {
        if (o != new IntPtr(-1)) CloseHandle(o);
        if (i != new IntPtr(-1)) CloseHandle(i);
      }
    }
  }
}
'@
}

function Start-HiddenProcess {
  param([Parameter(Mandatory)][string]$Exe, [string]$Arguments = '', [Parameter(Mandatory)][string]$Dir,
    [Parameter(Mandatory)][string]$Log, [switch]$NormalPriority)
  [FastFileTests.Hidden]::Start($Exe, $Arguments, $Dir, $Log, -not $NormalPriority)
}

# Pasta propria com o .exe (um link, que nao ocupa espaco).
function New-TestFolder([string]$Path, [string]$Exe) {
  New-Item -ItemType Directory -Force $Path | Out-Null
  $own = Join-Path $Path (Split-Path -Leaf $Exe)
  try { New-Item -ItemType HardLink -Path $own -Value $Exe -ErrorAction Stop | Out-Null }
  catch { Copy-Item $Exe $own }
  $own
}

# O Windows nao apaga um .exe enquanto outro link dele esta' em uso: -Final apaga o que sobrou.
function Remove-TestFolder([string]$Path, [switch]$Final) {
  if (-not (Test-Path $Path)) { return }
  if (-not $Final) {
    Get-ChildItem $Path -Force | Where-Object { $_.Extension -ne '.exe' } |
      Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    return
  }
  foreach ($i in 1..20) {
    try { Remove-Item $Path -Recurse -Force -ErrorAction Stop; return } catch { Start-Sleep -Milliseconds 250 }
  }
  Write-Host "Ficou: $Path"
}

# Apaga o .exe de um teste que passou e a pasta da compilacao dele (ver build_test.cmd).
function Remove-TestExe([string]$Bin, [string]$Test) {
  foreach ($f in (Join-Path $Bin "$Test.exe"), (Join-Path $env:TEMP "fastfile_tests\dcu\$Test")) {
    foreach ($i in 1..20) {
      if (-not (Test-Path $f)) { break }
      try { Remove-Item $f -Recurse -Force -ErrorAction Stop } catch { Start-Sleep -Milliseconds 250 }
    }
    if (Test-Path $f) { Write-Host "Ficou: $f" }
  }
}
# Pastas de execucoes que foram encerradas 'a forca: o numero no fim do nome e' o do processo.
function Remove-OldTestRuns {
  Get-ChildItem (Join-Path $env:TEMP 'fastfile_tests') -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^(tests|diffpanel)_\d+_\d+_(\d+)$' -and -not (Get-Process -Id $Matches[2] -ErrorAction SilentlyContinue) } |
    ForEach-Object { Get-ChildItem $_.FullName -Directory | ForEach-Object { Remove-TestFolder $_.FullName -Final } }
}
