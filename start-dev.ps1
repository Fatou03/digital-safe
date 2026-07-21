param(
    [int] $BackendPort = 8082,
    [int] $WebPort = 23602
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "Demarrage des services Docker (postgres, keycloak, minio)..."
Push-Location $root
try {
    docker compose up -d postgres keycloak minio
} finally {
    Pop-Location
}

Write-Host "Attente de Keycloak (openid-configuration)..."
$kcOk = $false
for ($i = 0; $i -lt 90; $i++) {
    try {
        $null = Invoke-WebRequest -Uri 'http://localhost:8084/realms/coffre-fort/.well-known/openid-configuration' -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
        $kcOk = $true
        break
    } catch {
        Start-Sleep -Seconds 2
    }
}
if (-not $kcOk) {
    Write-Warning "Keycloak ne repond pas sur le port 8084. Les connexions peuvent renvoyer 502 tant que Keycloak n'est pas pret."
}

Write-Host "Attente PostgreSQL (plus de recovery / pret pour les requetes)..."
& "$root\scripts\wait-postgres-ready.ps1" -ComposeDir $root

Write-Host "Liberation des ports $BackendPort (Docker + local) et $WebPort..."
& "$root\scripts\free-dev-port.ps1" -Port $BackendPort
& "$root\scripts\stop-tcp-port.ps1" -Port $WebPort

$backendPs1 = Join-Path $root "backend\run-local.ps1"
$frontendPs1 = Join-Path $root "frontend\run-web.ps1"

Write-Host "Lancement API Spring Boot (arriere-plan) sur le port $BackendPort..."
Start-Process powershell -ArgumentList @(
    '-NoExit',
    '-ExecutionPolicy', 'Bypass',
    '-File', $backendPs1,
    '-Port', $BackendPort
) -WindowStyle Minimized

Write-Host "Attente du demarrage de l'API..."
$ok = $false
for ($i = 0; $i -lt 60; $i++) {
    try {
        $r = Invoke-WebRequest -Uri "http://localhost:$BackendPort/api/auth/me" -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
    } catch {
        $code = $null
        if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
        if ($code -eq 401) { $ok = $true; break }
    }
    Start-Sleep -Seconds 2
}
if (-not $ok) {
    Write-Warning "L'API ne repond pas encore sur http://localhost:$BackendPort (401 attendu). Verifiez les logs du terminal backend."
}

Write-Host "Lancement Flutter Web (arriere-plan) sur le port $WebPort..."
Start-Process powershell -ArgumentList @(
    '-NoExit',
    '-ExecutionPolicy', 'Bypass',
    '-File', $frontendPs1,
    '-WebPort', $WebPort
) -WindowStyle Minimized

Write-Host "Termine. Ouvrez http://localhost:$WebPort dans le navigateur une fois Flutter compile."
