package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "dossier")
@Data
public class Dossier {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false)
    private String nom;

    private UUID ownerId;
    private UUID organisationId;
    private UUID parentId;

    @CreationTimestamp
    private LocalDateTime createdAt;
}