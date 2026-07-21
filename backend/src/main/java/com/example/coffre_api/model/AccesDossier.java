package com.example.coffre_api.model;

import com.example.coffre_api.model.enums.PermissionType;
import jakarta.persistence.*;
import lombok.Data;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "acces_dossier")
@Data
public class AccesDossier {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne
    @JoinColumn(name = "dossier_id", nullable = false)
    private Dossier dossier;

    @ManyToOne
    @JoinColumn(name = "utilisateur_id", nullable = false)
    private Utilisateur utilisateur;

    @Enumerated(EnumType.STRING)
    private PermissionType niveauPermission;

    private Boolean inheritance = true; // si vrai, les droits s’appliquent aux sous‑dossiers et documents

    private UUID grantedBy;
    private LocalDateTime grantedAt;
}