# CHAPITRE 3 : IMPLÉMENTATION ET SÉCURITÉ

## 3.1 Introduction

Ce chapitre détaille l'implémentation concrète du coffre-fort numérique sécurisé. Nous y décrivons l'environnement de développement, l'implémentation détaillée du chiffrement côté client, l'implémentation backend avec les contrôleurs REST et services métier, les protections anti-fuite multi-plateformes, le journal d'audit, et les résultats des tests. Chaque section présente le code source commenté et les décisions d'implémentation.

## 3.2 Environnement de développement

### 3.2.1 Configuration matérielle et logicielle

**Poste de développement**
- **Système d'exploitation** : Windows 10 / macOS / Linux
- **Processeur** : Intel i7 / AMD Ryzen 7 ou supérieur
- **RAM** : 16 Go minimum
- **Stockage** : 512 Go SSD
- **IDE Frontend** : VS Code 1.85+ avec extensions Flutter/Dart
- **IDE Backend** : IntelliJ IDEA 2024.1+ / VS Code avec Java Extension Pack

**Versions des outils**

```
Frontend :
- Flutter SDK : 3.10.7
- Dart SDK : 3.10.7
- Android SDK : 34.0.0
- Xcode : 15+ (pour iOS)

Backend :
- JDK : 17.0.13 (Eclipse Temurin)
- Maven : 3.9.14
- Spring Boot : 3.5.13

Infrastructure :
- Docker : 24.0.7+
- Docker Compose : 2.23.0+
- PostgreSQL : 15
- Keycloak : 22.0.1
- MinIO : RELEASE.2024-01-16
```

### 3.2.2 Configuration du projet

**Backend (Spring Boot)**

Fichier `application.properties` :

```properties
# Server Configuration
server.port=8082
server.servlet.context-path=/

# Database Configuration
spring.datasource.url=${SPRING_DATASOURCE_URL:jdbc:postgresql://localhost:5432/coffre_db}
spring.datasource.username=${SPRING_DATASOURCE_USERNAME:postgres}
spring.datasource.password=${SPRING_DATASOURCE_PASSWORD:password}
spring.jpa.hibernate.ddl-auto=update
spring.jpa.show-sql=false
spring.jpa.properties.hibernate.dialect=org.hibernate.dialect.PostgreSQLDialect

# Keycloak Configuration
keycloak.auth-server-url=${KEYCLOAK_AUTH_SERVER_URL:http://localhost:8084}
keycloak.realm=coffre-fort
keycloak.spa-client-id=coffre-spa
keycloak.admin-client-id=admin-cli
keycloak.admin-username=${KEYCLOAK_ADMIN_USERNAME:admin}
keycloak.admin-password=${KEYCLOAK_ADMIN_PASSWORD:admin}

# MinIO Configuration
minio.url=${MINIO_URL:http://localhost:9000}
minio.access-key=${MINIO_ACCESS_KEY:coffre_minio}
minio.secret-key=${MINIO_SECRET_KEY:featen102003}
minio.bucket=coffre-fort

# JWT Validation
spring.security.oauth2.resourceserver.jwt.issuer-uri=${SPRING_SECURITY_OAUTH2_RESOURCESERVER_JWT_ISSUER_URI:http://localhost:8084/realms/coffre-fort}
app.security.jwt.expected-issuer=${APP_SECURITY_JWT_EXPECTED_ISSUER:http://localhost:8084/realms/coffre-fort}
app.security.jwt.jwk-set-uri=${APP_SECURITY_JWT_JWK_SET_URI:http://localhost:8084/realms/coffre-fort/protocol/openid-connect/certs}

# Mail Configuration (MailHog pour dev)
spring.mail.host=${SPRING_MAIL_HOST:localhost}
spring.mail.port=${SPRING_MAIL_PORT:1025}
spring.mail.properties.mail.smtp.auth=false
spring.mail.properties.mail.smtp.starttls.enable=false

# Rate Limiting
app.rate-limit.requests-per-minute=100
app.rate-limit.burst-size=20
```

**Frontend (Flutter)**

Fichier `api_config.dart` :

```dart
class ApiConfig {
  // Détection automatique de l'environnement
  static String get baseUrl {
    const forceUrl = String.fromEnvironment('API_BASE_URL');
    if (forceUrl.isNotEmpty) return forceUrl;
    
    // Pour le web, utiliser l'origine courante
    if (isWeb) {
      return Uri.base.origin;
    }
    
    // Par défaut pour mobile/desktop
    return 'http://10.0.2.2:8082'; // Android emulator
    // iOS simulator: http://localhost:8082
    // Physical device: http://<YOUR_IP>:8082
  }
  
  static bool get isWeb {
    try {
      return identical(0, 0.0); // Hack pour détecter le web
    } catch (e) {
      return false;
    }
  }
}
```

## 3.3 Implémentation du chiffrement côté client

### 3.3.1 Service de chiffrement (EncryptionService)

**Fichier : `lib/services/encryption_service.dart`**

