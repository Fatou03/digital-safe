package com.example.coffre_api;

import com.example.coffre_api.config.MinioProperties;
import com.example.coffre_api.model.Role;
import com.example.coffre_api.repository.RoleRepository;
import io.minio.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.CommandLineRunner;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@Slf4j
public class DataInitializer implements CommandLineRunner {

    private final RoleRepository roleRepository;
    private final MinioClient minioClient;
    private final JdbcTemplate jdbcTemplate;
    private final MinioProperties minioProperties;

    @Override
    public void run(String... args) throws Exception {
        try {
            try {
                jdbcTemplate.execute("ALTER TABLE utilisateur_role_organisation ALTER COLUMN organisation_id DROP NOT NULL");
            } catch (Exception ignored) {
            }

            String[] roleNames = {"INDIVIDUAL", "ORG_SUPER_ADMIN", "ORG_ADMIN", "ORG_MANAGER", "ORG_CONSULTANT"};
            for (String roleName : roleNames) {
                if (roleRepository.findByNom(roleName).isEmpty()) {
                    Role role = new Role();
                    role.setNom(roleName);
                    role.setDescription("Rôle " + roleName);
                    roleRepository.save(role);
                    log.info("Rôle créé : {}", roleName);
                }
            }

            String bucket = minioProperties.getBucket();
            try {
                boolean bucketExists = minioClient.bucketExists(BucketExistsArgs.builder().bucket(bucket).build());
                if (!bucketExists) {
                    minioClient.makeBucket(MakeBucketArgs.builder().bucket(bucket).build());
                    log.info("Bucket MinIO créé : {}", bucket);
                }
            } catch (Exception ex) {
                log.warn("MinIO injoignable au démarrage: {} ({})", minioProperties.getUrl(), ex.getMessage());
            }
        } catch (Exception ex) {
            log.warn("Initialisation données ignorée: {}", ex.getMessage());
        }
    }
}
