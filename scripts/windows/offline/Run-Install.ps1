#Requires -RunAsAdministrator
# ASCII launcher for Windows PowerShell 5.1.
param(
    [string]$BundleRoot = '',
    [ValidateRange(0, 65535)][int]$LanPort = 0
)

$ErrorActionPreference = 'Stop'
$logDir = Join-Path $env:ProgramData 'Amadban'
$logPath = Join-Path $logDir 'install.log'
$tmp = $null
$hasLock = $false
$mutex = [System.Threading.Mutex]::new($false, 'Global\Amadban.OfflineSetup')

try {
    try {
        $hasLock = $mutex.WaitOne(0)
    }
    catch [System.Threading.AbandonedMutexException] { $hasLock = $true }
    if (-not $hasLock) { throw 'Amadban setup is already running. Wait for that window to finish.' }
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $windows = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$windows.CurrentBuildNumber
    $version = "$build.$($windows.UBR) ($($windows.InstallationType))"
    Set-Content -LiteralPath $logPath -Encoding UTF8 -Value "Amadban offline setup | $(Get-Date -Format o) | Windows $version | PowerShell $($PSVersionTable.PSVersion)"
    Write-Host "Setup log: $logPath"
    if (-not [Environment]::Is64BitProcess -or
        $env:PROCESSOR_ARCHITECTURE -ne 'AMD64' -or $build -lt 17763) {
        throw 'This bundle requires x64 Windows Server 2019 or a newer supported x64 Windows release.'
    }

    if ([string]::IsNullOrWhiteSpace($BundleRoot)) {
        $BundleRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
    }
    $verify = Join-Path $PSScriptRoot 'Verify-FlashBundle.ps1'
    if (-not (Test-Path -LiteralPath $verify -PathType Leaf)) {
        throw 'The bundle is incomplete. Extract the full ZIP again.'
    }
    & $verify -BundleRoot $BundleRoot
    if ($LASTEXITCODE -ne 0) {
        Add-Content -LiteralPath $logPath -Value 'Bundle validation failed. Extract the full ZIP again.'
        throw 'Offline bundle validation failed.'
    }

    $src = Join-Path $PSScriptRoot 'Install-OneClick.ps1'
    $text = [System.IO.File]::ReadAllText($src, [System.Text.Encoding]::UTF8)
    $tmp = Join-Path $env:TEMP ('amadban-install-' + [guid]::NewGuid().ToString('n') + '.ps1')
    [System.IO.File]::WriteAllText($tmp, $text, [System.Text.Encoding]::Unicode)

    & $tmp -BundleRoot $BundleRoot -LanPort $LanPort -LogPath $logPath
    Add-Content -LiteralPath $logPath -Value "$(Get-Date -Format o) | Setup succeeded."
    exit 0
}
catch {
    # Record the exception type and numeric code without copying commands or credentials.
    if ($hasLock -and (Test-Path -LiteralPath $logPath)) {
        $failure = $_.Exception
        Add-Content -LiteralPath $logPath -Value "$(Get-Date -Format o) | Failed | $($failure.GetType().Name) | HRESULT $($failure.HResult)" -ErrorAction SilentlyContinue
    }
    Write-Error -ErrorRecord $_ -ErrorAction Continue
    exit 1
}
finally {
    if ($tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
    if ($hasLock) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
