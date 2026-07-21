package com.example.coffre_api.controller;

import com.example.coffre_api.dto.AvatarUpdateRequest;
import com.example.coffre_api.dto.SecurityPrefsDto;
import com.example.coffre_api.dto.UpdateSecurityRequest;
import com.example.coffre_api.service.SecurityService;
import com.example.coffre_api.service.UserSecurityService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/users/me")
@RequiredArgsConstructor
public class UserProfileController {

    private final SecurityService securityService;
    private final UserSecurityService userSecurityService;

    @PatchMapping("/security")
    public SecurityPrefsDto patchSecurity(@RequestBody UpdateSecurityRequest request) {
        return userSecurityService.updateForIndividual(securityService.getCurrentUserId(), request);
    }

    @PutMapping("/avatar")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void putAvatar(@RequestBody AvatarUpdateRequest request) {
        userSecurityService.updateAvatar(securityService.getCurrentUserId(), request.getAvatarBase64());
    }

    @DeleteMapping("/avatar")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteAvatar() {
        userSecurityService.clearAvatar(securityService.getCurrentUserId());
    }
}
