# Cahier des charges — Coffre fort numérique sécurisé (version complète)

## 1. Contexte et objectifs

### 1.1 Contexte

Application web permettant à des **organisations** de centraliser des **documents sensibles** dans un **coffre-fort logique**, avec authentification centralisée, chiffrement des données, traçabilité et gestion des accès par rôle.

### 1.2 Objectifs principaux

- Offrir un **espace documentaire** par organisation, avec statuts de cycle de vie (actif, archivé, supprimé).
- Garantir la **confidentialité** et l’**intégrité** des fichiers et métadonnées (modèle KEK/DEK, MAC, stockage objet).
- Assurer une **authentification** moderne (**OAuth2 / OpenID Connect** via **Keycloak**).
- Fournir un **journal d’audit** exploitable, y compris **par membre**.
- Permettre des **préférences de sécurité** au niveau organisation et, le cas échéant, **individuelles** (avec avertissements de cohérence).

### 1.3 Périmètre fonctionnel

**Inclus :** gestion des organisations et membres, dépôt et consultation de documents, classification par **nature** (types prédéfinis + **Autre** avec libellé), profil utilisateur avec **photo**, paramètres de sécurité, journal filtrable.

**Hors périmètre ou variable :** hébergement Keycloak/MinIO (infrastructure), sauvegardes physiques, certification réglementaire (RGPD : à traiter au niveau politique de l’organisme).

---

## 2. Acteurs

| Acteur | Rôle |
|--------|------|
| **Utilisateur authentifié** | Membre d’une ou plusieurs organisations ; consulte et dépose des documents selon ses droits. |
| **Administrateur organisation** | Gère les membres, les politiques d’accès au sein de l’organisation. |
| **Système d’identité (Keycloak)** | Émet les tokens, gère les rôles realm et les clients OAuth. |
| **API backend (Spring Boot)** | Applique la politique de sécurité, persiste les entités, orchestre MinIO. |
| **Stockage objet (MinIO)** | Contient les blobs chiffrés ; l’API ne expose pas les secrets d’accès au client. |

---

## 3. Exigences fonctionnelles

### 3.1 Authentification et session

- Connexion via **flux OAuth2** (redirection vers Keycloak, réception de tokens).
- Accès aux API REST **protégé** par JWT (validation côté ressource).
- Déconnexion / expiration gérées selon les politiques du serveur d’identité.
- Rafraîchissement de session via **refresh_token** (l’API proxifie le refresh côté web pour éviter les contraintes CORS).
- Récupération de compte (« mot de passe oublié ») via l’application : génération de token de réinitialisation côté API, puis mise à jour du mot de passe côté Keycloak (API admin).

### 3.2 Organisations et membres

- Création et rattachement à une **organisation**.
- Visualisation des **membres** avec détail (dont **avatar** si défini).
- Droits dérivés des **rôles** Keycloak et des règles métier (organisation, documents).
- Rôles organisationnels (RBAC) :
  - **Super administrateur** : gestion complète (membres, rôles, audit, documents, partages).
  - **Administrateur** : gestion des membres et des partages, audit complet, gestion documentaire.
  - **Gestionnaire** : gestion documentaire (ajout/partage) et audit, sans gestion d’équipe.
  - **Consultant** : lecture seule (pas de gestion d’équipe, export restreint selon politique).

### 3.3 Documents

- **Création / mise à jour / consultation** de documents avec métadonnées.
- **Nature** du document : valeurs prédéfinies + type **Autre** avec **libellé libre** (`natureLibelle`).
- **Statuts** : `ACTIVE`, `ARCHIVED`, `DELETED` (alignés sur l’énumération applicative).
- **Tri et affichage** cohérents dans l’interface (liste, cartes, filtres par type).
- Fichiers stockés via **chemins MinIO** ; champs d’**intégrité** (ex. MAC) conformes au modèle de données.

#### 3.3.1 Visibilité et permissions fines (organisation)

Lors de l’ajout d’un document en contexte **organisation**, l’UI propose un champ **Visibilité** :

