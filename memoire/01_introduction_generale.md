# INTRODUCTION GÉNÉRALE

## I.1 Contexte et justification

La transformation numérique de notre société a entraîné une dématérialisation massive des documents sensibles. Qu'il s'agisse de documents d'identité, de dossiers médicaux, de contrats juridiques, de documents fiscaux ou de secrets industriels, la majorité des informations critiques sont désormais stockées sous format numérique. Selon une étude d'IDC (International Data Corporation) publiée en 2024, le volume mondial de données devrait atteindre 175 zettaoctets d'ici 2025, dont une part significative concerne des documents sensibles nécessitant une protection renforcée [1].

Parallèlement à cette croissance exponentielle, les menaces contre la confidentialité des données se multiplient. Le rapport IBM "Cost of a Data Breach Report 2024" révèle que le coût moyen d'une fuite de données s'élève à 4,45 millions de dollars USD, en hausse de 15% par rapport à 2020 [2]. Parmi les incidents les plus marquants des dernières années, on peut citer :

- **La fuite de données de santé HCA Healthcare (2023)** : 11 millions de dossiers patients compromis, incluant des informations médicales sensibles et des données d'identification personnelle [3].
- **La violation de Capital One (2019)** : 100 millions de clients affectés, avec exposition de numéros de sécurité sociale et de comptes bancaires [4].
- **Le scandale Equifax (2017)** : 147 millions de consommateurs impactés, dont des informations de crédit et des données biométriques [5].

Ces incidents mettent en lumière les limites des solutions de stockage cloud traditionnelles telles que Google Drive, Dropbox ou OneDrive. Bien que ces plateformes offrent une commodité indéniable, leur modèle de sécurité présente des vulnérabilités structurelles :

1. **Chiffrement côté serveur uniquement** : Les fournisseurs cloud détiennent les clés de chiffrement, ce qui leur permet techniquement d'accéder aux données de leurs utilisateurs. Cet accès peut être exploité suite à une réquisition judiciaire, une fuite interne ou une compromission du système.

2. **Confiance obligatoire envers le fournisseur** : L'utilisateur doit faire confiance au prestataire pour la protection de ses données, sans moyen technique de vérifier que cette confiance n'est pas trahie.

3. **Traçabilité insuffisante** : La plupart des solutions cloud ne fournissent pas de journal d'audit détaillé permettant de savoir qui a accédé à quel document, quand et dans quelles circonstances.

4. **Absence de contrôle d'accès granulaire** : Les modèles de permission binaires (propriétaire/lecteur) ne permettent pas de gérer finement les droits d'accès dans un contexte organisationnel complexe.

Face à ces constats, il devient impératif de concevoir des systèmes de stockage de documents sensibles qui placent la confidentialité absolue au cœur de leur architecture, tout en maintenant une ergonomie satisfaisante et en offrant des fonctionnalités avancées de gestion des accès et de traçabilité.

## I.2 Problématique

La question centrale qui guide ce projet de recherche et développement est la suivante :

> **Comment concevoir un système de stockage de documents sensibles qui garantisse une confidentialité absolue tout en offrant une ergonomie optimale et un contrôle d'accès granulaire, sans jamais compromettre les clés de chiffrement sur le serveur ?**

Cette problématique soulève plusieurs défis techniques majeurs :

- **Défi cryptographique** : Comment implémenter un chiffrement de bout en bout performant qui ne dégrade pas l'expérience utilisateur, même pour des fichiers volumineux ?
- **Défi architectural** : Comment concevoir une architecture Zero-Knowledge où le serveur stocke et transmet des données chiffrées sans jamais pouvoir les déchiffrer ?
- **Défi d'authentification** : Comment sécuriser l'accès au système tout en permettant une récupération de compte en cas d'oubli du mot de passe, sans créer de backdoor ?
- **Défi de partage** : Comment permettre le partage sécurisé de documents chiffrés entre utilisateurs sans exposer les clés de déchiffrement au serveur ?
- **Défi de conformité** : Comment garantir la conformité aux réglementations en vigueur (RGPD, ANSSI) tout en maintenant des performances acceptables ?

## I.3 Objectifs du projet

### Objectif général

Concevoir et développer un coffre-fort numérique multi-plateforme reposant sur une architecture Zero-Knowledge, permettant le stockage, le partage et la gestion de documents sensibles avec une confidentialité absolue garantie par des mécanismes cryptographiques robustes implémentés côté client.

### Objectifs spécifiques

**OS1 - Chiffrement client-side avec AES-256-GCM**  
Implémenter un chiffrement symétrique authentifié de bout en bout côté client, garantissant que les fichiers ne quittent jamais l'appareil de l'utilisateur en clair. Le mode GCM (Galois/Counter Mode) assure simultanément la confidentialité et l'intégrité des données.

