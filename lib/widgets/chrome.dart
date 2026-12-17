import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// The product artwork, cropped tight and composited for dark surfaces.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 96,
    this.opacity = 1,
    this.glow = true,
    this.backdrop = true,
  });

  final double size;
  final double opacity;
  final bool glow;
  final bool backdrop;

  @override
  Widget build(BuildContext context) {
    final Widget image = Image.asset(
      'assets/brand/logo_mark.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      opacity: AlwaysStoppedAnimation<double>(opacity),
      filterQuality: FilterQuality.medium,
    );

    if (!glow && !backdrop) return image;

    final Widget badge = Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1118),
        borderRadius: BorderRadius.circular(size * 0.30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: image,
    );

    if (!glow) return badge;

    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        Container(
          width: size * 1.35,
          height: size * 1.35,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: <Color>[
                StarsPalette.primary.withValues(alpha: 0.16),
                StarsPalette.primary.withValues(alpha: 0.0),
              ],
            ),
          ),
        ),
        badge,
      ],
    );
  }
}

/// Chrome-gradient wordmark.
class ChromeText extends StatelessWidget {
  const ChromeText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final TextStyle resolved = (style ?? StarsText.wordmark).copyWith(
      color: Colors.white,
    );
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (Rect bounds) {
        // A slight vertical offset makes the gradient read like brushed metal.
        return StarsPalette.chrome.createShader(
          Rect.fromLTWH(bounds.left, bounds.top, bounds.width, bounds.height),
        );
      },
      child: Text(
        text,
        textAlign: textAlign,
        maxLines: maxLines,
        style: resolved,
      ),
    );
  }
}

/// Card with a one-pixel brushed-steel border and a dark gunmetal fill.
class StarsCard extends StatelessWidget {
  const StarsCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.gradient,
    this.borderGradient,
    this.radius = 20,
    this.onTap,
    this.width,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Gradient? gradient;
  final Gradient? borderGradient;
  final double radius;
  final VoidCallback? onTap;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(radius);

    final Widget surface = ClipRRect(
      borderRadius: BorderRadius.circular(radius - 1),
      child: Material(
        color: gradient == null
            ? (color ?? StarsPalette.surface)
            : Colors.transparent,
        surfaceTintColor: Colors.transparent,
        child: Ink(
          width: width,
          decoration: BoxDecoration(
            gradient: gradient,
            color: gradient == null ? (color ?? StarsPalette.surface) : null,
          ),
          child: InkWell(
            onTap: onTap,
            splashColor: StarsPalette.primary.withValues(alpha: 0.06),
            highlightColor: StarsPalette.primary.withValues(alpha: 0.03),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: borderGradient ?? StarsPalette.cardBorder,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF1B2A4A).withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(1), child: surface),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.trailing,
    this.padding = const EdgeInsets.only(bottom: 12),
  });

  final String title;
  final String? eyebrow;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (eyebrow != null) ...<Widget>[
                  Text(eyebrow!.toUpperCase(), style: StarsText.overline),
                  const SizedBox(height: 6),
                ],
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.diamond_rounded,
                      size: 10,
                      color: StarsPalette.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(child: Text(title, style: StarsText.title)),
                  ],
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Small status pill, e.g. "Hadir" or "Tersimpan".
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.dense = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 8 : 10,
        vertical: dense ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: dense ? 10 : 12, color: color),
            const SizedBox(width: 5),
          ] else ...<Widget>[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: dense ? 10.5 : 11.5,
              height: 1,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Initials avatar with a subtle chrome sheen.
class StudentAvatar extends StatelessWidget {
  const StudentAvatar({
    super.key,
    required this.initials,
    this.size = 46,
    this.statusColor,
  });

  final String initials;
  final double size;
  final Color? statusColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.32),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFF0A84FF), Color(0xFF5E5CE6)],
              ),
              border: Border.all(color: Colors.white),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: TextStyle(
                fontSize: size * 0.34,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: Colors.white,
              ),
            ),
          ),
          if (statusColor != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: size * 0.30,
                height: size * 0.30,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: StarsPalette.surface, width: 2.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Solid chrome call-to-action used for primary flows.
class ChromeButton extends StatelessWidget {
  const ChromeButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.expanded = true,
    this.height = 52,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool expanded;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    final Widget button = Opacity(
      opacity: enabled ? 1 : 0.45,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: StarsPalette.origami,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: StarsPalette.primary.withValues(alpha: 0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onPressed,
            splashColor: Colors.white.withValues(alpha: 0.18),
            child: SizedBox(
              height: height,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
                children: <Widget>[
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.2,
                      color: Colors.white,
                    ),
                  ),
                  if (icon != null) ...<Widget>[
                    const SizedBox(width: 10),
                    Icon(icon, size: 18, color: Colors.white),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!expanded) return button;
    return SizedBox(width: double.infinity, child: button);
  }
}

/// Compact blue switch used in preference rows.
class ChromeSwitch extends StatelessWidget {
  const ChromeSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 44,
              height: 26,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: value ? StarsPalette.silver : StarsPalette.surfaceSunken,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: value ? Colors.white : StarsPalette.borderStrong,
                ),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value ? Colors.white : StarsPalette.inkFaint,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Quiet icon button used in screen headers.
class GhostIconButton extends StatelessWidget {
  const GhostIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.badge = false,
    this.size = 42,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final bool badge;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: StarsPalette.border),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onPressed,
                child: Center(
                  child: Icon(icon, size: 19, color: StarsPalette.inkMuted),
                ),
              ),
            ),
          ),
          if (badge)
            Positioned(
              top: 10,
              right: 11,
              child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: StarsPalette.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Numeric stat block used in the 2x2 dashboard grid.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.tint,
    required this.icon,
    this.onTap,
  });

  final String label;
  final String value;
  final Color tint;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 15, color: tint),
              ),
              const Spacer(),
              Text(
                label.toUpperCase(),
                style: StarsText.overline.copyWith(letterSpacing: 1.4),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(value, style: StarsText.numeric.copyWith(fontSize: 28)),
              const SizedBox(width: 4),
              Text('orang', style: StarsText.label.copyWith(fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ambient background: vertical gunmetal scrim plus a soft top glow.
class StarsBackground extends StatelessWidget {
  const StarsBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const DecoratedBox(
          decoration: BoxDecoration(gradient: StarsPalette.scrim),
        ),
        Positioned(
          top: -90,
          right: -60,
          child: Transform.rotate(
            angle: 0.55,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                color: StarsPalette.primary.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(34),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 120,
          left: -80,
          child: Transform.rotate(
            angle: -0.35,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                color: StarsPalette.secondary.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Hairline separator with a fading edge.
class Hairline extends StatelessWidget {
  const Hairline({super.key, this.height = 1, this.color});

  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            (color ?? StarsPalette.border).withValues(alpha: 0.0),
            (color ?? StarsPalette.border),
            (color ?? StarsPalette.border).withValues(alpha: 0.0),
          ],
        ),
      ),
    );
  }
}

/// Four-point sparkle taken from the artwork, used as a decorative accent.
class Sparkle extends StatelessWidget {
  const Sparkle({
    super.key,
    this.size = 14,
    this.color = StarsPalette.primary,
    this.opacity = 0.9,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SparklePainter(color.withValues(alpha: opacity)),
    );
  }
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2;
    final double waist = radius * 0.13;

    final Path path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + waist,
        center.dy - waist,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + waist,
        center.dy + waist,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - waist,
        center.dy + waist,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - waist,
        center.dy - waist,
        center.dx,
        center.dy - radius,
      )
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) => oldDelegate.color != color;
}
