#Requires -Version 5.1
# Safe, non-destructive project checks for Windows TTB.
# It parses first-party scripts, verifies runtime/vendor files, and smoke-tests CLI validation
# on an isolated copy of TaskbarClear.exe without ExplorerTAP.dll. It never injects into explorer.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path -Parent $PSScriptRoot
$script:failures = 0
$script:passes = 0

function Pass([string]$Message) {
    $script:passes++
    Write-Host "[PASS] $Message"
}

function Fail([string]$Message) {
    $script:failures++
    Write-Host "[FAIL] $Message"
}

Write-Host '== PowerShell parse and encoding =='
$ps1Files = @(Get-Item -LiteralPath (Join-Path $root 'build.ps1'))
$ps1Files += @(Get-ChildItem -LiteralPath (Join-Path $root 'scripts') -Filter '*.ps1' -File)
$ps1Files += @(Get-Item -LiteralPath $PSCommandPath)
$ps1Files += @(Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'experiments') -Filter '*.ps1' -File)
foreach ($file in $ps1Files) {
    $relative = $file.FullName.Substring($root.Length).TrimStart('\')
    $bytes = [IO.File]::ReadAllBytes($file.FullName)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
        Pass "UTF-8 BOM: $relative"
    } else {
        Fail "missing UTF-8 BOM (Windows PowerShell 5.1 would misdecode non-ASCII text): $relative"
    }
    $tokens = $null
    $parseErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors.Count -eq 0) {
        Pass "parse: $relative"
    } else {
        foreach ($parseError in $parseErrors) {
            Fail "parse: $relative : line $($parseError.Extent.StartLineNumber): $($parseError.Message)"
        }
    }
}

Write-Host '== User-facing CMD launchers =='
$cmdFiles = @(Get-ChildItem -LiteralPath (Join-Path $root 'scripts') -Filter '*.cmd' -File)
if ($cmdFiles.Count -eq 6) { Pass 'expected 6 CMD launchers present' } else { Fail "expected 6 CMD launchers, found $($cmdFiles.Count)" }
foreach ($file in $cmdFiles) {
    $bytes = [IO.File]::ReadAllBytes($file.FullName)
    $crlf = 0
    $bareLf = 0
    for ($i = 0; $i -lt $bytes.Length; $i++) {
        if ($bytes[$i] -eq 10) {
            if ($i -gt 0 -and $bytes[$i - 1] -eq 13) { $crlf++ } else { $bareLf++ }
        }
    }
    if ($crlf -gt 0 -and $bareLf -eq 0) { Pass "CRLF: scripts\$($file.Name)" } else { Fail "expected CRLF line endings: scripts\$($file.Name)" }
    $text = [IO.File]::ReadAllText($file.FullName)
    if ($text -match '%~dp0\.\.\\bin\\TaskbarClear\.exe') {
        Pass "runtime path points to ..\bin: scripts\$($file.Name)"
    } else {
        Fail "runtime path is not ..\bin\TaskbarClear.exe: scripts\$($file.Name)"
    }
}

Write-Host '== Required files =='
$required = @(
    'README.md',
    'LICENSE',
    'build.ps1',
    'bin\TaskbarClear.exe',
    'bin\ExplorerTAP.dll',
    'src\TaskbarClear.cs',
    'third_party\TranslucentTB\LICENSE.md',
    'third_party\TranslucentTB-portable-x64\ExplorerTAP.dll'
)
foreach ($relative in $required) {
    if (Test-Path -LiteralPath (Join-Path $root $relative) -PathType Leaf) { Pass "exists: $relative" } else { Fail "missing: $relative" }
}

Write-Host '== Official ExplorerTAP.dll (pinned release 2026.4) =='
$expectedTapHash = 'ee4051d9e1805dc9b940caa77816423f9cba31a9f9b5ea51db840405d365d19c'
foreach ($relative in @('bin\ExplorerTAP.dll', 'third_party\TranslucentTB-portable-x64\ExplorerTAP.dll')) {
    $path = Join-Path $root $relative
    if (Test-Path -LiteralPath $path -PathType Leaf) {
        $actual = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -eq $expectedTapHash) { Pass "SHA-256: $relative" } else { Fail "unexpected SHA-256: $relative = $actual" }
    }
}
$runtimeDll = Join-Path $root 'bin\ExplorerTAP.dll'
$signature = Get-AuthenticodeSignature -LiteralPath $runtimeDll
if ($signature.Status -eq 'Valid') { Pass 'Authenticode status: Valid' } else { Fail "Authenticode status: $($signature.Status)" }
if ($null -ne $signature.SignerCertificate -and $signature.SignerCertificate.Subject -match 'CN=Charles Milette') {
    Pass 'signer CN: Charles Milette'
} else {
    Fail 'unexpected or missing Authenticode signer'
}

