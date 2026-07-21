package com.example.coffre_api.service;

import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.dto.OAuthTokenExchangeRequest;
import com.example.coffre_api.dto.PasswordLoginRequest;
import com.example.coffre_api.dto.RefreshTokenRequest;
import com.example.coffre_api.util.SecurityUtils;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.URI;
import java.time.Duration;
import java.util.Map;
import java.net.SocketTimeoutException;
import java.util.concurrent.TimeoutException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Service;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.reactive.function.BodyInserters;
import org.springframework.web.reactive.function.client.WebClient;
import org.springframework.web.reactive.function.client.WebClientResponseException;
import org.springframework.web.server.ResponseStatusException;

@Service
@Slf4j
public class KeycloakOAuthTokenService {

    private final KeycloakProperties keycloakProperties;
    private final ObjectMapper objectMapper;
    private final WebClient keycloakTokenWebClient;
    private final EnhancedRateLimitingService enhancedRateLimitingService;

    public KeycloakOAuthTokenService(
            KeycloakProperties keycloakProperties,
            ObjectMapper objectMapper,
            @Qualifier("keycloakTokenWebClient") WebClient keycloakTokenWebClient,
            EnhancedRateLimitingService enhancedRateLimitingService) {
        this.keycloakProperties = keycloakProperties;
        this.objectMapper = objectMapper;
        this.keycloakTokenWebClient = keycloakTokenWebClient;
        this.enhancedRateLimitingService = enhancedRateLimitingService;
    }

    /**
     * Delai max pour {@code block()} : un peu au-dessus du responseTimeout Netty pour laisser la
     * pile remonter l erreur proprement.
     */
    private Duration blockTimeout() {
        return Duration.ofSeconds((long) keycloakProperties.getResponseTimeoutSeconds() + 15L);
    }

    private String postFormToTokenEndpoint(MultiValueMap<String, String> form) {
        String tokenUri = keycloakProperties.getTokenUri();
        return keycloakTokenWebClient.post()
                .uri(URI.create(tokenUri))
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(BodyInserters.fromFormData(form))
                .retrieve()
                .bodyToMono(String.class)
                .block(blockTimeout());
    }

    private static boolean isLikelyTimeout(Throwable e) {
        for (Throwable t = e; t != null; t = t.getCause()) {
            if (t instanceof TimeoutException) {
                return true;
            }
            if (t instanceof SocketTimeoutException) {
                return true;
            }
            String cn = t.getClass().getName();
            if (cn != null && cn.toLowerCase().contains("timeout")) {
                return true;
            }
            String msg = t.getMessage();
            if (msg != null && msg.contains("Timeout")) {
                return true;
            }
        }
        return false;
    }

    private ResponseStatusException keycloakUnreachable(String action, Exception e) {
        String tokenUri = keycloakProperties.getTokenUri();
        String hint = keycloakProperties.getAuthServerUrl();
        log.error("{} — Keycloak injoignable ou trop lent ({}). Verifiez l URL et que le service tourne.", action, tokenUri, e);
        return new ResponseStatusException(
                HttpStatus.BAD_GATEWAY,
                "Keycloak ne repond pas a temps. Endpoint: "
                        + tokenUri
                        + ". Verifiez que Keycloak est demarre et accessible depuis cette API"
                        + (hint != null ? " (auth-server-url: " + hint + ")." : "."));
    }

