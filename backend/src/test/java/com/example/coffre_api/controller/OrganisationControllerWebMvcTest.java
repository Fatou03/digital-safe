package com.example.coffre_api.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.example.coffre_api.dto.InvitationRequest;
import com.example.coffre_api.dto.UpdateMemberRoleRequest;
import com.example.coffre_api.model.Utilisateur;
import com.example.coffre_api.model.UtilisateurRoleOrganisation;
import com.example.coffre_api.repository.UtilisateurRoleOrganisationRepository;
import com.example.coffre_api.service.InvitationService;
import com.example.coffre_api.service.JournalService;
import com.example.coffre_api.service.OrganisationMemberService;
import com.example.coffre_api.service.SecurityService;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(controllers = OrganisationController.class)
@AutoConfigureMockMvc(addFilters = false)
class OrganisationControllerWebMvcTest {

    private static final ObjectMapper OBJECT_MAPPER = new ObjectMapper();

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private InvitationService invitationService;

    @MockitoBean
    private OrganisationMemberService organisationMemberService;

    @MockitoBean
    private SecurityService securityService;

    @MockitoBean
    private UtilisateurRoleOrganisationRepository utilisateurRoleOrganisationRepository;

    @MockitoBean
    private JournalService journalService;

    @Test
    void inviteReturnsCreated() throws Exception {
        UUID orgId = UUID.randomUUID();
        UUID inviteur = UUID.randomUUID();
        when(securityService.getCurrentUserId()).thenReturn(inviteur);

        InvitationRequest req = new InvitationRequest();
        req.setEmail("a@b.com");
        req.setNomComplet("Test");
        req.setRoleNom("ORG_MANAGER");

        mockMvc.perform(
                        post("/api/organisations/{organisationId}/invite", orgId)
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(OBJECT_MAPPER.writeValueAsString(req)))
                .andExpect(status().isCreated());

        verify(invitationService).inviterMembre(eq(orgId), any(InvitationRequest.class), eq(inviteur), eq(null));
    }

    @Test
    void patchMemberRoleReturns204() throws Exception {
        UUID orgId = UUID.randomUUID();
        UUID memberId = UUID.randomUUID();
        UUID actor = UUID.randomUUID();
        when(securityService.getCurrentUserId()).thenReturn(actor);

        UpdateMemberRoleRequest body = new UpdateMemberRoleRequest();
        body.setRoleNom("ORG_MANAGER");

        mockMvc.perform(
                        patch("/api/organisations/{organisationId}/members/{userId}/role", orgId, memberId)
                                .contentType(MediaType.APPLICATION_JSON)
                                .content(OBJECT_MAPPER.writeValueAsString(body)))
                .andExpect(status().isNoContent());

        verify(organisationMemberService)
                .updateMemberRole(eq(orgId), eq(memberId), any(UpdateMemberRoleRequest.class), eq(actor));
    }

    @Test
    void deleteMemberReturns204() throws Exception {
        UUID orgId = UUID.randomUUID();
        UUID memberId = UUID.randomUUID();
        UUID actor = UUID.randomUUID();
        when(securityService.getCurrentUserId()).thenReturn(actor);

        mockMvc.perform(delete("/api/organisations/{organisationId}/members/{userId}", orgId, memberId))
                .andExpect(status().isNoContent());

        verify(organisationMemberService).removeMember(eq(orgId), eq(memberId), eq(actor));
    }

    @Test
    void listMembersReturnsJson() throws Exception {
        UUID orgId = UUID.randomUUID();
        UUID current = UUID.randomUUID();
        UUID memId = UUID.randomUUID();
        when(securityService.getCurrentUserId()).thenReturn(current);
        when(organisationMemberService.canViewOrganisationMembers(orgId, current)).thenReturn(true);

        Utilisateur u = new Utilisateur();
        u.setId(memId);
        u.setEmail("m@x.com");
        u.setNomComplet("Member");

        com.example.coffre_api.model.Role role = new com.example.coffre_api.model.Role();
        role.setNom("ORG_CONSULTANT");

        UtilisateurRoleOrganisation uro = new UtilisateurRoleOrganisation();
        uro.setUtilisateur(u);
        uro.setRole(role);

        when(utilisateurRoleOrganisationRepository.findByOrganisation_Id(orgId)).thenReturn(List.of(uro));

        mockMvc.perform(get("/api/organisations/{organisationId}/members", orgId))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].email").value("m@x.com"))
                .andExpect(jsonPath("$[0].role").value("ORG_CONSULTANT"));
    }

    @Test
    void listMembersForbiddenForUnauthorizedRole() throws Exception {
        UUID orgId = UUID.randomUUID();
        UUID current = UUID.randomUUID();
        when(securityService.getCurrentUserId()).thenReturn(current);
        when(organisationMemberService.canViewOrganisationMembers(orgId, current)).thenReturn(false);

        mockMvc.perform(get("/api/organisations/{organisationId}/members", orgId))
                .andExpect(status().isForbidden());
    }
}
