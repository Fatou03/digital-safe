package com.example.coffre_api.service;

import com.example.coffre_api.model.Discussion;
import com.example.coffre_api.model.DiscussionMembre;
import com.example.coffre_api.model.Message;
import com.example.coffre_api.repository.DiscussionRepository;
import com.example.coffre_api.repository.DiscussionMembreRepository;
import com.example.coffre_api.repository.MessageRepository;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.Base64;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class DiscussionService {

    private final DiscussionRepository discussionRepository;
    private final DiscussionMembreRepository discussionMembreRepository;
    private final MessageRepository messageRepository;
    private final UtilisateurRoleOrganisationRepository uroRepository;
    private final JournalService journalService;

    public record DiscussionCreateRequest(
        String titre,
        List<DiscussionMembreInitial> membresInitiaux
    ) {}

    public record DiscussionMembreInitial(
        UUID utilisateurId,
        String wrappedDekDiscussionBase64,
        String nonceDek,
        String macDek
    ) {}

    public record MessageCreateRequest(
        String contenuChiffre,
        String nonce,
        String tagMac,
        String signatureEd25519
    ) {}

    @Transactional
    public Discussion createDiscussion(
        UUID organisationId,
        UUID createurId,
        DiscussionCreateRequest request
    ) {
        assertCanCreateDiscussion(organisationId, createurId);

        Discussion discussion = new Discussion();
        discussion.setOrganisationId(organisationId);
        discussion.setTitre(request.titre());
        discussion.setCreateurId(createurId);
        discussion.setActif(true);
        Discussion savedDiscussion = discussionRepository.save(discussion);

        DiscussionMembre createurMembre = new DiscussionMembre();
        createurMembre.setDiscussion(savedDiscussion);
        createurMembre.setUtilisateurId(createurId);
        createurMembre.setWrappedDekDiscussion(new byte[32]);
        createurMembre.setNonceDek("temp_nonce");
        createurMembre.setMacDek("temp_mac");
        discussionMembreRepository.save(createurMembre);

        if (request.membresInitiaux() != null) {
            for (DiscussionMembreInitial membre : request.membresInitiaux()) {
                addMemberToDiscussion(savedDiscussion, membre, createurId);
            }
        }

        journalService.logAction(
            createurId, 
            "DISCUSSION_CREATE", 
            "Création de la discussion : " + request.titre(), 
            organisationId, 
            "SUCCESS", 
            null, 
            null
        );

        return savedDiscussion;
    }

    @Transactional(readOnly = true)
    public List<Discussion> listDiscussionsForUser(UUID organisationId, UUID userId) {
        String role = getRoleNomInOrganisation(organisationId, userId);
        if (role == null) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Accès non autorisé à cette organisation");
        }

        List<DiscussionMembre> membreships = discussionMembreRepository.findByUtilisateurId(userId);
        return membreships.stream()
            .map(DiscussionMembre::getDiscussion)
            .filter(d -> d.getOrganisationId().equals(organisationId) && Boolean.TRUE.equals(d.getActif()))
            .toList();
    }

    @Transactional
    public void addMemberToDiscussion(
        Discussion discussion, 
        DiscussionMembreInitial membre, 
        UUID actorId
    ) {
        assertCanManageDiscussion(discussion.getOrganisationId(), actorId);

        DiscussionMembre dm = new DiscussionMembre();
        dm.setDiscussion(discussion);
        dm.setUtilisateurId(membre.utilisateurId());
        
        // Utiliser des valeurs temporaires si wrappedDek est vide ou non fourni
        if (membre.wrappedDekDiscussionBase64() != null && !membre.wrappedDekDiscussionBase64().isEmpty()) {
            dm.setWrappedDekDiscussion(Base64.getDecoder().decode(membre.wrappedDekDiscussionBase64()));
        } else {
            dm.setWrappedDekDiscussion(new byte[32]);
        }
        
        dm.setNonceDek(membre.nonceDek() != null && !membre.nonceDek().isEmpty() ? membre.nonceDek() : "temp_nonce");
        dm.setMacDek(membre.macDek() != null && !membre.macDek().isEmpty() ? membre.macDek() : "temp_mac");
        discussionMembreRepository.save(dm);

        journalService.logAction(
            actorId, 
            "DISCUSSION_INVITE", 
            "Ajout du membre à la discussion : " + discussion.getTitre(), 
            discussion.getOrganisationId(), 
            "SUCCESS", 
            null, 
            null
        );
    }

    @Transactional
    public void removeMemberFromDiscussion(
        UUID discussionId, 
        UUID userIdToRemove, 
        UUID actorId
    ) {
        Discussion discussion = discussionRepository.findById(discussionId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Discussion non trouvée"));
        
        assertCanManageDiscussion(discussion.getOrganisationId(), actorId);

        discussionMembreRepository.findByDiscussionIdAndUtilisateurId(discussionId, userIdToRemove)
            .ifPresent(discussionMembreRepository::delete);

        journalService.logAction(
            actorId, 
            "DISCUSSION_REMOVE_MEMBER", 
            "Retrait du membre de la discussion : " + discussion.getTitre(), 
            discussion.getOrganisationId(), 
            "SUCCESS", 
            null, 
            null
        );
    }

    @Transactional(readOnly = true)
    public Page<Message> listMessages(UUID discussionId, UUID userId, Pageable pageable) {
        discussionRepository.findById(discussionId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Discussion non trouvée"));
        
        if (!discussionMembreRepository.existsByDiscussionIdAndUtilisateurId(discussionId, userId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Vous n'êtes pas membre de cette discussion");
        }
        
        return messageRepository.findByDiscussionIdOrderByDateCreationAsc(discussionId, pageable);
    }

    @Transactional
    public Message sendMessage(
        UUID discussionId, 
        UUID userId, 
        MessageCreateRequest request
    ) {
        Discussion discussion = discussionRepository.findById(discussionId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Discussion non trouvée"));
        
        if (!discussionMembreRepository.existsByDiscussionIdAndUtilisateurId(discussionId, userId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Vous n'êtes pas membre de cette discussion");
        }

        Message message = new Message();
        message.setDiscussion(discussion);
        message.setUtilisateurId(userId);
        message.setContenuChiffre(request.contenuChiffre());
        message.setNonce(request.nonce());
        message.setTagMac(request.tagMac());
        message.setSignatureEd25519(request.signatureEd25519());
        
        Message savedMessage = messageRepository.save(message);

        journalService.logAction(
            userId, 
            "MESSAGE_SEND", 
            "Envoi d'un message dans la discussion : " + discussion.getTitre(), 
            discussion.getOrganisationId(), 
            "SUCCESS", 
            null, 
            null
        );
        
        return savedMessage;
    }

    @Transactional
    public void deleteMessage(UUID discussionId, UUID messageId, UUID actorId) {
        Discussion discussion = discussionRepository.findById(discussionId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Discussion non trouvée"));
        
        assertCanManageDiscussion(discussion.getOrganisationId(), actorId);

        Message message = messageRepository.findById(messageId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Message non trouvé"));

        if (!message.getDiscussion().getId().equals(discussionId)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Le message n'appartient pas à cette discussion");
        }

        messageRepository.delete(message);

        journalService.logAction(
            actorId, 
            "MESSAGE_DELETE", 
            "Suppression d'un message dans la discussion : " + discussion.getTitre(), 
            discussion.getOrganisationId(), 
            "SUCCESS", 
            null, 
            null
        );
    }

    private void assertCanCreateDiscussion(UUID organisationId, UUID userId) {
        String role = getRoleNomInOrganisation(organisationId, userId);
        if (role == null) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Accès non autorisé à cette organisation");
        }
    }

    private void assertCanManageDiscussion(UUID organisationId, UUID userId) {
        String role = getRoleNomInOrganisation(organisationId, userId);
        if (role == null) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Accès non autorisé à cette organisation");
        }
        if (!"ORG_SUPER_ADMIN".equals(role) && !"ORG_ADMIN".equals(role)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Vous n'avez pas le droit de gérer cette discussion");
        }
    }

    private String getRoleNomInOrganisation(UUID organisationId, UUID userId) {
        return uroRepository.findByOrganisation_IdAndUtilisateur_Id(organisationId, userId)
            .map(uro -> uro.getRole().getNom())
            .orElse(null);
    }
}
