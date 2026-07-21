param(
    [Parameter(Mandatory = $true)]
    [int] $Port
)
$ErrorActionPreference = 'SilentlyContinue'
try {
    Get-NetTCPConnection -LocalPort $Port -ErrorAction SilentlyContinue | ForEach-Object {
        $owning = $_.OwningProcess
        if ($owning -and $owning -gt 0) {
            Write-Host "Arret du processus $owning (port $Port)..."
            Stop-Process -Id $owning -Force -ErrorAction SilentlyContinue
        }
    }
} catch {
    # Fallback netstat (anciennes versions / droits)
}
$pids = @()
foreach ($line in (netstat -ano | findstr ":$Port ")) {
    if ($line -match '\s+(\d+)\s*$') {
        $pids += [int]$Matches[1]
    }
}
$pids | Select-Object -Unique | ForEach-Object {
    if ($_ -gt 0) {
        Write-Host "Arret du processus $_ (port $Port, netstat)..."
        taskkill /PID $_ /F 2>$null | Out-Null
    }
}
exit 0
