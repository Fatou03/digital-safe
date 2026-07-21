package com.example.coffre_api.model.enums;

public enum PermissionType {
    VIEW,      // Metadata-only access without content download
    READ,      // Can view content but not download
    WRITE,     // Can modify
    DELETE,    // Can delete
    SHARE,     // Can share with others
    DOWNLOAD   // Can download to device
}