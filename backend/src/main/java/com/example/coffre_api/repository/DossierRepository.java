package com.example.coffre_api.repository;

import com.example.coffre_api.model.Dossier;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface DossierRepository extends JpaRepository<Dossier, UUID> {
    List<Dossier> findByOwnerId(UUID ownerId);
    
    List<Dossier> findByOrganisationId(UUID organisationId);
    
    List<Dossier> findByParentId(UUID parentId);
    
    List<Dossier> findByOwnerIdAndParentId(UUID ownerId, UUID parentId);
    
    List<Dossier> findByOrganisationIdAndParentId(UUID organisationId, UUID parentId);
    
    List<Dossier> findByOwnerIdAndParentIdIsNull(UUID ownerId);
    
    List<Dossier> findByOrganisationIdAndParentIdIsNull(UUID organisationId);

    Optional<Dossier> findByOrganisationIdAndOwnerIdAndParentIdIsNull(UUID organisationId, UUID ownerId);
    
    long countByOrganisationId(UUID organisationId);
    long countByOwnerIdAndOrganisationIdIsNull(UUID ownerId);
}
