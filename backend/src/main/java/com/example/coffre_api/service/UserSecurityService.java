package com.example.coffre_api.service;

import com.example.coffre_api.dto.SecurityPrefsDto;
import com.example.coffre_api.dto.UpdateSecurityRequest;
import com.example.coffre_api.model.ParametreSecuriteUtilisateur;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.model.enums.TypeCompte;
import com.example.coffre_api.repository.ParametreSecuriteUtilisateurRepository;
import com.example.coffre_api.repository.UtilisateurRepository;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
@RequiredArgsConstructor
public class UserSecurityService {

    private static final int MAX_AVATAR_BASE64_LENGTH = 700_000;

    private final ParametreSecuriteUtilisateurRepository parametreRepository;
    private final UtilisateurRepository utilisateurRepository;
    private final JournalService journalService;

    @Transactional
    public ParametreSecuriteUtilisateur getOrCreateForUser(UUID userId) {
        return parametreRepository.findByUtilisateurId(userId).orElseGet(() -> {
            Utilisateur u = utilisateurRepository.findById(userId)
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utilisateur introuvable"));
            ParametreSecuriteUtilisateur p = new ParametreSecuriteUtilisateur();
            p.setUtilisateur(u);
            p.setAntiCapture(true);
            p.setAntiCopie(true);
            p.setFiligraneActif(true);
            p.setTelechargementAutorise(true);
            p.setPartageExterne(true);
            return parametreRepository.save(p);
        });
    }

    public SecurityPrefsDto toDto(ParametreSecuriteUtilisateur p) {
        return new SecurityPrefsDto(
                Boolean.TRUE.equals(p.getAntiCapture()),
                Boolean.TRUE.equals(p.getAntiCopie()),
                Boolean.TRUE.equals(p.getFiligraneActif()),
                Boolean.TRUE.equals(p.getTelechargementAutorise())
        );
    }

    @Transactional
    public SecurityPrefsDto updateForIndividual(UUID userId, UpdateSecurityRequest req) {
        Utilisateur u = utilisateurRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utilisateur introuvable"));
        if (!TypeCompte.INDIVIDUAL.equals(u.getTypeCompte())) {
            throw new ResponseStatusException(
                    HttpStatus.FORBIDDEN,
                    "Les preferences de relachement ne s'appliquent qu'aux comptes individuels"
            );
        }
        ParametreSecuriteUtilisateur p = getOrCreateForUser(userId);
        
        // Log changes
        java.util.List<String> changes = new java.util.ArrayList<>();
        if (req.getAntiCapture() != null) {
            p.setAntiCapture(req.getAntiCapture());
            changes.add("anti-capture=" + req.getAntiCapture());
        }
        if (req.getAntiCopie() != null) {
            p.setAntiCopie(req.getAntiCopie());
            changes.add("anti-copie=" + req.getAntiCopie());
        }
        if (req.getFiligraneActif() != null) {
            p.setFiligraneActif(req.getFiligraneActif());
            changes.add("filigrane=" + req.getFiligraneActif());
        }
        
        parametreRepository.save(p);
        
        if (!changes.isEmpty()) {
            journalService.logAction(userId, "UPDATE_SECURITY",
                    "Modification des parametres de securite: " + String.join(", ", changes),
                    null, "SUCCESS", null, null);
        }
        
        return toDto(p);
    }

    @Transactional
    public void updateAvatar(UUID userId, String avatarBase64) {
        if (avatarBase64 == null || avatarBase64.isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "avatarBase64 requis");
        }
        if (avatarBase64.length() > MAX_AVATAR_BASE64_LENGTH) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Image trop volumineuse");
        }
        Utilisateur u = utilisateurRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utilisateur introuvable"));
        u.setAvatarBase64(avatarBase64.trim());
        utilisateurRepository.save(u);
        
        journalService.logAction(userId, "UPDATE_AVATAR",
                "Mise a jour de la photo de profil",
                null, "SUCCESS", null, null);
    }

    @Transactional
    public void clearAvatar(UUID userId) {
        Utilisateur u = utilisateurRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utilisateur introuvable"));
        u.setAvatarBase64(null);
        utilisateurRepository.save(u);
        
        journalService.logAction(userId, "DELETE_AVATAR",
                "Suppression de la photo de profil",
                null, "SUCCESS", null, null);
    }
}
