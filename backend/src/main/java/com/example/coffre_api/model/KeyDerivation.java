package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "key_derivation")
@Data
public class KeyDerivation {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @OneToOne
    @JoinColumn(name = "utilisateur_id", nullable = false)
    private Utilisateur utilisateur;

    @Column(nullable = false)
    private String algorithme = "PBKDF2";

    @Column(nullable = false)
    private Integer iterations = 100000;

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] salt;

    @CreationTimestamp
    private LocalDateTime createdAt;
}