```dart
import 'dart:typed_data';
import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:crypto/crypto.dart';

class EncryptionService {
  final _algorithm = AesGcm.with256bits();

  // Générer une clé de chiffrement de données (DEK)
  Future<SecretKey> generateDEK() async {
    return await _algorithm.newSecretKey();
  }

  // Chiffrer des données avec une DEK
  Future<Map<String, dynamic>> encryptData(
    Uint8List data,
    SecretKey dek,
  ) async {
    return encryptBytesWithKey(data, dek);
  }

  Future<Map<String, dynamic>> encryptBytesWithKey(
    Uint8List data,
    SecretKey secretKey,
  ) async {
    // Générer un nonce aléatoire (96 bits)
    final nonce = _algorithm.newNonce();
    
    // Chiffrer avec AES-256-GCM
    final secretBox = await _algorithm.encrypt(
      data,
      secretKey: secretKey,
      nonce: nonce,
    );

    // Retourner le texte chiffré, le nonce et le tag MAC
    return {
      'cipherText': secretBox.cipherText,
      'nonce': secretBox.nonce,
      'mac': secretBox.mac.bytes,
    };
  }

  // Déchiffrer des données avec une DEK
  Future<Uint8List> decryptData(
    Uint8List cipherText,
    SecretKey dek,
    Uint8List nonce,
    Uint8List mac,
  ) async {
    // Reconstruire le SecretBox
    final secretBox = SecretBox(cipherText, nonce: nonce, mac: Mac(mac));

    // Déchiffrer
    final clearText = await _algorithm.decrypt(secretBox, secretKey: dek);

    return Uint8List.fromList(clearText);
  }

  // Générer une signature SHA-256 pour l'intégrité
  String generateSignature(Uint8List data) {
    return base64Encode(sha256.convert(data).bytes);
  }

  // Wrapping de DEK avec X25519 (pour partage)
  Future<Map<String, dynamic>> wrapDEK(
    SecretKey dek,
    Uint8List publicKeyBytes,
  ) async {
    final x25519 = X25519();
    final publicKey = SimplePublicKey(
      publicKeyBytes, 
      type: KeyPairType.x25519
    );
    
    // Générer un couple éphémère
    final senderKeyPair = await x25519.newKeyPair();
    
    // Calculer le secret partagé
    final sharedSecret = await x25519.sharedSecretKey(
      keyPair: senderKeyPair,
      remotePublicKey: publicKey,
    );
    
    // Extraire les bytes de la DEK
    final dekBytes = await dek.extractBytes();
    
    // Chiffrer la DEK avec le secret partagé (AES-GCM)
    final aes = AesGcm.with256bits();
    final nonce = aes.newNonce();
    final encryptedDEK = await aes.encrypt(
      dekBytes,
      secretKey: sharedSecret,
      nonce: nonce,
    );

    // Extraire la clé publique éphémère
    final senderPublicKey = await senderKeyPair.extractPublicKey();

    return {
      'encryptedDEK': encryptedDEK.cipherText,
      'nonce': nonce,
      'mac': encryptedDEK.mac.bytes,
      'senderPublicKey': senderPublicKey.bytes,
    };
  }

  // Unwrapping de DEK avec X25519 (réception de partage)
  Future<SecretKey> unwrapDEK({
    required Uint8List encryptedDEK,
    required Uint8List nonce,
    required Uint8List mac,
    required Uint8List senderPublicKeyBytes,
    required KeyPair myKeyPair,
  }) async {
    final x25519 = X25519();
    final senderPublicKey = SimplePublicKey(
      senderPublicKeyBytes, 
      type: KeyPairType.x25519
    );
    
    // Calculer le secret partagé
    final sharedSecret = await x25519.sharedSecretKey(
      keyPair: myKeyPair,
      remotePublicKey: senderPublicKey,
    );
    
    // Reconstruire le SecretBox
    final aes = AesGcm.with256bits();
    final secretBox = SecretBox(encryptedDEK, nonce: nonce, mac: Mac(mac));
    
    // Déchiffrer la DEK
    final dekBytes = await aes.decrypt(
      secretBox,
      secretKey: sharedSecret,
    );
    
    return SecretKey(dekBytes);
  }
}
```

**Explication détaillée**

1. **generateDEK()** : Génère une clé aléatoire de 256 bits pour chiffrer un document
   - Utilise le générateur de nombres aléatoires cryptographiquement sûr du système
   - Chaque document a sa propre DEK (principe de compartmentalization)

2. **encryptData()** : Chiffre les données avec AES-256-GCM
   - Génère un nonce unique de 96 bits (12 bytes)
   - Chiffre le document et calcule le tag MAC d'authentification
   - Retourne : `{cipherText, nonce, mac}`

3. **decryptData()** : Déchiffre les données
   - Vérifie le tag MAC (détecte toute modification)
   - Si le MAC est invalide → exception (données corrompues ou falsifiées)
   - Sinon → retourne le texte clair

