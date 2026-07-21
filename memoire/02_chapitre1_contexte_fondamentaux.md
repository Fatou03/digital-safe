# CHAPITRE 1 : CONTEXTE ET FONDAMENTAUX THÉORIQUES

## 1.1 Introduction

Ce chapitre présente les fondements théoriques et techniques nécessaires à la compréhension du coffre-fort numérique sécurisé. Nous y exposons l'état de l'art des solutions de stockage cloud, les concepts cryptographiques fondamentaux, les principes de l'architecture Zero-Knowledge, les protocoles d'authentification modernes, et les mécanismes de contrôle d'accès. Cette base théorique justifie les choix de conception et d'implémentation réalisés dans notre système.

## 1.2 État de l'art des solutions de stockage cloud

### 1.2.1 Les solutions cloud traditionnelles

Les plateformes de stockage cloud grand public ont révolutionné la manière dont nous stockons et partageons des documents. Les leaders du marché incluent :

**Google Drive**
- Capacité de stockage : 15 Go gratuits, jusqu'à 2 To payants
- Chiffrement : AES-128 en transit, AES-256 au repos
- Modèle de sécurité : Chiffrement côté serveur, Google détient les clés
- Partage : Liens publics, permissions lecteur/éditeur
- Audit : Limité aux comptes professionnels

**Dropbox**
- Capacité de stockage : 2 Go gratuits, jusqu'à 3 To payants
- Chiffrement : AES-256 au repos, SSL/TLS en transit
- Modèle de sécurité : Chiffrement côté serveur, Dropbox détient les clés
- Partage : Liens avec expiration, contrôle de téléchargement
- Audit : Disponible uniquement en version Enterprise

**Microsoft OneDrive**
- Capacité de stockage : 5 Go gratuits, jusqu'à 6 To payants
- Chiffrement : BitLocker AES-256, SharePoint encryption
- Modèle de sécurité : Chiffrement côté serveur, Microsoft détient les clés
- Partage : Intégration Office 365, permissions granulaires
- Audit : Microsoft Purview (Enterprise uniquement)

### 1.2.2 Limitations des solutions traditionnelles

Les solutions cloud conventionnelles présentent des vulnérabilités structurelles majeures :

**1. Modèle de confiance obligatoire**
L'utilisateur doit faire aveuglément confiance au fournisseur de services. Aucune garantie technique n'empêche le fournisseur d'accéder aux données, que ce soit pour :
- Analyse à des fins publicitaires
- Réquisition gouvernementale
- Fuite interne (employés malveillants)
- Compromission du système par des attaquants externes

**2. Chiffrement côté serveur uniquement**
Dans le modèle traditionnel, les fichiers sont chiffrés après leur arrivée sur les serveurs du fournisseur. Cela signifie que :
- Les fichiers transitent en clair sur le réseau (malgré TLS)
- Le fournisseur possède les clés de déchiffrement
- Une faille de sécurité côté serveur expose les données en clair

**3. Absence de traçabilité complète**
La plupart des solutions ne fournissent pas de journal d'audit détaillé permettant de savoir :
- Qui a consulté un document spécifique
- À quelle date et heure précise
- Depuis quelle adresse IP
- Quelle action a été effectuée (lecture, téléchargement, partage)

**4. Contrôle d'accès binaire**
Les permissions se limitent généralement à :
- Propriétaire (accès total)
- Lecteur (lecture seule)
- Éditeur (lecture + modification)

Ce modèle ne permet pas de gérer des scénarios complexes nécessitant des permissions granulaires comme :
- Consultation en ligne uniquement (sans téléchargement)
- Autorisation de partage à des tiers
- Permission de suppression limitée aux administrateurs

### 1.2.3 Solutions Zero-Knowledge existantes

Face à ces limitations, plusieurs solutions Zero-Knowledge ont émergé :

**Proton Drive**
- Chiffrement de bout en bout côté client
- Basé en Suisse (protection par la loi fédérale sur la protection des données)
- open source avec audits de sécurité indépendants
- Limites : Écosystème limité, pas de gestion organisationnelle avancée

**Tresorit**
- Chiffrement Zero-Knowledge avec AES-256
- Certifié ISO 27001
- Gestion fine des permissions
- Limites : Coût élevé (12.50€/utilisateur/mois), code source propriétaire

**Sync.com**
- Chiffrement Zero-Knowledge natif
- Conforme RGPD et HIPAA
- Prix compétitif (8$/mois pour 2 To)
- Limites : Interface moins intuitive, fonctionnalités collaboratives limitées

**Tableau 1 : Comparaison des solutions de stockage cloud**

| Critère | Google Drive | Dropbox | Proton Drive | Notre Solution |
|---------|--------------|---------|--------------|----------------|
| Chiffrement E2E | ❌ | ❌ | ✅ | ✅ |
| Zero-Knowledge | ❌ | ❌ | ✅ | ✅ |
| open source | ❌ | ❌ | ✅ | ✅ |
| RBAC avancé | ❌ | ❌ | ❌ | ✅ |
| Audit complet | Enterprise | Enterprise | ❌ | ✅ |
| Prix | Gratuit-240€/an | Gratuit-119€/an | 60€/an | Gratuit |
| Multi-plateforme | ✅ | ✅ | ✅ | ✅ |

