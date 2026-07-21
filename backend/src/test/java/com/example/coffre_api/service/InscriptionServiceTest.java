package com.example.coffre_api.service;

import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.dto.InscriptionRequest;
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
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.web.reactive.function.client.WebClient;

import java.util.Base64;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class InscriptionServiceTest {

    @Mock
    private UtilisateurRepository utilisateurRepository;
    @Mock
    private KeyDerivationRepository keyDerivationRepository;
    @Mock
    private OrganisationRepository organisationRepository;
    @Mock
    private RoleRepository roleRepository;
    @Mock
    private UtilisateurRoleOrganisationRepository utilisateurRoleOrgRepository;
    @Mock
    private WebClient keycloakWebClient;
    @Mock
    private JournalService journalService;
    @Mock
    private KeycloakProperties keycloakProperties;
    @Mock
    private UserSecurityService userSecurityService;

    @InjectMocks
    private InscriptionService inscriptionService;

    @Test
    void inscrire_individual_persistsDecodedCryptoFields_andAssignsRole() {
        InscriptionRequest request = new InscriptionRequest();
        request.setEmail("a@b.com");
        request.setMotDePasse("V3ryStrong!Key");
        request.setNomComplet("Alice");
        request.setTypeCompte(TypeCompte.INDIVIDUAL);

        byte[] salt = new byte[] { 1, 2, 3 };
        byte[] encryptedKekPwd = new byte[] { 4, 5, 6 };
        byte[] encryptedKekRecovery = new byte[] { 7, 8, 9 };
        byte[] encryptedPrivateKey = new byte[] { 10, 11, 12 };
        byte[] publicKey = new byte[] { 13, 14, 15 };
        byte[] encryptedPrivateEncKey = new byte[] { 16, 17, 18 };
        byte[] publicEncKey = new byte[] { 19, 20, 21 };

        request.setSaltUserBase64(Base64.getEncoder().encodeToString(salt));
        request.setEncryptedKEKPasswordBase64(Base64.getEncoder().encodeToString(encryptedKekPwd));
        request.setEncryptedKEKRecoveryBase64(Base64.getEncoder().encodeToString(encryptedKekRecovery));
        request.setEncryptedPrivateKeyBase64(Base64.getEncoder().encodeToString(encryptedPrivateKey));
        request.setPublicKeyBase64(Base64.getEncoder().encodeToString(publicKey));
        request.setEncryptedPrivateEncryptionKeyBase64(Base64.getEncoder().encodeToString(encryptedPrivateEncKey));
        request.setPublicEncryptionKeyBase64(Base64.getEncoder().encodeToString(publicEncKey));

        Role role = new Role();
        role.setNom("INDIVIDUAL");
        when(roleRepository.findByNom("INDIVIDUAL")).thenReturn(Optional.of(role));

        when(utilisateurRepository.save(any(Utilisateur.class))).thenAnswer(inv -> {
            Utilisateur u = inv.getArgument(0);
            u.setId(UUID.randomUUID());
            return u;
        });
        when(utilisateurRoleOrgRepository.save(any(UtilisateurRoleOrganisation.class))).thenAnswer(inv -> inv.getArgument(0));

        InscriptionService spy = org.mockito.Mockito.spy(inscriptionService);
        org.mockito.Mockito.doReturn("admin-token").when(spy).getAdminAccessToken();
        org.mockito.Mockito.doReturn("kc-id").when(spy).createKeycloakUser(any(InscriptionRequest.class), anyString());
        org.mockito.Mockito.doNothing().when(spy).assignRealmRoleToKeycloakUser(anyString(), anyString(), anyString());

        spy.inscrire(request);

        ArgumentCaptor<Utilisateur> utilisateurCaptor = ArgumentCaptor.forClass(Utilisateur.class);
        verify(utilisateurRepository).save(utilisateurCaptor.capture());
        Utilisateur saved = utilisateurCaptor.getValue();

        assertEquals("kc-id", saved.getKeycloakId());
        assertEquals("a@b.com", saved.getEmail());
        assertEquals(TypeCompte.INDIVIDUAL, saved.getTypeCompte());
        assertArrayEquals(encryptedKekPwd, saved.getEncryptedKEKPassword());
        assertArrayEquals(encryptedKekRecovery, saved.getEncryptedKEKRecovery());
        assertArrayEquals(encryptedPrivateKey, saved.getEncryptedPrivateKey());
        assertArrayEquals(publicKey, saved.getPublicKey());
        assertArrayEquals(encryptedPrivateEncKey, saved.getEncryptedPrivateEncryptionKey());
        assertArrayEquals(publicEncKey, saved.getPublicEncryptionKey());

        verify(utilisateurRoleOrgRepository).save(any(UtilisateurRoleOrganisation.class));
        verify(journalService).logAction(any(UUID.class), anyString(), anyString(), any(), anyString(), any(), any());
    }

    @Test
    void inscrire_organization_createsOrganisation_andAssignsOrgAdminRole() {
        InscriptionRequest request = new InscriptionRequest();
        request.setEmail("org@b.com");
        request.setMotDePasse("V3ryStrong!Key");
        request.setNomComplet("Admin Org");
        request.setTypeCompte(TypeCompte.ORGANIZATION);
        request.setNomOrganisation("OrgName");
        request.setSecteur("Finance");
        request.setAdresse("Dakar");
        request.setNinea("1234567");

        request.setSaltUserBase64(Base64.getEncoder().encodeToString(new byte[] { 1 }));
        request.setEncryptedKEKPasswordBase64(Base64.getEncoder().encodeToString(new byte[] { 2 }));
        request.setEncryptedKEKRecoveryBase64(Base64.getEncoder().encodeToString(new byte[] { 3 }));
        request.setEncryptedPrivateKeyBase64(Base64.getEncoder().encodeToString(new byte[] { 4 }));
        request.setPublicKeyBase64(Base64.getEncoder().encodeToString(new byte[] { 5 }));
        request.setEncryptedPrivateEncryptionKeyBase64(Base64.getEncoder().encodeToString(new byte[] { 6 }));
        request.setPublicEncryptionKeyBase64(Base64.getEncoder().encodeToString(new byte[] { 7 }));

        Role role = new Role();
        role.setNom("ORG_SUPER_ADMIN");
        when(roleRepository.findByNom("ORG_SUPER_ADMIN")).thenReturn(Optional.of(role));

        when(organisationRepository.save(any(Organisation.class))).thenAnswer(inv -> {
            Organisation o = inv.getArgument(0);
            o.setId(UUID.randomUUID());
            return o;
        });
        when(utilisateurRepository.save(any(Utilisateur.class))).thenAnswer(inv -> {
            Utilisateur u = inv.getArgument(0);
            u.setId(UUID.randomUUID());
            return u;
        });
        when(utilisateurRoleOrgRepository.save(any(UtilisateurRoleOrganisation.class))).thenAnswer(inv -> inv.getArgument(0));

        InscriptionService spy = org.mockito.Mockito.spy(inscriptionService);
        org.mockito.Mockito.doReturn("admin-token").when(spy).getAdminAccessToken();
        org.mockito.Mockito.doReturn("kc-id").when(spy).createKeycloakUser(any(InscriptionRequest.class), anyString());
        org.mockito.Mockito.doReturn("group-id").when(spy).createKeycloakGroup(anyString(), anyString());
        org.mockito.Mockito.doNothing().when(spy).assignRealmRoleToKeycloakUser(anyString(), anyString(), anyString());

        spy.inscrire(request);

        ArgumentCaptor<Organisation> orgCaptor = ArgumentCaptor.forClass(Organisation.class);
        verify(organisationRepository).save(orgCaptor.capture());
        assertEquals("OrgName", orgCaptor.getValue().getNom());
        assertEquals("Finance", orgCaptor.getValue().getSecteur());
        assertEquals("Dakar", orgCaptor.getValue().getAdresse());
        assertEquals("1234567", orgCaptor.getValue().getNinea());
        assertEquals("group-id", orgCaptor.getValue().getKeycloakGroupId());
    }
}
