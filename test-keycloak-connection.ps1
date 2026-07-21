# Keycloak Connection Diagnostic and Fix Script
# This script helps diagnose and fix Keycloak connection issues

Write-Host "================================================" -ForegroundColor Cyan
Write-Host "  Keycloak Connection Diagnostic Tool" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Check if Docker is running
Write-Host "[1/6] Checking Docker..." -ForegroundColor Yellow
try {
    $dockerStatus = docker info 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "✗ Docker is not running. Please start Docker Desktop first." -ForegroundColor Red
        exit 1
    }
    Write-Host "✓ Docker is running" -ForegroundColor Green
} catch {
    Write-Host "✗ Docker check failed: $_" -ForegroundColor Red
    exit 1
}
Write-Host ""

# Step 2: Check if Keycloak container is running
Write-Host "[2/6] Checking Keycloak container..." -ForegroundColor Yellow
$keycloakContainer = docker ps --filter "name=keycloak" --format "{{.Names}}" 2>&1
if ($keycloakContainer) {
    Write-Host "✓ Keycloak container is running: $keycloakContainer" -ForegroundColor Green
} else {
    Write-Host "✗ Keycloak container is NOT running" -ForegroundColor Red
    Write-Host "  Starting Keycloak..." -ForegroundColor Yellow
    docker-compose up -d keycloak
    Start-Sleep -Seconds 10
}
Write-Host ""

# Step 3: Test Keycloak accessibility from host
Write-Host "[3/6] Testing Keycloak accessibility from host..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "http://localhost:8084/realms/coffre-fort/.well-known/openid-configuration" -UseBasicParsing -TimeoutSec 5
    if ($response.StatusCode -eq 200) {
        Write-Host "✓ Keycloak is accessible at http://localhost:8084" -ForegroundColor Green
    } else {
        Write-Host "✗ Keycloak responded with status: $($response.StatusCode)" -ForegroundColor Red
    }
} catch {
    Write-Host "✗ Cannot reach Keycloak at http://localhost:8084" -ForegroundColor Red
    Write-Host "  Error: $_" -ForegroundColor Red
    Write-Host ""
    Write-Host "SOLUTION: Keycloak might still be starting up. Wait 30 seconds and try again." -ForegroundColor Yellow
    Write-Host "  Run: docker-compose logs -f keycloak" -ForegroundColor Yellow
    exit 1
}
Write-Host ""

# Step 4: Check backend configuration
Write-Host "[4/6] Checking backend configuration..." -ForegroundColor Yellow
$backendConfig = "backend\src\main\resources\application.properties"
if (Test-Path $backendConfig) {
    $content = Get-Content $backendConfig -Raw
    if ($content -match "keycloak\.auth-server-url=.*http://localhost:8084") {
        Write-Host "✓ Backend Keycloak URL is correctly configured" -ForegroundColor Green
    } else {
        Write-Host "✗ Backend Keycloak URL might be misconfigured" -ForegroundColor Red
        Write-Host "  Expected: http://localhost:8084" -ForegroundColor Yellow
    }
} else {
    Write-Host "✗ Backend configuration file not found" -ForegroundColor Red
}
Write-Host ""

# Step 5: Check if backend is running
Write-Host "[5/6] Checking if backend is running..." -ForegroundColor Yellow
try {
    $backendResponse = Invoke-WebRequest -Uri "http://localhost:8082/api/auth/me" -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
    Write-Host "✓ Backend is running on port 8082" -ForegroundColor Green
} catch {
    Write-Host "⚠ Backend is NOT running on port 8082" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "To start the backend, run:" -ForegroundColor Cyan
    Write-Host "  cd backend" -ForegroundColor White
    Write-Host '  $env:KEYCLOAK_AUTH_SERVER_URL="http://localhost:8084"' -ForegroundColor White
    Write-Host "  .\mvnw spring-boot:run" -ForegroundColor White
    Write-Host ""
}
Write-Host ""

# Step 6: Test Keycloak admin credentials
Write-Host "[6/6] Testing Keycloak admin credentials..." -ForegroundColor Yellow
try {
    $tokenResponse = Invoke-RestMethod -Uri "http://localhost:8084/realms/master/protocol/openid-connect/token" -Method POST -Body @{
        client_id = "admin-cli"
        username = "admin"
        password = "admin"
        grant_type = "password"
    } -UseBasicParsing -ErrorAction Stop
    
    if ($tokenResponse.access_token) {
        Write-Host "✓ Keycloak admin credentials are working" -ForegroundColor Green
    } else {
        Write-Host "✗ Keycloak admin credentials failed" -ForegroundColor Red
    }
} catch {
    Write-Host "✗ Keycloak admin authentication failed" -ForegroundColor Red
    Write-Host "  Error: $_" -ForegroundColor Red
    Write-Host ""
    Write-Host "SOLUTION: Check your Keycloak admin credentials in .env file" -ForegroundColor Yellow
    Write-Host "  Default: admin/admin" -ForegroundColor Yellow
}
Write-Host ""

# Summary
Write-Host "================================================" -ForegroundColor Cyan
Write-Host "  Diagnostic Complete" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "If you're still having connection issues:" -ForegroundColor Yellow
Write-Host ""
Write-Host "1. If backend runs LOCALLY (outside Docker):" -ForegroundColor Cyan
Write-Host "   KEYCLOAK_AUTH_SERVER_URL should be: http://localhost:8084" -ForegroundColor White
Write-Host ""
Write-Host "2. If backend runs IN DOCKER:" -ForegroundColor Cyan
Write-Host "   KEYCLOAK_AUTH_SERVER_URL should be: http://keycloak:8080" -ForegroundColor White
Write-Host "   (Uncomment the backend section in docker-compose.yml)" -ForegroundColor White
Write-Host ""
Write-Host "3. Quick fix - Restart everything:" -ForegroundColor Cyan
Write-Host "   docker-compose down --remove-orphans" -ForegroundColor White
Write-Host "   docker-compose up -d" -ForegroundColor White
Write-Host "   Wait 30 seconds, then start backend" -ForegroundColor White
Write-Host ""
