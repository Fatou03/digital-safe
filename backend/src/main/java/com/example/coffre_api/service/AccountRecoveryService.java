package com.example.coffre_api.service;

import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.model.PasswordResetToken;
import com.example.coffre_api.repository.UtilisateurRepository;
import com.example.coffre_api.repository.PasswordResetTokenRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.reactive.function.client.WebClient;
import org.springframework.web.reactive.function.client.WebClientResponseException;
import org.springframework.web.reactive.function.BodyInserters;
import org.springframework.web.server.ResponseStatusException;

import org.springframework.beans.factory.annotation.Qualifier;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import java.time.LocalDateTime;
import java.time.Duration;
import java.util.Optional;
import java.util.UUID;
import java.util.List;
import java.util.LinkedHashMap;
import java.util.Map;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.example.coffre_api.util.PasswordPolicy;

@Service
public class AccountRecoveryService {

    private static final Logger log = LoggerFactory.getLogger(AccountRecoveryService.class);

    @Autowired
    private UtilisateurRepository utilisateurRepository;

    @Autowired
    private PasswordResetTokenRepository tokenRepository;

    @Autowired
    private EmailService emailService;

    @Autowired
    private WebClient keycloakWebClient;

    @Autowired
    @Qualifier("keycloakTokenWebClient")
    private WebClient keycloakTokenWebClient;

    @Autowired
    private KeycloakProperties keycloakProperties;

    @Value("${app.frontend.base-url:}")
    private String frontendBaseUrl;

    private static final int TOKEN_EXPIRATION_HOURS = 24;
    private static final int MAX_ATTEMPTS = 5;
    private static final int ATTEMPT_RESET_MINUTES = 15;

    /**
     * Génère un token de réinitialisation de mot de passe
     * Envoie un email avec le lien de réinitialisation
     */
    @Transactional
    public void initiatePasswordReset(String email) {
        initiatePasswordReset(email, null);
    }

    @Transactional
    public void initiatePasswordReset(String email, String frontendBaseUrlOverride) {
        Optional<Utilisateur> userOpt = utilisateurRepository.findByEmail(email);
        
        if (!userOpt.isPresent()) {
            return;
        }

        Utilisateur user = userOpt.get();

        if (isAccountLocked(user)) {
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS, "Trop de tentatives. Réessayez dans 15 minutes.");
        }

        List<PasswordResetToken> previous = tokenRepository.findByUserAndTypeAndUsedFalse(user, "PASSWORD_RESET");
        for (PasswordResetToken p : previous) {
            p.setUsed(true);
            p.setUsedAt(LocalDateTime.now());
            tokenRepository.save(p);
        }

        String token = UUID.randomUUID().toString();
        LocalDateTime expiryTime = LocalDateTime.now().plusHours(TOKEN_EXPIRATION_HOURS);

        PasswordResetToken resetToken = new PasswordResetToken();
        resetToken.setToken(token);
        resetToken.setUser(user);
        resetToken.setExpiryTime(expiryTime);
        resetToken.setUsed(false);
        resetToken.setType("PASSWORD_RESET");
        tokenRepository.save(resetToken);

