param(
    [int] $Port = 8082,
    [switch] $Background
)
$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
# MailHog SMTP est exposé sur 1026 (port hôte) dans docker-compose.yml
if (-not $env:SPRING_MAIL_PORT -or $env:SPRING_MAIL_PORT.Trim().Length -eq 0) {
    $env:SPRING_MAIL_PORT = '2525'
}
if (-not $env:SPRING_DATASOURCE_URL -or $env:SPRING_DATASOURCE_URL.Trim().Length -eq 0) {
    $env:SPRING_DATASOURCE_URL = 'jdbc:postgresql://localhost:5432/coffre_db'
}
if (-not $env:SPRING_DATASOURCE_USERNAME -or $env:SPRING_DATASOURCE_USERNAME.Trim().Length -eq 0) {
    $env:SPRING_DATASOURCE_USERNAME = 'postgres'
}
if (-not $env:SPRING_DATASOURCE_PASSWORD -or $env:SPRING_DATASOURCE_PASSWORD.Trim().Length -eq 0) {
    $env:SPRING_DATASOURCE_PASSWORD = 'password'
}
# Libere Docker (conteneur sur 8082) + processus local (java) — necessaire si "Port 8082 already in use"
& "$scriptDir\..\scripts\free-dev-port.ps1" -Port $Port
# Evite "FATAL: the database system is in recovery mode" si l'API demarre trop tot apres docker compose up
& "$scriptDir\..\scripts\wait-postgres-ready.ps1" -ComposeDir (Join-Path $scriptDir '..')
Set-Location $scriptDir
if ($Background) {
    $mvnwCmd = Join-Path $scriptDir 'mvnw.cmd'
    if (-not (Test-Path $mvnwCmd)) {
        $mvnwCmd = Join-Path $scriptDir 'mvnw'
    }
    Start-Process -FilePath $mvnwCmd -ArgumentList @(
        'spring-boot:run',
        "-Dspring-boot.run.arguments=--server.port=$Port"
    ) -WorkingDirectory $scriptDir -NoNewWindow | Out-Null
    Write-Host "API lancée en arrière-plan sur le port $Port."
    exit 0
}

.\mvnw spring-boot:run "-Dspring-boot.run.arguments=--server.port=$Port"
