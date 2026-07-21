package com.example.coffre_api.controller;

import com.example.coffre_api.dto.DossierSharingRequest;
import com.example.coffre_api.dto.UserSharingRequest;
import com.example.coffre_api.dto.DocumentAccessDto;
import com.example.coffre_api.model.AccesDocument;
import com.example.coffre_api.model.AccesDossier;
import com.example.coffre_api.model.LienPartage;
import com.example.coffre_api.service.DocumentService;
import com.example.coffre_api.service.SharingService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDateTime;
import java.util.Base64;
import java.util.UUID;

import com.example.coffre_api.service.SecurityService;

@RestController
@RequestMapping("/api/sharing")
@RequiredArgsConstructor
public class SharingController {

    private final SharingService sharingService;
    private final SecurityService securityService;
    private final DocumentService documentService;

    @PostMapping("/user")
    public ResponseEntity<AccesDocument> shareWithUser(@RequestBody UserSharingRequest request) {

        UUID currentUserId = securityService.getCurrentUserId();
        byte[] encryptedDEKForUser = Base64.getDecoder().decode(request.getEncryptedDEKForUserBase64());
        byte[] ivDEK = Base64.getDecoder().decode(request.getIvDEKBase64());
        byte[] macDEK = Base64.getDecoder().decode(request.getMacDEKBase64());
        byte[] senderPublicKey = Base64.getDecoder().decode(request.getSenderPublicKeyBase64());

        AccesDocument access = sharingService.shareWithUser(
                request.getDocumentId(),
                request.getRecipientId(),
                encryptedDEKForUser,
                ivDEK,
                macDEK,
                senderPublicKey,
                request.getPermission(),
                currentUserId
        );
        return ResponseEntity.ok(access);
    }

    @PostMapping("/dossier/user")
    public ResponseEntity<AccesDossier> shareDossierWithUser(@RequestBody DossierSharingRequest request) {
        UUID currentUserId = securityService.getCurrentUserId();
        AccesDossier access = sharingService.shareDossierWithUser(
                request.getDossierId(),
                request.getRecipientId(),
                request.getPermission(),
                request.getInheritance(),
                currentUserId
        );
        return ResponseEntity.ok(access);
    }

    @GetMapping("/document/{documentId}/access")
    public ResponseEntity<java.util.List<DocumentAccessDto>> listDocumentAccess(@PathVariable UUID documentId) {
        UUID currentUserId = securityService.getCurrentUserId();
        return ResponseEntity.ok(
                sharingService.listDocumentAccess(documentId, currentUserId)
                        .stream()
                        .map(a -> new DocumentAccessDto(
                                a.getId(),
                                a.getUtilisateur().getId(),
                                a.getUtilisateur().getEmail(),
                                a.getNiveauPermission() != null ? a.getNiveauPermission().name() : null,
                                a.getGrantedBy(),
                                a.getGrantedAt()
                        ))
                        .toList()
        );
    }

    @DeleteMapping("/document/{documentId}/access/{recipientId}")
    public ResponseEntity<Void> revokeDocumentAccess(@PathVariable UUID documentId, @PathVariable UUID recipientId) {
        UUID currentUserId = securityService.getCurrentUserId();
        sharingService.revokeDocumentAccess(documentId, recipientId, currentUserId);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/dossier/{dossierId}/access")
    public ResponseEntity<java.util.List<AccesDossier>> listDossierAccess(@PathVariable UUID dossierId) {
        UUID currentUserId = securityService.getCurrentUserId();
        return ResponseEntity.ok(sharingService.listDossierAccess(dossierId, currentUserId));
    }

    @DeleteMapping("/dossier/{dossierId}/access/{recipientId}")
    public ResponseEntity<Void> revokeDossierAccess(@PathVariable UUID dossierId, @PathVariable UUID recipientId) {
        UUID currentUserId = securityService.getCurrentUserId();
        sharingService.revokeDossierAccess(dossierId, recipientId, currentUserId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/link")
    public ResponseEntity<LienPartage> createLink(@RequestBody CreateLinkRequest request) {

        UUID currentUserId = securityService.getCurrentUserId();
        byte[] encryptedDEKForLink = Base64.getDecoder().decode(request.encryptedDEKForLinkBase64());
        LocalDateTime expiration = request.expiration() != null ? LocalDateTime.parse(request.expiration()) : null;
        Boolean allowDownload = request.allowDownload() != null ? request.allowDownload() : true;
        
        LienPartage link = sharingService.createSharingLink(
                request.documentId(),
                request.token(),
                encryptedDEKForLink,
                expiration,
                request.maxAccess(),
                allowDownload,
                currentUserId
        );
        return ResponseEntity.ok(link);
    }

    @GetMapping("/link/{token}")
    public ResponseEntity<DocumentService.DocumentResponse> accessByLink(
            @PathVariable String token,
            jakarta.servlet.http.HttpServletRequest request) {
        String ipAddress = getClientIp(request);
        String userAgent = request.getHeader("User-Agent");
        return ResponseEntity.ok(sharingService.accessByLink(token, ipAddress, userAgent));
    }

    @GetMapping("/link/{token}/download")
    public ResponseEntity<byte[]> downloadByLink(
            @PathVariable String token,
            jakarta.servlet.http.HttpServletRequest request) throws Exception {
        String ipAddress = getClientIp(request);
        String userAgent = request.getHeader("User-Agent");
        DocumentService.DocumentResponse doc = sharingService.accessDownloadByLink(token, ipAddress, userAgent);
        return ResponseEntity.ok(documentService.getDocumentChiffrePublic(doc.id()));
    }

    @GetMapping("/link/{token}/content")
    public ResponseEntity<byte[]> contentByLink(
            @PathVariable String token,
            jakarta.servlet.http.HttpServletRequest request) throws Exception {
        String ipAddress = getClientIp(request);
        String userAgent = request.getHeader("User-Agent");
        DocumentService.DocumentResponse doc = sharingService.accessByLink(token, ipAddress, userAgent, false);
        return ResponseEntity.ok(documentService.getDocumentChiffrePublic(doc.id()));
    }
    
    private String getClientIp(jakarta.servlet.http.HttpServletRequest request) {
        // Check X-Forwarded-For header (for reverse proxy/load balancer)
        String xForwardedFor = request.getHeader("X-Forwarded-For");
        if (xForwardedFor != null && !xForwardedFor.isBlank()) {
            // X-Forwarded-For can contain multiple IPs, take the first one
            return xForwardedFor.split(",")[0].trim();
        }
        
        // Check X-Real-IP header
        String xRealIp = request.getHeader("X-Real-IP");
        if (xRealIp != null && !xRealIp.isBlank()) {
            return xRealIp;
        }
        
        // Fallback to remote address
        return request.getRemoteAddr();
    }

    public record CreateLinkRequest(
        UUID documentId, 
        String token, 
        String encryptedDEKForLinkBase64, 
        String expiration, 
        Integer maxAccess,
        Boolean allowDownload
    ) {
    }
}