- **Privé (moi seul)**
- **Tous les membres de l’organisation**
- **Seuls les administrateurs**
- **Sélectionner des rôles spécifiques** (ex. Administrateurs, Gestionnaires, Consultants)

Règles :

- Un **super-admin** doit pouvoir accéder à tous les documents de l’organisation (accès garanti).
- Un **administrateur** peut **modifier les accès après l’upload** (gestion des partages).
- Les accès sont stockés sous forme de partages explicites (DEK chiffrée par destinataire) afin de permettre le déchiffrement côté client sans exposer la DEK en clair.

#### 3.3.2 Consultation intégrée (sans téléchargement)

Le client permet la lecture directe dans l’application pour réduire les fuites accidentelles :

- **PDF** : rendu intégré
- **Images** : rendu intégré
- **Office** : aperçu intégré des formats modernes **DOCX / XLSX / PPTX** (lecture, sans modification)

### 3.4 Journal d’audit

- Enregistrement des événements significatifs (actions sur documents, organisation, etc.).
- **Consultation filtrée par membre** lorsque l’utilisateur a les droits nécessaires.
- Possibilité de représenter le scénario dans un **diagramme de séquence** (client → API → base).

### 3.5 Sécurité et préférences

- Mode **strict** configurable au niveau **organisation**.
- **Préférences individuelles** lorsque le produit les prévoit, avec **messages d’avertissement** si elles divergent de la politique organisation.
- Synchronisation ou stockage local chiffré des préférences sensibles selon l’implémentation client (web).

### 3.6 Profil utilisateur

- **Photo de profil** (représentation en base64 côté API / modèle `Utilisateur`).
- Informations nécessaires aux écrans de détail membre.

---

## 4. Exigences non fonctionnelles

### 4.1 Sécurité

- Principe du **moindre privilège** pour les rôles et endpoints.
- **Jamais** d’exposition des clés de chiffrement ou des identifiants MinIO dans le front hors mécanismes prévus (tokens à durée limitée, politique CORS, HTTPS).
- Traçabilité : **journal** exploitable pour audit interne.

### 4.2 Performance et disponibilité

- API stateless derrière un reverse proxy ; montée en charge par réplication des instances (hors scope développement si non déployé).

### 4.3 Maintenabilité

- Modèle de données documenté (DCL à jour).
- Tests automatisés sur les services et contrôleurs critiques (régression).

---

## 5. Architecture technique de référence

| Couche | Technologie |
|--------|-------------|
| Frontend | Flutter (web), services d’auth dédiés |
| Backend | Spring Boot, Spring Security OAuth2 Resource Server |
| Identité | Keycloak |
| Fichiers | MinIO |
| Base de données | (selon configuration du projet : PostgreSQL ou autre) |

---

## 6. Livrables attendus (projet L3 / PFC)

- Code source application + configuration d’exemple.
- **Diagrammes UML** : classes (DCL), cas d’utilisation (dont extensions), séquences (inscription, journal OAuth).
- **Documentation** : présent cahier des charges, note de **conformité / écarts** vis-à-vis du document pédagogique initial.
- Manuel utilisateur court (écrans principaux).

---

## 7. Critères d’acceptation (synthèse)

- Un utilisateur peut se connecter via Keycloak et accéder aux fonctionnalités prévues pour son rôle.
- Les documents portent nature, statut et métadonnées de chiffrement/ intégrité cohérentes avec le backend.
- Le journal est consultable avec filtre membre lorsque applicable.
- La visibilité d’un document en organisation est respectée (privé / tous / admins / rôles), avec super-admin toujours autorisé.
- L’application permet la consultation intégrée des formats PDF / images / Office modernes (DOCX/XLSX/PPTX) sans forcer le téléchargement.
- Les diagrammes et ce cahier des charges décrivent l’état réel du produit sans contradiction majeure avec le code.

---

*Version complète — à compléter par l’équipe (dates, version, stack exacte de déploiement).*
