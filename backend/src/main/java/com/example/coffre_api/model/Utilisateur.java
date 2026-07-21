package com.example.coffre_api.model;

import com.example.coffre_api.model.enums.TypeCompte;
import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;
import java.time.LocalDateTime;
import java.util.List;
import java.util.UUID;


@Entity
@Table(name = "utilisateur")
@Data
public class Utilisateur {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false, unique = true)
    private String keycloakId;

    @Column(nullable = false, unique = true)
    private String email;

    @Column
    private String motDePasse; // Pour la récupération de compte hors Keycloak

    @Column(nullable = false)
    private String nomComplet;

    @Column
    private int failedLoginAttempts = 0;

    @Column
    private LocalDateTime lastFailedLoginTime;

   @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private TypeCompte typeCompte;

    @JdbcTypeCode(SqlTypes.VARBINARY)
    @Column(nullable = false)
    private byte[] encryptedKEKPassword;

    @JdbcTypeCode(SqlTypes.VARBINARY)
    @Column(nullable = false)
    private byte[] encryptedKEKRecovery;

    @JdbcTypeCode(SqlTypes.VARBINARY)
    @Column(nullable = false)
    private byte[] encryptedPrivateKey; // Ed25519 privée chiffrée

    @JdbcTypeCode(SqlTypes.VARBINARY)
    @Column(nullable = false)
    private byte[] publicKey; // Ed25519 publique

    @JdbcTypeCode(SqlTypes.VARBINARY)
    @Column(nullable = false)
    private byte[] encryptedPrivateEncryptionKey; // RSA privée chiffrée

    @JdbcTypeCode(SqlTypes.VARBINARY)
    @Column(nullable = false)
    private byte[] publicEncryptionKey; // RSA publique

    @CreationTimestamp
    private LocalDateTime createdAt;

    /// Photo de profil (data URL base64 ou base64 brut), optionnel.
    @Column(columnDefinition = "TEXT")
    private String avatarBase64;

    @OneToOne(mappedBy = "utilisateur", cascade = CascadeType.ALL, fetch = FetchType.LAZY)
    private KeyDerivation keyDerivation;

    @OneToMany(mappedBy = "utilisateur", cascade = CascadeType.ALL, fetch = FetchType.LAZY)
    private List<UtilisateurRoleOrganisation> roles;
}
