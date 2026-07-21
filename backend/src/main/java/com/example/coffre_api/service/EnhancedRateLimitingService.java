package com.example.coffre_api.service;

import io.github.bucket4j.Bucket;
import io.github.bucket4j.Bandwidth;
import io.github.bucket4j.Refill;
import com.github.benmanes.caffeine.cache.Caffeine;
import com.github.benmanes.caffeine.cache.Cache;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;

/**
 * Service de rate limiting avancé avec protection multi-niveaux contre les attaques par force brute.
 * Implémente une stratégie de défense en profondeur avec :
 * 1. Rate limiting par IP
 * 2. Verrouillage de compte après échecs consécutifs
 * 3. Délai exponentiel progressif
 */
@Service
@Slf4j
public class EnhancedRateLimitingService {

    // Rate limiting par IP pour les tentatives de connexion
    private final Cache<String, Bucket> loginBuckets;
    
    // Rate limiting par IP pour l'API générale
    private final Cache<String, Bucket> apiBuckets;
    
    // Suivi des échecs de connexion par compte (email)
    private final Map<String, LoginAttemptTracker> accountAttemptTracker;
    
    // Délais exponentiels par IP
    private final Map<String, ExponentialDelayTracker> exponentialDelays;

    public EnhancedRateLimitingService() {
        // Cache pour les buckets de login (expire après 1 heure d'inactivité)
        this.loginBuckets = Caffeine.newBuilder()
                .maximumSize(10_000)
                .expireAfterAccess(1, TimeUnit.HOURS)
                .build();

        // Cache pour les buckets API (expire après 1 heure d'inactivité)
        this.apiBuckets = Caffeine.newBuilder()
                .maximumSize(10_000)
                .expireAfterAccess(1, TimeUnit.HOURS)
                .build();

        // Suivi des tentatives par compte
        this.accountAttemptTracker = new ConcurrentHashMap<>();
        
        // Suivi des délais exponentiels
        this.exponentialDelays = new ConcurrentHashMap<>();
    }

    /**
     * Résout le bucket de rate limiting pour les tentatives de login par IP.
     * Limite : 5 tentatives par minute, avec refill progressif.
     */
    public Bucket resolveLoginBucket(String ip) {
        return loginBuckets.get(ip, key -> {
            Bandwidth limit = Bandwidth.classic(
                5,                    // Capacité : 5 tokens
                Refill.greedy(5, Duration.ofMinutes(1))  // Refill : 5 tokens par minute
            );
            return Bucket.builder().addLimit(limit).build();
        });
    }

    /**
     * Résout le bucket de rate limiting pour l'API générale par IP.
     * Limite : 100 requêtes par minute.
     */
    public Bucket resolveApiBucket(String identifier) {
        return apiBuckets.get(identifier, key -> {
            Bandwidth limit = Bandwidth.classic(
                100,                  // Capacité : 100 tokens
                Refill.greedy(100, Duration.ofMinutes(1))  // Refill : 100 tokens par minute
            );
            return Bucket.builder().addLimit(limit).build();
        });
    }

    /**
     * Enregistre une tentative de connexion échouée pour un compte.
     * Implémente le verrouillage de compte après 5 échecs consécutifs.
     * 
     * @param email L'email du compte
     * @return LoginAttemptStatus contenant les informations sur la tentative
     */
    public synchronized LoginAttemptStatus recordFailedAttempt(String email) {
        LoginAttemptTracker tracker = accountAttemptTracker.computeIfAbsent(email, 
            k -> new LoginAttemptTracker());
        
        tracker.incrementFailures();
        tracker.setLastAttemptTime(LocalDateTime.now());
        
        int failures = tracker.getConsecutiveFailures();
        
        log.warn("Échec de connexion pour {}: {} tentative(s) consécutive(s)", email, failures);
        
        // Verrouillage après 5 échecs consécutifs
        if (failures >= 5) {
            tracker.lockAccount(LocalDateTime.now().plusMinutes(15));
            log.error("Compte {} verrouillé après 5 échecs consécutifs", email);
            
            return LoginAttemptStatus.builder()
                .allowed(false)
                .consecutiveFailures(failures)
                .accountLocked(true)
                .lockDurationMinutes(15)
                .message("Compte temporairement verrouillé. Réessayez dans 15 minutes.")
                .build();
        }
        
        // Calcul du délai exponentiel
        long delaySeconds = (long) Math.pow(2, failures - 1);
        
        return LoginAttemptStatus.builder()
            .allowed(false)
            .consecutiveFailures(failures)
            .accountLocked(false)
            .delaySeconds(delaySeconds)
            .message("Identifiants incorrects. Tentative " + failures + "/5 avant verrouillage.")
            .build();
    }

    /**
     * Réinitialise le compteur d'échecs après une connexion réussie.
     */
    public synchronized void resetFailedAttempts(String email) {
        accountAttemptTracker.remove(email);
        log.info("Compteur d'échecs réinitialisé pour {}", email);
    }

    /**
     * Vérifie si un compte est actuellement verrouillé.
     */
    public synchronized boolean isAccountLocked(String email) {
        LoginAttemptTracker tracker = accountAttemptTracker.get(email);
        if (tracker == null) {
            return false;
        }
        
        if (!tracker.isLocked()) {
            return false;
        }
        
        // Vérifier si le verrouillage a expiré
        if (LocalDateTime.now().isAfter(tracker.getLockUntil())) {
            tracker.unlockAccount();
            tracker.resetFailures();
            log.info("Verrouillage du compte {} expiré, compte débloqué", email);
            return false;
        }
        
        return true;
    }

