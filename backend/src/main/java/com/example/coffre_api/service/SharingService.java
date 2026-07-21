package com.example.coffre_api.service;

import com.example.coffre_api.model.AccesDocument;
import com.example.coffre_api.model.AccesDossier;
import com.example.coffre_api.model.Dossier;
import com.example.coffre_api.model.Document;
import com.example.coffre_api.model.LienPartage;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.model.enums.PermissionType;
import com.example.coffre_api.repository.AccesDocumentRepository;
import com.example.coffre_api.repository.AccesDossierRepository;
import com.example.coffre_api.repository.DossierRepository;
import com.example.coffre_api.repository.DocumentRepository;
import com.example.coffre_api.repository.LienPartageRepository;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import com.example.coffre_api.repository.UtilisateurRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.Base64;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SharingService {

    private final AccesDocumentRepository accesDocumentRepository;
    private final AccesDossierRepository accesDossierRepository;
    private final LienPartageRepository lienPartageRepository;
    private final DossierRepository dossierRepository;
    private final DocumentRepository documentRepository;
    private final UtilisateurRepository utilisateurRepository;
    private final UtilisateurRoleOrganisationRepository utilisateurRoleOrganisationRepository;
    private final JournalService journalService;

    @Transactional
    public AccesDocument shareWithUser(UUID documentId,
                                       UUID recipientId,
                                       byte[] encryptedDEKForUser,
                                       byte[] ivDEK,
                                       byte[] macDEK,
                                       byte[] senderPublicKey,
                                       PermissionType permission,
                                       UUID grantedBy) {
        Document doc = documentRepository.findById(documentId)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));

        if (!canManageDocumentSharing(doc, grantedBy)) {
            journalService.logAction(grantedBy, "SHARE", "Tentative de partage non autorisee du document " + documentId, doc.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Vous ne pouvez pas modifier les accès de ce document");
        }

        Utilisateur recipient = utilisateurRepository.findById(recipientId)
                .orElseThrow(() -> new RuntimeException("Utilisateur destinataire non trouvé"));

        AccesDocument access = accesDocumentRepository
                .findByDocumentIdAndUtilisateurId(documentId, recipientId)
                .orElseGet(AccesDocument::new);
        access.setDocument(doc);
        access.setUtilisateur(recipient);
        access.setEncryptedDEKForUser(encryptedDEKForUser);
        access.setIvDEK(ivDEK);
        access.setMacDEK(macDEK);
        access.setSenderPublicKey(senderPublicKey);
        access.setNiveauPermission(permission);
        access.setGrantedBy(grantedBy);
        access.setGrantedAt(LocalDateTime.now());

        AccesDocument saved = accesDocumentRepository.save(access);
        journalService.logAction(grantedBy, "SHARE", "Partage du document " + documentId + " vers " + recipientId, doc.getOrganisationId(), "SUCCESS", null, null);
        return saved;
    }

    @Transactional(readOnly = true)
    public List<AccesDocument> listDocumentAccess(UUID documentId, UUID actorId) {
        Document doc = documentRepository.findById(documentId)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));
        if (!canManageDocumentSharing(doc, actorId)) {
            journalService.logAction(actorId, "SHARE", "Tentative de consultation des acces document non autorisee " + documentId, doc.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé");
        }
        List<AccesDocument> accesses = accesDocumentRepository.findByDocumentId(documentId);
        journalService.logAction(actorId, "VIEW_ACCESS", "Consultation des accès pour le document : " + doc.getNom(), doc.getOrganisationId(), "SUCCESS", null, null);
        return accesses;
    }

    @Transactional
    public void revokeDocumentAccess(UUID documentId, UUID recipientId, UUID actorId) {
        Document doc = documentRepository.findById(documentId)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));
        if (!canManageDocumentSharing(doc, actorId)) {
            journalService.logAction(actorId, "SHARE", "Tentative de revocation document non autorisee " + documentId, doc.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé");
        }
        accesDocumentRepository.deleteByDocumentIdAndUtilisateurId(documentId, recipientId);
        journalService.logAction(actorId, "SHARE", "Revocation d'acces au document " + documentId + " pour " + recipientId, doc.getOrganisationId(), "SUCCESS", null, null);
    }

    @Transactional
    public LienPartage createSharingLink(UUID documentId, String token, byte[] encryptedDEKForLink, LocalDateTime expiration, Integer maxAccess, Boolean allowDownload, UUID creatorId) {
        Document doc = documentRepository.findById(documentId)
                .orElseThrow(() -> new RuntimeException("Document non trouvé"));

        if (!doc.getOwnerId().equals(creatorId)) {
            journalService.logAction(creatorId, "SHARE", "Tentative de creation de lien non autorisee pour le document " + documentId, doc.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Seul le propriétaire peut créer un lien de partage");
        }

        LienPartage link = new LienPartage();
        link.setDocument(doc);
        link.setToken(token);
        link.setEncryptedDEKForLink(encryptedDEKForLink);
        link.setDateExpiration(expiration);
        link.setAccesMaximum(maxAccess);
        link.setCreateurId(creatorId);
        link.setActif(true);
        link.setAllowDownload(allowDownload != null ? allowDownload : true);

        LienPartage saved = lienPartageRepository.save(link);
        journalService.logAction(creatorId, "SHARE", "Creation d'un lien de partage pour le document " + documentId, doc.getOrganisationId(), "SUCCESS", null, null);
        return saved;
    }

    private String b64(byte[] data) {
        return (data != null) ? Base64.getEncoder().encodeToString(data) : null;
    }

    public DocumentService.DocumentResponse accessByLink(String token, String ipAddress, String userAgent) {
        return accessByLink(token, ipAddress, userAgent, true);
    }

    public DocumentService.DocumentResponse accessByLink(String token, String ipAddress, String userAgent, boolean countAccess) {
        LienPartage link = lienPartageRepository.findByToken(token)
                .orElseThrow(() -> new RuntimeException("Lien invalide ou expiré"));

        if (!link.getActif() || (link.getDateExpiration() != null && link.getDateExpiration().isBefore(LocalDateTime.now()))) {
            journalService.logAction(link.getCreateurId(), "CONSULT", "Acces lien refuse (expire/inactif) token=" + token, link.getDocument().getOrganisationId(), "FAILED", ipAddress, userAgent);
            throw new RuntimeException("Lien expiré");
        }

        if (link.getAccesMaximum() != null && link.getAccesActuel() >= link.getAccesMaximum()) {
            journalService.logAction(link.getCreateurId(), "CONSULT", "Acces lien refuse (quota atteint) token=" + token, link.getDocument().getOrganisationId(), "FAILED", ipAddress, userAgent);
            throw new RuntimeException("Nombre maximum d'accès atteint");
        }

        if (countAccess) {
            link.setAccesActuel(link.getAccesActuel() + 1);
            lienPartageRepository.save(link);
        }
        
        // Log detailed visitor information for public link access
        String visitorInfo = String.format("Visiteur anonyme (IP: %s, Agent: %s)", 
                ipAddress != null ? ipAddress : "inconnue",
                userAgent != null ? userAgent.substring(0, Math.min(userAgent.length(), 100)) : "inconnu");
        
        journalService.logAction(
                null, // No user ID - anonymous visitor
                "CONSULT_PUBLIC",
                String.format("Acces via lien public au document '%s' - %s", 
                        link.getDocument().getNom(), visitorInfo),
                link.getDocument().getOrganisationId(),
                "SUCCESS",
                ipAddress,
                userAgent
        );

        // Convertir le document en réponse mais injecter l'encryptedDEK du lien
        DocumentService.DocumentResponse resp = DocumentService.toResponse(link.getDocument());
        return new DocumentService.DocumentResponse(
                resp.id(),
                resp.nom(),
                resp.nature(),
                resp.natureLibelle(),
                resp.status(),
                resp.mimeType(),
                resp.taille(),
                resp.cheminMinio(),
                resp.ownerId(),
                resp.organisationId(),
                resp.dossierId(),
                resp.createdAt(),
                resp.checksumSHA256(),
                b64(link.getEncryptedDEKForLink()), // Inject link's DEK
                resp.ivDEK(),
                resp.ivFile(),
                resp.macDEK(),
                resp.macFile(),
                resp.senderPublicKey(),
                resp.signature(),
                link.getAllowDownload(), // canDownload from link settings
                true                     // canView - always true for valid link
        );
    }

    public DocumentService.DocumentResponse accessDownloadByLink(String token, String ipAddress, String userAgent) {
        DocumentService.DocumentResponse response = accessByLink(token, ipAddress, userAgent, false);
        if (!Boolean.TRUE.equals(response.canDownload())) {
            journalService.logAction(
                    null,
                    "DOWNLOAD_PUBLIC",
                    "Telechargement refuse via lien public pour le document " + response.id(),
                    response.organisationId(),
                    "FAILED",
                    ipAddress,
                    userAgent
            );
            throw new RuntimeException("Telechargement non autorise pour ce lien");
        }
        return response;
    }

    @Transactional
    public AccesDossier shareDossierWithUser(UUID dossierId,
                                             UUID recipientId,
                                             PermissionType permission,
                                             Boolean inheritance,
                                             UUID grantedBy) {
        Dossier dossier = dossierRepository.findById(dossierId)
                .orElseThrow(() -> new RuntimeException("Dossier non trouvé"));

        boolean canShare = dossier.getOwnerId() != null && dossier.getOwnerId().equals(grantedBy);
        if (!canShare && dossier.getOrganisationId() != null) {
            canShare = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(dossier.getOrganisationId(), grantedBy)
                    .map(uro -> {
                        String role = uro.getRole().getNom();
                        return "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role) || "ORG_MANAGER".equals(role);
                    })
                    .orElse(false);
        }
        if (!canShare) {
            journalService.logAction(grantedBy, "SHARE", "Tentative de partage non autorisee du dossier " + dossierId, dossier.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Vous ne pouvez pas partager ce dossier");
        }

        Utilisateur recipient = utilisateurRepository.findById(recipientId)
                .orElseThrow(() -> new RuntimeException("Utilisateur destinataire non trouvé"));

        AccesDossier access = new AccesDossier();
        access.setDossier(dossier);
        access.setUtilisateur(recipient);
        access.setNiveauPermission(permission);
        access.setInheritance(inheritance == null || inheritance);
        access.setGrantedBy(grantedBy);
        access.setGrantedAt(LocalDateTime.now());

        AccesDossier saved = accesDossierRepository.save(access);
        
        // CRÉATION PROACTIVE ACL: Si inheritance=true, créer des acces_document pour tous les documents existants
        if (Boolean.TRUE.equals(access.getInheritance())) {
            int documentsProcessed = propagateFolderAccessToDocuments(dossier, recipient, permission, grantedBy);
            journalService.logAction(grantedBy, "SHARE", 
                "Partage du dossier " + dossierId + " vers " + recipientId + 
                " avec héritage - " + documentsProcessed + " documents traités", 
                dossier.getOrganisationId(), "SUCCESS", null, null);
        } else {
            journalService.logAction(grantedBy, "SHARE", 
                "Partage du dossier " + dossierId + " vers " + recipientId, 
                dossier.getOrganisationId(), "SUCCESS", null, null);
        }
        
        return saved;
    }

    @Transactional(readOnly = true)
    public List<AccesDossier> listDossierAccess(UUID dossierId, UUID actorId) {
        Dossier dossier = dossierRepository.findById(dossierId)
                .orElseThrow(() -> new RuntimeException("Dossier non trouvé"));
        if (!canManageDossierSharing(dossier, actorId)) {
            journalService.logAction(actorId, "SHARE", "Tentative de consultation des acces dossier non autorisee " + dossierId, dossier.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé");
        }
        List<AccesDossier> accesses = accesDossierRepository.findByDossier_Id(dossierId);
        journalService.logAction(actorId, "VIEW_ACCESS", "Consultation des accès pour le dossier : " + dossier.getNom(), dossier.getOrganisationId(), "SUCCESS", null, null);
        return accesses;
    }

    @Transactional
    public void revokeDossierAccess(UUID dossierId, UUID recipientId, UUID actorId) {
        Dossier dossier = dossierRepository.findById(dossierId)
                .orElseThrow(() -> new RuntimeException("Dossier non trouvé"));
        if (!canManageDossierSharing(dossier, actorId)) {
            journalService.logAction(actorId, "SHARE", "Tentative de revocation dossier non autorisee " + dossierId, dossier.getOrganisationId(), "FAILED", null, null);
            throw new RuntimeException("Accès non autorisé");
        }
        accesDossierRepository.deleteByDossier_IdAndUtilisateur_Id(dossierId, recipientId);
        journalService.logAction(actorId, "SHARE", "Revocation d'acces au dossier " + dossierId + " pour " + recipientId, dossier.getOrganisationId(), "SUCCESS", null, null);
    }

    private boolean canManageDossierSharing(Dossier dossier, UUID actorId) {
        boolean canShare = dossier.getOwnerId() != null && dossier.getOwnerId().equals(actorId);
        if (!canShare && dossier.getOrganisationId() != null) {
            canShare = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(dossier.getOrganisationId(), actorId)
                    .map(uro -> {
                        String role = uro.getRole().getNom();
                        return "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role) || "ORG_MANAGER".equals(role);
                    })
                    .orElse(false);
        }
        return canShare;
    }

    private boolean canManageDocumentSharing(Document doc, UUID actorId) {
        boolean canShare = doc.getOwnerId() != null && doc.getOwnerId().equals(actorId);
        if (!canShare && doc.getOrganisationId() != null) {
            canShare = utilisateurRoleOrganisationRepository
                    .findByOrganisation_IdAndUtilisateur_Id(doc.getOrganisationId(), actorId)
                    .map(uro -> {
                        String role = uro.getRole().getNom();
                        return "ORG_SUPER_ADMIN".equals(role) || "ORG_ADMIN".equals(role);
                    })
                    .orElse(false);
        }
        return canShare;
    }

    /**
     * Crée proactivement des entrées acces_document pour tous les documents d'un dossier partagé.
     * Cette méthode parcourt récursivement tous les sous-dossiers.
     * 
     * @param dossier Le dossier parent partagé
     * @param recipient L'utilisateur destinataire
     * @param permission Le niveau de permission à accorder
     * @param grantedBy L'utilisateur qui accorde l'accès
     * @return Nombre de documents traités
     */
    private int propagateFolderAccessToDocuments(Dossier dossier, Utilisateur recipient, 
                                                  PermissionType permission, UUID grantedBy) {
        int count = 0;
        
        // 1. Traiter tous les documents directs du dossier
        List<Document> documents = documentRepository.findByDossierId(dossier.getId());
        for (Document doc : documents) {
            // Ne créer l'ACL que si elle n'existe pas déjà
            boolean alreadyExists = accesDocumentRepository
                    .findByDocumentIdAndUtilisateurId(doc.getId(), recipient.getId())
                    .isPresent();
            
            if (!alreadyExists) {
                AccesDocument access = new AccesDocument();
                access.setDocument(doc);
                access.setUtilisateur(recipient);
                access.setNiveauPermission(permission);
                access.setGrantedBy(grantedBy);
                access.setGrantedAt(LocalDateTime.now());
                
                // Note: encryptedDEKForUser, ivDEK, macDEK, senderPublicKey doivent être
                // fournis par le client pour respecter l'architecture Zero-Knowledge
                // Pour l'instant, on les laisse null - le client devra les mettre à jour
                // lors du premier accès au document
                access.setEncryptedDEKForUser(new byte[0]); // Placeholder
                access.setIvDEK(new byte[0]);
                access.setMacDEK(new byte[0]);
                access.setSenderPublicKey(new byte[0]);
                
                accesDocumentRepository.save(access);
                count++;
            }
        }
        
        // 2. Récursion: traiter tous les sous-dossiers
        List<Dossier> subDossiers = dossierRepository.findByParentId(dossier.getId());
        for (Dossier subDossier : subDossiers) {
            count += propagateFolderAccessToDocuments(subDossier, recipient, permission, grantedBy);
        }
        
        return count;
    }
}
