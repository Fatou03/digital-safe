# CHAPITRE 2 : CONCEPTION ET ARCHITECTURE DU SYSTÈME

## 2.1 Introduction

Ce chapitre détaille la conception technique complète du coffre-fort numérique sécurisé. Nous y présentons l'analyse des besoins, l'architecture globale du système, le modèle de données, les diagrammes UML, les choix technologiques justifiés, et l'infrastructure de déploiement. Cette conception vise à répondre à tous les objectifs définis dans l'introduction générale, en garantissant une sécurité maximale tout en maintenant une expérience utilisateur optimale.

## 2.2 Analyse des besoins

### 2.2.1 Besoins fonctionnels

L'analyse des besoins a été réalisée selon la méthode MoSCoW (Must have, Should have, Could have, Won't have) pour prioriser les fonctionnalités.

**Tableau 5 : Besoins fonctionnels (priorisation MoSCoW)**

| Priorité | Besoin | Description | Utilisateurs concernés |
|----------|--------|-------------|----------------------|
| **Must** | Authentification OAuth2 | Connexion sécurisée via Keycloak avec PKCE | Tous |
| **Must** | Inscription utilisateur | Création de compte avec génération de clés | Tous |
| **Must** | Chiffrement client-side | AES-256-GCM côté client avant upload | Tous |
| **Must** | Upload de documents | Upload avec chiffrement et signature | Tous |
| **Must** | Download de documents | Téléchargement et déchiffrement | Tous |
| **Must** | Gestion des dossiers | Organisation hiérarchique des documents | Tous |
| **Must** | Partage de documents | Partage sécurisé avec X25519 | Tous |
| **Must** | Contrôle d'accès RBAC | 5 rôles avec permissions | Organizations |
| **Must** | Journal d'audit | Traçabilité complète des actions | Admins |
| **Should** | Récupération de compte | Reset password sécurisé | Tous |
| **Should** | Invitations par email | Invitation à rejoindre organisation | Admins |
| **Should** | Liens de partage publics | Liens temporaires avec expiration | Tous |
| **Should** | Visualisation PDF | Visionneuse PDF sécurisée intégrée | Tous |
| **Should** | Filigrane dynamique | Watermark avec identité utilisateur | Tous |
| **Could** | Prévisualisation Office | Aperçu Word/Excel/PPT | Tous |
| **Could** | Statistiques d'usage | Dashboard avec métriques | Admins |
| **Won't** | Édition collaborative | Édition en temps réel (Google Docs-like) | - |
| **Won't** | Synchronisation offline | Mode hors-ligne avec sync | - |

### 2.2.2 Besoins non fonctionnels

**Tableau 6 : Besoins non fonctionnels**

| Catégorie | Besoin | Métrique | Justification |
|-----------|--------|----------|---------------|
| **Sécurité** | Chiffrement E2E | AES-256-GCM | Standard ANSSI/NIST |
| **Sécurité** | Protection captures d'écran | FLAG_SECURE (Android), CSP (Web) | Anti-fuite |
| **Sécurité** | Session timeout | 15 minutes d'inactivité | Réduction risque |
| **Sécurité** | Rate limiting | 100 req/min par utilisateur | Anti-brute-force |
| **Performance** | Temps de chiffrement | < 1s pour 10MB | UX acceptable |
| **Performance** | Temps de réponse API | < 500ms (95th percentile) | Réactivité |
| **Performance** | Taille max fichier | 100MB | Limitation raisonnable |
| **Disponibilité** | Uptime cible | 99.5% | Standard professionnel |
| **Évolutivité** | Utilisateurs simultanés | 1000+ | Architecture stateless |
| **Évolutivité** | Stockage | Illimité (MinIO cluster) | Scalabilité horizontale |
| **Compatibilité** | Navigateurs | Chrome, Firefox, Safari, Edge | Couverture 95%+ |
| **Compatibilité** | Mobile | Android 8+, iOS 12+ | Couverture 90%+ |
| **Conformité** | RGPD | Privacy by design | Légalité UE |
| **Conformité** | ANSSI | Algorithmes recommandés | Standards FR |

## 2.3 Architecture globale du système

### 2.3.1 Architecture en couches

Notre système adopte une architecture en couches (layered architecture) avec séparation stricte des responsabilités :

