package com.example.coffre_api.repository;

import com.example.coffre_api.model.ParametreSecuriteUtilisateur;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
import java.util.UUID;

public interface ParametreSecuriteUtilisateurRepository extends JpaRepository<ParametreSecuriteUtilisateur, UUID> {
    Optional<ParametreSecuriteUtilisateur> findByUtilisateurId(UUID utilisateurId);
}