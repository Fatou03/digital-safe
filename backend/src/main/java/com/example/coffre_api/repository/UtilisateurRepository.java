package com.example.coffre_api.repository;

import com.example.coffre_api.model.Utilisateur;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
import java.util.UUID;

public interface UtilisateurRepository extends JpaRepository<Utilisateur, UUID> {
    Optional<Utilisateur> findByKeycloakId(String keycloakId);
    Optional<Utilisateur> findByEmail(String email);
}