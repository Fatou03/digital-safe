package com.example.coffre_api.config;

import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;

@Data
@ConfigurationProperties(prefix = "app")
public class AppSecurityProperties {
    
    private Security security = new Security();
    private Frontend frontend = new Frontend();

    @Data
    public static class Security {
        private Jwt jwt = new Jwt();

        @Data
        public static class Jwt {
            private String expectedIssuer;
            private String jwkSetUri;
        }
    }

    @Data
    public static class Frontend {
        private String baseUrl;
    }
}