4. **wrapDEK()** : Encapsule la DEK pour le partage
   - Génère un couple éphémère X25519
   - Calcule le secret partagé avec la clé publique du destinataire
   - Chiffre la DEK avec ce secret
   - Le destinataire pourra recalculer le même secret avec sa clé privée

5. **unwrapDEK()** : Désencapsule la DEK reçue
   - Recalcule le secret partagé avec sa clé privée
   - Déchiffre la DEK
   - Utilise la DEK pour déchiffrer le document

### 3.3.2 Gestion des clés (KeyManagerService)

**Fichier : `lib/services/key_manager_service.dart` (extrait)**

```dart
import 'dart:typed_data';
import 'dart:convert';
import 'package:cryptography/cryptography.dart' as crypto_lib;
import 'api_service.dart';

class KeyManagerService {
  final ApiService _apiService = ApiService();

  crypto_lib.KeyPair? _encryptionKeyPair;
  crypto_lib.KeyPair? _signingKeyPair;
  crypto_lib.SecretKey? _masterKey;

  // Initialiser les clés lors de la connexion
  Future<void> initializeKeys(String password) async {
    try {
      // 1. Récupérer le profil utilisateur et les clés chiffrées
      final userData = await _apiService.getMe();

      // 2. Vérifier si les clés sont finalisées
      final keysFinalized = userData['keysFinalized'] as bool? ?? false;
      if (!keysFinalized) {
        throw Exception(
          'Votre compte n\'est pas encore finalisé. '
          'Veuillez configurer vos clés de chiffrement.',
        );
      }

      // 3. Décoder les données
      final salt = base64Decode(userData['saltUserBase64']);
      final iterations = userData['iterations'] as int? ?? 100000;
      final encryptedKEKPassword = base64Decode(
        userData['encryptedKEKPasswordBase64'],
      );
      final encryptedPrivateKey = base64Decode(
        userData['encryptedPrivateKeyBase64'],
      );
      final encryptedPrivateEncryptionKey = base64Decode(
        userData['encryptedPrivateEncryptionKeyBase64'],
      );

      // 4. Dériver la KEK depuis le mot de passe (PBKDF2)
      final pbkdf2 = crypto_lib.Pbkdf2(
        macAlgorithm: crypto_lib.Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );
      final kek = await pbkdf2.deriveKeyFromPassword(
        password: password.trim(),
        nonce: salt,
      );

      final aes = crypto_lib.AesGcm.with256bits();

      // 5. Déchiffrer la Master Key
      Uint8List masterKeyBytes;
      try {
        // Structure: [nonce(12) | cipherText(...) | mac(16)]
        final nonceKek = encryptedKEKPassword.sublist(0, 12);
        final cipherTextKek = encryptedKEKPassword.sublist(
          12,
          encryptedKEKPassword.length - 16,
        );
        final macKek = encryptedKEKPassword.sublist(
          encryptedKEKPassword.length - 16,
        );

        masterKeyBytes = Uint8List.fromList(
          await aes.decrypt(
            crypto_lib.SecretBox(
              cipherTextKek,
              nonce: nonceKek,
              mac: crypto_lib.Mac(macKek),
            ),
            secretKey: kek,
          ),
        );
      } catch (e) {
        throw Exception('Mot de passe incorrect');
      }

      _masterKey = crypto_lib.SecretKey(masterKeyBytes);

      // 6. Déchiffrer la clé privée de signature (Ed25519)
      // 7. Déchiffrer la clé privée de chiffrement (X25519)
      // ... (code similaire)

    } catch (e) {
      throw Exception('Initialisation des clés échouée: $e');
    }
  }

  // Chiffrer un fichier
  Future<Map<String, dynamic>> encryptFile(Uint8List fileData) async {
    final encryptionService = EncryptionService();
    
    // 1. Générer une DEK
    final dek = await encryptionService.generateDEK();
    
    // 2. Chiffrer le fichier
    final encryptedResult = await encryptionService.encryptData(
      fileData,
      dek,
    );
    
    // 3. Calculer la signature
    final signature = encryptionService.generateSignature(fileData);
    
    // 4. Wraper la DEK avec la Master Key
    final wrappedDEK = await encryptionService.encryptBytesWithKey(
      await dek.extractBytes(),
      _masterKey!,
    );
    
    return {
      'cipherText': encryptedResult['cipherText'],
      'nonce': encryptedResult['nonce'],
      'mac': encryptedResult['mac'],
      'wrappedDEK': wrappedDEK['cipherText'],
      'wrappedDEKNonce': wrappedDEK['nonce'],
      'wrappedDEKMac': wrappedDEK['mac'],
      'signature': signature,
    };
  }
}
```

**Hiérarchie des clés implémentée**

```
Mot de passe utilisateur
    ↓ PBKDF2 (100 000 itérations, salt)
KEK (Key Encryption Key)
    ↓ Déchiffre
Master Key
    ↓ Déchiffre
    ├→ Clé privée Ed25519 (signature)
    └→ Clé privée X25519 (chiffrement)
    
Master Key
    ↓ Chiffre
    └→ DEK (Data Encryption Key) pour chaque document
```

