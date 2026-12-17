import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'auth_service.dart';
import 'connectivity_service.dart';
import 'device_presence.dart';

/// Menjaga sesi tetap hidup: token diperpanjang saat aplikasi dilanjutkan dan
/// setiap beberapa jam, sehingga pengguna aktif tidak terlempar ke login saat
/// masa berlaku 12 jam habis. Tanpa token (belum login) panggilan ini no-op.
class SessionKeeper extends StatefulWidget {
  const SessionKeeper({super.key, required this.child});

  final Widget child;

  @override
  State<SessionKeeper> createState() => _SessionKeeperState();
}

class _SessionKeeperState extends State<SessionKeeper>
    with WidgetsBindingObserver, ConnectionRecovery<SessionKeeper> {
  static const Duration _refreshEvery = Duration(hours: 4);
  static const Duration _resumeThreshold = Duration(minutes: 30);

  Timer? _timer;
  DateTime? _lastRefresh;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(_refreshEvery, (_) => unawaited(_refresh()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final DateTime? last = _lastRefresh;
    if (last != null && DateTime.now().difference(last) < _resumeThreshold) {
      return;
    }
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    await AuthService.instance.refreshSession();
    // Sekaligus segarkan presence perangkat untuk halaman dev/tesnotifikasi.
    await DevicePresenceService.instance.sendNow();
    _lastRefresh = DateTime.now();
  }

  /// Sinyal pulih: perpanjang token & presence tanpa menunggu jadwal 4 jam.
  @override
  void onConnectionRestored() {
    _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
