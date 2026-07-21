package com.example.coffre_api.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

@Data
public class UpdateMemberRoleRequest {
    @NotBlank(message = "Le role est obligatoire")
    private String roleNom;
}