```
┌─────────────────────────────────────────────────────────┐
│                    PRÉSENTATION (Client)                 │
├─────────────────────────────────────────────────────────┤
│  Flutter App (Web / Android / iOS / Desktop)            │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │   Screens    │  │  Providers   │  │   Services   │  │
│  │  (UI/UX)     │  │  (State)     │  │ (Business)   │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
│  ┌──────────────────────────────────────────────────┐  │
│  │         Cryptographie Côté Client                │  │
│  │  • AES-256-GCM (chiffrement documents)          │  │
│  │  • X25519 (échange de clés)                     │  │
│  │  • Ed25519 (signature)                          │  │
│  │  • PBKDF2 (dérivation KEK)                      │  │
│  └──────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
                          │ HTTPS/TLS
                          ▼
┌─────────────────────────────────────────────────────────┐
│                    APPLICATION (Backend)                 │
├─────────────────────────────────────────────────────────┤
│  Spring Boot 3.5.13                                      │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │ Controllers  │  │   Services   │  │ Repositories │  │
│  │   (REST)     │  │  (Business)  │  │    (JPA)     │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  │
│  │   Security   │  │    Audit     │  │   Caching    │  │
│  │  (OAuth2)    │  │   (Journal)  │  │  (Caffeine)  │  │
│  └──────────────┘  └──────────────┘  └──────────────┘  │
└─────────────────────────────────────────────────────────┘
                          │
        ┌─────────────────┼─────────────────┐
        ▼                 ▼                 ▼
┌───────────────┐ ┌───────────────┐ ┌───────────────┐
│  PostgreSQL   │ │     MinIO     │ │   Keycloak    │
│  (Données)    │ │  (Storage)    │ │    (IAM)      │
└───────────────┘ └───────────────┘ └───────────────┘
```

### 2.3.2 Principes architecturaux

**1. Zero-Knowledge par conception**

```
Le serveur ne voit JAMAIS :
✗ Documents en clair
✗ Clés de déchiffrement (DEK)
✗ Mots de passe utilisateurs
✗ Clés privées de chiffrement

Le serveur voit UNIQUEMENT :
✓ Documents chiffrés (AES-256-GCM)
✓ DEK wrappés (X25519)
✓ Hashes de mots de passe (BCrypt)
✓ Clés publiques
```

**2. Stateless (sans état)**

Le backend ne maintient aucun état de session :
- Chaque requête est authentifiée via JWT
- Pas de session server-side
- Scalabilité horizontale facile
- Load balancing trivial

**3. Defense in Depth**

Multiples couches de sécurité :
- Couche 1 : Authentification OAuth2
- Couche 2 : Autorisation RBAC + ACL
- Couche 3 : Chiffrement E2E
- Couche 4 : Rate limiting
- Couche 5 : Audit logging
- Couche 6 : Security headers (CSP, HSTS, X-Frame-Options)

**4. Privacy by Design**

- Collecte minimale de données
- Chiffrement par défaut
- Rétention limitée des logs
- Consentement explicite
- Droit à l'oubli (suppression complète)

### 2.3.3 Flux de données Zero-Knowledge

**Flux d'upload de document**

```
Étape 1 : Sélection du fichier (Client)
┌──────────────────────────────────────┐
│  Utilisateur sélectionne document    │
│  Fichier : "Contrat.pdf" (5 MB)      │
└──────────────────────────────────────┘
              ↓
Étape 2 : Chiffrement (Client)
┌──────────────────────────────────────┐
│  1. Générer DEK aléatoire (256 bits)│
│  2. Chiffrer avec AES-256-GCM :     │
│     CipherText = AES-GCM(File, DEK) │
│  3. Calculer signature SHA-256       │
│  4. Wrapping DEK avec clé publique  │
│     WrappedDEK = X25519(DEK, Pub)   │
└──────────────────────────────────────┘
              ↓ HTTP POST
Étape 3 : Transmission (Réseau)
┌──────────────────────────────────────┐
│  POST /api/documents                 │
│  Body :                              │
│  {                                   │
│    "nom": "Contrat.pdf",            │
│    "taille": 5242880,               │
│    "cipherText": <binary>,          │
│    "nonce": <96-bit>,               │
│    "mac": <128-bit>,                │
│    "wrappedDEK": <binary>,          │
│    "signature": "<SHA-256>"         │
│  }                                   │
│  Header : Bearer {JWT}               │
└──────────────────────────────────────┘
              ↓
Étape 4 : Stockage (Serveur)
┌──────────────────────────────────────┐
│  1. Valider JWT                       │
│  2. Vérifier permissions              │
│  3. Stocker cipherText dans MinIO    │
│  4. Enregistrer métadonnées dans DB  │
│     - nom, taille, ownerId           │
│     - cheminMinio, nonce, mac        │
│     - wrappedDEK, signature          │
│  5. Logger action dans Journal       │
└──────────────────────────────────────┘

Le serveur ne voit JAMAIS le fichier en clair !
```

**Flux de partage de document**