**OS2 - Authentification OAuth2/OIDC avec PKCE**  
Intégrer un système d'authentification moderne basé sur les standards OAuth2 et OpenID Connect, avec l'extension PKCE (Proof Key for Code Exchange) pour prévenir les attaques par interception de code d'autorisation. Le serveur d'identité Keycloak assure la gestion des sessions et la validation des tokens JWT.

**OS3 - Contrôle d'accès RBAC à 5 rôles**  
Déployer un modèle de contrôle d'accès basé sur les rôles (Role-Based Access Control) avec cinq niveaux de permissions adaptés aux besoins des particuliers et des organisations : INDIVIDUAL, ORG_SUPER_ADMIN, ORG_ADMIN, ORG_MANAGER et ORG_CONSULTANT.

**OS4 - Journal d'audit complet et immuable**  
Implémenter un système de traçabilité enregistrant toutes les actions utilisateur (connexion, upload, download, partage, modification de rôles, etc.) avec horodatage, adresse IP et statut de l'action, consultable par les administrateurs pour assurer la conformité et la détection d'anomalies.

**OS5 - Protections anti-fuite multi-plateformes**  
Déployer des mécanismes de protection contre les fuites de données adaptés à chaque plateforme : FLAG_SECURE sur Android (blocage des captures d'écran), détection de capture sur iOS, Content Security Policy et désactivation des raccourcis clavier sensibles sur le web, filigrane dynamique avec traçabilité utilisateur.

**OS6 - Partage sécurisé avec wrapping X25519**  
Permettre le partage de documents chiffrés entre utilisateurs via un mécanisme de wrapping (encapsulation) de clés basé sur l'échange de clés X25519 (Elliptic Curve Diffie-Hellman sur Curve25519), garantissant que seul le destinataire autorisé peut déchiffrer le document.

**OS7 - Détection automatique de l'environnement**  
Implémenter un système de détection dynamique de l'environnement d'exécution (port, domaine, protocole) pour garantir le fonctionnement correct des liens d'invitation et de récupération de compte, indépendamment de l'environnement de déploiement (développement, staging, production).

**OS8 - Gestion robuste des erreurs et retry automatique**  
Développer un système de gestion d'erreurs utilisateur-friendly avec retry automatique et backoff exponentiel pour tolérer les micro-coupures réseau et améliorer la fiabilité perçue par l'utilisateur.

## I.4 Public cible

Le coffre-fort numérique s'adresse à deux catégories d'utilisateurs aux besoins distincts :

### Particuliers

Les utilisateurs individuels souhaitant sécuriser leurs documents personnels sensibles :
- **Documents d'identité** : Passeports, cartes d'identité, permis de conduire
- **Documents financiers** : Relevés bancaires, déclarations fiscales, contrats d'assurance
- **Documents de santé** : Dossiers médicaux, résultats d'analyses, ordonnances
- **Documents de propriété** : Titres de propriété, actes de naissance, diplômes
- **Données personnelles** : Photos privées, journaux intimes, mots de passe

**Besoins prioritaires** : Simplicité d'utilisation, confidentialité absolue, récupération de compte sécurisée, accès multi-plateforme.

### Organisations

Les entreprises, associations et administrations nécessitant une gestion sécurisée des documents confidentiels dans un contexte collaboratif :
- **Documents stratégiques** : Plans d'affaires, brevets, secrets industriels
- **Documents juridiques** : Contrats, accords de confidentialité, procès-verbaux
- **Documents RH** : Dossiers employés, contrats de travail, évaluations
- **Documents financiers** : Comptes, audits, rapports financiers
- **Documents réglementaires** : Politiques de conformité, certifications

**Besoins prioritaires** : Contrôle d'accès granulaire (RBAC), traçabilité complète (audit), gestion des rôles et permissions, partage sécurisé interne et externe, conformité réglementaire (RGPD, HDS).

## I.5 Méthodologie de travail

Le projet a été mené selon une méthodologie Agile/Scrum adaptée au contexte académique, structurée en cinq phases majeures sur une durée totale de 17 semaines :

### Phase 1 : Analyse des besoins (Semaines 1-2)
- Étude de l'existant et benchmark des solutions concurrentes
- Identification des besoins fonctionnels et non fonctionnels
- Rédaction du cahier des charges détaillé
- Définition de l'architecture générale

### Phase 2 : Conception (Semaines 3-5)
- Modélisation UML (cas d'utilisation, classes, séquence)
- Conception du modèle de clés cryptographiques
- Définition de l'architecture Zero-Knowledge
- Spécification de l'API REST
- Conception de la base de données

### Phase 3 : Développement (Semaines 6-13)
**Sprint 1 (Semaines 6-7)** : Authentification et gestion des utilisateurs  
**Sprint 2 (Semaines 8-9)** : Chiffrement client-side et upload de documents  
**Sprint 3 (Semaines 10-11)** : Partage sécurisé et RBAC  
**Sprint 4 (Semaines 12-13)** : Protections anti-fuite et journal d'audit

### Phase 4 : Tests et audit de sécurité (Semaines 14-15)
- Tests unitaires backend (JUnit 5) et frontend
- Tests d'intégration (collection Postman - 47 endpoints)
- Audit de sécurité interne (OWASP ZAP, analyse de dépendances)
- Mesures de performance (chiffrement, upload, download)
- Correction des vulnérabilités identifiées

### Phase 5 : Rédaction et finalisation (Semaines 16-17)
- Rédaction du mémoire
- Préparation de la soutenance
- Documentation technique et guides utilisateur

### Répartition des tâches au sein de l'équipe

| Membre | Rôle principal | Responsabilités |
|--------|----------------|-----------------|
| **Étudiant 1** | Développeur Frontend & Cryptographie | Interface Flutter, chiffrement AES-256-GCM, gestion des clés, protections anti-fuite, UX/UI |
| **Étudiant 2** | Développeur Backend & IAM | API Spring Boot, intégration Keycloak, RBAC, OAuth2/OIDC, Journal d'audit |
| **Étudiant 3** | Ingénieur Infrastructure & Tests | Docker Compose, MinIO, PostgreSQL, tests unitaires/intégration, audit sécurité, CI/CD |

**Tableau 17 :** Répartition des tâches de l'équipe

### Méthodologie Agile/Scrum

Le projet a suivi les principes Agile avec :
- **Sprints de 2 semaines** avec objectifs définis
- **Daily meetings** (15 minutes) pour synchroniser l'équipe
- **Revue de sprint** à la fin de chaque itération
- **Rétrospective** pour identifier les améliorations
- **Git Flow** pour la gestion des versions (branches feature, develop, main)

## I.6 Structure du document

Ce mémoire est structuré en quatre chapitres principaux, précédés d'une introduction générale et suivis d'une conclusion générale :

**Chapitre 1 : Contexte et Fondamentaux Théoriques**  
Ce chapitre pose les bases théoriques nécessaires à la compréhension du projet. Il présente l'état de l'art des solutions de stockage cloud, les concepts cryptographiques fondamentaux (AES-256-GCM, X25519, Ed25519), les principes de l'architecture Zero-Knowledge, les protocoles d'authentification OAuth2/OpenID Connect avec PKCE, et le contrôle d'accès basé sur les rôles (RBAC).

**Chapitre 2 : Conception et Architecture du Système**  
Ce chapitre détaille la conception technique du coffre-fort numérique. Il présente l'analyse des besoins fonctionnels et non fonctionnels, l'architecture globale en couches, le modèle hiérarchique des clés de chiffrement, la modélisation UML des données (diagramme de classes), les diagrammes de séquence des flux principaux, les choix technologiques justifiés, et l'infrastructure de déploiement avec Docker Compose.

**Chapitre 3 : Implémentation et Sécurité**  
Ce chapitre expose l'implémentation concrète du système. Il décrit l'environnement de développement et la structure des projets, l'implémentation détaillée du chiffrement côté client (Flutter), l'implémentation backend (Spring Boot) avec les contrôleurs REST et services métier, les protections anti-fuite multi-plateformes, le journal d'audit, et les résultats des tests unitaires, d'intégration et de performance.

**Chapitre 4 : DevSecOps et Audit de Sécurité**  
Ce chapitre présente l'intégration des pratiques DevSecOps dans le cycle de développement, la gestion des secrets et de la configuration, le monitoring et l'alerting, les résultats de l'audit de sécurité indépendant, la conformité aux réglementations RGPD et ANSSI, et le plan de reprise d'activité (PRA).

**Conclusion Générale**  
La conclusion synthétise les réalisations du projet, compare les objectifs initiaux aux résultats obtenus, identifie les limites actuelles du système, et propose des perspectives d'évolution à court, moyen et long terme.

**Bibliographie et Annexes**  
Le document se termine par une bibliographie complète (30+ références académiques et techniques) et des annexes détaillées incluant le guide d'installation, des extraits de la collection Postman, les scripts utilitaires, des captures d'écran de l'interface, et les diagrammes UML complets.

---

**Références du chapitre Introduction :**

[1] IDC. "The Digitization of the World From Edge to Core." IDC White Paper, 2024.  
[2] IBM Security. "Cost of a Data Breach Report 2024." IBM Corporation, 2024.  
[3] HCA Healthcare. "Data Security Incident Notification." 2023.  
[4] Capital One. "Capital One Agrees to Pay $80 Million Penalty for 2019 Data Breach." OCC Enforcement Action, 2020.  
[5] Federal Trade Commission. "Equifax to Pay $700 Million to Settle FTC Allegations." FTC Press Release, 2019.
