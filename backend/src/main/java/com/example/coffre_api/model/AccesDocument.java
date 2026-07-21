package com.example.coffre_api.model;

import com.example.coffre_api.model.enums.PermissionType;
import jakarta.persistence.*;
import lombok.Data;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "acces_document")
@Data
public class AccesDocument {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne
    @JoinColumn(name = "document_id", nullable = false)
    private Document document;

    @ManyToOne
    @JoinColumn(name = "utilisateur_id", nullable = false)
    private Utilisateur utilisateur;

    @Enumerated(EnumType.STRING)
    private PermissionType niveauPermission;
    
    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] encryptedDEKForUser;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] ivDEK;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] macDEK;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] senderPublicKey;

    private UUID grantedBy;
    private LocalDateTime grantedAt;
}