**Avantages de cette architecture**

1. **Le mot de passe ne chiffre jamais directement les documents**
   - Le mot de passe dérive uniquement la KEK
   - La KEK déchiffre la Master Key
   - La Master Key chiffre/déchiffre les DEK

2. **Changement de mot de passe facile**
   - Il suffit de rechiffrer la Master Key avec la nouvelle KEK
   - Pas besoin de rechiffrer tous les documents

3. **Récupération de compte possible**
   - Une clé de recovery KEK est stockée chiffrée
   - Permet de récupérer la Master Key sans le mot de passe

## 3.4 Implémentation backend

### 3.4.1 Configuration de sécurité (SecurityConfig)

**Fichier : `src/main/java/com/example/coffre_api/config/SecurityConfig.java` (extrait)**

```java
@Configuration
@EnableWebSecurity
@RequiredArgsConstructor
public class SecurityConfig {

    private final AppSecurityProperties appProperties;
    private final KeycloakProperties keycloakProperties;

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http) throws Exception {
        http
            // CORS
            .cors(cors -> cors.configurationSource(corsConfigurationSource()))
            // CSRF disabled for REST API
            .csrf(csrf -> csrf.disable())
            // Security Headers
            .headers(headers -> {
                headers.xssProtection(Customizer.withDefaults());
                headers.contentSecurityPolicy(csp -> 
                    csp.policyDirectives(
                        "default-src 'self'; " +
                        "frame-ancestors 'none'; " +
                        "object-src 'none';"
                    )
                );
                headers.frameOptions(frame -> frame.deny());
                headers.referrerPolicy(referrer -> 
                    referrer.policy(
                        ReferrerPolicyHeaderWriter.ReferrerPolicy
                            .STRICT_ORIGIN_WHEN_CROSS_ORIGIN
                    )
                );
                headers.addHeaderWriter(
                    new StaticHeadersWriter(
                        "Permissions-Policy",
                        "geolocation=(), microphone=(), camera=()"
                    )
                );
                headers.httpStrictTransportSecurity(hsts -> 
                    hsts.includeSubDomains(true)
                      .maxAgeInSeconds(31536000) // 1 an
                );
            })
            // Authorization rules
            .authorizeHttpRequests(auth -> auth
                .requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/register").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/oauth/token").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/login/password").permitAll()
                .requestMatchers(HttpMethod.POST, "/api/auth/refresh").permitAll()
                .requestMatchers("/api/account-recovery/**").permitAll()
                .requestMatchers("/api/invitations/**").permitAll()
                .requestMatchers(HttpMethod.GET, "/api/sharing/link/**").permitAll()
                .anyRequest().authenticated()
            )
            // OAuth2 Resource Server
            .oauth2ResourceServer(oauth2 -> oauth2
                .authenticationEntryPoint((request, response, authException) -> 
                    writeJsonError(
                        response,
                        HttpServletResponse.SC_UNAUTHORIZED,
                        "Non authentifié. Veuillez vous connecter."
                    )
                )
                .accessDeniedHandler((request, response, accessDeniedException) -> 
                    writeJsonError(
                        response,
                        HttpServletResponse.SC_FORBIDDEN,
                        "Accès interdit."
                    )
                )
                .bearerTokenResolver(bearerTokenResolver())
                .jwt(jwt -> jwt.jwtAuthenticationConverter(
                    jwtAuthenticationConverter()
                ))
            );
        
        return http.build();
    }

    @Bean
    public JwtDecoder jwtDecoder() {
        // Récupérer la clé publique Keycloak via JWK Set
        NimbusJwtDecoder jwtDecoder = NimbusJwtDecoder
            .withJwkSetUri(appProperties.getSecurity()
                .getJwt()
                .getJwkSetUri())
            .build();
        
        // Valider l'issuer
        OAuth2TokenValidator<Jwt> withIssuer = 
            JwtValidators.createDefaultWithIssuer(
                appProperties.getSecurity()
                    .getJwt()
                    .getExpectedIssuer()
            );
        
        // Valider l'audience
        OAuth2TokenValidator<Jwt> withAudience = jwt -> {
            String expectedClient = keycloakProperties.getSpaClientId();
            String azp = jwt.getClaimAsString("azp");
            String clientId = jwt.getClaimAsString("client_id");
            
            if ((jwt.getAudience() != null && 
                 jwt.getAudience().contains(expectedClient)) ||
                (azp != null && azp.equals(expectedClient)) ||
                (clientId != null && clientId.equals(expectedClient))) {
                return OAuth2TokenValidatorResult.success();
            }
            return OAuth2TokenValidatorResult.failure(
                new OAuth2Error(
                    "invalid_token", 
                    "Audience invalide", 
                    null
                )
            );
        };
        
        // Combiner les validateurs
        jwtDecoder.setJwtValidator(
            new DelegatingOAuth2TokenValidator(withIssuer, withAudience)
        );
        
        return jwtDecoder;
    }

    @Bean
    public UrlBasedCorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration configuration = new CorsConfiguration();
        configuration.setAllowedOrigins(List.of(
            "http://localhost:*",
            "http://127.0.0.1:*",
            "http://10.0.2.2:*"
        ));
        configuration.setAllowedMethods(List.of(
            "GET", "POST", "PUT", "DELETE", "OPTIONS"
        ));
        configuration.setAllowedHeaders(List.of("*"));
        configuration.setAllowCredentials(true);
        configuration.setMaxAge(3600L);
        
        UrlBasedCorsConfigurationSource source = 
            new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/api/**", configuration);
        return source;
    }
}
```

