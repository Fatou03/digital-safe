import 'auth_service_io.dart'
    if (dart.library.html) 'auth_service_web.dart'
    as impl;

class AuthService {
  final impl.AuthServiceImpl _inner = impl.AuthServiceImpl();

  Future<void> login() async {
    await _inner.login();
  }

  Future<void> loginWithPassword({
    required String username,
    required String password,
  }) async {
    await _inner.loginWithPassword(username: username, password: password);
  }

  Future<String?> getAccessToken() async {
    return _inner.getAccessToken();
  }

  Future<void> refreshSession() async {
    await _inner.refreshSession();
  }

  Future<void> logout() async {
    await _inner.logout();
  }

  Future<bool> isAuthenticated() async {
    return _inner.isAuthenticated();
  }

  Future<String?> getLastAuthError() async {
    return _inner.getLastAuthError();
  }
}
