# Script de diagnostic et réparation de Keycloak
# Usage: .\fix-keycloak.ps1

$ErrorActionPreference = "Stop"

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "   DIAGNOSTIC KEYCLOAK" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# Étape 1 : Vérifier l'état du conteneur
Write-Host "[1/6] Vérification du conteneur Keycloak..." -ForegroundColor Yellow
$keycloakContainer = docker ps -a --filter "name=keycloak" --format "{{.Names}}"

if (-not $keycloakContainer) {
    Write-Host "  ✗ Conteneur Keycloak non trouvé" -ForegroundColor Red
    Write-Host "  → Tentative de redémarrage avec docker-compose..." -ForegroundColor Yellow
    
    docker-compose up -d keycloak
    Start-Sleep -Seconds 5
    
    $keycloakContainer = docker ps -a --filter "name=keycloak" --format "{{.Names}}"
    if (-not $keycloakContainer) {
        Write-Host "  ✗ Impossible de créer le conteneur Keycloak" -ForegroundColor Red
        exit 1
    }
}

$keycloakStatus = docker ps -a --filter "name=keycloak" --format "{{.Status}}"
Write-Host "  Conteneur : $keycloakContainer" -ForegroundColor Gray
Write-Host "  Statut : $keycloakStatus" -ForegroundColor Gray

# Étape 2 : Vérifier les logs d'erreur
Write-Host "`n[2/6] Analyse des logs..." -ForegroundColor Yellow
$recentLogs = docker logs $keycloakContainer --tail 100 2>&1

# Chercher les erreurs courantes
if ($recentLogs -match "ERROR") {
    Write-Host "  ⚠️  Erreurs détectées dans les logs :" -ForegroundColor Red
    $recentLogs | Select-String "ERROR" | Select-Object -Last 5 | ForEach-Object {
        Write-Host "    $_" -ForegroundColor Red
    }
} else {
    Write-Host "  ✓ Aucune erreur critique dans les logs" -ForegroundColor Green
}

# Chercher si Keycloak est prêt
if ($recentLogs -match "started in") {
    Write-Host "  ✓ Keycloak a démarré avec succès" -ForegroundColor Green
} elseif ($recentLogs -match "Quarkus augmentation completed") {
    Write-Host "  ⚠️  Keycloak est en cours de démarrage (augmentation terminée)" -ForegroundColor Yellow
    Write-Host "  → Peut prendre 1-2 minutes supplémentaires..." -ForegroundColor Yellow
}

# Étape 3 : Tester la connectivité
Write-Host "`n[3/6] Test de connectivité..." -ForegroundColor Yellow

try {
    $response = Invoke-WebRequest -Uri "http://localhost:8084" -Method GET -TimeoutSec 10
    Write-Host "  ✓ Keycloak répond sur http://localhost:8084" -ForegroundColor Green
    Write-Host "  → HTTP $($response.StatusCode)" -ForegroundColor Gray
    exit 0
} catch {
    Write-Host "  ✗ Keycloak ne répond pas encore" -ForegroundColor Red
    
    # Vérifier si le port est en écoute
    $portCheck = netstat -an | Select-String ":8084.*LISTENING"
    if ($portCheck) {
        Write-Host "  ⚠️  Le port 8084 est en écoute mais Keycloak ne répond pas" -ForegroundColor Yellow
        Write-Host "  → Keycloak est probablement en cours de démarrage" -ForegroundColor Yellow
    } else {
        Write-Host "  ✗ Le port 8084 n'est pas en écoute" -ForegroundColor Red
        Write-Host "  → Keycloak n'est pas encore prêt" -ForegroundColor Yellow
    }
}

# Étape 4 : Afficher les dernières lignes de log
Write-Host "`n[4/6] Dernières lignes de log (30 dernières) :" -ForegroundColor Yellow
docker logs $keycloakContainer --tail 30 2>&1 | ForEach-Object {
    if ($_ -match "ERROR") {
        Write-Host "  $_" -ForegroundColor Red
    } elseif ($_ -match "WARN") {
        Write-Host "  $_" -ForegroundColor Yellow
    } else {
        Write-Host "  $_" -ForegroundColor Gray
    }
}

# Étape 5 : Solutions
Write-Host "`n[5/6] Solutions possibles :" -ForegroundColor Yellow

Write-Host "`n  Option 1 : Attendre que Keycloak démarre (recommandé)" -ForegroundColor Cyan
Write-Host "    Keycloak peut prendre 2-5 minutes au premier démarrage." -ForegroundColor Gray
Write-Host "    Patientez 2 minutes, puis réessayez." -ForegroundColor Gray

Write-Host "`n  Option 2 : Redémarrer Keycloak" -ForegroundColor Cyan
$restartChoice = Read-Host "    Redémarrer maintenant ? (o/n)"

if ($restartChoice -eq 'o' -or $restartChoice -eq 'O') {
    Write-Host "`n  Redémarrage de Keycloak..." -ForegroundColor Yellow
    
    # Arrêter le conteneur
    Write-Host "  Arrêt en cours..." -ForegroundColor Gray
    docker stop $keycloakContainer
    
    Start-Sleep -Seconds 3
    
    # Redémarrer
    Write-Host "  Redémarrage..." -ForegroundColor Gray
    docker start $keycloakContainer
    
    Write-Host "  ✓ Keycloak redémarré" -ForegroundColor Green
    Write-Host "  → Attendez 2-3 minutes avant de tester" -ForegroundColor Yellow
    
    # Option pour suivre les logs en temps réel
    $followLogs = Read-Host "`n  Voulez-vous suivre les logs en temps réel ? (o/n)"
    if ($followLogs -eq 'o' -or $followLogs -eq 'O') {
        Write-Host "`n  Affichage des logs (Ctrl+C pour quitter)..." -ForegroundColor Yellow
        docker logs -f $keycloakContainer
    }
}

# Étape 6 : Vérification finale
Write-Host "`n[6/6] Vérification finale..." -ForegroundColor Yellow

Start-Sleep -Seconds 10

try {
    $response = Invoke-WebRequest -Uri "http://localhost:8084" -Method GET -TimeoutSec 10
    Write-Host "`n  =======================================" -ForegroundColor Green
    Write-Host "  ✓ KEYCLOAK EST OPÉRATIONNEL !" -ForegroundColor Green
    Write-Host "  =======================================" -ForegroundColor Green
    Write-Host "`n  URL : http://localhost:8084" -ForegroundColor White
    Write-Host "  Admin : admin / admin (ou votre mot de passe)" -ForegroundColor White
    Write-Host "  Realm : coffre-fort" -ForegroundColor White
    Write-Host "`n" -ForegroundColor Green
} catch {
    Write-Host "`n  ⚠️  Keycloak n'est pas encore prêt" -ForegroundColor Yellow
    Write-Host "  → Attendez encore 1-2 minutes" -ForegroundColor Gray
    Write-Host "  → Puis rafraîchissez la page" -ForegroundColor Gray
    Write-Host "`n  Pour vérifier manuellement :" -ForegroundColor Cyan
    Write-Host "    docker logs nouveaucoffre-keycloak-1 --tail 20" -ForegroundColor White
    Write-Host "    curl http://localhost:8084" -ForegroundColor White
    Write-Host "`n" -ForegroundColor White
}

Write-Host "========================================`n" -ForegroundColor Cyan
