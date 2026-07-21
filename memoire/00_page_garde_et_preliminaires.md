# COFFRE-FORT NUMÉRIQUE SÉCURISÉ

## Système de Stockage et Partage de Documents avec Chiffrement de Bout en Bout et Architecture Zero-Knowledge

---

### Projet Opérationnel de Fin de Cycle

**Licence 3 en Génie Logiciel**

---

**Présenté par :**

[Nom Étudiant 1]  
[Nom Étudiant 2]  
[Nom Étudiant 3]

**Encadré par :**

[Nom de l'Encadreur]  
Prof. [Titre]

---

**Année Académique 2025/2026**

---

## Page de Garde (À formater en PDF)

```
┌────────────────────────────────────────────────────────┐
│                                                        │
│           RÉPUBLIQUE DU SÉNÉGAL                         │
│         Un Peuple - Un But - Une Foi                   │
│                                                        │
│   MINISTÈRE DE L'ENSEIGNEMENT SUPÉRIEUR,                │
│   DE LA RECHERCHE ET DE L'INNOVATION                   │
│                                                        │
│            UNIVERSITÉ [VOTRE UNIVERSITÉ]                │
│                                                        │
│     U.F.R SCIENCES ET TECHNOLOGIE                      │
│     DÉPARTEMENT D'INFORMATIQUE                         │
│                                                        │
│                                                        │
│                                                        │
│   ╔══════════════════════════════════════════════╗     │
│   ║                                              ║     │
│   ║    COFFRE-FORT NUMÉRIQUE SÉCURISÉ            ║     │
│   ║                                              ║     │
│   ║  Système de Stockage et Partage de           ║     │
│   ║  Documents avec Chiffrement de Bout         ║     │
│   ║  en Bout et Architecture Zero-Knowledge      ║     │
│   ║                                              ║     │
│   ╚══════════════════════════════════════════════╝     │
│                                                        │
│                                                        │
│   Présenté par :                                      │
│   - [Étudiant 1]                                      │
│   - [Étudiant 2]                                      │
│   - [Étudiant 3]                                      │
│                                                        │
│   Encadré par :                                       │
│   [Nom Encadreur]                                     │
│                                                        │
│                                                        │
│   Année Académique 2025/2026                          │
│                                                        │
└────────────────────────────────────────────────────────┘
```

---

# DÉDICACES

*Nous dédions ce travail à :*

**À nos parents,**  
Pour leur amour inconditionnel, leurs sacrifices silencieux et leurs prières constantes.  
Votre soutien indéfectible a été le pilier de notre réussite.

**À nos frères et sœurs,**  
Pour vos encouragements et votre compréhension durant nos longues heures de travail.

**À nos amis,**  
Qui ont su nous remotiver dans les moments de doute et célébrer avec nous chaque avancée.

**À nos enseignants,**  
Qui ont transmis leur savoir avec passion et nous ont guidés vers l'excellence académique.

**À la promotion Licence 3 Génie Logiciel 2025/2026,**  
Pour cette belle aventure humaine et académique partagée ensemble.

---

# REMERCIEMENTS

Au terme de ce travail, nous tenons à exprimer notre profonde gratitude à toutes les personnes qui ont contribué, de près ou de loin, à la réalisation de ce projet.

**Nous remercions tout particulièrement :**

**Notre encadreur, M./Mme [Nom],**  
Pour sa disponibilité, ses conseils avisés et son accompagnement méthodologique tout au long de ce projet. Votre rigueur scientifique et votre exigence nous ont permis de dépasser nos limites et de produire un travail de qualité.

**L'ensemble du corps professoral du Département d'Informatique,**  
Pour la richesse des enseignements dispensés durant ces trois années de licence. Vous avez posé les fondations théoriques et pratiques sur lesquelles repose ce projet.

**Nos camarades de promotion,**  
Pour les échanges fructueux, l'entraide et l'émulation intellectuelle qui ont jalonné notre parcours universitaire.

**Les professionnels du domaine de la cybersécurité,**  
Qui, par leurs conférences, articles et retours d'expérience, nous ont éclairés sur les enjeux actuels de la protection des données.

**Enfin, nous remercions tous ceux qui, de manière directe ou indirecte, ont contribué à l'aboutissement de ce travail.**

---

# LISTE DES ABRÉVIATIONS

| Sigle | Signification |
|-------|---------------|
| AES | Advanced Encryption Standard |
| ANSSI | Agence Nationale de la Sécurité des Systèmes d'Information |
| API | Application Programming Interface |
| CSP | Content Security Policy |
| DEK | Data Encryption Key |
| E2E | End-to-End (de bout en bout) |
| ECDH | Elliptic Curve Diffie-Hellman |
| FLAG_SECURE | Drapeau de sécurité Android anti-capture d'écran |
| GCM | Galois/Counter Mode |
| HDS | Hébergement de Données de Santé |
| HKDF | HMAC-based Extract-and-Expand Key Derivation Function |
| IAM | Identity and Access Management |
| JWT | JSON Web Token |
| KEK | Key Encryption Key |
| MinIO | Serveur de stockage objet compatible S3 |
| NIST | National Institute of Standards and Technology |
| OAuth2 | Open Authorization 2.0 |
| OIDC | OpenID Connect |
| PBKDF2 | Password-Based Key Derivation Function 2 |
| PKCE | Proof Key for Code Exchange |
| RBAC | Role-Based Access Control |
| RGPD | Règlement Général sur la Protection des Données |
| RPO | Recovery Point Objective |
| RTO | Recovery Time Objective |
| SAST | Static Application Security Testing |
| TEE | Trusted Execution Environment |
| TLS | Transport Layer Security |
| UUID | Universally Unique Identifier |
| WORM | Write Once Read Many |

---

# LISTE DES FIGURES

- **Figure 1 :** Comparaison des modèles de sécurité cloud
- **Figure 2 :** Principe du chiffrement AES-256-GCM
- **Figure 3 :** Échange de clés ECDH avec X25519
- **Figure 4 :** Signature numérique avec Ed25519
- **Figure 5 :** Architecture Zero-Knowledge du coffre-fort
- **Figure 6 :** Flux OAuth2 avec PKCE
- **Figure 7 :** Hiérarchie des rôles RBAC
- **Figure 8 :** Architecture globale du système
- **Figure 9 :** Modèle hiérarchique des clés de chiffrement
- **Figure 10 :** Diagramme de classes UML
- **Figure 11 :** Diagramme de séquence - Inscription et finalisation
- **Figure 12 :** Diagramme de séquence - Upload de document
- **Figure 13 :** Arborescence du backend Spring Boot
- **Figure 14 :** Arborescence du frontend Flutter
- **Figure 15 :** Protections anti-fuite multi-plateformes
- **Figure 16 :** Filigrane dynamique avec traçabilité
- **Figure 17 :** Pipeline CI/CD DevSecOps
- **Figure 18 :** Infrastructure Docker Compose
- **Figure 19 :** Interface de connexion et d'inscription
- **Figure 20 :** Tableau de bord et explorateur de documents

---

# LISTE DES TABLEAUX

- **Tableau 1 :** Comparaison des solutions de stockage cloud
- **Tableau 2 :** Cryptographie symétrique vs asymétrique
- **Tableau 3 :** Conformité des algorithmes aux recommandations ANSSI
- **Tableau 4 :** Hiérarchie des rôles et permissions
- **Tableau 5 :** Besoins fonctionnels (priorisation MoSCoW)
- **Tableau 6 :** Besoins non fonctionnels
- **Tableau 7 :** Comparaison des technologies frontend
- **Tableau 8 :** Comparaison des technologies backend
- **Tableau 9 :** Modélisation des données - Entités principales
- **Tableau 10 :** Points d'entrée REST de l'API
- **Tableau 11 :** Configuration du rate limiting
- **Tableau 12 :** Journal d'audit - Actions tracées
- **Tableau 13 :** Résultats des tests unitaires backend
- **Tableau 14 :** Performances de chiffrement par taille de fichier
- **Tableau 15 :** Analyse de sécurité - Vulnérabilités identifiées
- **Tableau 16 :** Conformité RGPD et ANSSI
- **Tableau 17 :** Répartition des tâches de l'équipe

---

# RÉSUMÉ

Ce mémoire présente la conception et le développement d'un coffre-fort numérique sécurisé reposant sur une architecture Zero-Knowledge, garantissant que le serveur ne possède jamais les clés de déchiffrement des documents stockés. Face à l'augmentation exponentielle des fuites de données et aux limitations des solutions cloud traditionnelles en matière de confidentialité, notre système propose une approche de chiffrement de bout en bout où toutes les opérations cryptographiques sont effectuées côté client.

L'application combine plusieurs technologies de pointe : le chiffrement symétrique AES-256-GCM pour la confidentialité et l'authentification des fichiers, l'échange de clés X25519 basé sur les courbes elliptiques pour le partage sécurisé, et la signature numérique Ed25519 pour garantir l'intégrité et la non-répudiation des documents. L'authentification est assurée par le protocole OAuth2/OpenID Connect avec extension PKCE, implémenté via le serveur d'identité Keycloak.

Le système intègre un contrôle d'accès basé sur les rôles (RBAC) avec cinq niveaux de permissions adaptés aux besoins des particuliers et des organisations. Un journal d'audit complet trace toutes les actions utilisateur pour assurer la traçabilité et la conformité réglementaire. Des protections anti-fuite multi-plateformes (FLAG_SECURE sur Android, détection de capture sur iOS, Content Security Policy sur le web, filigrane dynamique) renforcent la sécurité contre les fuites involontaires ou malveillantes.

Développé avec Flutter pour le frontend multi-plateforme et Spring Boot 3.5.13 pour le backend, le système est déployé via Docker Compose avec PostgreSQL, MinIO et Keycloak. Les tests unitaires (20/20 backend, 4/4 frontend) et les tests d'intégration (47/47 endpoints) confirment la robustesse et la fiabilité de l'application.

**Mots-clés :** Coffre-fort numérique, Zero-Knowledge, Chiffrement de bout en bout, AES-256-GCM, X25519, Ed25519, OAuth2, PKCE, RBAC, Keycloak, Flutter, Spring Boot, Cybersécurité, Protection des données, RGPD.

---

# ABSTRACT

This thesis presents the design and development of a secure digital vault based on a Zero-Knowledge architecture, ensuring that the server never possesses the decryption keys for stored documents. In response to the exponential increase in data breaches and the limitations of traditional cloud solutions in terms of confidentiality, our system proposes an end-to-end encryption approach where all cryptographic operations are performed client-side.

The application combines several cutting-edge technologies: AES-256-GCM symmetric encryption for file confidentiality and authentication, X25519 elliptic curve-based key exchange for secure sharing, and Ed25519 digital signatures to guarantee document integrity and non-repudiation. Authentication is ensured by the OAuth2/OpenID Connect protocol with PKCE extension, implemented via the Keycloak identity server.

The system integrates Role-Based Access Control (RBAC) with five permission levels adapted to the needs of individuals and organizations. A comprehensive audit trail logs all user actions to ensure traceability and regulatory compliance. Multi-platform anti-leak protections (FLAG_SECURE on Android, capture detection on iOS, Content Security Policy on web, dynamic watermarking) enhance security against involuntary or malicious leaks.

Developed with Flutter for the multi-platform frontend and Spring Boot 3.5.13 for the backend, the system is deployed via Docker Compose with PostgreSQL, MinIO, and Keycloak. Unit tests (20/20 backend, 4/4 frontend) and integration tests (47/47 endpoints) confirm the robustness and reliability of the application.

**Keywords:** Digital vault, Zero-Knowledge, End-to-end encryption, AES-256-GCM, X25519, Ed25519, OAuth2, PKCE, RBAC, Keycloak, Flutter, Spring Boot, Cybersecurity, Data protection, GDPR.
