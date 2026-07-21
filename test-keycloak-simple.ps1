# Simple Keycloak Connection Test
Write-Host "================================================" -ForegroundColor Cyan
Write-Host "  Keycloak Connection Test" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""

# Test 1: Check Docker
Write-Host "[1/4] Checking Docker..." -ForegroundColor Yellow
$dockerCheck = docker ps 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "✓ Docker is running" -ForegroundColor Green
} else {
    Write-Host "✗ Docker is NOT running. Please start Docker Desktop." -ForegroundColor Red
    exit 1
}
Write-Host ""

# Test 2: Check Keycloak container
Write-Host "[2/4] Checking Keycloak container..." -ForegroundColor Yellow
$keycloak = docker ps --filter "name=keycloak" --format "{{.Names}}" 2>&1
if ($keycloak) {
    Write-Host "✓ Keycloak is running: $keycloak" -ForegroundColor Green
} else {
    Write-Host "✗ Keycloak is NOT running" -ForegroundColor Red
    Write-Host "  Run: docker-compose up -d" -ForegroundColor Yellow
    exit 1
}
Write-Host ""

# Test 3: Test Keycloak URL
Write-Host "[3/4] Testing Keycloak URL..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "http://localhost:8084/realms/coffre-fort/.well-known/openid-configuration" -UseBasicParsing -TimeoutSec 5
    if ($response.StatusCode -eq 200) {
        Write-Host "✓ Keycloak is accessible at http://localhost:8084" -ForegroundColor Green
    }
} catch {
    Write-Host "✗ Cannot reach Keycloak at http://localhost:8084" -ForegroundColor Red
    Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host ""
    Write-Host "SOLUTION:" -ForegroundColor Yellow
    Write-Host "  1. Wait 30 seconds (Keycloak might still be starting)" -ForegroundColor White
    Write-Host "  2. Check logs: docker-compose logs -f keycloak" -ForegroundColor White
    exit 1
}
Write-Host ""

# Test 4: Test admin credentials
Write-Host "[4/4] Testing Keycloak admin login..." -ForegroundColor Yellow
try {
    $token = Invoke-RestMethod -Uri "http://localhost:8084/realms/master/protocol/openid-connect/token" -Method POST -Body @{
        client_id = "admin-cli"
        username = "admin"
        password = "admin"
        grant_type = "password"
    } -UseBasicParsing -ErrorAction Stop
    
    if ($token.access_token) {
        Write-Host "✓ Admin credentials work (admin/admin)" -ForegroundColor Green
    }
} catch {
    Write-Host "✗ Admin login failed" -ForegroundColor Red
    Write-Host "  Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  Check your .env file for correct credentials" -ForegroundColor Yellow
}
Write-Host ""

Write-Host "================================================" -ForegroundColor Cyan
Write-Host "  Diagnostic Complete" -ForegroundColor Cyan
Write-Host "================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "If all tests passed but login still fails:" -ForegroundColor Yellow
Write-Host ""
Write-Host "Your backend needs the KEYCLOAK_AUTH_SERVER_URL environment variable:" -ForegroundColor Cyan
Write-Host ""
Write-Host "START BACKEND WITH:" -ForegroundColor Green
Write-Host '  cd backend' -ForegroundColor White
Write-Host '  $env:KEYCLOAK_AUTH_SERVER_URL="http://localhost:8084"' -ForegroundColor White
Write-Host '  .\mvnw spring-boot:run' -ForegroundColor White
Write-Host ""