Write-Host '== Official TranslucentTB portable x64 files =='
$portableHashes = [ordered]@{
    'Assets\SplashScreen.jpeg'             = '2e18f60892b528de45b01a79dd07c45cbf5760539663f5fea74115dedb137cc4'
    'Assets\SplashScreen.scale-400.jpeg'   = '4c9634ac99ef09ba7a503e269c6fe388323d9c20627e04c5db339bbf5ca3b738'
    'ExplorerHooks.dll'                    = '9afebe704d118eba5dd8427205fbf3109c593c54cacabd70337d9ded75cdd6b2'
    'ExplorerTAP.dll'                      = 'ee4051d9e1805dc9b940caa77816423f9cba31a9f9b5ea51db840405d365d19c'
    'ProgramLog.dll'                       = '63e3c025e75979a21324d3eb418b214e1573cfc8909d87f8c1c105057a4215c4'
    'resources.pri'                        = 'e3a68bce5234747e6a62f56c103ca3f75771cec527e630a09c6415e8fae75db5'
    'TranslucentTB.exe'                    = '917dd2a8440c9a2c9ea7af3acc34161112e6a1683668f6920a7f4610cbeae5dd'
    'Xaml.dll'                             = 'ccb7a7f61c7975868bccf01edf67cedf8a7b03342f26a1069652d08c109266af'
}
$portableRoot = Join-Path $root 'third_party\TranslucentTB-portable-x64'
foreach ($entry in $portableHashes.GetEnumerator()) {
    $path = Join-Path $portableRoot $entry.Key
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { Fail "missing vendor file: $($entry.Key)"; continue }
    $actual = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -eq $entry.Value) { Pass "SHA-256: $($entry.Key)" } else { Fail "unexpected SHA-256: $($entry.Key) = $actual" }
}

Write-Host '== CLI smoke tests on an isolated copy (no ExplorerTAP.dll, no injection) =='
$sourceExe = Join-Path $root 'bin\TaskbarClear.exe'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('taskbarclear-selfcheck-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $copyExe = Join-Path $tmp 'TaskbarClear.exe'
    Copy-Item -LiteralPath $sourceExe -Destination $copyExe
    $cases = @(
        @{ Name = 'unknown mode is rejected before injection'; Args = @('bogus'); Expected = 2 },
        @{ Name = 'non-8-digit color is rejected'; Args = @('clear', '12345'); Expected = 2 },
        @{ Name = 'non-hex color is rejected'; Args = @('clear', 'GGGGGGGG'); Expected = 2 },
        @{ Name = 'missing --dll value is rejected'; Args = @('clear', '--dll'); Expected = 2 },
        @{ Name = 'valid clear without DLL returns 3'; Args = @('clear'); Expected = 3 },
        @{ Name = 'valid acrylic without DLL returns 3'; Args = @('acrylic'); Expected = 3 }
    )
    foreach ($case in $cases) {
        $proc = Start-Process -FilePath $copyExe -ArgumentList $case.Args -Wait -PassThru -WindowStyle Hidden
        if ($proc.ExitCode -eq $case.Expected) { Pass "$($case.Name) (exit $($proc.ExitCode))" } else { Fail "$($case.Name): expected exit $($case.Expected), got $($proc.ExitCode)" }
    }
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host '== No stale personal paths or old workspace names in first-party text =='
$textFiles = @((Get-Item -LiteralPath (Join-Path $root 'README.md')), (Get-Item -LiteralPath (Join-Path $root 'build.ps1')))
$textFiles += @(Get-ChildItem -LiteralPath (Join-Path $root 'docs') -Recurse -File)
$textFiles += @(Get-ChildItem -LiteralPath (Join-Path $root 'scripts') -Recurse -File)
$textFiles += @(Get-ChildItem -LiteralPath (Join-Path $root 'src') -Recurse -File)
$textFiles += @(Get-ChildItem -LiteralPath (Join-Path $root 'tools') -Recurse -File)
$markers = @('D:\Somi', 'D:/Somi', 'OneDrive', 'Deepseek Harness', 'Vibe Coding', 'TranslucentTB Analysis', 'ttb-portable\', 'ttb-portable/', 'tbb.zip', 'm00006')
$markerHits = 0
foreach ($file in $textFiles) {
    if ($file.FullName -eq $PSCommandPath) { continue }
    $lineNumber = 0
    foreach ($line in [IO.File]::ReadLines($file.FullName)) {
        $lineNumber++
        foreach ($marker in $markers) {
            if ($line.IndexOf($marker, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                $markerHits++
                $relative = $file.FullName.Substring($root.Length).TrimStart('\')
                Fail "stale marker '$marker' at $relative`:$lineNumber"
            }
        }
    }
}
if ($markerHits -eq 0) { Pass 'no stale personal paths or old workspace names found' }

Write-Host ''
Write-Host "Summary: $($script:passes) passed, $($script:failures) failed."
if ($script:failures -gt 0) { exit 1 }
Write-Host 'All static and isolated CLI checks passed. Live explorer injection/restart was NOT exercised.'
exit 0