    public Map<String, Object> exchange(OAuthTokenExchangeRequest request) {
        validateRedirectUri(request.redirectUri());

        MultiValueMap<String, String> form = new LinkedMultiValueMap<>();
        form.add("grant_type", "authorization_code");
        form.add("client_id", keycloakProperties.getSpaClientId());
        form.add("code", request.code());
        form.add("redirect_uri", request.redirectUri());
        form.add("code_verifier", request.codeVerifier());

        try {
            String body = postFormToTokenEndpoint(form);
            if (body == null || body.isBlank()) {
                throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Reponse Keycloak vide");
            }
            return objectMapper.readValue(body, new TypeReference<>() {});
        } catch (WebClientResponseException e) {
            log.warn("Keycloak token error: {}", e.getResponseBodyAsString());
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY, "Echange de jeton Keycloak refuse");
        } catch (ResponseStatusException e) {
            throw e;
        } catch (Exception e) {
            if (isLikelyTimeout(e)) {
                throw keycloakUnreachable("Echange code OAuth", e);
            }
            log.error("Echec echange code OAuth", e);
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY, "Impossible de contacter Keycloak pour les jetons");
        }
    }

    /**
     * Resource Owner Password (direct access grants) — appele depuis le navigateur via l'API pour
     * eviter le blocage CORS sur l'endpoint token de Keycloak.
     * 
     * Protection renforcee contre les attaques par force brute :
     * - Verification du verrouillage de compte
     * - Enregistrement des echecs de connexion
     * - Delai exponentiel progressif
     */
    public Map<String, Object> loginWithPassword(PasswordLoginRequest request) {
        String username = request.username().trim().toLowerCase();
        String clientIp = SecurityUtils.getClientIp();
        
        // Verification si le compte est verrouille
        if (enhancedRateLimitingService.isAccountLocked(username)) {
            log.warn("Tentative de connexion sur compte verrouille: {}", username);
            throw new ResponseStatusException(
                HttpStatus.TOO_MANY_REQUESTS,
                "Compte temporairement bloque apres trop de tentatives. Reessayez dans 15 minutes.");
        }
        
        MultiValueMap<String, String> form = new LinkedMultiValueMap<>();
        form.add("grant_type", "password");
        form.add("client_id", keycloakProperties.getSpaClientId());
        form.add("username", username);
        form.add("password", request.password());
        form.add("scope", "openid profile email");

        try {
            String body = postFormToTokenEndpoint(form);
            if (body == null || body.isBlank()) {
                throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Reponse Keycloak vide");
            }
            
            // Succes : reinitialiser les compteurs d'echecs
            enhancedRateLimitingService.resetFailedAttempts(username);
            enhancedRateLimitingService.resetExponentialDelay(clientIp);
            
            return objectMapper.readValue(body, new TypeReference<>() {});
        } catch (WebClientResponseException e) {
            // Echec d'authentification : enregistrer et appliquer les protections
            enhancedRateLimitingService.recordFailedAttempt(username);
            long delay = enhancedRateLimitingService.getExponentialDelay(clientIp);
            
            if (delay > 0) {
                try {
                    Thread.sleep(delay * 1000);
                } catch (InterruptedException ie) {
                    Thread.currentThread().interrupt();
                }
            }
            
            String raw = e.getResponseBodyAsString();
            log.warn("Keycloak password grant error ({}): {}", e.getStatusCode(), raw);

            String desc = null;
            try {
                if (raw != null && !raw.isBlank()) {
                    Map<String, Object> decoded = objectMapper.readValue(raw, new TypeReference<>() {});
                    Object d = decoded.get("error_description");
                    if (d instanceof String s && !s.isBlank()) {
                        desc = s;
                    }
                }
            } catch (Exception ignored) {
            }

            String message = "Identifiants invalides ou acces Keycloak refuse";
            if (desc != null) {
                String d = desc.toLowerCase();
                if (d.contains("account is not fully set up") || d.contains("account is not fully setup")) {
                    message = "Compte non finalise cote Keycloak (mot de passe non defini). Si vous avez ete invite dans une organisation, utilisez d abord le lien d invitation pour definir votre mot de passe.";
                } else if (d.contains("invalid user credentials")) {
                    message = "Identifiants invalides";
                } else if (d.contains("account disabled")) {
                    message = "Compte desactive. Contactez un administrateur.";
                } else if (d.contains("temporarily disabled")) {
                    message = "Compte temporairement bloque apres trop de tentatives. Reessayez plus tard.";
                }
            }

            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, message);
        } catch (ResponseStatusException e) {
            throw e;
        } catch (Exception e) {
            if (isLikelyTimeout(e)) {
                throw keycloakUnreachable("Connexion mot de passe", e);
            }
            log.error("Echec connexion mot de passe Keycloak", e);
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY, "Impossible de contacter Keycloak pour la connexion");
        }
    }
    
    /**
     * Rafraichit un access_token via refresh_token — proxifie par l API pour eviter CORS sur le web.
     */
    public Map<String, Object> refresh(RefreshTokenRequest request) {
        MultiValueMap<String, String> form = new LinkedMultiValueMap<>();
        form.add("grant_type", "refresh_token");
        form.add("client_id", keycloakProperties.getSpaClientId());
        form.add("refresh_token", request.refreshToken());
        form.add("scope", "openid profile email");

        try {
            String body = postFormToTokenEndpoint(form);
            if (body == null || body.isBlank()) {
                throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Reponse Keycloak vide");
            }
            return objectMapper.readValue(body, new TypeReference<>() {});
        } catch (WebClientResponseException e) {
            log.warn("Keycloak refresh grant error: {}", e.getResponseBodyAsString());
            throw new ResponseStatusException(
                    HttpStatus.UNAUTHORIZED, "Session expiree. Reconnectez-vous.");
        } catch (ResponseStatusException e) {
            throw e;
        } catch (Exception e) {
            if (isLikelyTimeout(e)) {
                throw keycloakUnreachable("Refresh token", e);
            }
            log.error("Echec refresh token Keycloak", e);
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY, "Impossible de contacter Keycloak pour rafraichir la session");
        }
    }

    public void logout(RefreshTokenRequest request) {
        MultiValueMap<String, String> form = new LinkedMultiValueMap<>();
        form.add("client_id", keycloakProperties.getSpaClientId());
        form.add("refresh_token", request.refreshToken());
        if (keycloakProperties.getClientSecret() != null && !keycloakProperties.getClientSecret().isBlank()) {
            form.add("client_secret", keycloakProperties.getClientSecret());
        }

        String logoutUri = keycloakProperties.getTokenUri().replace("/token", "/logout");
        try {
            keycloakTokenWebClient.post()
                    .uri(URI.create(logoutUri))
                    .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                    .body(BodyInserters.fromFormData(form))
                    .retrieve()
                    .toBodilessEntity()
                    .block(blockTimeout());
        } catch (WebClientResponseException e) {
            log.warn("Keycloak logout error ({}): {}", e.getStatusCode(), e.getResponseBodyAsString());
        } catch (Exception e) {
            log.warn("Keycloak logout unreachable: {}", e.getMessage());
        }
    }

    /**
     * Limite les redirect_uri aux hotes locaux (dev). Pour la production, elargir via configuration.
     */
    void validateRedirectUri(String redirectUri) {
        URI uri;
        try {
            uri = URI.create(redirectUri);
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "redirect_uri invalide");
        }
        String scheme = uri.getScheme();
        if (scheme == null
                || (!"http".equalsIgnoreCase(scheme) && !"https".equalsIgnoreCase(scheme))) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Scheme redirect_uri interdit");
        }
        String host = uri.getHost();
        if (host == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Host redirect_uri manquant");
        }
        host = host.toLowerCase();
        if (!"localhost".equals(host) && !"127.0.0.1".equals(host)) {
            throw new ResponseStatusException(
                    HttpStatus.BAD_REQUEST, "Host redirect_uri non autorise (localhost uniquement)");
        }
    }
}
