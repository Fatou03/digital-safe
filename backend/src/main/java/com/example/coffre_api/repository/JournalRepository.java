package com.example.coffre_api.repository;

import com.example.coffre_api.model.Journal;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.UUID;

public interface JournalRepository extends JpaRepository<Journal, UUID> {
    List<Journal> findByUtilisateurIdOrderByTimestampDesc(UUID utilisateurId);

    List<Journal> findByUtilisateurId(UUID utilisateurId);

    List<Journal> findByOrganisationId(UUID organisationId);

    List<Journal> findByUtilisateurIdAndOrganisationIdIsNullOrderByTimestampDesc(UUID utilisateurId);

    List<Journal> findByOrganisationIdOrderByTimestampDesc(UUID organisationId);

    List<Journal> findByOrganisationIdAndUtilisateurIdOrderByTimestampDesc(UUID organisationId, UUID utilisateurId);

    long countByUtilisateurIdAndOrganisationIdIsNull(UUID utilisateurId);

    long countByOrganisationIdAndUtilisateurId(UUID organisationId, UUID utilisateurId);
}