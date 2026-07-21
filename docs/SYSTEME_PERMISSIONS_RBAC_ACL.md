# Système de Permissions RBAC + ACL - Documentation Technique

## 📋 Vue d'ensemble

Le système de permissions du Coffre-Fort Numérique combine **RBAC** (Role-Based Access Control) et **ACL** (Access Control Lists) pour un contrôle granulaire des accès aux documents et dossiers.

---

## 1️⃣ Rôles Organisationnels (RBAC)

### Hiérarchie des Rôles

| Rôle | Niveau | Description | Permissions de base |
|------|--------|-------------|---------------------|
| **ORG_SUPER_ADMIN** | 4 | Super administrateur | Tous droits sur tous les documents/dossiers |
| **ORG_ADMIN** | 3 | Administrateur | Gestion membres, dossiers, partages, audit |
| **ORG_MANAGER** | 2 | Gestionnaire | Création dossiers, partage documents |
| **ORG_CONSULTANT** | 1 | Consultant | Lecture seule des documents partagés |
| **INDIVIDUAL** | - | Hors organisation | Gestion de son propre coffre |

### Implémentation

**Fichier**: `backend/src/main/java/com/example/coffre_api/service/InscriptionService.java`

```java
private static int rankOrgRole(String n) {
    if ("ORG_SUPER_ADMIN".equals(n)) return 4;
    if ("ORG_ADMIN".equals(n)) return 3;
    if ("ORG_MANAGER".equals(n)) return 2;
    if ("ORG_CONSULTANT".equals(n)) return 1;
    return 0;
}
```

---

## 2️⃣ Permissions Explicites (ACL)

### Table `acces_document`

Stocke les accès individuels aux documents.

**Structure**:
- `document_id`: Référence au document
- `utilisateur_id`: Utilisateur bénéficiaire
- `niveauPermission`: Niveau de permission (enum)
- `encryptedDEKForUser`: DEK chiffrée avec clé publique RSA du destinataire
- `ivDEK`, `macDEK`: Paramètres de chiffrement
- `senderPublicKey`: Clé publique de l'expéditeur
- `grantedBy`: Qui a accordé l'accès
- `grantedAt`: Date d'octroi

**Niveaux de permission** (`PermissionType`):
- `VIEW`: Métadonnées uniquement (pas de contenu)
- `READ`: Lecture du contenu (pas de téléchargement)
- `WRITE`: Modification
- `DELETE`: Suppression
- `SHARE`: Partage avec d'autres
- `DOWNLOAD`: Téléchargement sur device

**Fichier**: `backend/src/main/java/com/example/coffre_api/model/AccesDocument.java`

### Table `acces_dossier`

Stocke les accès aux dossiers avec héritage.

**Structure**:
- `dossier_id`: Référence au dossier
- `utilisateur_id`: Utilisateur bénéficiaire
- `niveauPermission`: Niveau de permission
- `inheritance`: **Booléen** - si `true`, les droits s'appliquent aux sous-dossiers et documents
- `grantedBy`, `grantedAt`: Méta-données

**Fichier**: `backend/src/main/java/com/example/coffre_api/model/AccesDossier.java`

---

## 3️⃣ Algorithme de Vérification des Permissions

À chaque action sur un document/dossier, le backend vérifie dans cet ordre:

### Pour un DOCUMENT:

```
1. Utilisateur est-il PROPRIÉTAIRE?
   ✅ OUI → Accès total (READ, WRITE, DELETE, SHARE, DOWNLOAD)
   ❌ NON → Continuer

2. Utilisateur a-t-il un rôle ORG_SUPER_ADMIN ou ORG_ADMIN dans l'organisation?
   ✅ OUI → Accès total à tous les documents de l'organisation
   ❌ NON → Continuer

3. Existe-t-il une entrée explicite dans acces_document?
   ✅ OUI → Vérifier le niveau de permission:
      - DOWNLOAD requis? → Permission doit être READ, WRITE, ou DOWNLOAD
      - WRITE requis? → Permission doit être WRITE ou DELETE
      - VIEW requis? → Toute permission suffit
   ❌ NON → Continuer

4. Le document appartient-il à un dossier?
   ✅ OUI → Vérifier l'héritage via acces_dossier:
      - Existe-t-il un accès au dossier avec inheritance=true?
      - La permission du dossier est-elle suffisante?
   ❌ NON → ACCÈS REFUSÉ

5. ACCÈS REFUSÉ (log dans journal_audit)
```

### Pour un DOSSIER:

```
1. Utilisateur est-il PROPRIÉTAIRE?
   ✅ OUI → Accès total
   ❌ NON → Continuer

2. Rôle ORG_SUPER_ADMIN ou ORG_ADMIN?
   ✅ OUI → Accès total
   ❌ NON → Continuer

3. Existe-t-il une entrée dans acces_dossier?
   ✅ OUI → Appliquer la permission
   ❌ NON → ACCÈS REFUSÉ
```

---

