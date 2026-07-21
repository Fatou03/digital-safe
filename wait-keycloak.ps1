# Script pour surveiller le démarrage de Keycloak
# Usage: .\wait-keycloak.ps1

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "   ATTENTE DE KEYCLOAK" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

$maxWait = 180 # 3 minutes max
$interval = 10 # Vérifier toutes les 10 secondes
$elapsed = 0

Write-Host "Démarrage en cours..." -ForegroundColor Yellow
Write-Host "Timeout : $maxWait secondes" -ForegroundColor Gray
Write-Host "Vérification toutes les $interval secondes" -ForegroundColor Gray
Write-Host ""

while ($elapsed -lt $maxWait) {
    try {
        $response = Invoke-WebRequest -Uri "http://localhost:8084" -Method GET -TimeoutSec 5 -ErrorAction Stop
        
        Write-Host "`n========================================" -ForegroundColor Green
        Write-Host "  ✓ KEYCLOAK EST PRÊT !" -ForegroundColor Green
        Write-Host "========================================`n" -ForegroundColor Green
        
        Write-Host "Temps de démarrage : $elapsed secondes" -ForegroundColor White
        Write-Host "URL : http://localhost:8084" -ForegroundColor White
        Write-Host "Admin Console : http://localhost:8084/admin" -ForegroundColor White
        Write-Host ""
        Write-Host "Identifiants par défaut :" -ForegroundColor Yellow
        Write-Host "  Username : admin" -ForegroundColor White
        Write-Host "  Password : admin" -ForegroundColor White
        Write-Host ""
        Write-Host "Realm :" -ForegroundColor Yellow
        Write-Host "  Nom : coffre-fort" -ForegroundColor White
        Write-Host ""
        
        exit 0
        
    } catch {
        $elapsed += $interval
        $remaining = $maxWait - $elapsed
        
        if ($remaining -gt 0) {
            Write-Host "  [$elapsed/$maxWait s] En cours... $remaining s restantes" -ForegroundColor Gray
            Start-Sleep -Seconds $interval
        }
    }
}

Write-Host "`n========================================" -ForegroundColor Red
Write-Host "  ✗ TIMEOUT - Keycloak n'est pas prêt" -ForegroundColor Red
Write-Host "========================================`n" -ForegroundColor Red

Write-Host "Vérifiez les logs :" -ForegroundColor Yellow
Write-Host "  docker logs nouveaucoffre-keycloak-1 --tail 50" -ForegroundColor White
Write-Host ""
Write-Host "Ou redémarrez :" -ForegroundColor Yellow
Write-Host "  docker restart nouveaucoffre-keycloak-1" -ForegroundColor White
Write-Host ""
