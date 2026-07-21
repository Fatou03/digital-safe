import 'package:flutter/material.dart';
import '../services/auth_service.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();
  bool _isAuthenticated = false;
  bool _isLoading = true;

  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;

  AuthProvider({bool autoCheck = true}) {
    if (autoCheck) {
      checkAuth();
    } else {
      _isLoading = false;
    }
  }

  Future<void> checkAuth() async {
    _isLoading = true;
    notifyListeners();
    try {
      _isAuthenticated = await _authService.isAuthenticated();
    } catch (_) {
      _isAuthenticated = false;
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> login() async {
    try {
      await _authService.login();
      _isAuthenticated = await _authService.isAuthenticated();
      if (!_isAuthenticated) {
        final err = await _authService.getLastAuthError();
        throw Exception(err?.trim().isNotEmpty == true ? err : 'Connexion impossible');
      }
      notifyListeners();
    } catch (e) {
      _isAuthenticated = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> loginWithPassword({
    required String username,
    required String password,
  }) async {
    try {
      await _authService.loginWithPassword(username: username, password: password);
      _isAuthenticated = await _authService.isAuthenticated();
      if (!_isAuthenticated) {
        final err = await _authService.getLastAuthError();
        throw Exception(err?.trim().isNotEmpty == true ? err : 'Identifiants invalides');
      }
      notifyListeners();
    } catch (e) {
      _isAuthenticated = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> logout() async {
    await _authService.logout();
    _isAuthenticated = false;
    notifyListeners();
  }

  /// Vérifie le mot de passe pour le déverrouillage
  /// Retourne true si le mot de passe est correct
  Future<bool> verifyPassword({
    required String username,
    required String password,
  }) async {
    try {
      // Essayer de se connecter avec le mot de passe
      await _authService.loginWithPassword(
        username: username,
        password: password,
      );
      
      // Si on arrive ici, le mot de passe est correct
      return true;
    } catch (e) {
      // Mot de passe incorrect
      return false;
    }
  }
}
