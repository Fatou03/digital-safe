package com.example.coffre_api.controller;

import com.example.coffre_api.service.AccountRecoveryService;
import com.example.coffre_api.dto.PasswordResetRequest;
import com.example.coffre_api.dto.AccountRecoveryRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * Contrôleur pour la récupération de compte
 * Endpoints pour réinitialiser le mot de passe et récupérer un compte
 */
@RestController
@RequestMapping("/api/account-recovery")
@RequiredArgsConstructor
public class AccountRecoveryController {

    private final AccountRecoveryService accountRecoveryService;

    /**
     * Demande la réinitialisation du mot de passe
     * POST /api/account-recovery/forgot-password
     */
    @PostMapping("/forgot-password")
    public ResponseEntity<?> forgotPassword(@RequestBody Map<String, String> request) {
        try {
            String email = request.get("email");
            if (email == null || email.trim().isEmpty()) {
                return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", "L'email est requis"
                ));
            }

            accountRecoveryService.initiatePasswordReset(email);

            return ResponseEntity.ok(Map.of(
                "success", true,
                "message", "Si ce compte existe, vous recevrez un email avec un lien de réinitialisation"
            ));
        } catch (ResponseStatusException e) {
            return ResponseEntity.status(e.getStatusCode()).body(Map.of(
                "success", false,
                "message", e.getReason() != null ? e.getReason() : e.getMessage()
            ));
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of(
                "success", false,
                "message", "Demande de recuperation impossible pour le moment"
            ));
        }
    }

    /**
     * Réinitialise le mot de passe avec un token
     * POST /api/account-recovery/reset-password
     */
    @PostMapping("/reset-password")
    public ResponseEntity<?> resetPassword(@RequestBody PasswordResetRequest request) {
        try {
            if (request.getToken() == null || request.getToken().trim().isEmpty()) {
                return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", "Token manquant"
                ));
            }

            if (request.getNewPassword() == null || request.getNewPassword().length() < 12) {
                return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", "Le mot de passe doit contenir au moins 12 caracteres"
                ));
            }

            accountRecoveryService.resetPassword(request.getToken(), request.getNewPassword());

            return ResponseEntity.ok(Map.of(
                "success", true,
                "message", "Mot de passe réinitialisé avec succès ! Vous pouvez maintenant vous connecter."
            ));
        } catch (ResponseStatusException e) {
            return ResponseEntity.status(e.getStatusCode()).body(Map.of(
                "success", false,
                "message", e.getReason() != null ? e.getReason() : e.getMessage()
            ));
        } catch (Exception e) {
            return ResponseEntity.status(400).body(Map.of(
                "success", false,
                "message", "Demande de recuperation impossible pour le moment"
            ));
        }
    }

    /**
     * Valide un token de réinitialisation
     * GET /api/account-recovery/validate-token?token=xxx
     */
    @GetMapping("/validate-token")
    public ResponseEntity<?> validateToken(@RequestParam String token) {
        try {
            String email = accountRecoveryService.getUserEmailByToken(token);
            return ResponseEntity.ok(Map.of(
                "success", true,
                "email", email,
                "message", "Token valide"
            ));
        } catch (ResponseStatusException e) {
            return ResponseEntity.status(e.getStatusCode()).body(Map.of(
                "success", false,
                "message", e.getReason() != null ? e.getReason() : e.getMessage()
            ));
        } catch (Exception e) {
            return ResponseEntity.status(400).body(Map.of(
                "success", false,
                "message", "Demande de recuperation impossible pour le moment"
            ));
        }
    }

    /**
     * Récupère un compte avec un lien de récupération
     * POST /api/account-recovery/recover-account
     */
    @PostMapping("/recover-account")
    public ResponseEntity<?> recoverAccount(@RequestBody AccountRecoveryRequest request) {
        try {
            if (request.getEmail() == null || request.getEmail().trim().isEmpty()) {
                return ResponseEntity.badRequest().body(Map.of(
                    "success", false,
                    "message", "L'email est requis"
                ));
            }

            accountRecoveryService.initiateAccountRecovery(request.getEmail());

            return ResponseEntity.ok(Map.of(
                "success", true,
                "message", "Si ce compte existe, vous recevrez un email avec un lien de recuperation"
            ));
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of(
                "success", false,
                "message", "Demande de recuperation impossible pour le moment"
            ));
        }
    }

    /**
     * Obtient le nombre de tentatives de connexion restantes
     * GET /api/account-recovery/remaining-attempts?email=xxx
     */
    @GetMapping("/remaining-attempts")
    public ResponseEntity<?> getRemainingAttempts(@RequestParam String email) {
        try {
            int remaining = accountRecoveryService.getRemainingAttempts(email);
            return ResponseEntity.ok(Map.of(
                "success", true,
                "remaining", remaining
            ));
        } catch (Exception e) {
            return ResponseEntity.status(500).body(Map.of(
                "success", false,
                "message", "Demande de recuperation impossible pour le moment"
            ));
        }
    }
}


