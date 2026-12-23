# tests/run_tests.ps1 - run the tigr_clipboard test suite.
# From a clean checkout:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_tests.ps1 [-Daomai <daomai.exe>] [-NoLinux]
#
# Windows tests use daomai build (Win32 DLL calls require a native binary).
# Linux tests cross-build with --target linux-x64 and run in WSL.
param(
    [string]$Daomai = $(if ($env:DAOMAI) { $env:DAOMAI } else { 'daomai' }),
    [switch]$NoLinux,
    [string]$Distro = 'Debian'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$fail = 0
function Step([string]$name, [scriptblock]$body) {
    Write-Host "== $name"
    & $body
    if ($LASTEXITCODE -ne 0) { Write-Host "FAILED: $name (exit $LASTEXITCODE)"; $script:fail++ }
}

New-Item -ItemType Directory -Force out | Out-Null

# Windows: build then run (Win32 DLL calls need a native binary)
Step 'windows build' { & $Daomai build --path . tests\test_clipboard.tg -o out\test_clipboard.exe }
Step 'windows run' { & .\out\test_clipboard.exe }

if (-not $NoLinux) {
    $wslOk = $false
    try { $null = & wsl.exe -d $Distro -- true 2>$null; $wslOk = ($LASTEXITCODE -eq 0) } catch { $wslOk = $false }
    if (-not $wslOk) { Write-Host "SKIP Linux tests: WSL distribution '$Distro' is not available"; $NoLinux = $true }
}

if (-not $NoLinux) {
    $wslRoot = (wsl -d $Distro -- wslpath -a ($root -replace '\\', '/')).Trim()
    # Cross-build the Linux test from the Windows host
    Step 'linux build' { & $Daomai build --path . tests\test_clipboard_linux.tg -o out\test_clipboard_linux.elf --target linux-x64 }
    # Run the Linux binary in WSL
    Step 'linux run' { wsl -d $Distro -- bash -c "cd '$wslRoot' && ./out/test_clipboard_linux.elf" }
}

if ($fail -gt 0) { Write-Host "$fail step(s) failed"; exit 1 }
Write-Host 'all steps passed'
exit 0
