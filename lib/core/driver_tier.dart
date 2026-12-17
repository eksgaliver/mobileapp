/// Ambang tier perjalanan supir per bulan (Bronze/Silver/Gold).
///
/// Server tetap sumber utama lewat `silverKm`/`goldKm` pada payload; nilai di
/// sini hanya cadangan bila payload lama belum menyertakan ambangnya.
/// Bronze 0-5.999 km, Silver 6.000-6.999 km, Gold 7.000 km ke atas.
const double kDriverSilverKm = 6000;
const double kDriverGoldKm = 7000;

/// Target KM lama 2.500 km dianggap 6.000 km (aturan berjalan).
double normalizeDriverTargetKm(double value) =>
    value == 2500 ? kDriverSilverKm : value;

/// Target bulanan per wilayah (PRD D.4): Riau (PK) dan Kalimantan Timur (KT)
/// 6.000 km; Kalimantan Tengah (KH) dan Kalimantan Barat (KB) 7.000 km.
/// Null bila wilayah tidak dikenali, supaya pemanggil memakai target server.
double? driverTargetForRegion(String? region) {
  final String text = (region ?? '').trim().toLowerCase();
  if (text.isEmpty) return null;
  if (text == 'pk' ||
      text == 'kt' ||
      text.contains('riau') ||
      text.contains('kaltim') ||
      text.contains('kalimantan timur')) {
    return kDriverSilverKm;
  }
  if (text == 'kh' ||
      text == 'kb' ||
      text.contains('kalteng') ||
      text.contains('kalbar') ||
      text.contains('kalimantan tengah') ||
      text.contains('kalimantan barat')) {
    return kDriverGoldKm;
  }
  return null;
}

/// Ambang lama yang masih dikirim API/cache sebelum aturan 6.000/7.000 km.
const double _legacySilverKm = 2500;
const double _legacyGoldKm = 5000;

String driverTierForKm(double km) => km >= kDriverGoldKm
    ? 'gold'
    : km >= kDriverSilverKm
    ? 'silver'
    : 'bronze';

/// Menormalkan payload tier lama (2.500/5.000 km) ke aturan 6.000/7.000 km.
/// Nilai non-legacy tetap dipakai apa adanya dari server.
({double silverKm, double goldKm, String tier, double? nextKm, double kmToNext})
normalizeDriverMonth({
  required double km,
  required double silverKm,
  required double goldKm,
  required String tier,
  double? nextKm,
}) {
  final bool legacy =
      silverKm == _legacySilverKm ||
      goldKm == _legacyGoldKm ||
      nextKm == _legacySilverKm ||
      nextKm == _legacyGoldKm;
  final double silver = silverKm == _legacySilverKm
      ? kDriverSilverKm
      : silverKm;
  final double gold = goldKm == _legacyGoldKm ? kDriverGoldKm : goldKm;
  final String rawTier = tier.trim().toLowerCase();
  final String normalizedTier =
      legacy || !const <String>['bronze', 'silver', 'gold'].contains(rawTier)
      ? driverTierForKm(km)
      : rawTier;
  final double? rawNext = nextKm == _legacySilverKm
      ? kDriverSilverKm
      : nextKm == _legacyGoldKm
      ? kDriverGoldKm
      : nextKm;
  final double? normalizedNext = normalizedTier == 'gold'
      ? null
      : rawNext ?? (normalizedTier == 'silver' ? gold : silver);
  return (
    silverKm: silver,
    goldKm: gold,
    tier: normalizedTier,
    nextKm: normalizedNext,
    kmToNext: normalizedNext == null
        ? 0
        : (normalizedNext - km).clamp(0.0, double.infinity).toDouble(),
  );
}
