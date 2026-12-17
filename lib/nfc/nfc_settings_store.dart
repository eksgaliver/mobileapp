import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/nfc_card.dart';

/// Persistensi pengaturan NFC + riwayat 20 scan terakhir.
class NfcSettingsStore {
  static const String _settingsKey = 'stars_nfc_settings';
  static const String _recentKey = 'stars_nfc_recent';
  static const int recentLimit = 20;

  Future<NfcSettings> loadSettings() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_settingsKey);
      if (raw == null || raw.isEmpty) return const NfcSettings();
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return const NfcSettings();
      return NfcSettings.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return const NfcSettings();
    }
  }

  Future<void> saveSettings(NfcSettings settings) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<List<RecentScan>> loadRecent() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_recentKey);
      if (raw == null || raw.isEmpty) return const <RecentScan>[];
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return const <RecentScan>[];
      return decoded
          .whereType<Map>()
          .map((Map row) => RecentScan.fromJson(Map<String, dynamic>.from(row)))
          .where((RecentScan scan) => scan.employeeId.isNotEmpty)
          .toList();
    } catch (_) {
      return const <RecentScan>[];
    }
  }

  /// Tambah satu scan di depan, buang duplikat id, batasi [recentLimit].
  Future<List<RecentScan>> addRecent(RecentScan scan) async {
    final List<RecentScan> rows = await loadRecent();
    final List<RecentScan> next = <RecentScan>[
      scan,
      ...rows.where((RecentScan row) => row.employeeId != scan.employeeId),
    ].take(recentLimit).toList();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _recentKey,
      jsonEncode(next.map((RecentScan row) => row.toJson()).toList()),
    );
    return next;
  }

  Future<void> clearRecent() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_recentKey);
  }
}
