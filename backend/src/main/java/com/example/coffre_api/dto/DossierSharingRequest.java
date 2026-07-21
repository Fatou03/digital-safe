package com.example.coffre_api.dto;

import com.example.coffre_api.model.enums.PermissionType;
import jakarta.validation.constraints.NotNull;
import java.util.UUID;
import lombok.Data;

@Data
public class DossierSharingRequest {
    @NotNull
    private UUID dossierId;
    @NotNull
    private UUID recipientId;
    @NotNull
    private PermissionType permission;
    private Boolean inheritance = true;
}
