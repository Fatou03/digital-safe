package com.example.coffre_api.service;

import com.example.coffre_api.model.Document;
import com.example.coffre_api.model.AccesDocument;
import com.example.coffre_api.model.AccesDossier;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.model.enums.DocumentVisibility;
import com.example.coffre_api.model.enums.NatureDocument;
import com.example.coffre_api.model.enums.PermissionType;
import com.example.coffre_api.dto.InitialDocumentAccessRequest;
import com.example.coffre_api.repository.AccesDocumentRepository;
import com.example.coffre_api.repository.AccesDossierRepository;
import com.example.coffre_api.repository.DocumentRepository;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import com.example.coffre_api.repository.UtilisateurRepository;
import io.minio.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import com.example.coffre_api.config.MinioProperties;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

import java.io.InputStream;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
@Slf4j
public class DocumentService {

    private final DocumentRepository documentRepository;
    private final MinioClient minioClient;
    private final JournalService journalService;
    private final AccesDocumentRepository accesDocumentRepository;
    private final AccesDossierRepository accesDossierRepository;
    private final UtilisateurRoleOrganisationRepository utilisateurRoleOrganisationRepository;
    private final UtilisateurRepository utilisateurRepository;
    private final OrganisationMemberService organisationMemberService;
    private final MinioProperties minioProperties;

    private static final long CHUNK_SIZE = 5 * 1024 * 1024; // 5MB minimum pour MinIO multipart

