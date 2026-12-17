import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferensi perangkat yang benar-benar dipakai aplikasi (bukan sekadar
/// tombol di layar Profil). Disimpan lokal dan dipulihkan saat aplikasi dibuka.
final class AppPreferences {
  AppPreferences._();

  static final AppPreferences instance = AppPreferences._();

  static const String _hapticsKey = 'stars_haptics_enabled';

  bool _haptics = true;

  bool get hapticsEnabled => _haptics;

  /// Panggil sekali sebelum `runApp`.
  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      _haptics = prefs.getBool(_hapticsKey) ?? true;
    } catch (_) {
      // Penyimpanan tidak tersedia: pakai bawaan (getaran aktif).
    }
  }

  Future<void> setHaptics(bool value) async {
    if (_haptics == value) return;
    _haptics = value;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_hapticsKey, value);
    } catch (_) {
      // Tetap berlaku untuk sesi ini walau gagal disimpan.
    }
  }

  /// Getaran sedang untuk aksi penting (absen, login, ambil foto).
  Future<void> mediumImpact() async {
    if (!_haptics) return;
    await HapticFeedback.mediumImpact();
  }
}
