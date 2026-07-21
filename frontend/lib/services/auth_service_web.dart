import 'dart:convert';
import 'dart:js_interop';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:openid_client/openid_client.dart';
import 'package:web/web.dart' as web hide Credential, Client;

import '../config/api_config.dart';

class AuthServiceImpl {
  static const String _issuer = 'http://localhost:8084/realms/coffre-fort';
  static const String _clientId = 'coffre-api-client';
  static const List<String> _scopes = ['openid', 'profile', 'email'];
  static const String _oauthStateKey = 'coffre_oauth_state';
  static const String _pkceVerifierKey = 'coffre_pkce_verifier';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  Future<void>? _refreshFuture;

  Future<Issuer> _discoverIssuer() async {
    return Issuer.discover(
      Uri.parse(_issuer),
    ).timeout(const Duration(seconds: 8));
  }

  /// Meme redirect_uri a l'authorize et au token : origine + chemin, sans query ni fragment.
  /// Le chemin vide est normalise en `/` pour correspondre a Keycloak.
  Uri _redirectUri() {
    final raw = Uri.parse(web.window.location.href).removeFragment();
    final path = raw.path.isEmpty ? '/' : raw.path;
    return Uri(
      scheme: raw.scheme,
      host: raw.host,
      port: raw.hasPort ? raw.port : null,
      path: path,
    );
  }

  String _randomPkceVerifier() {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final r = Random.secure();
    return List.generate(64, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> _persistTokenMap(Map<String, dynamic> json) async {
    final accessToken = json['access_token'] as String?;
    final idToken = json['id_token'];
    final refreshToken = json['refresh_token'] as String?;

    if (accessToken != null && accessToken.isNotEmpty) {
      await _storage.write(key: 'access_token', value: accessToken);
    }
    if (idToken != null) {
      await _storage.write(key: 'id_token', value: idToken.toString());
    }
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: 'refresh_token', value: refreshToken);
    }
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

    final raw = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode != 200) {
      await _storage.write(key: 'last_auth_error', value: raw);
      await logout();
      return;
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      await logout();
      return;
    }
    await _persistTokenMap(decoded);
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

  /// Echange le code via l'API Spring (pas depuis le navigateur : evite CORS sur /token Keycloak).
  Future<bool> _consumeAuthorizationCodeFromQuery() async {
    final page = Uri.parse(web.window.location.href);
    final q = page.queryParameters;

    if (q.containsKey('error')) {
      final error = q['error'];
      final desc = q['error_description'];
      if (error != null || desc != null) {
        await _storage.write(
          key: 'last_auth_error',
          value: [
            error,
            desc,
          ].where((e) => e != null && e.isNotEmpty).join(' - '),
        );
      }
      web.window.localStorage.removeItem(_oauthStateKey);
      web.window.localStorage.removeItem(_pkceVerifierKey);
      web.window.history.replaceState(''.toJS, '', _redirectUri().toString());
      return false;
    }

    final code = q['code'];
    final returnedState = q['state'];
    if (code == null ||
        code.isEmpty ||
        returnedState == null ||
        returnedState.isEmpty) {
      return false;
    }

    final storedState = web.window.localStorage.getItem(_oauthStateKey);
    final storedVerifier = web.window.localStorage.getItem(_pkceVerifierKey);
    if (storedState == null ||
        storedState.isEmpty ||
        storedVerifier == null ||
        storedVerifier.isEmpty) {
      return false;
    }
    if (returnedState != storedState) {
      return false;
    }

    final redirect = _redirectUri().toString();
    try {
      final resp = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/auth/oauth/token'),
        headers: {'Content-Type': 'application/json; charset=utf-8'},
        body: jsonEncode({
          'code': code,
          'redirectUri': redirect,
          'codeVerifier': storedVerifier,
        }),
      );

      if (resp.statusCode != 200) {
        await _storage.write(
          key: 'last_auth_error',
          value: utf8.decode(resp.bodyBytes, allowMalformed: true),
        );
        return false;
      }

      final decoded = jsonDecode(
        utf8.decode(resp.bodyBytes, allowMalformed: true),
      );
      if (decoded is! Map<String, dynamic>) return false;
      final json = decoded;
      if (json['access_token'] == null) return false;

      await _persistTokenMap(json);
    } catch (e) {
      await _storage.write(key: 'last_auth_error', value: e.toString());
      return false;
    } finally {
      web.window.localStorage.removeItem(_oauthStateKey);
      web.window.localStorage.removeItem(_pkceVerifierKey);
      web.window.history.replaceState(''.toJS, '', _redirectUri().toString());
    }

    return true;
  }

  Future<bool> _consumeFragmentTokensIfPresent() async {
    final fragmentParams = Uri(query: Uri.base.fragment).queryParameters;

    if (fragmentParams.containsKey('error')) {
      final error = fragmentParams['error'];
      final desc = fragmentParams['error_description'];
      if (error != null || desc != null) {
        await _storage.write(
          key: 'last_auth_error',
          value: [
            error,
            desc,
          ].where((e) => e != null && e.isNotEmpty).join(' - '),
        );
      }
      return false;
    }

    final hasToken =
        fragmentParams.containsKey('access_token') ||
        fragmentParams.containsKey('id_token');
    if (!hasToken) return false;

    final accessToken = fragmentParams['access_token'];
    final idToken = fragmentParams['id_token'];
    final refreshToken = fragmentParams['refresh_token'];

    if (accessToken != null && accessToken.isNotEmpty) {
      await _storage.write(key: 'access_token', value: accessToken);
    }
    if (idToken != null && idToken.isNotEmpty) {
      await _storage.write(key: 'id_token', value: idToken);
    }
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: 'refresh_token', value: refreshToken);
    }

    final stored =
        accessToken != null || idToken != null || refreshToken != null;
    if (stored) {
      web.window.history.replaceState(''.toJS, '', _redirectUri().toString());
    }
    return stored;
  }

  Future<void> login() async {
    if (await _consumeAuthorizationCodeFromQuery()) return;
    if (await _consumeFragmentTokensIfPresent()) return;

    final issuer = await _discoverIssuer();
    final client = Client(issuer, _clientId);
    final verifier = _randomPkceVerifier();
    final flow = Flow.authorizationCodeWithPKCE(
      client,
      prompt: 'login',
      scopes: _scopes,
      codeVerifier: verifier,
    );
    flow.redirectUri = _redirectUri();

    web.window.localStorage.setItem(_oauthStateKey, flow.state);
    web.window.localStorage.setItem(_pkceVerifierKey, verifier);
    web.window.location.href = flow.authenticationUri.toString();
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

    final raw = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode != 200) {
      await _storage.write(key: 'last_auth_error', value: raw);
      String message = raw.trim().isEmpty
          ? 'Connexion refusée (HTTP ${response.statusCode})'
          : raw;
      try {
        final err = jsonDecode(raw);
        if (err is Map && err['message'] is String) {
          message = err['message'] as String;
        }
      } catch (_) {}
      throw Exception(message);
    }

    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Reponse de connexion invalide');
    }
    await _persistTokenMap(decoded);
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
        // ignore: avoid_print
        print('[WARN] Token refresh failed, using existing token: $e');
      }
    }
    return _storage.read(key: 'access_token');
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
    web.window.localStorage.removeItem(_oauthStateKey);
    web.window.localStorage.removeItem(_pkceVerifierKey);
  }

  Future<bool> isAuthenticated() async {
    if (await getAccessToken() != null) {
      return true;
    }
    if (await _consumeAuthorizationCodeFromQuery()) return true;
    return _consumeFragmentTokensIfPresent();
  }
}
