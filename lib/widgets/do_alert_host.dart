import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_navigation.dart';
import '../core/formatters.dart';
import '../core/notification_line.dart';
import '../core/theme.dart';
import '../screens/driver_route_screen.dart';

/// Overlay dering "Terima DO" di atas seluruh rute. Dipasang sekali di
/// `MaterialApp.builder`; muncul saat notification line menemukan baris untuk
/// karyawan ini dan berhenti saat diterima, ditolak, atau lima menit habis.
class DoAlertHost extends StatelessWidget {
  const DoAlertHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final DoAlertCenter center = DoAlertCenter.instance;
    return AnimatedBuilder(
      animation: center,
      builder: (BuildContext context, _) {
        final LineNotification? alert = center.alert;
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: <Widget>[
              child,
              if (alert != null)
                Positioned.fill(
                  child: _DoAlertCard(
                    key: ValueKey<String>(alert.id),
                    notification: alert,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DoAlertCard extends StatefulWidget {
  const _DoAlertCard({super.key, required this.notification});

  final LineNotification notification;

  @override
  State<_DoAlertCard> createState() => _DoAlertCardState();
}

class _DoAlertCardState extends State<_DoAlertCard> {
  final AudioPlayer _player = AudioPlayer();
  Timer? _ticker;
  Timer? _vibrator;
  Duration _left = Duration.zero;
  bool _sending = false;
  bool _playerDisposed = false;

  @override
  void initState() {
    super.initState();
    _left = widget.notification.remaining;
    _startSound();
    _startVibration();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _startSound() async {
    if (kIsWeb) return;
    try {
      // Nada alarm, bukan musik: tetap berbunyi walau media sedang diputar.
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.notification,
            stayAwake: true,
          ),
        ),
      );
      await _player.setReleaseMode(ReleaseMode.loop);
      final String sound = widget.notification.sound.trim().isEmpty
          ? 'terimaDO'
          : widget.notification.sound.trim();
      await _player.play(AssetSource('audio/$sound.mp3'));
    } catch (error) {
      debugPrint('Nada dering DO gagal: $error');
    }
  }

  void _startVibration() {
    if (kIsWeb) return;
    _vibrator = Timer.periodic(const Duration(milliseconds: 750), (_) {
      HapticFeedback.heavyImpact().catchError((Object _) {});
    });
  }

  void _tick() {
    if (!mounted) return;
    if (_left.inSeconds <= 1) {
      // Lewat lima menit: berhenti tanpa jawaban; server menandai kedaluwarsa.
      _finish(accept: null);
      return;
    }
    setState(() => _left = widget.notification.remaining);
  }

  Future<void> _stopSound() async {
    if (_playerDisposed) return;
    _playerDisposed = true;
    try {
      await _player.stop();
      await _player.dispose();
    } catch (error) {
      debugPrint('Hentikan nada DO: $error');
    }
  }

  Future<void> _finish({required bool? accept}) async {
    _ticker?.cancel();
    _vibrator?.cancel();
    await _stopSound();
    if (accept != null) {
      await NotificationLineService.instance.respond(
        widget.notification.id,
        accept: accept,
      );
    }
    if (widget.notification.kind == "do_accept") {
      DoResponseCenter.instance.reportResponse();
    }
    final bool openRoute =
        accept == true && widget.notification.kind == "do_accept";
    DoAlertCenter.instance.clear();

    // Setelah menerima DO, supir langsung melihat detail rute yang diterima
    // (peta muat → bongkar, KM, nomor kontrak/SJ). `matrixId` dari payload
    // memastikan yang tampil baris KM yang baru diterima.
    if (openRoute) {
      final String? matrixId = widget.notification.payload['matrixId']
          ?.toString();
      appNavigatorKey.currentState?.push(
        MaterialPageRoute<void>(
          builder: (_) => DriverRouteScreen(matrixId: matrixId),
        ),
      );
    }
  }

  String get _clock {
    final int total = _left.inSeconds;
    final String minutes = (total ~/ 60).toString().padLeft(2, '0');
    final String seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _vibrator?.cancel();
    unawaited(_stopSound());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LineNotification data = widget.notification;
    return ColoredBox(
      color: const Color(0xB3000000),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                decoration: BoxDecoration(
                  color: StarsPalette.surface,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 32,
                      offset: Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 62,
                      height: 62,
                      decoration: const BoxDecoration(
                        color: Color(0x1A0071E3),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.local_shipping_rounded,
                        size: 32,
                        color: StarsPalette.primary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      data.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: StarsPalette.ink,
                      ),
                    ),
                    if (data.body != null && data.body!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        data.body!.trim(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: StarsPalette.inkMuted,
                        ),
                      ),
                    ],
                    if (data.unitPlate.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _chip('Unit ${data.unitPlate}'),
                          if (data.sjNumber.isNotEmpty)
                            _chip('SJ ${data.sjNumber}'),
                          if (data.km != null) _chip('${data.km} km'),
                        ],
                      ),
                    ],
                    if (_hasDetails(data)) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: StarsPalette.surfaceSunken,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: StarsPalette.border),
                        ),
                        child: Column(
                          children: <Widget>[
                            if (data.origin.isNotEmpty ||
                                data.destination.isNotEmpty)
                              _detailRow(
                                'Rute',
                                '${data.origin.isEmpty ? '—' : data.origin} → '
                                    '${data.destination.isEmpty ? '—' : data.destination}',
                              ),
                            if (data.customer.isNotEmpty)
                              _detailRow('Customer', data.customer),
                            if (data.km != null)
                              _detailRow('Jarak', '${data.km} km'),
                            if (data.sjNumber.isNotEmpty)
                              _detailRow('No. SJ', data.sjNumber),
                            if (data.travelAllowance != null &&
                                data.travelAllowance! > 0)
                              _detailRow(
                                'Uang jalan',
                                formatRupiah(data.travelAllowance!),
                              ),
                            if (data.driverWage != null && data.driverWage! > 0)
                              _detailRow(
                                'Upah supir',
                                formatRupiah(data.driverWage!),
                                highlight: true,
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      _clock,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                        fontFeatures: <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                        color: StarsPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Dering berhenti otomatis setelah 5 menit',
                      style: TextStyle(
                        fontSize: 11,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (widget.notification.kind == "do_accept")
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _sending
                                  ? null
                                  : () {
                                      setState(() => _sending = true);
                                      _finish(accept: false);
                                    },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: StarsPalette.absent,
                                side: const BorderSide(
                                  color: Color(0x33D92D20),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text(
                                'Tolak',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: _sending
                                  ? null
                                  : () {
                                      setState(() => _sending = true);
                                      _finish(accept: true);
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: StarsPalette.primary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text(
                                'Terima',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _sending
                              ? null
                              : () {
                                  setState(() => _sending = true);
                                  _finish(accept: null);
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: StarsPalette.primary,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Tutup',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: StarsPalette.surfaceSunken,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: StarsPalette.inkMuted,
        ),
      ),
    );
  }

  bool _hasDetails(LineNotification data) =>
      data.origin.isNotEmpty ||
      data.destination.isNotEmpty ||
      data.customer.isNotEmpty ||
      data.km != null ||
      data.sjNumber.isNotEmpty ||
      (data.travelAllowance ?? 0) > 0 ||
      (data.driverWage ?? 0) > 0;

  Widget _detailRow(String label, String value, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: StarsPalette.inkFaint,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                color: highlight ? StarsPalette.present : StarsPalette.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
