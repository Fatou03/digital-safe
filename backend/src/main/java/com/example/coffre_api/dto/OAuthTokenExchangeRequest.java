package com.example.coffre_api.dto;

import jakarta.validation.constraints.NotBlank;

public record OAuthTokenExchangeRequest(
        @NotBlank String code,
        @NotBlank String redirectUri,
        @NotBlank String codeVerifier
) {
}
