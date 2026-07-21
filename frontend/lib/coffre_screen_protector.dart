import 'coffre_screen_protector_stub.dart'
    if (dart.library.io) 'coffre_screen_protector_io.dart'
    if (dart.library.html) 'coffre_screen_protector_web.dart' as impl;

/// Réduit captures d'écran / enregistrement sur Android, iOS, Web et Desktop.
/// - Mobile: FLAG_SECURE (Android) / no screenshot (iOS)
/// - Web: CSS + JavaScript (désactive clic droit, raccourcis, sélection)
/// - Desktop: Mode immersif + protections similaires au Web
Future<void> coffreInitScreenProtection() => impl.coffreScreenProtectorInit();

Future<void> coffreApplyScreenProtection({required bool enable}) =>
    impl.coffreApplyScreenProtection(enable: enable);
