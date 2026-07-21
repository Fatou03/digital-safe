# Conformité sécurité et évolutions par rapport au document de référence

Ce document croise le cahier pédagogique **Coffre Fort Numérique Sécurisé (L3)** (extrait texte du `.docx`), l’implémentation actuelle du projet, et les diagrammes mis à jour.

## 1. Principes du document de référence (résumé)

Le document L3 décrit notamment :

- Authentification forte, gestion des rôles et permissions.
- Chiffrement : clés maîtres (KEK), clés de données (DEK), dérivation (PBKDF2), stockage sécurisé des clés.
- Intégrité (HMAC sur métadonnées / fichiers).
- Coffre-fort logique par organisation, partage contrôlé, journal d’audit.
- Récupération de compte, politique de mots de passe, protection anti-brute force.

## 2. Ce que le projet implémente aujourd’hui

| Thème | Implémentation |
|--------|----------------|
| Authentification | **Keycloak** (OAuth2 / OpenID Connect) ; le backend Spring valide les **JWT** ; pas de mot de passe applicatif stocké en base pour la connexion principale. |
| Session | Rafraîchissement de session via **refresh_token** (endpoint backend dédié pour le web afin d’éviter les contraintes CORS). |
| Autorisation | Rôles et permissions côté **realm Keycloak** et contrôle d’accès dans les services Spring (organisation, documents, etc.). |
| Données sensibles | Entités `Document`, `Utilisateur`, `Organisation` avec champs de chiffrement / intégrité (DEK chiffré, IV, MAC, chemins MinIO, etc.) alignés sur le modèle du DCL. |
| Stockage fichiers | **MinIO** (chemins d’objets, pas d’exposition directe des secrets). |
| Journalisation | Entité **Journal** avec filtrage par membre (`utilisateurId` / requêtes API), traçabilité des actions. |
| Préférences | Mode strict organisation vs **préférences individuelles** (copie locale chiffrée côté client web quand applicable). |
| Profil | **Photo de profil** (`avatarBase64` côté API). |
| Documents | **Nature** de document (dont libellé personnalisé pour « Autre »), **statuts** (`ACTIVE`, `ARCHIVED`, `DELETED`), tri et affichage côté UI. |
| Consultation | Lecture intégrée dans l’application : **PDF**, **images**, et aperçu Office **DOCX/XLSX/PPTX** (réduction du besoin de téléchargement). |
| Partage/Visibilité | Visibilité à l’upload (privé / tous / admins / rôles). Partage explicite avec **DEK chiffrée par destinataire** ; super-admin toujours autorisé ; admin peut modifier les accès après upload. |

## 3. Écarts ou nuances par rapport au document L3 « pur »

| Sujet | Observation |
|--------|-------------|
| KEK / PBKDF2 côté serveur | Le document détaille une dérivation KEK à partir d’un mot de passe utilisateur. L’app actuelle s’appuie sur **Keycloak** pour l’identité ; la dérivation KEK/PBKDF2 peut être partiellement ou entièrement portée **côté client** ou adaptée au flux OAuth — à documenter précisément dans une fiche d’architecture crypto si un audit formel est requis. |
| Récupération de compte | La réinitialisation de mot de passe est orchestrée par l’application : token de reset côté API + mise à jour du mot de passe via API admin Keycloak (sans dépendre d’un flux UI Keycloak). |
| Anti-brute force | En partie délégué à **Keycloak** (politiques de verrouillage / rate limiting) plutôt qu’à une couche applicative dédiée. |
| Diagrammes UML | Les anciens diagrammes montraient parfois des tables `Role` / `Permission` en base : le modèle runtime actuel privilégie les **rôles realm** et la logique métier dans le code ; le **DCL** a été harmonisé avec les entités réelles. |
| Visibilité fine | Le document L3 évoque des permissions ; l’implémentation actuelle ajoute une couche de **visibilité** à l’upload, avec partages explicites (DEK par destinataire) afin de rester compatible avec le chiffrement côté client. |

## 4. Évolutions récentes à mentionner dans tout livrable (PFC)

- Journal **par membre** (filtrage API + affichage).
- **OAuth2** documenté dans une séquence dédiée (`sequence_journal_membre_oauth.drawio`).
- **Nature « Autre »** avec libellé libre ; tri des documents.
- **Avatar** et fiche membre enrichie.
- **Paramètres de sécurité** : cohérence mode organisation / préférences individuelles avec avertissements UX.
- Consultation intégrée des formats Office modernes (DOCX/XLSX/PPTX).
- Visibilité fine à l’upload (privé / tous / admins / rôles) + gestion des accès document (admin/super-admin).
- Journal : vocabulaire UX différencié entre coffre personnel et organisation (pas d’actions “membre” côté particulier).

## 5. Recommandations pour un rapport L3

1. Joindre ce fichier et le **cahier des charges** révisé.
2. Pour la soutenance, expliquer clairement la **chaîne de confiance** : navigateur → Keycloak → API → base / MinIO.
3. Si le jury attend une conformité stricte au document crypto du `.docx`, ajouter un paragraphe « **Cartographie document L3 → modules du code** » avec les fichiers Java/Dart concernés.

*Document généré pour le dépôt `nouveaucoffre` — à adapter avec vos noms d’équipe et la date de rendu.*