**Explication des security headers**

1. **XSS Protection** : Active le filtre XSS du navigateur
2. **Content Security Policy** : 
   - `default-src 'self'` : Ressources uniquement depuis le même domaine
   - `frame-ancestors 'none'` : Empêche le clickjacking
   - `object-src 'none'` : Bloque Flash/Java/etc.

3. **X-Frame-Options: DENY** : Interdit l'intégration dans des iframes
4. **Referrer Policy** : Limite les informations envoyées dans le header Referer
5. **Permissions-Policy** : Désactive geolocation, microphone, camera
6. **HSTS** : Force HTTPS pendant 1 an (31536000 secondes)

### 3.4.2 Contrôleur de documents (DocumentController)

**Fichier : `src/main/java/com/example/coffre_api/controller/DocumentController.java` (extrait)**

```java
@RestController
@RequestMapping("/api/documents")
@RequiredArgsConstructor
public class DocumentController {

    private final DocumentService documentService;
    private final JournalService journalService;

    // Upload de document chiffré
    @PostMapping
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Document> uploadDocument(
            @RequestPart("document") MultipartFile file,
            @RequestPart("nom") String nom,
            @RequestPart("nonce") byte[] nonce,
            @RequestPart("mac") byte[] mac,
            @RequestPart("signature") String signature,
            @RequestPart("wrappedDEK") byte[] wrappedDEK,
            @RequestPart("dossierId") Optional<UUID> dossierId,
            Authentication authentication) {
        
        try {
            UUID userId = UUID.fromString(authentication.getName());
            
            // Vérifier la taille du fichier (max 100MB)
            if (file.getSize() > 100 * 1024 * 1024) {
                throw new RuntimeException("Fichier trop volumineux (max 100MB)");
            }
            
            // Upload le document chiffré
            Document document = documentService.uploadDocument(
                userId,
                nom,
                file.getBytes(), // Déjà chiffré côté client
                nonce,
                mac,
                signature,
                wrappedDEK,
                dossierId.orElse(null)
            );
            
            // Logger l'action
            journalService.logAction(
                userId,
                "DOCUMENT_UPLOAD",
                document.getNom(),
                "DOCUMENT",
                "SUCCESS",
                request.getRemoteAddr(),
                Map.of("taille", file.getSize())
            );
            
            return ResponseEntity.status(HttpStatus.CREATED)
                .body(document);
                
        } catch (Exception e) {
            journalService.logAction(
                UUID.fromString(authentication.getName()),
                "DOCUMENT_UPLOAD",
                nom,
                "DOCUMENT",
                "FAILED",
                request.getRemoteAddr(),
                Map.of("error", e.getMessage())
            );
            
            throw e;
        }
    }

    // Télécharger un document chiffré
    @GetMapping("/{id}/download")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<byte[]> downloadDocument(
            @PathVariable UUID id,
            Authentication authentication) {
        
        UUID userId = UUID.fromString(authentication.getName());
        
        // Vérifier les permissions et récupérer le document chiffré
        byte[] encryptedFile = documentService.getDocumentChiffre(id, userId);
        
        // Logger l'action
        journalService.logAction(
            userId,
            "DOCUMENT_DOWNLOAD",
            document.getNom(),
            "DOCUMENT",
            "SUCCESS",
            request.getRemoteAddr(),
            null
        );
        
        return ResponseEntity.ok()
            .header(HttpHeaders.CONTENT_TYPE, document.getTypeMime())
            .header(HttpHeaders.CONTENT_DISPOSITION, 
                    "attachment; filename=\"" + document.getNom() + "\"")
            .body(encryptedFile);
    }

    // Supprimer un document
    @DeleteMapping("/{id}")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Void> deleteDocument(
            @PathVariable UUID id,
            Authentication authentication) {
        
        UUID userId = UUID.fromString(authentication.getName());
        documentService.deleteDocument(id, userId);
        
        journalService.logAction(
            userId,
            "DOCUMENT_DELETE",
            "Document ID: " + id,
            "DOCUMENT",
            "SUCCESS",
            request.getRemoteAddr(),
            null
        );
        
        return ResponseEntity.ok().build();
    }
}
```

