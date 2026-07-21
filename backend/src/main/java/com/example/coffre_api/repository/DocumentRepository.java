package com.example.coffre_api.repository;

import com.example.coffre_api.model.Document;
import com.example.coffre_api.model.enums.DocumentStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import java.util.List;
import java.util.UUID;

public interface DocumentRepository extends JpaRepository<Document, UUID> {
    List<Document> findByOwnerId(UUID ownerId);
    
    List<Document> findByOrganisationId(UUID organisationId);
    
    List<Document> findByOwnerIdAndStatut(UUID ownerId, DocumentStatus statut);
    
    List<Document> findByOrganisationIdAndStatut(UUID organisationId, DocumentStatus statut);
    
    List<Document> findByDossierId(UUID dossierId);
    
    List<Document> findByOwnerIdAndDossierId(UUID ownerId, UUID dossierId);
    
    List<Document> findByOrganisationIdAndDossierId(UUID organisationId, UUID dossierId);
    
    List<Document> findByOwnerIdAndDossierIdIsNull(UUID ownerId);
    
    List<Document> findByOrganisationIdAndDossierIdIsNull(UUID organisationId);
    
    long countByOrganisationId(UUID organisationId);
    long countByOwnerIdAndOrganisationIdIsNull(UUID ownerId);
    
    // DTO projection for better performance
    @Query("SELECT d.id, d.nom, d.nature, d.mimeType, d.taille, d.createdAt FROM Document d WHERE d.organisationId = :organisationId")
    List<Object[]> findDocumentSummaryByOrganisationId(@Param("organisationId") UUID organisationId);
}
