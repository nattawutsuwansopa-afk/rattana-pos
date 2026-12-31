$ErrorActionPreference = 'Stop'
$target = Join-Path $env:LOCALAPPDATA 'RattanaPOS\HardwareBridge'
try {
    $existing = $null
    try { $existing = Invoke-RestMethod -Uri 'http://127.0.0.1:8765/health' -TimeoutSec 2 } catch {}
    if ($existing) {
        Write-Host 'A bridge is already running. Close its window before installing this update, then run this installer again.' -ForegroundColor Yellow
        exit 1
    }
    New-Item -ItemType Directory -Path $target -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'bridge\START_DRAWER_BRIDGE.bat') -Destination $target -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'bridge\RattanaDrawerBridge.ps1') -Destination $target -Force
    $launcher = Join-Path $target 'START_DRAWER_BRIDGE.bat'
    $shell = New-Object -ComObject WScript.Shell
    $desktop = [Environment]::GetFolderPath('DesktopDirectory')
    $startup = [Environment]::GetFolderPath('Startup')
    function Make-Shortcut([string]$folder, [int]$windowStyle) {
        $link = $shell.CreateShortcut((Join-Path $folder 'Rattana POS Hardware Bridge.lnk'))
        $link.TargetPath = $launcher
        $link.WorkingDirectory = $target
        $link.WindowStyle = $windowStyle
        $link.Description = 'Rattana POS local printer and cash drawer bridge'
        $link.Save()
    }
    Make-Shortcut $desktop 1
    $choice = Read-Host 'Start Bridge automatically every time you sign in to Windows? (Y/N)'
    if ($choice -match '^[Yy]$') {
        Make-Shortcut $startup 7
        Write-Host 'Auto-start enabled for this Windows user.'
    } else {
        $oldShortcut = Join-Path $startup 'Rattana POS Hardware Bridge.lnk'
        if (Test-Path -LiteralPath $oldShortcut) { Remove-Item -LiteralPath $oldShortcut -Force }
        Write-Host 'Auto-start disabled. Open the desktop icon before using POS.'
    }
    Start-Process -FilePath $launcher -WorkingDirectory $target
    Write-Host 'Installed. Keep the Bridge window running.' -ForegroundColor Green
    Write-Host 'Health check: http://127.0.0.1:8765/health'
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
