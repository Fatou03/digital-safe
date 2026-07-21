package com.example.coffre_api.model;

import jakarta.persistence.*;
import lombok.Data;
import java.util.UUID;

@Entity
@Table(name = "parametre_securite")
@Data
public class ParametreSecurite {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @OneToOne
    @JoinColumn(name = "organisation_id", nullable = false)
    private Organisation organisation;

    private Boolean antiCapture = true;
    private Boolean antiCopie = true;
    private Boolean filigraneActif = false;
    private String modeleFiligrane;
    private Boolean partageExterne = true;
    private Boolean telechargementAutorise = true;
}