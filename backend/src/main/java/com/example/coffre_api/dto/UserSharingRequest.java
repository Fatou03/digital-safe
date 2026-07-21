package com.example.coffre_api.dto;

import com.example.coffre_api.model.enums.PermissionType;
import lombok.Data;
import java.util.UUID;

@Data
public class UserSharingRequest {
    private UUID documentId;
    private UUID recipientId;
    private String encryptedDEKForUserBase64;
    private String ivDEKBase64;
    private String macDEKBase64;
    private String senderPublicKeyBase64;
    private PermissionType permission;
}
