package com.example.coffre_api.controller;

import com.example.coffre_api.dto.InscriptionRequest;
import com.example.coffre_api.dto.FinalisationRequest;
import com.example.coffre_api.dto.OAuthTokenExchangeRequest;
import com.example.coffre_api.dto.PasswordLoginRequest;
import com.example.coffre_api.dto.RefreshTokenRequest;
import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.service.InscriptionService;
import com.example.coffre_api.service.KeycloakOAuthTokenService;
import com.example.coffre_api.service.JournalService;
import com.example.coffre_api.repository.UtilisateurRepository;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.util.PasswordPolicy;
import com.example.coffre_api.model.enums.TypeCompte;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.validation.Valid;
import java.util.Map;
import java.util.List;
import java.util.LinkedHashMap;
import java.time.Duration;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.reactive.function.client.WebClient;
import org.springframework.web.reactive.function.client.WebClientResponseException;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
@Slf4j
public class AuthController {

    private final InscriptionService inscriptionService;
    private final KeycloakOAuthTokenService keycloakOAuthTokenService;
    private final JournalService journalService;
    private final UtilisateurRepository utilisateurRepository;
    private final WebClient keycloakWebClient;
    private final KeycloakProperties keycloakProperties;

    @PostMapping("/register")
    @ResponseStatus(HttpStatus.CREATED)
    public void register(@Valid @RequestBody InscriptionRequest request) {
        inscriptionService.inscrire(request);
        // Le log est déjà dans InscriptionService.inscrire
    }

    /**
     * Echange authorization_code + PKCE cote serveur (evite CORS navigateur vers Keycloak).
     */
    @PostMapping("/oauth/token")
    public Map<String, Object> exchangeOAuthCode(@Valid @RequestBody OAuthTokenExchangeRequest request) {
        return keycloakOAuthTokenService.exchange(request);
    }

    /**
     * Connexion email / mot de passe via Keycloak, proxifiee par l'API (necessaire sur le web a cause
     * de CORS sur l'endpoint token).
     */
    @PostMapping("/login/password")
    public Map<String, Object> loginWithPassword(@Valid @RequestBody PasswordLoginRequest request) {
        return keycloakOAuthTokenService.loginWithPassword(request);
    }

    @PostMapping("/refresh")
    public Map<String, Object> refresh(@Valid @RequestBody RefreshTokenRequest request) {
        return keycloakOAuthTokenService.refresh(request);
    }

    @PostMapping("/logout")
    public void logout(@Valid @RequestBody RefreshTokenRequest request) {
        keycloakOAuthTokenService.logout(request);
    }

    @PostMapping("/finalize")
    public void finalizeAccount(@Valid @RequestBody FinalisationRequest request, @AuthenticationPrincipal Jwt jwt) {
        List<String> roles = jwt.getClaim("realm_access") instanceof Map<?, ?> ra
                ? (ra.get("roles") instanceof List<?> l ? l.stream().map(String::valueOf).toList() : List.of())
                : List.of();
        boolean isOrg = roles.stream().anyMatch(r -> r != null && r.startsWith("ORG_"));
        inscriptionService.finaliserCompte(
                jwt.getSubject(),
                jwt.getClaimAsString("email"),
                jwt.getClaimAsString("name"),
                isOrg ? TypeCompte.ORGANIZATION : TypeCompte.INDIVIDUAL,
                request
        );
    }

    @GetMapping("/me")
    public InscriptionService.MeResponse getMe(@AuthenticationPrincipal Jwt jwt) {
        InscriptionService.MeResponse me = inscriptionService.getMe(
                jwt.getSubject(),
                jwt.getClaimAsString("email")
        );
        journalService.logAction(me.id(), "LOGIN", "Connexion à l'application", null, "SUCCESS", null, null);
        return me;
    }

