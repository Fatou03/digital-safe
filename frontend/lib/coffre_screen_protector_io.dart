import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:screen_protector/screen_protector.dart';

Future<void> coffreScreenProtectorInit() async {
  // Activer la protection anti-capture par defaut sur mobile
  await coffreApplyScreenProtection(enable: true);
}

Future<void> coffreApplyScreenProtection({required bool enable}) async {
  if (kIsWeb) {
    return;
  }
  if (!Platform.isAndroid && !Platform.isIOS) {
    return;
  }
  try {
    if (enable) {
      await ScreenProtector.protectDataLeakageOn();
    } else {
      await ScreenProtector.protectDataLeakageOff();
    }
  } catch (_) {}
}
