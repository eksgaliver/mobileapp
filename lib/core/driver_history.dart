import 'api_client.dart';
import 'auth_service.dart';
import 'driver_finance.dart';
import 'driver_tier.dart';

/// Satu bulan pada track record KM supir.
class DriverMonthStat {
  const DriverMonthStat({
    required this.period,
    required this.km,
    required this.trips,
    required this.wage,
  });

  factory DriverMonthStat.fromJson(Map<String, dynamic> data) {
    return DriverMonthStat(
      period: data['period']?.toString() ?? '',
      km: (data['km'] as num?)?.toDouble() ?? 0,
      trips: (data['trips'] as num?)?.toInt() ?? 0,
      wage: (data['wage'] as num?)?.toDouble() ?? 0,
    );
  }

  final String period;
  final double km;
  final int trips;
  final double wage;
}

/// Satu hari pada rincian KM/trip bulan berjalan.
class DriverDayStat {
  const DriverDayStat({
    required this.date,
    required this.km,
    required this.trips,
  });

  factory DriverDayStat.fromJson(Map<String, dynamic> data) {
    return DriverDayStat(
      date: data['date']?.toString() ?? '',
      km: (data['km'] as num?)?.toDouble() ?? 0,
      trips: (data['trips'] as num?)?.toInt() ?? 0,
    );
  }

  final String date;
  final double km;
  final int trips;
}

/// Satu jawaban DO 5 menit: diterima, ditolak, atau diabaikan.
class DriverDoHistory {
  const DriverDoHistory({
    required this.id,
    required this.status,
    required this.routeCode,
    required this.customer,
    required this.origin,
    required this.destination,
    required this.sjNumber,
    required this.plateNumber,
    required this.km,
    required this.wage,
    required this.matrixDate,
    required this.createdAt,
    required this.respondedAt,
  });

  factory DriverDoHistory.fromJson(Map<String, dynamic> data) {
    return DriverDoHistory(
      id: data['id']?.toString() ?? '',
      status: data['status']?.toString() ?? 'pending',
      routeCode: data['routeCode']?.toString(),
      customer: data['customer']?.toString(),
      origin: data['origin']?.toString(),
      destination: data['destination']?.toString(),
      sjNumber: data['sjNumber']?.toString(),
      plateNumber: data['plateNumber']?.toString(),
      km: (data['km'] as num?)?.toDouble(),
      wage: (data['wage'] as num?)?.toDouble() ?? 0,
      matrixDate: data['matrixDate']?.toString(),
      createdAt: DateTime.tryParse(data['createdAt']?.toString() ?? ''),
      respondedAt: DateTime.tryParse(data['respondedAt']?.toString() ?? ''),
    );
  }

  final String id;
  final String status;
  final String? routeCode;
  final String? customer;
  final String? origin;
  final String? destination;
  final String? sjNumber;
  final String? plateNumber;
  final double? km;
  final double wage;
  final String? matrixDate;
  final DateTime? createdAt;
  final DateTime? respondedAt;
}

/// Ringkasan bulan berjalan + ambang tier (logika sama dengan beranda supir).
class DriverMonthSummary {
  const DriverMonthSummary({
    required this.period,
    required this.km,
    required this.trips,
    required this.wage,
    required this.tier,
    required this.nextKm,
    required this.kmToNext,
    required this.silverKm,
    required this.goldKm,
  });

  factory DriverMonthSummary.fromJson(Map<String, dynamic> data) {
    final double km = (data['km'] as num?)?.toDouble() ?? 0;
    final double silver =
        (data['silverKm'] as num?)?.toDouble() ?? kDriverSilverKm;
    final double gold = (data['goldKm'] as num?)?.toDouble() ?? kDriverGoldKm;
    final normalized = normalizeDriverMonth(
      km: km,
      silverKm: silver,
      goldKm: gold,
      tier: data['tier']?.toString() ?? 'bronze',
      nextKm: (data['nextKm'] as num?)?.toDouble(),
    );
    return DriverMonthSummary(
      period: data['period']?.toString() ?? '',
      km: km,
      trips: (data['trips'] as num?)?.toInt() ?? 0,
      wage: (data['wage'] as num?)?.toDouble() ?? 0,
      tier: normalized.tier,
      nextKm: normalized.nextKm,
      kmToNext: normalized.kmToNext,
      silverKm: normalized.silverKm,
      goldKm: normalized.goldKm,
    );
  }

