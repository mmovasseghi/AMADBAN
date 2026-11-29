# Run on the flash folder BEFORE taking it to the offline server (no internet needed).
param([string]$BundleRoot = '')

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($BundleRoot)) {
    $BundleRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
}
else {
    $BundleRoot = (Resolve-Path $BundleRoot).Path
}
$missing = @()

$required = @(
    (Join-Path $BundleRoot 'INSTALL.bat'),
    (Join-Path $BundleRoot 'install\Install-OneClick.ps1'),
    (Join-Path $BundleRoot 'app\Amadban.exe'),
    (Join-Path $BundleRoot 'app\Amadban.dll'),
    (Join-Path $BundleRoot 'app\hostfxr.dll'),
    (Join-Path $BundleRoot 'app\coreclr.dll'),
    (Join-Path $BundleRoot 'app\database\schema.sql')
)
foreach ($path in $required) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $missing += $path }
}

$pg = Get-ChildItem (Join-Path $BundleRoot 'postgres') -Filter 'postgresql-*-windows-x64.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $pg) { $missing += 'postgres\postgresql-*-windows-x64.exe' }

$vc = Join-Path $BundleRoot 'postgres\vcredist\VC_redist.x64.exe'
if (-not (Test-Path $vc)) { $missing += 'postgres\vcredist\VC_redist.x64.exe (required)' }

if ($missing.Count -gt 0) {
    Write-Host 'This offline bundle is missing files:' -ForegroundColor Red
    $missing | ForEach-Object { Write-Host "  - $_" }
    exit 1
}

$manifest = Join-Path $BundleRoot 'SHA256SUMS'
if (Test-Path -LiteralPath $manifest -PathType Leaf) {
    foreach ($entry in (Get-Content -LiteralPath $manifest -Encoding UTF8)) {
        if ($entry -notmatch '^([0-9a-f]{64}) [ *]((?:app|postgres)/.+)$') {
            Write-Host 'Invalid bundle checksum manifest.' -ForegroundColor Red
            exit 1
        }
        $expected = $Matches[1]
        $relative = $Matches[2]
        if (($relative -split '[/\\]') -contains '..' -or $relative -match '[:\\]') {
            Write-Host 'Invalid path in bundle checksum manifest.' -ForegroundColor Red
            exit 1
        }
        $path = Join-Path $BundleRoot $relative
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or
            (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $expected) {
            Write-Host "Bundle checksum failed: $relative. Extract the ZIP again or replace the damaged copy." -ForegroundColor Red
            exit 1
        }
    }
}

Write-Host 'Offline bundle is complete. Run INSTALL.bat as Administrator on the server.' -ForegroundColor Green
exit 0
