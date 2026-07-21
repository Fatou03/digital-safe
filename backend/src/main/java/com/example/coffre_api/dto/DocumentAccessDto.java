package com.example.coffre_api.dto;

import java.time.LocalDateTime;
import java.util.UUID;

public record DocumentAccessDto(
        UUID id,
        UUID utilisateurId,
        String email,
        String permission,
        UUID grantedBy,
        LocalDateTime grantedAt
) {
}

