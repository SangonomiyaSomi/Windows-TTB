# Shared paths and helpers for the manual experiments. Dot-source this file.
Set-StrictMode -Version Latest
$script:RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$script:TaskbarClear = Join-Path $script:RepoRoot 'bin\TaskbarClear.exe'
$script:ExplorerTap = Join-Path $script:RepoRoot 'bin\ExplorerTAP.dll'
$script:LogFile = Join-Path (Join-Path $script:RepoRoot 'bin') 'TaskbarClear.log'
$script:ArtifactsDir = Join-Path $script:RepoRoot 'artifacts\experiments'

function Assert-TaskbarRuntime {
    foreach ($file in @($script:TaskbarClear, $script:ExplorerTap)) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
            throw "Required runtime file not found: $file"
        }
    }
}

function Get-ExperimentArtifactPath {
    param([Parameter(Mandatory = $true)][string]$Name)
    if (-not (Test-Path -LiteralPath $script:ArtifactsDir -PathType Container)) {
        New-Item -ItemType Directory -Path $script:ArtifactsDir -Force | Out-Null
    }
    return (Join-Path $script:ArtifactsDir $Name)
}

function Save-ScreenCapture {
    param([Parameter(Mandatory = $true)][string]$Name)
    Add-Type -AssemblyName System.Drawing
    Add-Type -AssemblyName System.Windows.Forms
    $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object System.Drawing.Bitmap $bounds.Width, $bounds.Height
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
        $path = Get-ExperimentArtifactPath "$Name.png"
        $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        return $path
    } finally {
        $g.Dispose()
        $bmp.Dispose()
    }
}

function Get-TapOneShotPath {
    param([switch]$Rebuild)
    $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    $source = Join-Path $PSScriptRoot 'TAPOneShot.cs'
    $out = Join-Path $script:RepoRoot 'artifacts\bin\TAPOneShot.exe'
    $needsBuild = $Rebuild -or -not (Test-Path -LiteralPath $out -PathType Leaf)
    if (-not $needsBuild) {
        $needsBuild = (Get-Item -LiteralPath $source).LastWriteTimeUtc -gt (Get-Item -LiteralPath $out).LastWriteTimeUtc
    }
    if ($needsBuild) {
        if (-not (Test-Path -LiteralPath $csc -PathType Leaf)) { throw "C# compiler not found: $csc" }
        $outDir = Split-Path -Parent $out
        if (-not (Test-Path -LiteralPath $outDir -PathType Container)) {
            New-Item -ItemType Directory -Path $outDir -Force | Out-Null
        }
        & $csc /nologo /target:exe /platform:x64 "/out:$out" $source
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $out -PathType Leaf)) {
            throw "TAPOneShot compilation failed with exit code $LASTEXITCODE."
        }
    }
    return $out
}