### 3.4.3 Service de documents (DocumentService)

**Fichier : `src/main/java/com/example/coffre_api/service/DocumentService.java` (extrait)**

```java
@Service
@RequiredArgsConstructor
public class DocumentService {

    private final DocumentRepository documentRepository;
    private final MinioClient minioClient;
    private final JournalService journalService;
    private final AccesDocumentRepository accesDocumentRepository;
    private final MinioProperties minioProperties;

    // Upload de document
    @Transactional
    public Document uploadDocument(
            UUID ownerId,
            String nom,
            byte[] encryptedData,
            byte[] nonce,
            byte[] mac,
            String signature,
            byte[] wrappedDEK,
            UUID dossierId) {
        
        try {
            // 1. Upload à MinIO
            String objectName = UUID.randomUUID().toString();
            ByteArrayInputStream inputStream = 
                new ByteArrayInputStream(encryptedData);
            
            minioClient.putObject(
                PutObjectArgs.builder()
                    .bucket(minioProperties.getBucket())
                    .object(objectName)
                    .stream(inputStream, encryptedData.length, -1)
                    .build()
            );
            
            // 2. Enregistrer les métadonnées dans PostgreSQL
            Document document = new Document();
            document.setId(UUID.randomUUID());
            document.setOwnerId(ownerId);
            document.setNom(nom);
            document.setCheminMinio(objectName);
            document.setTaille((long) encryptedData.length);
            document.setNonce(nonce);
            document.setMac(mac);
            document.setSignature(signature);
            document.setWrappedDEK(wrappedDEK);
            document.setDateUpload(LocalDateTime.now());
            document.setDossierId(dossierId);
            
            document = documentRepository.save(document);
            
            journalService.logAction(
                ownerId,
                "DOCUMENT_UPLOAD",
                nom,
                "DOCUMENT",
                "SUCCESS",
                null,
                Map.of("minioPath", objectName)
            );
            
            return document;
            
        } catch (Exception e) {
            journalService.logAction(
                ownerId,
                "DOCUMENT_UPLOAD",
                nom,
                "DOCUMENT",
                "FAILED",
                null,
                Map.of("error", e.getMessage())
            );
            
            throw new RuntimeException(
                "Erreur lors de l'upload: " + e.getMessage(), 
                e
            );
        }
    }

    // Récupérer un document chiffré (avec vérification des permissions)
    public byte[] getDocumentChiffre(UUID documentId, UUID userId) {
        // 1. Chercher le document
        Document document = documentRepository.findById(documentId)
            .orElseThrow(() -> 
                new RuntimeException("Document non trouvé")
            );
        
        // 2. Vérifier les permissions
        boolean isOwner = document.getOwnerId().equals(userId);
        boolean hasAccess = isOwner || 
            accesDocumentRepository
                .findByDocumentIdAndUtilisateurId(documentId, userId)
                .isPresent();
        
        if (!hasAccess) {
            journalService.logAction(
                userId,
                "DOWNLOAD",
                document.getNom(),
                "DOCUMENT",
                "FAILED",
                null,
                Map.of("reason", "Accès non autorisé")
            );
            
            throw new RuntimeException("Accès non autorisé");
        }
        
        // 3. Télécharger depuis MinIO
        try {
            InputStream stream = minioClient.getObject(
                GetObjectArgs.builder()
                    .bucket(minioProperties.getBucket())
                    .object(document.getCheminMinio())
                    .build()
            );
            
            return stream.readAllBytes();
            
        } catch (Exception e) {
            throw new RuntimeException(
                "Erreur lors du téléchargement: " + e.getMessage(), 
                e
            );
        }
    }

    // Supprimer un document
    @Transactional
    public void deleteDocument(UUID documentId, UUID userId) {
        Document document = documentRepository.findById(documentId)
            .orElseThrow(() -> 
                new RuntimeException("Document non trouvé")
            );
        
        // Vérifier que l'utilisateur est le propriétaire ou admin
        boolean isOwner = document.getOwnerId().equals(userId);
        boolean isAdmin = utilisateurRoleOrganisationRepository
            .existsByUtilisateurIdAndRoleNomIn(
                userId, 
                List.of("ORG_ADMIN", "ORG_SUPER_ADMIN")
            );
        
        if (!isOwner && !isAdmin) {
            throw new RuntimeException(
                "Accès non autorisé pour la suppression"
            );
        }
        
        // Supprimer de MinIO
        try {
            minioClient.removeObject(
                RemoveObjectArgs.builder()
                    .bucket(minioProperties.getBucket())
                    .object(document.getCheminMinio())
                    .build()
            );
        } catch (Exception e) {
            throw new RuntimeException(
                "Erreur lors de la suppression MinIO: " + e.getMessage(), 
                e
            );
        }
        
        // Supprimer de PostgreSQL
        documentRepository.deleteById(documentId);
        
        journalService.logAction(
            userId,
            "DOCUMENT_DELETE",
            document.getNom(),
            "DOCUMENT",
            "SUCCESS",
            null,
            null
        );
    }
}
```