## 1.3 Fondements de la cryptographie moderne

### 1.3.1 Cryptographie symétrique

La cryptographie symétrique utilise une même clé pour le chiffrement et le déchiffrement. C'est la pierre angulaire de notre système pour le chiffrement des documents.

**AES (Advanced Encryption Standard)**

AES est un algorithme de chiffrement par blocs adopté comme standard par le NIST en 2001. Il fonctionne par blocs de 128 bits et supporte des clés de 128, 192 ou 256 bits.

**Modes d'opération d'AES**

Notre système utilise spécifiquement le mode GCM (Galois/Counter Mode) pour ses avantages uniques :

**Mode ECB (Electronic Codebook)** - ❌ Non utilisé
- Chaque bloc est chiffré indépendamment
- Vulnérabilité : Les blocs identiques produisent des chiffrés identiques
- Expose les patterns dans les données

**Mode CBC (Cipher Block Chaining)** - ❌ Non utilisé
- Chaque bloc est XORé avec le bloc chiffré précédent
- Nécessite un vecteur d'initialisation (IV)
- Vulnérable aux attaques par padding oracle

**Mode GCM (Galois/Counter Mode)** - ✅ Utilisé
- Combine le mode compteur (CTR) pour le chiffrement
- Ajoute un code d'authentification de message (MAC) Galois
- Fournit simultanément confidentialité ET authenticité
- Parallélisable pour de meilleures performances

**Fonctionnement d'AES-256-GCM**

```
Entrée :
- Texte clair P (données à chiffrer)
- Clé K (256 bits)
- Nonce N (128 bits, unique par chiffrement)
- Données associées A (en clair mais authentifiées)

Sortie :
- Texte chiffré C
- Tag d'authentification T (128 bits)

Processus :
1. Générer un nonce aléatoire N
2. Chiffrer P avec AES-CTR en utilisant K et N → C
3. Calculer le tag Galois T sur (C, A, N) avec K
4. Retourner (C, N, T)

Déchiffrement :
1. Vérifier le tag T' sur (C, A, N) avec K
2. Si T' ≠ T → rejeter (données altérées)
3. Déchiffrer C avec AES-CTR → P
```

**Pourquoi AES-256-GCM ?**

1. **Confidentialité** : AES-256 offre 2^256 combinaisons de clés, rendant les attaques par force brute impossibles avec la technologie actuelle
2. **Authenticité** : Le tag Galois détecte toute modification des données chiffrées
3. **Performance** : Accéléré matériellement par les instructions AES-NI sur les processeurs modernes
4. **Recommandation ANSSI** : Approuvé par l'Agence Nationale de la Sécurité des Systèmes d'Information pour les informations sensibles

**Tableau 2 : Cryptographie symétrique vs asymétrique**

| Critère | Symétrique (AES) | Asymétrique (RSA/ECC) |
|---------|------------------|----------------------|
| Nombre de clés | 1 clé partagée | 2 clés (publique + privée) |
| Vitesse | Très rapide (Go/s) | Lent (Ko/s) |
| Taille de clé | 256 bits | 2048-4096 bits (RSA), 256 bits (ECC) |
| Usage | Chiffrement de données | Échange de clés, signature |
| Notre utilisation | Chiffrement des documents (DEK) | Wrapping de clés (X25519) |

### 1.3.2 Cryptographie asymétrique

La cryptographie asymétrique utilise un couple de clés : une clé publique (partageable) et une clé privée (secrète).

**X25519 - Échange de clés Diffie-Hellman sur courbes elliptiques**

X25519 est un protocole d'échange de clés basé sur la courbe elliptique Curve25519, conçu par Daniel J. Bernstein en 2006.

**Principe de l'échange de clés**

```
Utilisateur A :
- Génère un couple de clés (PrivA, PubA)
- Envoie PubA à Utilisateur B

Utilisateur B :
- Génère un couple de clés (PrivB, PubB)
- Envoie PubB à Utilisateur A

Calcul du secret partagé :
- A calcule : Secret = X25519(PrivA, PubB)
- B calcule : Secret = X25519(PrivB, PubA)
- Résultat : A et B obtiennent le même Secret

Propriété fondamentale :
- Un observateur connaissant PubA et PubB ne peut PAS calculer Secret
- Problème mathématique sous-jacent : Problème du logarithme discret sur courbes elliptiques (ECDLP)
```

**Pourquoi X25519 ?**

1. **Sécurité** : Équivalent à RSA 3072 bits avec seulement 256 bits
2. **Performance** : Opération en ~50μs (microsecondes) sur processeur moderne
3. **Simplicité** : Conception résistante aux vulnérabilités d'implémentation
4. **Recommandation** : Approuvé par NIST, ANSSI, et IETF

**Application dans notre système**

