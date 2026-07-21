package com.example.coffre_api.service;

import com.example.coffre_api.model.Journal;
import com.example.coffre_api.repository.JournalRepository;
import com.example.coffre_api.repository.UtilisateurRepository;
import com.example.coffre_api.util.SecurityUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;

import java.util.UUID;

@Service
@RequiredArgsConstructor
public class JournalService {

    private final JournalRepository journalRepository;
    private final UtilisateurRepository utilisateurRepository;

    @Async
    public void logAction(UUID utilisateurId, String action, String description, UUID organisationId, String statut, String ipAddress, String userAgent) {
        Journal journal = new Journal();
        journal.setUtilisateurId(utilisateurId);

        if (utilisateurId != null) {
            utilisateurRepository.findById(utilisateurId).ifPresent(u -> {
                journal.setUtilisateurNom(u.getNomComplet());
                journal.setUtilisateurEmail(u.getEmail());
            });
        }

        journal.setAction(action);
        journal.setDescription(description);
        journal.setOrganisationId(organisationId);
        journal.setStatut(statut);
        
        // Capture automatique si non fournis et troncature pour sécurité
        String ip = ipAddress != null ? ipAddress : SecurityUtils.getClientIp();
        journal.setIpAddress(truncate(ip, 45));
        
        String ua = userAgent != null ? userAgent : SecurityUtils.getUserAgent();
        journal.setUserAgent(truncate(ua, 512));
        
        journalRepository.save(journal);
    }

    private String truncate(String value, int max) {
        if (value == null) return null;
        return value.length() <= max ? value : value.substring(0, max);
    }
}
