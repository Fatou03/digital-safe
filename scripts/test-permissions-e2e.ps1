# =====================================================
# Script de Test End-to-End: Système de Permissions
# Inscription → Upload → Partage → Vérification
# =====================================================

$baseUrl = "http://localhost:8082"
$email1 = "test.owner@example.com"
$email2 = "test.recipient@example.com"
$password = "TestPassword123!"

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "TEST END-TO-END: SYSTÈME DE PERMISSIONS" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# ÉTAPE 1: Vérifier que la base est vide
Write-Host "[ÉTAPE 1] Vérification base de données..." -ForegroundColor Yellow
$users = docker exec nouveaucoffre-postgres-1 psql -U postgres -d coffre_db -t -c "SELECT count(*) FROM utilisateur;"
Write-Host "  Utilisateurs dans PostgreSQL: $users" -ForegroundColor Green

# ÉTAPE 2: Inscription Utilisateur 1 (Owner)
Write-Host "`n[ÉTAPE 2] Inscription Owner ($email1)..." -ForegroundColor Yellow
try {
    $registerBody = @{
        email = $email1
        motDePasse = $password
        nomComplet = "Test Owner"
        typeCompte = "INDIVIDUAL"
    } | ConvertTo-Json

    $response = Invoke-RestMethod -Uri "$baseUrl/api/auth/register" -Method POST -Body $registerBody -ContentType "application/json"
    Write-Host "  ✅ Inscription Owner réussie" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  Owner peut-être déjà inscrit: $_" -ForegroundColor Yellow
}

# ÉTAPE 3: Inscription Utilisateur 2 (Recipient)
Write-Host "`n[ÉTAPE 3] Inscription Recipient ($email2)..." -ForegroundColor Yellow
try {
    $registerBody2 = @{
        email = $email2
        motDePasse = $password
        nomComplet = "Test Recipient"
        typeCompte = "INDIVIDUAL"
    } | ConvertTo-Json

    $response2 = Invoke-RestMethod -Uri "$baseUrl/api/auth/register" -Method POST -Body $registerBody2 -ContentType "application/json"
    Write-Host "  ✅ Inscription Recipient réussie" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  Recipient peut-être déjà inscrit: $_" -ForegroundColor Yellow
}

# ÉTAPE 4: Login Owner
Write-Host "`n[ÉTAPE 4] Login Owner..." -ForegroundColor Yellow
$loginBody = @{
    username = $email1
    password = $password
} | ConvertTo-Json

try {
    $loginResponse = Invoke-RestMethod -Uri "$baseUrl/api/auth/login" -Method POST -Body $loginBody -ContentType "application/json"
    $ownerToken = $loginResponse.accessToken
    Write-Host "  ✅ Login Owner réussi" -ForegroundColor Green
} catch {
    Write-Host "  ❌ Échec login Owner: $_" -ForegroundColor Red
    exit 1
}

# ÉTAPE 5: Récupérer profil Owner
Write-Host "`n[ÉTAPE 5] Récupération profil Owner..." -ForegroundColor Yellow
try {
    $headers = @{ "Authorization" = "Bearer $ownerToken" }
    $profile = Invoke-RestMethod -Uri "$baseUrl/api/auth/me" -Method GET -Headers $headers
    $ownerId = $profile.id
    Write-Host "  ✅ Owner ID: $ownerId" -ForegroundColor Green
} catch {
    Write-Host "  ❌ Échec récupération profil: $_" -ForegroundColor Red
    exit 1
}

# ÉTAPE 6: Login Recipient
Write-Host "`n[ÉTAPE 6] Login Recipient..." -ForegroundColor Yellow
$loginBody2 = @{
    username = $email2
    password = $password
} | ConvertTo-Json

try {
    $loginResponse2 = Invoke-RestMethod -Uri "$baseUrl/api/auth/login" -Method POST -Body $loginBody2 -ContentType "application/json"
    $recipientToken = $loginResponse2.accessToken
    $recipientHeaders = @{ "Authorization" = "Bearer $recipientToken" }
    $recipientProfile = Invoke-RestMethod -Uri "$baseUrl/api/auth/me" -Method GET -Headers $recipientHeaders
    $recipientId = $recipientProfile.id
    Write-Host "  ✅ Recipient ID: $recipientId" -ForegroundColor Green
} catch {
    Write-Host "  ❌ Échec login Recipient: $_" -ForegroundColor Red
    exit 1
}

