package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Data;
import org.hibernate.annotations.CreationTimestamp;
import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "lien_partage")
@Data
public class LienPartage {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false, unique = true)
    private String token;

    @ManyToOne
    @JoinColumn(name = "document_id", nullable = false)
    private Document document;

    private UUID createurId;

    private String motDePasseHash; // optionnel

    @Column(nullable = false, columnDefinition = "bytea")
    private byte[] encryptedDEKForLink;

    private LocalDateTime dateExpiration;
    private Integer accesMaximum;
    private Integer accesActuel = 0;
    private Boolean actif = true;
    
    @Column(nullable = false)
    private Boolean allowDownload = true;

    @CreationTimestamp
    private LocalDateTime createdAt;
}