package com.example.coffre_api.controller;

import com.example.coffre_api.dto.InvitationRequest;
import com.example.coffre_api.service.InvitationService;
import com.example.coffre_api.service.SecurityService;
import jakarta.validation.Valid;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/invitations")
@RequiredArgsConstructor
public class InvitationController {

    private final InvitationService invitationService;
    private final SecurityService securityService;

    @PostMapping("/organisations/{organisationId}/invite")
    public ResponseEntity<?> inviter(
            @PathVariable UUID organisationId,
            @Valid @RequestBody InvitationRequest request
    ) {
        try {
            UUID userId = securityService.getCurrentUserId();
            invitationService.inviterMembre(organisationId, request, userId);
            return ResponseEntity.ok(Map.of(
                    "success", true,
                    "message", "Invitation envoyée"
            ));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", e.getMessage()
            ));
        }
    }

    @PostMapping("/organisations/{organisationId}/members/{membreId}/resend")
    public ResponseEntity<?> renvoyer(
            @PathVariable UUID organisationId,
            @PathVariable UUID membreId
    ) {
        try {
            UUID userId = securityService.getCurrentUserId();
            invitationService.renvoyerInvitation(organisationId, membreId, userId);
            return ResponseEntity.ok(Map.of(
                    "success", true,
                    "message", "Invitation renvoyée"
            ));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", e.getMessage()
            ));
        }
    }

    @GetMapping("/validate")
    public ResponseEntity<?> validate(@RequestParam String token) {
        try {
            Map<String, String> info = invitationService.validateInvitationToken(token);
            return ResponseEntity.ok(Map.of(
                    "success", true,
                    "email", info.get("email"),
                    "nomComplet", info.get("nomComplet"),
                    "message", "Token valide"
            ));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", e.getMessage()
            ));
        }
    }

    @PostMapping("/accept")
    public ResponseEntity<?> accept(@Valid @RequestBody AcceptInvitationRequest request) {
        try {
            if (request == null
                    || request.token() == null
                    || request.token().trim().isEmpty()
                    || request.newPassword() == null
                    || request.newPassword().trim().isEmpty()) {
                return ResponseEntity.badRequest().body(Map.of(
                        "success", false,
                        "message", "Token et mot de passe requis"
                ));
            }
            invitationService.acceptInvitation(request.token(), request.newPassword());
            return ResponseEntity.ok(Map.of(
                    "success", true,
                    "message", "Mot de passe défini. Vous pouvez vous connecter."
            ));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", e.getMessage()
            ));
        }
    }

    @PostMapping("/request-new")
    public ResponseEntity<?> requestNew(@RequestBody Map<String, String> request) {
        try {
            String email = request.get("email");
            invitationService.demanderNouveauLienInvitation(email);
            return ResponseEntity.ok(Map.of(
                    "success", true,
                    "message", "Si un compte correspondant a été trouvé, un nouveau lien d'invitation a été envoyé."
            ));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", e.getMessage()
            ));
        }
    }

    public record AcceptInvitationRequest(String token, String newPassword) {
    }
}
