import 'package:flutter/foundation.dart';

/// URL de base de l'API Spring (sans slash final).
class ApiConfig {
  ApiConfig._();

  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static const String _desktopBaseUrl = 'http://localhost:8082/api';

  // Adresse IPv4 du PC sur le Wi-Fi local. Android/iOS ne peuvent pas utiliser
  // localhost pour joindre le backend lance sur le PC.
  static const String _mobileDevBaseUrl = 'http://192.168.1.25:8082/api';

  static String get baseUrl {
    final configured = _configuredBaseUrl.trim();
    if (configured.isNotEmpty) {
      return _withoutTrailingSlash(configured);
    }

    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      return _mobileDevBaseUrl;
    }

    return _desktopBaseUrl;
  }

  static String _withoutTrailingSlash(String value) {
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }
}
