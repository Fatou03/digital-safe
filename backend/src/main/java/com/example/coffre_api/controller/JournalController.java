package com.example.coffre_api.controller;

import com.example.coffre_api.model.Journal;
import com.example.coffre_api.repository.JournalRepository;
import com.example.coffre_api.service.OrganisationMemberService;
import com.example.coffre_api.service.SecurityService;
import com.example.coffre_api.service.JournalService;
import java.util.List;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/journal")
@RequiredArgsConstructor
public class JournalController {

    private final JournalRepository journalRepository;
    private final SecurityService securityService;
    private final OrganisationMemberService organisationMemberService;
    private final JournalService journalService;

    /**
     * Sans {@code organisationId} : journal du coffre personnel uniquement (événements sans organisation).
     * Avec {@code organisationId} : audit organisation — vue complète pour super-admin / admin / gestionnaire ;
     * le consultant ne voit que ses propres actions dans cette organisation.
     */
    @GetMapping
    public List<Journal> getJournal(
            @RequestParam(required = false) UUID organisationId,
            @RequestParam(required = false) UUID memberUserId) {
        UUID currentUserId = securityService.getCurrentUserId();
        if (organisationId == null) {
            if (memberUserId != null) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "memberUserId necessite organisationId");
            }
            journalService.logAction(currentUserId, "VIEW_JOURNAL", "Consultation du journal personnel", null, "SUCCESS", null, null);
            return journalRepository.findByUtilisateurIdAndOrganisationIdIsNullOrderByTimestampDesc(currentUserId);
        }
        String role = organisationMemberService.getRoleNomInOrganisation(organisationId, currentUserId);
        if (role == null) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Acces non autorise a cette organisation");
        }
        if (memberUserId != null) {
            if (!organisationMemberService.canViewMemberJournal(organisationId, currentUserId)) {
                throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Vue journal membre reservee aux admins");
            }
            if (organisationMemberService.getRoleNomInOrganisation(organisationId, memberUserId) == null) {
                throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Membre introuvable dans cette organisation");
            }
            journalService.logAction(currentUserId, "VIEW_JOURNAL_MEMBER", "Consultation du journal du membre " + memberUserId, organisationId, "SUCCESS", null, null);
            return journalRepository.findByOrganisationIdAndUtilisateurIdOrderByTimestampDesc(organisationId, memberUserId);
        }
        if ("ORG_CONSULTANT".equals(role)) {
            journalService.logAction(currentUserId, "VIEW_JOURNAL", "Consultation de ses activités (organisation)", organisationId, "SUCCESS", null, null);
            return journalRepository.findByOrganisationIdAndUtilisateurIdOrderByTimestampDesc(organisationId, currentUserId);
        }
        journalService.logAction(currentUserId, "VIEW_JOURNAL", "Consultation du journal de l'organisation", organisationId, "SUCCESS", null, null);
        return journalRepository.findByOrganisationIdOrderByTimestampDesc(organisationId);
    }
}