        String resetLink = buildResetPasswordLink(token, frontendBaseUrlOverride);
        emailService.sendPasswordResetEmail(
            user.getEmail(),
            user.getNomComplet(),
            resetLink
        );
    }

    /**
     * Valide et réinitialise le mot de passe avec un token
     */
    @Transactional
    public void resetPassword(String token, String newPassword) {
        Optional<PasswordResetToken> tokenOpt = tokenRepository.findByToken(token);

        if (!tokenOpt.isPresent()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Token invalide ou expiré");
        }

        PasswordResetToken resetToken = tokenOpt.get();

        if (!"PASSWORD_RESET".equalsIgnoreCase(resetToken.getType())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Token invalide");
        }

        if (LocalDateTime.now().isAfter(resetToken.getExpiryTime())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Le lien de réinitialisation a expiré. Demandez un nouveau lien.");
        }

        if (resetToken.isUsed()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ce lien a déjà été utilisé. Demandez un nouveau lien.");
        }

        PasswordPolicy.requireStrong(newPassword);

        Utilisateur user = resetToken.getUser();
        setKeycloakPassword(user.getKeycloakId(), newPassword);
        user.setFailedLoginAttempts(0); // Réinitialiser les tentatives échouées
        utilisateurRepository.save(user);

        resetToken.setUsed(true);
        resetToken.setUsedAt(LocalDateTime.now());
        tokenRepository.save(resetToken);

        emailService.sendPasswordResetConfirmationEmail(
            user.getEmail(),
            user.getNomComplet()
        );
    }

    /**
     * Récupère les informations du compte avec le token
     * Utilisé pour afficher le formulaire de réinitialisation
     */
    public String getUserEmailByToken(String token) {
        Optional<PasswordResetToken> tokenOpt = tokenRepository.findByToken(token);

        if (!tokenOpt.isPresent()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Token invalide");
        }

        PasswordResetToken resetToken = tokenOpt.get();

        if (!"PASSWORD_RESET".equalsIgnoreCase(resetToken.getType())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Token invalide");
        }

        if (LocalDateTime.now().isAfter(resetToken.getExpiryTime())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Token expiré");
        }

        if (resetToken.isUsed()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Token déjà utilisé");
        }

        return resetToken.getUser().getEmail();
    }

    private String buildResetPasswordLink(String token, String frontendBaseUrlOverride) {
        String base = resolveBaseUrl(frontendBaseUrlOverride);
        return base + "/#/reset-password?token=" + token;
    }

    private String resolveBaseUrl(String override) {
        // 1. Utiliser l'override si fourni
        String base = (override != null && !override.isBlank()) 
            ? override 
            : (frontendBaseUrl == null ? "" : frontendBaseUrl.trim());
        
        // 2. Si toujours vide, essayer de détecter depuis la requête HTTP courante
        if (base.isBlank()) {
            try {
                var request = ((ServletRequestAttributes) RequestContextHolder.getRequestAttributes()).getRequest();
                String scheme = request.getScheme(); // http ou https
                String serverName = request.getServerName(); // localhost ou domaine
                int serverPort = request.getServerPort(); // port dynamique
                
                // Construire l'URL de base
                base = scheme + "://" + serverName;
                
                // Ajouter le port seulement si ce n'est pas 80 (http) ou 443 (https)
                if (("http".equals(scheme) && serverPort != 80) || 
                    ("https".equals(scheme) && serverPort != 443)) {
                    base += ":" + serverPort;
                }
                
                log.info("Frontend base URL auto-detected for password reset: {}", base);
            } catch (Exception e) {
                // Fallback si on ne peut pas détecter
                log.warn("Could not auto-detect frontend URL for password reset, using default: http://localhost:23602");
                base = "http://localhost:23602";
            }
        }
        
        // Normaliser: retirer les slashes de fin
        while (base.endsWith("/")) {
            base = base.substring(0, base.length() - 1);
        }
        
        return base;
    }

    private void setKeycloakPassword(String keycloakUserId, String newPassword) {
        if (keycloakUserId == null || keycloakUserId.isBlank()) {
            throw new ResponseStatusException(
                HttpStatus.BAD_GATEWAY,
                "Impossible de definir le mot de passe: identifiant Keycloak manquant."
            );
        }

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
            log.error("Keycloak reset-password error: {} {}", ex.getStatusCode(), ex.getResponseBodyAsString());
            if (ex.getStatusCode() == HttpStatus.FORBIDDEN) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Keycloak refuse la mise a jour du mot de passe (droits admin insuffisants).",
                        ex
                );
            }
            if (ex.getStatusCode() == HttpStatus.NOT_FOUND) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Impossible de definir le mot de passe: utilisateur Keycloak introuvable (" + keycloakUserId + ").",
                        ex
                );
            }
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Impossible de definir le mot de passe (Keycloak). Status: " + ex.getStatusCode(),
                    ex
            );
        } catch (Exception ex) {
            log.error("Erreur inattendue lors du reset-password Keycloak", ex);
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Impossible de definir le mot de passe (Keycloak).",
                    ex
            );
        }
    }

    private String getAdminAccessToken() {
        if (keycloakProperties.getAdminTokenUri() == null
                || keycloakProperties.getAdminTokenUri().isBlank()
                || keycloakProperties.getTokenUri() == null
                || keycloakProperties.getTokenUri().isBlank()) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Configuration Keycloak manquante (token-uri)."
            );
        }

        try {
            return requestPasswordAdminToken();
        } catch (WebClientResponseException ex) {
            log.warn(
                    "Echec token admin (password grant) {}: {}",
                    ex.getStatusCode(),
                    ex.getResponseBodyAsString()
            );
        } catch (Exception ex) {
            log.warn("Echec token admin (password grant): {}", ex.getMessage());
        }

        if (keycloakProperties.getClientSecret() != null && !keycloakProperties.getClientSecret().isBlank()) {
            try {
                return requestClientCredentialsToken();
            } catch (WebClientResponseException ex) {
                log.warn(
                        "Echec token admin (client_credentials) {}: {}",
                        ex.getStatusCode(),
                        ex.getResponseBodyAsString()
                );
            } catch (Exception ex) {
                log.warn("Echec token admin (client_credentials): {}", ex.getMessage());
            }
        }

        try {
            return requestPasswordAdminToken();
        } catch (WebClientResponseException ex) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Impossible de recuperer le token admin Keycloak. Verifiez que Keycloak tourne et que les identifiants admin sont corrects.",
                    ex
            );
        } catch (Exception ex) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Impossible de recuperer le token admin Keycloak. Verifiez que Keycloak tourne et que les identifiants admin sont corrects.",
                    ex
            );
        }
    }

    private String requestClientCredentialsToken() throws Exception {
        MultiValueMap<String, String> formData = new LinkedMultiValueMap<>();
        formData.add("client_id", keycloakProperties.getClientId());
        formData.add("client_secret", keycloakProperties.getClientSecret());
        formData.add("grant_type", "client_credentials");

        String response = keycloakTokenWebClient.post()
                .uri(keycloakProperties.getTokenUri())
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(BodyInserters.fromFormData(formData))
                .retrieve()
                .bodyToMono(String.class)
                .block(Duration.ofSeconds(10));

        return extractAccessToken(response);
    }

    private String requestPasswordAdminToken() throws Exception {
        MultiValueMap<String, String> formData = new LinkedMultiValueMap<>();
        formData.add(
                "client_id",
                keycloakProperties.getAdminClientId() == null || keycloakProperties.getAdminClientId().isBlank()
                        ? "admin-cli"
                        : keycloakProperties.getAdminClientId()
        );
        formData.add("grant_type", "password");
        formData.add("username", keycloakProperties.getAdminUsername());
        formData.add("password", keycloakProperties.getAdminPassword());

        String response = keycloakTokenWebClient.post()
                .uri(keycloakProperties.getAdminTokenUri())
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(BodyInserters.fromFormData(formData))
                .retrieve()
                .bodyToMono(String.class)
                .block(Duration.ofSeconds(10));

        return extractAccessToken(response);
    }

    private String extractAccessToken(String response) throws Exception {
        ObjectMapper mapper = new ObjectMapper();
        JsonNode node = mapper.readTree(response);
        JsonNode tokenNode = node.get("access_token");
        if (tokenNode == null || tokenNode.asText().isBlank()) {
            throw new IllegalStateException("Reponse Keycloak sans access_token");
        }
        return tokenNode.asText();
    }

    /**
     * Envoie un lien de récupération de compte
     * Permet à l'utilisateur de se connecter même s'il a oublié son mot de passe
     */
    @Transactional
    public void initiateAccountRecovery(String email) throws Exception {
        Optional<Utilisateur> userOpt = utilisateurRepository.findByEmail(email);

        if (!userOpt.isPresent()) {
            return;
        }

        Utilisateur user = userOpt.get();

        List<PasswordResetToken> previous = tokenRepository.findByUserAndTypeAndUsedFalse(user, "ACCOUNT_RECOVERY");
        for (PasswordResetToken p : previous) {
            p.setUsed(true);
            p.setUsedAt(LocalDateTime.now());
            tokenRepository.save(p);
        }

        // Générer un token de récupération
        String token = UUID.randomUUID().toString();
        LocalDateTime expiryTime = LocalDateTime.now().plusHours(TOKEN_EXPIRATION_HOURS);

        PasswordResetToken recoveryToken = new PasswordResetToken();
        recoveryToken.setToken(token);
        recoveryToken.setUser(user);
        recoveryToken.setExpiryTime(expiryTime);
        recoveryToken.setUsed(false);
        recoveryToken.setType("ACCOUNT_RECOVERY");
        tokenRepository.save(recoveryToken);

        // Envoyer l'email
        String base = resolveBaseUrl(null);
        String recoveryLink = base + "/#/recover-account?token=" + token;
        emailService.sendAccountRecoveryEmail(
            user.getEmail(),
            user.getNomComplet(),
            recoveryLink
        );
    }

    /**
     * Enregistre une tentative de connexion échouée
     */
    @Transactional
    public void recordFailedLoginAttempt(String email) {
        Optional<Utilisateur> userOpt = utilisateurRepository.findByEmail(email);
        if (userOpt.isPresent()) {
            Utilisateur user = userOpt.get();
            user.setFailedLoginAttempts(user.getFailedLoginAttempts() + 1);
            user.setLastFailedLoginTime(LocalDateTime.now());
            utilisateurRepository.save(user);
        }
    }

    /**
     * Réinitialise les tentatives de connexion échouées
     */
    @Transactional
    public void resetFailedLoginAttempts(String email) {
        Optional<Utilisateur> userOpt = utilisateurRepository.findByEmail(email);
        if (userOpt.isPresent()) {
            Utilisateur user = userOpt.get();
            user.setFailedLoginAttempts(0);
            utilisateurRepository.save(user);
        }
    }

    /**
     * Vérifie si le compte est verrouillé après trop de tentatives échouées
     */
    private boolean isAccountLocked(Utilisateur user) {
        if (user.getFailedLoginAttempts() < MAX_ATTEMPTS) {
            return false;
        }

        LocalDateTime lastAttempt = user.getLastFailedLoginTime();
        if (lastAttempt == null) {
            return false;
        }

        LocalDateTime unlockTime = lastAttempt.plusMinutes(ATTEMPT_RESET_MINUTES);
        return LocalDateTime.now().isBefore(unlockTime);
    }

    /**
     * Obtient le nombre de tentatives restantes avant verrouillage
     */
    public int getRemainingAttempts(String email) {
        Optional<Utilisateur> userOpt = utilisateurRepository.findByEmail(email);
        if (!userOpt.isPresent()) {
            return MAX_ATTEMPTS;
        }

        Utilisateur user = userOpt.get();
        int remaining = MAX_ATTEMPTS - user.getFailedLoginAttempts();
        return Math.max(0, remaining);
    }
}


