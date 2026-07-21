package com.example.coffre_api.repository;

import com.example.coffre_api.model.DiscussionMembre;
import com.example.coffre_api.model.DiscussionMembreId;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface DiscussionMembreRepository extends JpaRepository<DiscussionMembre, DiscussionMembreId> {
    List<DiscussionMembre> findByDiscussionId(UUID discussionId);
    List<DiscussionMembre> findByUtilisateurId(UUID utilisateurId);
    Optional<DiscussionMembre> findByDiscussionIdAndUtilisateurId(UUID discussionId, UUID utilisateurId);
    boolean existsByDiscussionIdAndUtilisateurId(UUID discussionId, UUID utilisateurId);
}
