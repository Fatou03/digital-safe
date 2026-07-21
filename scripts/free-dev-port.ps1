param(
    [Parameter(Mandatory = $false)]
    [int] $Port = 8082
)
$ErrorActionPreference = 'Continue'

# 1) Conteneurs Docker qui publient ce port sur l'hote (ex. ancien service backend 8082:8082)
$dockerAvailable = $false
try {
    $null = docker version 2>$null
    if ($LASTEXITCODE -eq 0) { $dockerAvailable = $true }
} catch {
    $dockerAvailable = $false
}

if ($dockerAvailable) {
    $ids = @(docker ps -q 2>$null)
    foreach ($cid in $ids) {
        if (-not $cid) { continue }
        $lines = @(docker port $cid 2>$null)
        foreach ($line in $lines) {
            if ($line -match '->\s*.+:([0-9]+)\s*$') {
                $hostPort = [int]$Matches[1]
                if ($hostPort -eq $Port) {
                    Write-Host "Arret du conteneur Docker $cid (publication vers le port hote $Port)..."
                    docker stop $cid 2>$null | Out-Null
                    break
                }
            }
        }
    }
}

# 2) Processus Windows (java.exe, etc.) qui ecoutent encore sur le port
& "$PSScriptRoot\stop-tcp-port.ps1" -Port $Port
