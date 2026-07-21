package com.example.coffre_api.service;


import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.repository.UtilisateurRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.Base64;

@Service
@RequiredArgsConstructor
public class CleService {

    private final UtilisateurRepository utilisateurRepository;

    /**
     * Récupère la clé publique RSA d'un utilisateur (encodée en Base64).
     */
    public String getPublicEncryptionKey(String userId) {
        Utilisateur utilisateur = utilisateurRepository.findById(java.util.UUID.fromString(userId))
                .orElseThrow(() -> new RuntimeException("Utilisateur non trouvé"));
        byte[] key = utilisateur.getPublicEncryptionKey();
        return (key != null) ? Base64.getEncoder().encodeToString(key) : null;
    }
}