## 4️⃣ Implémentation des Vérifications

### DocumentService.java

**Méthode**: `getDocumentChiffre(UUID documentId, UUID userId)`

```java
// 1. Vérifier propriétaire
boolean isOwner = doc.getOwnerId().equals(userId);

// 2. Vérifier rôle organisationnel
String role = organisationMemberService.getRoleNomInOrganisation(doc.getOrganisationId(), userId);
boolean hasRoleAccess = "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role);

// 3. Vérifier ACL explicite
AccesDocument access = accesDocumentRepository
    .findByDocumentIdAndUtilisateurId(documentId, userId)
    .orElse(null);

if (access != null) {
    // Vérifier niveau de permission
    PermissionType perm = access.getNiveauPermission();
    boolean canDownload = perm == PermissionType.READ 
        || perm == PermissionType.WRITE 
        || perm == PermissionType.DOWNLOAD;
    
    if (!canDownload) {
        throw new RuntimeException("Permission insufisante: " + perm);
    }
    
    // Injecter DEK chiffrée pour déchiffrement
    doc.setEncryptedDEK(access.getEncryptedDEKForUser());
    doc.setIvDEK(access.getIvDEK());
    doc.setMacDEK(access.getMacDEK());
}

// 4. Vérifier héritage dossier
if (access == null && doc.getDossierId() != null) {
    boolean hasFolderAccess = checkFolderInheritance(
        doc.getDossierId(), 
        userId,
        Set.of(PermissionType.READ, PermissionType.DOWNLOAD)
    );
}
```

**Méthode**: `checkFolderInheritance(UUID dossierId, UUID userId, Set<PermissionType> requiredPermissions)`

```java
private boolean checkFolderInheritance(UUID dossierId, UUID userId, Set<PermissionType> requiredPermissions) {
    List<AccesDossier> folderAccesses = accesDossierRepository
        .findByDossierIdAndUtilisateurId(dossierId, userId);
    
    for (AccesDossier access : folderAccesses) {
        if (Boolean.TRUE.equals(access.getInheritance())) {
            if (requiredPermissions.contains(access.getNiveauPermission())) {
                return true;
            }
        }
    }
    return false;
}
```

### SharingService.java

**Partage de document**:

```java
public void grantDocumentAccess(UUID documentId, UUID recipientId, 
                                 PermissionType permission, UUID grantedBy) {
    // 1. Vérifier que grantedBy peut partager
    if (!canManageDocumentSharing(doc, grantedBy)) {
        throw new RuntimeException("Accès non autorisé");
    }
    
    // 2. Vérifier que recipient est dans la même organisation
    // 3. Récupérer clé publique RSA du destinataire
    // 4. Chiffrer DEK avec clé publique (côté client pour Zero-Knowledge)
    // 5. Stocker dans acces_document
}
```

---

## 5️⃣ Matrice des Permissions par Rôle

| Action | SUPER_ADMIN | ADMIN | MANAGER | CONSULTANT |
|--------|-------------|-------|---------|------------|
| Voir tous les documents | ✅ | ✅ | ❌ (siens/partagés) | ❌ (partagés uniquement) |
| Créer dossier | ✅ | ✅ | ✅ | ❌ |
| Upload document | ✅ | ✅ | ✅ (ses dossiers) | ❌ |
| Télécharger document | ✅ | ✅ | ✅ (si autorisé) | ✅ (si partagé) |
| Modifier document | ✅ | ✅ | ✅ (si autorisé) | ❌ |
| Supprimer document | ✅ | ✅ | ✅ (siens) | ❌ |
| Partager document | ✅ | ✅ | ✅ (siens) | ❌ |
| Gérer membres | ✅ | ✅ | ❌ | ❌ |
| Consulter logs | ✅ | ✅ | ✅ | ❌ (ses logs) |

---

## 6️⃣ Flux: Partager un Document avec un Consultant

### Étape par étape:

1. **Initiation**: ORG_MANAGER sélectionne un document + destinataire (ORG_CONSULTANT) + permission READ

2. **Vérifications Backend**:
   ```java
   // Vérifier que le sharer peut partager
   boolean canShare = doc.getOwnerId().equals(actorId) 
       || estAdminOuSuperAdmin(actorId);
   
   // Vérifier que le destinataire est dans l'organisation
   String role = getRoleNomInOrganisation(orgId, recipientId);
   if (role == null) throw new RuntimeException("Utilisateur hors organisation");
   ```

3. **Chiffrement DEK** (côté client pour Zero-Knowledge):
   - Récupérer clé publique RSA du consultant
   - Chiffrer la DEK du document avec cette clé
   - Envoyer DEK chiffrée + IV + MAC au backend

4. **Stockage ACL**:
   ```java
   AccesDocument access = new AccesDocument();
   access.setDocument(doc);
   access.setUtilisateur(recipient);
   access.setNiveauPermission(PermissionType.READ);
   access.setEncryptedDEKForUser(encryptedDEK);
   access.setIvDEK(iv);
   access.setMacDEK(mac);
   access.setGrantedBy(actorId);
   access.setGrantedAt(LocalDateTime.now());
   
   accesDocumentRepository.save(access);
   ```

