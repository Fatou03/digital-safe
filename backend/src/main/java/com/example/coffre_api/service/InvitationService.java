package com.example.coffre_api.service;

import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.dto.InvitationRequest;
import com.example.coffre_api.model.Organisation;
import com.example.coffre_api.model.PasswordResetToken;
import com.example.coffre_api.model.Role;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.model.UtilisateurRoleOrganisation;
import com.example.coffre_api.model.enums.TypeCompte;
import com.example.coffre_api.repository.OrganisationRepository;
import com.example.coffre_api.repository.PasswordResetTokenRepository;
import com.example.coffre_api.repository.RoleRepository;
import com.example.coffre_api.repository.UtilisateurRepository;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.example.coffre_api.util.PasswordPolicy;
import java.net.ConnectException;
import org.springframework.beans.factory.annotation.Value;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.reactive.function.BodyInserters;
import org.springframework.web.reactive.function.client.WebClient;
import org.springframework.web.reactive.function.client.WebClientResponseException;
import org.springframework.web.server.ResponseStatusException;

@Service
@RequiredArgsConstructor
@Slf4j
public class InvitationService {

    private final UtilisateurRepository utilisateurRepository;
    private final OrganisationRepository organisationRepository;
    private final RoleRepository roleRepository;
    private final UtilisateurRoleOrganisationRepository uroRepository;
    private final InscriptionService inscriptionService;
    private final WebClient keycloakWebClient;
    @Qualifier("keycloakTokenWebClient")
    private final WebClient keycloakTokenWebClient;
    private final KeycloakProperties keycloakProperties;
    private final PasswordResetTokenRepository tokenRepository;
    private final EmailService emailService;
    private final JournalService journalService;
    private final DossierService dossierService;

    @Value("${app.frontend.base-url:}")
    private String frontendBaseUrl;

    @Transactional
    public void inviterMembre(UUID organisationId, InvitationRequest request, UUID inviteurId) {
        inviterMembre(organisationId, request, inviteurId, null);
    }

    @Transactional
    public void renvoyerInvitation(UUID organisationId, UUID membreId, UUID inviteurId) {
        renvoyerInvitation(organisationId, membreId, inviteurId, null);
    }

