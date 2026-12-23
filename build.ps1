[CmdletBinding()]
param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'bin'),
    [switch]$Experimental
)

$ErrorActionPreference = 'Stop'
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc -PathType Leaf)) {
    throw "C# compiler not found: $csc (Windows x64 and .NET Framework 4.x are required)."
}
if (-not [IO.Path]::IsPathRooted($OutputDirectory)) {
    $OutputDirectory = Join-Path (Get-Location).Path $OutputDirectory
}
if (-not (Test-Path -LiteralPath $OutputDirectory -PathType Container)) {
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
}

$source = Join-Path $PSScriptRoot 'src\TaskbarClear.cs'
$exe = Join-Path $OutputDirectory 'TaskbarClear.exe'
Write-Host "Compiling TaskbarClear.exe (x64, winexe, optimized)..."
& $csc /nologo /target:winexe /platform:x64 /optimize+ "/out:$exe" $source
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) {
    throw "Compilation failed with exit code $LASTEXITCODE."
}
Write-Host "OK: $exe"

if ($Experimental) {
    $experimentalDir = Join-Path $PSScriptRoot 'artifacts\bin'
    New-Item -ItemType Directory -Path $experimentalDir -Force | Out-Null
    $probeExe = Join-Path $experimentalDir 'TAPOneShot.exe'
    $probeSource = Join-Path $PSScriptRoot 'tools\experiments\TAPOneShot.cs'
    Write-Host "Compiling TAPOneShot.exe (experimental probe)..."
    & $csc /nologo /target:exe /platform:x64 "/out:$probeExe" $probeSource
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $probeExe -PathType Leaf)) {
        throw "Experimental probe compilation failed with exit code $LASTEXITCODE."
    }
    Write-Host "OK: $probeExe"
}