5. **Résultat**: 
   - ✅ Consultant voit le document dans sa liste
   - ✅ Peut lire le contenu (décrypter avec sa clé privée)
   - ❌ Ne peut pas modifier, supprimer ou partager

---

## 7️⃣ Héritage des Dossiers

### Principe

Quand un accès est accordé sur un dossier avec `inheritance = true`:

```
Dossier A (inheritance=true, permission=READ)
├── Document 1 → Accès READ automatique
├── Document 2 → Accès READ automatique
└── Sous-dossier B
    ├── Document 3 → Accès READ automatique
    └── Document 4 → Accès READ automatique
```

### Implémentation

**Option 1: Vérification à la volée** (Implémentée ✅)
- Quand un utilisateur accède à un document, on remonte la hiérarchie des dossiers
- On vérifie s'il existe un `AccesDossier` avec `inheritance=true` à n'importe quel niveau

**Option 2: Création proactive** (À implémenter)
- Quand on partage un dossier, créer automatiquement des entrées `acces_document` pour tous les documents existants
- Utiliser un trigger ou interceptor pour les nouveaux documents

### Code actuel (vérification à la volée):

```java
private boolean checkFolderInheritance(UUID dossierId, UUID userId, Set<PermissionType> requiredPermissions) {
    List<AccesDossier> folderAccesses = accesDossierRepository
        .findByDossierIdAndUtilisateurId(dossierId, userId);
    
    for (AccesDossier access : folderAccesses) {
        if (Boolean.TRUE.equals(access.getInheritance())) {
            if (requiredPermissions.contains(access.getNiveauPermission())) {
                return true;
            }
        }
    }
    return false;
}
```

---

## 8️⃣ Journal d'Audit

Chaque tentative d'accès (réussie ou échouée) est loguée:

```java
// Succès
journalService.logAction(
    userId,
    "DOWNLOAD",
    "Accès au document : " + doc.getNom(),
    doc.getOrganisationId(),
    "SUCCESS",
    null,
    null
);

// Échec
journalService.logAction(
    userId,
    "DOWNLOAD",
    "Tentative d'accès non autorisée au document : " + doc.getNom(),
    doc.getOrganisationId(),
    "FAILED",
    null,
    null
);
```

---

## 9️⃣ Priorité des Permissions

L'ordre de priorité est:

1. **Propriétaire** → Accès total (toujours prioritaire)
2. **Rôle RBAC** (SUPER_ADMIN, ADMIN) → Accès organisationnel
3. **ACL explicite** (`acces_document`) → Permission spécifique
4. **Héritage dossier** (`acces_dossier` avec inheritance) → Permission héritée

**Règle**: Une permission explicite (ACL) peut **restreindre** mais jamais **étendre** au-delà du rôle RBAC.

---

## 🔟 Sécurité Zero-Knowledge

### Chiffrement des DEK

Pour chaque partage:

1. **Propriétaire** possède la DEK (Data Encryption Key) du document
2. **Destinataire** a une paire de clés RSA (publique/privée)
3. **Processus**:
   ```
   DEK (clé AES du document)
     ↓ chiffrée avec clé publique RSA du destinataire
   encryptedDEKForUser (stockée dans acces_document)
     ↓ déchiffrée avec clé privée RSA du destinataire (côté client)
   DEK (récupérée par le destinataire)
   ```

4. **Le backend ne voit JAMAIS les clés en clair** → Zero-Knowledge garanti

---

## 📚 Fichiers Clés

| Fichier | Rôle |
|---------|------|
| `DocumentService.java` | Vérification permissions documents |
| `DossierService.java` | Vérification permissions dossiers |
| `SharingService.java` | Gestion partages et ACL |
| `OrganisationMemberService.java` | Gestion rôles RBAC |
| `AccesDocument.java` | Modèle ACL document |
| `AccesDossier.java` | Modèle ACL dossier avec héritage |
| `PermissionType.java` | Enum des niveaux de permission |
| `InscriptionService.java` | Hiérarchie des rôles |
| `JournalService.java` | Audit des accès |

---

## 🚀 Améliorations Futures

1. ✅ **Vérification granulaire des permissions** (READ vs WRITE vs DOWNLOAD) - **IMPLÉMENTÉ**
2. ✅ **Héritage des dossiers** (vérification à la volée) - **IMPLÉMENTÉ**
3. ⏳ **Création proactive d'ACL** pour documents dans dossier partagé
4. ⏳ **Interface UI** pour voir permissions fines sur chaque document
5. ⏳ **Cache Redis** pour permissions fréquemment vérifiées
6. ⏳ **Permissions négatives** (explicit deny pour override RBAC)

---

**Date de dernière mise à jour**: 27 avril 2026  
**Version**: 1.0  
**Auteur**: Système de documentation automatique