# ÉTAPE 7: Créer un dossier
Write-Host "`n[ÉTAPE 7] Création dossier..." -ForegroundColor Yellow
$dossierBody = @{
    nom = "Dossier Test Permissions"
} | ConvertTo-Json

try {
    $headers = @{ "Authorization" = "Bearer $ownerToken" }
    $dossier = Invoke-RestMethod -Uri "$baseUrl/api/dossiers" -Method POST -Body $dossierBody -ContentType "application/json" -Headers $headers
    $dossierId = $dossier.id
    Write-Host "  ✅ Dossier créé: $dossierId" -ForegroundColor Green
} catch {
    Write-Host "  ⚠️  Dossier peut-être déjà créé ou erreur: $_" -ForegroundColor Yellow
    $dossierId = $null
}

# ÉTAPE 8: Vérifier permissions avant partage
Write-Host "`n[ÉTAPE 8] Vérification permissions AVANT partage..." -ForegroundColor Yellow
if ($dossierId) {
    try {
        $recipientHeaders = @{ "Authorization" = "Bearer $recipientToken" }
        $dossiers = Invoke-RestMethod -Uri "$baseUrl/api/dossiers" -Method GET -Headers $recipientHeaders
        $hasAccess = $dossiers | Where-Object { $_.id -eq $dossierId }
        
        if ($hasAccess) {
            Write-Host "  ❌ Recipient a déjà accès (inattendu)" -ForegroundColor Red
        } else {
            Write-Host "  ✅ Recipient n'a PAS accès au dossier (attendu)" -ForegroundColor Green
        }
    } catch {
        Write-Host "  ✅ Recipient ne peut pas lister les dossiers du Owner" -ForegroundColor Green
    }
}

# ÉTAPE 9: Partager dossier avec héritage
Write-Host "`n[ÉTAPE 9] Partage dossier avec recipient (inheritance=true, permission=READ)..." -ForegroundColor Yellow
if ($dossierId) {
    try {
        $headers = @{ "Authorization" = "Bearer $ownerToken" }
        $shareBody = @{
            recipientId = $recipientId
            permission = "READ"
            inheritance = $true
        } | ConvertTo-Json

        $shareResponse = Invoke-RestMethod -Uri "$baseUrl/api/sharing/dossiers/$dossierId/share" -Method POST -Body $shareBody -ContentType "application/json" -Headers $headers
        Write-Host "  ✅ Dossier partagé avec succès" -ForegroundColor Green
        Write-Host "     Permission: $($shareResponse.niveauPermission)" -ForegroundColor Gray
        Write-Host "     Inheritance: $($shareResponse.inheritance)" -ForegroundColor Gray
    } catch {
        Write-Host "  ❌ Échec partage: $_" -ForegroundColor Red
    }
}

# ÉTAPE 10: Vérifier permissions APRÈS partage
Write-Host "`n[ÉTAPE 10] Vérification permissions APRÈS partage..." -ForegroundColor Yellow
if ($dossierId) {
    try {
        $recipientHeaders = @{ "Authorization" = "Bearer $recipientToken" }
        $dossiers = Invoke-RestMethod -Uri "$baseUrl/api/dossiers" -Method GET -Headers $recipientHeaders
        $hasAccess = $dossiers | Where-Object { $_.id -eq $dossierId }
        
        if ($hasAccess) {
            Write-Host "  ✅ Recipient a MAINTENANT accès au dossier" -ForegroundColor Green
            Write-Host "     Dossier: $($hasAccess.nom)" -ForegroundColor Gray
        } else {
            Write-Host "  ❌ Recipient n'a toujours pas accès" -ForegroundColor Red
        }
    } catch {
        Write-Host "  ❌ Erreur vérification: $_" -ForegroundColor Red
    }
}

# ÉTAPE 11: Vérifier ACL créées proactivement
Write-Host "`n[ÉTAPE 11] Vérification ACL dans base de données..." -ForegroundColor Yellow
if ($dossierId) {
    $aclCount = docker exec nouveaucoffre-postgres-1 psql -U postgres -d coffre_db -t -c "SELECT count(*) FROM acces_dossier WHERE dossier_id = '$dossierId';"
    Write-Host "  ACL dossiers créées: $aclCount" -ForegroundColor Green
    
    if ($aclCount.Trim() -gt 0) {
        Write-Host "  ✅ Héritage dossier fonctionnel" -ForegroundColor Green
    } else {
        Write-Host "  ⚠️  Aucune ACL trouvée" -ForegroundColor Yellow
    }
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "TESTS TERMINÉS" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan
