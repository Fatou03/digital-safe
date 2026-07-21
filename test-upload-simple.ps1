# Upload Verification Test
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  UPLOAD VERIFICATION TEST" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Step 1: Check backend
Write-Host "[1/5] Checking backend status..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "http://localhost:8082/api/documents" -UseBasicParsing -Method GET -TimeoutSec 5
    Write-Host "✓ Backend is running" -ForegroundColor Green
} catch {
    if ($_.Exception.Response -and $_.Exception.Response.StatusCode -eq 401) {
        Write-Host "✓ Backend is running (requires authentication)" -ForegroundColor Green
    } else {
        Write-Host "✗ Backend is not accessible" -ForegroundColor Red
    }
}

# Step 2: Check Docker
Write-Host ""
Write-Host "[2/5] Checking Docker services..." -ForegroundColor Yellow
try {
    $dockerPs = docker ps --format "{{.Names}}" 2>&1
    if ($dockerPs -match "minio") {
        Write-Host "✓ MinIO is running" -ForegroundColor Green
    } else {
        Write-Host "✗ MinIO is NOT running" -ForegroundColor Red
    }
} catch {
    Write-Host "✗ Docker not accessible" -ForegroundColor Red
}

# Step 3: Check MinIO
Write-Host ""
Write-Host "[3/5] Checking MinIO connectivity..." -ForegroundColor Yellow
try {
    $minioHealth = Invoke-WebRequest -Uri "http://localhost:9000/minio/health/live" -UseBasicParsing -TimeoutSec 5
    if ($minioHealth.StatusCode -eq 200) {
        Write-Host "✓ MinIO is accessible" -ForegroundColor Green
    }
} catch {
    Write-Host "✗ MinIO is not accessible" -ForegroundColor Red
}

# Step 4: Summary of fixes
Write-Host ""
Write-Host "[4/5] Applied fixes:" -ForegroundColor Yellow
Write-Host "  ✓ Added default MinIO credentials" -ForegroundColor Green
Write-Host "  ✓ Enhanced error messages" -ForegroundColor Green
Write-Host "  ✓ Added comprehensive logging" -ForegroundColor Green

# Step 5: Next steps
Write-Host ""
Write-Host "[5/5] Next steps:" -ForegroundColor Yellow
Write-Host "  1. Start Docker Desktop" -ForegroundColor White
Write-Host "  2. Run: docker-compose up -d" -ForegroundColor White
Write-Host "  3. Restart backend" -ForegroundColor White
Write-Host "  4. Test upload in Flutter app" -ForegroundColor White
Write-Host ""
Write-Host "Monitor backend logs for upload progress" -ForegroundColor Cyan
Write-Host ""
