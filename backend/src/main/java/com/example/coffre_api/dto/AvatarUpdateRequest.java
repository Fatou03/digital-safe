package com.example.coffre_api.dto;

import lombok.Data;

@Data
public class AvatarUpdateRequest {
    /// Data URL ou base64 image/jpeg|png|webp ; max ~500 Ko côté service.
    private String avatarBase64;
}
