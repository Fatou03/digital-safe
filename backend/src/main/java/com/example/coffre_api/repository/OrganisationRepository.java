package com.example.coffre_api.repository;

import com.example.coffre_api.model.Organisation;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
import java.util.UUID;

public interface OrganisationRepository extends JpaRepository<Organisation, UUID> {
    Optional<Organisation> findByKeycloakGroupId(String keycloakGroupId);
    Optional<Organisation> findByNinea(String ninea);
}
