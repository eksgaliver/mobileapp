import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'push_notifications.dart';

/// Kunci SharedPreferences yang ditulis lapisan UI: true saat aplikasi di
/// depan. Task latar tidak membunyikan notifikasi selama aplikasi terbuka
/// karena [NotificationLineService] sudah menanganinya di dalam aplikasi.
const String appForegroundKey = 'stars_app_foreground';

/// Id entri notification line yang sudah pernah dibunyikan task latar.
const String _notifiedKey = 'stars_line_bg_notified';

const int notificationLineServiceId = 9182;

/// Foreground service 24/7: notification line tetap dipindai walau aplikasi
/// ditutup atau di-swipe dari recents, lalu DO/pengumuman tampil sebagai
/// notifikasi sistem (suara `stars_alerts`) tepat waktu.
final class NotificationLineBackground {
  NotificationLineBackground._();

  static bool _initialized = false;

  /// Panggil sekali di isolate utama sebelum [startService].
  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'stars_line_service',
        channelName: 'Pemantau notifikasi perusahaan',
        channelDescription: 'Aktif agar DO dan pengumuman masuk tepat waktu walau aplikasi ditutup.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        onlyAlertOnce: true,
        showWhen: false,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        // Poll 2 detik seperti di dalam aplikasi; RAM tambahan diterima demi
        // notifikasi DO yang on-time.
        eventAction: ForegroundTaskEventAction.repeat(2000),
        autoRunOnBoot: true,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        allowWifiLock: true,
        allowAutoRestart: true,
      ),
    );
  }

  /// Mulai layanan bila perangkat Android dan pengguna punya sesi.
  static Future<void> start() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (!await hasSession()) return;
    await initialize();
    await _ensurePermissions();
    if (await FlutterForegroundTask.isRunningService) return;
    try {
      await FlutterForegroundTask.startService(
        serviceId: notificationLineServiceId,
        // specialUse: tidak kena batas 6 jam/hari seperti dataSync pada
        // Android 15+, jadi pemantauan tetap 24/7.
        serviceTypes: <ForegroundServiceTypes>[
          ForegroundServiceTypes.specialUse,
        ],
        notificationTitle: 'Aplikasi memantau notifikasi',
        notificationText:
            'DO dan pengumuman masuk otomatis walau aplikasi ditutup.',
        callback: notificationLineTaskCallback,
      );
    } catch (error) {
      debugPrint('Notification line service gagal dimulai: $error');
    }
  }

  static Future<void> stop() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (!await FlutterForegroundTask.isRunningService) return;
    await FlutterForegroundTask.stopService();
  }

  static Future<void> setAppForeground(bool foreground) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(appForegroundKey, foreground);
  }

  static Future<bool> hasSession() async {
    final String? token = await AuthTokenStore.instance.readToken();
    return token != null && token.isNotEmpty;
  }

  static Future<void> _ensurePermissions() async {
    final NotificationPermission permission =
        await FlutterForegroundTask.checkNotificationPermission();
    if (permission != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    // Android 12+: tanpa pengecualian optimasi baterai layanan bisa dipatikan
    // sistem, sehingga notifikasi DO baru muncul saat aplikasi dibuka.
    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }
  }
}

/// Entry point task latar; harus top-level dan `vm:entry-point`.
@pragma('vm:entry-point')
void notificationLineTaskCallback() {
  FlutterForegroundTask.setTaskHandler(NotificationLineTaskHandler());
}

/// Pemindai notification line di isolate latar milik foreground service.
class NotificationLineTaskHandler extends TaskHandler {
  static const Duration _serviceRetryEvery = Duration(minutes: 1);

