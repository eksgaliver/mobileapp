import 'api_client.dart';
import 'auth_service.dart';

/// Ringkasan satu perusahaan dari `GET /portal/consolidation` (khusus super
/// admin/admin). Satu baris per perusahaan supaya angka antar-tenant tidak
/// saling menimpa di beranda: headcount, presensi hari ini, armada, dan KM.
class AdminCompanySummary {
  const AdminCompanySummary({
    required this.id,
    required this.code,
    required this.name,
    required this.headcount,
    required this.fleet,
    required this.presentToday,
    required this.attendanceRecorded,
    required this.attendanceRate,
    required this.totalKmToday,
    this.legalName,
  });

  factory AdminCompanySummary.fromJson(Map<String, dynamic> data) {
    double? rate;
    final Object? rawRate = data['attendanceRate'];
    if (rawRate is num) rate = rawRate.toDouble();
    final Object? rawKm = data['totalKmToday'];
    return AdminCompanySummary(
      id: data['id']?.toString() ?? '',
      code: data['code']?.toString() ?? '',
      name: data['name']?.toString() ?? '',
      legalName: data['legalName']?.toString(),
      headcount: (data['headcount'] as num?)?.toInt() ?? 0,
      fleet: (data['fleet'] as num?)?.toInt() ?? 0,
      presentToday: (data['presentToday'] as num?)?.toInt() ?? 0,
      attendanceRecorded: (data['attendanceRecorded'] as num?)?.toInt() ?? 0,
      attendanceRate: rate,
      totalKmToday: rawKm is num ? rawKm : 0,
    );
  }

  final String id;
  final String code;
  final String name;
  final String? legalName;
  final int headcount;
  final int fleet;
  final int presentToday;
  final int attendanceRecorded;
  final double? attendanceRate;
  final num totalKmToday;

  /// Operasional & marketing hanya untuk PT. WMPL. Tenant lain memakai
  /// aplikasi untuk absensi harian dan kebutuhan HR saja.
  bool get isWmpl => code.trim().toUpperCase() == 'WMPL';

  String get displayName {
    final String legal = legalName?.trim() ?? '';
    return legal.isNotEmpty ? legal : name;
  }

  String get initial {
    final String source = name.trim().isNotEmpty ? name.trim() : code.trim();
    if (source.isEmpty) return '?';
    return source.substring(0, 1).toUpperCase();
  }

  String get attendanceLabel =>
      attendanceRecorded == 0 ? '—' : '$presentToday/$attendanceRecorded';

  String get rateLabel {
    final double? rate = attendanceRate;
    if (rate == null) return '—';
    return '${rate.toStringAsFixed(1).replaceAll('.', ',')}%';
  }
}

/// Daftar perusahaan aktif beserta ringkasannya; WMPL selalu paling atas.
Future<List<AdminCompanySummary>> fetchAdminCompanies() async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/portal/consolidation',
    token: token,
  );
  final List<AdminCompanySummary> rows =
      (data['companies'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) =>
                AdminCompanySummary.fromJson(Map<String, dynamic>.from(row)),
          )
          .where((AdminCompanySummary row) => row.id.isNotEmpty)
          .toList()
        ..sort((AdminCompanySummary a, AdminCompanySummary b) {
          if (a.isWmpl != b.isWmpl) return a.isWmpl ? -1 : 1;
          return a.name.compareTo(b.name);
        });
  return rows;
}

/// "1234" -> "1.234" untuk chip angka di kartu perusahaan.
String formatCount(num value) {
  final String text = value.round().toString();
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < text.length; i += 1) {
    if (i > 0 && (text.length - i) % 3 == 0) out.write('.');
    out.write(text[i]);
  }
  return out.toString();
}
