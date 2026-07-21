$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Push-Location $root
try {
    Write-Host "docker compose down --remove-orphans (libere le reseau et supprime les conteneurs orphelins)..."
    docker compose down --remove-orphans
} finally {
    Pop-Location
}
