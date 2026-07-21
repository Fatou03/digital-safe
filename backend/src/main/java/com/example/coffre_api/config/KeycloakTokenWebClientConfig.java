package com.example.coffre_api.config;

import io.netty.channel.ChannelOption;
import java.time.Duration;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.reactive.ReactorClientHttpConnector;
import org.springframework.web.reactive.function.client.WebClient;
import reactor.netty.http.client.HttpClient;

/**
 * Client HTTP dedie aux appels token Keycloak (timeouts explicites : evite blocages indefinis et
 * erreurs peu claires si Keycloak est lent ou injoignable).
 */
@Configuration
@RequiredArgsConstructor
public class KeycloakTokenWebClientConfig {

    private final KeycloakProperties keycloakProperties;

    @Bean(name = "keycloakTokenWebClient")
    WebClient keycloakTokenWebClient() {
        int connectMs = Math.max(1_000, keycloakProperties.getConnectTimeoutMs());
        int responseSec = Math.max(5, keycloakProperties.getResponseTimeoutSeconds());
        HttpClient httpClient = HttpClient.create()
                .option(ChannelOption.CONNECT_TIMEOUT_MILLIS, connectMs)
                .responseTimeout(Duration.ofSeconds(responseSec));
        return WebClient.builder()
                .clientConnector(new ReactorClientHttpConnector(httpClient))
                .build();
    }
}
