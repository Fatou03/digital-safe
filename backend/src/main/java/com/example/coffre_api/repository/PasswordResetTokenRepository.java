package com.example.coffre_api.repository;

import com.example.coffre_api.model.PasswordResetToken;
import com.example.coffre_api.model.Utilisateur;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Optional;
import java.util.UUID;
import java.util.List;

@Repository
public interface PasswordResetTokenRepository extends JpaRepository<PasswordResetToken, UUID> {
    @EntityGraph(attributePaths = {"user"})
    Optional<PasswordResetToken> findByToken(String token);
    List<PasswordResetToken> findByUserAndUsedFalse(Utilisateur user);
    List<PasswordResetToken> findByUserAndTypeAndUsedFalse(Utilisateur user, String type);
}
