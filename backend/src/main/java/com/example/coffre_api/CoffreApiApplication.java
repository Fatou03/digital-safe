package com.example.coffre_api;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.cache.annotation.EnableCaching;
import org.springframework.scheduling.annotation.EnableAsync;
import com.example.coffre_api.config.KeycloakProperties;
import com.example.coffre_api.config.MinioProperties;
import com.example.coffre_api.config.AppSecurityProperties;

@SpringBootApplication
@EnableAsync
@EnableCaching
@EnableConfigurationProperties({KeycloakProperties.class, MinioProperties.class, AppSecurityProperties.class})
public class CoffreApiApplication {

	public static void main(String[] args) {
		SpringApplication.run(CoffreApiApplication.class, args);
	}

}
