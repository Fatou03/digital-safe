package com.example.coffre_api.repository;

import com.example.coffre_api.model.KeyDerivation;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
import java.util.UUID;

public interface KeyDerivationRepository extends JpaRepository<KeyDerivation, UUID> {
    Optional<KeyDerivation> findByUtilisateurId(UUID utilisateurId);
}