import 'package:material_ui/material_ui.dart';

import '../core/company_brand.dart';
import '../core/driver_history.dart';
import '../core/driver_tier.dart';
import '../core/theme.dart';

/// Kartu tier perjalanan supir (Bronze/Silver/Gold) — dipakai tab KPI dan
/// beranda saat unit belum punya KM/rute aktif.
///
/// Gaya "origami": kartu diwarnai gradient primary→secondary milik perusahaan
/// dengan lipatan kertas transparan. Target bulanan mengikuti wilayah
/// (Riau & Kaltim 6.000 km, Kalteng & Kalbar 7.000 km) dan selalu dihitung
/// sebagai 100%; tangga tier menampilkan persentase ambangnya.
class DriverTierCard extends StatelessWidget {
  const DriverTierCard({
    super.key,
    required this.month,
    this.unitPlate,
    this.targetKm,
    this.region,
    this.brand,
    this.footer,
  });

  final DriverMonthSummary month;
  final String? unitPlate;

  /// Target dari server (unit/region). Null berarti dihitung dari [region].
  final double? targetKm;

  /// Nama/kode wilayah supir; dipakai saat [targetKm] tidak tersedia.
  final String? region;

  /// Palet perusahaan (primary & secondary); null memakai origami bawaan.
  final CompanyBrand? brand;

  /// Aksi tambahan di bawah kartu (mis. tombol "Lihat KPI supir").
  final Widget? footer;

  static const Color _bronze = Color(0xFFD98A4B);
  static const Color _silver = Color(0xFFC9D2E0);
  static const Color _gold = Color(0xFFF3C969);

  double get _target {
    // Target server (unit override / region) menang; nilai 0 berarti server
    // tidak punya aturan wilayah, jadi pakai peta wilayah aplikasi.
    final double? fromServer = targetKm == null || targetKm! <= 0
        ? null
        : normalizeDriverTargetKm(targetKm!);
    return fromServer ?? driverTargetForRegion(region) ?? kDriverSilverKm;
  }

  static Color _deepen(Color color) => color.computeLuminance() > 0.5
      ? Color.lerp(color, Colors.black, 0.38)!
      : color;

  static int _percentOf(double value, double target) =>
      target <= 0 ? 0 : ((value / target) * 100).round();

  static String _tierLabel(String tier) => tier == 'gold'
      ? 'Gold'
      : tier == 'silver'
      ? 'Silver'
      : 'Bronze';

