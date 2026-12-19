import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Status pemeriksaan versi terbaru di Play Store.
enum AppUpdateStatus {
  unknown,
  checking,
  upToDate,
  available,
  downloading,
  unavailable,
  error,
}

/// Hasil pemeriksaan satu kali: versi terpasang + ketersediaan update.
class AppUpdateState {
  const AppUpdateState({
    this.status = AppUpdateStatus.unknown,
    this.versionName = '',
    this.versionCode = 0,
    this.availableVersionCode,
    this.message,
  });

  final AppUpdateStatus status;
  final String versionName;
  final int versionCode;
  final int? availableVersionCode;
  final String? message;

  bool get hasUpdate => status == AppUpdateStatus.available;

  String get currentLabel => versionName.isEmpty
      ? (versionCode == 0 ? 'versi terbaru' : 'build $versionCode')
      : '$versionName ($versionCode)';

  String get availableLabel =>
      availableVersionCode == null ? 'baru' : 'build $availableVersionCode';
}

/// Deteksi versi terbaru lewat Play Store memakai Play Core in-app update
/// (`com.google.android.play:app-update`). Sumber kebenaran adalah Play
/// sendiri, bukan scraping halaman store: build sideload akan dibalas
/// `unavailable` dan UI menawarkan membuka listing Play.
///
/// Kanal native: `com.stars.raihanrivana/app_update`
/// (info / check / start) — lihat `MainActivity.kt`.
final class AppUpdateService extends ChangeNotifier {
  AppUpdateService._();

  static final AppUpdateService instance = AppUpdateService._();

  static const MethodChannel _channel = MethodChannel(
    'com.stars.raihanrivana/app_update',
  );

  /// Paket aplikasi di Play Store.
  static const String packageId = 'com.stars.raihanrivana';
  static const String storeUrl =
      'https://play.google.com/store/apps/details?id=$packageId';

  AppUpdateState _state = const AppUpdateState();
  bool _busy = false;

  AppUpdateState get state => _state;

  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Periksa ke Play Store. Aman dipanggil berulang (debounce saat berjalan).
  Future<void> refresh() async {
    if (_busy) return;
    if (!_supported) {
      _set(
        const AppUpdateState(
          status: AppUpdateStatus.unavailable,
          message: 'Pemeriksaan versi hanya tersedia di Android.',
        ),
      );
      return;
    }

    _busy = true;
    _set(
      AppUpdateState(
        status: AppUpdateStatus.checking,
        versionName: _state.versionName,
        versionCode: _state.versionCode,
      ),
    );
    try {
      final Map<String, dynamic>? info = await _invoke('info');
      final Map<String, dynamic>? check = await _invoke('check');
      final int versionCode = (info?['versionCode'] as num?)?.toInt() ?? 0;
      final int? availableVersionCode = (check?['availableVersionCode'] as num?)
          ?.toInt();
      AppUpdateStatus status = switch (check?['status']?.toString()) {
        'available' => AppUpdateStatus.available,
        'upToDate' => AppUpdateStatus.upToDate,
        'downloading' => AppUpdateStatus.downloading,
        'unavailable' => AppUpdateStatus.unavailable,
        _ => AppUpdateStatus.error,
      };
      // Play kadang masih melaporkan "available" sesaat setelah terpasang;
      // kode yang tidak lebih tinggi dianggap sudah terbaru.
      if (status == AppUpdateStatus.available &&
          availableVersionCode != null &&
          availableVersionCode <= versionCode) {
        status = AppUpdateStatus.upToDate;
      }
      _set(
        AppUpdateState(
          status: status,
          versionName: info?['versionName']?.toString() ?? '',
          versionCode: versionCode,
          availableVersionCode: availableVersionCode,
          message: check?['message']?.toString(),
        ),
      );
    } on MissingPluginException {
      _set(
        AppUpdateState(
          status: AppUpdateStatus.unavailable,
          versionName: _state.versionName,
          versionCode: _state.versionCode,
          message: 'Kanal update tidak tersedia.',
        ),
      );
    } on PlatformException catch (error) {
      _set(
        AppUpdateState(
          status: AppUpdateStatus.error,
          versionName: _state.versionName,
          versionCode: _state.versionCode,
          message: error.message,
        ),
      );
    } catch (error) {
      _set(
        AppUpdateState(
          status: AppUpdateStatus.error,
          versionName: _state.versionName,
          versionCode: _state.versionCode,
          message: '$error',
        ),
      );
    } finally {
      _busy = false;
    }
  }

  /// Mulai alur update resmi Play (immediate). false berarti Play menolak
  /// (biasanya build sideload) — pemanggil menawarkan [openStore].
  Future<bool> startUpdate() async {
    if (!_supported || !_state.hasUpdate) return false;
    try {
      final Map<String, dynamic>? result = await _invoke('start');
      final String status = result?['status']?.toString() ?? '';
      if (status == 'started') return true;
      if (status == 'unavailable') {
        _set(
          AppUpdateState(
            status: AppUpdateStatus.unavailable,
            versionName: _state.versionName,
            versionCode: _state.versionCode,
            message: result?['message']?.toString(),
          ),
        );
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Buka listing Play Store (fallback bila update in-app tidak tersedia).
  Future<void> openStore() async {
    if (!_supported) return;
    try {
      await AndroidIntent(
        action: 'action_view',
        data: 'market://details?id=$packageId',
        package: 'com.android.vending',
      ).launch();
      return;
    } catch (_) {
      // Play Store tidak terpasang; coba tautan web.
    }
    try {
      await AndroidIntent(action: 'action_view', data: storeUrl).launch();
    } catch (_) {
      // Tidak ada handler yang bisa membuka tautan.
    }
  }

  Future<Map<String, dynamic>?> _invoke(String method) async {
    final Object? raw = await _channel.invokeMethod<Object?>(method);
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  void _set(AppUpdateState next) {
    _state = next;
    notifyListeners();
  }
}