    @Transactional
    public void renvoyerInvitation(UUID organisationId, UUID membreId, UUID inviteurId, String frontendBaseUrlOverride) {
        Organisation organisation = organisationRepository.findById(organisationId)
                .orElseThrow(() -> new RuntimeException("Organisation non trouvee"));

        UtilisateurRoleOrganisation uro = uroRepository.findByOrganisation_IdAndUtilisateur_Id(organisationId, membreId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Membre non trouve dans l'organisation"));

        Utilisateur utilisateur = uro.getUtilisateur();
        
        byte[] kek = utilisateur.getEncryptedKEKPassword();
        if (kek != null && kek.length > 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ce compte a deja ete active");
        }

        String token = createInvitationToken(utilisateur);
        String link = buildInvitationLink(token, frontendBaseUrlOverride);
        sendInvitationEmailAsync(
                utilisateur.getEmail(),
                utilisateur.getNomComplet(),
                organisation.getNom(),
                link
        );

        journalService.logAction(inviteurId, "INVITATION_RENVOYEE", "Réenvoi de l'invitation au membre " + utilisateur.getEmail(), organisationId, "SUCCESS", null, null);
    }

    @Transactional
    public void inviterMembre(UUID organisationId, InvitationRequest request, UUID inviteurId, String frontendBaseUrlOverride) {
        Organisation organisation = organisationRepository.findById(organisationId)
                .orElseThrow(() -> new RuntimeException("Organisation non trouvee"));

        final String normalizedEmail = request.getEmail() == null
                ? ""
                : request.getEmail().trim().toLowerCase();
        if (normalizedEmail.isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Email requis pour l'invitation");
        }
        request.setEmail(normalizedEmail);

        Role role = roleRepository.findByNom(request.getRoleNom())
                .orElseThrow(() -> new RuntimeException("Role invalide"));

        final boolean[] createdNow = new boolean[] { false };
        Utilisateur utilisateur = utilisateurRepository.findByEmail(normalizedEmail)
                .orElseGet(() -> {
                    String keycloakId = createKeycloakInvitedUser(request);
                    Utilisateur created = new Utilisateur();
                    created.setKeycloakId(keycloakId);
                    created.setEmail(normalizedEmail);
                    created.setNomComplet(request.getNomComplet());
                    created.setTypeCompte(TypeCompte.ORGANIZATION);
                    created.setEncryptedKEKPassword(new byte[0]);
                    created.setEncryptedKEKRecovery(new byte[0]);
                    created.setEncryptedPrivateKey(new byte[0]);
                    created.setPublicKey(new byte[0]);
                    created.setEncryptedPrivateEncryptionKey(new byte[0]);
                    created.setPublicEncryptionKey(new byte[0]);
                    createdNow[0] = true;
                    return utilisateurRepository.save(created);
                });

        if (uroRepository.findByOrganisation_IdAndUtilisateur_Id(organisationId, utilisateur.getId()).isPresent()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Cet utilisateur est deja membre de l'organisation");
        }

        if (utilisateur.getNomComplet() == null || utilisateur.getNomComplet().isBlank()) {
            utilisateur.setNomComplet(request.getNomComplet());
            utilisateurRepository.save(utilisateur);
        }

        UtilisateurRoleOrganisation uro = new UtilisateurRoleOrganisation();
        uro.setUtilisateur(utilisateur);
        uro.setOrganisation(organisation);
        uro.setRole(role);
        uro.setAssignedBy(inviteurId);
        uroRepository.save(uro);

        dossierService.ensureMemberRootDossier(utilisateur, organisationId, inviteurId);

        inscriptionService.syncKeycloakRealmRoleForUtilisateur(utilisateur.getId());

        journalService.logAction(inviteurId, "INVITE", "Invitation du membre " + normalizedEmail + " avec le rôle " + request.getRoleNom(), organisationId, "SUCCESS", null, null);

        if (shouldSendInvitationEmail(utilisateur, createdNow[0])) {
            String token = createInvitationToken(utilisateur);
            String link = buildInvitationLink(token, frontendBaseUrlOverride);
            sendInvitationEmailAsync(
                    utilisateur.getEmail(),
                    utilisateur.getNomComplet(),
                    organisation.getNom(),
                    link
            );
        }
    }

    private String createKeycloakInvitedUser(InvitationRequest request) {
        String adminToken = getAdminAccessToken();
        String fullName = normalize(request.getNomComplet());

        Map<String, Object> userPayload = new LinkedHashMap<>();
        userPayload.put("email", request.getEmail());
        userPayload.put("username", request.getEmail());
        userPayload.put("firstName", extractFirstName(fullName));
        userPayload.put("lastName", extractLastName(fullName));
        userPayload.put("enabled", true);
        userPayload.put("emailVerified", false);

        ResponseEntity<Void> resp = keycloakWebClient.post()
                .uri("/admin/realms/{realm}/users", keycloakProperties.getRealm())
                .header("Authorization", "Bearer " + adminToken)
                .contentType(MediaType.APPLICATION_JSON)
                .bodyValue(userPayload)
                .retrieve()
                .toBodilessEntity()
                .block(Duration.ofSeconds(10));

        if (resp == null || resp.getHeaders() == null || resp.getHeaders().getLocation() == null) {
            throw new RuntimeException("Erreur Keycloak: location utilisateur introuvable");
        }

        String location = resp.getHeaders().getLocation().toString();
        String userId = location.substring(location.lastIndexOf('/') + 1);
        return userId;
    }

    private String normalize(String value) {
        return value == null ? "" : value.trim().replaceAll("\\s+", " ");
    }

    private String extractFirstName(String fullName) {
        String[] parts = normalize(fullName).split(" ", 2);
        return parts[0];
    }

    private String extractLastName(String fullName) {
        String[] parts = normalize(fullName).split(" ", 2);
        return parts.length > 1 ? parts[1] : parts[0];
    }

    @Transactional(readOnly = true)
    public Map<String, String> validateInvitationToken(String token) {
        PasswordResetToken t = findValidInvitationToken(token);
        return Map.of(
                "email", t.getUser().getEmail(),
                "nomComplet", t.getUser().getNomComplet()
        );
    }

    @Transactional
    public void acceptInvitation(String token, String newPassword) {
        PasswordPolicy.requireStrong(newPassword);
        PasswordResetToken t = findValidInvitationToken(token);
        Utilisateur user = t.getUser();
        setKeycloakPassword(user.getKeycloakId(), newPassword);
        t.setUsed(true);
        t.setUsedAt(LocalDateTime.now());
        tokenRepository.save(t);
    }

    @Transactional
    public void demanderNouveauLienInvitation(String email) {
        final String normalizedEmail = email == null ? "" : email.trim().toLowerCase();
        if (normalizedEmail.isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Email requis");
        }

        Utilisateur utilisateur = utilisateurRepository.findByEmail(normalizedEmail)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utilisateur non trouvé"));

        // Vérifier si l'utilisateur est déjà actif (a déjà un KEK)
        byte[] kek = utilisateur.getEncryptedKEKPassword();
        if (kek != null && kek.length > 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ce compte est déjà activé. Veuillez utiliser la récupération de mot de passe si besoin.");
        }

        // Trouver l'organisation principale (la première dans laquelle il est membre)
        UtilisateurRoleOrganisation uro = uroRepository.findByUtilisateur_Id(utilisateur.getId())
                .stream()
                .findFirst()
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Aucune invitation trouvée pour cet utilisateur"));

        Organisation organisation = uro.getOrganisation();

        String token = createInvitationToken(utilisateur);
        String link = buildInvitationLink(token, null);
        sendInvitationEmailAsync(
                utilisateur.getEmail(),
                utilisateur.getNomComplet(),
                organisation.getNom(),
                link
        );

        journalService.logAction(utilisateur.getId(), "DEMANDE_NOUVEAU_LIEN_INVITATION", "Demande d'un nouveau lien d'invitation par l'utilisateur", null, "SUCCESS", null, null);
    }

    private PasswordResetToken findValidInvitationToken(String token) {
        PasswordResetToken t = tokenRepository.findByToken(token)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, "Le lien d'invitation est invalide ou inexistant."));
        
