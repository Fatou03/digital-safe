package com.example.coffre_api.repository;

import com.example.coffre_api.model.UtilisateurRoleOrganisation;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UtilisateurRoleOrganisationRepository extends JpaRepository<UtilisateurRoleOrganisation, UUID> {
    List<UtilisateurRoleOrganisation> findByOrganisation_Id(UUID organisationId);
    Optional<UtilisateurRoleOrganisation> findByOrganisation_IdAndUtilisateur_Id(UUID organisationId, UUID utilisateurId);

    List<UtilisateurRoleOrganisation> findByUtilisateur_Id(UUID utilisateurId);
}
