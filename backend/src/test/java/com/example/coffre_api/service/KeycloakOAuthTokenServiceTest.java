package com.example.coffre_api.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.dto.OAuthTokenExchangeRequest;
import com.example.coffre_api.dto.PasswordLoginRequest;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.Map;
import okhttp3.mockwebserver.MockResponse;
import okhttp3.mockwebserver.MockWebServer;
import okhttp3.mockwebserver.RecordedRequest;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.reactive.function.client.WebClient;
import org.springframework.web.server.ResponseStatusException;

class KeycloakOAuthTokenServiceTest {

    private MockWebServer server;

    @BeforeEach
    void setUp() throws Exception {
        server = new MockWebServer();
        server.start();
    }

    @AfterEach
    void tearDown() throws Exception {
        server.shutdown();
    }

    private static Map<String, String> parseUrlEncodedForm(String body) {
        Map<String, String> out = new LinkedHashMap<>();
        if (body == null || body.isEmpty()) {
            return out;
        }
        for (String pair : body.split("&")) {
            int eq = pair.indexOf('=');
            if (eq <= 0) {
                continue;
            }
            String key = URLDecoder.decode(pair.substring(0, eq), StandardCharsets.UTF_8);
            String val = URLDecoder.decode(pair.substring(eq + 1), StandardCharsets.UTF_8);
            out.put(key, val);
        }
        return out;
    }

    @Test
    void exchangePostsAuthorizationCodeAndPkce() throws Exception {
        server.enqueue(
                new MockResponse()
                        .setBody("{\"access_token\":\"at1\",\"id_token\":\"id1\",\"refresh_token\":\"r1\"}")
                        .addHeader("Content-Type", "application/json"));

        KeycloakProperties props = new KeycloakProperties();
        props.setTokenUri(server.url("/realms/coffre-fort/protocol/openid-connect/token").toString());
        props.setSpaClientId("coffre-api-client");

        EnhancedRateLimitingService rateLimitingService = new EnhancedRateLimitingService();
        KeycloakOAuthTokenService svc =
                new KeycloakOAuthTokenService(props, new ObjectMapper(), WebClient.builder().build(), rateLimitingService);
        var out = svc.exchange(new OAuthTokenExchangeRequest("my-code", "http://localhost:1234/", "verifier-secret"));

        assertEquals("at1", out.get("access_token"));
        RecordedRequest req = server.takeRequest();
        assertEquals("POST", req.getMethod());
        String rawBody = req.getBody().readUtf8();
        Map<String, String> form = parseUrlEncodedForm(rawBody);

        assertEquals("authorization_code", form.get("grant_type"));
        assertEquals("coffre-api-client", form.get("client_id"));
        assertEquals("my-code", form.get("code"));
        assertEquals("http://localhost:1234/", form.get("redirect_uri"));
        assertEquals("verifier-secret", form.get("code_verifier"));
    }

    @Test
    void loginWithPasswordPostsResourceOwnerGrant() throws Exception {
        server.enqueue(
                new MockResponse()
                        .setBody("{\"access_token\":\"pw-at\",\"token_type\":\"Bearer\"}")
                        .addHeader("Content-Type", "application/json"));

        KeycloakProperties props = new KeycloakProperties();
        props.setTokenUri(server.url("/token").toString());
        props.setSpaClientId("coffre-api-client");

        EnhancedRateLimitingService rateLimitingService = new EnhancedRateLimitingService();
        KeycloakOAuthTokenService svc =
                new KeycloakOAuthTokenService(props, new ObjectMapper(), WebClient.builder().build(), rateLimitingService);
        var out = svc.loginWithPassword(new PasswordLoginRequest("user@ex.com", "secret"));

        assertEquals("pw-at", out.get("access_token"));
        RecordedRequest req = server.takeRequest();
        String rawBody = req.getBody().readUtf8();
        Map<String, String> form = parseUrlEncodedForm(rawBody);
        assertEquals("password", form.get("grant_type"));
        assertEquals("coffre-api-client", form.get("client_id"));
        assertEquals("user@ex.com", form.get("username"));
        assertEquals("secret", form.get("password"));
    }

    @Test
    void exchangeRejectsNonLocalhostRedirect() {
        KeycloakProperties props = new KeycloakProperties();
        props.setTokenUri(server.url("/token").toString());
        props.setSpaClientId("coffre-api-client");
        EnhancedRateLimitingService rateLimitingService = new EnhancedRateLimitingService();
        KeycloakOAuthTokenService svc =
                new KeycloakOAuthTokenService(props, new ObjectMapper(), WebClient.builder().build(), rateLimitingService);

        ResponseStatusException ex =
                assertThrows(
                        ResponseStatusException.class,
                        () -> svc.exchange(new OAuthTokenExchangeRequest("c", "https://evil.com/cb", "v")));

        assertEquals(HttpStatus.BAD_REQUEST, ex.getStatusCode());
    }
}