```
Scénario : Alice partage "Contrat.pdf" avec Bob

Étape 1 : Alice initie le partage (Client Alice)
┌──────────────────────────────────────┐
│  Alice sélectionne document          │
│  Choisit destinataire : Bob          │
│  Définit permission : READ           │
└──────────────────────────────────────┘
              ↓
Étape 2 : Récupération clé publique Bob (Client Alice → Serveur)
┌──────────────────────────────────────┐
│  GET /api/users/{bobId}/public-key  │
│  Réponse : {                         │
│    "publicEncryptionKey": <base64>   │
│  }                                   │
└──────────────────────────────────────┘
              ↓
Étape 3 : Wrapping de la DEK (Client Alice)
┌──────────────────────────────────────┐
│  1. Récupérer DEK en local           │
│  2. Générer couple éphémère X25519   │
│     (PrivEphem, PubEphem)            │
│  3. SharedSecret = X25519(PrivEphem,│
│                        PubEncryptBob)│
│  4. WrapKey = HKDF(SharedSecret)     │
│  5. WrappedDEK = AES-GCM(DEK,WrapKey)│
│  6. Envoyer au serveur :             │
│     { wrappedDEK, PubEphem }         │
└──────────────────────────────────────┘
              ↓ HTTP POST
Étape 4 : Enregistrement ACL (Serveur)
┌──────────────────────────────────────┐
│  POST /api/documents/{id}/share      │
│  Body : {                            │
│    "destinataireId": "bob-uuid",    │
│    "permission": "READ",            │
│    "wrappedDEK": <binary>,          │
│    "senderPublicKey": <binary>      │
│  }                                   │
│                                      │
│  Serveur enregistre dans DB :        │
│  AccesDocument {                     │
│    documentId,                       │
│    utilisateurId (Bob),             │
│    niveauPermission (READ),         │
│    wrappedDEK,                       │
│    senderPublicKey                   │
│  }                                   │
└──────────────────────────────────────┘
              ↓
Étape 5 : Notification (Serveur → Bob)
┌──────────────────────────────────────┐
│  Notification push/email à Bob :     │
│  "Alice vous a partagé Contrat.pdf"  │
└──────────────────────────────────────┘

Garantie de sécurité :
- Le serveur voit WrappedDEK mais ne peut PAS l'ouvrir
- Seul Bob (avec sa clé privée) peut calculer SharedSecret
- Alice et Bob n'ont jamais échangé de secret directement
```

## 2.4 Modèle de données

### 2.4.1 Diagramme de classes UML

**Tableau 9 : Modélisation des données - Entités principales**

```
┌─────────────────────────────────────────┐
│           Utilisateur                    │
├─────────────────────────────────────────┤
│ - id: UUID                              │
│ - keycloakId: String                    │
│ - email: String                         │
│ - motDePasse: String                    │
│ - nomComplet: String                    │
│ - typeCompte: TypeCompte                │
│ - failedLoginAttempts: int              │
│ - lastFailedLoginTime: LocalDateTime   │
│ - avatarBase64: String                  │
│ - createdAt: LocalDateTime              │
│ - encryptedKEKPassword: byte[]          │
│ - encryptedKEKRecovery: byte[]          │
│ - encryptedPrivateKey: byte[]           │
│ - publicKey: byte[]                     │
│ - encryptedPrivateEncryptionKey: byte[] │
│ - publicEncryptionKey: byte[]           │
├─────────────────────────────────────────┤
│ + isInRole(role): boolean               │
│ + incrementFailedLogin()                │
│ + resetFailedLogin()                    │
└─────────────────────────────────────────┘
                    │
                    │ 1
                    │
                    │ *
┌─────────────────────────────────────────┐
│    UtilisateurRoleOrganisation           │
├─────────────────────────────────────────┤
│ - id: UUID                              │
│ - assignedBy: UUID                      │
│ - assignedAt: LocalDateTime             │
├─────────────────────────────────────────┤
│ + hasPermission(permission): boolean    │
└─────────────────────────────────────────┘
         │                    │
         │ *                  │ 1
         │                    │
    ┌────┘              ┌─────┘
    ▼                   ▼
┌────────┐        ┌──────────────────┐
│  Role  │        │  Organisation    │
├────────┤        ├──────────────────┤
│-id:UUID│        │-id: UUID         │
│-nom:   │        │-nom: String      │
│ String│        │-description:     │
│-desc:  │        │ String           │
│ String│        │-dateCreation:    │
├────────┤        │ LocalDateTime    │
│*perms: │        ├──────────────────┤
│List    │        │+getMembers():List│
└────────┘        │+getAdmins():List │
                  └──────────────────┘

┌─────────────────────────────────────────┐
│              Document                    │
├─────────────────────────────────────────┤
│ - id: UUID                              │
│ - ownerId: UUID                         │
│ - nom: String                           │
│ - cheminMinio: String                   │
│ - taille: Long                          │
│ - typeMime: String                      │
│ - nonce: byte[]                         │
│ - mac: byte[]                           │
│ - signature: String                     │
│ - dateUpload: LocalDateTime            │
│ - estPublic: boolean                    │
│ - dossierId: UUID?                      │
│ - organisationId: UUID?                 │
├─────────────────────────────────────────┤
│ + estPartageAvec(utilisateur): boolean  │
│ + getPermission(utilisateur): Level     │
└─────────────────────────────────────────┘
         │
         │ 1
         │
         │ *
┌─────────────────────────────────────────┐
│         AccesDocument                    │
├─────────────────────────────────────────┤
│ - id: UUID                              │
│ - documentId: UUID                      │
│ - utilisateurId: UUID                   │
│ - niveauPermission: PermissionType      │
│ - grantedBy: UUID                       │
│ - grantedAt: LocalDateTime             │
│ - expiresAt: LocalDateTime?             │
└─────────────────────────────────────────┘

┌─────────────────────────────────────────┐
│              Dossier                     │
├─────────────────────────────────────────┤
│ - id: UUID                              │
│ - nom: String                           │
│ - parentId: UUID?                       │
│ - ownerId: UUID                         │
│ - organisationId: UUID?                 │
│ - dateCreation: LocalDateTime          │
├─────────────────────────────────────────┤
│ + getDocuments(): List<Document>        │
│ + getChildren(): List<Dossier>          │
└─────────────────────────────────────────┘
         │
         │ 1
         │
         │ *
┌─────────────────────────────────────────┐
│          AccesDossier                    │
├─────────────────────────────────────────┤
│ - id: UUID                              │
│ - dossierId: UUID                       │
│ - utilisateurId: UUID                   │
│ - niveauPermission: PermissionType      │
│ - inheritance: boolean                  │
└─────────────────────────────────────────┘

┌─────────────────────────────────────────┐
│          JournalEntry                    │
├─────────────────────────────────────────┤
│ - id: UUID                              │
│ - utilisateurId: UUID                   │
│ - actionType: ActionType                │
│ - resourceName: String                  │
│ - resourceType: ResourceType            │
│ - timestamp: LocalDateTime             │
│ - ipAddress: String                     │
│ - userAgent: String                     │
│ - status: ActionStatus                  │
│ - details: JSON                         │
└─────────────────────────────────────────┘

┌─────────────────────────────────────────┐
│         SharingLink                      │
├─────────────────────────────────────────┤
│ - id: UUID                              │
│ - documentId: UUID                      │
│ - token: String (unique)                │
│ - createdBy: UUID                       │
│ - createdAt: LocalDateTime             │
│ - expiresAt: LocalDateTime             │
│ - maxViews: int?                        │
│ - currentViews: int                     │
│ - password: String?                     │
│ - isActive: boolean                     │
└─────────────────────────────────────────┘
```

