package com.example.coffre_api.dto;

import lombok.Data;

@Data
public class InvitationRequest {
    private String email;
    private String nomComplet;
    private String roleNom; // ex: ORG_ADMIN, ORG_MANAGER, ORG_CONSULTANT
}