  bool _busy = false;
  bool _ready = false;
  DateTime? _serviceDownSince;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    WidgetsFlutterBinding.ensureInitialized();
    await ApiConfig.loadSelected();
    await PushNotificationService.instance.initializeForBackground();
    _ready = true;
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    unawaited(_poll());
  }

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {
    _ready = false;
  }

  Future<void> _poll() async {
    if (!_ready || _busy) return;
    _busy = true;
    try {
      final String? token = await AuthTokenStore.instance.readToken();
      if (token == null || token.isEmpty) return;

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      // Aplikasi sedang terbuka: dering + notifikasi ditangani di isolate UI.
      if (prefs.getBool(appForegroundKey) ?? false) return;

      final Map<String, dynamic> data = await _fetchLine(token);
      final List<Map<String, dynamic>> rows =
          (data['notifications'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map((Map row) => Map<String, dynamic>.from(row))
              .where(
                (Map<String, dynamic> row) =>
                    (row['id']?.toString() ?? '').isNotEmpty,
              )
              .toList();
      if (rows.isEmpty) return;

      final Set<String> notified =
          (prefs.getStringList(_notifiedKey) ?? const <String>[]).toSet();

      for (final Map<String, dynamic> row in rows) {
        final String id = row['id'].toString();
        if (notified.contains(id)) continue;

        final String kind = row['kind']?.toString() ?? 'do_accept';
        final String title = row['title']?.toString() ?? 'Terima DO';
        final String body = row['body']?.toString().trim() ?? '';

        await PushNotificationService.instance.show(
          PushAlert(
            id: _notificationId(id),
            title: kind == 'force_logout' ? 'Sesi berakhir' : title,
            body: body.isEmpty ? 'Ada pemberitahuan baru untuk Anda.' : body,
            // Dering hanya untuk DO/sesi; approval & info pakai nada kecil.
            tone: kind == 'do_accept' || kind == 'force_logout'
                ? AlertTone.doAlert
                : AlertTone.info,
          ),
        );
        notified.add(id);
        // Baris non-DO tidak perlu dibunyikan ulang: akui setelah tampil.
        if (kind != 'do_accept') unawaited(_acknowledge(token, id));
      }

      final List<String> ids = notified.toList();
      if (ids.length > 50) ids.removeRange(0, ids.length - 50);
      await prefs.setStringList(_notifiedKey, ids);

      // Sesi dicabut di server: hentikan layanan sampai login berikutnya.
      if (rows.any(
        (Map<String, dynamic> row) => row['kind'] == 'force_logout',
      )) {
        await FlutterForegroundTask.stopService();
      }
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await FlutterForegroundTask.stopService();
        return;
      }
      debugPrint('Line task: ${error.message}');
    } catch (error) {
      debugPrint('Line task gagal: $error');
    } finally {
      _busy = false;
    }
  }

  /// Layanan notification-line dulu; bila tidak terjangkau (port mati / belum
  /// diproxy) pakai endpoint API utama, sama seperti di isolate UI.
  Future<Map<String, dynamic>> _fetchLine(String token) async {
    final String base = ApiConfig.notificationLineBaseUrl;
    final bool skipped =
        _serviceDownSince != null &&
        DateTime.now().difference(_serviceDownSince!) < _serviceRetryEvery;
    if (!skipped) {
      try {
        final Map<String, dynamic> data = await ApiClient.instance.getUrl(
          '$base/line',
          token: token,
        );
        _serviceDownSince = null;
        return data;
      } on ApiException catch (error) {
        if (error.statusCode == 401) rethrow;
        _serviceDownSince ??= DateTime.now();
      }
    }
    return ApiClient.instance.getJson('/notifications/line', token: token);
  }

  Future<void> _acknowledge(String token, String id) async {
    try {
      await ApiClient.instance.postJson(
        '/notifications/line/$id/respond',
        token: token,
        body: <String, Object?>{'action': 'accept'},
      );
    } on ApiException catch (error) {
      debugPrint('Akui pengumuman (latar): ${error.message}');
    } catch (error) {
      debugPrint('Akui pengumuman (latar) gagal: $error');
    }
  }

  static int _notificationId(String id) {
    final int hash = id.hashCode & 0x7fffffff;
    return hash == 0 ? 7002 : hash;
  }
}
