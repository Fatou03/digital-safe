package com.example.coffre_api.controller;

import com.example.coffre_api.dto.InvitationRequest;
import com.example.coffre_api.dto.UpdateMemberRoleRequest;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import com.example.coffre_api.service.InvitationService;
import com.example.coffre_api.service.OrganisationMemberService;
import com.example.coffre_api.service.SecurityService;
import com.example.coffre_api.service.JournalService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Base64;
import java.util.UUID;

@RestController
@RequestMapping("/api/organisations")
@RequiredArgsConstructor
public class OrganisationController {

    private final InvitationService invitationService;
    private final OrganisationMemberService organisationMemberService;
    private final SecurityService securityService;
    private final UtilisateurRoleOrganisationRepository utilisateurRoleOrganisationRepository;
    private final JournalService journalService;

    @PostMapping("/{organisationId}/invite")
    @ResponseStatus(HttpStatus.CREATED)
    public void inviterMembre(@PathVariable UUID organisationId,
                              @RequestBody InvitationRequest request) {
        UUID inviteurId = securityService.getCurrentUserId();
        organisationMemberService.assertCanManageOrganisation(organisationId, inviteurId);
        invitationService.inviterMembre(organisationId, request, inviteurId, null);
        // Log est déjà dans InvitationService
    }

    @PostMapping("/{organisationId}/members/{membreId}/resend-invitation")
    @ResponseStatus(HttpStatus.OK)
    public void renvoyerInvitation(@PathVariable UUID organisationId,
                                    @PathVariable UUID membreId) {
        UUID inviteurId = securityService.getCurrentUserId();
        organisationMemberService.assertCanManageOrganisation(organisationId, inviteurId);
        invitationService.renvoyerInvitation(organisationId, membreId, inviteurId, null);
    }

    @PatchMapping("/{organisationId}/members/{userId}/role")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void updateMemberRole(
            @PathVariable UUID organisationId,
            @PathVariable UUID userId,
            @Valid @RequestBody UpdateMemberRoleRequest request) {
        organisationMemberService.updateMemberRole(
                organisationId,
                userId,
                request,
                securityService.getCurrentUserId()
        );
    }

    @DeleteMapping("/{organisationId}/members/{userId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void removeMember(@PathVariable UUID organisationId, @PathVariable UUID userId) {
        organisationMemberService.removeMember(organisationId, userId, securityService.getCurrentUserId());
    }

    @GetMapping("/{organisationId}/members")
    public ResponseEntity<List<OrganisationMemberDto>> listMembers(@PathVariable UUID organisationId) {
        UUID currentUserId = securityService.getCurrentUserId();
        organisationMemberService.assertCurrentUserInOrganisation(organisationId, currentUserId);
        if (!organisationMemberService.canViewOrganisationMembers(organisationId, currentUserId)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "La consultation des membres est reservee aux roles admin et gestionnaire"
            );
        }

        List<OrganisationMemberDto> members = utilisateurRoleOrganisationRepository.findByOrganisation_Id(organisationId)
                .stream()
                .map(uro -> {
                    Utilisateur u = uro.getUtilisateur();
                    boolean active = u.getEncryptedKEKPassword() != null && u.getEncryptedKEKPassword().length > 0;
                    return new OrganisationMemberDto(
                        u.getId(),
                        u.getEmail(),
                        u.getNomComplet(),
                        uro.getRole().getNom(),
                        u.getAvatarBase64(),
                        b64(u.getPublicEncryptionKey()),
                        active
                    );
                })
                .toList();

        journalService.logAction(currentUserId, "VIEW_MEMBERS", "Consultation de la liste des membres", organisationId, "SUCCESS", null, null);

        return ResponseEntity.ok(members);
    }

    @GetMapping("/{organisationId}/members/{userId}/profile")
    public ResponseEntity<OrganisationMemberProfileDto> memberProfile(
            @PathVariable UUID organisationId,
            @PathVariable UUID userId) {
        UUID currentUserId = securityService.getCurrentUserId();
        organisationMemberService.assertCurrentUserInOrganisation(organisationId, currentUserId);
        if (!organisationMemberService.canViewOrganisationMembers(organisationId, currentUserId)) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "La consultation des informations membre est reservee aux roles admin et gestionnaire"
            );
        }

        var uro = utilisateurRoleOrganisationRepository
                .findByOrganisation_IdAndUtilisateur_Id(organisationId, userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Membre introuvable"));

        var u = uro.getUtilisateur();
        
        journalService.logAction(currentUserId, "VIEW_MEMBER_PROFILE", "Consultation du profil de " + u.getNomComplet() + " (" + u.getEmail() + ")", organisationId, "SUCCESS", null, null);

        return ResponseEntity.ok(new OrganisationMemberProfileDto(
                u.getId(),
                u.getEmail(),
                u.getNomComplet(),
                uro.getRole().getNom(),
                u.getAvatarBase64(),
                u.getTypeCompte() != null ? u.getTypeCompte().name() : null,
                u.getCreatedAt()
        ));
    }

    private static String b64(byte[] value) {
        if (value == null) return null;
        return Base64.getEncoder().encodeToString(value);
    }

    public record OrganisationMemberDto(
            UUID id,
            String email,
            String nomComplet,
            String role,
            String avatarBase64,
            String publicEncryptionKeyBase64,
            boolean active) {
    }

    public record OrganisationMemberProfileDto(
            UUID id,
            String email,
            String nomComplet,
            String role,
            String avatarBase64,
            String typeCompte,
            java.time.LocalDateTime createdAt
    ) {
    }
}