        if (!"INVITATION".equalsIgnoreCase(t.getType())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ce lien n'est pas une invitation valide.");
        }
        
        if (t.isUsed()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Cette invitation a déjà été utilisée pour activer le compte.");
        }
        
        // On vérifie l'expiration avec une petite marge de sécurité (5 min) pour éviter les problèmes de synchro horloge
        if (LocalDateTime.now().minusMinutes(5).isAfter(t.getExpiryTime())) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Le lien d'invitation a expiré (validité de 7 jours). Veuillez en demander un nouveau.");
        }
        
        return t;
    }

    private void setKeycloakPassword(String keycloakUserId, String newPassword) {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("type", "password");
        payload.put("value", newPassword);
        payload.put("temporary", false);

        RuntimeException last = null;
        for (int attempt = 1; attempt <= 3; attempt++) {
            try {
                String adminToken = getAdminAccessToken();
                keycloakWebClient.put()
                        .uri("/admin/realms/{realm}/users/{userId}/reset-password", keycloakProperties.getRealm(), keycloakUserId)
                        .header("Authorization", "Bearer " + adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .bodyValue(payload)
                        .retrieve()
                        .toBodilessEntity()
                        .block(Duration.ofSeconds(20));
                return;
            } catch (WebClientResponseException ex) {
                log.warn("Keycloak reset-password error: {} {}", ex.getStatusCode(), ex.getResponseBodyAsString());
                if (ex.getStatusCode() == HttpStatus.NOT_FOUND) {
                    throw new ResponseStatusException(
                            HttpStatus.BAD_GATEWAY,
                            "Impossible de definir le mot de passe: utilisateur Keycloak introuvable.",
                            ex
                    );
                }
                if (ex.getStatusCode() == HttpStatus.FORBIDDEN) {
                    throw new ResponseStatusException(
                            HttpStatus.BAD_GATEWAY,
                            "Keycloak refuse la mise a jour du mot de passe (droits admin insuffisants).",
                            ex
                    );
                }
                if (ex.getStatusCode().is5xxServerError() && attempt < 3) {
                    last = new ResponseStatusException(
                            HttpStatus.BAD_GATEWAY,
                            "Keycloak indisponible temporairement. Nouvelle tentative (" + attempt + "/3).",
                            ex
                    );
                    sleepSilently(250L * attempt);
                    continue;
                }
                throw new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Impossible de definir le mot de passe (Keycloak). Status: " + ex.getStatusCode(),
                        ex
                );
            } catch (Exception ex) {
                if (isConnectionProblem(ex) && attempt < 3) {
                    last = new ResponseStatusException(
                            HttpStatus.BAD_GATEWAY,
                            "Keycloak injoignable temporairement. Nouvelle tentative (" + attempt + "/3).",
                            ex
                    );
                    sleepSilently(250L * attempt);
                    continue;
                }
                if (isConnectionProblem(ex)) {
                    throw new ResponseStatusException(
                            HttpStatus.BAD_GATEWAY,
                            "Keycloak injoignable depuis l API. Verifiez KEYCLOAK_AUTH_SERVER_URL (actuel: "
                                    + keycloakProperties.getAuthServerUrl()
                                    + ").",
                            ex
                    );
                }
                throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Impossible de definir le mot de passe (Keycloak).", ex);
            }
        }
        if (last != null) {
            throw last;
        }
    }

    private static boolean isConnectionProblem(Throwable e) {
        for (Throwable t = e; t != null; t = t.getCause()) {
            if (t instanceof ConnectException) return true;
            String msg = t.getMessage();
            if (msg != null) {
                String m = msg.toLowerCase();
                if (m.contains("connection refused")) return true;
                if (m.contains("connection was closed")) return true;
                if (m.contains("premature") && m.contains("close")) return true;
                if (m.contains("timeout")) return true;
            }
        }
        return false;
    }

    private static void sleepSilently(long millis) {
        try {
            Thread.sleep(millis);
        } catch (InterruptedException ie) {
            Thread.currentThread().interrupt();
        }
    }

    @Async
    public void sendInvitationEmailAsync(String email, String inviteeName, String orgNom, String link) {
        emailService.sendInvitationEmail(email, inviteeName, orgNom, "", link);
    }

    private boolean shouldSendInvitationEmail(Utilisateur utilisateur, boolean createdNow) {
        if (createdNow) {
            return true;
        }
        byte[] kek = utilisateur.getEncryptedKEKPassword();
        return kek == null || kek.length == 0;
    }

    private String createInvitationToken(Utilisateur utilisateur) {
        List<PasswordResetToken> previous = tokenRepository.findByUserAndTypeAndUsedFalse(utilisateur, "INVITATION");
        for (PasswordResetToken p : previous) {
            p.setUsed(true);
            p.setUsedAt(LocalDateTime.now());
            tokenRepository.save(p);
        }

        PasswordResetToken t = new PasswordResetToken();
        t.setToken(UUID.randomUUID().toString());
        t.setUser(utilisateur);
        t.setExpiryTime(LocalDateTime.now().plusDays(7)); // Étendu à 7 jours
        t.setUsed(false);
        t.setType("INVITATION");
        tokenRepository.save(t);
        return t.getToken();
    }

    private String buildInvitationLink(String token, String frontendBaseUrlOverride) {
        String base = resolveBaseUrl(frontendBaseUrlOverride);
        // Don't URL-encode the token here - it will be encoded by the browser when clicking the link
        // Double encoding causes validation failures
        
        // Si base est vide, utiliser une URL relative (le navigateur resolura automatiquement)
        if (base.isBlank()) {
            return "/#/accept-invitation?token=" + token;
        }
        
        return base + "/#/accept-invitation?token=" + token;
    }

    private String resolveBaseUrl(String override) {
        // 1. Utiliser l'override si fourni (priorite maximale)
        String base = (override != null && !override.isBlank()) 
            ? override 
            : (frontendBaseUrl == null ? "" : frontendBaseUrl.trim());
        
        // 2. Si utilise la valeur par defaut (localhost:23602), essayer de detecter le vrai port
        boolean usingDefault = base.isBlank() || base.contains("localhost:23602");
        if (usingDefault) {
            try {
                var request = ((ServletRequestAttributes) RequestContextHolder.getRequestAttributes()).getRequest();
                
                // Essayer d'abord de recuperer le Referer ou Origin (indique d'ou vient la requete frontend)
                String referer = request.getHeader("Referer");
                String origin = request.getHeader("Origin");
                
                // Utiliser Origin en priorite (plus fiable pour les requetes AJAX/Fetch)
                if (origin != null && !origin.isBlank()) {
                    base = origin;
                    log.info("Frontend base URL from Origin header: {}", base);
                } 
                // Sinon utiliser Referer
                else if (referer != null && !referer.isBlank()) {
                    // Extraire l'URL de base du referer
                    java.net.URI uri = java.net.URI.create(referer);
                    base = uri.getScheme() + "://" + uri.getHost();
                    if (uri.getPort() != -1 && uri.getPort() != 80 && uri.getPort() != 443) {
                        base += ":" + uri.getPort();
                    }
                    log.info("Frontend base URL from Referer header: {}", base);
                } 
                // Fallback: utiliser les informations de la requete
                else {
                    String scheme = request.getScheme();
                    String serverName = request.getServerName();
                    int serverPort = request.getServerPort();
                    
                    base = scheme + "://" + serverName;
                    if (("http".equals(scheme) && serverPort != 80) || 
                        ("https".equals(scheme) && serverPort != 443)) {
                        base += ":" + serverPort;
                    }
                    log.info("Frontend base URL from request: {} (port {})", base, serverPort);
                }
            } catch (Exception e) {
                log.warn("Could not auto-detect frontend URL: {}", e.getMessage());
                // Retourne une URL relative - le frontend devra la corriger
                base = "";
            }
        }
        
        // Normaliser: retirer les slashes de fin
        while (base.endsWith("/")) {
            base = base.substring(0, base.length() - 1);
        }
        
        return base;
    }

    private String getAdminAccessToken() {
        try {
            return requestPasswordAdminToken();
        } catch (WebClientResponseException ex) {
            log.warn(
                    "Echec admin-cli/master ({}). Tentative via client_credentials.",
                    ex.getStatusCode()
            );
        } catch (Exception ex) {
            log.warn("Echec admin-cli/master: {}", ex.getMessage());
        }

        if (keycloakProperties.getClientSecret() != null && !keycloakProperties.getClientSecret().isBlank()) {
            try {
                return requestClientCredentialsToken();
            } catch (WebClientResponseException ex) {
                log.warn(
                        "Echec client_credentials pour {} ({}).",
                        keycloakProperties.getClientId(),
                        ex.getStatusCode()
                );
            } catch (Exception ex) {
                log.warn("Echec client_credentials pour {}: {}", keycloakProperties.getClientId(), ex.getMessage());
            }
        }

        try {
            return requestPasswordAdminToken();
        } catch (WebClientResponseException ex) {
            log.error("Erreur lors de la recuperation du token Keycloak: Status={}, Body={}",
                    ex.getStatusCode(), ex.getResponseBodyAsString());
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Keycloak: authentification admin echouee", ex);
        } catch (Exception ex) {
            throw new RuntimeException("Erreur lors de la recuperation du token admin", ex);
        }
    }

    private String requestClientCredentialsToken() throws Exception {
        MultiValueMap<String, String> formData = new LinkedMultiValueMap<>();
        formData.add("client_id", keycloakProperties.getClientId());
        formData.add("client_secret", keycloakProperties.getClientSecret());
        formData.add("grant_type", "client_credentials");

        String response = keycloakTokenWebClient.post()
                .uri(java.net.URI.create(keycloakProperties.getTokenUri()))
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(BodyInserters.fromFormData(formData))
                .retrieve()
                .bodyToMono(String.class)
                .block(Duration.ofSeconds(10));

        return extractAccessToken(response);
    }

    private String requestPasswordAdminToken() throws Exception {
        MultiValueMap<String, String> formData = new LinkedMultiValueMap<>();
        formData.add(
                "client_id",
                keycloakProperties.getAdminClientId() == null || keycloakProperties.getAdminClientId().isBlank()
                        ? "admin-cli"
                        : keycloakProperties.getAdminClientId()
        );
        formData.add("grant_type", "password");
        formData.add("username", keycloakProperties.getAdminUsername());
        formData.add("password", keycloakProperties.getAdminPassword());

        String response = keycloakTokenWebClient.post()
                .uri(java.net.URI.create(keycloakProperties.getAdminTokenUri()))
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .body(BodyInserters.fromFormData(formData))
                .retrieve()
                .bodyToMono(String.class)
                .block(Duration.ofSeconds(10));

        return extractAccessToken(response);
    }

    private String extractAccessToken(String response) throws Exception {
        ObjectMapper mapper = new ObjectMapper();
        JsonNode node = mapper.readTree(response);
        JsonNode tokenNode = node.get("access_token");
        if (tokenNode == null || tokenNode.asText().isBlank()) {
            throw new IllegalStateException("Reponse Keycloak sans access_token");
        }
        return tokenNode.asText();
    }
}
