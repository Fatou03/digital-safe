package com.example.coffre_api.util;

import jakarta.servlet.http.HttpServletRequest;
import java.net.InetAddress;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;

public class SecurityUtils {

    public static String getClientIp() {
        HttpServletRequest request = getCurrentRequest();
        if (request == null) return "unknown";
        
        String remoteAddr = request.getRemoteAddr();
        String xForwardedFor = request.getHeader("X-Forwarded-For");
        if (isTrustedProxy(remoteAddr) && xForwardedFor != null && !xForwardedFor.isEmpty()) {
            return xForwardedFor.split(",")[0].trim();
        }
        return remoteAddr;
    }

    public static String getUserAgent() {
        HttpServletRequest request = getCurrentRequest();
        if (request == null) return "unknown";
        return request.getHeader("User-Agent");
    }

    private static HttpServletRequest getCurrentRequest() {
        ServletRequestAttributes attributes = (ServletRequestAttributes) RequestContextHolder.getRequestAttributes();
        return attributes != null ? attributes.getRequest() : null;
    }

    private static boolean isTrustedProxy(String remoteAddr) {
        if (remoteAddr == null || remoteAddr.isBlank()) {
            return false;
        }
        try {
            InetAddress address = InetAddress.getByName(remoteAddr);
            return address.isLoopbackAddress()
                    || address.isSiteLocalAddress()
                    || address.isAnyLocalAddress();
        } catch (Exception ignored) {
            return false;
        }
    }
}
