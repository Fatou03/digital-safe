package com.example.coffre_api.model;

import com.example.coffre_api.model.enums.NatureDocument;
import com.example.coffre_api.model.enums.DocumentStatus;
import com.example.coffre_api.model.enums.DocumentVisibility;
import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "document")
@Data
public class Document {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false)
    private String nom;

    private String mimeType;
    private Long taille;

    @Enumerated(EnumType.STRING)
    private NatureDocument nature;

    /// Libellé libre lorsque [nature] == AUTRE (ex. « Attestation employeur »).
    @Column(length = 255)
    private String natureLibelle;

    @Enumerated(EnumType.STRING)
    private DocumentStatus statut = DocumentStatus.ACTIVE;

    @Enumerated(EnumType.STRING)
    @Column
    private DocumentVisibility visibility = DocumentVisibility.PRIVATE;

    /**
     * Utilisé lorsque visibility == ORG_ROLES (CSV : ORG_ADMIN,ORG_MANAGER,...).
     */
    @Column(length = 255)
    private String visibilityRoles;

    @Column(columnDefinition = "bytea")
    private byte[] checksumSHA256;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] encryptedDEK;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] ivDEK;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] ivFile;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] macDEK;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] macFile;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] senderPublicKey;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] signature;

    @Column(nullable = false)
    private UUID ownerId;

    private UUID organisationId;
    private UUID dossierId;

    @Column(nullable = false, unique = true)
    private String cheminMinio; // nom de l'objet dans MinIO

    @CreationTimestamp
    private LocalDateTime createdAt;
}
