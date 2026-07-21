import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Implémentation Web/Desktop de la protection d'écran
/// Utilise CSS et JavaScript pour empêcher captures et sélection
/// NOTE: Les protections CSS/JS sont injectées dans web/index.html

Future<void> coffreScreenProtectorInit() async {
  if (!kIsWeb) return;
  
  // Injecter les protections via JavaScript
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
}

Future<void> coffreApplyScreenProtection({required bool enable}) async {
  if (!kIsWeb) return;
  
  if (enable) {
    // Activer la protection
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  } else {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
}