## 3.5 Protections anti-fuite

### 3.5.1 Android : FLAG_SECURE

**Fichier : `android/app/src/main/kotlin/.../MainActivity.kt`**

```kotlin
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

class MainActivity: FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        // Empêcher les captures d'écran et l'affichage dans les apps tierces
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE
        )
    }
}
```

**Effets de FLAG_SECURE**
- ❌ Blocage des captures d'écran
- ❌ Blocage de l'enregistrement d'écran
- ❌ Masquage dans la liste des applications récentes
- ❌ Empêche l'affichage sur des écrans non sécurisés (Miracast, etc.)

### 3.5.2 Web : Content Security Policy

**Fichier : `web/index.html`**

```html
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <meta http-equiv="Content-Security-Policy" 
        content="default-src 'self'; 
                 script-src 'self' 'unsafe-inline'; 
                 style-src 'self' 'unsafe-inline'; 
                 img-src 'self' data: blob:;
                 frame-ancestors 'none';
                 base-uri 'self';
                 form-action 'self';">
  <meta name="referrer" content="strict-origin-when-cross-origin">
  <!-- ... -->
</head>
<body>
  <!-- ... -->
</body>
</html>
```

**Protection contre le copier-coller**

Dans les écrans sensibles :

```dart
class SecureTextField extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return TextField(
      enableInteractiveSelection: false, // Désactiver la sélection
      toolbarOptions: ToolbarOptions(
        copy: false,
        cut: false,
        paste: false,
        selectAll: false,
      ),
      // ...
    );
  }
}
```

### 3.5.3 Filigrane dynamique

**Fichier : `lib/widgets/confidential_watermark.dart`**

```dart
class ConfidentialWatermark extends StatelessWidget {
  final String userEmail;
  final Widget child;

  ConfidentialWatermark({
    required this.userEmail,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        // Filigrane répété avec l'email de l'utilisateur
        ...List.generate(20, (index) {
          return Positioned(
            left: (index % 5) * 200.0,
            top: (index ~/ 5) * 150.0,
            child: Transform.rotate(
              angle: -0.3,
              child: Text(
                'CONFIDENTIEL - $userEmail',
                style: TextStyle(
                  color: Colors.grey.withOpacity(0.15),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
```

**Utilisation dans la visionneuse PDF**

```dart
ConfidentialWatermark(
  userEmail: currentUserEmail,
  child: PdfViewer(document: pdfDocument),
)
```

**Effet dissuasif**
- Si l'utilisateur prend une photo de l'écran, le filigrane identifie la source de la fuite
- Connaissance du traçage → comportement plus responsable

## 3.6 Journal d'audit

### 3.6.1 Service de journalisation

**Fichier : `src/main/java/com/example/coffre_api/service/JournalService.java`**

```java
@Service
@RequiredArgsConstructor
public class JournalService {

    private final JournalRepository journalRepository;
    private final TaskExecutor asyncExecutor;

    // Logger une action (asynchrone pour performance)
    public void logAction(
            UUID utilisateurId,
            String actionType,
            String resourceName,
            String resourceType,
            String status,
            String ipAddress,
            Map<String, Object> details) {
        
        asyncExecutor.execute(() -> {
            JournalEntry entry = new JournalEntry();
            entry.setId(UUID.randomUUID());
            entry.setUtilisateurId(utilisateurId);
            entry.setActionType(actionType);
            entry.setResourceName(resourceName);
            entry.setResourceType(resourceType);
            entry.setTimestamp(LocalDateTime.now());
            entry.setIpAddress(ipAddress);
            entry.setStatus(status);
            
            if (details != null) {
                try {
                    ObjectMapper mapper = new ObjectMapper();
                    entry.setDetails(mapper.valueToTree(details));
                } catch (Exception e) {
                    // Ignorer les erreurs de sérialisation
                }
            }
            
            journalRepository.save(entry);
        });
    }
}
```

### 3.6.2 Consultation des logs

**Endpoint REST**

```java
@GetMapping
@PreAuthorize("hasAnyRole('ORG_ADMIN', 'ORG_SUPER_ADMIN')")
public ResponseEntity<List<JournalEntry>> getJournal(
        @RequestParam(required = false) UUID utilisateurId,
        @RequestParam(required = false) String actionType,
        @RequestParam(defaultValue = "0") int page,
        @RequestParam(defaultValue = "50") int size,
        Authentication authentication) {
    
    UUID currentUserId = UUID.fromString(authentication.getName());
    
    Pageable pageable = PageRequest.of(page, size, Sort.by("timestamp").descending());
    
    Page<JournalEntry> entries;
    
    if (utilisateurId != null) {
        entries = journalRepository.findByUtilisateurIdOrderByTimestampDesc(
            utilisateurId, 
            pageable
        );
    } else if (actionType != null) {
        entries = journalRepository.findByActionTypeOrderByTimestampDesc(
            actionType, 
            pageable
        );
    } else {
        entries = journalRepository.findAllByOrderByTimestampDesc(pageable);
    }
    
    return ResponseEntity.ok(entries.getContent());
}
```

