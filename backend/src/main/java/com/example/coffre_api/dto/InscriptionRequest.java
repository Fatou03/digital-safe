package com.example.coffre_api.dto;

import com.example.coffre_api.model.enums.TypeCompte;
import com.fasterxml.jackson.annotation.JsonAlias;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.Data;

@Data
public class InscriptionRequest {
    @NotBlank(message = "L'email est obligatoire")
    @Email(message = "Format d'email invalide")
    private String email;

    @NotBlank(message = "Le mot de passe est obligatoire")
    @Size(min = 12, message = "Le mot de passe doit contenir au moins 12 caracteres")
    private String motDePasse;

    @NotBlank(message = "Le nom complet est obligatoire")
    @Size(min = 3, max = 120, message = "Le nom complet doit contenir entre 3 et 120 caracteres")
    private String nomComplet;

    @NotNull(message = "Le type de compte est obligatoire")
    private TypeCompte typeCompte;

    private String saltUserBase64;

    private String encryptedKEKPasswordBase64;

    private String encryptedKEKRecoveryBase64;

    private String encryptedPrivateKeyBase64;

    private String publicKeyBase64;

    private String encryptedPrivateEncryptionKeyBase64;

    private String publicEncryptionKeyBase64;

    @Size(max = 120, message = "Le nom de l'organisation ne peut pas depasser 120 caracteres")
    private String nomOrganisation;

    @Size(max = 120, message = "Le secteur ne peut pas depasser 120 caracteres")
    private String secteur;

    @Size(max = 255, message = "L'adresse ne peut pas depasser 255 caracteres")
    private String adresse;

    @JsonAlias("siretLegal")
    @Pattern(regexp = "^$|\\d{7}$", message = "Le NINEA doit contenir exactement 7 chiffres")
    private String ninea;
}
