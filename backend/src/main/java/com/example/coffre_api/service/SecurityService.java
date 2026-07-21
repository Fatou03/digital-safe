package com.example.coffre_api.service;

import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.repository.UtilisateurRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;

import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SecurityService {

    private final UtilisateurRepository utilisateurRepository;

    public Utilisateur getCurrentUser() {
        Jwt jwt = (Jwt) SecurityContextHolder.getContext().getAuthentication().getPrincipal();
        String keycloakId = jwt.getSubject();
        return utilisateurRepository.findByKeycloakId(keycloakId)
                .orElseThrow(() -> new RuntimeException("Utilisateur non trouvé en base locale"));
    }

    public UUID getCurrentUserId() {
        return getCurrentUser().getId();
    }
}
