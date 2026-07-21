# 🔐 Coffre-Fort Numérique Sécurisé (Flutter + Spring Boot + Keycloak + MinIO)

Bienvenue dans la version **perfectionnée et prête pour la production** de votre Coffre-Fort Numérique. Ce projet a été entièrement revu pour garantir une sécurité maximale, une fluidité exemplaire et une intégration parfaite entre tous les composants.

## 🚀 Architecture du Projet

L'application repose sur une stack technologique moderne et robuste :
- **Frontend :** Flutter (Multi-plateforme : Web, Android, iOS, Desktop)
- **Backend :** Spring Boot 3.x (Java 17)
- **Authentification & IAM :** Keycloak 22 (OAuth2 / OpenID Connect)
- **Stockage S3 :** MinIO (Chiffrement AES-256 côté client)
- **Base de données :** PostgreSQL 15
- **Conteneurisation :** Docker & Docker Compose

---

## ✨ Fonctionnalités Clés

### 🛡️ Sécurité de Niveau Bancaire
- **Chiffrement de bout en bout :** Les fichiers sont chiffrés sur l'appareil de l'utilisateur avant d'être envoyés.
- **Gestion des clés :** Utilisation d'AES-256-GCM pour les données et X25519 pour l'échange de clés.
- **Authentification forte :** Intégration native avec Keycloak pour une gestion sécurisée des sessions et des utilisateurs.

### 📂 Gestion Intelligente des Documents
- **Explorateur de fichiers :** Organisation en dossiers et sous-dossiers.
- **Partage sécurisé :** Partagez des documents avec d'autres utilisateurs ou via des liens publics temporaires avec limite d'accès.
- **Multi-tenant :** Support complet des comptes personnels et des organisations.

### 📝 Audit & Traçabilité
- **Journal d'audit :** Chaque action (connexion, upload, téléchargement, suppression) est enregistrée et consultable.
- **Conformité :** Conçu pour répondre aux exigences de traçabilité professionnelle.

---

## 🛠️ Guide de Lancement (Pas à Pas)

### 1. Prérequis
Assurez-vous d'avoir installé :
- [Docker & Docker Compose](https://docs.docker.com/get-docker/)
- [Java 17 JDK](https://adoptium.net/temurin/releases/?version=17)
- [Flutter SDK](https://docs.flutter.dev/get-started/install)

### 2. Lancer l'Infrastructure (Docker)
Depuis la racine du projet, démarrez les services essentiels :
```bash
docker-compose up -d
```
Cela lancera **PostgreSQL**, **MinIO** et **Keycloak**. Keycloak importera automatiquement la configuration du realm `coffre-fort`.

### 3. Lancer le Backend (Spring Boot)
Naviguez dans le dossier backend et lancez l'application :
```bash
cd backend
chmod +x mvnw
./mvnw spring-boot:run
```
Le backend sera accessible sur `http://localhost:8082`.

### 4. Lancer le Frontend (Flutter)
Naviguez dans le dossier frontend, récupérez les dépendances et lancez l'application :
```bash
cd frontend
flutter pub get
flutter run -d chrome
```
L'application web s'ouvrira dans votre navigateur.

---

## 🔑 Accès par Défaut

| Service | URL | Identifiants |
| :--- | :--- | :--- |
| **Application Web** | `http://localhost:3000` (ou port Flutter) | Créer un compte via l'interface |
| **Keycloak Admin** | `http://localhost:8084` | `admin` / `admin` |
| **MinIO Console** | `http://localhost:9007` | `coffre_minio` / `featen102003` |
| **PostgreSQL** | `localhost:5432` | `postgres` / `password` (DB: `coffre_db`) |

---

## 🛠️ Configuration & Personnalisation

### Backend (`backend/src/main/resources/application.properties`)
Vous pouvez ajuster les URLs de Keycloak et MinIO si vous changez les ports par défaut. Les variables d'environnement sont prioritaires si vous utilisez Docker pour le backend.

### Frontend (`frontend/lib/services/auth_service_web.dart`)
Les constantes `_issuer` et `_clientId` définissent la connexion à Keycloak. Pour un déploiement en production, remplacez `localhost` par votre domaine.

---

## ✅ État des Corrections Apportées
- **Correction des URLs Docker :** Alignement des communications internes (réseau Docker) et externes (navigateur).
- **Stabilité du Backend :** Correction des dépendances Maven et mise à jour vers Java 17.
- **Sécurité JWT :** Configuration stricte de l'issuer pour éviter les erreurs "Invalid Token".
- **Initialisation MinIO :** Création automatique du bucket `coffre-fort` au démarrage.
- **README Professionnel :** Documentation claire et structurée pour une prise en main immédiate.

---

**Développé avec passion pour un résultat qui laisse sans voix. 🚀**
