package com.example.coffre_api.dto;

import lombok.Data;

@Data
public class FinalisationRequest {
    private String saltUserBase64;
    private String encryptedKEKPasswordBase64;
    private String encryptedKEKRecoveryBase64;
    private String encryptedPrivateKeyBase64;
    private String publicKeyBase64;
    private String encryptedPrivateEncryptionKeyBase64;
    private String publicEncryptionKeyBase64;
}