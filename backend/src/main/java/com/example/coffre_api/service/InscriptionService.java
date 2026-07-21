package com.example.coffre_api.service;

import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.dto.FinalisationRequest;
import com.example.coffre_api.dto.InscriptionRequest;
import com.example.coffre_api.dto.SecurityPrefsDto;
import com.example.coffre_api.model.KeyDerivation;
import com.example.coffre_api.model.Organisation;
import com.example.coffre_api.model.Role;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.model.UtilisateurRoleOrganisation;
import com.example.coffre_api.model.enums.TypeCompte;
import com.example.coffre_api.repository.KeyDerivationRepository;
import com.example.coffre_api.repository.OrganisationRepository;
import com.example.coffre_api.repository.RoleRepository;
import com.example.coffre_api.repository.UtilisateurRepository;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import com.example.coffre_api.util.PasswordPolicy;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Predicate;
import org.springframework.http.HttpMethod;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.util.MultiValueMap;
import org.springframework.web.reactive.function.client.WebClient;
import org.springframework.web.reactive.function.client.WebClientResponseException;
import org.springframework.web.server.ResponseStatusException;

@Service
@RequiredArgsConstructor
@Slf4j
public class InscriptionService {

    private static final Base64.Decoder BASE64_DECODER = Base64.getDecoder();

    private final UtilisateurRepository utilisateurRepository;
    private final KeyDerivationRepository keyDerivationRepository;
    private final OrganisationRepository organisationRepository;
    private final RoleRepository roleRepository;
    private final UtilisateurRoleOrganisationRepository utilisateurRoleOrgRepository;
    private final WebClient keycloakWebClient;
    private final JournalService journalService;
    private final KeycloakProperties keycloakProperties;
    private final UserSecurityService userSecurityService;