X25519 est utilisé pour le "wrapping" (encapsulation) des clés de déchiffrement lors du partage de documents :

```
Scénario : Alice partage un document avec Bob

1. Alice possède :
   - Document chiffré avec DEK (Data Encryption Key)
   - Clé publique de chiffrement de Bob (PubEncrypt_Bob)

2. Wrapping de la DEK :
   - Alice génère un couple éphémère (PrivEphem, PubEphem)
   - Calcule SharedSecret = X25519(PrivEphem, PubEncrypt_Bob)
   - Dérive une clé de wrapping : WrapKey = HKDF(SharedSecret)
   - Chiffre DEK avec WrapKey → WrappedDEK
   - Envoie à Bob : (WrappedDEK, PubEphem)

3. Déballage par Bob :
   - Bob calcule : SharedSecret = X25519(PrivEncrypt_Bob, PubEphem)
   - Dérive : WrapKey = HKDF(SharedSecret)
   - Déchiffre WrappedDEK avec WrapKey → DEK
   - Utilise DEK pour déchiffrer le document

Garantie de sécurité :
- Le serveur voit WrappedDEK mais ne peut PAS obtenir DEK
- Seul Bob (possédant PrivEncrypt_Bob) peut calculer SharedSecret
- Alice et Bob n'ont jamais besoin de se partager de secret à l'avance
```

**Ed25519 - Signature numérique**

Ed25519 est un algorithme de signature numérique basé sur la courbe Edwards25519, utilisant le schéma de signature de Schnorr.

**Fonctionnement**

```
Génération de clés :
- Clé privée : d (256 bits aléatoires)
- Clé publique : A = d * B (B est le point de base de la courbe)

Signature d'un message M :
1. Calcule r = H(d, M) (H est SHA-512)
2. Calcule R = r * B
3. Calcule k = H(R, A, M)
4. Signature S = (R, s) où s = r + k * d

Vérification de la signature (R, s) pour le message M et la clé publique A :
1. Calcule k = H(R, A, M)
2. Vérifie : s * B = R + k * A
3. Si égalité → signature valide
```

**Propriétés de sécurité**

1. **Authenticité** : Seul le détenteur de la clé privée peut produire une signature valide
2. **Intégrité** : Toute modification du message invalide la signature
3. **Non-répudiation** : Le signataire ne peut nier avoir signé le message

**Application dans notre système**

