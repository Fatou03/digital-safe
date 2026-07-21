package com.example.coffre_api.repository;

import com.example.coffre_api.model.AccesDossier;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface AccesDossierRepository extends JpaRepository<AccesDossier, UUID> {
    List<AccesDossier> findByDossier_Id(UUID dossierId);
    List<AccesDossier> findByUtilisateur_Id(UUID utilisateurId);
    Optional<AccesDossier> findByDossier_IdAndUtilisateur_Id(UUID dossierId, UUID utilisateurId);
    void deleteByDossier_IdAndUtilisateur_Id(UUID dossierId, UUID utilisateurId);
}