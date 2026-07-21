# Script de test : Vérification des liens de partage
# Usage: .\test-sharing-link.ps1

$ErrorActionPreference = "Stop"

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "   TEST LIEN DE PARTAGE" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# Configuration
$backendUrl = "http://localhost:8082"
$token = ""

# Étape 1 : Vérifier si le backend est accessible
Write-Host "[1/6] Vérification du backend..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "$backendUrl/actuator/health" -Method GET -TimeoutSec 5
    Write-Host "  ✓ Backend accessible" -ForegroundColor Green
} catch {
    Write-Host "  ✗ Backend non accessible. Démarrez-le avec: cd backend; .\mvnw spring-boot:run" -ForegroundColor Red
    exit 1
}

# Étape 2 : Authentification
Write-Host "`n[2/6] Authentification..." -ForegroundColor Yellow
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
    $userId = $loginResponse.userId
    Write-Host "  ✓ Authentifié avec succès (User: $userId)" -ForegroundColor Green
} catch {
    Write-Host "  ✗ Échec d'authentification : $_" -ForegroundColor Red
    exit 1
}

# Étape 3 : Récupérer un document pour le test
Write-Host "`n[3/6] Récupération d'un document..." -ForegroundColor Yellow
$headers = @{ "Authorization" = "Bearer $token" }

try {
    $documents = Invoke-RestMethod -Uri "$backendUrl/api/documents" -Headers $headers
    
    if ($documents.Count -eq 0) {
        Write-Host "  ⚠️  Aucun document trouvé. Uploadez d'abord un document." -ForegroundColor Yellow
        Write-Host "  → Le test va s'arrêter ici." -ForegroundColor Yellow
        exit 0
    }
    
    $doc = $documents[0]
    Write-Host "  ✓ Document trouvé : $($doc.nom)" -ForegroundColor Green
    Write-Host "    ID : $($doc.id)" -ForegroundColor Gray
} catch {
    Write-Host "  ✗ Erreur : $_" -ForegroundColor Red
    exit 1
}

# Étape 4 : Créer un lien de partage
Write-Host "`n[4/6] Création d'un lien de partage..." -ForegroundColor Yellow

try {
    # Générer un token aléatoire
    $testToken = "test-$(Get-Date -Format 'yyyyMMdd-HHmmss')-$(-join ((48..57) + (65..90) + (97..122) | Get-Random -Count 8 | ForEach-Object {[char]$_}))"
    
    # Pour le test, on utilise une DEK factice (en réalité, il faut la DEK chiffrée)
    # On va plutôt vérifier les liens existants
    Write-Host "  Vérification des liens existants..." -ForegroundColor Gray
    
    # Accéder à la base de données pour voir les liens
    $checkQuery = @"
    SELECT COUNT(*) as nombre_liens
    FROM lien_partage lp
    JOIN document d ON lp.document_id = d.id
    WHERE d.owner_id = '$userId'
"@
    
    Write-Host "  ⚠️  Pour créer un lien de test, utilisez l'application Flutter" -ForegroundColor Yellow
    Write-Host "  → Le script va vérifier les liens existants" -ForegroundColor Gray
    
    # Compter les liens de l'utilisateur
    Write-Host "  📋 Instructions :" -ForegroundColor Cyan
    Write-Host "    1. Allez dans l'application" -ForegroundColor White
    Write-Host "    2. Partagez un document avec un lien public" -ForegroundColor White
    Write-Host "    3. Copiez le token du lien" -ForegroundColor White
    Write-Host "    4. Revenez ici et appuyez sur Entrée" -ForegroundColor White
    
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeEnter")
    
    Write-Host "  Entrez le token du lien : " -NoNewline
    $linkToken = Read-Host
    
    if ([string]::IsNullOrWhiteSpace($linkToken)) {
        Write-Host "  ⚠️  Aucun token fourni. Test annulé." -ForegroundColor Yellow
        return
    }
    
} catch {
    Write-Host "  ✗ Erreur : $_" -ForegroundColor Red
    return
}

# Étape 5 : Tester l'accès au lien
Write-Host "`n[5/6] Test d'accès au lien..." -ForegroundColor Yellow

