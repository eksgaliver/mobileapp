import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'api_config.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'push_notifications.dart';
import 'session_events.dart';

/// Satu baris notification line dari API. Dering berhenti saat diterima,
/// ditolak, atau `expiresAt` lewat (server membatasi maksimal lima menit).
class LineNotification {
  const LineNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.sound,
    required this.expiresAt,
    required this.payload,
  });

  factory LineNotification.fromJson(Map<String, dynamic> data) {
    final Object? rawExpiry = data['expiresAt'];
    return LineNotification(
      id: data['id']?.toString() ?? '',
      kind: data['kind']?.toString() ?? 'do_accept',
      title: data['title']?.toString() ?? 'Terima DO',
      body: data['body']?.toString(),
      sound: data['sound']?.toString() ?? 'terimaDO',
      expiresAt: rawExpiry == null
          ? null
          : DateTime.tryParse(rawExpiry.toString())?.toLocal(),
      payload: data['payload'] is Map
          ? Map<String, dynamic>.from(data['payload'] as Map)
          : const <String, dynamic>{},
    );
  }

  final String id;
  final String kind;
  final String title;
  final String? body;

  /// Nama berkas nada dering tanpa ekstensi, mis. `terimaDO`.
  final String sound;
  final DateTime? expiresAt;
  final Map<String, dynamic> payload;

  String get unitPlate => payload['plateNumber']?.toString() ?? '';

  String get routeCode => payload['routeCode']?.toString() ?? '';

  String get customer => payload['customer']?.toString() ?? '';

  String get origin => payload['origin']?.toString() ?? '';

  String get destination => payload['destination']?.toString() ?? '';

  String get commodity => payload['commodity']?.toString() ?? '';

  double? get driverWage {
    final Object? value = payload['wage'] ?? payload['driverWage'];
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  double? get travelAllowance {
    final Object? value = payload['ujAmount'];
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '');
  }

  /// Pengumuman massal dari web (Notifikasi Send): tampil sebagai notifikasi
  /// lokal tanpa dering, dan langsung diakui perangkat.
  bool get isBroadcast => kind == 'broadcast';

  String get sjNumber => payload['sjNumber']?.toString() ?? '';

  int? get km {
    final Object? value = payload['km'];
    if (value is num) return value.round();
    return int.tryParse(value?.toString() ?? '');
  }

  /// Sisa waktu dering; nol berarti sudah lewat batas lima menit.
  Duration get remaining {
    final DateTime? deadline = expiresAt;
    if (deadline == null) return const Duration(minutes: 5);
    final Duration left = deadline.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }
}

/// Pusat alert DO: host membaca nilai ini dan menampilkan overlay dering.
final class DoAlertCenter extends ChangeNotifier {
  DoAlertCenter._();

  static final DoAlertCenter instance = DoAlertCenter._();

  LineNotification? _alert;

  LineNotification? get alert => _alert;

  bool get ringing => _alert != null;

  void show(LineNotification notification) {
    if (_alert?.id == notification.id) return;
    _alert = notification;
    notifyListeners();
  }

  void clear() {
    if (_alert == null) return;
    _alert = null;
    notifyListeners();
  }
}

/// Sinyal bahwa supir sudah menjawab/membiarkan DO; beranda memakai ini untuk
/// memuat ulang kartu rute supaya DO yang ditolak tidak tetap tampil.
final class DoResponseCenter extends ChangeNotifier {
  DoResponseCenter._();

  static final DoResponseCenter instance = DoResponseCenter._();

  int _epoch = 0;

  int get epoch => _epoch;

  void reportResponse() {
    _epoch += 1;
    notifyListeners();
  }
}

/// Notification line: aplikasi memindai layanan notification-line (port API + 1)
/// setiap dua detik; notifikasi dengan Id karyawan pengguna dibunyikan sebagai
/// dering di aplikasi dan sebagai notifikasi lokal sistem sampai dijawab.
final class NotificationLineService {
  NotificationLineService._();