### 2.4.2 Schéma de base de données PostgreSQL

**Entités et relations principales**

```sql
-- Utilisateurs
CREATE TABLE utilisateur (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    keycloak_id VARCHAR(255) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    mot_de_passe VARCHAR(255),
    nom_complet VARCHAR(255) NOT NULL,
    type_compte VARCHAR(50) NOT NULL DEFAULT 'INDIVIDUAL',
    failed_login_attempts INTEGER DEFAULT 0,
    last_failed_login_time TIMESTAMP,
    avatar_base64 TEXT,
    encrypted_kek_password BYTEA NOT NULL,
    encrypted_kek_recovery BYTEA NOT NULL,
    encrypted_private_key BYTEA NOT NULL,
    public_key BYTEA NOT NULL,
    encrypted_private_encryption_key BYTEA NOT NULL,
    public_encryption_key BYTEA NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Organisations
CREATE TABLE organisation (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nom VARCHAR(255) NOT NULL,
    description TEXT,
    date_creation TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_by UUID REFERENCES utilisateur(id)
);

-- Rôles
CREATE TABLE role (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nom VARCHAR(100) UNIQUE NOT NULL,
    description TEXT
);

-- Permissions
CREATE TABLE permission (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nom VARCHAR(100) UNIQUE NOT NULL,
    description TEXT
);

-- Association Role-Permission
CREATE TABLE role_permission (
    role_id UUID REFERENCES role(id),
    permission_id UUID REFERENCES permission(id),
    PRIMARY KEY (role_id, permission_id)
);

-- Association Utilisateur-Role-Organisation
CREATE TABLE utilisateur_role_organisation (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    utilisateur_id UUID REFERENCES utilisateur(id),
    organisation_id UUID REFERENCES organisation(id),
    role_id UUID REFERENCES role(id),
    assigned_by UUID REFERENCES utilisateur(id),
    assigned_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Documents
CREATE TABLE document (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID REFERENCES utilisateur(id),
    nom VARCHAR(500) NOT NULL,
    chemin_minio VARCHAR(1000) NOT NULL,
    taille BIGINT NOT NULL,
    type_mime VARCHAR(100),
    nonce BYTEA NOT NULL,
    mac BYTEA NOT NULL,
    signature VARCHAR(255),
    date_upload TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    est_public BOOLEAN DEFAULT FALSE,
    dossier_id UUID REFERENCES dossier(id),
    organisation_id UUID REFERENCES organisation(id)
);

-- Dossiers
CREATE TABLE dossier (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    nom VARCHAR(500) NOT NULL,
    parent_id UUID REFERENCES dossier(id),
    owner_id UUID REFERENCES utilisateur(id),
    organisation_id UUID REFERENCES organisation(id),
    date_creation TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Accès Documents (ACL)
CREATE TABLE acces_document (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id UUID REFERENCES document(id),
    utilisateur_id UUID REFERENCES utilisateur(id),
    niveau_permission VARCHAR(50) NOT NULL,
    granted_by UUID REFERENCES utilisateur(id),
    granted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP
);

-- Accès Dossiers (ACL avec héritage)
CREATE TABLE acces_dossier (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    dossier_id UUID REFERENCES dossier(id),
    utilisateur_id UUID REFERENCES utilisateur(id),
    niveau_permission VARCHAR(50) NOT NULL,
    inheritance BOOLEAN DEFAULT TRUE
);

-- Journal d'audit
CREATE TABLE journal (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    utilisateur_id UUID REFERENCES utilisateur(id),
    action_type VARCHAR(100) NOT NULL,
    resource_name VARCHAR(500),
    resource_type VARCHAR(100),
    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    ip_address VARCHAR(45),
    user_agent TEXT,
    status VARCHAR(50) NOT NULL,
    details JSONB
);

-- Liens de partage publics
CREATE TABLE sharing_link (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    document_id UUID REFERENCES document(id),
    token VARCHAR(255) UNIQUE NOT NULL,
    created_by UUID REFERENCES utilisateur(id),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP NOT NULL,
    max_views INTEGER,
    current_views INTEGER DEFAULT 0,
    password VARCHAR(255),
    is_active BOOLEAN DEFAULT TRUE
);

-- Dérivation de clés (PBKDF2 parameters)
CREATE TABLE key_derivation (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    utilisateur_id UUID REFERENCES utilisateur(id) UNIQUE,
    salt_user BYTEA NOT NULL,
    iterations INTEGER NOT NULL DEFAULT 100000
);

-- Invitations
CREATE TABLE invitation (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    organisation_id UUID REFERENCES organisation(id),
    email VARCHAR(255) NOT NULL,
    role_id UUID REFERENCES role(id),
    invited_by UUID REFERENCES utilisateur(id),
    token VARCHAR(255) UNIQUE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP NOT NULL,
    accepted_at TIMESTAMP,
    status VARCHAR(50) DEFAULT 'PENDING'
);

-- Index pour performance
CREATE INDEX idx_document_owner ON document(owner_id);
CREATE INDEX idx_document_dossier ON document(dossier_id);
CREATE INDEX idx_acces_document_user ON acces_document(utilisateur_id);
CREATE INDEX idx_acces_document_doc ON acces_document(document_id);
CREATE INDEX idx_journal_user ON journal(utilisateur_id);
CREATE INDEX idx_journal_timestamp ON journal(timestamp);
CREATE INDEX idx_sharing_link_token ON sharing_link(token);
CREATE INDEX idx_invitation_token ON invitation(token);
```

