package com.example.coffre_api.config;

import com.example.coffre_api.service.RateLimitingService;
import com.example.coffre_api.util.SecurityUtils;
import io.github.bucket4j.Bucket;
import io.github.bucket4j.ConsumptionProbe;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnBean;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

@Component
@ConditionalOnBean(RateLimitingService.class)
@RequiredArgsConstructor
public class RateLimitingFilter extends OncePerRequestFilter {

    private final RateLimitingService rateLimitingService;

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain filterChain)
            throws ServletException, IOException {
        
        String path = request.getRequestURI();
        String ip = SecurityUtils.getClientIp();
        
        Bucket bucket;
        if (path.startsWith("/api/auth/login")) {
            bucket = rateLimitingService.resolveLoginBucket(ip);
        } else if (isSensitiveEndpoint(path)) {
            bucket = rateLimitingService.resolveSensitiveBucket(ip + ":" + pathGroup(path));
        } else {
            // Pour l'API générale, on limite par IP
            bucket = rateLimitingService.resolveApiBucket(ip);
        }

        ConsumptionProbe probe = bucket.tryConsumeAndReturnRemaining(1);
        if (probe.isConsumed()) {
            response.addHeader("X-Rate-Limit-Remaining", String.valueOf(probe.getRemainingTokens()));
            filterChain.doFilter(request, response);
        } else {
            long waitForRefill = probe.getNanosToWaitForRefill() / 1_000_000_000;
            response.addHeader("X-Rate-Limit-Retry-After-Seconds", String.valueOf(waitForRefill));
            response.sendError(HttpStatus.TOO_MANY_REQUESTS.value(), "Trop de requêtes. Veuillez réessayer plus tard.");
        }
    }

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        String path = request.getRequestURI();
        // Ne pas filtrer les requêtes OPTIONS (CORS) ou les ressources statiques si présentes
        return request.getMethod().equalsIgnoreCase("OPTIONS") || !path.startsWith("/api/");
    }

    private boolean isSensitiveEndpoint(String path) {
        return path.startsWith("/api/auth/register")
                || path.startsWith("/api/auth/refresh")
                || path.startsWith("/api/auth/oauth/token")
                || path.startsWith("/api/account-recovery/")
                || path.startsWith("/api/invitations/")
                || path.startsWith("/api/sharing/link/");
    }

    private String pathGroup(String path) {
        if (path.startsWith("/api/sharing/link/")) {
            return "/api/sharing/link";
        }
        if (path.startsWith("/api/account-recovery/")) {
            return "/api/account-recovery";
        }
        if (path.startsWith("/api/invitations/")) {
            return "/api/invitations";
        }
        return path;
    }
}
