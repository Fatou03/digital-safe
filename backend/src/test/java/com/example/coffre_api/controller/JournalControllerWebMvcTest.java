package com.example.coffre_api.controller;

import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.example.coffre_api.model.Journal;
import com.example.coffre_api.repository.JournalRepository;
import com.example.coffre_api.service.JournalService;
import com.example.coffre_api.service.OrganisationMemberService;
import com.example.coffre_api.service.SecurityService;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(controllers = JournalController.class)
@AutoConfigureMockMvc(addFilters = false)
class JournalControllerWebMvcTest {

    @Autowired
    private MockMvc mockMvc;

    @MockitoBean
    private JournalRepository journalRepository;

    @MockitoBean
    private SecurityService securityService;

    @MockitoBean
    private OrganisationMemberService organisationMemberService;

    @MockitoBean
    private JournalService journalService;

    @Test
    void personalJournalWithoutOrgParam() throws Exception {
        UUID userId = UUID.randomUUID();
        when(securityService.getCurrentUserId()).thenReturn(userId);

        Journal j = new Journal();
        j.setAction("UPLOAD");
        j.setStatut("SUCCESS");
        j.setUtilisateurId(userId);

        when(journalRepository.findByUtilisateurIdAndOrganisationIdIsNullOrderByTimestampDesc(userId))
                .thenReturn(List.of(j));

        mockMvc.perform(get("/api/journal"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].action").value("UPLOAD"));
    }

    @Test
    void orgJournalFullForManager() throws Exception {
        UUID userId = UUID.randomUUID();
        UUID orgId = UUID.randomUUID();
        when(securityService.getCurrentUserId()).thenReturn(userId);
        when(organisationMemberService.getRoleNomInOrganisation(orgId, userId)).thenReturn("ORG_MANAGER");

        Journal j = new Journal();
        j.setAction("DOWNLOAD");
        when(journalRepository.findByOrganisationIdOrderByTimestampDesc(orgId)).thenReturn(List.of(j));

        mockMvc.perform(get("/api/journal").param("organisationId", orgId.toString()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].action").value("DOWNLOAD"));
    }

    @Test
    void orgJournalLimitedForConsultant() throws Exception {
        UUID userId = UUID.randomUUID();
        UUID orgId = UUID.randomUUID();
        when(securityService.getCurrentUserId()).thenReturn(userId);
        when(organisationMemberService.getRoleNomInOrganisation(orgId, userId)).thenReturn("ORG_CONSULTANT");

        Journal j = new Journal();
        j.setAction("LOGIN");
        when(journalRepository.findByOrganisationIdAndUtilisateurIdOrderByTimestampDesc(eq(orgId), eq(userId)))
                .thenReturn(List.of(j));

        mockMvc.perform(get("/api/journal").param("organisationId", orgId.toString()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].action").value("LOGIN"));
    }
}
