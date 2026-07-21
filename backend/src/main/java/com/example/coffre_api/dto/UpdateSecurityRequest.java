package com.example.coffre_api.dto;

import lombok.Data;

@Data
public class UpdateSecurityRequest {
    private Boolean antiCapture;
    private Boolean antiCopie;
    private Boolean filigraneActif;
}