    @PostMapping("/change-password")
    @ResponseStatus(HttpStatus.OK)
    public void changePassword(
            @Valid @RequestBody ChangePasswordRequest request,
            @AuthenticationPrincipal Jwt jwt
    ) {
        String keycloakId = jwt.getSubject();
        Utilisateur user = utilisateurRepository.findByKeycloakId(keycloakId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utilisateur non trouvé"));

        PasswordPolicy.requireStrong(request.newPassword());

        setKeycloakPassword(keycloakId, request.currentPassword(), request.newPassword());

        journalService.logAction(user.getId(), "CHANGE_PASSWORD", "Modification du mot de passe", null, "SUCCESS", null, null);
    }

    private void setKeycloakPassword(String keycloakUserId, String currentPassword, String newPassword) {
        String adminToken = getAdminAccessToken();
        
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("type", "password");
        payload.put("value", newPassword);
        payload.put("temporary", false);

        try {
            keycloakWebClient.put()
                    .uri("/admin/realms/{realm}/users/{userId}/reset-password", keycloakProperties.getRealm(), keycloakUserId)
                    .header("Authorization", "Bearer " + adminToken)
                    .contentType(MediaType.APPLICATION_JSON)
                    .bodyValue(payload)
                    .retrieve()
                    .toBodilessEntity()
                    .block(Duration.ofSeconds(10));
        } catch (WebClientResponseException ex) {
            log.warn("Keycloak reset-password error: {} {}", ex.getStatusCode(), ex.getResponseBodyAsString());
            if (ex.getStatusCode() == HttpStatus.NOT_FOUND) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Impossible de définir le mot de passe: utilisateur Keycloak introuvable.",
                        ex
                );
            }
            if (ex.getStatusCode() == HttpStatus.FORBIDDEN) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Keycloak refuse la mise à jour du mot de passe (droits admin insuffisants).",
                        ex
                );
            }
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Impossible de définir le mot de passe (Keycloak). Status: " + ex.getStatusCode(),
                    ex
            );
        } catch (Exception ex) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Impossible de définir le mot de passe (Keycloak).", ex);
        }
    }

    private String getAdminAccessToken() {
        try {
            return requestPasswordAdminToken();
        } catch (WebClientResponseException ex) {
            log.warn(
                    "Echec admin-cli/master ({}). Tentative via client_credentials.",
                    ex.getStatusCode()
            );
        } catch (Exception ex) {
            log.warn("Echec admin-cli/master: {}", ex.getMessage());
        }

        if (keycloakProperties.getClientSecret() != null && !keycloakProperties.getClientSecret().isBlank()) {
            try {
                return requestClientCredentialsToken();
            } catch (WebClientResponseException ex) {
                log.warn(
                        "Echec client_credentials pour {} ({}).",
                        keycloakProperties.getClientId(),
                        ex.getStatusCode()
                );
            } catch (Exception ex) {
                log.warn("Echec client_credentials pour {}: {}", keycloakProperties.getClientId(), ex.getMessage());
            }
        }

        try {
            return requestPasswordAdminToken();
        } catch (WebClientResponseException ex) {
            log.error("Erreur lors de la recuperation du token Keycloak: Status={}, Body={}",
                    ex.getStatusCode(), ex.getResponseBodyAsString());
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Keycloak: authentification admin echouee", ex);
        } catch (Exception ex) {
            throw new RuntimeException("Erreur lors de la recuperation du token admin", ex);
        }
    }

    private String requestClientCredentialsToken() throws Exception {
        ObjectMapper mapper = new ObjectMapper();
        var formData = new org.springframework.util.LinkedMultiValueMap<String, String>();
        formData.add("client_id", keycloakProperties.getClientId());
        formData.add("client_secret", keycloakProperties.getClientSecret());
        formData.add("grant_type", "client_credentials");

        String response = keycloakWebClient.post()
                .uri(java.net.URI.create(keycloakProperties.getTokenUri()))
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(org.springframework.web.reactive.function.BodyInserters.fromFormData(formData))
                .retrieve()
                .bodyToMono(String.class)
                .block(Duration.ofSeconds(10));

        com.fasterxml.jackson.databind.JsonNode node = mapper.readTree(response);
        com.fasterxml.jackson.databind.JsonNode tokenNode = node.get("access_token");
        if (tokenNode == null || tokenNode.asText().isBlank()) {
            throw new IllegalStateException("Reponse Keycloak sans access_token");
        }
        return tokenNode.asText();
    }

    private String requestPasswordAdminToken() throws Exception {
        ObjectMapper mapper = new ObjectMapper();
        var formData = new org.springframework.util.LinkedMultiValueMap<String, String>();
        formData.add(
                "client_id",
                keycloakProperties.getAdminClientId() == null || keycloakProperties.getAdminClientId().isBlank()
                        ? "admin-cli"
                        : keycloakProperties.getAdminClientId()
        );
        formData.add("grant_type", "password");
        formData.add("username", keycloakProperties.getAdminUsername());
        formData.add("password", keycloakProperties.getAdminPassword());

        String response = keycloakWebClient.post()
                .uri(java.net.URI.create(keycloakProperties.getAdminTokenUri()))
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(org.springframework.web.reactive.function.BodyInserters.fromFormData(formData))
                .retrieve()
                .bodyToMono(String.class)
                .block(Duration.ofSeconds(10));

        com.fasterxml.jackson.databind.JsonNode node = mapper.readTree(response);
        com.fasterxml.jackson.databind.JsonNode tokenNode = node.get("access_token");
        if (tokenNode == null || tokenNode.asText().isBlank()) {
            throw new IllegalStateException("Reponse Keycloak sans access_token");
        }
        return tokenNode.asText();
    }

    public record ChangePasswordRequest(String currentPassword, String newPassword) {
    }
}
