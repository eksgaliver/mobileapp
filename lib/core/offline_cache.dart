import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_config.dart';
import 'auth_service.dart';

/// Cuplikan payload terakhir yang berhasil diambil dari server.
class CachedPayload {
  const CachedPayload({required this.data, required this.savedAt});

  final Map<String, dynamic> data;
  final DateTime savedAt;
}

/// Cache kecil per akun + server untuk layar yang harus tetap terisi saat
/// sinyal hilang (beranda, rute supir). Hanya menyimpan JSON mentah; layar
/// memakai parser yang sama dengan respons API.
Future<CachedPayload?> readPayloadCache(String scope) async {
  try {
    final String key = await _cacheKey(scope);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    final Object? savedAt = decoded['savedAt'];
    final Object? data = decoded['data'];
    if (data is! Map) return null;
    final DateTime? at = DateTime.tryParse(savedAt?.toString() ?? '');
    return CachedPayload(
      data: Map<String, dynamic>.from(data),
      savedAt: at?.toLocal() ?? DateTime.now(),
    );
  } catch (_) {
    return null;
  }
}

Future<void> writePayloadCache(String scope, Map<String, dynamic> data) async {
  try {
    final String key = await _cacheKey(scope);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode(<String, Object?>{
        'savedAt': DateTime.now().toUtc().toIso8601String(),
        'data': data,
      }),
    );
  } catch (_) {
    // Cache bersifat opsional; kegagalan simpan tidak mengganggu alur utama.
  }
}

Future<void> clearPayloadCache(String scope) async {
  try {
    final String key = await _cacheKey(scope);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  } catch (_) {
    // Tidak ada yang perlu dilakukan bila penyimpanan tidak tersedia.
  }
}

Future<String> _cacheKey(String scope) async {
  final StoredSession? session = await AuthTokenStore.instance.restore();
  final String identity = (session?.identity ?? session?.displayName ?? 'anon')
      .trim()
      .toLowerCase();
  return 'stars_cache_${scope}_${ApiConfig.selectedId}_'
      '${Uri.encodeComponent(identity)}';
}
