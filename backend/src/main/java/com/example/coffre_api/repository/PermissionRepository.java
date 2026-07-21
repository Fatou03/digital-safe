package com.example.coffre_api.repository;

import com.example.coffre_api.model.Permission;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.UUID;

public interface PermissionRepository extends JpaRepository<Permission, UUID> {
}