## 2.5 Choix technologiques

### 2.5.1 Frontend : Flutter

**Tableau 7 : Comparaison des technologies frontend**

| Critère | Flutter | React Native | Angular | Vue.js |
|---------|---------|--------------|---------|--------|
| Multi-plateforme | ✅ Web/Android/iOS/Desktop | ✅ Mobile seulement | ❌ Web seulement | ❌ Web seulement |
| Performance | ✅ Native (compilé) | ⚠️ Bridge JS | ✅ Optimisé | ✅ Optimisé |
| Cryptographie | ✅ Packages natifs | ✅ Packages natifs | ⚠️ Web Crypto API | ⚠️ Web Crypto API |
| UX/UI | ✅ Widgets Material/Cupertino | ⚠️ Dépendant OS | ✅ Framework mature | ✅ Framework mature |
| Courbe d'apprentissage | ⚠️ Dart (nouveau) | ✅ JavaScript | ✅ TypeScript | ✅ JavaScript |
| Taille bundle | ⚠️ ~15MB | ✅ ~5MB | ✅ ~2MB | ✅ ~1MB |
| **Notre choix** | ✅ **Sélectionné** | ❌ | ❌ | ❌ |

**Justification du choix Flutter**

1. **Multi-plateforme natif** : Un seul codebase pour Web, Android, iOS, Windows, macOS, Linux
2. **Performance native** : Compilation AOT (Ahead-of-Time) en code machine, pas d'interpréteur JS
3. **Cryptographie robuste** : Packages `cryptography` et `crypto` avec implémentations natives
4. **UI cohérente** : Material Design 3 sur toutes les plateformes
5. **Hot Reload** : Développement rapide avec état préservé
6. **Support Google** : Communauté active, mises à jour fréquentes

**Packages Flutter utilisés**

```yaml
dependencies:
  http: ^1.1.0                    # Requêtes HTTP
  flutter_secure_storage: ^8.0.0  # Stockage sécurisé (Keychain/Keystore)
  provider: ^6.0.5                # Gestion d'état (state management)
  cryptography: ^2.5.0            # Cryptographie (AES, X25519, Ed25519)
  crypto: ^3.0.3                  # Hash (SHA-256)
  file_picker: ^11.0.2            # Sélection de fichiers
  path_provider: ^2.1.1           # Accès filesystem
  pdfx: ^2.9.2                    # Visionneuse PDF
  screen_protector: ^1.4.2        # Anti-capture d'écran
  shared_preferences: ^2.5.5      # Stockage local
  archive: ^3.6.1                 # Compression ZIP
  xml: ^6.5.0                     # Parsing XML (Office)
  excel: ^4.0.6                   # Parsing Excel
```

### 2.5.2 Backend : Spring Boot 3.5.13

**Tableau 8 : Comparaison des technologies backend**

