package com.example.coffre_api.service;

import com.example.coffre_api.dto.UpdateMemberRoleRequest;
import com.example.coffre_api.model.Role;
import com.example.coffre_api.model.UtilisateurRoleOrganisation;
import com.example.coffre_api.repository.RoleRepository;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
@RequiredArgsConstructor
public class OrganisationMemberService {

    private final UtilisateurRoleOrganisationRepository uroRepository;
    private final RoleRepository roleRepository;
    private final InscriptionService inscriptionService;
    private final JournalService journalService;

    public void assertCanManageOrganisation(UUID organisationId, UUID actorId) {
        String role = getRoleNomInOrganisation(organisationId, actorId);
        if (role == null) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Acces non autorise a l'organisation");
        }
        if (!"ORG_SUPER_ADMIN".equals(role) && !"ORG_ADMIN".equals(role)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Seuls le super-admin et l'admin organisation peuvent gerer les membres"
            );
        }
    }

    @Cacheable(value = "userRoles", key = "#organisationId + '-' + #utilisateurId")
    public String getRoleNomInOrganisation(UUID organisationId, UUID utilisateurId) {
        return uroRepository.findByOrganisation_IdAndUtilisateur_Id(organisationId, utilisateurId)
                .map(uro -> uro.getRole().getNom())
                .orElse(null);
    }

    public void assertCurrentUserInOrganisation(UUID organisationId, UUID actorId) {
        if (getRoleNomInOrganisation(organisationId, actorId) == null) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Acces non autorise a cette organisation");
        }
    }

    /** Super-admin, admin ou gestionnaire : audit par membre. */
    public boolean canViewMemberJournal(UUID organisationId, UUID actorId) {
        String role = getRoleNomInOrganisation(organisationId, actorId);
        if (role == null) {
            return false;
        }
        return "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role) || "ORG_MANAGER".equals(role);
    }

    public boolean canViewOrganisationMembers(UUID organisationId, UUID actorId) {
        return canViewMemberJournal(organisationId, actorId);
    }

    @CacheEvict(value = "userRoles", key = "#organisationId + '-' + #memberUserId")
    @Transactional
    public void updateMemberRole(UUID organisationId, UUID memberUserId, UpdateMemberRoleRequest request, UUID actorId) {
        assertCanManageOrganisation(organisationId, actorId);
        String actorRole = getRoleNomInOrganisation(organisationId, actorId);
        if ("ORG_ADMIN".equals(actorRole) && "ORG_SUPER_ADMIN".equals(request.getRoleNom())) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Un administrateur ne peut pas attribuer le role super-admin"
            );
        }
        Role newRole = roleRepository.findByNom(request.getRoleNom())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Role inconnu"));
        if (!isOrganisationRole(newRole.getNom())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Role non valide pour un membre d'organisation");
        }

        UtilisateurRoleOrganisation uro = uroRepository.findByOrganisation_IdAndUtilisateur_Id(organisationId, memberUserId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Membre introuvable dans cette organisation"));

        if ("ORG_ADMIN".equals(actorRole) && "ORG_SUPER_ADMIN".equals(uro.getRole().getNom())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Impossible de modifier le super-admin");
        }

        long superAdmins = uroRepository.findByOrganisation_Id(organisationId).stream()
                .filter(u -> "ORG_SUPER_ADMIN".equals(u.getRole().getNom()))
                .count();
        if ("ORG_SUPER_ADMIN".equals(uro.getRole().getNom())
                && !"ORG_SUPER_ADMIN".equals(request.getRoleNom())
                && superAdmins <= 1) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "L'organisation doit conserver au moins un super-admin"
            );
        }

        uro.setRole(newRole);
        uro.setAssignedBy(actorId);
        uroRepository.save(uro);

        inscriptionService.syncKeycloakRealmRoleForUtilisateur(memberUserId);

        journalService.logAction(
                actorId,
                "ORG_ROLE_UPDATE",
                "Changement de role du membre " + memberUserId + " vers " + newRole.getNom(),
                organisationId,
                "SUCCESS",
                null,
                null
        );
    }

    @CacheEvict(value = "userRoles", key = "#organisationId + '-' + #memberUserId")
    @Transactional
    public void removeMember(UUID organisationId, UUID memberUserId, UUID actorId) {
        assertCanManageOrganisation(organisationId, actorId);
        String actorRole = getRoleNomInOrganisation(organisationId, actorId);

        if (memberUserId.equals(actorId)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vous ne pouvez pas vous retirer vous-meme (contactez un autre admin)");
        }

        UtilisateurRoleOrganisation uro = uroRepository.findByOrganisation_IdAndUtilisateur_Id(organisationId, memberUserId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Membre introuvable"));

        if ("ORG_ADMIN".equals(actorRole) && "ORG_SUPER_ADMIN".equals(uro.getRole().getNom())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Impossible de revoquer le super-admin");
        }

        long superAdmins = uroRepository.findByOrganisation_Id(organisationId).stream()
                .filter(u -> "ORG_SUPER_ADMIN".equals(u.getRole().getNom()))
                .count();
        if ("ORG_SUPER_ADMIN".equals(uro.getRole().getNom()) && superAdmins <= 1) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST,
                    "Impossible de retirer le dernier super-admin de l'organisation"
            );
        }

        uroRepository.delete(uro);
        inscriptionService.syncKeycloakRealmRoleForUtilisateur(memberUserId);

        journalService.logAction(
                actorId,
                "ORG_MEMBER_REMOVE",
                "Retrait du membre " + memberUserId + " de l'organisation",
                organisationId,
                "SUCCESS",
                null,
                null
        );
    }

    private static boolean isOrganisationRole(String nom) {
        return "ORG_SUPER_ADMIN".equals(nom)
                || "ORG_ADMIN".equals(nom)
                || "ORG_MANAGER".equals(nom)
                || "ORG_CONSULTANT".equals(nom);
    }
}
