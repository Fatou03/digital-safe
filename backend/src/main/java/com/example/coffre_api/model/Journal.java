package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "journal")
@Data
public class Journal {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    private UUID utilisateurId;
    @Column(length = 255)
    private String utilisateurNom;
    @Column(length = 255)
    private String utilisateurEmail;
    @Column(length = 50)
    private String action;
    @Column(columnDefinition = "TEXT")
    private String description;
    @Column(length = 45) // IPv6 max length
    private String ipAddress;
    @Column(length = 512)
    private String userAgent;
    private UUID organisationId;
    @Column(length = 20)
    private String statut; // SUCCESS, FAILED

    @CreationTimestamp
    private LocalDateTime timestamp;
}