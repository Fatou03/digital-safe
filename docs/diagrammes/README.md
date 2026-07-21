# Diagrammes UML (draw.io)

## Fichiers

| Fichier | Contenu |
|---------|---------|
| `DCL.drawio.html` | Diagramme de classes aligné sur le modèle actuel (avatar, nature de document, statuts, champs crypto/MinIO). |
| `useCase.drawio.html` | Cas d’utilisation (original enrichi côté notes). |
| `Diagramme_sequence_01.drawio.html` | Séquence inscription / création org (référence). |
| `use_case_extensions.drawio` | Cas d’utilisation **complémentaires** : journal par membre, préférences individuelles, nature « Autre », tri, photo de profil. |
| `sequence_journal_membre_oauth.drawio` | Séquence **consultation journal** avec OAuth2 / API / base. |
| `sequence_upload_visibilite.md` | Séquence (Mermaid) : upload chiffré + choix de visibilité + création des accès (DEK chiffrée par destinataire). |

Ouvrir les `.html` dans un navigateur (éditeur draw.io intégré) ou importer les `.drawio` dans [diagrams.net](https://app.diagrams.net/).

## Rendu « complet » (PNG / PDF)

1. Ouvrir le fichier dans diagrams.net.
2. **Fichier → Exporter sous…** → PNG ou PDF (bordure et fond selon besoin).

Les diagrammes sont au format XML draw.io ; aucun moteur de rendu n’est embarqué dans le dépôt au-delà de la page HTML d’édition.
