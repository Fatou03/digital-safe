package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "organisation")
@Data
public class Organisation {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false)
    private String nom;

    @Column
    private String secteur;

    @Column
    private String adresse;

    @Column(name = "siret_legal", unique = true)
    private String ninea;

    @Column(nullable = false, unique = true)
    private String keycloakGroupId;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(columnDefinition = "TEXT")
    private String logoBase64;

    @Column
    private String siteWeb;

    @Column
    private String telephone;

    @Column
    private Integer nombreMembres;

    @Column
    private Integer nombreDocuments;

    @Column
    private LocalDateTime lastActivityAt;

    @CreationTimestamp
    private LocalDateTime createdAt;
}
