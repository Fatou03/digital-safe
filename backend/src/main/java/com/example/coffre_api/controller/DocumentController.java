package com.example.coffre_api.controller;

import com.example.coffre_api.model.Document;
import com.example.coffre_api.model.enums.NatureDocument;
import com.example.coffre_api.model.enums.DocumentVisibility;
import com.example.coffre_api.service.DocumentService;
import com.example.coffre_api.service.DocumentService.DocumentResponse;
import com.example.coffre_api.service.SecurityService;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.Base64;
import java.util.List;
import java.util.UUID;
import com.example.coffre_api.dto.InitialDocumentAccessRequest;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/documents")
@RequiredArgsConstructor
@Slf4j
public class DocumentController {

    private final DocumentService documentService;
    private final SecurityService securityService;
    private final ObjectMapper objectMapper = new ObjectMapper();

    @PostMapping
    public ResponseEntity<DocumentResponse> uploadDocument(
            @RequestParam("file") MultipartFile file,
            @RequestParam("encryptedDEK") String encryptedDEKBase64,
            @RequestParam("ivDEK") String ivDEKBase64,
            @RequestParam("ivFile") String ivFileBase64,
            @RequestParam("macDEK") String macDEKBase64,
            @RequestParam("macFile") String macFileBase64,
            @RequestParam("senderPublicKey") String senderPublicKeyBase64,
            @RequestParam("signature") String signatureBase64,
            @RequestParam(value = "organisationId", required = false) String organisationId,
            @RequestParam(value = "dossierId", required = false) String dossierId,
            @RequestParam(value = "nature", required = false) String natureStr,
            @RequestParam(value = "natureLibelle", required = false) String natureLibelle,
            @RequestParam(value = "visibility", required = false) String visibilityStr,
            @RequestParam(value = "visibilityRoles", required = false) String visibilityRoles,
            @RequestParam(value = "initialAccesses", required = false) String initialAccessesJson) throws Exception {

        log.info("Upload request received - file: {}, size: {} bytes", file.getOriginalFilename(), file.getSize());

        UUID currentUserId = securityService.getCurrentUserId();
        log.info("User ID: {}", currentUserId);

        byte[] encryptedDEK = Base64.getDecoder().decode(encryptedDEKBase64);
        byte[] ivDEK = Base64.getDecoder().decode(ivDEKBase64);
        byte[] ivFile = Base64.getDecoder().decode(ivFileBase64);
        byte[] macDEK = Base64.getDecoder().decode(macDEKBase64);
        byte[] macFile = Base64.getDecoder().decode(macFileBase64);
        byte[] senderPublicKey = Base64.getDecoder().decode(senderPublicKeyBase64);
        byte[] signature = Base64.getDecoder().decode(signatureBase64);

        log.info("Base64 decoding successful");

        // Validation des tailles des vecteurs cryptographiques
        if (ivDEK.length != 12) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Le vecteur d'initialisation ivDEK doit faire exactement 12 octets (reçu : " + ivDEK.length + ")");
        }
        if (macDEK.length != 16) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Le tag d'authentification macDEK doit faire exactement 16 octets (reçu : " + macDEK.length + ")");
        }
        if (ivFile.length != 12) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Le vecteur d'initialisation ivFile doit faire exactement 12 octets (reçu : " + ivFile.length + ")");
        }
        if (macFile.length != 16) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "Le tag d'authentification macFile doit faire exactement 16 octets (reçu : " + macFile.length + ")");
        }

        NatureDocument nature = (natureStr != null)
                ? NatureDocument.valueOf(natureStr.toUpperCase())
                : NatureDocument.AUTRE;

        DocumentVisibility visibility = DocumentVisibility.PRIVATE;
        if (visibilityStr != null && !visibilityStr.isBlank()) {
            visibility = DocumentVisibility.valueOf(visibilityStr.trim().toUpperCase());
        }

        List<InitialDocumentAccessRequest> initialAccesses = List.of();
        if (initialAccessesJson != null && !initialAccessesJson.isBlank()) {
            initialAccesses = objectMapper.readValue(
                    initialAccessesJson,
                    new TypeReference<List<InitialDocumentAccessRequest>>() {
                    }
            );
        }

        log.info("Calling documentService.uploadDocument...");
        Document doc = documentService.uploadDocument(
                file,
                encryptedDEK,
                ivDEK,
                ivFile,
                macDEK,
                macFile,
                senderPublicKey,
                signature,
                currentUserId,
                organisationId != null ? UUID.fromString(organisationId) : null,
                dossierId != null ? UUID.fromString(dossierId) : null,
                nature,
                natureLibelle,
                visibility,
                visibilityRoles,
                initialAccesses
        );

        log.info("Document uploaded successfully: {}", doc.getId());
        return ResponseEntity.status(HttpStatus.CREATED).body(DocumentService.toResponse(doc));
    }

    @GetMapping("/{id}")
    public ResponseEntity<byte[]> viewDocument(@PathVariable UUID id) throws Exception {
        UUID userId = securityService.getCurrentUserId();
        byte[] fichierChiffre = documentService.getDocumentChiffreForView(id, userId);
        return ResponseEntity.ok(fichierChiffre);
    }

    @GetMapping("/{id}/download")
    public ResponseEntity<byte[]> downloadDocument(@PathVariable UUID id) throws Exception {
        UUID userId = securityService.getCurrentUserId();
        byte[] fichierChiffre = documentService.getDocumentChiffreForDownload(id, userId);
        return ResponseEntity.ok(fichierChiffre);
    }

    @GetMapping("/{id}/metadata")
    public ResponseEntity<DocumentResponse> getMetadata(@PathVariable UUID id) {
        UUID currentUserId = securityService.getCurrentUserId();
        return ResponseEntity.ok(documentService.getDocumentResponseForUser(id, currentUserId));
    }

    @GetMapping
    public ResponseEntity<List<DocumentResponse>> listMyDocuments(@RequestParam(required = false) UUID dossierId) {
        UUID currentUserId = securityService.getCurrentUserId();
        return ResponseEntity.ok(documentService.listDocumentResponsesByOwner(currentUserId, currentUserId, dossierId));
    }

    @GetMapping("/dossier/{dossierId}")
    public ResponseEntity<List<DocumentResponse>> listMyDocumentsByDossier(@PathVariable UUID dossierId) {
        UUID currentUserId = securityService.getCurrentUserId();
        return ResponseEntity.ok(documentService.listDocumentResponsesByOwner(currentUserId, currentUserId, dossierId));
    }

    @GetMapping("/owner/{ownerId}")
    public ResponseEntity<List<DocumentResponse>> listDocumentsByOwner(@PathVariable UUID ownerId, @RequestParam(required = false) UUID dossierId) {
        UUID currentUserId = securityService.getCurrentUserId();
        return ResponseEntity.ok(documentService.listDocumentResponsesByOwner(ownerId, currentUserId, dossierId));
    }

    @GetMapping("/organisation/{organisationId}")
    public ResponseEntity<List<DocumentResponse>> listDocumentsByOrganisation(
            @PathVariable UUID organisationId,
            @RequestParam(required = false) UUID dossierId,
            @RequestParam(required = false, defaultValue = "false") boolean mineOnly) {
        UUID currentUserId = securityService.getCurrentUserId();
        return ResponseEntity.ok(
                documentService.listDocumentResponsesByOrganisation(
                        organisationId,
                        currentUserId,
                        dossierId,
                        mineOnly
                )
        );
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> deleteDocument(@PathVariable UUID id) throws Exception {
        UUID userId = securityService.getCurrentUserId();
        documentService.deleteDocument(id, userId);
        return ResponseEntity.noContent().build();
    }

    @PatchMapping("/{id}/rename")
    public ResponseEntity<DocumentResponse> renameDocument(@PathVariable UUID id, @RequestBody RenameRequest request) {
        UUID userId = securityService.getCurrentUserId();
        Document doc = documentService.renameDocument(id, request.nouveauNom(), userId);
        return ResponseEntity.ok(DocumentService.toResponse(doc));
    }

    public record RenameRequest(String nouveauNom) {
    }
}
