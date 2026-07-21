param(
    [string] $ComposeDir,
    [int] $MaxAttempts = 90,
    [int] $SleepSeconds = 2
)
$ErrorActionPreference = 'Continue'

if (-not $ComposeDir) {
    $ComposeDir = Split-Path -Parent $PSScriptRoot
}

$composeFile = Join-Path $ComposeDir 'docker-compose.yml'
if (-not (Test-Path $composeFile)) {
    Write-Warning "docker-compose.yml introuvable sous $ComposeDir - attente Postgres ignoree."
    exit 0
}

$dockerAvailable = $false
try {
    $null = docker version 2>$null
    if ($LASTEXITCODE -eq 0) { $dockerAvailable = $true }
} catch {
    $dockerAvailable = $false
}
if (-not $dockerAvailable) {
    Write-Host 'Docker indisponible : attente Postgres ignoree.'
    exit 0
}

$cid = $null
Push-Location $ComposeDir
try {
    $list = @(docker compose ps -q postgres 2>$null) | Where-Object { $_ }
    if ($list -and $list.Count -gt 0) {
        $candidate = $list[0].ToString().Trim()
        if ($candidate -match '^[0-9a-f]{12,}$') {
            $cid = $candidate
        }
    }
} finally {
    Pop-Location
}

if (-not $cid) {
    Write-Host 'Pas de service postgres dans ce compose (ou stack arretee) : attente ignoree.'
    exit 0
}

Write-Host "Attente PostgreSQL (conteneur $cid) ..."
for ($i = 0; $i -lt $MaxAttempts; $i++) {
    $null = docker exec $cid psql -U postgres -d coffre_db -c 'SELECT 1' 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host 'PostgreSQL est pret.'
        exit 0
    }
    Start-Sleep -Seconds $SleepSeconds
}

Write-Warning "PostgreSQL pas pret apres $($MaxAttempts * $SleepSeconds)s. Verifiez : docker logs $cid"
exit 1