| Critère | Spring Boot | Node.js (Express) | Django | FastAPI |
|---------|-------------|-------------------|--------|---------|
| Langage | Java 17 | JavaScript/TypeScript | Python | Python |
| Performance | ✅ Excellente (JVM) | ⚠️ Moyenne | ⚠️ Moyenne | ✅ Bonne (async) |
| Sécurité | ✅ Spring Security | ⚠️ Packages tiers | ✅ Built-in | ⚠️ Packages tiers |
| OAuth2 | ✅ Support natif | ⚠️ Passport.js | ✅ Django OAuth | ⚠️ Packages tiers |
| JPA/ORM | ✅ Spring Data JPA | ⚠️ Sequelize/TypeORM | ✅ Django ORM | ⚠️ SQLAlchemy |
| Écosystème | ✅ Mature (15+ ans) | ✅ NPM (énorme) | ✅ Mature | ⚠️ Relatif jeune |
| Typage | ✅ Fort (Java) | ⚠️ TypeScript optionnel | ✅ Python hints | ✅ Python hints |
| **Notre choix** | ✅ **Sélectionné** | ❌ | ❌ | ❌ |

**Justification du choix Spring Boot**

1. **Spring Security** : Framework de sécurité le plus complet pour Java, support natif OAuth2/OIDC
2. **Spring Data JPA** : ORM puissant avec requêtes dérivées du nom des méthodes
3. **Performance JVM** : Just-In-Time compilation, garbage collection optimisée
4. **Écosystème enterprise** : Utilisé par 80% des Fortune 500, support commercial disponible
5. **Typage fort** : Java détecte les erreurs à la compilation, pas à l'exécution
6. **Testing** : Support natif JUnit 5, Mockito, Testcontainers

**Dépendances Maven principales**

```xml
<dependencies>
    <!-- Spring Boot Starters -->
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-web</artifactId>
    </dependency>
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-security</artifactId>
    </dependency>
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-oauth2-resource-server</artifactId>
    </dependency>
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-data-jpa</artifactId>
    </dependency>
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-validation</artifactId>
    </dependency>
    
    <!-- Rate Limiting -->
    <dependency>
        <groupId>com.bucket4j</groupId>
        <artifactId>bucket4j-core</artifactId>
        <version>8.1.0</version>
    </dependency>
    
    <!-- Storage -->
    <dependency>
        <groupId>io.minio</groupId>
        <artifactId>minio</artifactId>
        <version>8.5.7</version>
    </dependency>
    
    <!-- Database -->
    <dependency>
        <groupId>org.postgresql</groupId>
        <artifactId>postgresql</artifactId>
    </dependency>
    
    <!-- Testing -->
    <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-starter-test</artifactId>
        <scope>test</scope>
    </dependency>
</dependencies>
```

### 2.5.3 Authentification : Keycloak 22

**Pourquoi Keycloak ?**

1. **Open source** : Pas de coût de licence, communauté active
2. **Standards** : Support natif OAuth2, OIDC, SAML, LDAP
3. **Fonctionnalités enterprise** : SSO, MFA, Social Login, User Federation
4. **Personnalisation** : Thèmes custom, SPI (Service Provider Interface)
5. **Intégration Spring** : Support officiel par Spring Security
6. **Administration** : Console d'admin, API REST, CLI

**Configuration du Realm**

```json
{
  "realm": "coffre-fort",
  "enabled": true,
  "clients": [
    {
      "clientId": "coffre-spa",
      "protocol": "openid-connect",
      "publicClient": true,
      "standardFlowEnabled": true,
      "directAccessGrantsEnabled": false,
      "redirectUris": [
        "http://localhost:*/*",
        "https://*.coffre-fort.com/*"
      ],
      "defaultClientScopes": [
        "openid",
        "profile",
        "email",
        "roles"
      ]
    },
    {
      "clientId": "coffre-admin-service",
      "protocol": "openid-connect",
      "publicClient": false,
      "serviceAccountsEnabled": true,
      "clientAuthenticatorType": "client-secret",
      "defaultClientScopes": [
        "openid",
        "manage-users",
        "manage-clients"
      ]
    }
  ]
}
```

### 2.5.4 Stockage objet : MinIO

**Pourquoi MinIO ?**

1. **Compatible S3** : API Amazon S3 standard, migration facile vers AWS si besoin
2. **Open source** : Licence AGPL v3, pas de vendor lock-in
3. **Performance** : Écrit en Go, optimisé pour SSD/NVMe
4. **Scalabilité** : Architecture distribuée, support cluster
5. **Chiffrement** : Support SSE-S3, SSE-KMS, client-side encryption
6. **Léger** : ~100MB RAM, binaire unique

**Configuration Docker**

```yaml
minio:
  image: minio/minio
  command: server /data --console-address ":9001"
  environment:
    MINIO_ROOT_USER: coffre_minio
    MINIO_ROOT_PASSWORD: ${MINIO_SECRET_KEY}
  ports:
    - "9000:9000"    # API S3
    - "9001:9001"    # Console web
  volumes:
    - minio_data:/data
```

### 2.5.5 Base de données : PostgreSQL 15

**Pourquoi PostgreSQL ?**

