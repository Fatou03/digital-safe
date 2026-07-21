# Script de redémarrage complet de l'environnement de développement
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Redemarrage de l'environnement Dev" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# Étape 1: Vérifier Docker
Write-Host "[1/5] Verification de Docker..." -ForegroundColor Yellow
try {
    $dockerInfo = docker info 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERREUR] Docker ne repond pas!" -ForegroundColor Red
        Write-Host "Solution:" -ForegroundColor Yellow
        Write-Host "  1. Ouvrez Docker Desktop" -ForegroundColor Yellow
        Write-Host "  2. Attendez qu'il affiche 'Running'" -ForegroundColor Yellow
        Write-Host "  3. Relancez ce script" -ForegroundColor Yellow
        exit 1
    }
    Write-Host "[OK] Docker fonctionne" -ForegroundColor Green
} catch {
    Write-Host "[ERREUR] Docker n'est pas installe ou ne repond pas" -ForegroundColor Red
    exit 1
}

# Étape 2: Arrêter les conteneurs existants
Write-Host "`n[2/5] Arret des conteneurs existants..." -ForegroundColor Yellow
docker-compose down 2>&1 | Out-Null
Write-Host "[OK] Conteneurs arretes" -ForegroundColor Green

# Étape 3: Démarrer les services
Write-Host "`n[3/5] Demarrage des services (PostgreSQL, Keycloak, MinIO, MailHog)..." -ForegroundColor Yellow
docker-compose up -d
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERREUR] Echec du demarrage des services" -ForegroundColor Red
    exit 1
}
Write-Host "[OK] Services demarres" -ForegroundColor Green

# Étape 4: Attendre que les services soient prêts
Write-Host "`n[4/5] Attente que les services soient prets..." -ForegroundColor Yellow
Write-Host "  - PostgreSQL..." -ForegroundColor Gray
Start-Sleep -Seconds 5

Write-Host "  - Keycloak..." -ForegroundColor Gray
$maxRetries = 12  # 2 minutes max
$retryCount = 0
$keycloakReady = $false

while ($retryCount -lt $maxRetries) {
    try {
        $response = Invoke-WebRequest -Uri "http://localhost:8084" -Method Get -TimeoutSec 5 -ErrorAction Stop
        if ($response.StatusCode -eq 200 -or $response.StatusCode -eq 302) {
            $keycloakReady = $true
            break
        }
    } catch {
        # Keycloak n'est pas encore prêt
    }
    
    $retryCount++
    Write-Host "    ... attente ($retryCount/$maxRetries)" -ForegroundColor Gray
    Start-Sleep -Seconds 10
}

if ($keycloakReady) {
    Write-Host "[OK] Keycloak est pret" -ForegroundColor Green
} else {
    Write-Host "[WARNING] Keycloak n'est pas encore pret, mais on continue..." -ForegroundColor Yellow
    Write-Host "  Il peut prendre quelques minutes supplementaires" -ForegroundColor Yellow
}

Write-Host "  - MinIO..." -ForegroundColor Gray
Write-Host "  - MailHog..." -ForegroundColor Gray

# Étape 5: Vérifier les conteneurs
Write-Host "`n[5/5] Verification des conteneurs..." -ForegroundColor Yellow
$containers = docker ps --format "{{.Names}}: {{.Status}}"
Write-Host $containers -ForegroundColor Green

# Résumé
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Resume des Services" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$services = @(
    @{Name="PostgreSQL"; Port="5432"; Container="nouveaucoffre-postgres-1"},
    @{Name="Keycloak"; Port="8084"; Container="nouveaucoffre-keycloak-1"},
    @{Name="MinIO"; Port="9000/9001"; Container="nouveaucoffre-minio-1"},
    @{Name="MailHog"; Port="1025/8025"; Container="nouveaucoffre-mailhog-1"}
)

foreach ($service in $services) {
    $container = docker ps --filter "name=$($service.Container)" --format "{{.Status}}"
    if ($container) {
        Write-Host "  [OK] $($service.Name) (port $($service.Port))" -ForegroundColor Green
    } else {
        Write-Host "  [ERREUR] $($service.Name) (port $($service.Port))" -ForegroundColor Red
    }
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Prochaines Etapes" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

Write-Host "1. Demarrer le backend:" -ForegroundColor Yellow
Write-Host "   cd backend" -ForegroundColor Gray
Write-Host "   mvn spring-boot:run`n" -ForegroundColor Gray

Write-Host "2. Demarrer le frontend:" -ForegroundColor Yellow
Write-Host "   cd frontend" -ForegroundColor Gray
Write-Host "   flutter run -d edge --web-port 23602`n" -ForegroundColor Gray

Write-Host "3. Tester l'inscription:" -ForegroundColor Yellow
Write-Host "   .\test-keycloak-connection.ps1`n" -ForegroundColor Gray

Write-Host "L'environnement est maintenant pret! 🚀" -ForegroundColor Green
