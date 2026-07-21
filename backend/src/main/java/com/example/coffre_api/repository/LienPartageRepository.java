package com.example.coffre_api.repository;

import com.example.coffre_api.model.LienPartage;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
import java.util.UUID;

public interface LienPartageRepository extends JpaRepository<LienPartage, UUID> {
    Optional<LienPartage> findByToken(String token);
}