    public Document uploadDocument(MultipartFile fichierChiffre,
                                   byte[] encryptedDEK,
                                   byte[] ivDEK,
                                   byte[] ivFile,
                                   byte[] macDEK,
                                   byte[] macFile,
                                   byte[] senderPublicKey,
                                   byte[] signature,
                                   UUID ownerId,
                                   UUID organisationId,
                                   UUID dossierId,
                                   NatureDocument nature,
                                   String natureLibelle,
                                   DocumentVisibility visibility,
                                   String visibilityRoles,
                                   List<InitialDocumentAccessRequest> initialAccesses) throws Exception {

        log.info("Starting document upload - owner: {}, org: {}, dossier: {}", ownerId, organisationId, dossierId);

        String originalName = fichierChiffre.getOriginalFilename();
        if (originalName == null || originalName.isBlank()) {
            originalName = "fichier";
        }
        String objectName = UUID.randomUUID().toString() + "_" + originalName;
        log.info("Uploading to MinIO: {}", objectName);
        
        uploadMultipart(fichierChiffre, objectName);
        log.info("MinIO upload completed");

        Document doc = new Document();
        doc.setNom(originalName);
        doc.setMimeType(fichierChiffre.getContentType());
        doc.setTaille(fichierChiffre.getSize());
        doc.setNature(nature);
        if (nature == NatureDocument.AUTRE) {
            if (natureLibelle == null || natureLibelle.isBlank()) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "natureLibelle requis lorsque nature = AUTRE");
            }
            String lib = natureLibelle.trim();
            if (lib.length() > 255) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "natureLibelle trop long");
            }
            doc.setNatureLibelle(lib);
        } else {
            doc.setNatureLibelle(null);
        }
        doc.setEncryptedDEK(encryptedDEK);
        doc.setIvDEK(ivDEK);
        doc.setIvFile(ivFile);
        doc.setMacDEK(macDEK);
        doc.setMacFile(macFile);
        doc.setSenderPublicKey(senderPublicKey);
        doc.setSignature(signature);
        doc.setOwnerId(ownerId);
        doc.setOrganisationId(organisationId);
        doc.setDossierId(dossierId);
        doc.setCheminMinio(objectName);
        doc.setVisibility(visibility != null ? visibility : DocumentVisibility.PRIVATE);
        doc.setVisibilityRoles(visibilityRoles != null && !visibilityRoles.isBlank() ? visibilityRoles.trim() : null);

        log.info("Saving document to database...");
        Document savedDoc = documentRepository.save(doc);
        log.info("Document saved with ID: {}", savedDoc.getId());

        if (organisationId != null && initialAccesses != null && !initialAccesses.isEmpty()) {
            log.info("Processing {} initial accesses", initialAccesses.size());
            upsertInitialAccesses(savedDoc, organisationId, ownerId, initialAccesses);
        }

        journalService.logAction(ownerId, "UPLOAD", "Téléversement du document : " + savedDoc.getNom(), organisationId, "SUCCESS", null, null);

        log.info("Document upload completed successfully");
        return savedDoc;
    }

    private void ensureBucketExists() {
        try {
            boolean exists = minioClient.bucketExists(
                    BucketExistsArgs.builder().bucket(minioProperties.getBucket()).build()
            );
            if (!exists) {
                minioClient.makeBucket(
                        MakeBucketArgs.builder().bucket(minioProperties.getBucket()).build()
                );
            }
        } catch (Exception e) {
            log.error("MinIO bucket check/create failed", e);
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Stockage indisponible (MinIO)"
            );
        }
    }

    private void upsertInitialAccesses(
            Document doc,
            UUID organisationId,
            UUID grantedBy,
            List<InitialDocumentAccessRequest> initialAccesses) {
        for (InitialDocumentAccessRequest a : initialAccesses) {
            if (a == null || a.recipientId() == null) {
                continue;
            }
            if (doc.getOwnerId().equals(a.recipientId())) {
                continue;
            }
            boolean inOrg = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(organisationId, a.recipientId())
                    .isPresent();
            if (!inOrg) {
                continue;
            }
            Utilisateur recipient = utilisateurRepository.findById(a.recipientId()).orElse(null);
            if (recipient == null) {
                continue;
            }

            PermissionType permission = PermissionType.READ;
            if (a.permission() != null && !a.permission().isBlank()) {
                try {
                    permission = PermissionType.valueOf(a.permission().trim().toUpperCase());
                } catch (Exception ignored) {
                    permission = PermissionType.READ;
                }
            }

            byte[] encryptedDek = Base64.getDecoder().decode(a.encryptedDEKForUserBase64());
            byte[] ivDek = Base64.getDecoder().decode(a.ivDEKBase64());
            byte[] macDek = Base64.getDecoder().decode(a.macDEKBase64());
            byte[] senderPk = Base64.getDecoder().decode(a.senderPublicKeyBase64());

            AccesDocument access = accesDocumentRepository
                    .findByDocumentIdAndUtilisateurId(doc.getId(), a.recipientId())
                    .orElseGet(AccesDocument::new);
            access.setDocument(doc);
            access.setUtilisateur(recipient);
            access.setEncryptedDEKForUser(encryptedDek);
            access.setIvDEK(ivDek);
            access.setMacDEK(macDek);
            access.setSenderPublicKey(senderPk);
            access.setNiveauPermission(permission);
            access.setGrantedBy(grantedBy);
            access.setGrantedAt(LocalDateTime.now());
            accesDocumentRepository.save(access);
        }
    }

    private void uploadMultipart(MultipartFile file, String objectName) throws Exception {
        // Le SDK Java MinIO gère le multipart automatiquement avec putObject si la taille est connue et dépasse un seuil
        // Cependant, pour un contrôle granulaire (reprise, parallélisme), on pourrait utiliser CreateMultipartUpload
        // Ici, on optimise la configuration du PutObjectArgs pour les gros fichiers

        ensureBucketExists();

        final String contentType = (file.getContentType() == null || file.getContentType().isBlank())
                ? "application/octet-stream"
                : file.getContentType();

        try (InputStream is = file.getInputStream()) {
            minioClient.putObject(
                    PutObjectArgs.builder()
                            .bucket(minioProperties.getBucket())
                            .object(objectName)
                            .stream(is, file.getSize(), CHUNK_SIZE)
                            .contentType(contentType)
                            .build()
            );
        } catch (Exception e) {
            log.error("MinIO upload failed (bucket={}, object={})", minioProperties.getBucket(), objectName, e);
            throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Téléversement impossible: stockage indisponible (MinIO)"
            );
        }
    }

    public byte[] getDocumentChiffreForView(UUID documentId, UUID userId) throws Exception {
        return getDocumentChiffre(documentId, userId,
                java.util.Set.of(PermissionType.READ, PermissionType.WRITE, PermissionType.DOWNLOAD),
                "CONSULT");
    }

    public byte[] getDocumentChiffre(UUID documentId, UUID userId) throws Exception {
        return getDocumentChiffre(documentId, userId,
                java.util.Set.of(PermissionType.READ, PermissionType.WRITE, PermissionType.DOWNLOAD),
                "DOWNLOAD");
    }

    public byte[] getDocumentChiffreForDownload(UUID documentId, UUID userId) throws Exception {
        return getDocumentChiffre(documentId, userId,
                java.util.Set.of(PermissionType.DOWNLOAD),
                "DOWNLOAD");
    }

    public byte[] getDocumentChiffrePublic(UUID documentId) throws Exception {
        return getDocumentChiffre(documentId, null, java.util.Set.of(), "CONSULT_PUBLIC");
    }

    private byte[] getDocumentChiffre(
            UUID documentId,
            UUID userId,
            java.util.Set<PermissionType> requiredPermissions,
            String action) throws Exception {
        Document doc = documentRepository.findById(documentId)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));

        if (userId != null) {
            boolean isOwner = doc.getOwnerId().equals(userId);
            String role = null;
            boolean hasRoleAccess = false;
            
            if (doc.getOrganisationId() != null) {
                role = organisationMemberService.getRoleNomInOrganisation(doc.getOrganisationId(), userId);
                // SUPER_ADMIN et ADMIN ont accès en lecture/téléchargement à tous les documents
                hasRoleAccess = "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role);
            }

            if (!isOwner && !hasRoleAccess) {
                // Vérifier l'accès explicite via ACL
                AccesDocument access = accesDocumentRepository
                        .findByDocumentIdAndUtilisateurId(documentId, userId)
                        .orElse(null);
                
                if (access == null) {
                    // Vérifier l'héritage via dossier
                    if (doc.getDossierId() != null) {
                        boolean hasFolderAccess = checkFolderInheritance(doc.getDossierId(), userId, requiredPermissions);
                        if (!hasFolderAccess) {
                            journalService.logAction(
                                    userId,
                                    action,
                                    "Tentative d'accès non autorisée au document : " + doc.getNom(),
                                    doc.getOrganisationId(),
                                    "FAILED",
                                    null,
                                    null
                            );
                            throw new RuntimeException("Accès non autorisé");
                        }
                    } else {
                        journalService.logAction(
                                userId,
                                action,
                                "Tentative d'accès non autorisée au document : " + doc.getNom(),
                                doc.getOrganisationId(),
                                "FAILED",
                                null,
                                null
                        );
                        throw new RuntimeException("Accès non autorisé");
                    }
                } else {
                    // Vérifier le niveau de permission
                    PermissionType perm = access.getNiveauPermission();
                    boolean canDownload = requiredPermissions.contains(perm);
                    
                    if (!canDownload) {
                        journalService.logAction(
                                userId,
                                action,
                                "Tentative de téléchargement refusée (permission: " + perm + ") : " + doc.getNom(),
                                doc.getOrganisationId(),
                                "FAILED",
                                null,
                                null
                        );
                        throw new RuntimeException("Permission insufisante: " + perm);
                    }
                    // Injecter la DEK chiffrée pour l'utilisateur
                    doc.setEncryptedDEK(access.getEncryptedDEKForUser());
                    doc.setIvDEK(access.getIvDEK());
                    doc.setMacDEK(access.getMacDEK());
                    doc.setSenderPublicKey(access.getSenderPublicKey());
                }
            }
            
            journalService.logAction(
                    userId,
                    action,
                    ("DOWNLOAD".equals(action) ? "Telechargement du document: " : "Consultation du document: ") + doc.getNom(),
                    doc.getOrganisationId(),
                    "SUCCESS",
                    null,
                    null
            );
        } else {
            // Accès public (via lien de partage) - La validation du lien est faite au niveau du Controller
            log.info("Accès public au document : {}", doc.getNom());
        }

        String objectName = doc.getCheminMinio();
        try (InputStream stream = minioClient.getObject(
                GetObjectArgs.builder().bucket(minioProperties.getBucket()).object(objectName).build())) {
            return stream.readAllBytes();
        }
    }

    public Document getDocumentMetadata(UUID documentId) {
        return documentRepository.findById(documentId)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));
    }

    public Document getDocumentMetadataForUser(UUID documentId, UUID userId) {
        Document doc = documentRepository.findById(documentId)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));

        if (!doc.getOwnerId().equals(userId)) {
            AccesDocument access = accesDocumentRepository
                    .findByDocumentIdAndUtilisateurId(documentId, userId)
                    .orElse(null);
            
            // Si pas propriétaire, on vérifie si c'est un admin d'organisation
            boolean isOrgAdmin = false;
            if (doc.getOrganisationId() != null) {
                String r = organisationMemberService.getRoleNomInOrganisation(doc.getOrganisationId(), userId);
                isOrgAdmin = "ORG_SUPER_ADMIN".equals(r) || "ORG_ADMIN".equals(r) || "ORG_MANAGER".equals(r);
            }

            if (access == null && !isOrgAdmin) {
                journalService.logAction(userId, "VIEW_METADATA", "Tentative de lecture des métadonnées non autorisée : " + doc.getNom(), doc.getOrganisationId(), "FAILED", null, null);
                throw new RuntimeException("Accès non autorisé");
            }
            
            if (access != null) {
                doc.setEncryptedDEK(access.getEncryptedDEKForUser());
                doc.setIvDEK(access.getIvDEK());
                doc.setMacDEK(access.getMacDEK());
                doc.setSenderPublicKey(access.getSenderPublicKey());
            }
        }

        journalService.logAction(userId, "VIEW_METADATA", "Lecture des métadonnées du document : " + doc.getNom(), doc.getOrganisationId(), "SUCCESS", null, null);
        return doc;
    }

    public List<Document> listDocumentsByOwner(UUID ownerId, UUID currentUserId, UUID dossierId) {
        if (!ownerId.equals(currentUserId)) {
            throw new RuntimeException("Accès non autorisé aux documents personnels d'un autre utilisateur");
        }
        if (dossierId == null) {
            return documentRepository.findByOwnerIdAndDossierIdIsNull(ownerId);
        } else {
            return documentRepository.findByOwnerIdAndDossierId(ownerId, dossierId);
        }
    }

    public List<Document> listDocumentsByOrganisation(
            UUID organisationId,
            UUID currentUserId,
            UUID dossierId,
            boolean mineOnly) {
        String role = organisationMemberService.getRoleNomInOrganisation(organisationId, currentUserId);
        if (role == null) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Accès non autorisé aux documents de l'organisation");
        }

        List<Document> base = dossierId == null
                ? documentRepository.findByOrganisationIdAndDossierIdIsNull(organisationId)
                : documentRepository.findByOrganisationIdAndDossierId(organisationId, dossierId);

        if (mineOnly) {
            return base.stream()
                    .filter(doc -> doc.getOwnerId().equals(currentUserId))
                    .collect(Collectors.toList());
        }

        // Récupérer tous les IDs de documents partagés avec l'utilisateur
        List<UUID> sharedDocIds = accesDocumentRepository.findByUtilisateurId(currentUserId)
                .stream()
                .map(a -> a.getDocument().getId())
                .collect(Collectors.toList());

        // Récupérer tous les IDs de dossiers partagés avec l'utilisateur
        List<UUID> sharedDossierIds = accesDossierRepository.findByUtilisateur_Id(currentUserId)
                .stream()
                .map(a -> a.getDossier().getId())
                .collect(Collectors.toList());

        // Determine role-based visibility
        boolean isSuperAdmin = "ORG_SUPER_ADMIN".equals(role);
        boolean isConsultant = "ORG_CONSULTANT".equals(role);

        // Strict role-based filtering:
        // - Super-admin: sees ALL documents in organization
        // - Consultant: sees ONLY explicitly shared documents (NO folder inheritance)
        // - Manager/Admin: sees own + explicitly shared + documents in shared folders
        return base.stream()
                .filter(doc -> {
                    // Super-admin sees everything
                    if (isSuperAdmin) return true;
                    
                    // Owner always sees their documents
                    if (doc.getOwnerId().equals(currentUserId)) return true;
                    
                    // Explicit document access
                    if (sharedDocIds.contains(doc.getId())) return true;
                    
                    // Consultant: NO folder inheritance, only explicit access
                    if (isConsultant) return false;
                    
                    // Manager/Admin: folder inheritance allowed
                    return doc.getDossierId() != null && sharedDossierIds.contains(doc.getDossierId());
                })
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<DocumentResponse> listDocumentResponsesByOwner(UUID ownerId, UUID currentUserId, UUID dossierId) {
        return listDocumentsByOwner(ownerId, currentUserId, dossierId).stream().map(DocumentService::toResponse).collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<DocumentResponse> listDocumentResponsesByOrganisation(
            UUID organisationId,
            UUID currentUserId,
            UUID dossierId,
            boolean mineOnly) {
        List<Document> docs = listDocumentsByOrganisation(organisationId, currentUserId, dossierId, mineOnly);
        List<UUID> ids = docs.stream().map(Document::getId).toList();
        var accessByDocId = accesDocumentRepository
                .findByUtilisateurIdAndDocumentIdIn(currentUserId, ids)
                .stream()
                .collect(Collectors.toMap(a -> a.getDocument().getId(), a -> a, (a, b) -> a));

        return docs.stream()
                .map(doc -> toResponseForUser(doc, currentUserId, accessByDocId.get(doc.getId())))
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public DocumentResponse getDocumentResponseForUser(UUID documentId, UUID userId) {
        return toResponse(getDocumentMetadataForUser(documentId, userId));
    }

    private static String b64(byte[] value) {
        if (value == null) return null;
        return Base64.getEncoder().encodeToString(value);
    }

    public static DocumentResponse toResponse(Document doc) {
        return new DocumentResponse(
                doc.getId(),
                doc.getNom(),
                doc.getNature() != null ? doc.getNature().name() : null,
                doc.getNatureLibelle(),
                doc.getStatut() != null ? doc.getStatut().name() : null,
                doc.getMimeType(),
                doc.getTaille(),
                doc.getCheminMinio(),
                doc.getOwnerId(),
                doc.getOrganisationId(),
                doc.getDossierId(),
                doc.getCreatedAt(),
                b64(doc.getChecksumSHA256()),
                b64(doc.getEncryptedDEK()),
                b64(doc.getIvDEK()),
                b64(doc.getIvFile()),
                b64(doc.getMacDEK()),
                b64(doc.getMacFile()),
                b64(doc.getSenderPublicKey()),
                b64(doc.getSignature()),
                true, // canDownload - default true for owner
                true  // canView - default true for owner
        );
    }

    private static DocumentResponse toResponseForUser(Document doc, UUID userId, AccesDocument access) {
        if (doc.getOwnerId() != null && doc.getOwnerId().equals(userId)) {
            return toResponse(doc);
        }
        if (access == null) {
            // Si pas d'accès explicite et pas propriétaire, on ne renvoie pas les clés de déchiffrement.
            DocumentResponse base = toResponse(doc);
            return new DocumentResponse(
                    base.id(), base.nom(), base.nature(), base.natureLibelle(), base.status(),
                    base.mimeType(), base.taille(), base.cheminMinio(), base.ownerId(),
                    base.organisationId(), base.dossierId(), base.createdAt(), base.checksumSHA256(),
                    null, null, base.ivFile(), null, base.macFile(), null, base.signature(),
                    false, // canDownload - false without explicit access
                    true   // canView - true to see metadata
            );
        }
        
        // Determine permissions based on PermissionType level
        PermissionType perm = access.getNiveauPermission();
        boolean canView = perm == PermissionType.VIEW 
                       || perm == PermissionType.READ 
                       || perm == PermissionType.WRITE 
                       || perm == PermissionType.DOWNLOAD;
        boolean canDownload = perm == PermissionType.DOWNLOAD;
        
        return new DocumentResponse(
                doc.getId(),
                doc.getNom(),
                doc.getNature() != null ? doc.getNature().name() : null,
                doc.getNatureLibelle(),
                doc.getStatut() != null ? doc.getStatut().name() : null,
                doc.getMimeType(),
                doc.getTaille(),
                doc.getCheminMinio(),
                doc.getOwnerId(),
                doc.getOrganisationId(),
                doc.getDossierId(),
                doc.getCreatedAt(),
                b64(doc.getChecksumSHA256()),
                canView ? b64(access.getEncryptedDEKForUser()) : null,
                canView ? b64(access.getIvDEK()) : null,
                b64(doc.getIvFile()),
                canView ? b64(access.getMacDEK()) : null,
                b64(doc.getMacFile()),
                canView ? b64(access.getSenderPublicKey()) : null,
                b64(doc.getSignature()),
                canDownload,
                canView
        );
    }

    public record DocumentResponse(
            UUID id,
            String nom,
            String nature,
            String natureLibelle,
            String status,
            String mimeType,
            Long taille,
            String cheminMinio,
            UUID ownerId,
            UUID organisationId,
            UUID dossierId,
            LocalDateTime createdAt,
            String checksumSHA256,
            String encryptedDEK,
            String ivDEK,
            String ivFile,
            String macDEK,
            String macFile,
            String senderPublicKey,
            String signature,
            Boolean canDownload,
            Boolean canView
    ) {
    }

    @Transactional
    public Document renameDocument(UUID documentId, String nouveauNom, UUID userId) {
        Document doc = documentRepository.findById(documentId)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));

        boolean isOwner = doc.getOwnerId().equals(userId);
        boolean isOrgAdmin = false;
        if (doc.getOrganisationId() != null) {
            isOrgAdmin = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(doc.getOrganisationId(), userId)
                    .map(uro -> {
                        String role = uro.getRole().getNom();
                        return "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role) || "ORG_MANAGER".equals(role);
                    })
                    .orElse(false);
        }

        if (!isOwner && !isOrgAdmin) {
            journalService.logAction(userId, "RENAME_DOCUMENT", "Tentative de renommage non autorisée du document : " + doc.getNom(), doc.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé pour renommer le document");
        }

        String ancienNom = doc.getNom();
        doc.setNom(nouveauNom);
        Document saved = documentRepository.save(doc);
        journalService.logAction(userId, "RENAME_DOCUMENT", "Renommage du document : " + ancienNom + " -> " + nouveauNom, doc.getOrganisationId(), "SUCCESS", null, null);
        return saved;
    }

    @Transactional
    public void deleteDocument(UUID id, UUID userId) throws Exception {
        Document doc = documentRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));

        boolean isOwner = doc.getOwnerId().equals(userId);
        boolean isOrgAdmin = false;
        if (doc.getOrganisationId() != null) {
            isOrgAdmin = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(doc.getOrganisationId(), userId)
                    .map(uro -> uro.getRole().getNom().contains("ADMIN"))
                    .orElse(false);
        }

        if (!isOwner && !isOrgAdmin) {
            journalService.logAction(userId, "DELETE", "Tentative de suppression non autorisée : " + doc.getNom(), doc.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé pour la suppression");
        }

        minioClient.removeObject(
                RemoveObjectArgs.builder().bucket(minioProperties.getBucket()).object(doc.getCheminMinio()).build());
        documentRepository.deleteById(id);
        journalService.logAction(userId, "DELETE", "Suppression du document : " + doc.getNom(), doc.getOrganisationId(), "SUCCESS", null, null);
    }

    /**
     * Vérifie si un utilisateur a accès à un document via l'héritage d'un dossier parent.
     * 
     * @param dossierId ID du dossier parent
     * @param userId ID de l'utilisateur
     * @param requiredPermissions Ensemble des permissions acceptées (ex: READ, DOWNLOAD)
     * @return true si l'utilisateur a accès via l'héritage du dossier
     */
    private boolean checkFolderInheritance(UUID dossierId, UUID userId, java.util.Set<PermissionType> requiredPermissions) {
        // Chercher un accès au dossier avec inheritance=true
        Optional<AccesDossier> folderAccessOpt = accesDossierRepository
                .findByDossier_IdAndUtilisateur_Id(dossierId, userId);
        
        if (folderAccessOpt.isPresent()) {
            AccesDossier access = folderAccessOpt.get();
            if (Boolean.TRUE.equals(access.getInheritance())) {
                // Vérifier si la permission est suffisante
                return requiredPermissions.contains(access.getNiveauPermission());
            }
        }
        
        return false;
    }
}
