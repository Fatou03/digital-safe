-- =====================================================
-- Script de nettoyage de la base PostgreSQL
-- À exécuter quand il y a désynchronisation entre
-- PostgreSQL et Keycloak
-- =====================================================

-- 1. Voir tous les utilisateurs existants
SELECT id, email, nom_complet, keycloak_id, type_compte 
FROM utilisateur 
ORDER BY created_at DESC;

-- 2. Pour nettoyer TOUTE la base (ATTENTION: irréversible!)
-- Décommentez les lignes ci-dessous si vous voulez tout supprimer:

-- BEGIN;
-- DELETE FROM acces_document;
-- DELETE FROM acces_dossier;
-- DELETE FROM document WHERE organisation_id IS NOT NULL;
-- DELETE FROM document WHERE organisation_id IS NULL;
-- DELETE FROM dossier WHERE organisation_id IS NOT NULL;
-- DELETE FROM dossier WHERE organisation_id IS NULL;
-- DELETE FROM utilisateur_role_organisation;
-- DELETE FROM key_derivation;
-- DELETE FROM utilisateur;
-- DELETE FROM organisation;
-- DELETE FROM journal_audit;
-- COMMIT;

-- 3. Pour supprimer un utilisateur spécifique (remplacez l'email):
-- DELETE FROM acces_document WHERE document_id IN (SELECT id FROM document WHERE owner_id = (SELECT id FROM utilisateur WHERE email = 'email@example.com'));
-- DELETE FROM document WHERE owner_id = (SELECT id FROM utilisateur WHERE email = 'email@example.com');
-- DELETE FROM dossier WHERE owner_id = (SELECT id FROM utilisateur WHERE email = 'email@example.com');
-- DELETE FROM utilisateur_role_organisation WHERE utilisateur_id = (SELECT id FROM utilisateur WHERE email = 'email@example.com');
-- DELETE FROM key_derivation WHERE utilisateur_id = (SELECT id FROM utilisateur WHERE email = 'email@example.com');
-- DELETE FROM utilisateur WHERE email = 'email@example.com';

-- 4. Compter les utilisateurs
SELECT count(*) as total_utilisateurs FROM utilisateur;
