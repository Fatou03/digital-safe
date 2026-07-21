package com.example.coffre_api.controller;

import com.example.coffre_api.model.Dossier;
import com.example.coffre_api.service.DossierService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

import com.example.coffre_api.service.SecurityService;

@RestController
@RequestMapping("/api/dossiers")
@RequiredArgsConstructor
public class DossierController {

    private final DossierService dossierService;
    private final SecurityService securityService;

    @PostMapping
    public ResponseEntity<Dossier> createDossier(@RequestBody CreateDossierRequest request) {
        UUID ownerId = securityService.getCurrentUserId();
        Dossier dossier = dossierService.createDossier(request.nom(), ownerId, request.organisationId(), request.parentId());
        return ResponseEntity.status(HttpStatus.CREATED).body(dossier);
    }

    @GetMapping
    public ResponseEntity<List<Dossier>> listDossiers(@RequestParam(required = false) UUID parentId) {
        UUID ownerId = securityService.getCurrentUserId();
        return ResponseEntity.ok(dossierService.listDossiersByOwner(ownerId, ownerId, parentId));
    }

    @GetMapping("/parent/{parentId}")
    public ResponseEntity<List<Dossier>> listDossiersByParent(@PathVariable UUID parentId) {
        UUID ownerId = securityService.getCurrentUserId();
        return ResponseEntity.ok(dossierService.listDossiersByOwner(ownerId, ownerId, parentId));
    }

    @GetMapping("/organisation/{organisationId}")
    public ResponseEntity<List<Dossier>> listDossiersByOrganisation(
            @PathVariable UUID organisationId,
            @RequestParam(required = false) UUID parentId,
            @RequestParam(required = false, defaultValue = "false") boolean mineOnly) {
        UUID currentUserId = securityService.getCurrentUserId();
        return ResponseEntity.ok(
                dossierService.listDossiersByOrganisation(
                        organisationId,
                        currentUserId,
                        parentId,
                        mineOnly
                )
        );
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> deleteDossier(@PathVariable UUID id) {
        UUID userId = securityService.getCurrentUserId();
        dossierService.deleteDossier(id, userId);
        return ResponseEntity.noContent().build();
    }

    @PatchMapping("/{id}/rename")
    public ResponseEntity<Dossier> renameDossier(@PathVariable UUID id, @RequestBody RenameRequest request) {
        UUID userId = securityService.getCurrentUserId();
        Dossier dossier = dossierService.renameDossier(id, request.nouveauNom(), userId);
        return ResponseEntity.ok(dossier);
    }

    @PatchMapping("/{id}/move")
    public ResponseEntity<Dossier> moveDossier(@PathVariable UUID id, @RequestBody MoveDossierRequest request) {
        UUID userId = securityService.getCurrentUserId();
        Dossier dossier = dossierService.moveDossier(id, request.newParentId(), userId);
        return ResponseEntity.ok(dossier);
    }

    public record CreateDossierRequest(String nom, UUID organisationId, UUID parentId) {
    }

    public record RenameRequest(String nouveauNom) {
    }

    public record MoveDossierRequest(UUID newParentId) {
    }
}