    /**
     * Obtient le délai exponentiel à appliquer pour une IP.
     * Le délai double après chaque échec consécutif.
     */
    public long getExponentialDelay(String ip) {
        ExponentialDelayTracker tracker = exponentialDelays.computeIfAbsent(ip, 
            k -> new ExponentialDelayTracker());
        
        tracker.incrementAttempts();
        long delaySeconds = tracker.getCurrentDelay();
        
        log.debug("Délai exponentiel pour {}: {} secondes", ip, delaySeconds);
        
        return delaySeconds;
    }

    /**
     * Réinitialise le délai exponentiel après une connexion réussie.
     */
    public void resetExponentialDelay(String ip) {
        exponentialDelays.remove(ip);
    }

    /**
     * Nettoie les trackers expirés (appelé périodiquement).
     */
    public void cleanupExpiredTrackers() {
        LocalDateTime now = LocalDateTime.now();
        
        accountAttemptTracker.entrySet().removeIf(entry -> {
            LoginAttemptTracker tracker = entry.getValue();
            // Supprimer si dernière tentative > 1 heure
            return tracker.getLastAttemptTime().plusHours(1).isBefore(now);
        });
        
        exponentialDelays.entrySet().removeIf(entry -> {
            ExponentialDelayTracker tracker = entry.getValue();
            // Supprimer si dernière tentative > 30 minutes
            return tracker.getLastAttemptTime().plusMinutes(30).isBefore(now);
        });
        
        log.debug("Nettoyage des trackers expirés effectué");
    }

    // ============ CLASSES INTERNES ============

    /**
     * Statut retourné après une tentative de connexion.
     */
    public static class LoginAttemptStatus {
        private final boolean allowed;
        private final int consecutiveFailures;
        private final boolean accountLocked;
        private final int lockDurationMinutes;
        private final long delaySeconds;
        private final String message;

        public static Builder builder() {
            return new Builder();
        }

        public static class Builder {
            private boolean allowed;
            private int consecutiveFailures;
            private boolean accountLocked;
            private int lockDurationMinutes;
            private long delaySeconds;
            private String message;

            public Builder allowed(boolean allowed) { this.allowed = allowed; return this; }
            public Builder consecutiveFailures(int failures) { this.consecutiveFailures = failures; return this; }
            public Builder accountLocked(boolean locked) { this.accountLocked = locked; return this; }
            public Builder lockDurationMinutes(int minutes) { this.lockDurationMinutes = minutes; return this; }
            public Builder delaySeconds(long seconds) { this.delaySeconds = seconds; return this; }
            public Builder message(String message) { this.message = message; return this; }

            public LoginAttemptStatus build() {
                return new LoginAttemptStatus(allowed, consecutiveFailures, accountLocked, 
                    lockDurationMinutes, delaySeconds, message);
            }
        }

        private LoginAttemptStatus(boolean allowed, int consecutiveFailures, boolean accountLocked,
                                   int lockDurationMinutes, long delaySeconds, String message) {
            this.allowed = allowed;
            this.consecutiveFailures = consecutiveFailures;
            this.accountLocked = accountLocked;
            this.lockDurationMinutes = lockDurationMinutes;
            this.delaySeconds = delaySeconds;
            this.message = message;
        }

        public boolean isAllowed() { return allowed; }
        public int getConsecutiveFailures() { return consecutiveFailures; }
        public boolean isAccountLocked() { return accountLocked; }
        public int getLockDurationMinutes() { return lockDurationMinutes; }
        public long getDelaySeconds() { return delaySeconds; }
        public String getMessage() { return message; }
    }

    /**
     * Suit les tentatives de connexion pour un compte spécifique.
     */
    private static class LoginAttemptTracker {
        private int consecutiveFailures = 0;
        private LocalDateTime lastAttemptTime;
        private boolean locked = false;
        private LocalDateTime lockUntil;

        public void incrementFailures() {
            this.consecutiveFailures++;
            this.lastAttemptTime = LocalDateTime.now();
        }

        public void setLastAttemptTime(LocalDateTime time) {
            this.lastAttemptTime = time;
        }

        public void resetFailures() {
            this.consecutiveFailures = 0;
            this.locked = false;
            this.lockUntil = null;
        }

        public void lockAccount(LocalDateTime until) {
            this.locked = true;
            this.lockUntil = until;
        }

        public void unlockAccount() {
            this.locked = false;
            this.lockUntil = null;
        }

        public int getConsecutiveFailures() { return consecutiveFailures; }
        public LocalDateTime getLastAttemptTime() { return lastAttemptTime; }
        public boolean isLocked() { return locked; }
        public LocalDateTime getLockUntil() { return lockUntil; }
    }

    /**
     * Gère les délais exponentiels par adresse IP.
     */
    private static class ExponentialDelayTracker {
        private int attempts = 0;
        private LocalDateTime lastAttemptTime;

        public void incrementAttempts() {
            this.attempts++;
            this.lastAttemptTime = LocalDateTime.now();
        }

        public long getCurrentDelay() {
            if (attempts <= 1) return 0;
            // Délai exponentiel : 2^(n-1) secondes, max 60 secondes
            return Math.min((long) Math.pow(2, attempts - 1), 60);
        }

        public LocalDateTime getLastAttemptTime() { return lastAttemptTime; }
    }
}