  final String period;
  final double km;
  final int trips;
  final double wage;
  final String tier;
  final double? nextKm;
  final double kmToNext;
  final double silverKm;
  final double goldKm;
}

class DriverUnit {
  const DriverUnit({required this.plateNumber, this.brand, this.model});

  factory DriverUnit.fromJson(Map<String, dynamic> data) {
    return DriverUnit(
      plateNumber: data['plateNumber']?.toString() ?? '',
      brand: data['brand']?.toString(),
      model: data['model']?.toString(),
    );
  }

  final String plateNumber;
  final String? brand;
  final String? model;

  String get label {
    final String name = <String?>[brand, model]
        .whereType<String>()
        .where((String value) => value.trim().isNotEmpty)
        .join(' ');
    return name.isEmpty ? plateNumber : '$plateNumber · $name';
  }
}

/// Track record KM/trip supir dari `GET /mobile/driver-history`.
class DriverHistory {
  const DriverHistory({
    required this.period,
    required this.employeeName,
    required this.employeeCode,
    required this.photo,
    required this.unit,
    required this.kmRepair,
    required this.month,
    required this.months,
    required this.days,
    required this.doHistory,
  });

  factory DriverHistory.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic> employee = data['employee'] is Map
        ? Map<String, dynamic>.from(data['employee'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> month = data['month'] is Map
        ? Map<String, dynamic>.from(data['month'] as Map)
        : const <String, dynamic>{};
    return DriverHistory(
      period: data['period']?.toString() ?? month['period']?.toString() ?? '',
      employeeName: employee['name']?.toString(),
      employeeCode: employee['code']?.toString(),
      photo: employee['photo']?.toString(),
      unit: data['unit'] is Map
          ? DriverUnit.fromJson(Map<String, dynamic>.from(data['unit'] as Map))
          : null,
      kmRepair: data['kmRepair'] is Map
          ? DriverKmRepair.fromJson(
              Map<String, dynamic>.from(data['kmRepair'] as Map),
            )
          : null,
      month: DriverMonthSummary.fromJson(month),
      months: (data['months'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) =>
                DriverMonthStat.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(),
      days: (data['days'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) => DriverDayStat.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(),
      doHistory: (data['doHistory'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) =>
                DriverDoHistory.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(),
    );
  }

  final String period;
  final String? employeeName;
  final String? employeeCode;
  final String? photo;
  final DriverUnit? unit;
  final DriverKmRepair? kmRepair;
  final DriverMonthSummary month;
  final List<DriverMonthStat> months;
  final List<DriverDayStat> days;
  final List<DriverDoHistory> doHistory;
}

/// KM tanpa desimal dengan pemisah ribuan titik (gaya Indonesia).
String formatKmValue(double value) {
  final String digits = value.round().abs().toString();
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < digits.length; i += 1) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return value < 0 ? '-$out' : out.toString();
}

String driverHistoryErrorMessage(Object error) {
  if (error is ApiException) {
    return switch (error.message) {
      'driver_required' => 'Menu ini khusus akun supir.',
      'employee_required' => 'Akun ini belum terhubung ke data karyawan.',
      'employee_not_found' => 'Data supir tidak ditemukan. Hubungi HRD.',
      _ => error.message,
    };
  }
  return 'Riwayat KM tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
}

/// Klien track record KM/trip supir (tab Histori & KPI supir).
final class DriverHistoryService {
  DriverHistoryService._();

  static final DriverHistoryService instance = DriverHistoryService._();

  Future<DriverHistory> load() async {
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
    }
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/mobile/driver-history',
      token: token,
    );
    return DriverHistory.fromJson(data);
  }
}
