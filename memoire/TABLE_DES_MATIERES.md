# MÉMOIRE DE PROJET DE FIN D'ÉTUDES
## Coffre-Fort Numérique Sécurisé - Zero-Knowledge

---

## TABLE DES MATIÈRES COMPLÈTE

### Page de garde et préliminaires
- [00_page_garde_et_preliminaires.md](00_page_garde_et_preliminaires.md) - Page de garde, résumé, remerciements

### Introduction
- [01_introduction_generale.md](01_introduction_generale.md) - Contexte, problématique, objectifs du projet

### Chapitre 1 : Contexte et Fondamentaux Théoriques
- [02_chapitre1_contexte_fondamentaux.md](02_chapitre1_contexte_fondamentaux.md) (920 lignes)
  - 1.1 État de l'art des solutions de stockage cloud
  - 1.2 Cryptographie appliquée
  - 1.3 Architecture Zero-Knowledge
  - 1.4 Authentification et autorisation
  - 1.5 Contrôle d'accès et audit

### Chapitre 2 : Conception et Architecture du Système
- [03_chapitre2_conception_architecture.md](03_chapitre2_conception_architecture.md) (1062 lignes)
  - 2.1 Analyse des besoins (MoSCoW)
  - 2.2 Architecture globale du système
  - 2.3 Flux de données Zero-Knowledge
  - 2.4 Modèle de données (12 entités)
  - 2.5 Choix technologiques justifiés
  - 2.6 Infrastructure de déploiement
  - 2.7 Structure des projets

### Chapitre 3 : Implémentation et Sécurité
- [04_chapitre3_implementation_securite.md](04_chapitre3_implementation_securite.md) (1305 lignes)
  - 3.1 Environnement de développement
  - 3.2 Implémentation du chiffrement côté client
  - 3.3 Gestion des clés (KeyManagerService)
  - 3.4 Implémentation backend (Spring Boot)
  - 3.5 Protections anti-fuite
  - 3.6 Journal d'audit
  - 3.7 Tests et résultats

### Chapitre 4 : DevSecOps et Audit de Sécurité
- [05_chapitre4_devsecops_audit.md](05_chapitre4_devsecops_audit.md) (579 lignes)
  - 4.1 Stratégie de tests DevSecOps
  - 4.2 Automatisation CI/CD
  - 4.3 Audit de sécurité complet
  - 4.4 Conformité réglementaire (RGPD, ANSSI)
  - 4.5 Gestion des vulnérabilités
  - 4.6 Monitoring et observabilité

### Conclusion Générale
- [06_conclusion_generale.md](06_conclusion_generale.md) (551 lignes)
  - Synthèse du projet
  - Objectifs atteints
  - Apports techniques et méthodologiques
  - Limitations et contraintes
  - Perspectives d'évolution
  - Impact attendu
  - Bilan personnel
  - Références bibliographiques (32 sources)
  - Annexes (Glossaire, Figures, Captures d'écran, Guide de déploiement)

---

## STATISTIQUES DU MÉMOIRE

| Section | Lignes | Pourcentage |
|---------|--------|-------------|
| Page de garde | ~50 | 1% |
| Introduction | ~200 | 4% |
| Chapitre 1 | 920 | 19% |
| Chapitre 2 | 1062 | 22% |
| Chapitre 3 | 1305 | 27% |
| Chapitre 4 | 579 | 12% |
| Conclusion | 551 | 11% |
| Annexes | ~150 | 3% |
| **TOTAL** | **~4817** | **100%** |

---

## RÉSULTATS CLÉS DU PROJET

### Tests
- ✅ **Backend** : 53/53 tests passés (100%)
- ✅ **Frontend** : 4/4 tests passés (100%)
- ✅ **Analyse statique** : No issues found

### Sécurité
- ✅ **Audit** : Score 95/100
- ✅ **Vulnérabilités critiques** : 0
- ✅ **Conformité RGPD** : 12/12 principes
- ✅ **Conformité ANSSI** : 10/10 recommandations

### Performance
- ⚡ **Chiffrement 10MB** : 380ms
- ⚡ **Réponse API (p95)** : 380ms
- ⚡ **Taille APK** : 57.3MB (sans R8)
- ⚡ **Bundle Web** : 12.3MB

---

## TECHNOLOGIES UTILISÉES

### Backend
- **Spring Boot 3.5.13** - Framework Java enterprise
- **Spring Security** - Authentification et autorisation
- **Spring Data JPA** - ORM pour PostgreSQL
- **Keycloak 22** - IAM OAuth2/OIDC
- **MinIO** - Stockage objet compatible S3
- **PostgreSQL 15** - Base de données relationnelle
- **JUnit 5** - Tests unitaires
- **Bucket4j** - Rate limiting

### Frontend
- **Flutter 3.38.7** - Framework multi-plateforme
- **Dart 3.10.7** - Langage de programmation
- **cryptography** - AES-256-GCM, X25519, Ed25519
- **flutter_secure_storage** - Stockage sécurisé
- **Provider** - State management
- **PDFX** - Visionneuse PDF
- **screen_protector** - Anti-capture d'écran

### Infrastructure
- **Docker Compose** - Orchestration de conteneurs
- **MailHog** - Serveur SMTP de test
- **GitHub Actions** - CI/CD (proposé)
- **Trivy** - Scan de vulnérabilités

---

## GUIDE DE LECTURE

### Pour le jury
1. Commencer par l'**Introduction générale** pour comprendre le contexte
2. Lire le **Chapitre 1** pour les fondamentaux théoriques
3. Consulter le **Chapitre 2** pour l'architecture
4. Parcourir le **Chapitre 3** pour voir l'implémentation concrète
5. Lire le **Chapitre 4** pour les résultats et l'audit
6. Terminer par la **Conclusion** pour le bilan et perspectives

### Pour les développeurs
1. **Chapitre 3** : Code source commenté (EncryptionService, KeyManagerService, DocumentController)
2. **Chapitre 2** : Architecture et modèle de données
3. **Annexe E** : Guide de déploiement rapide

### Pour les responsables sécurité
1. **Chapitre 1** : Preuve Zero-Knowledge, algorithmes cryptographiques
2. **Chapitre 4** : Audit complet, conformité RGPD/ANSSI
3. **Chapitre 3** : Protections anti-fuite, security headers

---

## COMMENT UTILISER CE MÉMOIRE

### Version numérique
- Ouvrir les fichiers `.md` dans un éditeur Markdown (VS Code, Typora, etc.)
- Navigation via les liens internes
- Recherche avec Ctrl+F

### Version PDF (à générer)
```bash
# Utiliser pandoc pour convertir en PDF
pandoc 00_page_garde_et_preliminaires.md \
       01_introduction_generale.md \
       02_chapitre1_contexte_fondamentaux.md \
       03_chapitre2_conception_architecture.md \
       04_chapitre3_implementation_securite.md \
       05_chapitre4_devsecops_audit.md \
       06_conclusion_generale.md \
       -o memoire_complet.pdf \
       --toc \
       --pdf-engine=xelatex \
       -V geometry:margin=2.5cm \
       -V mainfont="Times New Roman"
```

---

## CREDITS

**Auteur** : [Votre nom]  
**Encadrant pédagogique** : [Nom de l'encadrant]  
**Encadrant professionnel** : [Nom de l'encadrant]  
**Établissement** : [Nom de l'université/école]  
**Année universitaire** : 2025-2026  

---

**Repository du projet** : [Lien vers le repository Git]  
**Documentation technique** : [Lien vers la documentation]  

---

*Document généré le 28 avril 2026*