1. **ACID compliant** : Transactions atomiques, cohérentes, isolées, durables
2. **JSONB** : Support JSON natif avec indexation (utilisé pour les détails d'audit)
3. **UUID natif** : Type UUID avec génération `gen_random_uuid()`
4. **Performance** : MVCC (Multi-Version Concurrency Control), parallélisation
5. **Sécurité** : RBAC au niveau DB, Row-Level Security, chiffrement TLS
6. **Extensibilité** : Extensions (PostGIS, pgcrypto, etc.)

## 2.6 Infrastructure de déploiement

### 2.6.1 Docker Compose

**Figure 18 : Infrastructure Docker Compose**

```yaml
version: '3.8'

services:
  postgres:
    image: postgres:15
    environment:
      POSTGRES_DB: coffre_db
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: ${DB_PASSWORD}
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres -d coffre_db"]
      interval: 5s
      timeout: 5s
      retries: 5

  minio:
    image: minio/minio
    command: server /data --console-address ":9001"
    environment:
      MINIO_ROOT_USER: ${MINIO_ACCESS_KEY}
      MINIO_ROOT_PASSWORD: ${MINIO_SECRET_KEY}
    ports:
      - "9000:9000"
      - "9001:9001"
    volumes:
      - minio_data:/data
  
  minio_init:
    image: minio/mc
    depends_on:
      - minio
    entrypoint: /bin/sh
    command:
      - -c
      - |
        until mc alias set coffre http://minio:9000 \
          ${MINIO_ACCESS_KEY} ${MINIO_SECRET_KEY}; do
          sleep 2
        done
        mc mb -p coffre/coffre-fort

  keycloak:
    image: quay.io/keycloak/keycloak:22.0.1
    command: start-dev --import-realm
    environment:
      KEYCLOAK_ADMIN: ${KC_ADMIN}
      KEYCLOAK_ADMIN_PASSWORD: ${KC_PASSWORD}
      KC_DB: postgres
      KC_DB_URL: jdbc:postgresql://postgres:5432/coffre_db
      KC_DB_USERNAME: postgres
      KC_DB_PASSWORD: ${DB_PASSWORD}
      KC_HOSTNAME_STRICT: "false"
      KC_HOSTNAME_URL: http://localhost:8084
    ports:
      - "8084:8080"
    depends_on:
      postgres:
        condition: service_healthy
    volumes:
      - ./keycloak-realm-export.json:/opt/keycloak/data/import/realm.json

  mailhog:
    image: mailhog/mailhog:v1.0.1
    ports:
      - "1025:1025"  # SMTP
      - "8025:8025"  # Web UI

volumes:
  postgres_data:
  minio_data:
```

### 2.6.2 Variables d'environnement

**Fichier `.env.example`**

```bash
# PostgreSQL
SPRING_DATASOURCE_URL=jdbc:postgresql://localhost:5432/coffre_db
SPRING_DATASOURCE_USERNAME=postgres
SPRING_DATASOURCE_PASSWORD=<SECURE_PASSWORD>

# Keycloak
KEYCLOAK_AUTH_SERVER_URL=http://localhost:8084
KEYCLOAK_REALM=coffre-fort
KEYCLOAK_CLIENT_ID=coffre-admin-service
KEYCLOAK_CLIENT_SECRET=<FROM_KEYCLOAK>
KEYCLOAK_ADMIN_USERNAME=admin
KEYCLOAK_ADMIN_PASSWORD=<SECURE_PASSWORD>

# JWT
SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_ISSUER_URI=http://localhost:8084/realms/coffre-fort
APP_SECURITY_JWT_EXPECTED_ISSUER=http://localhost:8084/realms/coffre-fort

# MinIO
MINIO_URL=http://localhost:9000
MINIO_ACCESS_KEY=<16_CHARS_MIN>
MINIO_SECRET_KEY=<20_CHARS_MIN>
MINIO_BUCKET=coffre-fort

# Email (MailHog pour dev)
SPRING_MAIL_HOST=localhost
SPRING_MAIL_PORT=1025
```

### 2.6.3 Structure des projets

**Figure 13 : Arborescence du backend Spring Boot**

```
backend/
├── src/main/java/com/example/coffre_api/
│   ├── CoffreApiApplication.java          # Point d'entrée
│   ├── DataInitializer.java               # Initialisation données
│   ├── config/
│   │   ├── SecurityConfig.java            # Configuration sécurité
│   │   ├── MinioConfig.java               # Configuration MinIO
│   │   ├── KeycloakProperties.java        # Props Keycloak
│   │   ├── RateLimitingFilter.java        # Filter rate limiting
│   │   └── AsyncConfig.java               # Configuration async
│   ├── controller/
│   │   ├── AuthController.java            # Auth endpoints
│   │   ├── DocumentController.java        # Document CRUD
│   │   ├── DossierController.java         # Folder CRUD
│   │   ├── OrganisationController.java    # Org management
│   │   ├── SharingController.java         # Sharing endpoints
│   │   ├── JournalController.java         # Audit logs
│   │   └── AccountRecoveryController.java # Recovery
│   ├── service/
│   │   ├── DocumentService.java           # Business logic docs
│   │   ├── InscriptionService.java        # Registration
│   │   ├── SharingService.java            # Sharing logic
│   │   ├── OrganisationMemberService.java # Org members
│   │   ├── JournalService.java            # Audit logging
│   │   └── KeycloakOAuthTokenService.java # Keycloak integration
│   ├── model/
│   │   ├── Utilisateur.java               # User entity
│   │   ├── Document.java                  # Document entity
│   │   ├── Organisation.java              # Org entity
│   │   ├── Role.java                      # Role entity
│   │   └── ...                            # Other entities
│   ├── repository/
│   │   ├── UtilisateurRepository.java     # JPA repositories
│   │   ├── DocumentRepository.java
│   │   └── ...
│   ├── dto/
│   │   ├── DocumentUploadDTO.java         # Data Transfer Objects
│   │   ├── LoginRequestDTO.java
│   │   └── ...
│   └── exception/
│       └── GlobalExceptionHandler.java    # Error handling
├── src/main/resources/
│   └── application.properties             # Configuration
├── src/test/java/
│   └── com/example/coffre_api/
│       ├── controller/                    # Integration tests
│       ├── service/                       # Unit tests
│       └── security/                      # Security tests
├── Dockerfile                             # Docker image
├── pom.xml                                # Maven config
└── mvnw                                   # Maven wrapper
```

**Figure 14 : Arborescence du frontend Flutter**

```
frontend/
├── lib/
│   ├── main.dart                          # Entry point
│   ├── config/
│   │   └── api_config.dart                # API endpoints
│   ├── models/
│   │   ├── document.dart                  # Document model
│   │   ├── dossier.dart                   # Folder model
│   │   ├── utilisateur.dart               # User model
│   │   └── nature_document.dart           # Doc type model
│   ├── providers/
│   │   ├── auth_provider.dart             # Auth state
│   │   └── user_provider.dart             # User state
│   ├── screens/
│   │   ├── login_screen.dart              # Login UI
│   │   ├── register_screen.dart           # Registration UI
│   │   ├── dashboard_screen.dart          # Main dashboard
│   │   ├── secure_document_viewer_screen.dart  # PDF viewer
│   │   ├── journal_screen.dart            # Audit logs UI
│   │   └── settings_screen.dart           # Settings UI
│   ├── services/
│   │   ├── api_service.dart               # HTTP client
│   │   ├── encryption_service.dart        # AES/X25519/Ed25519
│   │   ├── key_manager_service.dart       # Key management
│   │   ├── auth_service_io.dart           # Auth (mobile/desktop)
│   │   ├── auth_service_web.dart          # Auth (web)
│   │   └── auto_lock_service.dart         # Auto-lock
│   ├── widgets/
│   │   ├── explorer_item.dart             # File explorer widget
│   │   ├── secure_text.dart               # Masked text
│   │   └── confidential_watermark.dart    # Watermark
│   ├── theme/
│   │   └── app_theme.dart                 # App theme
│   └── utils/
│       └── validators.dart                # Input validators
├── test/
│   ├── api_config_test.dart               # Unit tests
│   ├── encryption_service_test.dart       # Crypto tests
│   └── widget_test.dart                   # Widget tests
├── android/                               # Android project
├── ios/                                   # iOS project
├── web/                                   # Web project
├── pubspec.yaml                           # Dependencies
└── analysis_options.yaml                  # Linter rules
```

## 2.7 Synthèse

Ce chapitre a présenté la conception complète du coffre-fort numérique :

✅ **Analyse des besoins** : 14 besoins Must, 5 Should, 2 Could, 2 Won't (MoSCoW)

✅ **Architecture Zero-Knowledge** : Le serveur ne voit jamais les données en clair

✅ **Modèle de données** : 12 entités principales avec relations et contraintes

✅ **Choix technologiques justifiés** :
- Flutter pour le frontend multi-plateforme
- Spring Boot 3.5.13 pour le backend
- Keycloak 22 pour l'IAM
- MinIO pour le stockage objet
- PostgreSQL 15 pour la base de données

✅ **Infrastructure Docker** : 5 services orchestrés (PostgreSQL, MinIO, Keycloak, MailHog, Backend)

Cette conception robuste et bien documentée forme la base de l'implémentation détaillée dans le chapitre suivant.

---

**Références du chapitre 2 :**

[1] Gamma, E. et al. "Design Patterns: Elements of Reusable Object-Oriented Software." Addison-Wesley, 1994.  
[2] Fowler, M. "Patterns of Enterprise Application Architecture." Addison-Wesley, 2002.  
[3] Bass, L., Clements, P., Kazman, R. "Software Architecture in Practice." Addison-Wesley, 2012.  
[4] OWASP. "Secure Software Design Principles." 2024.  
[5] NIST SP 800-53. "Security and Privacy Controls for Information Systems." 2023.  
[6] Docker Documentation. "Docker Compose Specification." 2024.  
[7] Spring Boot Documentation. "Spring Boot Reference Guide." VMware, 2024.  
[8] Flutter Documentation. "Flutter API Reference." Google, 2024.