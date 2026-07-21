import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

const _kKey = 'coffre_custom_nature_labels';

/// Libellés « Autre » ajoutés par l'utilisateur (persistés localement).
class CustomNatureStore {
  static Future<List<String>> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> add(String label) async {
    final t = label.trim();
    if (t.isEmpty || t.length > 120) return;
    final p = await SharedPreferences.getInstance();
    final existing = await load();
    if (existing.any((e) => e.toLowerCase() == t.toLowerCase())) return;
    final next = [...existing, t];
    await p.setString(_kKey, jsonEncode(next));
  }

  static Future<void> remove(String label) async {
    final p = await SharedPreferences.getInstance();
    final existing = await load();
    final next = existing.where((e) => e != label).toList();
    await p.setString(_kKey, jsonEncode(next));
  }
}