    @Transactional
    public void inscrire(InscriptionRequest request) {
        String adminToken = null;
        String keycloakId = null;
        String email = normalizeEmail(request.getEmail());

        try {
            log.info("Debut inscription pour {}", email);
            validateRegistrationRequest(request, email);

            adminToken = getAdminAccessToken();
            keycloakId = createKeycloakUser(request, adminToken);
            String keycloakRoleName = resolveKeycloakRoleName(request.getTypeCompte());
            assignRealmRoleToKeycloakUser(keycloakId, keycloakRoleName, adminToken);

            Organisation organisation = null;
            if (TypeCompte.ORGANIZATION.equals(request.getTypeCompte())) {
                organisation = new Organisation();
                organisation.setNom(normalize(request.getNomOrganisation()));
                organisation.setSecteur(normalizeNullable(request.getSecteur()));
                organisation.setAdresse(normalizeNullable(request.getAdresse()));
                organisation.setNinea(normalizeNullable(request.getNinea()));
                organisation.setKeycloakGroupId(createKeycloakGroup(organisation.getNom(), adminToken));
                organisation = organisationRepository.save(organisation);
            }

            Utilisateur utilisateur = new Utilisateur();
            utilisateur.setKeycloakId(keycloakId);
            utilisateur.setEmail(email);
            utilisateur.setNomComplet(normalize(request.getNomComplet()));
            utilisateur.setTypeCompte(request.getTypeCompte());
            utilisateur.setEncryptedKEKPassword(decodeOptionalOrEmpty(request.getEncryptedKEKPasswordBase64(), "encryptedKEKPasswordBase64"));
            utilisateur.setEncryptedKEKRecovery(decodeOptionalOrEmpty(request.getEncryptedKEKRecoveryBase64(), "encryptedKEKRecoveryBase64"));
            utilisateur.setEncryptedPrivateKey(decodeOptionalOrEmpty(request.getEncryptedPrivateKeyBase64(), "encryptedPrivateKeyBase64"));
            utilisateur.setPublicKey(decodeOptionalOrEmpty(request.getPublicKeyBase64(), "publicKeyBase64"));
            utilisateur.setEncryptedPrivateEncryptionKey(decodeOptionalOrEmpty(
                    request.getEncryptedPrivateEncryptionKeyBase64(),
                    "encryptedPrivateEncryptionKeyBase64"
            ));
            utilisateur.setPublicEncryptionKey(decodeOptionalOrEmpty(request.getPublicEncryptionKeyBase64(), "publicEncryptionKeyBase64"));
            utilisateur = utilisateurRepository.save(utilisateur);

            if (request.getSaltUserBase64() != null && !request.getSaltUserBase64().isBlank()) {
                KeyDerivation keyDerivation = new KeyDerivation();
                keyDerivation.setUtilisateur(utilisateur);
                keyDerivation.setSalt(decodeRequired(request.getSaltUserBase64(), "saltUserBase64"));
                keyDerivationRepository.save(keyDerivation);
            }

            Role role = resolveDefaultRole(request.getTypeCompte());

            UtilisateurRoleOrganisation uro = new UtilisateurRoleOrganisation();
            uro.setUtilisateur(utilisateur);
            uro.setOrganisation(organisation);
            uro.setRole(role);
            uro.setAssignedBy(utilisateur.getId());
            utilisateurRoleOrgRepository.save(uro);

            journalService.logAction(
                    utilisateur.getId(),
                    "REGISTER",
                    "Inscription de l'utilisateur : " + utilisateur.getEmail(),
                    organisation != null ? organisation.getId() : null,
                    "SUCCESS",
                    null,
                    null
            );

            log.info("Fin inscription reussie pour {}", email);
        } catch (WebClientResponseException.Conflict ex) {
            // 409 CONFLICT: User already exists in Keycloak but not in local DB
            // Try to recover by finding the Keycloak user and completing registration
            log.warn("Utilisateur existe deja dans Keycloak (409), tentative de recuperation pour {}", email);
            try {
                keycloakId = findKeycloakUserByEmail(email, adminToken);
                if (keycloakId != null) {
                    // Check if user already exists in local DB
                    if (utilisateurRepository.findByKeycloakId(keycloakId).isPresent()) {
                        throw new ResponseStatusException(HttpStatus.CONFLICT, "Email deja utilise");
                    }
                    // Continue with registration using existing Keycloak user
                    log.info("Recuperation de l'utilisateur Keycloak {} pour inscription", keycloakId);
                    // Re-call the rest of the registration with the existing keycloakId
                    completeRegistration(request, email, keycloakId, adminToken);
                    return;
                }
            } catch (ResponseStatusException rex) {
                throw rex;
            } catch (Exception recoveryEx) {
                log.error("Echec de la recuperation lors d'un 409: {}", recoveryEx.getMessage());
            }
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email deja utilise");
        } catch (WebClientResponseException ex) {
            log.error("Erreur Keycloak: Status={}, Body={}", ex.getStatusCode(), ex.getResponseBodyAsString());
            throw mapKeycloakException(ex);
        } catch (ResponseStatusException ex) {
            throw ex;
        } catch (Exception ex) {
            rollbackKeycloakUser(adminToken, keycloakId);
            log.error("Erreur lors de l'inscription", ex);
            throw new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Inscription impossible: " + rootMessage(ex),
                    ex
            );
        }
    }

    private String rootMessage(Throwable ex) {
        Throwable current = ex;
        while (current.getCause() != null) {
            current = current.getCause();
        }
        String message = current.getMessage();
        if (message == null || message.isBlank()) {
            message = ex.getMessage();
        }
        return message == null || message.isBlank()
                ? "service d'authentification indisponible"
                : message;
    }

    private void completeRegistration(InscriptionRequest request, String email, String keycloakId, String adminToken) {
        Organisation organisation = null;
        if (TypeCompte.ORGANIZATION.equals(request.getTypeCompte())) {
            organisation = new Organisation();
            organisation.setNom(normalize(request.getNomOrganisation()));
            organisation.setSecteur(normalizeNullable(request.getSecteur()));
            organisation.setAdresse(normalizeNullable(request.getAdresse()));
            organisation.setNinea(normalizeNullable(request.getNinea()));
            // Don't create group again, it should already exist
            organisation = organisationRepository.save(organisation);
        }

        Utilisateur utilisateur = new Utilisateur();
        utilisateur.setKeycloakId(keycloakId);
        utilisateur.setEmail(email);
        utilisateur.setNomComplet(normalize(request.getNomComplet()));
        utilisateur.setTypeCompte(request.getTypeCompte());
        utilisateur.setEncryptedKEKPassword(decodeOptionalOrEmpty(request.getEncryptedKEKPasswordBase64(), "encryptedKEKPasswordBase64"));
        utilisateur.setEncryptedKEKRecovery(decodeOptionalOrEmpty(request.getEncryptedKEKRecoveryBase64(), "encryptedKEKRecoveryBase64"));
        utilisateur.setEncryptedPrivateKey(decodeOptionalOrEmpty(request.getEncryptedPrivateKeyBase64(), "encryptedPrivateKeyBase64"));
        utilisateur.setPublicKey(decodeOptionalOrEmpty(request.getPublicKeyBase64(), "publicKeyBase64"));
        utilisateur.setEncryptedPrivateEncryptionKey(decodeOptionalOrEmpty(
                request.getEncryptedPrivateEncryptionKeyBase64(),
                "encryptedPrivateEncryptionKeyBase64"
        ));
        utilisateur.setPublicEncryptionKey(decodeOptionalOrEmpty(request.getPublicEncryptionKeyBase64(), "publicEncryptionKeyBase64"));
        utilisateur = utilisateurRepository.save(utilisateur);

        if (request.getSaltUserBase64() != null && !request.getSaltUserBase64().isBlank()) {
            KeyDerivation keyDerivation = new KeyDerivation();
            keyDerivation.setUtilisateur(utilisateur);
            keyDerivation.setSalt(decodeRequired(request.getSaltUserBase64(), "saltUserBase64"));
            keyDerivationRepository.save(keyDerivation);
        }

        Role role = resolveDefaultRole(request.getTypeCompte());

        UtilisateurRoleOrganisation uro = new UtilisateurRoleOrganisation();
        uro.setUtilisateur(utilisateur);
        uro.setOrganisation(organisation);
        uro.setRole(role);
        uro.setAssignedBy(utilisateur.getId());
        utilisateurRoleOrgRepository.save(uro);

        journalService.logAction(
                utilisateur.getId(),
                "REGISTER",
                "Inscription de l'utilisateur (recuperation): " + utilisateur.getEmail(),
                organisation != null ? organisation.getId() : null,
                "SUCCESS",
                null,
                null
        );

        log.info("Fin inscription reussie (recuperation) pour {}", email);
    }

    String createKeycloakGroup(String groupName, String adminToken) {
        String groupUrl = "/admin/realms/" + keycloakProperties.getRealm() + "/groups";
        Map<String, String> groupData = Map.of("name", groupName);

        ResponseEntity<Void> response = keycloakWebClient.post()
                .uri(groupUrl)
                .header("Authorization", "Bearer " + adminToken)
                .contentType(MediaType.APPLICATION_JSON)
                .bodyValue(groupData)
                .retrieve()
                .toBodilessEntity()
                .block(Duration.ofSeconds(10));

        if (response != null && response.getStatusCode().is2xxSuccessful()) {
            JsonNode groups = keycloakWebClient.get()
                    .uri(uriBuilder -> uriBuilder.path(groupUrl).queryParam("search", groupName).build())
                    .header("Authorization", "Bearer " + adminToken)
                    .retrieve()
                    .bodyToMono(JsonNode.class)
                    .block(Duration.ofSeconds(10));

            if (groups != null && groups.isArray() && groups.size() > 0) {
                return groups.get(0).get("id").asText();
            }
        }

        throw new RuntimeException("Erreur lors de la creation du groupe Keycloak");
    }

    String getAdminAccessToken() {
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
            log.error("Erreur inattendue lors de la recuperation du token", ex);
            throw new RuntimeException("Erreur lors de la recuperation du token admin", ex);
        }
    }

    private String requestClientCredentialsToken() throws Exception {
        MultiValueMap<String, String> formData = new LinkedMultiValueMap<>();
        formData.add("client_id", keycloakProperties.getClientId());
        formData.add("client_secret", keycloakProperties.getClientSecret());
        formData.add("grant_type", "client_credentials");

        String response = keycloakWebClient.post()
                .uri(keycloakProperties.getTokenUri())
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .bodyValue(formData)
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

        String response = keycloakWebClient.post()
                .uri(keycloakProperties.getAdminTokenUri())
                .contentType(MediaType.APPLICATION_FORM_URLENCODED)
                .bodyValue(formData)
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

    String createKeycloakUser(InscriptionRequest request, String adminToken) {
        String fullName = normalize(request.getNomComplet());
        String email = normalizeEmail(request.getEmail());

        Map<String, Object> userPayload = new LinkedHashMap<>();
        userPayload.put("email", email);
        userPayload.put("username", email);
        userPayload.put("firstName", extractFirstName(fullName));
        userPayload.put("lastName", extractLastName(fullName));
        userPayload.put("enabled", true);
        userPayload.put("emailVerified", true);
        userPayload.put("credentials", List.of(Map.of(
                "type", "password",
                "value", request.getMotDePasse(),
                "temporary", false
        )));

        try {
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
            return location.substring(location.lastIndexOf('/') + 1);
        } catch (WebClientResponseException.Conflict ex) {
            // User already exists in Keycloak - find and return existing user ID
            log.info("Utilisateur existe deja dans Keycloak, recherche par email: {}", email);
            return findKeycloakUserByEmail(email, adminToken);
        }
    }

    private String resolveKeycloakRoleName(TypeCompte typeCompte) {
        return typeCompte == TypeCompte.ORGANIZATION ? "ORG_SUPER_ADMIN" : "INDIVIDUAL";
    }

    void assignRealmRoleToKeycloakUser(String keycloakUserId, String roleName, String adminToken) {
        JsonNode roleRepresentation = getOrCreateRealmRole(roleName, adminToken);
        String roleId = roleRepresentation.path("id").asText();
        if (roleId.isBlank()) {
            throw new RuntimeException("Role Keycloak sans id: " + roleName);
        }

        List<Map<String, Object>> payload = List.of(Map.of(
                "id", roleId,
                "name", roleName,
                "composite", roleRepresentation.path("composite").asBoolean(false),
                "clientRole", roleRepresentation.path("clientRole").asBoolean(false),
                "containerId", keycloakProperties.getRealm()
        ));

        try {
            keycloakWebClient.post()
                    .uri(
                            "/admin/realms/{realm}/users/{userId}/role-mappings/realm",
                            keycloakProperties.getRealm(),
                            keycloakUserId
                    )
                    .header("Authorization", "Bearer " + adminToken)
                    .contentType(MediaType.APPLICATION_JSON)
                    .bodyValue(payload)
                    .retrieve()
                    .toBodilessEntity()
                    .block(Duration.ofSeconds(10));
            log.info("Role Keycloak {} attribue a l'utilisateur {}", roleName, keycloakUserId);
        } catch (WebClientResponseException ex) {
            log.error(
                    "Echec attribution role Keycloak {} a user {}: status={}, body={}",
                    roleName,
                    keycloakUserId,
                    ex.getStatusCode(),
                    ex.getResponseBodyAsString()
            );
            throw ex;
        }
    }

    private JsonNode getOrCreateRealmRole(String roleName, String adminToken) {
        try {
            JsonNode existingRole = keycloakWebClient.get()
                    .uri("/admin/realms/{realm}/roles/{roleName}", keycloakProperties.getRealm(), roleName)
                    .header("Authorization", "Bearer " + adminToken)
                    .retrieve()
                    .bodyToMono(JsonNode.class)
                    .block(Duration.ofSeconds(10));
            if (existingRole != null && !existingRole.isMissingNode()) {
                return existingRole;
            }
        } catch (WebClientResponseException ex) {
            if (ex.getStatusCode() != HttpStatus.NOT_FOUND) {
                throw ex;
            }
            log.warn("Role Keycloak {} introuvable, creation en cours", roleName);
        }

        Map<String, Object> rolePayload = new LinkedHashMap<>();
        rolePayload.put("name", roleName);
        rolePayload.put("description", "Role applicatif " + roleName);

        try {
            keycloakWebClient.post()
                    .uri("/admin/realms/{realm}/roles", keycloakProperties.getRealm())
                    .header("Authorization", "Bearer " + adminToken)
                    .contentType(MediaType.APPLICATION_JSON)
                    .bodyValue(rolePayload)
                    .retrieve()
                    .toBodilessEntity()
                    .block(Duration.ofSeconds(10));
            log.info("Role Keycloak {} cree", roleName);
        } catch (WebClientResponseException ex) {
            // En cas de course, role deja cree par un autre thread/process.
            if (ex.getStatusCode() != HttpStatus.CONFLICT) {
                log.error(
                        "Echec creation role Keycloak {}: status={}, body={}",
                        roleName,
                        ex.getStatusCode(),
                        ex.getResponseBodyAsString()
                );
                throw ex;
            }
        }

        JsonNode role = keycloakWebClient.get()
                .uri("/admin/realms/{realm}/roles/{roleName}", keycloakProperties.getRealm(), roleName)
                .header("Authorization", "Bearer " + adminToken)
                .retrieve()
                .bodyToMono(JsonNode.class)
                .block(Duration.ofSeconds(10));

        if (role == null || role.path("id").asText().isBlank()) {
            throw new RuntimeException("Impossible de recuperer le role Keycloak " + roleName);
        }
        return role;
    }

    @Transactional
    public void finaliserCompte(
            String keycloakId,
            String emailFromToken,
            String nameFromToken,
            TypeCompte typeCompteFromToken,
            FinalisationRequest request) {
        Utilisateur utilisateur = utilisateurRepository.findByKeycloakId(keycloakId)
                .or(() -> {
                    if (emailFromToken == null || emailFromToken.isBlank()) {
                        return Optional.empty();
                    }
                    return utilisateurRepository.findByEmail(normalizeEmail(emailFromToken));
                })
                .orElseGet(() -> {
                    if (emailFromToken == null || emailFromToken.isBlank()) {
                        throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Email manquant dans le token");
                    }
                    Utilisateur created = new Utilisateur();
                    created.setKeycloakId(keycloakId);
                    created.setEmail(normalizeEmail(emailFromToken));
                    String nom = nameFromToken != null && !nameFromToken.isBlank()
                            ? normalize(nameFromToken)
                            : normalizeEmail(emailFromToken);
                    created.setNomComplet(nom);
                    created.setTypeCompte(typeCompteFromToken != null ? typeCompteFromToken : TypeCompte.INDIVIDUAL);
                    return created;
                });

        if (utilisateur.getKeycloakId() == null || !utilisateur.getKeycloakId().equals(keycloakId)) {
            utilisateur.setKeycloakId(keycloakId);
        }

        utilisateur.setEncryptedKEKPassword(decodeRequired(request.getEncryptedKEKPasswordBase64(), "encryptedKEKPasswordBase64"));
        utilisateur.setEncryptedKEKRecovery(decodeRequired(request.getEncryptedKEKRecoveryBase64(), "encryptedKEKRecoveryBase64"));
        utilisateur.setEncryptedPrivateKey(decodeRequired(request.getEncryptedPrivateKeyBase64(), "encryptedPrivateKeyBase64"));
        utilisateur.setPublicKey(decodeRequired(request.getPublicKeyBase64(), "publicKeyBase64"));
        utilisateur.setEncryptedPrivateEncryptionKey(decodeRequired(
                request.getEncryptedPrivateEncryptionKeyBase64(),
                "encryptedPrivateEncryptionKeyBase64"
        ));
        utilisateur.setPublicEncryptionKey(decodeRequired(request.getPublicEncryptionKeyBase64(), "publicEncryptionKeyBase64"));
        Utilisateur savedUtilisateur = utilisateurRepository.save(utilisateur);

        if (TypeCompte.INDIVIDUAL.equals(savedUtilisateur.getTypeCompte())
                && utilisateurRoleOrgRepository.findByUtilisateur_Id(savedUtilisateur.getId()).isEmpty()) {
            Role role = resolveDefaultRole(TypeCompte.INDIVIDUAL);
            UtilisateurRoleOrganisation uro = new UtilisateurRoleOrganisation();
            uro.setUtilisateur(savedUtilisateur);
            uro.setOrganisation(null);
            uro.setRole(role);
            uro.setAssignedBy(savedUtilisateur.getId());
            utilisateurRoleOrgRepository.save(uro);
        }

        KeyDerivation keyDerivation = keyDerivationRepository.findByUtilisateurId(savedUtilisateur.getId())
                .orElseGet(() -> {
                    KeyDerivation kd = new KeyDerivation();
                    kd.setUtilisateur(savedUtilisateur);
                    return kd;
                });
        keyDerivation.setSalt(decodeRequired(request.getSaltUserBase64(), "saltUserBase64"));
        keyDerivationRepository.save(keyDerivation);

        journalService.logAction(savedUtilisateur.getId(), "FINALIZE_ACCOUNT", "Finalisation de la sécurité du compte", null, "SUCCESS", null, null);
    }

    public Utilisateur getUtilisateurByKeycloakId(String keycloakId) {
        return utilisateurRepository.findByKeycloakId(keycloakId)
                .orElseThrow(() -> new RuntimeException("Utilisateur non trouve"));
    }

    @Transactional
    public MeResponse getMe(String keycloakId, String emailFromToken) {
        Utilisateur utilisateur = utilisateurRepository.findByKeycloakId(keycloakId)
                .or(() -> relinkByEmailIfPossible(keycloakId, emailFromToken))
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND,
                        "Aucun coffre pour ce compte : terminez l inscription dans l application ou creez votre espace."));

        byte[] encryptedKEKPassword = normalizeFixedLength(utilisateur.getEncryptedKEKPassword(), 60);
        byte[] encryptedKEKRecovery = normalizeFixedLength(utilisateur.getEncryptedKEKRecovery(), 60);
        byte[] encryptedPrivateKey = normalizeFixedLength(utilisateur.getEncryptedPrivateKey(), 60);
        byte[] publicKey = normalizeFixedLength(utilisateur.getPublicKey(), 32);
        byte[] encryptedPrivateEncryptionKey = normalizeFixedLength(utilisateur.getEncryptedPrivateEncryptionKey(), 60);
        byte[] publicEncryptionKey = normalizeFixedLength(utilisateur.getPublicEncryptionKey(), 32);

        boolean keysFinalized = publicEncryptionKey.length == 32 && !isAllZeroPrefix(publicEncryptionKey, 32);

        KeyDerivation keyDerivation = keyDerivationRepository.findByUtilisateurId(utilisateur.getId()).orElse(null);

        List<UtilisateurRoleOrganisation> roles = utilisateurRoleOrgRepository.findByUtilisateur_Id(utilisateur.getId());
        if (TypeCompte.INDIVIDUAL.equals(utilisateur.getTypeCompte())
                && roles.stream().anyMatch(uro -> uro.getRole() != null
                && uro.getRole().getNom() != null
                && uro.getRole().getNom().startsWith("ORG_"))) {
            utilisateur.setTypeCompte(TypeCompte.ORGANIZATION);
            utilisateur = utilisateurRepository.save(utilisateur);
        }
        List<OrganisationDto> organisations = roles.stream()
                .filter(uro -> uro.getOrganisation() != null)
                .map(uro -> new OrganisationDto(
                        uro.getOrganisation().getId(),
                        uro.getOrganisation().getNom(),
                        uro.getRole().getNom()
                ))
                .toList();

        SecurityPrefsDto securityPrefs = userSecurityService.toDto(
                userSecurityService.getOrCreateForUser(utilisateur.getId())
        );

        return new MeResponse(
                utilisateur.getId(),
                utilisateur.getEmail(),
                utilisateur.getNomComplet(),
                utilisateur.getTypeCompte(),
                utilisateur.getAvatarBase64(),
                securityPrefs,
                keyDerivation != null ? b64(keyDerivation.getSalt()) : "AAA=",
                keyDerivation != null ? keyDerivation.getIterations() : 100000,
                b64(encryptedKEKPassword),
                b64(encryptedKEKRecovery),
                b64(encryptedPrivateKey),
                b64(publicKey),
                b64(encryptedPrivateEncryptionKey),
                b64(publicEncryptionKey),
                organisations,
                keysFinalized  // Indique si le compte est finalise avec ses cles
        );
    }

    private byte[] normalizeFixedLength(byte[] value, int expectedLength) {
        if (value == null) {
            return new byte[0];
        }
        if (value.length == expectedLength) {
            return value;
        }
        if (value.length < expectedLength) {
            return value;
        }
        if (isAllZeroPrefix(value, expectedLength)) {
            return new byte[0];
        }
        return Arrays.copyOf(value, expectedLength);
    }

    private boolean isAllZeroPrefix(byte[] value, int count) {
        int max = Math.min(value.length, count);
        for (int i = 0; i < max; i++) {
            if (value[i] != 0) {
                return false;
            }
        }
        return true;
    }

    private Optional<Utilisateur> relinkByEmailIfPossible(String keycloakId, String emailFromToken) {
        if (emailFromToken == null || emailFromToken.isBlank()) {
            return Optional.empty();
        }

        String email = normalizeEmail(emailFromToken);
        return utilisateurRepository.findByEmail(email).map(utilisateur -> {
            String previous = utilisateur.getKeycloakId();
            if (previous == null || !previous.equals(keycloakId)) {
                log.warn(
                        "Rattachement automatique du coffre {} a un nouveau keycloakId (ancien={}, nouveau={})",
                        utilisateur.getId(),
                        previous,
                        keycloakId
                );
                utilisateur.setKeycloakId(keycloakId);
                return utilisateurRepository.save(utilisateur);
            }
            return utilisateur;
        });
    }

    public record MeResponse(
            UUID id,
            String email,
            String nomComplet,
            TypeCompte typeCompte,
            String avatarBase64,
            SecurityPrefsDto securityPrefs,
            String saltUserBase64,
            int iterations,
            String encryptedKEKPasswordBase64,
            String encryptedKEKRecoveryBase64,
            String encryptedPrivateKeyBase64,
            String publicKeyBase64,
            String encryptedPrivateEncryptionKeyBase64,
            String publicEncryptionKeyBase64,
            List<OrganisationDto> organisations,
            boolean keysFinalized  // Vrai si les cles de chiffrement sont finalisees
    ) {
    }

    public record OrganisationDto(UUID id, String nom, String role) {
    }

    private void validateRegistrationRequest(InscriptionRequest request, String normalizedEmail) {
        PasswordPolicy.requireStrong(request.getMotDePasse());

        if (utilisateurRepository.findByEmail(normalizedEmail).isPresent()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email deja utilise");
        }

        if (TypeCompte.ORGANIZATION.equals(request.getTypeCompte())) {
            if (isBlank(request.getNomOrganisation())) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Le nom de l'organisation est obligatoire");
            }
            if (isBlank(request.getSecteur())) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Le secteur de l'organisation est obligatoire");
            }
            if (isBlank(request.getAdresse())) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "L'adresse de l'organisation est obligatoire");
            }
            if (isBlank(request.getNinea())) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Le NINEA de l'organisation est obligatoire");
            }
            String ninea = request.getNinea().trim();
            if (!ninea.matches("\\d{7}")) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Le NINEA doit contenir exactement 7 chiffres");
            }
            if (organisationRepository.findByNinea(ninea).isPresent()) {
                throw new ResponseStatusException(HttpStatus.CONFLICT, "Une organisation avec ce NINEA existe deja");
            }
        }
    }

    private Role resolveDefaultRole(TypeCompte typeCompte) {
        if (typeCompte == TypeCompte.ORGANIZATION) {
            return roleRepository.findByNom("ORG_SUPER_ADMIN")
                    .orElseThrow(() -> new RuntimeException("Role ORG_SUPER_ADMIN non trouve"));
        }

        return roleRepository.findByNom("INDIVIDUAL")
                .orElseThrow(() -> new RuntimeException("Role INDIVIDUAL non trouve"));
    }

    private ResponseStatusException mapKeycloakException(WebClientResponseException ex) {
        if (ex.getStatusCode() == HttpStatus.CONFLICT) {
            return new ResponseStatusException(HttpStatus.CONFLICT, "Email deja utilise", ex);
        }
        if (ex.getStatusCode() == HttpStatus.FORBIDDEN) {
            return new ResponseStatusException(
                    HttpStatus.BAD_GATEWAY,
                    "Keycloak: droits insuffisants pour creer l'utilisateur",
                    ex
            );
        }
        if (ex.getStatusCode() == HttpStatus.UNAUTHORIZED) {
            return new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Keycloak: token admin invalide", ex);
        }
        return new ResponseStatusException(HttpStatus.BAD_GATEWAY, "Erreur Keycloak", ex);
    }

    private String findKeycloakUserByEmail(String email, String adminToken) {
        try {
            String searchUrl = String.format("/admin/realms/%s/users?email=%s", 
                    keycloakProperties.getRealm(), 
                    java.net.URLEncoder.encode(email, java.nio.charset.StandardCharsets.UTF_8));
            
            JsonNode users = keycloakWebClient.get()
                    .uri(searchUrl)
                    .header("Authorization", "Bearer " + adminToken)
                    .retrieve()
                    .bodyToMono(JsonNode.class)
                    .block(Duration.ofSeconds(10));

            if (users != null && users.isArray() && users.size() > 0) {
                return users.get(0).get("id").asText();
            }
        } catch (Exception ex) {
            log.error("Erreur lors de la recherche de l'utilisateur Keycloak: {}", ex.getMessage());
        }
        return null;
    }

    private void rollbackKeycloakUser(String adminToken, String keycloakId) {
        if (adminToken == null || keycloakId == null) {
            return;
        }

        try {
            keycloakWebClient.delete()
                    .uri("/admin/realms/{realm}/users/{id}", keycloakProperties.getRealm(), keycloakId)
                    .header("Authorization", "Bearer " + adminToken)
                    .retrieve()
                    .toBodilessEntity()
                    .block(Duration.ofSeconds(10));
        } catch (Exception ignored) {
        }
    }

    private byte[] decodeRequired(String value, String fieldName) {
        try {
            return BASE64_DECODER.decode(value);
        } catch (IllegalArgumentException ex) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Champ base64 invalide: " + fieldName, ex);
        }
    }

    private byte[] decodeOptionalOrEmpty(String value, String fieldName) {
        if (value == null || value.isBlank()) {
            return new byte[0];
        }
        return decodeRequired(value, fieldName);
    }

    private String b64(byte[] data) {
        return data != null ? Base64.getEncoder().encodeToString(data) : null;
    }

    private String normalizeEmail(String value) {
        return normalize(value).toLowerCase();
    }

    private String normalize(String value) {
        return value == null ? "" : value.trim().replaceAll("\\s+", " ");
    }

    private String normalizeNullable(String value) {
        String normalized = normalize(value);
        return normalized.isBlank() ? null : normalized;
    }

    private boolean isBlank(String value) {
        return value == null || value.trim().isEmpty();
    }

    private String extractFirstName(String fullName) {
        String[] parts = normalize(fullName).split(" ", 2);
        return parts[0];
    }

    private String extractLastName(String fullName) {
        String[] parts = normalize(fullName).split(" ", 2);
        return parts.length > 1 ? parts[1] : parts[0];
    }

    /**
     * Aligne le role realm Keycloak (INDIVIDUAL ou un role ORG_*) sur l'appartenance org en base.
     */
    @Transactional(readOnly = true)
    public void syncKeycloakRealmRoleForUtilisateur(UUID utilisateurId) {
        Utilisateur u = utilisateurRepository.findById(utilisateurId)
                .orElseThrow(() -> new RuntimeException("Utilisateur introuvable"));
        String keycloakId = u.getKeycloakId();
        if (keycloakId == null || keycloakId.isBlank()) {
            log.warn("Utilisateur {} sans keycloakId, synchronisation role ignoree", utilisateurId);
            return;
        }
        String adminToken = getAdminAccessToken();
        removeRealmRolesMatching(
                keycloakId,
                adminToken,
                name -> name.startsWith("ORG_") || "INDIVIDUAL".equals(name)
        );
        List<UtilisateurRoleOrganisation> uros = utilisateurRoleOrgRepository.findByUtilisateur_Id(utilisateurId);
        if (uros.isEmpty()) {
            assignRealmRoleToKeycloakUser(keycloakId, "INDIVIDUAL", adminToken);
            return;
        }
        String best = pickHighestOrgRoleName(uros);
        assignRealmRoleToKeycloakUser(keycloakId, best, adminToken);
    }

    private void removeRealmRolesMatching(String keycloakUserId, String adminToken, Predicate<String> shouldRemove) {
        JsonNode mappings;
        try {
            mappings = keycloakWebClient.get()
                    .uri(
                            "/admin/realms/{realm}/users/{userId}/role-mappings/realm",
                            keycloakProperties.getRealm(),
                            keycloakUserId
                    )
                    .header("Authorization", "Bearer " + adminToken)
                    .retrieve()
                    .bodyToMono(JsonNode.class)
                    .block(Duration.ofSeconds(15));
        } catch (WebClientResponseException ex) {
            log.warn("Keycloak: impossible de lire les roles realm user {}: {}", keycloakUserId, ex.getStatusCode());
            return;
        }
        if (mappings == null || !mappings.isArray()) {
            return;
        }
        List<Map<String, Object>> toRemove = new ArrayList<>();
        for (JsonNode r : mappings) {
            String name = r.path("name").asText("");
            if (!shouldRemove.test(name)) {
                continue;
            }
            Map<String, Object> rep = new LinkedHashMap<>();
            rep.put("id", r.path("id").asText());
            rep.put("name", name);
            rep.put("composite", r.path("composite").asBoolean(false));
            rep.put("clientRole", r.path("clientRole").asBoolean(false));
            rep.put("containerId", r.path("containerId").asText(keycloakProperties.getRealm()));
            toRemove.add(rep);
        }
        if (toRemove.isEmpty()) {
            return;
        }
        try {
            keycloakWebClient.method(HttpMethod.DELETE)
                    .uri(
                            "/admin/realms/{realm}/users/{userId}/role-mappings/realm",
                            keycloakProperties.getRealm(),
                            keycloakUserId
                    )
                    .header("Authorization", "Bearer " + adminToken)
                    .contentType(MediaType.APPLICATION_JSON)
                    .bodyValue(toRemove)
                    .retrieve()
                    .toBodilessEntity()
                    .block(Duration.ofSeconds(15));
        } catch (WebClientResponseException ex) {
            log.warn("Keycloak: suppression roles realm echouee pour {}: {}", keycloakUserId, ex.getStatusCode());
        }
    }

    private static String pickHighestOrgRoleName(List<UtilisateurRoleOrganisation> uros) {
        String bestName = "ORG_CONSULTANT";
        int bestRank = -1;
        for (UtilisateurRoleOrganisation uro : uros) {
            String n = uro.getRole().getNom();
            int r = rankOrgRole(n);
            if (r > bestRank) {
                bestRank = r;
                bestName = n;
            }
        }
        return bestName;
    }

    private static int rankOrgRole(String n) {
        if ("ORG_SUPER_ADMIN".equals(n)) {
            return 4;
        }
        if ("ORG_ADMIN".equals(n)) {
            return 3;
        }
        if ("ORG_MANAGER".equals(n)) {
            return 2;
        }
        if ("ORG_CONSULTANT".equals(n)) {
            return 1;
        }
        return 0;
    }
}
