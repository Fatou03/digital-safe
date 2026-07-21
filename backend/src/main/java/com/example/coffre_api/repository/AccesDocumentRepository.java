package com.example.coffre_api.repository;

import com.example.coffre_api.model.AccesDocument;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface AccesDocumentRepository extends JpaRepository<AccesDocument, UUID> {
    List<AccesDocument> findByDocumentId(UUID documentId);
    List<AccesDocument> findByUtilisateurId(UUID utilisateurId);
    Optional<AccesDocument> findByDocumentIdAndUtilisateurId(UUID documentId, UUID utilisateurId);
    List<AccesDocument> findByUtilisateurIdAndDocumentIdIn(UUID utilisateurId, List<UUID> documentIds);
    void deleteByDocumentIdAndUtilisateurId(UUID documentId, UUID utilisateurId);
}
