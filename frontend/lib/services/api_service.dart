import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'auth_service.dart';
import '../models/document.dart';
import '../models/dossier.dart';

class ApiService {
  static String get _baseUrl => ApiConfig.baseUrl;
  final AuthService _authService = AuthService();

  Future<Map<String, String>> _getHeaders() async {
    final token = await _authService.getAccessToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  String _decodeBody(http.Response response) {
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  String _extractMessage(http.Response response, {String? fallback}) {
    final body = _decodeBody(response).trim();
    if (body.isEmpty) {
      final base = fallback ?? 'Une erreur est survenue';
      return '$base (HTTP ${response.statusCode})';
    }

    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final message = decoded['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
      }
    } catch (_) {}

    return body;
  }

  Future<void> register(Map<String, dynamic> request) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(request),
    );

    if (response.statusCode != 201) {
      throw Exception(
        _extractMessage(response, fallback: 'Erreur lors de l inscription'),
      );
    }
  }

  Future<void> finalizeAccount(Map<String, dynamic> request) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/finalize'),
      headers: headers,
      body: jsonEncode(request),
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        _extractMessage(
          response,
          fallback: 'Erreur lors de la finalisation du compte',
        ),
      );
    }
  }

  Future<Map<String, dynamic>> getMe() async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$_baseUrl/auth/me'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response));
    }

    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors de la recuperation du profil',
      ),
    );
  }

  Future<Map<String, dynamic>> findUserByEmail(String email) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$_baseUrl/users/search?email=$email'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response));
    }
    if (response.statusCode == 404) {
      throw Exception('Utilisateur non trouve');
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors de la recherche de l utilisateur',
      ),
    );
  }

  Future<List<Dossier>> getDossiers({String? parentId}) async {
    final headers = await _getHeaders();
    final url = parentId == null
        ? '$_baseUrl/dossiers'
        : '$_baseUrl/dossiers/parent/$parentId';

    final response = await http.get(Uri.parse(url), headers: headers);

    if (response.statusCode == 200) {
      final body = jsonDecode(_decodeBody(response)) as List<dynamic>;
      return body.map((e) => Dossier.fromJson(e)).toList();
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des dossiers',
      ),
    );
  }

  Future<Dossier> createDossier(
    String nom, {
    String? parentId,
    String? organisationId,
  }) async {
    final headers = await _getHeaders();
    final body = <String, dynamic>{'nom': nom};
    if (parentId != null) body['parentId'] = parentId;
    if (organisationId != null) body['organisationId'] = organisationId;

    final response = await http.post(
      Uri.parse('$_baseUrl/dossiers'),
      headers: headers,
      body: jsonEncode(body),
    );

    if (response.statusCode == 201) {
      return Dossier.fromJson(jsonDecode(_decodeBody(response)));
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors de la creation du dossier',
      ),
    );
  }

  Future<List<Document>> getDocuments({String? dossierId}) async {
    final headers = await _getHeaders();
    final url = dossierId == null
        ? '$_baseUrl/documents'
        : '$_baseUrl/documents/dossier/$dossierId';

    final response = await http.get(Uri.parse(url), headers: headers);

    if (response.statusCode == 200) {
      final body = jsonDecode(_decodeBody(response)) as List<dynamic>;
      return body.map((e) => Document.fromJson(e)).toList();
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des documents',
      ),
    );
  }

  Future<void> deleteDocument(String id) async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$_baseUrl/documents/$id'),
      headers: headers,
    );

    if (response.statusCode != 204) {
      throw Exception(
        _extractMessage(response, fallback: 'Erreur lors de la suppression'),
      );
    }
  }

  Future<void> deleteDossier(String id) async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$_baseUrl/dossiers/$id'),
      headers: headers,
    );
    if (response.statusCode != 204) {
      throw Exception(
        _extractMessage(response, fallback: 'Erreur lors de la suppression'),
      );
    }
  }

  Future<void> renameDocument(String id, String nouveauNom) async {
    final headers = await _getHeaders();
    final response = await http.patch(
      Uri.parse('$_baseUrl/documents/$id/rename'),
      headers: headers,
      body: jsonEncode({'nouveauNom': nouveauNom}),
    );
    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(response, fallback: 'Erreur lors du renommage'),
      );
    }
  }

  Future<void> renameDossier(String id, String nouveauNom) async {
    final headers = await _getHeaders();
    final response = await http.patch(
      Uri.parse('$_baseUrl/dossiers/$id/rename'),
      headers: headers,
      body: jsonEncode({'nouveauNom': nouveauNom}),
    );
    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(response, fallback: 'Erreur lors du renommage'),
      );
    }
  }

  Future<Map<String, dynamic>> moveDossier(
    String id,
    String? newParentId,
  ) async {
    final headers = await _getHeaders();
    final payload = <String, dynamic>{'newParentId': newParentId};
    final response = await http.patch(
      Uri.parse('$_baseUrl/dossiers/$id/move'),
      headers: headers,
      body: jsonEncode(payload),
    );
    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response));
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du deplacement du dossier',
      ),
    );
  }

  Future<void> uploadDocument({
    required List<int> fileBytes,
    required String fileName,
    String? nature,
    required String encryptedDEK,
    required String ivDEK,
    required String ivFile,
    required String macDEK,
    required String macFile,
    required String senderPublicKey,
    required String signature,
    String? dossierId,
    String? organisationId,
    String? natureLibelle,
    String? visibility,
    String? visibilityRoles,
    String? initialAccessesJson,
  }) async {
    final token = await _authService.getAccessToken();
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$_baseUrl/documents'),
    );

    request.headers.addAll({
      if (token != null) 'Authorization': 'Bearer $token',
    });

    request.files.add(
      http.MultipartFile.fromBytes('file', fileBytes, filename: fileName),
    );

    request.fields.addAll({
      'encryptedDEK': encryptedDEK,
      'ivDEK': ivDEK,
      'ivFile': ivFile,
      'macDEK': macDEK,
      'macFile': macFile,
      'senderPublicKey': senderPublicKey,
      'signature': signature,
    });

    if (nature != null) request.fields['nature'] = nature;
    if (natureLibelle != null && natureLibelle.isNotEmpty) {
      request.fields['natureLibelle'] = natureLibelle;
    }
    if (dossierId != null && dossierId.isNotEmpty) {
      request.fields['dossierId'] = dossierId;
    }
    if (organisationId != null && organisationId.isNotEmpty) {
      request.fields['organisationId'] = organisationId;
    }
    if (visibility != null && visibility.isNotEmpty) {
      request.fields['visibility'] = visibility;
    }
    if (visibilityRoles != null && visibilityRoles.isNotEmpty) {
      request.fields['visibilityRoles'] = visibilityRoles;
    }
    if (initialAccessesJson != null && initialAccessesJson.isNotEmpty) {
      request.fields['initialAccesses'] = initialAccessesJson;
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode != 201) {
      throw Exception(
        _extractMessage(
          response,
          fallback: 'Erreur lors du televersement du document',
        ),
      );
    }
  }

  Future<Uint8List> downloadDocument(String id) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$_baseUrl/documents/$id'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du telechargement du document',
      ),
    );
  }

  Future<Uint8List> downloadDocumentForExport(String id) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$_baseUrl/documents/$id/download'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du telechargement du document',
      ),
    );
  }

  Future<void> shareWithUser({
    required String documentId,
    required String recipientId,
    required String encryptedDEKForUserBase64,
    required String ivDEKBase64,
    required String macDEKBase64,
    required String senderPublicKeyBase64,
    required String permission,
  }) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$_baseUrl/sharing/user'),
      headers: headers,
      body: jsonEncode({
        'documentId': documentId,
        'recipientId': recipientId,
        'encryptedDEKForUserBase64': encryptedDEKForUserBase64,
        'ivDEKBase64': ivDEKBase64,
        'macDEKBase64': macDEKBase64,
        'senderPublicKeyBase64': senderPublicKeyBase64,
        'permission': permission,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(response, fallback: 'Erreur lors du partage'),
      );
    }
  }

  Future<List<dynamic>> listDocumentAccess({required String documentId}) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$_baseUrl/sharing/document/$documentId/access'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response)) as List<dynamic>;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des accès du document',
      ),
    );
  }

  Future<void> revokeDocumentAccess({
    required String documentId,
    required String recipientId,
  }) async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$_baseUrl/sharing/document/$documentId/access/$recipientId'),
      headers: headers,
    );
    if (response.statusCode != 204) {
      throw Exception(
        _extractMessage(
          response,
          fallback: 'Erreur lors de la suppression de l’accès',
        ),
      );
    }
  }

  Future<Map<String, dynamic>> createSharingLink({
    required String documentId,
    required String token,
    required String encryptedDEKForLinkBase64,
    DateTime? expiration,
    int? maxAccess,
    bool allowDownload = true,
  }) async {
    final headers = await _getHeaders();
    final payload = <String, dynamic>{
      'documentId': documentId,
      'token': token,
      'encryptedDEKForLinkBase64': encryptedDEKForLinkBase64,
      'expiration': expiration?.toIso8601String(),
      'maxAccess': maxAccess,
      'allowDownload': allowDownload,
    }..removeWhere((key, value) => value == null);

    final response = await http.post(
      Uri.parse('$_baseUrl/sharing/link'),
      headers: headers,
      body: jsonEncode(payload),
    );

    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response));
    }
    throw Exception(
      _extractMessage(response, fallback: 'Erreur lors de la creation du lien'),
    );
  }

  Future<List<Dossier>> getDossiersByOrganisation(
    String organisationId, {
    String? parentId,
    bool mineOnly = false,
  }) async {
    final headers = await _getHeaders();
    final params = <String, String>{if (mineOnly) 'mineOnly': 'true'};
    if (parentId != null) params['parentId'] = parentId;
    final url = Uri.parse(
      '$_baseUrl/dossiers/organisation/$organisationId',
    ).replace(queryParameters: params.isEmpty ? null : params);

    final response = await http.get(url, headers: headers);

    if (response.statusCode == 200) {
      final body = jsonDecode(_decodeBody(response)) as List<dynamic>;
      return body.map((e) => Dossier.fromJson(e)).toList();
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des dossiers de l organisation',
      ),
    );
  }

  Future<List<Document>> getDocumentsByOrganisation(
    String organisationId, {
    String? dossierId,
    bool mineOnly = false,
  }) async {
    final headers = await _getHeaders();
    final params = <String, String>{if (mineOnly) 'mineOnly': 'true'};
    if (dossierId != null) params['dossierId'] = dossierId;
    final url = Uri.parse(
      '$_baseUrl/documents/organisation/$organisationId',
    ).replace(queryParameters: params.isEmpty ? null : params);

    final response = await http.get(url, headers: headers);

    if (response.statusCode == 200) {
      final body = jsonDecode(_decodeBody(response)) as List<dynamic>;
      return body.map((e) => Document.fromJson(e)).toList();
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des documents de l organisation',
      ),
    );
  }

  Future<List<dynamic>> getOrganisationMembers(String organisationId) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$_baseUrl/organisations/$organisationId/members'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response)) as List<dynamic>;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des membres',
      ),
    );
  }

  Future<Map<String, dynamic>> getOrganisationMemberProfile({
    required String organisationId,
    required String userId,
  }) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse(
        '$_baseUrl/organisations/$organisationId/members/$userId/profile',
      ),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response)) as Map<String, dynamic>;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement du profil membre',
      ),
    );
  }

  Future<void> inviteMember({
    required String organisationId,
    required String email,
    required String nomComplet,
    required String role,
  }) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$_baseUrl/organisations/$organisationId/invite'),
      headers: headers,
      body: jsonEncode({
        'email': email,
        'nomComplet': nomComplet,
        'roleNom': role,
      }),
    );

    if (response.statusCode != 201) {
      throw Exception(
        _extractMessage(response, fallback: 'Erreur lors de l invitation'),
      );
    }
  }

  Future<void> resendInvitation({
    required String organisationId,
    required String membreId,
  }) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse(
        '$_baseUrl/organisations/$organisationId/members/$membreId/resend-invitation',
      ),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(
          response,
          fallback: 'Erreur lors du renvoi de l invitation',
        ),
      );
    }
  }

  Future<void> updateOrganisationMemberRole({
    required String organisationId,
    required String userId,
    required String roleNom,
  }) async {
    final headers = await _getHeaders();
    final response = await http.patch(
      Uri.parse('$_baseUrl/organisations/$organisationId/members/$userId/role'),
      headers: headers,
      body: jsonEncode({'roleNom': roleNom}),
    );
    if (response.statusCode != 204) {
      throw Exception(
        _extractMessage(response, fallback: 'Mise a jour du role impossible'),
      );
    }
  }

  Future<void> removeOrganisationMember({
    required String organisationId,
    required String userId,
  }) async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$_baseUrl/organisations/$organisationId/members/$userId'),
      headers: headers,
    );
    if (response.statusCode != 204) {
      throw Exception(
        _extractMessage(response, fallback: 'Retrait du membre impossible'),
      );
    }
  }

  Future<void> shareDossierWithUser({
    required String dossierId,
    required String recipientId,
    String permission = 'READ',
    bool inheritance = true,
  }) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$_baseUrl/sharing/dossier/user'),
      headers: headers,
      body: jsonEncode({
        'dossierId': dossierId,
        'recipientId': recipientId,
        'permission': permission,
        'inheritance': inheritance,
      }),
    );
    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(response, fallback: 'Partage du dossier impossible'),
      );
    }
  }

  Future<List<dynamic>> listDossierAccess(String dossierId) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$_baseUrl/sharing/dossier/$dossierId/access'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response)) as List<dynamic>;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Lecture des accès dossier impossible',
      ),
    );
  }

  Future<void> revokeDossierAccess({
    required String dossierId,
    required String recipientId,
  }) async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$_baseUrl/sharing/dossier/$dossierId/access/$recipientId'),
      headers: headers,
    );
    if (response.statusCode != 204) {
      throw Exception(
        _extractMessage(response, fallback: 'Révocation impossible'),
      );
    }
  }

  Future<Document> accessByLink(String token) async {
    final response = await http.get(Uri.parse('$_baseUrl/sharing/link/$token'));

    if (response.statusCode == 200) {
      return Document.fromJson(jsonDecode(_decodeBody(response)));
    }
    throw Exception(
      _extractMessage(response, fallback: 'Lien invalide ou expire'),
    );
  }

  Future<Uint8List> downloadDocumentPublic(
    String documentId,
    String token,
  ) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/sharing/link/$token/download'),
    );

    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du telechargement public',
      ),
    );
  }

  Future<Uint8List> viewDocumentPublic(String documentId, String token) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/sharing/link/$token/content'),
    );

    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors de la consultation publique',
      ),
    );
  }

  /// [organisationId] null = coffre personnel uniquement ; sinon audit organisation (selon rôle).
  /// [memberUserId] réservé aux admins / gestionnaires : journal d’un membre précis.
  Future<List<Map<String, dynamic>>> getJournal({
    String? organisationId,
    String? memberUserId,
  }) async {
    final headers = await _getHeaders();
    final params = <String, String>{};
    if (organisationId != null && organisationId.isNotEmpty) {
      params['organisationId'] = organisationId;
    }
    if (memberUserId != null && memberUserId.isNotEmpty) {
      params['memberUserId'] = memberUserId;
    }
    final uri = Uri.parse(
      '$_baseUrl/journal',
    ).replace(queryParameters: params.isEmpty ? null : params);
    final response = await http.get(uri, headers: headers);

    if (response.statusCode == 200) {
      return List<Map<String, dynamic>>.from(jsonDecode(_decodeBody(response)));
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement du journal',
      ),
    );
  }

  Future<void> patchUserSecurity(Map<String, dynamic> body) async {
    final headers = await _getHeaders();
    final response = await http.patch(
      Uri.parse('$_baseUrl/users/me/security'),
      headers: headers,
      body: jsonEncode(body),
    );
    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(response, fallback: 'Mise a jour securite impossible'),
      );
    }
  }

  Future<void> putUserAvatar(String avatarBase64) async {
    final headers = await _getHeaders();
    final response = await http.put(
      Uri.parse('$_baseUrl/users/me/avatar'),
      headers: headers,
      body: jsonEncode({'avatarBase64': avatarBase64}),
    );
    if (response.statusCode != 204) {
      throw Exception(
        _extractMessage(response, fallback: 'Photo de profil impossible'),
      );
    }
  }

  Future<void> deleteUserAvatar() async {
    final headers = await _getHeaders();
    final response = await http.delete(
      Uri.parse('$_baseUrl/users/me/avatar'),
      headers: headers,
    );
    if (response.statusCode != 204) {
      throw Exception(
        _extractMessage(response, fallback: 'Suppression photo impossible'),
      );
    }
  }

  Future<void> requestPasswordReset(String email) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/account-recovery/forgot-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(response, fallback: 'Erreur lors de la demande'),
      );
    }
  }

  Future<String> validateResetToken(String token) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/account-recovery/validate-token?token=$token'),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(_decodeBody(response)) as Map<String, dynamic>;
      return data['email'] as String;
    }
    throw Exception(
      _extractMessage(response, fallback: 'Token invalide ou expire'),
    );
  }

  Future<String> validateInvitationToken(String token) async {
    final response = await http.get(
      Uri.parse('$_baseUrl/invitations/validate?token=$token'),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(_decodeBody(response)) as Map<String, dynamic>;
      final success = data['success'] as bool?;
      if (success == true) {
        final email = data['email'];
        if (email is String && email.isNotEmpty) {
          return email;
        }
      }
    }
    throw Exception(
      _extractMessage(response, fallback: 'Invitation invalide ou expirée'),
    );
  }

  Future<void> acceptInvitation(String token, String newPassword) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/invitations/accept'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'token': token, 'newPassword': newPassword}),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(
          response,
          fallback: 'Impossible d accepter l invitation',
        ),
      );
    }
  }

  Future<void> requestNewInvitationLink(String email) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/invitations/request-new'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email}),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(
          response,
          fallback: 'Erreur lors de la demande de nouveau lien',
        ),
      );
    }
  }

  Future<void> resetPassword(String token, String newPassword) async {
    final response = await http.post(
      Uri.parse('$_baseUrl/account-recovery/reset-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'token': token, 'newPassword': newPassword}),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(
          response,
          fallback: 'Erreur lors de la reinitialisation',
        ),
      );
    }
  }

  Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$_baseUrl/auth/change-password'),
      headers: headers,
      body: jsonEncode({
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        _extractMessage(
          response,
          fallback: 'Erreur lors du changement de mot de passe',
        ),
      );
    }
  }

  Future<Map<String, dynamic>> getDashboardStats({
    String? organisationId,
    required String utilisateurId,
    bool mineOnly = false,
  }) async {
    final headers = await _getHeaders();
    final params = <String, String>{'utilisateurId': utilisateurId};
    if (organisationId != null) params['organisationId'] = organisationId;
    if (mineOnly) params['mineOnly'] = 'true';
    final url = Uri.parse(
      '$_baseUrl/stats/dashboard',
    ).replace(queryParameters: params);

    final response = await http.get(url, headers: headers);

    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response));
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des statistiques',
      ),
    );
  }

  Future<List<dynamic>> getDiscussions(String organisationId) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$_baseUrl/organisations/$organisationId/discussions'),
      headers: headers,
    );
    if (response.statusCode == 200) {
      return jsonDecode(_decodeBody(response));
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des discussions',
      ),
    );
  }

  Future<dynamic> createDiscussion({
    required String organisationId,
    required String titre,
    List<Map<String, dynamic>>? membresInitiaux,
  }) async {
    final headers = await _getHeaders();
    final body = <String, dynamic>{
      'titre': titre,
      'membresInitiaux': membresInitiaux,
    };
    final response = await http.post(
      Uri.parse('$_baseUrl/organisations/$organisationId/discussions'),
      headers: headers,
      body: jsonEncode(body),
    );
    if (response.statusCode == 201) {
      return jsonDecode(_decodeBody(response));
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors de la création de la discussion',
      ),
    );
  }

  Future<List<dynamic>> getMessages(
    String organisationId,
    String discussionId, {
    int page = 0,
    int size = 20,
  }) async {
    final headers = await _getHeaders();
    final url = Uri.parse(
      '$_baseUrl/organisations/$organisationId/discussions/$discussionId/messages',
    ).replace(queryParameters: {'page': '$page', 'size': '$size'});
    final response = await http.get(url, headers: headers);
    if (response.statusCode == 200) {
      final data = jsonDecode(_decodeBody(response));
      return data['content'] as List<dynamic>;
    }
    throw Exception(
      _extractMessage(
        response,
        fallback: 'Erreur lors du chargement des messages',
      ),
    );
  }

  Future<dynamic> sendMessage(
    String organisationId,
    String discussionId, {
    required String contenuChiffre,
    required String nonce,
    required String tagMac,
    required String signatureEd25519,
  }) async {
    final headers = await _getHeaders();
    final body = <String, dynamic>{
      'contenuChiffre': contenuChiffre,
      'nonce': nonce,
      'tagMac': tagMac,
      'signatureEd25519': signatureEd25519,
    };
    final response = await http.post(
      Uri.parse(
        '$_baseUrl/organisations/$organisationId/discussions/$discussionId/messages',
      ),
      headers: headers,
      body: jsonEncode(body),
    );
    if (response.statusCode == 201) {
      return jsonDecode(_decodeBody(response));
    }
    throw Exception(
      _extractMessage(response, fallback: 'Erreur lors de l\'envoi du message'),
    );
  }
}
