package com.example.coffre_api.config;

import io.netty.channel.ChannelOption;
import java.time.Duration;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;
import org.springframework.http.client.reactive.ReactorClientHttpConnector;
import reactor.netty.http.client.HttpClient;

import org.springframework.web.reactive.function.client.WebClient;

@Configuration
@RequiredArgsConstructor
public class KeycloakClientConfig {

    private final KeycloakProperties keycloakProperties;

    @Bean
    @Primary
    public WebClient keycloakWebClient() {
        int connectMs = Math.max(1_000, keycloakProperties.getConnectTimeoutMs());
        int responseSec = Math.max(5, keycloakProperties.getResponseTimeoutSeconds());
        HttpClient httpClient = HttpClient.create()
                .option(ChannelOption.CONNECT_TIMEOUT_MILLIS, connectMs)
                .responseTimeout(Duration.ofSeconds(responseSec));

        return WebClient.builder()
                .baseUrl(keycloakProperties.getAuthServerUrl())
                .clientConnector(new ReactorClientHttpConnector(httpClient))
                .build();
    }
}
