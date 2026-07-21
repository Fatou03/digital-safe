import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Texte NON sélectionnable pour protéger les données sensibles.
/// Désactive: copie, couper, coller, sélection.
class SecureText extends StatelessWidget {
  const SecureText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return SelectableText(
      data,
      style: style,
      textAlign: textAlign,
      maxLines: maxLines,
      showCursor: false,
      // Désactiver le menu contextuel (copier/coller)
      contextMenuBuilder: (context, editableTextState) {
        return const SizedBox.shrink(); // Menu vide = pas d'options
      },
      enableInteractiveSelection: false, // ❌ PAS DE SÉLECTION
    );
  }
}

/// Widget qui désactive le copier-coller pour tous ses enfants
class NoCopyZone extends StatelessWidget {
  const NoCopyZone({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: <LogicalKeySet, Intent>{
        // Désactiver Ctrl+C
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyC):
            const DoNothingAndStopPropagationIntent(),
        // Désactiver Ctrl+V
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyV):
            const DoNothingAndStopPropagationIntent(),
        // Désactiver Ctrl+X
        LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyX):
            const DoNothingAndStopPropagationIntent(),
      },
      child: child,
    );
  }
}
