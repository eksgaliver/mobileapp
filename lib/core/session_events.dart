import 'package:flutter/foundation.dart';

/// Sinyal lintas layar untuk aksi server yang mengakhiri sesi perangkat.
/// Halaman dev/tesnotifikasi memakai "Tendang logout" untuk menguji alur ini.
final class SessionEvents extends ChangeNotifier {
  SessionEvents._();

  static final SessionEvents instance = SessionEvents._();

  /// Dipanggil setelah token dihapus; root app kembali ke halaman login.
  void forceLogout() => notifyListeners();
}
