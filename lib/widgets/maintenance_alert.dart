import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'chrome.dart';

/// Shows the "layanan sedang maintenance" alert.
///
/// [notificationDelivered] drives the tray-status line so the user knows
/// whether a system notification was actually posted.
Future<void> showMaintenanceAlert(
  BuildContext context, {
  required String message,
  required bool notificationDelivered,
  String window = '± 30 MENIT',
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: const Color(0xD9000000),
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (_, _, _) => _MaintenanceAlert(
      message: message,
      notificationDelivered: notificationDelivered,
      window: window,
    ),
    transitionBuilder: (_, Animation<double> animation, _, Widget child) {
      final CurvedAnimation curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.9, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _MaintenanceAlert extends StatefulWidget {
  const _MaintenanceAlert({
    required this.message,
    required this.notificationDelivered,
    required this.window,
  });

  final String message;
  final bool notificationDelivered;
  final String window;

  @override
  State<_MaintenanceAlert> createState() => _MaintenanceAlertState();
}

class _MaintenanceAlertState extends State<_MaintenanceAlert>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 394),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: StarsPalette.cardBorder,
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.36),
                  blurRadius: 42,
                  offset: const Offset(0, 20),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(1.2),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(27),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[Colors.white, Color(0xFFF7F9FE)],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        height: 2,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              Colors.transparent,
                              StarsPalette.late.withValues(alpha: 0.85),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                      _header(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
                        child: _content(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return SizedBox(
      height: 152,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.35),
                  radius: 0.95,
                  colors: <Color>[
                    StarsPalette.late.withValues(alpha: 0.16),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _pulse,
            builder: (BuildContext context, Widget? child) {
              final double t = _pulse.value;
              final double offset = (t + 0.45) % 1;
              return Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  _ring(48 + 42 * t, (1 - t) * 0.30),
                  _ring(48 + 42 * offset, (1 - offset) * 0.20),
                  child!,
                ],
              );
            },
            child: _badge(),
          ),
        ],
      ),
    );
  }

  Widget _ring(double size, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: StarsPalette.late.withValues(
            alpha: opacity.clamp(0.0, 1.0).toDouble(),
          ),
          width: 1.4,
        ),
      ),
    );
  }

  Widget _badge() {
    return Container(
      width: 92,
      height: 92,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFFFFE7B0),
            Color(0xFFFBBF5A),
            Color(0xFF8A5A12),
          ],
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: StarsPalette.late.withValues(alpha: 0.30),
            blurRadius: 26,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Container(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF0B0B10),
        ),
        child: const Center(
          child: Icon(
            Icons.engineering_rounded,
            size: 40,
            color: Color(0xFFFFD98A),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _Pill(label: 'MAINTENANCE TERJADWAL', color: StarsPalette.late),
        const SizedBox(height: 16),
        Text(
          'Sistem Sedang Maintenance',
          textAlign: TextAlign.center,
          style: StarsText.display.copyWith(
            fontSize: 21.5,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 9),
        Text(
          widget.message,
          textAlign: TextAlign.center,
          style: StarsText.body.copyWith(fontSize: 12.4, height: 1.6),
        ),
        const SizedBox(height: 18),
        const Hairline(),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: StarsPalette.surfaceSunken,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: StarsPalette.border),
          ),
          child: Column(
            children: <Widget>[
              _detailRow('STATUS', 'MAINTENANCE', accent: true),
              const SizedBox(height: 10),
              _detailRow('PERKIRAAN', widget.window),
              const SizedBox(height: 10),
              _detailRow('DATA ANDA', 'AMAN'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              widget.notificationDelivered
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_off_rounded,
              size: 13,
              color: widget.notificationDelivered
                  ? StarsPalette.present
                  : StarsPalette.inkFaint,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                widget.notificationDelivered
                    ? 'Notifikasi sistem dikirim ke perangkat ini.'
                    : 'Aktifkan izin notifikasi agar pengingat bisa dikirim.',
                style: StarsText.label.copyWith(
                  fontSize: 10.6,
                  height: 1.4,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ChromeButton(
          label: 'Mengerti, saya tunggu',
          icon: Icons.check_rounded,
          height: 48,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value, {bool accent = false}) {
    return Row(
      children: <Widget>[
        SizedBox(
          width: 86,
          child: Text(
            label,
            style: StarsText.overline.copyWith(
              fontSize: 8.5,
              letterSpacing: 1.5,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: StarsText.mono.copyWith(
              fontSize: 11.5,
              letterSpacing: 1.1,
              fontWeight: accent ? FontWeight.w700 : FontWeight.w500,
              color: accent ? StarsPalette.late : StarsPalette.silver,
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: StarsText.overline.copyWith(
              fontSize: 8.5,
              letterSpacing: 1.7,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
