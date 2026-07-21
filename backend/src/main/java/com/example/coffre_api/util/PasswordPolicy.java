package com.example.coffre_api.util;

import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

public final class PasswordPolicy {

    private PasswordPolicy() {
    }

    public static void requireStrong(String password) {
        if (password == null || password.length() < 12) {
            throw weak("Le mot de passe doit contenir au moins 12 caracteres");
        }
        if (!password.matches(".*[a-z].*")) {
            throw weak("Le mot de passe doit contenir au moins une minuscule");
        }
        if (!password.matches(".*[A-Z].*")) {
            throw weak("Le mot de passe doit contenir au moins une majuscule");
        }
        if (!password.matches(".*\\d.*")) {
            throw weak("Le mot de passe doit contenir au moins un chiffre");
        }
        if (!password.matches(".*[^A-Za-z0-9].*")) {
            throw weak("Le mot de passe doit contenir au moins un symbole");
        }

        String lower = password.toLowerCase();
        String[] weakParts = {
                "password", "motdepasse", "azerty", "qwerty", "123456",
                "admin", "welcome", "letmein", "coffre"
        };
        for (String part : weakParts) {
            if (lower.contains(part)) {
                throw weak("Le mot de passe est trop previsible");
            }
        }
    }

    private static ResponseStatusException weak(String message) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, message);
    }
}