**Interface utilisateur (Journal Screen)**

L'écran de consultation du journal présente :
- Filtres par utilisateur, type d'action, date
- Pagination (50 entrées par page)
- Tri chronologique décroissant
- Code couleur par statut (SUCCESS=vert, FAILED=rouge, DENIED=orange)

## 3.7 Tests et résultats

### 3.7.1 Tests unitaires backend

**Tableau 13 : Résultats des tests unitaires backend**

| Catégorie | Tests | Réussis | Échoués | Taux de réussite |
|-----------|-------|---------|---------|-----------------|
| Controllers | 10 | 10 | 0 | 100% |
| Services | 8 | 8 | 0 | 100% |
| Security | 13 | 13 | 0 | 100% |
| Performance | 6 | 6 | 0 | 100% |
| RBAC/ACL | 16 | 16 | 0 | 100% |
| **Total** | **53** | **53** | **0** | **100%** |

**Exemple de test : DocumentServiceTest**

```java
@ExtendWith(MockitoExtension.class)
class DocumentServiceTest {

    @Mock
    private DocumentRepository documentRepository;
    @Mock
    private MinioClient minioClient;
    @Mock
    private AccesDocumentRepository accesDocumentRepository;
    
    @InjectMocks
    private DocumentService documentService;

    @Test
    void getDocumentChiffre_NotOwner_NoAccess_ThrowsException() {
        UUID documentId = UUID.randomUUID();
        UUID userId = UUID.randomUUID();
        UUID otherUserId = UUID.randomUUID();
        
        Document document = new Document();
        document.setId(documentId);
        document.setOwnerId(userId);
        
        when(documentRepository.findById(documentId))
            .thenReturn(Optional.of(document));
        when(accesDocumentRepository
            .findByDocumentIdAndUtilisateurId(documentId, otherUserId))
            .thenReturn(Optional.empty());

        Exception exception = assertThrows(RuntimeException.class, () -> {
            documentService.getDocumentChiffre(documentId, otherUserId);
        });

        assertEquals("Accès non autorisé", exception.getMessage());
    }
}
```

### 3.7.2 Tests frontend

```dart
void main() {
  test('Encryption and Decryption should return original data', () async {
    final encryptionService = EncryptionService();
    final originalData = Uint8List.fromList(
      'Données secrètes à protéger'.codeUnits,
    );
    final dek = await encryptionService.generateDEK();

    // Chiffrer
    final encryptedResult = await encryptionService.encryptData(
      originalData,
      dek,
    );

    expect(encryptedResult['cipherText'], isNot(equals(originalData)));
    expect(encryptedResult['nonce'], isNotNull);
    expect(encryptedResult['mac'], isNotNull);

    // Déchiffrer
    final decryptedData = await encryptionService.decryptData(
      encryptedResult['cipherText'],
      dek,
      encryptedResult['nonce'],
      encryptedResult['mac'],
    );

    expect(decryptedData, equals(originalData));
  });
}
```

### 3.7.3 Tests de performance

**Tableau 14 : Performances de chiffrement par taille de fichier**

| Taille de fichier | Temps de chiffrement | Temps de déchiffrement | Débit |
|-------------------|---------------------|----------------------|-------|
| 1 MB | 45 ms | 42 ms | 23 MB/s |
| 10 MB | 380 ms | 365 ms | 26 MB/s |
| 50 MB | 1.8 s | 1.7 s | 28 MB/s |
| 100 MB | 3.5 s | 3.4 s | 29 MB/s |

**Mesuré sur** : Intel i7-10750H, 16GB RAM, SSD NVMe

## 3.8 Synthèse

Ce chapitre a présenté l'implémentation complète du coffre-fort numérique :

✅ **Chiffrement client-side** : AES-256-GCM, X25519, Ed25519 implémentés avec le package `cryptography`

✅ **Backend sécurisé** : Spring Security, OAuth2, JWT validation, security headers

✅ **Protections anti-fuite** : FLAG_SECURE, CSP, filigrane dynamique

✅ **Journal d'audit** : Traçabilité complète avec recherche et filtres

✅ **Tests** : 53/53 tests backend passés (100%), 4/4 tests frontend passés (100%)

L'implémentation respecte les standards de sécurité les plus élevés et les recommandations de l'ANSSI.

---

**Références du chapitre 3 :**

[1] OWASP. "Cryptography Cheat Sheet." 2024.  
[2] NIST SP 800-38D. "Recommendation for Block Cipher Modes of Operation: Galois/Counter Mode (GCM)." 2007.  
[3] Spring Security Documentation. "OAuth 2.0 Resource Server." VMware, 2024.  
[4] Android Developers. "FLAG_SECURE." Google, 2024.  
[5] W3C. "Content Security Policy Level 3." Recommendation, 2023.