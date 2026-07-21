param(
    [int] $Port = 8082
)

# Start Backend with Keycloak Configuration
# This script ensures the backend can connect to Keycloak

Write-Host "Starting Backend with Keycloak Configuration..." -ForegroundColor Cyan
Write-Host ""

# Set environment variables
$env:KEYCLOAK_AUTH_SERVER_URL = "http://localhost:8084"
$env:KEYCLOAK_ADMIN_USERNAME = "admin"
$env:KEYCLOAK_ADMIN_PASSWORD = "admin"
$env:MINIO_ACCESS_KEY = "coffre_minio"
$env:MINIO_SECRET_KEY = "featen102003"

Write-Host "Environment variables set:" -ForegroundColor Green
Write-Host "  KEYCLOAK_AUTH_SERVER_URL = $env:KEYCLOAK_AUTH_SERVER_URL" -ForegroundColor White
Write-Host "  MINIO_ACCESS_KEY = $env:MINIO_ACCESS_KEY" -ForegroundColor White
Write-Host "  SERVER_PORT = $Port" -ForegroundColor White
Write-Host ""

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backendScript = Join-Path $root "backend\run-local.ps1"

Write-Host "Starting Spring Boot backend..." -ForegroundColor Cyan
Write-Host "Press Ctrl+C to stop" -ForegroundColor Yellow
Write-Host ""

& $backendScript -Port $Port
