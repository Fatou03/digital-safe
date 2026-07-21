package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Data;
import java.util.UUID;

@Entity
@Table(name = "parametre_securite_utilisateur")
@Data
public class ParametreSecuriteUtilisateur {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @OneToOne
    @JoinColumn(name = "utilisateur_id", nullable = false)
    private Utilisateur utilisateur;

    private Boolean antiCapture = true;
    private Boolean antiCopie = true;
    private Boolean filigraneActif = false;
    private String modeleFiligrane;
    private Boolean partageExterne = true;
    private Boolean telechargementAutorise = true;
}