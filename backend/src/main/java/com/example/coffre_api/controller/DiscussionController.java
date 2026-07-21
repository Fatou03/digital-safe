package com.example.coffre_api.controller;

import com.example.coffre_api.model.Discussion;
import com.example.coffre_api.model.Message;
import com.example.coffre_api.repository.DiscussionRepository;
import com.example.coffre_api.service.DiscussionService;
import com.example.coffre_api.service.DiscussionService.MessageCreateRequest;
import com.example.coffre_api.service.DiscussionService.DiscussionCreateRequest;
import com.example.coffre_api.service.DiscussionService.DiscussionMembreInitial;
import com.example.coffre_api.service.SecurityService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/organisations/{organisationId}/discussions")
@RequiredArgsConstructor
public class DiscussionController {

    private final DiscussionService discussionService;
    private final SecurityService securityService;
    private final DiscussionRepository discussionRepository;

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ResponseEntity<Discussion> createDiscussion(
        @PathVariable UUID organisationId,
        @Valid @RequestBody DiscussionCreateRequest request,
        @AuthenticationPrincipal Jwt jwt
    ) {
        UUID userId = securityService.getCurrentUserId();
        Discussion discussion = discussionService.createDiscussion(
            organisationId,
            userId,
            request
        );
        return ResponseEntity.status(HttpStatus.CREATED).body(discussion);
    }

    @GetMapping
    public ResponseEntity<List<Discussion>> listDiscussions(
        @PathVariable UUID organisationId,
        @AuthenticationPrincipal Jwt jwt
    ) {
        UUID userId = securityService.getCurrentUserId();
        List<Discussion> discussions = discussionService.listDiscussionsForUser(organisationId, userId);
        return ResponseEntity.ok(discussions);
    }

    @PostMapping("/{id}/invite")
    @ResponseStatus(HttpStatus.OK)
    public ResponseEntity<Void> inviteMember(
        @PathVariable UUID organisationId,
        @PathVariable UUID id,
        @Valid @RequestBody DiscussionMembreInitial membre,
        @AuthenticationPrincipal Jwt jwt
    ) {
        UUID userId = securityService.getCurrentUserId();
        Discussion discussion = getDiscussionOrThrow(id);
        discussionService.addMemberToDiscussion(discussion, membre, userId);
        return ResponseEntity.ok().build();
    }

    @DeleteMapping("/{id}/members/{userId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public ResponseEntity<Void> removeMember(
        @PathVariable UUID organisationId,
        @PathVariable UUID id,
        @PathVariable UUID userId,
        @AuthenticationPrincipal Jwt jwt
    ) {
        UUID actorId = securityService.getCurrentUserId();
        discussionService.removeMemberFromDiscussion(id, userId, actorId);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/{id}/messages")
    public ResponseEntity<Page<MessageResponse>> listMessages(
        @PathVariable UUID organisationId,
        @PathVariable UUID id,
        @RequestParam(defaultValue = "0") int page,
        @RequestParam(defaultValue = "20") int size,
        @AuthenticationPrincipal Jwt jwt
    ) {
        UUID userId = securityService.getCurrentUserId();
        Pageable pageable = PageRequest.of(page, size);
        Page<Message> messages = discussionService.listMessages(id, userId, pageable);
        Page<MessageResponse> responsePage = messages.map(MessageResponse::fromMessage);
        return ResponseEntity.ok(responsePage);
    }

    @PostMapping("/{id}/messages")
    @ResponseStatus(HttpStatus.CREATED)
    public ResponseEntity<MessageResponse> sendMessage(
        @PathVariable UUID organisationId,
        @PathVariable UUID id,
        @Valid @RequestBody MessageCreateRequest request,
        @AuthenticationPrincipal Jwt jwt
    ) {
        UUID userId = securityService.getCurrentUserId();
        Message message = discussionService.sendMessage(id, userId, request);
        return ResponseEntity.status(HttpStatus.CREATED).body(MessageResponse.fromMessage(message));
    }

    @DeleteMapping("/{id}/messages/{messageId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public ResponseEntity<Void> deleteMessage(
        @PathVariable UUID organisationId,
        @PathVariable UUID id,
        @PathVariable UUID messageId,
        @AuthenticationPrincipal Jwt jwt
    ) {
        UUID actorId = securityService.getCurrentUserId();
        discussionService.deleteMessage(id, messageId, actorId);
        return ResponseEntity.noContent().build();
    }

    private Discussion getDiscussionOrThrow(UUID id) {
        return discussionRepository.findById(id)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Discussion non trouvée"));
    }

    public record MessageResponse(
        UUID id,
        UUID discussionId,
        UUID utilisateurId,
        String contenuChiffre,
        String nonce,
        String tagMac,
        String signatureEd25519,
        java.time.LocalDateTime dateCreation
    ) {
        public static MessageResponse fromMessage(Message message) {
            return new MessageResponse(
                message.getId(),
                message.getDiscussion().getId(),
                message.getUtilisateurId(),
                message.getContenuChiffre(),
                message.getNonce(),
                message.getTagMac(),
                message.getSignatureEd25519(),
                message.getDateCreation()
            );
        }
    }
}
