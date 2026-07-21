package com.example.coffre_api.config;

import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;

@Data
@ConfigurationProperties(prefix = "keycloak")
public class KeycloakProperties {
    private String authServerUrl;
    private String realm;
    private String clientId;
    private String clientSecret;
    private String adminUsername;
    private String adminPassword;
    private String adminRealm;
    private String adminClientId;
    private String adminTokenUri;
    private String tokenUri;
    /** Client public utilise par le SPA (flux authorization code + PKCE). */
    private String spaClientId = "coffre-api-client";

    /** Timeout TCP connexion vers Keycloak (ms). */
    private int connectTimeoutMs = 10_000;

    /** Timeout lecture reponse Keycloak (s). Augmenter si Keycloak est lent au demarrage. */
    private int responseTimeoutSeconds = 45;
}
