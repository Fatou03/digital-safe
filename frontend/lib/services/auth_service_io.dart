import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:openid_client/openid_client_io.dart';
import '../config/api_config.dart';

class AuthServiceImpl {
  static const String _issuer = 'http://localhost:8084/realms/coffre-fort';
  static const String _clientId = 'coffre-api-client';
  static const List<String> _scopes = ['openid', 'profile', 'email'];

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  Future<void>? _refreshFuture;

  Future<void> login() async {
    final issuer = await Issuer.discover(Uri.parse(_issuer));
    final client = Client(issuer, _clientId);
    final authenticator = Authenticator(client, scopes: _scopes, port: 4000);
    final credential = await authenticator.authorize();

    final tokenResponse = await credential.getTokenResponse();
    await _storage.write(key: 'access_token', value: tokenResponse.accessToken);
    await _storage.write(
      key: 'id_token',
      value: tokenResponse.idToken.toString(),
    );
    if (tokenResponse.refreshToken != null) {
      await _storage.write(
        key: 'refresh_token',
        value: tokenResponse.refreshToken,
      );
    }
  }

  Future<void> loginWithPassword({
    required String username,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/login/password'),
      headers: {'Content-Type': 'application/json; charset=utf-8'},
      body: jsonEncode({'username': username.trim(), 'password': password}),
    );

    if (response.statusCode != 200) {
      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      await _storage.write(key: 'last_auth_error', value: body);
      String message = body.trim().isEmpty
          ? 'Connexion refusée (HTTP ${response.statusCode})'
          : body;
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map) {
          final desc = decoded['message'] ?? decoded['error_description'];
          if (desc is String && desc.trim().isNotEmpty) {
            message = desc.trim();
          }
        }
      } catch (_) {}
      throw Exception(message);
    }

    final json =
        jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true))
            as Map<String, dynamic>;
    final accessToken = json['access_token'] as String?;
    final idToken = json['id_token'] as String?;
    final refreshToken = json['refresh_token'] as String?;

    if (accessToken != null) {
      await _storage.write(key: 'access_token', value: accessToken);
    }
    if (idToken != null) {
      await _storage.write(key: 'id_token', value: idToken);
    }
    if (refreshToken != null) {
      await _storage.write(key: 'refresh_token', value: refreshToken);
    }
  }

  Future<String?> getAccessToken() async {
    final token = await _storage.read(key: 'access_token');
    if (token == null || token.isEmpty) {
      return null;
    }
    if (_isTokenExpiringSoon(token)) {
      try {
        await refreshSession();
      } catch (e) {
        // If refresh fails, return the old token anyway and let the API call fail with 401
        // This allows the app to handle the error properly
        // ignore: avoid_print
        print('[WARN] Token refresh failed, using existing token: $e');
      }
    }
    return _storage.read(key: 'access_token');
  }

  Future<String?> getLastAuthError() async {
    return _storage.read(key: 'last_auth_error');
  }

  Future<void> refreshSession() async {
    final refreshToken = await _storage.read(key: 'refresh_token');
    if (refreshToken == null || refreshToken.isEmpty) {
      return;
    }
    if (_refreshFuture != null) {
      return _refreshFuture!;
    }
    _refreshFuture = _refreshWithToken(refreshToken);
    try {
      await _refreshFuture;
    } finally {
      _refreshFuture = null;
    }
  }

  Future<void> _refreshWithToken(String refreshToken) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/refresh'),
      headers: {'Content-Type': 'application/json; charset=utf-8'},
      body: jsonEncode({'refreshToken': refreshToken}),
    );

    if (response.statusCode != 200) {
      await logout();
      return;
    }

    final json =
        jsonDecode(utf8.decode(response.bodyBytes, allowMalformed: true))
            as Map<String, dynamic>;
    final accessToken = json['access_token'] as String?;
    final idToken = json['id_token'] as String?;
    final newRefreshToken = json['refresh_token'] as String?;

    if (accessToken != null && accessToken.isNotEmpty) {
      await _storage.write(key: 'access_token', value: accessToken);
    }
    if (idToken != null && idToken.isNotEmpty) {
      await _storage.write(key: 'id_token', value: idToken);
    }
    if (newRefreshToken != null && newRefreshToken.isNotEmpty) {
      await _storage.write(key: 'refresh_token', value: newRefreshToken);
    }
  }

  bool _isTokenExpiringSoon(String token) {
    try {
      final parts = token.split('.');
      if (parts.length < 2) return false;
      final payloadRaw = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final payload = jsonDecode(payloadRaw);
      if (payload is! Map) return false;
      final exp = payload['exp'];
      if (exp is! int) return false;
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(
        exp * 1000,
        isUtc: true,
      );
      return expiresAt.isBefore(
        DateTime.now().toUtc().add(const Duration(seconds: 60)),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> logout() async {
    final refreshToken = await _storage.read(key: 'refresh_token');
    if (refreshToken != null && refreshToken.isNotEmpty) {
      try {
        await http.post(
          Uri.parse('${ApiConfig.baseUrl}/auth/logout'),
          headers: {'Content-Type': 'application/json; charset=utf-8'},
          body: jsonEncode({'refreshToken': refreshToken}),
        );
      } catch (_) {}
    }
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'id_token');
    await _storage.delete(key: 'refresh_token');
    await _storage.delete(key: 'last_auth_error');
  }

  Future<bool> isAuthenticated() async {
    return await getAccessToken() != null;
  }
}
