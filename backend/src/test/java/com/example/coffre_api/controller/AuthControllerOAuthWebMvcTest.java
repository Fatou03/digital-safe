package com.example.coffre_api.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.example.coffre_api.dto.OAuthTokenExchangeRequest;
import com.example.coffre_api.dto.PasswordLoginRequest;
import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.repository.UtilisateurRepository;
import com.example.coffre_api.service.InscriptionService;
import com.example.coffre_api.service.JournalService;
import com.example.coffre_api.service.KeycloakOAuthTokenService;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.LinkedHashMap;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.reactive.function.client.WebClient;

@WebMvcTest(controllers = AuthController.class)
@AutoConfigureMockMvc(addFilters = false)
class AuthControllerOAuthWebMvcTest {

    private static final ObjectMapper OBJECT_MAPPER = new ObjectMapper();

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private InscriptionService inscriptionService;

    @MockitoBean
    private KeycloakOAuthTokenService keycloakOAuthTokenService;

    @MockitoBean
    private JournalService journalService;

    @MockitoBean
    private UtilisateurRepository utilisateurRepository;

    @MockitoBean
    private WebClient keycloakWebClient;

    @MockitoBean
    private KeycloakProperties keycloakProperties;

    @Test
    void postOAuthTokenReturnsKeycloakPayload() throws Exception {
        when(keycloakOAuthTokenService.exchange(any(OAuthTokenExchangeRequest.class)))
                .thenReturn(Map.of("access_token", "tok", "token_type", "Bearer"));

        Map<String, String> payload = new LinkedHashMap<>();
        payload.put("code", "c1");
        payload.put("redirectUri", "http://localhost:9/");
        payload.put("codeVerifier", "pv");

        mockMvc.perform(
                        post("/api/auth/oauth/token")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(OBJECT_MAPPER.writeValueAsString(payload)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.access_token").value("tok"));
    }

    @Test
    void postPasswordLoginReturnsTokens() throws Exception {
        when(keycloakOAuthTokenService.loginWithPassword(any(PasswordLoginRequest.class)))
                .thenReturn(Map.of("access_token", "pw", "token_type", "Bearer"));

        Map<String, String> payload = new LinkedHashMap<>();
        payload.put("username", "a@b.com");
        payload.put("password", "x");

        mockMvc.perform(
                        post("/api/auth/login/password")
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(OBJECT_MAPPER.writeValueAsString(payload)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.access_token").value("pw"));
    }
}
