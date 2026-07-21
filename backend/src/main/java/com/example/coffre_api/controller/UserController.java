package com.example.coffre_api.controller;

import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.repository.UtilisateurRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.transaction.annotation.Transactional;

import java.util.Base64;
import java.util.UUID;
import java.util.Optional;

@RestController
@RequestMapping("/api/users")
@RequiredArgsConstructor
public class UserController {

    private final UtilisateurRepository utilisateurRepository;

    @GetMapping("/search")
    @Transactional(readOnly = true)
    public ResponseEntity<UserSearchResponse> findByEmail(@RequestParam String email) {
        Optional<Utilisateur> user = utilisateurRepository.findByEmail(email);
        return user
                .map(u -> ResponseEntity.ok(new UserSearchResponse(
                        u.getId(),
                        u.getEmail(),
                        u.getNomComplet(),
                        b64(u.getPublicEncryptionKey()),
                        b64(u.getPublicKey())
                )))
                .orElse(ResponseEntity.notFound().build());
    }

    private static String b64(byte[] value) {
        if (value == null) return null;
        return Base64.getEncoder().encodeToString(value);
    }

    public record UserSearchResponse(
            UUID id,
            String email,
            String nomComplet,
            String publicEncryptionKeyBase64,
            String publicSigningKeyBase64
    ) {
    }
}
