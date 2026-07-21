package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.CreationTimestamp;

import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "discussion_membre")
@IdClass(DiscussionMembreId.class)
@Getter
@Setter
public class DiscussionMembre {

    @Id
    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "discussion_id", nullable = false)
    private Discussion discussion;

    @Id
    @Column(name = "utilisateur_id", nullable = false)
    private UUID utilisateurId;

    @Column(name = "wrapped_dek_discussion", nullable = false, columnDefinition = "BYTEA")
    private byte[] wrappedDekDiscussion;

    @Column(name = "nonce_dek", nullable = false)
    private String nonceDek;

    @Column(name = "mac_dek", nullable = false)
    private String macDek;

    @CreationTimestamp
    @Column(name = "date_adhesion", nullable = false, updatable = false)
    private LocalDateTime dateAdhesion;
}