  @override
  Widget build(BuildContext context) {
    final double target = _target;
    final double km = month.km;
    final int percent = _percentOf(km, target);
    final double progress = target <= 0 ? 0 : (km / target).clamp(0.0, 1.0);
    final Color primary = _deepen(brand?.primary ?? StarsPalette.primary);
    final Color secondary = _deepen(brand?.secondary ?? StarsPalette.secondary);
    final Color tierDot = switch (month.tier) {
      'gold' => _gold,
      'silver' => _silver,
      _ => _bronze,
    };
    final String unitLabel = unitPlate?.trim().isNotEmpty == true
        ? unitPlate!.trim()
        : 'unit belum ditetapkan';
    final String? regionLabel = region?.trim().isNotEmpty == true
        ? region!.trim()
        : null;
    final String nextMessage = month.nextKm == null
        ? 'Tier tertinggi tercapai.'
        : '${formatKmValue(month.kmToNext)} km lagi menuju '
              '${_tierLabel(driverTierForKm(month.nextKm!))} '
              '(${formatKmValue(month.nextKm!)} km).';

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: primary.withValues(alpha: 0.26),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[primary, secondary],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(painter: const _OrigamiPainter()),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.route_rounded,
                        size: 17,
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'KM PERJALANAN',
                          style: StarsText.overline.copyWith(
                            fontSize: 9,
                            letterSpacing: 1.6,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: tierDot,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _tierLabel(month.tier).toUpperCase(),
                              style: StarsText.title.copyWith(
                                fontSize: 10,
                                letterSpacing: 0.6,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${formatKmValue(km)} km',
                              style: StarsText.display.copyWith(
                                fontSize: 30,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Bulan ini · ${month.trips} trip · $unitLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StarsText.body.copyWith(
                                fontSize: 11.5,
                                color: Colors.white.withValues(alpha: 0.78),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            '$percent%',
                            style: StarsText.numeric.copyWith(
                              fontSize: 26,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'dari target',
                            style: StarsText.label.copyWith(
                              fontSize: 9.5,
                              color: Colors.white.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Target ${formatKmValue(target)} km',
                          style: StarsText.label.copyWith(
                            fontSize: 10,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                      if (regionLabel != null)
                        Text(
                          regionLabel,
                          style: StarsText.label.copyWith(
                            fontSize: 10,
                            color: Colors.white.withValues(alpha: 0.62),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _TierStep(
                          color: _bronze,
                          label: 'Bronze',
                          percent: 0,
                          km: 0,
                          active: month.tier == 'bronze',
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _TierStep(
                          color: _silver,
                          label: 'Silver',
                          percent: _percentOf(month.silverKm, target),
                          km: month.silverKm,
                          active: month.tier == 'silver',
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _TierStep(
                          color: _gold,
                          label: 'Gold',
                          percent: _percentOf(month.goldKm, target),
                          km: month.goldKm,
                          active: month.tier == 'gold',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    nextMessage,
                    style: StarsText.label.copyWith(
                      fontSize: 10,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                  if (footer != null) ...<Widget>[
                    const SizedBox(height: 6),
                    footer!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu anak tangga tier: persentase ambang terhadap target bulanan
/// (target = 100%), contoh: Riau 6.000 km → Silver 100%, Gold 117%;
/// Kalteng 7.000 km → Silver 86%, Gold 100%.
class _TierStep extends StatelessWidget {
  const _TierStep({
    required this.color,
    required this.label,
    required this.percent,
    required this.km,
    required this.active,
  });

  final Color color;
  final String label;
  final int percent;
  final double km;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: active ? 0.22 : 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: active ? 0.42 : 0.16),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.overline.copyWith(
                    fontSize: 7.5,
                    letterSpacing: 0.9,
                    color: Colors.white.withValues(alpha: active ? 0.95 : 0.68),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '$percent%',
            style: StarsText.title.copyWith(
              fontSize: 14,
              color: Colors.white.withValues(alpha: active ? 1 : 0.82),
            ),
          ),
          Text(
            km <= 0 ? 'mulai' : '${formatKmValue(km)} km',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: StarsText.label.copyWith(
              fontSize: 8.5,
              color: Colors.white.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lipatan origami: beberapa facet putih transparan + garis tekuk tipis.
class _OrigamiPainter extends CustomPainter {
  const _OrigamiPainter();

  @override
  void paint(Canvas canvas, Size size) {
    Paint fill(double alpha) =>
        Paint()..color = Colors.white.withValues(alpha: alpha);
    final Paint crease = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 1;

    final Path topRight = Path()
      ..moveTo(size.width, 0)
      ..lineTo(size.width * 0.55, 0)
      ..lineTo(size.width, size.height * 0.62)
      ..close();
    canvas.drawPath(topRight, fill(0.10));

    final Path topShard = Path()
      ..moveTo(size.width * 0.42, 0)
      ..lineTo(size.width * 0.62, 0)
      ..lineTo(size.width * 0.40, size.height * 0.46)
      ..close();
    canvas.drawPath(topShard, fill(0.07));

    final Path bottomLeft = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.70)
      ..lineTo(size.width * 0.36, size.height)
      ..close();
    canvas.drawPath(bottomLeft, fill(0.06));

    final Path bottomShard = Path()
      ..moveTo(size.width * 0.62, size.height)
      ..lineTo(size.width * 0.34, size.height)
      ..lineTo(size.width * 0.72, size.height * 0.58)
      ..close();
    canvas.drawPath(bottomShard, fill(0.05));

    canvas.drawLine(
      Offset(size.width * 0.55, 0),
      Offset(size.width, size.height * 0.62),
      crease,
    );
    canvas.drawLine(
      Offset(size.width * 0.40, 0),
      Offset(size.width * 0.34, size.height),
      crease,
    );
  }

  @override
  bool shouldRepaint(covariant _OrigamiPainter oldDelegate) => false;
}
