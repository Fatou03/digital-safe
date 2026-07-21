package com.example.coffre_api.service;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
@Slf4j
public class EmailService {

    private final JavaMailSender mailSender;

    public void sendPasswordResetEmail(String toEmail, String userName, String resetLink) {
        send(
                toEmail,
                "Réinitialisation du mot de passe",
                "Bonjour " + safe(userName) + ",\n\n"
                        + "Voici votre lien de réinitialisation :\n"
                        + resetLink + "\n\n"
                        + "Si vous n'êtes pas à l'origine de cette demande, ignorez cet email."
        );
    }

    public void sendPasswordResetConfirmationEmail(String toEmail, String userName) {
        send(
                toEmail,
                "Confirmation de réinitialisation",
                "Bonjour " + safe(userName) + ",\n\n"
                        + "Votre mot de passe a été mis à jour.\n"
                        + "Si vous n'êtes pas à l'origine de cette action, contactez le support."
        );
    }

    public void sendAccountRecoveryEmail(String toEmail, String userName, String recoveryLink) {
        send(
                toEmail,
                "Récupération de compte",
                "Bonjour " + safe(userName) + ",\n\n"
                        + "Voici votre lien de récupération :\n"
                        + recoveryLink + "\n\n"
                        + "Si vous n'êtes pas à l'origine de cette demande, ignorez cet email."
        );
    }

    public void sendWelcomeEmail(String toEmail, String userName) {
        send(
                toEmail,
                "Bienvenue",
                "Bonjour " + safe(userName) + ",\n\n"
                        + "Bienvenue sur Coffre Fort Numérique."
        );
    }

    public void sendInvitationEmail(
            String toEmail,
            String userName,
            String organizationName,
            String matricule,
            String invitationLink) {
        send(
                toEmail,
                "Invitation à rejoindre " + safe(organizationName),
                "Bonjour " + safe(userName) + ",\n\n"
                        + "Vous avez été invité(e) à rejoindre l'organisation : " + safe(organizationName) + ".\n"
                        + "Pour définir votre mot de passe et accéder à l'application, utilisez ce lien :\n"
                        + invitationLink + "\n\n"
                        + "Si vous n'êtes pas concerné(e), ignorez cet email."
        );
    }

    private void send(String toEmail, String subject, String text) {
        try {
            SimpleMailMessage msg = new SimpleMailMessage();
            msg.setTo(toEmail);
            msg.setSubject(subject);
            msg.setText(text);
            mailSender.send(msg);
        } catch (Exception e) {
            log.warn("[EMAIL] Envoi impossible vers {} ({}): {}", toEmail, subject, e.getMessage());
            log.info("[EMAIL] Contenu:\n{}", text);
        }
    }

    private static String safe(String value) {
        return value == null ? "" : value;
    }
}
