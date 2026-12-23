#Requires -Version 5.1
# Manual experiment helper: run one user-facing .cmd from scripts/ and report the launcher exit code.
# Some launchers change the live taskbar or restart explorer, so confirmation via -Force is required.
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [switch]$Force
)
. (Join-Path $PSScriptRoot 'common.ps1')
if (-not $Force) {
    Write-Host 'Refused: launchers can change the live taskbar or restart explorer. Re-run with -Force to confirm.'
    exit 2
}
if ([IO.Path]::GetFileName($Name) -ne $Name -or [IO.Path]::GetExtension($Name) -ne '.cmd') {
    throw "Name must be a .cmd file name from scripts/: $Name"
}
$cmd = Join-Path (Join-Path $script:RepoRoot 'scripts') $Name
if (-not (Test-Path -LiteralPath $cmd -PathType Leaf)) { throw "Launcher not found: $cmd" }
$p = Start-Process -FilePath cmd.exe -ArgumentList '/c', ('"' + $cmd + '"') -Wait -PassThru -WindowStyle Hidden
Write-Host "RUN $Name exit=$($p.ExitCode)"