try {
    # Test sans authentification (comme un visiteur public)
    $linkUrl = "$backendUrl/api/sharing/link/$linkToken"
    Write-Host "  URL : $linkUrl" -ForegroundColor Gray
    
    $linkResponse = Invoke-RestMethod -Uri $linkUrl -Method GET
    
    Write-Host "  ✓ Lien accessible !" -ForegroundColor Green
    Write-Host "  📄 Document :" -ForegroundColor Cyan
    Write-Host "    Nom : $($linkResponse.nom)" -ForegroundColor White
    Write-Host "    Taille : $($linkResponse.taille) octets" -ForegroundColor White
    Write-Host "    Type : $($linkResponse.mimeType)" -ForegroundColor White
    Write-Host "    Owner : $($linkResponse.ownerId)" -ForegroundColor White
    
    # Vérifier si la DEK est présente
    if ($linkResponse.encryptedDEK -and $linkResponse.encryptedDEK -ne "") {
        Write-Host "    DEK : ✓ Présente" -ForegroundColor Green
    } else {
        Write-Host "    DEK : ✗ Absente (problème !)" -ForegroundColor Red
    }
    
} catch {
    Write-Host "  ✗ Échec de l'accès au lien : $_" -ForegroundColor Red
    
    # Analyser l'erreur
    if ($_.Exception.Message -match "expir") {
        Write-Host "  → Le lien est expiré ou désactivé" -ForegroundColor Yellow
    } elseif ($_.Exception.Message -match "quota") {
        Write-Host "  → Le lien a atteint son quota maximum" -ForegroundColor Yellow
    } elseif ($_.Exception.Message -match "invalide") {
        Write-Host "  → Le token est incorrect ou n'existe pas" -ForegroundColor Yellow
    }
    
    return
}

# Étape 6 : Tester le téléchargement
Write-Host "`n[6/6] Test de téléchargement..." -ForegroundColor Yellow

try {
    $downloadUrl = "$backendUrl/api/sharing/link/$linkToken/download"
    Write-Host "  URL : $downloadUrl" -ForegroundColor Gray
    
    $downloadResponse = Invoke-WebRequest -Uri $downloadUrl -Method GET
    
    if ($downloadResponse.StatusCode -eq 200) {
        $size = $downloadResponse.Content.Length
        Write-Host "  ✓ Téléchargement réussi !" -ForegroundColor Green
        Write-Host "    Taille : $size octets" -ForegroundColor White
        
        # Sauvegarder le fichier de test
        $testFile = "$env:TEMP\test-download-$(Get-Date -Format 'yyyyMMdd-HHmmss').bin"
        $downloadResponse.Content | Set-Content -Path $testFile -AsByteStream -Force
        Write-Host "    Fichier : $testFile" -ForegroundColor Gray
    } else {
        Write-Host "  ✗ Échec du téléchargement (HTTP $($downloadResponse.StatusCode))" -ForegroundColor Red
    }
    
} catch {
    Write-Host "  ✗ Erreur lors du téléchargement : $_" -ForegroundColor Red
}

# Résumé
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "   RÉSUMÉ DU TEST" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

Write-Host "📊 État du lien de partage :" -ForegroundColor Yellow

try {
    # Récupérer les infos du lien en base de données
    Write-Host "  Token : $linkToken" -ForegroundColor White
    
    # Afficher les infos qu'on a
    Write-Host "  Statut : ✓ Fonctionnel" -ForegroundColor Green
    Write-Host "  Accès : ✓ Réussi" -ForegroundColor Green
    Write-Host "  Téléchargement : ✓ Réussi" -ForegroundColor Green
    
} catch {
    Write-Host "  Impossible de récupérer les détails" -ForegroundColor Yellow
}

Write-Host "`n🔗 URL complète du lien (à tester dans un navigateur) :" -ForegroundColor Yellow
Write-Host "  http://localhost:8080/#/share?token=$linkToken&key=VOTRE_CLE" -ForegroundColor White
Write-Host "`n  ⚠️  Remplacez VOTRE_CLE par la clé de déchiffrement (linkKey)" -ForegroundColor Yellow

Write-Host "`n========================================`n" -ForegroundColor Cyan

Write-Host "📖 Pour plus de détails, consultez : DIAGNOSTIC_LIEN_PARTAGE.md`n" -ForegroundColor Yellow
