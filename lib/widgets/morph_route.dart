import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// Rute morph (container transform): panel detail tumbuh dari rect kartu yang
/// diketuk, ukuran + sudut dianimasikan, lalu isi panel memudar masuk. Cukup
/// `PageRouteBuilder` + `RectTween`, jadi tidak menambah dependency baru.
class MorphRoute<T> extends PageRouteBuilder<T> {
  MorphRoute({
    required Rect origin,
    required Widget page,
    double panelRadius = 26,
    EdgeInsets panelMargin = const EdgeInsets.fromLTRB(14, 16, 14, 16),
  }) : super(
         opaque: false,
         barrierDismissible: true,
         barrierLabel: 'Tutup detail',
         barrierColor: StarsPalette.ink.withValues(alpha: 0.30),
         transitionDuration: const Duration(milliseconds: 460),
         reverseTransitionDuration: const Duration(milliseconds: 320),
         pageBuilder: (_, _, _) => page,
         transitionsBuilder:
             (
               BuildContext context,
               Animation<double> animation,
               Animation<double> secondaryAnimation,
               Widget child,
             ) => _MorphTransition(
               origin: origin,
               animation: animation,
               margin: panelMargin,
               radius: panelRadius,
               child: child,
             ),
       );
}

class _MorphTransition extends StatelessWidget {
  const _MorphTransition({
    required this.origin,
    required this.animation,
    required this.margin,
    required this.radius,
    required this.child,
  });

  /// Rect global kartu yang diketuk; panel tumbuh meninggalkan rect ini.
  final Rect origin;
  final Animation<double> animation;
  final EdgeInsets margin;
  final double radius;
  final Widget child;

  static const double _originRadius = 18;

  Rect _targetRect(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    return Rect.fromLTRB(
      margin.left,
      media.padding.top + margin.top,
      media.size.width - margin.right,
      media.size.height - media.padding.bottom - margin.bottom,
    );
  }

  @override
  Widget build(BuildContext context) {
    final CurvedAnimation curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final Rect target = _targetRect(context);
    final RectTween rect = RectTween(begin: origin, end: target);

    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (BuildContext context, Widget? content) {
        final double t = curved.value;
        final Rect current = rect.evaluate(curved)!;
        final double currentRadius = lerpDouble(_originRadius, radius, t)!;
        final double contentOpacity = ((t - 0.32) / 0.48).clamp(0.0, 1.0);

        return Stack(
          children: <Widget>[
            // Cangkang panel: melebar + membulat dari kartu asal.
            Positioned.fromRect(
              rect: current,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: StarsPalette.surface,
                  borderRadius: BorderRadius.circular(currentRadius),
                  border: Border.all(color: StarsPalette.border),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: const Color(0xFF1B2A4A)
                          .withValues(alpha: 0.06 + 0.16 * t),
                      blurRadius: 12 + 26 * t,
                      offset: Offset(0, 8 + 8 * t),
                    ),
                  ],
                ),
              ),
            ),
            // Isi detail: sudah di ukuran akhir, muncul setelah panel terbuka.
            Positioned.fromRect(
              rect: target,
              child: IgnorePointer(
                ignoring: contentOpacity < 0.6,
                child: Opacity(
                  opacity: contentOpacity,
                  child: Transform.scale(
                    scale: 0.97 + 0.03 * contentOpacity,
                    alignment: Alignment.center,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: content,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
