import 'dart:math';

import 'package:flutter/material.dart';

/// Filigrane dynamique avec traçabilité complète (user, timestamp, document)
/// Opacité réduite pour meilleure esthétique (0.025)
/// Espacement augmenté pour moins de densité (300x300)
/// Police légère pour un rendu plus élégant
class ConfidentialWatermark extends StatelessWidget {
  const ConfidentialWatermark({
    super.key,
    required this.label,
    this.userEmail,
    this.organisationName,
    this.opacity = 0.025, // Réduit de 0.12 à 0.025 pour être plus discret
  });

  final String label; // Nom du document
  final String? userEmail; // Email de l'utilisateur
  final String? organisationName; // Nom de l'organisation
  final double opacity;

  @override
  Widget build(BuildContext context) {
    if (label.isEmpty) {
      return const SizedBox.shrink();
    }
    
    // Construire le label complet avec informations de traçabilité
    final now = DateTime.now();
    final timestamp = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    
    String fullLabel = 'CONFIDENTIEL';
    if (userEmail != null && userEmail!.isNotEmpty) {
      fullLabel += ' · $userEmail';
    }
    if (organisationName != null && organisationName!.isNotEmpty) {
      fullLabel += ' · $organisationName';
    }
    fullLabel += ' · $timestamp · $label';
    
    // Offset aléatoire pour empêcher le crop
    final randomOffset = Random().nextInt(50);
    
    return IgnorePointer(
      child: CustomPaint(
        painter: _DiagonalWatermarkPainter(
          label: fullLabel,
          opacity: opacity,
          color: Theme.of(context).colorScheme.primary,
          randomOffset: randomOffset.toDouble(),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _DiagonalWatermarkPainter extends CustomPainter {
  _DiagonalWatermarkPainter({
    required this.label,
    required this.opacity,
    required this.color,
    this.randomOffset = 0.0,
  });

  final String label;
  final double opacity;
  final Color color;
  final double randomOffset; // Offset aléatoire pour empêcher le crop

  @override
  void paint(Canvas canvas, Size size) {
    final textStyle = TextStyle(
      color: color.withValues(alpha: opacity),
      fontSize: 11, // Réduit de 13 à 11 pour plus d'élégance
      fontWeight: FontWeight.w300, // Police très légère (Thin)
      fontStyle: FontStyle.italic, // Style italique pour meilleur rendu
      letterSpacing: 0.5, // Espacement léger entre les lettres
    );
    final stepX = 300.0; // Augmenté de 320 à 300
    final stepY = 300.0; // Augmenté de 110 à 300 (beaucoup plus espacé)
    for (var y = -size.height + randomOffset; y < size.height * 1.5; y += stepY) {
      for (var x = -size.width + randomOffset; x < size.width * 1.5; x += stepX) {
        final tp = TextPainter(
          text: TextSpan(text: label, style: textStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(-0.45);
        tp.paint(canvas, Offset.zero);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DiagonalWatermarkPainter oldDelegate) {
    return oldDelegate.label != label ||
        oldDelegate.opacity != opacity ||
        oldDelegate.color != color ||
        oldDelegate.randomOffset != randomOffset;
  }
}
