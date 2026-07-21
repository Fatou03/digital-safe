package com.example.coffre_api.service;

import com.example.coffre_api.model.Dossier;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.repository.AccesDocumentRepository;
import com.example.coffre_api.repository.AccesDossierRepository;
import com.example.coffre_api.repository.DossierRepository;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class DossierService {

    private final DossierRepository dossierRepository;
    private final UtilisateurRoleOrganisationRepository utilisateurRoleOrganisationRepository;
    private final AccesDossierRepository accesDossierRepository;
    private final AccesDocumentRepository accesDocumentRepository;
    private final JournalService journalService;

    @Transactional
    public Dossier createDossier(String nom, UUID ownerId, UUID organisationId, UUID parentId) {
        Dossier dossier = new Dossier();
        dossier.setNom(nom);
        dossier.setOwnerId(ownerId);
        dossier.setOrganisationId(organisationId);
        dossier.setParentId(parentId);
        Dossier saved = dossierRepository.save(dossier);
        
        journalService.logAction(ownerId, "CREATE_DOSSIER", "Création du dossier : " + nom, organisationId, "SUCCESS", null, null);
        
        return saved;
    }

    @Transactional
    public Dossier ensureMemberRootDossier(Utilisateur member, UUID organisationId, UUID grantedBy) {
        Dossier dossier = dossierRepository
                .findByOrganisationIdAndOwnerIdAndParentIdIsNull(organisationId, member.getId())
                .orElseGet(() -> {
                    Dossier created = new Dossier();
                    created.setNom(memberFolderName(member));
                    created.setOwnerId(member.getId());
                    created.setOrganisationId(organisationId);
                    created.setParentId(null);
                    Dossier saved = dossierRepository.save(created);
                    journalService.logAction(
                            grantedBy,
                            "CREATE_MEMBER_DOSSIER",
                            "Creation automatique du dossier membre : " + saved.getNom(),
                            organisationId,
                            "SUCCESS",
                            null,
                            null
                    );
                    return saved;
                });

        return dossier;
    }

    private String memberFolderName(Utilisateur member) {
        String name = member.getNomComplet();
        if (name == null || name.isBlank()) {
            name = member.getEmail();
        }
        return name == null || name.isBlank() ? "Dossier membre" : name.trim();
    }

    public List<Dossier> listDossiersByOwner(UUID ownerId, UUID currentUserId, UUID parentId) {
        if (!ownerId.equals(currentUserId)) {
            throw new RuntimeException("Accès non autorisé aux dossiers personnels d'un autre utilisateur");
        }
        if (parentId == null) {
            return dossierRepository.findByOwnerIdAndParentIdIsNull(ownerId);
        } else {
            return dossierRepository.findByOwnerIdAndParentId(ownerId, parentId);
        }
    }

    @Transactional(readOnly = true)
    public List<Dossier> listDossiersByOrganisation(UUID organisationId, UUID currentUserId, UUID parentId, boolean mineOnly) {
        var membership = utilisateurRoleOrganisationRepository
                .findByOrganisation_IdAndUtilisateur_Id(organisationId, currentUserId)
                .orElse(null);
        if (membership == null) {
            throw new RuntimeException("Accès non autorisé aux dossiers de l'organisation");
        }
        List<Dossier> base = parentId == null
                ? dossierRepository.findByOrganisationIdAndParentIdIsNull(organisationId)
                : dossierRepository.findByOrganisationIdAndParentId(organisationId, parentId);

        if (mineOnly) {
            return base.stream()
                    .filter(d -> d.getOwnerId().equals(currentUserId))
                    .toList();
        }

        // Récupérer tous les IDs de dossiers partagés avec l'utilisateur (dans cette organisation)
        Set<UUID> sharedDossierIds = accesDossierRepository.findByUtilisateur_Id(currentUserId)
                .stream()
                .map(a -> a.getDossier())
                .filter(d -> organisationId.equals(d.getOrganisationId()))
                .map(Dossier::getId)
                .collect(java.util.stream.Collectors.toSet());

        // Inclure les parents (ancêtres) des dossiers / documents partagés, pour permettre la navigation
        Set<UUID> ancestorIds = new HashSet<>();
        Set<UUID> visited = new HashSet<>();

        // 1) ancêtres des dossiers partagés
        for (UUID sharedId : sharedDossierIds) {
            addAncestorsOfDossier(sharedId, organisationId, ancestorIds, visited);
        }

        // 2) ancêtres des dossiers contenant des documents partagés directement (document partagé sans dossier partagé)
        Set<UUID> dossierIdsFromSharedDocs = accesDocumentRepository.findByUtilisateurId(currentUserId)
                .stream()
                .map(a -> a.getDocument())
                .filter(doc -> organisationId.equals(doc.getOrganisationId()))
                .map(doc -> doc.getDossierId())
                .filter(java.util.Objects::nonNull)
                .collect(java.util.stream.Collectors.toSet());

        for (UUID dossierIdFromDoc : dossierIdsFromSharedDocs) {
            ancestorIds.add(dossierIdFromDoc);
            addAncestorsOfDossier(dossierIdFromDoc, organisationId, ancestorIds, visited);
        }

        // Determine role-based visibility
        String role = membership.getRole().getNom();
        boolean isSuperAdmin = "ORG_SUPER_ADMIN".equals(role);
        boolean isConsultant = "ORG_CONSULTANT".equals(role);

        // Strict role-based filtering:
        // - Super-admin: sees ALL folders in organization
        // - Consultant: sees ONLY explicitly shared folders
        // - Manager/Admin: sees own + explicitly shared folders
        if (isSuperAdmin) {
            return base; // See everything
        }

        if (isConsultant) {
            // Only explicitly shared folders + their ancestors (navigation)
            return base.stream()
                    .filter(d -> sharedDossierIds.contains(d.getId()) || ancestorIds.contains(d.getId()))
                    .toList();
        }

        // Membre: own + shared + ancestors (navigation)
        return base.stream()
                .filter(d -> d.getOwnerId().equals(currentUserId) 
                        || sharedDossierIds.contains(d.getId())
                        || ancestorIds.contains(d.getId()))
                .toList();
    }

    private void addAncestorsOfDossier(
            UUID dossierId,
            UUID organisationId,
            Set<UUID> ancestorIds,
            Set<UUID> visited) {
        if (dossierId == null || visited.contains(dossierId)) {
            return;
        }
        visited.add(dossierId);
        Dossier dossier = dossierRepository.findById(dossierId).orElse(null);
        if (dossier == null || !organisationId.equals(dossier.getOrganisationId())) {
            return;
        }
        UUID parentId = dossier.getParentId();
        while (parentId != null && !visited.contains(parentId)) {
            visited.add(parentId);
            Dossier parent = dossierRepository.findById(parentId).orElse(null);
            if (parent == null || !organisationId.equals(parent.getOrganisationId())) {
                return;
            }
            ancestorIds.add(parent.getId());
            parentId = parent.getParentId();
        }
    }

    @Transactional
    public void deleteDossier(UUID dossierId, UUID userId) {
        Dossier dossier = dossierRepository.findById(dossierId)
                .orElseThrow(() -> new RuntimeException("Dossier non trouvé"));

        boolean isOwner = dossier.getOwnerId().equals(userId);
        boolean isOrgAdmin = false;
        if (dossier.getOrganisationId() != null) {
            isOrgAdmin = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(dossier.getOrganisationId(), userId)
                    .map(uro -> uro.getRole().getNom().contains("ADMIN"))
                    .orElse(false);
        }

        if (!isOwner && !isOrgAdmin) {
            journalService.logAction(userId, "DELETE_DOSSIER", "Tentative de suppression non autorisée du dossier : " + dossier.getNom(), dossier.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé pour la suppression du dossier");
        }

        dossierRepository.deleteById(dossierId);
        journalService.logAction(userId, "DELETE_DOSSIER", "Suppression du dossier : " + dossier.getNom(), dossier.getOrganisationId(), "SUCCESS", null, null);
    }

    @Transactional
    public Dossier renameDossier(UUID dossierId, String nouveauNom, UUID userId) {
        Dossier dossier = dossierRepository.findById(dossierId)
                .orElseThrow(() -> new RuntimeException("Dossier non trouvé"));

        boolean isOwner = dossier.getOwnerId().equals(userId);
        boolean isOrgAdmin = false;
        if (dossier.getOrganisationId() != null) {
            isOrgAdmin = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(dossier.getOrganisationId(), userId)
                    .map(uro -> {
                        String role = uro.getRole().getNom();
                        return "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role) || "ORG_MANAGER".equals(role);
                    })
                    .orElse(false);
        }

        if (!isOwner && !isOrgAdmin) {
            journalService.logAction(userId, "RENAME_DOSSIER", "Tentative de renommage non autorisée du dossier : " + dossier.getNom(), dossier.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé pour renommer le dossier");
        }

        String ancienNom = dossier.getNom();
        dossier.setNom(nouveauNom);
        Dossier saved = dossierRepository.save(dossier);
        journalService.logAction(userId, "RENAME_DOSSIER", "Renommage du dossier : " + ancienNom + " -> " + nouveauNom, dossier.getOrganisationId(), "SUCCESS", null, null);
        return saved;
    }

    public Dossier getDossier(UUID dossierId) {
        return dossierRepository.findById(dossierId)
                .orElseThrow(() -> new RuntimeException("Dossier non trouvé"));
    }

    /**
     * Déplacer un dossier vers un autre dossier parent.
     * Vérifie les permissions et évite les cycles (un dossier ne peut pas être déplacé dans un de ses sous-dossiers).
     */
    @Transactional
    public Dossier moveDossier(UUID dossierId, UUID newParentId, UUID userId) {
        Dossier dossier = dossierRepository.findById(dossierId)
                .orElseThrow(() -> new RuntimeException("Dossier non trouvé"));

        // Vérifier les permissions
        boolean isOwner = dossier.getOwnerId().equals(userId);
        boolean isOrgAdmin = false;
        if (dossier.getOrganisationId() != null) {
            isOrgAdmin = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(dossier.getOrganisationId(), userId)
                    .map(uro -> {
                        String role = uro.getRole().getNom();
                        return "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role) || "ORG_MANAGER".equals(role);
                    })
                    .orElse(false);
        }

        if (!isOwner && !isOrgAdmin) {
            journalService.logAction(userId, "MOVE_DOSSIER", "Tentative de déplacement non autorisée du dossier : " + dossier.getNom(), dossier.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé pour déplacer le dossier");
        }

        // Si nouveau parent spécifié, vérifier qu'il existe et qu'il n'y a pas de cycle
        if (newParentId != null) {
            Dossier newParent = dossierRepository.findById(newParentId)
                    .orElseThrow(() -> new RuntimeException("Dossier parent cible non trouvé"));

            // Vérifier que le nouveau parent appartient à la même organisation ou au même propriétaire
            if (!dossier.getOrganisationId().equals(newParent.getOrganisationId())) {
                throw new RuntimeException("Impossible de déplacer le dossier vers une organisation différente");
            }

            // Vérifier qu'il n'y a pas de cycle: le nouveau parent ne doit pas être un sous-dossier du dossier à déplacer
            if (isDescendantOrSelf(newParentId, dossierId)) {
                throw new RuntimeException("Impossible de déplacer un dossier dans l'un de ses propres sous-dossiers");
            }

            // Vérifier les permissions sur le nouveau parent
            boolean canAccessNewParent = newParent.getOwnerId().equals(userId) || isOrgAdmin;
            if (!canAccessNewParent) {
                boolean hasAccess = accesDossierRepository
                        .findByDossier_IdAndUtilisateur_Id(newParentId, userId)
                        .isPresent();
                if (!hasAccess) {
                    throw new RuntimeException("Accès non autorisé au dossier parent cible");
                }
            }
        }

        // Effectuer le déplacement
        UUID oldParentId = dossier.getParentId();
        dossier.setParentId(newParentId);
        Dossier saved = dossierRepository.save(dossier);

        String source = oldParentId == null ? "racine" : oldParentId.toString();
        String target = newParentId == null ? "racine" : newParentId.toString();
        journalService.logAction(userId, "MOVE_DOSSIER", 
                "Déplacement du dossier : " + dossier.getNom() + " de " + source + " vers " + target, 
                dossier.getOrganisationId(), "SUCCESS", null, null);
        
        return saved;
    }

    /**
     * Vérifier si potentialDescendant est un descendant (ou égal à) ancestorId
     */
    private boolean isDescendantOrSelf(UUID potentialDescendant, UUID ancestorId) {
        UUID current = potentialDescendant;
        while (current != null) {
            if (current.equals(ancestorId)) {
                return true;
            }
            Dossier currentDossier = dossierRepository.findById(current).orElse(null);
            if (currentDossier == null) {
                break;
            }
            current = currentDossier.getParentId();
        }
        return potentialDescendant.equals(ancestorId);
    }
}
