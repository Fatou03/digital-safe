package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.CreationTimestamp;

import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "message")
@Getter
@Setter
public class Message {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "discussion_id", nullable = false)
    private Discussion discussion;

    @Column(name = "utilisateur_id", nullable = false)
    private UUID utilisateurId;

    @Column(name = "contenu_chiffre", nullable = false, columnDefinition = "TEXT")
    private String contenuChiffre;

    @Column(nullable = false)
    private String nonce;

    @Column(name = "tag_mac", nullable = false)
    private String tagMac;

    @Column(name = "signature_ed25519", nullable = false, columnDefinition = "TEXT")
    private String signatureEd25519;

    @CreationTimestamp
    @Column(name = "date_creation", nullable = false, updatable = false)
    private LocalDateTime dateCreation;
}