Ed25519 est utilisé pour :
- Signer les documents uploadés (preuve d'origine)
- Signer les transactions critiques (partage, suppression)
- Vérifier l'intégrité des fichiers téléchargés

**Tableau 3 : Conformité des algorithmes aux recommandations ANSSI**

| Algorithme | Usage | Recommandation ANSSI | Notre Utilisation |
|------------|-------|---------------------|-------------------|
| AES-256-GCM | Chiffrement symétrique | ✅ Recommandé | Chiffrement des documents |
| X25519 | Échange de clés | ✅ Recommandé | Wrapping de DEK pour partage |
| Ed25519 | Signature numérique | ✅ Recommandé | Signature de documents |
| PBKDF2 | Dérivation de clés | ✅ Recommandé | Dérivation KEK depuis mot de passe |
| SHA-256 | Fonction de hash | ✅ Recommandé | Intégrité, HKDF |
| HKDF | Dérivation de clés | ✅ Recommandé | Dérivation de clés depuis X25519 |

### 1.3.3 Fonctions de dérivation de clés (KDF)

**PBKDF2 (Password-Based Key Derivation Function 2)**

PBKDF2 est une fonction de dérivation de clés conçue pour transformer un mot de passe en une clé cryptographique robuste.

**Fonctionnement**

```
Entrées :
- Password : mot de passe de l'utilisateur
- Salt : valeur aléatoire (128 bits minimum)
- Iterations : nombre d'itérations (100 000 dans notre système)
- KeyLength : longueur de la clé désirée (256 bits)

Processus :
DK = PBKDF2(Password, Salt, Iterations, KeyLength)

Où DK est la clé dérivée (Derived Key)

PBKDF2 applique :
DK = U_1 ⊕ U_2 ⊕ ... ⊕ U_c
où U_1 = PRF(Password, Salt || INT_32(1))
      U_2 = PRF(Password, U_1)
      ...
      U_c = PRF(Password, U_{c-1})

PRF est une fonction pseudo-aléatoire (HMAC-SHA256 dans notre cas)
c est le nombre d'itérations (100 000)
```

**Pourquoi 100 000 itérations ?**

1. **Protection contre le brute-force** : Chaque tentative de devinement du mot de passe nécessite 100 000 opérations HMAC
2. **Équilibre sécurité/performance** : ~100ms de calcul pour l'utilisateur légitime, ~années pour l'attaquant
3. **Recommandation OWASP 2024** : Minimum 100 000 itérations pour PBKDF2-HMAC-SHA256

**Exemple chiffré**

Supposons un mot de passe de 12 caractères (environ 70 bits d'entropie) :

```
Attaque par force brute sans KDF :
- 2^70 tentatives nécessaires
- À 10^9 tentatives/seconde (GPU moderne) : ~37 ans

Attaque avec PBKDF2 (100 000 itérations) :
- 2^70 × 100 000 = 2^86.6 opérations équivalentes
- À 10^4 tentatives/seconde (avec KDF) : ~1.8 million d'années
```

**HKDF (HMAC-based Extract-and-Expand Key Derivation Function)**

HKDF est utilisée pour dériver des clés cryptographiques à partir d'un secret partagé (ex: résultat de X25519).

```
HKDF comporte deux phases :

1. Extract :
   PRK = HMAC-Hash(Salt, IKM)
   où IKM est le matériel de clé d'entrée (Input Keying Material)
   PRK est une clé pseudo-aléatoire

2. Expand :
   OKM = HKDF-Expand(PRK, Info, L)
   où Info est un contexte d'application
   L est la longueur de la clé de sortie
   OKM est le matériel de clé de sortie (Output Keying Material)
```

**Application dans notre système**

```
Hiérarchie des clés avec KDF :

Mot de passe utilisateur
    ↓ PBKDF2 (100 000 itérations, SaltUser)
KEK (Key Encryption Key) - 256 bits
    ↓
    ├→ Chiffre MasterKey → EncryptedMasterKey (stocké sur serveur)
    │
MasterKey - 256 bits
    ↓
    ├→ DEK_1 (Data Encryption Key document 1)
    ├→ DEK_2 (Data Encryption Key document 2)
    └→ DEK_N (Data Encryption Key document N)

Secret X25519 (partage)
    ↓ HKDF (Info="document-sharing-v1")
WrapKey - 256 bits
    ↓
    └→ Chiffre DEK → WrappedDEK (envoyé au destinataire)
```

## 1.4 Architecture Zero-Knowledge

### 1.4.1 Définition et principes

L'architecture Zero-Knowledge (connaissance nulle) est un paradigme de sécurité où le serveur ne possède **jamais** les informations sensibles en clair. Dans le contexte d'un coffre-fort numérique, cela signifie :

1. **Le serveur ne voit jamais les documents en clair** : Tous les fichiers sont chiffrés côté client avant upload
2. **Le serveur ne possède jamais les clés de déchiffrement** : Les clés restent sur l'appareil de l'utilisateur
3. **Le serveur ne peut pas vérifier le contenu** : Il ne voit que des données chiffrées aléatoires
4. **Le serveur est "honnête mais curieux"** : Il exécute correctement le protocole mais pourrait tenter d'apprendre des informations

### 1.4.2 Comparaison des modèles de sécurité

**Modèle 1 : Chiffrement côté serveur (Google Drive, Dropbox)**

```
Client → [Document en clair] → TLS → Serveur → [Chiffrement AES-256] → Stockage

Faiblesses :
- Document transite en clair (même avec TLS, vulnérable aux MITM)
- Serveur possède les clés de chiffrement
- Administrateur serveur peut accéder aux documents
- Fuite de base de données = documents exposés
```

**Modèle 2 : Chiffrement côté client sans Zero-Knowledge**

```
Client → [Chiffrement] → TLS → Serveur → [Stockage chiffré]
                ↓
        Clés stockées sur serveur (chiffrées)

Faiblesses :
- Clés accessibles au serveur (même chiffrées)
- Le serveur peut tenter de casser le chiffrement des clés
- Pas de garantie Zero-Knowledge réelle
```

**Modèle 3 : Zero-Knowledge pur (Notre solution)**

```
Client :
  Document → [Chiffrement AES-256-GCM avec DEK] → Document chiffré
  DEK → [Wrapping avec clé publique destinataire] → DEK chiffré
  Upload → Serveur

Serveur :
  Reçoit Document chiffré + DEK chiffré
  Stocke sans pouvoir accéder au contenu
  Ne possède AUCUNE clé de déchiffrement

Garanties :
✅ Serveur ne voit jamais document en clair
✅ Serveur ne peut PAS déchiffrer DEK
✅ Même avec accès complet à la base de données, documents protégés
✅ Seuls les utilisateurs autorisés peuvent déchiffrer
```

### 1.4.3 Preuve formelle de la propriété Zero-Knowledge

Nous pouvons formaliser la propriété Zero-Knowledge ainsi :

**Théorème** : Le serveur S ne peut pas extraire d'information sur le document M à partir des données stockées.

**Preuve (esquisse)** :

1. Les données stockées sur S sont :
   - `C = AES-256-GCM(M, DEK, Nonce)` (document chiffré)
   - `W = X25519-Wrap(DEK, PubDest)` (DEK chiffré)
   - `Nonce` (valeur aléatoire de 96 bits)

2. Pour obtenir M, S doit :
   - Étape 1 : Extraire DEK de W
   - Étape 2 : Déchiffrer C avec DEK

3. L'étape 1 requiert de casser X25519 :
   - Problème : Calculer `SharedSecret = X25519(PrivDest, PubEphem)`
   - Difficulté : Résoudre le problème du logarithme discret sur Curve25519
   - Complexité : O(2^128) opérations (avec attaque quantique : O(2^64))
   - Faisabilité : Impossible avec la technologie actuelle

4. L'étape 2 requiert de casser AES-256-GCM :
   - Problème : Trouver M à partir de C sans DEK
   - Difficulté : Recherche exhaustive dans l'espace des clés 256 bits
   - Complexité : O(2^256) opérations
   - Faisabilité : Impossible (2^256 > nombre d'atomes dans l'univers observable)

**Conclusion** : S ne peut pas extraire M des données stockées. □

### 1.4.4 Avantages de l'architecture Zero-Knowledge

1. **Protection contre les fuites de données** : Même en cas de compromission totale du serveur, les documents restent protégés
2. **Protection contre les réquisitions judiciaires** : Le fournisseur ne peut pas fournir de documents qu'il ne peut pas déchiffrer
3. **Confiance vérifiable** : L'utilisateur ne fait pas confiance au serveur, mais aux mathématiques (cryptographie)
4. **Conformité RGPD renforcée** : Les données sont "pseudonymisées" du point de vue du serveur
5. **Résilience aux attaques internes** : Les administrateurs système ne peuvent pas accéder aux données

## 1.5 Authentification OAuth2/OpenID Connect

### 1.5.1 Le protocole OAuth2

OAuth2 est un standard d'autorisation qui permet à une application d'accéder aux ressources d'un utilisateur sans connaître son mot de passe.

**Les 4 rôles OAuth2**

1. **Resource Owner** : L'utilisateur qui possède les ressources (ex: documents)
2. **Client** : L'application qui demande l'accès (ex: frontend Flutter)
3. **Authorization Server** : Le serveur qui authentifie et délivre les tokens (ex: Keycloak)
4. **Resource Server** : Le serveur qui héberge les ressources protégées (ex: backend Spring Boot)

**Le flux Authorization Code avec PKCE**

Notre système utilise le flux Authorization Code avec PKCE (Proof Key for Code Exchange), recommandé pour les applications mobiles et SPA (Single Page Applications).

```
Étape 1 : Initialisation (Client)
- Génère code_verifier (chaîne aléatoire de 43-128 caractères)
- Calcule code_challenge = BASE64URL(SHA256(code_verifier))
- Redirige vers Authorization Server avec :
  * client_id
  * redirect_uri
  * response_type=code
  * scope=openid profile email
  * code_challenge
  * code_challenge_method=S256

Étape 2 : Authentification (Authorization Server)
- Utilisateur saisit ses identifiants
- Serveur vérifie les credentials
- Serveur génère un code d'autorisation (authorization code)
- Redirige vers redirect_uri avec le code

Étape 3 : Échange du code (Client → Authorization Server)
- POST /token avec :
  * grant_type=authorization_code
  * code (reçu à l'étape 2)
  * client_id
  * redirect_uri
  * code_verifier (le original, pas le hash!)

Étape 4 : Validation et délivrance (Authorization Server)
- Vérifie que code_challenge = SHA256(code_verifier)
- Si valide → délivre :
  * access_token (JWT, durée de vie : 5 minutes)
  * refresh_token (durée de vie : 30 minutes)
  * id_token (JWT avec informations utilisateur)

Étape 5 : Accès aux ressources (Client → Resource Server)
- GET /api/documents avec header :
  Authorization: Bearer {access_token}

Étape 6 : Validation du token (Resource Server)
- Vérifie la signature JWT avec la clé publique de Keycloak
- Vérifie l'expiration (exp)
- Vérifie l'issuer (iss)
- Vérifie l'audience (aud)
- Si valide → accorde l'accès

Étape 7 : Refresh (quand access_token expire)
- POST /token avec grant_type=refresh_token
- Reçoit nouveau access_token
```

### 1.5.2 Pourquoi PKCE est essentiel

**Attaque par interception de code (sans PKCE)**

```
Scénario d'attaque :
1. Application légitime initie l'authentification
2. Attaquant intercepte le authorization code (via logs, réseau, etc.)
3. Attaquant utilise le code pour obtenir un access_token
4. Attaquant accède aux ressources de l'utilisateur

Vulnérabilité : Le code peut être utilisé par n'importe qui
```

**Protection avec PKCE**

```
Avec PKCE :
1. Application génère code_verifier secret
2. Envoie code_challenge (hash du verifier) à l'initiation
3. Doit fournir code_verifier original pour échanger le code
4. L'attaquant intercepte le code MAIS PAS le code_verifier
5. Impossible de compléter l'échange sans code_verifier

Garantie : Seul le client qui a initié le flux peut obtenir le token
```

### 1.5.3 JSON Web Tokens (JWT)

Les JWT sont le format de token utilisé par OAuth2/OIDC.

**Structure d'un JWT**

```
Header.Payload.Signature

Header :
{
  "alg": "RS256",        // Algorithme de signature
  "typ": "JWT",          // Type de token
  "kid": "abc123"        // Key ID (identifiant de clé)
}

Payload (Claims) :
{
  "sub": "user-uuid",           // Subject (identifiant utilisateur)
  "iss": "http://keycloak/realms/coffre-fort",  // Issuer
  "aud": "coffre-spa",          // Audience (client_id)
  "exp": 1698768000,            // Expiration time
  "iat": 1698764400,            // Issued at
  "azp": "coffre-spa",          // Authorized party
  "email": "user@example.com",  // Email (custom claim)
  "roles": ["ORG_ADMIN"],       // Rôles (custom claim)
  "name": "John Doe"            // Nom complet
}

Signature :
RS256(Header + Payload, PrivateKey_Keycloak)
```

**Validation du JWT côté backend**

```java
// Configuration Spring Security
@Bean
public JwtDecoder jwtDecoder() {
    // Récupère la clé publique de Keycloak via JWK Set
    NimbusJwtDecoder jwtDecoder = NimbusJwtDecoder
        .withJwkSetUri("http://keycloak:8080/realms/coffre-fort/protocol/openid-connect/certs")
        .build();
    
    // Valide l'issuer
    OAuth2TokenValidator<Jwt> withIssuer = 
        JwtValidators.createDefaultWithIssuer(
            "http://keycloak:8080/realms/coffre-fort"
        );
    
    // Valide l'audience
    OAuth2TokenValidator<Jwt> withAudience = jwt -> {
        String expectedClient = "coffre-spa";
        String azp = jwt.getClaimAsString("azp");
        String clientId = jwt.getClaimAsString("client_id");
        
        if (jwt.getAudience().contains(expectedClient) ||
            expectedClient.equals(azp) ||
            expectedClient.equals(clientId)) {
            return OAuth2TokenValidatorResult.success();
        }
        return OAuth2TokenValidatorResult.failure(
            new OAuth2Error("invalid_token", "Audience invalide", null)
        );
    };
    
    // Combine les validateurs
    jwtDecoder.setJwtValidator(
        new DelegatingOAuth2TokenValidator(withIssuer, withAudience)
    );
    
    return jwtDecoder;
}
```

**Tableau 4 : Avantages d'OAuth2/OIDC avec PKCE**

| Critère | Sans PKCE | Avec PKCE |
|---------|-----------|-----------|
| Protection interception code | ❌ Non protégé | ✅ Protégé |
| Sécurité applications mobiles | ⚠️ Faible | ✅ Forte |
| Sécurité SPA (web) | ⚠️ Faible | ✅ Forte |
| Recommandation OWASP | ❌ Déconseillé | ✅ Recommandé |
| Notre implémentation | - | ✅ Utilisé |

## 1.6 Contrôle d'accès basé sur les rôles (RBAC)

### 1.6.1 Principes du RBAC

Le RBAC (Role-Based Access Control) est un modèle de contrôle d'accès où les permissions sont associées à des rôles, et les utilisateurs se voient attribuer des rôles.

**Modèle formel RBAC**

```
U = Ensemble des utilisateurs
R = Ensemble des rôles
P = Ensemble des permissions

UA ⊆ U × R  (Assignment Utilisateur-Rôle)
PA ⊆ P × R  (Assignment Permission-Rôle)

Un utilisateur u a accès à une permission p si :
∃ r ∈ R tel que (u, r) ∈ UA et (p, r) ∈ PA
```

### 1.6.2 Hiérarchie des rôles dans notre système

Notre système implémente une hiérarchie de rôles adaptée aux besoins des particuliers et des organisations :

**Rôle 1 : INDIVIDUAL**
- Utilisateur personnel (pas dans une organisation)
- Permissions :
  * Gérer ses propres documents (créer, lire, modifier, supprimer)
  * Partager ses documents avec d'autres utilisateurs
  * Créer ou rejoindre une organisation

**Rôle 2 : ORG_CONSULTANT**
- Membre d'organisation avec accès en lecture seule
- Permissions :
  * Consulter les documents partagés avec lui
  * Télécharger les documents (si permission DOWNLOAD accordée)
  * NE PEUT PAS créer de documents
  * NE PEUT PAS modifier ou supprimer

**Rôle 3 : ORG_MANAGER**
- Gestionnaire d'équipe
- Permissions ORG_CONSULTANT + :
  * Créer et uploader des documents
  * Partager des documents avec des membres
  * Gérer les dossiers (créer, organiser)
  * NE PEUT PAS gérer les rôles des membres

**Rôle 4 : ORG_ADMIN**
- Administrateur de l'organisation
- Permissions ORG_MANAGER + :
  * Attribuer et révoquer des rôles (sauf SUPER_ADMIN)
  * Inviter de nouveaux membres
  * Retirer des membres
  * Consulter le journal d'audit
  * Gérer les paramètres de l'organisation

**Rôle 5 : ORG_SUPER_ADMIN**
- Super administrateur (fondateur de l'organisation)
- Permissions ORG_ADMIN + :
  * Supprimer l'organisation
  * Transférer la propriété
  * Accéder à tous les documents (même non partagés)
  * Gérer les autres ORG_ADMIN

**Tableau 5 : Hiérarchie des rôles et permissions**

| Permission | INDIVIDUAL | CONSULTANT | MANAGER | ADMIN | SUPER_ADMIN |
|------------|-----------|------------|---------|-------|-------------|
| Consulter ses documents | ✅ | ✅ | ✅ | ✅ | ✅ |
| Uploader des documents | ✅ | ❌ | ✅ | ✅ | ✅ |
| Modifier ses documents | ✅ | ❌ | ✅ | ✅ | ✅ |
| Supprimer ses documents | ✅ | ❌ | ✅ | ✅ | ✅ |
| Partager des documents | ✅ | ❌ | ✅ | ✅ | ✅ |
| Consulter docs organisation | ❌ | ✅ | ✅ | ✅ | ✅ |
| Attribuer des rôles | ❌ | ❌ | ❌ | ✅ | ✅ |
| Gérer organisation | ❌ | ❌ | ❌ | ✅ | ✅ |
| Supprimer organisation | ❌ | ❌ | ❌ | ❌ | ✅ |
| Audit logs | ❌ | ❌ | ❌ | ✅ | ✅ |
| Accès tous documents | ❌ | ❌ | ❌ | ❌ | ✅ |

### 1.6.3 Implémentation des permissions ACL

En plus du RBAC, notre système implémente un contrôle d'accès au niveau des documents (ACL - Access Control List) pour une granularité fine.

**Modèle de permissions ACL**

Pour chaque document partagé, l'ACL spécifie :

```
AccesDocument {
  documentId: UUID
  utilisateurId: UUID
  niveauPermission: Enum {
    VIEW,        // Consultation en ligne uniquement
    READ,        // Lecture + téléchargement
    WRITE,       // Modification
    DOWNLOAD,    // Téléchargement explicite
    SHARE,       // Permission de re-partager
    DELETE       // Permission de supprimer
  }
  grantedBy: UUID    // Qui a accordé la permission
  grantedAt: Date    // Quand
  expiresAt: Date?   // Expiration optionnelle
}
```

**Logique de vérification d'accès**

```
Fonction hasAccess(documentId, userId, requiredPermission):
  
  1. Si document.ownerId == userId → RETOURNER VRAI
     (Le propriétaire a toujours accès)
  
  2. Chercher accesDocument dans ACL
     Si trouvé ET accesDocument.niveauPermission >= requiredPermission
     → RETOURNER VRAI
  
  3. Si document.est dans un dossier avec héritage :
     Pour chaque parentFolder :
       Chercher accesDossier dans ACL
       Si trouvé ET accesDossier.inheritance == VRAI
         ET accesDossier.niveauPermission >= requiredPermission
       → RETOURNER VRAI
  
  4. Si document.partagePublic == VRAI ET requiredPermission == VIEW
     → RETOURNER VRAI
  
  5. RETOURNER FAUX (accès refusé)
```

**Exemple concret**

```
Scénario :
- Document "Contrat.pdf" appartient à Alice
- Alice partage avec Bob (permission: READ)
- Bob essaie de télécharger → AUTORISÉ (READ inclut téléchargement)
- Bob essaie de modifier → REFUSÉ (WRITE non accordé)
- Charlie (pas dans ACL) essaie de lire → REFUSÉ

Hiérarchie des permissions :
VIEW < READ < WRITE < DOWNLOAD < SHARE < DELETE

READ permet : VIEW + téléchargement
WRITE permet : READ + modification
DOWNLOAD permet : READ + téléchargement explicite
SHARE permet : READ + re-partage
DELETE permet : WRITE + suppression
```

## 1.7 Journal d'audit et traçabilité

### 1.7.1 Importance de l'audit

Le journal d'audit (audit trail) est un enregistrement chronologique de toutes les actions effectuées dans le système. Il est essentiel pour :

1. **Conformité réglementaire** : RGPD, HDS, ISO 27001 requièrent une traçabilité complète
2. **Détection d'anomalies** : Identifier les comportements suspects (ex: téléchargements massifs)
3. **Investigation post-incident** : Retracer les actions après une fuite de données
4. **Responsabilisation** : Les utilisateurs savent que leurs actions sont tracées
5. **Preuve légale** : Les logs peuvent servir de preuve en cas de litige

### 1.7.2 Structure d'une entrée d'audit

```
JournalEntry {
  id: UUID                // Identifiant unique de l'entrée
  utilisateurId: UUID     // Qui a effectué l'action
  actionType: Enum {      // Type d'action
    LOGIN,                // Connexion réussie
    LOGIN_FAILED,         // Échec de connexion
    LOGOUT,               // Déconnexion
    DOCUMENT_UPLOAD,      // Upload de document
    DOCUMENT_DOWNLOAD,    // Téléchargement
    DOCUMENT_DELETE,      // Suppression
    DOCUMENT_SHARE,       // Partage
    DOCUMENT_VIEW,        // Consultation
    ROLE_ASSIGN,          // Attribution de rôle
    ROLE_REVOKE,          // Révocation de rôle
    MEMBER_INVITE,        // Invitation membre
    MEMBER_REMOVE,        // Retrait membre
    PASSWORD_CHANGE,      // Changement mot de passe
    ACCOUNT_RECOVERY      // Récupération de compte
  }
  resourceName: String    // Nom de la ressource concernée
  resourceType: Enum {    // Type de ressource
    DOCUMENT,
    FOLDER,
    USER,
    ORGANIZATION
  }
  timestamp: DateTime     // Horodatage précis
  ipAddress: String       // Adresse IP de l'utilisateur
  userAgent: String       // Navigateur/application utilisé
  status: Enum {          // Résultat de l'action
    SUCCESS,
    FAILED,
    DENIED                // Refusé (permissions insuffisantes)
  }
  details: JSON?          // Informations supplémentaires optionnelles
}
```

### 1.7.3 Exemples d'entrées d'audit

**Tableau 6 : Journal d'audit - Actions tracées**

| Timestamp | Utilisateur | Action | Ressource | IP | Statut |
|-----------|-------------|--------|-----------|-----|--------|
| 2026-04-28 09:15:23 | alice@org.com | LOGIN | - | 192.168.1.100 | SUCCESS |
| 2026-04-28 09:16:45 | alice@org.com | DOCUMENT_UPLOAD | Contrat_2026.pdf | 192.168.1.100 | SUCCESS |
| 2026-04-28 09:17:02 | alice@org.com | DOCUMENT_SHARE | Contrat_2026.pdf → bob@org.com | 192.168.1.100 | SUCCESS |
| 2026-04-28 09:18:30 | bob@org.com | LOGIN | - | 10.0.0.50 | SUCCESS |
| 2026-04-28 09:19:15 | bob@org.com | DOCUMENT_DOWNLOAD | Contrat_2026.pdf | 10.0.0.50 | SUCCESS |
| 2026-04-28 09:20:00 | charlie@ext.com | DOCUMENT_DOWNLOAD | Contrat_2026.pdf | 203.45.67.89 | DENIED |
| 2026-04-28 09:21:10 | alice@org.com | ROLE_ASSIGN | bob@org.com → MANAGER | 192.168.1.100 | SUCCESS |

### 1.7.4 Propriétés de sécurité du journal

1. **Immutabilité** : Les entrées ne peuvent pas être modifiées après création (WORM - Write Once Read Many)
2. **Horodatage certifié** : Utilise l'horloge du serveur (non modifiable par l'utilisateur)
3. **Intégrité** : Signature cryptographique optionnelle pour détecter les modifications
4. **Rétention** : Conservation minimale de 3 ans (conformité RGPD)
5. **Accès restreint** : Seuls les ORG_ADMIN et ORG_SUPER_ADMIN peuvent consulter les logs

## 1.8 Synthèse

Ce chapitre a présenté les fondements théoriques du coffre-fort numérique sécurisé :

✅ **État de l'art** : Les solutions cloud traditionnelles présentent des limitations structurelles en matière de confidentialité. Les solutions Zero-Knowledge offrent une alternative robuste.

✅ **Cryptographie** : 
- AES-256-GCM pour le chiffrement authentifié des documents
- X25519 pour l'échange sécurisé de clés
- Ed25519 pour la signature numérique
- PBKDF2 et HKDF pour la dérivation de clés

✅ **Architecture Zero-Knowledge** : Le serveur ne possède jamais les clés de déchiffrement, garantissant une confidentialité absolue même en cas de compromission.

✅ **Authentification** : OAuth2/OIDC avec PKCE sécurise l'accès sans exposer les mots de passe.

✅ **Contrôle d'accès** : RBAC avec 5 rôles + ACL pour une granularité fine des permissions.

✅ **Audit** : Traçabilité complète de toutes les actions pour conformité et détection d'anomalies.

Ces fondamentaux justifient les choix de conception et d'implémentation détaillés dans les chapitres suivants.

---

**Références du chapitre 1 :**

[1] NIST. "Advanced Encryption Standard (AES)." FIPS PUB 197, 2001.  
[2] ANSSI. "Recommandations de sécurité relatives à la cryptographie." Version 2.03, 2024.  
[3] Bernstein, D.J. "Curve25519: new Diffie-Hellman speed records." PKC 2006.  
[4] RFC 7636. "Proof Key for Code Exchange by OAuth Public Clients." IETF, 2015.  
[5] RFC 7519. "JSON Web Token (JWT)." IETF, 2015.  
[6] NIST SP 800-132. "Recommendation for Password-Based Key Derivation." 2010.  
[7] RFC 5869. "HMAC-based Extract-and-Expand Key Derivation Function (HKDF)." 2010.  
[8] Ferraiolo, D.F., Kuhn, D.R. "Role-Based Access Control." 15th NIST-NCSC, 1992.  
[9] Sandhu, R.S. et al. "Role-Based Access Control Models." IEEE Computer, 1996.  
[10] OWASP. "Authentication Cheat Sheet." 2024.  
[11] IBM Security. "Cost of a Data Breach Report 2024."  
[12] IDC. "The Digitization of the World From Edge to Core." 2024.