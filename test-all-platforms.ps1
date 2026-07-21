# Script de test multi-plateforme pour Coffre Fort
# Usage: .\test-all-platforms.ps1

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  COFFRE FORT - TEST MULTI-PLATEFORME" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Test 1: Tests automatisés
Write-Host "[1/4] Tests unitaires et widget..." -ForegroundColor Yellow
Set-Location frontend
flutter test
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Tests Flutter échoués!" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Tests Flutter passés" -ForegroundColor Green
Write-Host ""

# Test 2: Analyse du code
Write-Host "[2/4] Analyse du code Flutter..." -ForegroundColor Yellow
flutter analyze
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Analyse Flutter échouée!" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Analyse Flutter OK" -ForegroundColor Green
Set-Location ..
Write-Host ""

# Test 3: Backend
Write-Host "[3/4] Tests backend Spring Boot..." -ForegroundColor Yellow
Set-Location backend
mvn test -q
if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Tests backend échoués!" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Tests backend passés" -ForegroundColor Green
Set-Location ..
Write-Host ""

# Test 4: Lister les devices disponibles
Write-Host "[4/4] Devices disponibles:" -ForegroundColor Yellow
Set-Location frontend
flutter devices
Write-Host ""

# Menu de sélection de plateforme
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  SÉLECTION DE PLATEFORME" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "1. Android (émulateur ou device)" -ForegroundColor White
Write-Host "2. iOS (simulator - macOS uniquement)" -ForegroundColor White
Write-Host "3. Web (Chrome)" -ForegroundColor White
Write-Host "4. Web (Edge)" -ForegroundColor White
Write-Host "5. Windows Desktop" -ForegroundColor White
Write-Host "6. Web (Release Build)" -ForegroundColor White
Write-Host "7. Quitter" -ForegroundColor White
Write-Host ""

$choice = Read-Host "Votre choix (1-7)"

switch ($choice) {
    "1" {
        Write-Host ""
        Write-Host "🚀 Lancement sur Android..." -ForegroundColor Green
        flutter run -d android
    }
    "2" {
        Write-Host ""
        Write-Host "🚀 Lancement sur iOS..." -ForegroundColor Green
        flutter run -d ios
    }
    "3" {
        Write-Host ""
        Write-Host "🚀 Lancement sur Chrome..." -ForegroundColor Green
        flutter run -d chrome
    }
    "4" {
        Write-Host ""
        Write-Host "🚀 Lancement sur Edge..." -ForegroundColor Green
        flutter run -d edge
    }
    "5" {
        Write-Host ""
        Write-Host "🚀 Lancement sur Windows..." -ForegroundColor Green
        flutter run -d windows
    }
    "6" {
        Write-Host ""
        Write-Host "🔨 Build Web Release..." -ForegroundColor Green
        flutter build web --release
        Write-Host ""
        Write-Host "✅ Build terminé dans: frontend/build/web/" -ForegroundColor Green
        Write-Host "📁 Ouvrir avec: npx serve build/web" -ForegroundColor Yellow
    }
    "7" {
        Write-Host ""
        Write-Host "👋 Au revoir!" -ForegroundColor Green
        exit 0
    }
    default {
        Write-Host ""
        Write-Host "❌ Choix invalide" -ForegroundColor Red
        exit 1
    }
}
