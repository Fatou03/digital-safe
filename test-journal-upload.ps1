# Script de test : Vérification du journal d'upload
# Usage: .\test-journal-upload.ps1

$ErrorActionPreference = "Stop"

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "   TEST JOURNAL UPLOAD" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# Configuration
$backendUrl = "http://localhost:8082"
$token = ""

# Étape 1 : Vérifier si le backend est accessible
Write-Host "[1/5] Vérification du backend..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "$backendUrl/actuator/health" -Method GET -TimeoutSec 5
    Write-Host "  ✓ Backend accessible" -ForegroundColor Green
} catch {
    Write-Host "  ✗ Backend non accessible. Démarrez-le avec: cd backend; .\mvnw spring-boot:run" -ForegroundColor Red
    exit 1
}

# Étape 2 : Récupérer le token JWT
Write-Host "`n[2/5] Authentification..." -ForegroundColor Yellow
Write-Host "  Email : " -NoNewline
$email = Read-Host
Write-Host "  Mot de passe : " -NoNewline
$password = Read-Host -AsSecureString

$BSTR = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($password)
$plainPassword = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($BSTR)

try {
    $loginBody = @{
        email = $email
        motDePasse = $plainPassword
    } | ConvertTo-Json

    $loginResponse = Invoke-RestMethod -Uri "$backendUrl/api/auth/login/password" -Method POST -ContentType "application/json" -Body $loginBody
    $token = $loginResponse.accessToken
    Write-Host "  ✓ Authentifié avec succès" -ForegroundColor Green
} catch {
    Write-Host "  ✗ Échec d'authentification : $_" -ForegroundColor Red
    exit 1
}

# Étape 3 : Vérifier le journal personnel
Write-Host "`n[3/5] Récupération du journal personnel..." -ForegroundColor Yellow
$headers = @{ "Authorization" = "Bearer $token" }

try {
    $journal = Invoke-RestMethod -Uri "$backendUrl/api/journal" -Headers $headers
    Write-Host "  ✓ Journal récupéré : $($journal.Count) entrées" -ForegroundColor Green
    
    # Filtrer les actions UPLOAD
    $uploads = $journal | Where-Object { $_.action -eq "UPLOAD" }
    
    if ($uploads.Count -gt 0) {
        Write-Host "`n  📄 Derniers uploads (personnel) :" -ForegroundColor Cyan
        $uploads | Select-Object -First 5 | ForEach-Object {
            Write-Host "    - $($_.description) ($($_.timestamp))" -ForegroundColor White
        }
    } else {
        Write-Host "  ⚠️  Aucun upload trouvé dans le journal personnel" -ForegroundColor Yellow
    }
} catch {
    Write-Host "  ✗ Erreur lors de la récupération du journal : $_" -ForegroundColor Red
}

# Étape 4 : Vérifier les statistiques d'actions
Write-Host "`n[4/5] Statistiques des actions..." -ForegroundColor Yellow

try {
    $allJournal = Invoke-RestMethod -Uri "$backendUrl/api/journal" -Headers $headers
    
    $actionStats = $allJournal | Group-Object -Property action | Sort-Object Count -Descending
    
    Write-Host "  📊 Répartition des actions :" -ForegroundColor Cyan
    $actionStats | ForEach-Object {
        $bar = "█" * [math]::Ceiling($_.Count / 2)
        Write-Host "    $($_.Name.PadRight(25)) $($bar) ($($_.Count))" -ForegroundColor White
    }
    
    # Chercher UPLOAD
    $uploadCount = ($allJournal | Where-Object { $_.action -eq "UPLOAD" }).Count
    if ($uploadCount -eq 0) {
        Write-Host "`n  ⚠️  AUCUNE action UPLOAD trouvée !" -ForegroundColor Red
        Write-Host "  → Le problème est confirmé : les uploads ne sont pas journalisés" -ForegroundColor Yellow
    } else {
        Write-Host "`n  ✓ $uploadCount upload(s) trouvé(s) dans le journal" -ForegroundColor Green
    }
} catch {
    Write-Host "  ✗ Erreur : $_" -ForegroundColor Red
}

# Étape 5 : Tester un upload et vérifier la journalisation
Write-Host "`n[5/5] Test d'upload avec vérification..." -ForegroundColor Yellow

# Créer un fichier de test
$testFile = "$env:TEMP\test-upload-$(Get-Date -Format 'yyyyMMdd-HHmmss').txt"
"Contenu de test - $(Get-Date)" | Out-File -FilePath $testFile -Encoding UTF8

Write-Host "  Fichier de test créé : $testFile" -ForegroundColor Gray

# Note : Un upload complet nécessite le chiffrement côté client
# Ici on vérifie juste si le endpoint de journal fonctionne
try {
    $journalAvant = (Invoke-RestMethod -Uri "$backendUrl/api/journal" -Headers $headers).Count
    
    Write-Host "  ⚠️  Pour tester un upload complet, utilisez l'application Flutter" -ForegroundColor Yellow
    Write-Host "  Nombre d'entrées dans le journal : $journalAvant" -ForegroundColor White
    
    Write-Host "`n  📋 Instructions :" -ForegroundColor Cyan
    Write-Host "    1. Uploadez un document via l'application" -ForegroundColor White
    Write-Host "    2. Revenez ici et appuyez sur Entrée" -ForegroundColor White
    Write-Host "    3. Le script vérifiera si l'upload a été journalisé" -ForegroundColor White
    
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeEnter")
    
    $journalApres = (Invoke-RestMethod -Uri "$backendUrl/api/journal" -Headers $headers)
    $nouvellesEntries = $journalApres.Count - $journalAvant
    
    if ($nouvellesEntries -gt 0) {
        Write-Host "`n  ✓ $nouvellesEntries nouvelle(s) entrée(s) dans le journal" -ForegroundColor Green
        
        $dernierUpload = $journalApres | Where-Object { $_.action -eq "UPLOAD" } | Select-Object -First 1
        if ($dernierUpload) {
            Write-Host "  Dernier upload :" -ForegroundColor Cyan
            Write-Host "    Action : $($dernierUpload.action)" -ForegroundColor White
            Write-Host "    Description : $($dernierUpload.description)" -ForegroundColor White
            Write-Host "    Timestamp : $($dernierUpload.timestamp)" -ForegroundColor White
            Write-Host "    Statut : $($dernierUpload.statut)" -ForegroundColor White
        } else {
            Write-Host "  ⚠️  Mais aucune action UPLOAD trouvée" -ForegroundColor Yellow
        }
    } else {
        Write-Host "  ✗ Aucune nouvelle entrée dans le journal" -ForegroundColor Red
    }
} catch {
    Write-Host "  ✗ Erreur : $_" -ForegroundColor Red
}

# Nettoyage
Remove-Item $testFile -ErrorAction SilentlyContinue

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "   TEST TERMINÉ" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

Write-Host "📖 Pour plus de détails, consultez : DIAGNOSTIC_JOURNAL_UPLOAD.md`n" -ForegroundColor Yellow
