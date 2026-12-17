import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

/// Status koneksi aplikasi ke server ERP.
enum ConnectionStatus { unknown, online, offline }

/// Pemantau koneksi global: request yang gagal karena jaringan menandai
/// offline, lalu `GET /health` diulang tiap beberapa detik sampai sinyal
/// pulih. Transisi offline → online menaikkan [epoch] supaya layar yang
/// memakai [ConnectionRecovery] memuat ulang datanya sendiri.
final class ConnectivityService extends ChangeNotifier
    with WidgetsBindingObserver {
  ConnectivityService._();

  static final ConnectivityService instance = ConnectivityService._();

  /// Interval probe saat online. Notifikasi DO sudah polling tiap 2 detik
  /// lewat [NotificationLineService] dan melaporkan hasilnya, jadi probe ini
  /// hanya jaring pengaman saat aplikasi diam (mis. di layar login).
  static const Duration onlineEvery = Duration(seconds: 60);

  /// Interval probe saat offline (percepatan pemulihan otomatis).
  static const Duration offlineEvery = Duration(seconds: 5);

  static const Duration probeTimeout = Duration(seconds: 5);

  ConnectionStatus _status = ConnectionStatus.unknown;
  int _epoch = 0;
  Timer? _timer;
  bool _probing = false;
  bool _foreground = true;
  bool _observing = false;

  ConnectionStatus get status => _status;
  bool get isOnline => _status == ConnectionStatus.online;
  bool get isOffline => _status == ConnectionStatus.offline;

  /// Naik setiap kali koneksi kembali online; layar memakai ini untuk reload.
  int get epoch => _epoch;

  /// Kembalikan ke kondisi awal untuk unit test (timer dibatalkan).
  @visibleForTesting
  void resetForTest() {
    _timer?.cancel();
    _timer = null;
    _probing = false;
    _status = ConnectionStatus.unknown;
    _epoch = 0;
  }

  /// Mulai pemantauan; panggil sekali setelah [ApiConfig.loadSelected].
  void start() {
    if (!_observing) {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    }
    _schedule(Duration.zero);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      unawaited(checkNow());
      return;
    }
    // Hemat baterai: tidak melakukan probe saat aplikasi di latar.
    _foreground = false;
    _timer?.cancel();
    _timer = null;
  }

  /// Dipanggil [ApiClient] setiap respons HTTP diterima (termasuk 4xx/5xx).
  void noteReachable() => _mark(ConnectionStatus.online);

  /// Dipanggil [ApiClient] saat request gagal karena jaringan/timeout.
  void noteUnreachable() {
    if (_mark(ConnectionStatus.offline)) {
      _schedule(const Duration(seconds: 2));
    }
  }

  /// Probe `/health` sekarang juga (ketuk spanduk offline / app dibuka lagi).
  Future<void> checkNow() async {
    if (_probing) return;
    _probing = true;
    _timer?.cancel();
    _timer = null;
    try {
      await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/health'),
            headers: const <String, String>{'Accept': 'application/json'},
          )
          .timeout(probeTimeout);
      // Respons apa pun (termasuk 5xx) berarti sinyal sudah terjangkau.
      _mark(ConnectionStatus.online);
    } catch (_) {
      _mark(ConnectionStatus.offline);
    } finally {
      _probing = false;
      _schedule(isOffline ? offlineEvery : onlineEvery);
    }
  }

  bool _mark(ConnectionStatus next) {
    if (_status == next) return false;
    final bool recovered =
        _status == ConnectionStatus.offline && next == ConnectionStatus.online;
    _status = next;
    if (recovered) _epoch += 1;
    notifyListeners();
    return true;
  }

  void _schedule(Duration delay) {
    if (!_foreground) return;
    _timer?.cancel();
    _timer = Timer(delay, () => unawaited(checkNow()));
  }
}

/// Campurkan ke State layar agar datanya dimuat ulang otomatis begitu sinyal
/// kembali: implementasi [onConnectionRestored] biasanya memanggil `_load()`.
mixin ConnectionRecovery<T extends StatefulWidget> on State<T> {
  int _seenEpoch = 0;

  @override
  void initState() {
    super.initState();
    _seenEpoch = ConnectivityService.instance.epoch;
    ConnectivityService.instance.addListener(_handleConnection);
  }

  void _handleConnection() {
    final int epoch = ConnectivityService.instance.epoch;
    if (epoch == _seenEpoch) return;
    _seenEpoch = epoch;
    if (mounted) onConnectionRestored();
  }

  /// Dipanggil sekali setiap transisi offline → online.
  void onConnectionRestored();

  @override
  void dispose() {
    ConnectivityService.instance.removeListener(_handleConnection);
    super.dispose();
  }
}