  static final NotificationLineService instance = NotificationLineService._();

  static const Duration pollEvery = Duration(seconds: 2);

  Timer? _timer;
  bool _polling = false;
  bool _started = false;
  String? _handledId;

  /// Baris yang sudah dibunyikan sebagai notifikasi lokal di sesi ini.
  final Set<String> _notified = <String>{};

  /// Sejak kapan layanan notification-line tidak terjangkau (null = hidup).
  DateTime? _serviceDownSince;

  /// Origin yang sedang dalam masa cooldown di atas (null = belum ada).
  String? _serviceDownBase;

  /// Setelah gagal, layanan dilewati selama ini agar poll 2 detik tidak
  /// menunggu timeout ke port mati; fallback API utama dipakai langsung.
  static const Duration _serviceRetryEvery = Duration(minutes: 1);

  void start() {
    if (_started) return;
    _started = true;
    unawaited(_poll());
    _timer = Timer.periodic(pollEvery, (_) => unawaited(_poll()));
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _started = false;
  }

  Future<void> _poll() async {
    // Dering yang sedang tampil tidak boleh menahan tendang logout, jadi poll
    // tetap jalan; baris baru baru ditahan setelah force_logout diproses.
    if (_polling) return;
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) return;

    _polling = true;
    try {
      final Map<String, dynamic> data = await _fetchLine(token);
      final List<LineNotification> rows =
          (data['notifications'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (Map row) =>
                    LineNotification.fromJson(Map<String, dynamic>.from(row)),
              )
              .where((LineNotification row) => row.id.isNotEmpty)
              .toList();
      if (rows.isEmpty) return;

      // Tendang logout dari halaman dev: putuskan sesi lalu kembali ke login.
      for (final LineNotification row in rows) {
        if (row.kind != 'force_logout') continue;
        _handledId = row.id;
        DoAlertCenter.instance.clear();
        await AuthService.instance.logout();
        SessionEvents.instance.forceLogout();
        return;
      }

      // Pengumuman massal + notifikasi lintas-akses (approval/info): tampil sebagai
      // notifikasi kecil sekali bunyi, tanpa dering DO, lalu langsung diakui.
      for (final LineNotification row in rows) {
        if (row.kind == 'do_accept' || row.kind == 'force_logout') continue;
        unawaited(_pushLocal(row, tone: AlertTone.info));
        unawaited(_acknowledge(row.id));
      }
      final List<LineNotification> ringing = rows
          .where((LineNotification row) => row.kind == 'do_accept')
          .toList();
      if (ringing.isEmpty) return;

      // Satu dering dalam satu waktu: baris berikutnya menunggu sampai yang
      // sekarang dijawab atau kedaluwarsa.
      if (DoAlertCenter.instance.ringing) return;

      final LineNotification next = ringing.firstWhere(
        (LineNotification row) => row.id != _handledId,
        orElse: () => ringing.first,
      );
      if (_handledId != null && next.id == _handledId) return;
      if (next.remaining == Duration.zero) return;
      DoAlertCenter.instance.show(next);
      unawaited(_pushLocal(next));
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        // Token dicabut di server (mis. "tendang logout"): kembali ke login.
        await AuthService.instance.logout();
        SessionEvents.instance.forceLogout();
        return;
      }
      debugPrint('Notification line: ${error.message}');
    } catch (error) {
      debugPrint('Notification line gagal: $error');
    } finally {
      _polling = false;
    }
  }

  /// Ambil line dari layanan notification-line. Bila port itu belum
  /// terjangkau (layanan mati / nginx produksi belum mem-proxy port API + 1), pakai
  /// endpoint yang sama di API utama supaya dering tidak ikut mati.
  ///
  /// Kegagalan diingat selama [_serviceRetryEvery], jadi log tidak banjir tiap
  /// dua detik dan poll tidak menunggu timeout koneksi berulang-ulang.
  Future<Map<String, dynamic>> _fetchLine(String token) async {
    final String base = ApiConfig.notificationLineBaseUrl;
    // Cooldown hanya berlaku untuk origin yang sama; ganti server = coba lagi.
    final DateTime? downSince = _serviceDownBase == base
        ? _serviceDownSince
        : null;
    final bool serviceSkipped =
        downSince != null &&
        DateTime.now().difference(downSince) < _serviceRetryEvery;

    if (!serviceSkipped) {
      try {
        final Map<String, dynamic> data = await ApiClient.instance.getUrl(
          '$base/line',
          token: token,
        );
        // Poll 2 detik ini juga menjadi deteksi koneksi termurah.
        ConnectivityService.instance.noteReachable();
        _serviceDownSince = null;
        _serviceDownBase = null;
        return data;
      } on ApiException catch (error) {
        // Gagal jaringan (bukan HTTP) berarti perangkat benar-benar offline.
        if (error.statusCode == null) {
          ConnectivityService.instance.noteUnreachable();
        }
        // 401 = tiket ditolak di layanan; jangan sembunyikan. Selain itu
        // (5xx/404/network) layanan dianggap belum siap dan API utama dipakai,
        // supaya dering tidak mati hanya karena port notif bermasalah.
        if (error.statusCode == 401) rethrow;
        if (downSince == null) {
          debugPrint(
            'Notification line $base ${error.statusCode == null ? "tidak terjangkau" : "HTTP ${error.statusCode}"}, '
            'memakai API utama (dicoba lagi tiap ${_serviceRetryEvery.inMinutes} menit).',
          );
        }
        // Origin baru yang ikut gagal memulai cooldown-nya sendiri.
        if (_serviceDownBase != base) {
          _serviceDownBase = base;
          _serviceDownSince = DateTime.now();
        } else {
          _serviceDownSince ??= DateTime.now();
        }
      }
    }

    return ApiClient.instance.getJson('/notifications/line', token: token);
  }

  /// Bunyikan notifikasi lokal sistem sekali per baris yang cocok.
  /// `tone: AlertTone.info` untuk pengumuman/kecil: nada notifikasi.mp3 sekali;
  /// DO memakai `AlertTone.doAlert` (terimaDO.mp3 + getar).
  Future<void> _pushLocal(
    LineNotification row, {
    AlertTone tone = AlertTone.doAlert,
  }) async {
    if (!_notified.add(row.id)) return;
    if (_notified.length > 50) _notified.remove(_notified.first);

    final String body = row.body?.trim() ?? '';
    final int id = row.id.hashCode & 0x7fffffff;
    try {
      await PushNotificationService.instance.show(
        PushAlert(
          id: id == 0 ? 7002 : id,
          title: row.title,
          body: body.isEmpty ? 'Ada pemberitahuan baru untuk Anda.' : body,
          tone: tone,
        ),
      );
    } catch (error) {
      debugPrint('Notifikasi lokal gagal: $error');
    }
  }

  /// Akui baris pengumuman tanpa mengubah `_handledId` dering DO.
  Future<void> _acknowledge(String id) async {
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) return;
    try {
      await ApiClient.instance.postJson(
        '/notifications/line/$id/respond',
        token: token,
        body: <String, Object?>{'action': 'accept'},
      );
    } on ApiException catch (error) {
      debugPrint('Akui pengumuman: ${error.message}');
    } catch (error) {
      debugPrint('Akui pengumuman gagal: $error');
    }
  }

  /// Kirim keputusan ke server. Gagal (mis. sudah kedaluwarsa) tetap dianggap
  /// selesai supaya dering tidak mengulang baris yang sama.
  Future<void> respond(String id, {required bool accept}) async {
    _handledId = id;
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) return;
    try {
      await ApiClient.instance.postJson(
        '/notifications/line/$id/respond',
        token: token,
        body: <String, Object?>{'action': accept ? 'accept' : 'reject'},
      );
    } on ApiException catch (error) {
      debugPrint('Jawaban DO: ${error.message}');
    } catch (error) {
      debugPrint('Jawaban DO gagal: $error');
    }
  }
}
