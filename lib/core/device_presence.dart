import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';
import 'app_identity.dart';
import 'auth_service.dart';
import 'push_notifications.dart';

/// Melaporkan perangkat yang sedang login ke `/devices/presence` supaya halaman
/// dev/tesnotifikasi bisa melihat user aktif (akun, jenis HP, MAC) dan mengirim
/// tes koneksi ke perangkat ini.
final class DevicePresenceService {
  DevicePresenceService._();

  static final DevicePresenceService instance = DevicePresenceService._();

  static const Duration _every = Duration(minutes: 5);
  static const String _keyKey = 'stars_device_key';

  /// Kanal native untuk MAC perangkat (best-effort, dibatasi Android 10+).
  static const MethodChannel _channel = MethodChannel(
    'com.stars.raihanrivana/device_info',
  );

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final Random _random = Random.secure();
  bool _started = false;
  bool _sending = false;

  void start() {
    if (_started) return;
    _started = true;
    unawaited(sendNow());
    Timer.periodic(_every, (_) => unawaited(sendNow()));
  }

  /// Kirim sekarang; dipanggil setelah login, saat resume, dan tiap 5 menit.
  Future<void> sendNow() async {
    if (_sending) return;
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) return;

    _sending = true;
    try {
      final Map<String, Object?> body = await _payload();
      await ApiClient.instance
          .postJson('/devices/presence', token: token, body: body)
          .timeout(const Duration(seconds: 8));
    } on ApiException catch (error) {
      debugPrint('Presence: ${error.message}');
    } catch (error) {
      debugPrint('Presence gagal: $error');
    } finally {
      _sending = false;
    }
  }

  Future<Map<String, Object?>> _payload() async {
    String? brand;
    String? model;
    String? os;

    if (!kIsWeb) {
      try {
        final DeviceInfoPlugin info = DeviceInfoPlugin();
        if (Platform.isAndroid) {
          final AndroidDeviceInfo android = await info.androidInfo;
          brand = android.manufacturer;
          model = android.model;
          os =
              'Android ${android.version.release} (SDK ${android.version.sdkInt})';
        } else if (Platform.isIOS) {
          final IosDeviceInfo ios = await info.iosInfo;
          brand = 'Apple';
          model = ios.utsname.machine;
          os = 'iOS ${ios.systemVersion}';
        }
      } catch (error) {
        debugPrint('Info perangkat gagal: $error');
      }
    }

    final String? mac = await _wifiMac();
    final String? fcm = PushNotificationService.instance.registrationId;

    final Map<String, Object?> payload = <String, Object?>{
      'deviceKey': await _deviceKey(),
      'appVersion': '${AppIdentity.version}+${AppIdentity.buildNumber}',
    };
    void put(String key, String? value) {
      final String trimmed = value?.trim() ?? '';
      if (trimmed.isNotEmpty) payload[key] = trimmed;
    }

    put('phoneBrand', brand);
    put('phoneModel', model);
    put('osVersion', os);
    put('macAddress', mac);
    put('fcmToken', fcm);
    return payload;
  }

  /// Kunci per instalasi; dibuat sekali lalu disimpan di secure storage.
  Future<String> _deviceKey() async {
    try {
      final String? stored = await _storage.read(key: _keyKey);
      if (stored != null && stored.length >= 8) return stored;
      final String created = List<String>.generate(
        16,
        (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      await _storage.write(key: _keyKey, value: created);
      return created;
    } catch (error) {
      debugPrint('Kunci perangkat gagal: $error');
      // Fallback stabil untuk sesi ini agar presence tetap terkirim.
      return 'fallback-${AppIdentity.packageName.hashCode.abs()}';
    }
  }

  /// MAC perangkat via kanal native. Android 10+ dapat mengembalikan null.
  Future<String?> _wifiMac() async {
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      final String? mac = await _channel.invokeMethod<String>('wifiMac');
      final String trimmed = mac?.trim().toUpperCase() ?? '';
      if (trimmed.isEmpty) return null;
      if (trimmed == '00:00:00:00:00:00' || trimmed == '02:00:00:00:00:00') {
        return null;
      }
      return trimmed;
    } catch (error) {
      debugPrint('MAC gagal dibaca: $error');
    }
    return null;
  }
}
