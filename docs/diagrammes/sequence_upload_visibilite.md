# Séquence — Upload chiffré + visibilité (organisation)

```mermaid
sequenceDiagram
  autonumber
  participant U as Utilisateur (UI Flutter)
  participant API as API Spring Boot
  participant KC as Keycloak
  participant DB as PostgreSQL
  participant S as MinIO

  Note over U: L’utilisateur choisit un fichier + une Visibilité\n(privé / tous / admins / rôles)

  U->>API: GET /api/organisations/{id}/members
  API->>DB: Charger membres + rôles + clés publiques
  DB-->>API: Membres (id, email, role, publicEncryptionKeyBase64)
  API-->>U: Liste des membres

  Note over U: Génère une DEK aléatoire\nChiffre le fichier + calcule MAC\nWrap DEK pour chaque destinataire sélectionné\n(super-admin inclus)

  U->>API: POST /api/documents (multipart)\nfile chiffré + métadonnées crypto\nvisibility + visibilityRoles\ninitialAccesses[]
  API->>S: Upload de l'objet chiffré
  S-->>API: OK
  API->>DB: INSERT Document (métadonnées + visibilité)
  API->>DB: UPSERT AccesDocument pour chaque destinataire\n(encryptedDEKForUser, iv, mac, senderPublicKey)
  API-->>U: 201 Created (DocumentResponse)

  Note over U: Les destinataires voient le document\nuniquement si un AccesDocument existe\nou s'ils sont admin/super-admin
```

