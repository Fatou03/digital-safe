import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/user_provider.dart';

/// Politique stricte en organisation ; en individuel suit [UserProvider.securityPrefs].
/// Bloque raccourcis copier/coller/couper (mesure d'appoint — pas une garantie absolue sur Web).
class SecurityPolicyScope extends StatelessWidget {
  const SecurityPolicyScope({super.key, required this.child});

  final Widget child;

  static bool _strictFor(BuildContext context) {
    final u = Provider.of<UserProvider>(context, listen: true);
    return u.effectiveStrictSecurity;
  }

  @override
  Widget build(BuildContext context) {
    final strict = _strictFor(context);
    if (!strict) {
      return child;
    }
    return Focus(
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        final hw = HardwareKeyboard.instance;
        final ctrl = hw.isControlPressed || hw.isMetaPressed;
        if (!ctrl) {
          return KeyEventResult.ignored;
        }
        final k = event.logicalKey;
        if (k == LogicalKeyboardKey.keyC ||
            k == LogicalKeyboardKey.keyV ||
            k == LogicalKeyboardKey.keyX) {
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}
