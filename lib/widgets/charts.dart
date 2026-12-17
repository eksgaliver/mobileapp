import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';

@immutable
class RingSegment {
  const RingSegment({required this.value, required this.color});

  final double value;
  final Color color;
}

/// Donut chart with rounded chrome caps and a soft glow under each segment.
class ActivityRing extends StatelessWidget {
  const ActivityRing({
    super.key,
    required this.segments,
    this.size = 132,
    this.stroke = 12,
    this.child,
    this.gap = 0.09,
  });

  final List<RingSegment> segments;
  final double size;
  final double stroke;
  final Widget? child;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double progress, Widget? _) {
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              CustomPaint(
                size: Size.square(size),
                painter: _RingPainter(
                  segments: segments,
                  stroke: stroke,
                  progress: progress,
                  gap: gap,
                ),
              ),
              ?child,
            ],
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.segments,
    required this.stroke,
    required this.progress,
    required this.gap,
  });

  final List<RingSegment> segments;
  final double stroke;
  final double progress;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - stroke) / 2,
    );

    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = StarsPalette.border
        ..strokeCap = StrokeCap.round,
    );

    final double total = segments.fold<double>(
      0,
      (double sum, RingSegment segment) => sum + segment.value,
    );
    if (total <= 0) return;

    double start = -math.pi / 2;
    for (final RingSegment segment in segments) {
      final double sweep = (segment.value / total) * math.pi * 2 * progress;
      if (sweep <= 0.001) continue;

      final double visible = math.max(0, sweep - gap);
      if (visible > 0.001) {
        // Glow beneath the arc gives the ring the same chrome bloom as the logo.
        canvas.drawArc(
          rect,
          start,
          visible,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke * 1.6
            ..strokeCap = StrokeCap.round
            ..color = segment.color.withValues(alpha: 0.22)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawArc(
          rect,
          start,
          visible,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..strokeCap = StrokeCap.round
            ..color = segment.color,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.stroke != stroke ||
      oldDelegate.segments != segments;
}

/// Weekly trend column chart drawn entirely with chrome tones.
class TrendBars extends StatelessWidget {
  const TrendBars({
    super.key,
    required this.points,
    this.height = 168,
    this.suffix = '%',
  });

  final List<TrendPoint> points;
  final double height;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 850),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double progress, Widget? _) {
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return CustomPaint(
              size: Size(constraints.maxWidth, height),
              painter: _BarsPainter(
                points: points,
                progress: progress,
                suffix: suffix,
              ),
            );
          },
        );
      },
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.points,
    required this.progress,
    required this.suffix,
  });

  final List<TrendPoint> points;
  final double progress;
  final String suffix;

  @override
  void paint(Canvas canvas, Size size) {
    const double labelGutter = 26;
    final double chartHeight = size.height - labelGutter;

    // Grid.
    final Paint gridPaint = Paint()
      ..color = StarsPalette.border.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final double y = chartHeight * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (points.isEmpty) return;

    final double slot = size.width / points.length;
    final double barWidth = math.min(slot * 0.42, 30);

    for (int i = 0; i < points.length; i++) {
      final TrendPoint point = points[i];
      final double centerX = slot * i + slot / 2;
      final double barHeight = math.max(
        2,
        chartHeight * point.value * progress,
      );
      final Rect barRect = Rect.fromLTWH(
        centerX - barWidth / 2,
        chartHeight - barHeight,
        barWidth,
        barHeight,
      );

      final RRect rounded = RRect.fromRectAndRadius(
        barRect,
        const Radius.circular(9),
      );

      canvas.drawRRect(
        rounded,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF6FB8FF),
              Color(0xFF0A84FF),
              Color(0xFF5E5CE6),
            ],
            stops: <double>[0.0, 0.62, 1.0],
          ).createShader(barRect),
      );

      // Specular cap.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            barRect.left + 1.5,
            barRect.top + 1.5,
            barRect.width - 3,
            3,
          ),
          const Radius.circular(3),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.55 * progress),
      );

      final TextPainter valuePainter = TextPainter(
        text: TextSpan(
          text: '${(point.value * 100).round()}$suffix',
          style: StarsText.label.copyWith(
            fontSize: 10,
            color: StarsPalette.inkFaint,
            letterSpacing: 0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      valuePainter.paint(
        canvas,
        Offset(
          centerX - valuePainter.width / 2,
          math.max(0, barRect.top - valuePainter.height - 6),
        ),
      );

      final TextPainter labelPainter = TextPainter(
        text: TextSpan(
          text: point.label,
          style: StarsText.label.copyWith(
            fontSize: 11,
            color: StarsPalette.inkMuted,
            letterSpacing: 0.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      labelPainter.paint(
        canvas,
        Offset(centerX - labelPainter.width / 2, chartHeight + 8),
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.points != points;
}

/// Thin horizontal meter used inside list rows.
class Meter extends StatelessWidget {
  const Meter({
    super.key,
    required this.value,
    this.color = StarsPalette.silver,
    this.height = 4,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: Stack(
          children: <Widget>[
            Container(color: StarsPalette.border),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: value.clamp(0, 1)),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double animated, Widget? _) {
                return FractionallySizedBox(
                  widthFactor: animated,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[color.withValues(alpha: 0.45), color],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
