package com.example.coffre_api.controller;

import com.example.coffre_api.repository.DocumentRepository;
import com.example.coffre_api.repository.JournalRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.HashMap;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/stats")
@RequiredArgsConstructor
public class StatsController {

    private final DocumentRepository documentRepository;
    private final JournalRepository journalRepository;

    @GetMapping("/dashboard")
    public Map<String, Object> getDashboardStats(
            @RequestParam(required = false) UUID organisationId,
            @RequestParam UUID utilisateurId,
            @RequestParam(required = false, defaultValue = "false") boolean mineOnly) {
        Map<String, Object> stats = new HashMap<>();
        
        long totalDocs;
        long totalJournals;
        
        if (organisationId != null) {
            if (mineOnly) {
                totalDocs = documentRepository.findByOrganisationId(organisationId).stream()
                        .filter(d -> utilisateurId.equals(d.getOwnerId()))
                        .count();
                totalJournals = journalRepository.countByOrganisationIdAndUtilisateurId(organisationId, utilisateurId);
            } else {
                totalDocs = documentRepository.countByOrganisationId(organisationId);
                totalJournals = journalRepository.findByOrganisationId(organisationId).size();
            }
        } else {
            totalDocs = documentRepository.countByOwnerIdAndOrganisationIdIsNull(utilisateurId);
            totalJournals = journalRepository.countByUtilisateurIdAndOrganisationIdIsNull(utilisateurId);
        }
        
        stats.put("totalDocuments", totalDocs);
        stats.put("totalActivities", totalJournals);
        stats.put("securityLevel", "HIGH");
        stats.put("storageUsed", "1.2 GB"); // Mock for now
        
        return stats;
    }
}
