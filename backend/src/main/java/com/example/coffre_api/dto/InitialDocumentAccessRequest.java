package com.example.coffre_api.dto;

import java.util.UUID;

public record InitialDocumentAccessRequest(
        UUID recipientId,
        String permission,
        String encryptedDEKForUserBase64,
        String ivDEKBase64,
        String macDEKBase64,
        String senderPublicKeyBase64
) {
}

