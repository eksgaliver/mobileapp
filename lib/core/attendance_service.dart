import 'dart:async';
import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

import 'api_client.dart';
import 'auth_service.dart';

/// Satu titik absensi (geofence) milik shift karyawan.
class AttendancePoint {
  const AttendancePoint({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.timezone,
    this.regionName,
  });

  factory AttendancePoint.fromJson(Map<String, dynamic> data) {
    return AttendancePoint(
      id: data['id']?.toString() ?? '',
      name: data['name']?.toString() ?? 'Titik absensi',
      latitude: (data['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (data['longitude'] as num?)?.toDouble() ?? 0,
      radiusMeters: (data['radiusMeters'] as num?)?.toDouble() ?? 150,
      timezone: data['timezone']?.toString() ?? 'Asia/Jakarta',
      regionName: data['regionName']?.toString(),
    );
  }

  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final String timezone;
  final String? regionName;
}

/// Baris presensi hari ini dari `/attendance/clock-in` dan `clock-out`.
class AttendanceRecord {
  const AttendanceRecord({
    required this.workDate,
    required this.clockInAt,
    required this.clockOutAt,
    required this.status,
    required this.lateMinutes,
    this.selfieUrl,
    this.clockOutSelfieUrl,
  });

  factory AttendanceRecord.fromJson(Map<String, dynamic> data) {
    DateTime? parse(Object? value) {
      final String text = value?.toString() ?? '';
      return text.isEmpty ? null : DateTime.tryParse(text)?.toLocal();
    }

    return AttendanceRecord(
      workDate: data['workDate']?.toString() ?? '',
      clockInAt: parse(data['clockInAt']),
      clockOutAt: parse(data['clockOutAt']),
      status: data['status']?.toString() ?? '',
      lateMinutes: (data['lateMinutes'] as num?)?.toInt() ?? 0,
      selfieUrl: data['selfieUrl']?.toString(),
      clockOutSelfieUrl: data['clockOutSelfieUrl']?.toString(),
    );
  }

  final String workDate;
  final DateTime? clockInAt;
  final DateTime? clockOutAt;
  final String status;
  final int lateMinutes;

  /// Key foto timestamp absen masuk dan absen pulang (dua slot per hari).
  final String? selfieUrl;
  final String? clockOutSelfieUrl;

  bool get hasClockIn => clockInAt != null;
  bool get hasClockOut => clockOutAt != null;
  bool get hasClockInPhoto => (selfieUrl ?? '').isNotEmpty;
  bool get hasClockOutPhoto => (clockOutSelfieUrl ?? '').isNotEmpty;
  bool get isLate => status.toUpperCase() == 'LATE' || lateMinutes > 0;
}

/// Konteks clock-in mobile: karyawan, tanggal kerja Jakarta, presensi hari ini,
/// dan titik absensi yang diizinkan untuk shift-nya.
class AttendanceContext {
  const AttendanceContext({
    required this.today,
    required this.employeeId,
    required this.shiftId,
    required this.record,
    required this.points,
  });

  factory AttendanceContext.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic>? attendance = data['attendance'] is Map
        ? Map<String, dynamic>.from(data['attendance'] as Map)
        : null;
    return AttendanceContext(
      today: data['today']?.toString() ?? '',
      employeeId: data['employeeId']?.toString() ?? '',
      shiftId: data['shiftId']?.toString(),
      record: attendance == null ? null : AttendanceRecord.fromJson(attendance),
      points: (data['points'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) =>
                AttendancePoint.fromJson(Map<String, dynamic>.from(row)),
          )
          .where((AttendancePoint point) => point.id.isNotEmpty)
          .toList(),
    );
  }

  final String today;
  final String employeeId;
  final String? shiftId;
  final AttendanceRecord? record;
  final List<AttendancePoint> points;
}

/// Titik terdekat beserta jarak perangkat ke titik itu.
class AttendancePointMatch {
  const AttendancePointMatch({
    required this.point,
    required this.distanceMeters,
  });

  final AttendancePoint point;
  final double distanceMeters;

  bool get inside => distanceMeters <= point.radiusMeters;
}

class AttendanceException implements Exception {
  const AttendanceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Jarak dua koordinat dalam meter (haversine).
double distanceMeters({
  required double fromLatitude,
  required double fromLongitude,
  required double toLatitude,
  required double toLongitude,
}) {
  const double earthRadius = 6371000;
  final double lat1 = fromLatitude * math.pi / 180;
  final double lat2 = toLatitude * math.pi / 180;
  final double dLat = (toLatitude - fromLatitude) * math.pi / 180;
  final double dLng = (toLongitude - fromLongitude) * math.pi / 180;
  final double a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(lat1) * math.cos(lat2) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

/// Titik absensi terdekat dari posisi perangkat, atau null bila belum diatur.
AttendancePointMatch? nearestAttendancePoint(
  List<AttendancePoint> points,
  double latitude,
  double longitude,
) {
  AttendancePointMatch? best;
  for (final AttendancePoint point in points) {
    final double distance = distanceMeters(
      fromLatitude: latitude,
      fromLongitude: longitude,
      toLatitude: point.latitude,
      toLongitude: point.longitude,
    );
    if (best == null || distance < best.distanceMeters) {
      best = AttendancePointMatch(point: point, distanceMeters: distance);
    }
  }
  return best;
}

/// Pesan manusiawi untuk kode error absensi dari API.
String attendanceErrorMessage(Object error) {
  if (error is ApiException) {
    return switch (error.message) {
      'location_out_of_range' => 'Posisi Anda di luar radius titik absensi. Dekati lokasi lalu coba lagi.',
      'location_not_in_shift' =>
        'Titik ini bukan lokasi shift Anda. Hubungi HRD bila jadwal bergeser.',
      'location_not_found' => 'Titik absensi tidak ditemukan. Muat ulang data.',
      'employee_not_found' => 'Data karyawan untuk akun ini tidak ditemukan.',
      'employee_required' => 'Akun ini belum terhubung ke data karyawan.',
      'NOT_FOUND' =>
        'Endpoint absensi belum ada di server (API masih versi lama). '
            'Restart/deploy ulang backend lalu coba lagi.',
      'storage_not_configured' =>
        'Penyimpanan foto belum dikonfigurasi server. Hubungi admin.',
      'attachment_too_large' => 'Foto terlalu besar. Ambil ulang foto.',
      'attachment_type_invalid' => 'Format foto tidak didukung.',
      'profile_photo_missing' => 'Foto profil belum ada. Ajukan/unggah foto profil dulu sebelum absensi.',
      'selfie_required' => 'Foto selfie absensi wajib diambil.',
      'face_not_detected' => 'Wajah tidak terdeteksi pada foto. Ambil ulang dengan wajah terlihat jelas.',
      'spoof_detected' =>
        'Verifikasi gagal: gunakan wajah asli, bukan foto atau layar.',
      'face_mismatch' => 'Wajah tidak cocok dengan foto profil. Pastikan yang absen adalah pemilik akun.',
      'face_service_unavailable' =>
        'Layanan verifikasi wajah sedang tidak tersedia. Hubungi admin.',
      _ => error.message,
    };
  }
  if (error is AttendanceException) return error.message;
  return 'Absensi gagal diproses. Coba lagi.';
}

/// Klien absensi mobile: titik geofence, selfie, clock-in, dan clock-out.
final class AttendanceService {
  AttendanceService._();

  static final AttendanceService instance = AttendanceService._();

  Future<String> _token() async {
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) {
      throw const AttendanceException(
        'Sesi tidak ditemukan. Silakan login ulang.',
      );
    }
    return token;
  }

  Future<AttendanceContext> loadContext() async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/mobile/attendance-points',
      token: token,
    );
    return AttendanceContext.fromJson(data);
  }

  /// Posisi perangkat sekarang; meminta izin lokasi bila belum diberikan.
  Future<Position> currentPosition() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const AttendanceException(
        'Lokasi perangkat mati. Aktifkan GPS lalu coba lagi.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const AttendanceException(
        'Izin lokasi ditolak. Absensi membutuhkan lokasi untuk geofence.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const AttendanceException(
        'Izin lokasi diblokir permanen. Buka Pengaturan aplikasi untuk mengizinkan.',
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 25),
        ),
      );
    } on TimeoutException {
      throw const AttendanceException(
        'Lokasi tidak terbaca dalam 25 detik. Coba di area terbuka.',
      );
    }
  }

  /// Unggah selfie ke object storage; mengembalikan key untuk `selfieUrl`.
  Future<String?> uploadSelfie(String path) async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.postMultipart(
      '/mobile/attendance/selfie',
      files: <String, String>{'file': path},
      token: token,
    );
    final String key = data['key']?.toString() ?? '';
    return key.isEmpty ? null : key;
  }

  Future<AttendanceRecord> clockIn({
    required AttendanceContext context,
    required AttendancePoint point,
    required Position position,
    String? selfieKey,
  }) async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.postJson(
      '/attendance/clock-in',
      token: token,
      body: <String, Object?>{
        'employeeId': context.employeeId,
        'locationId': point.id,
        'workDate': context.today,
        'latitude': position.latitude,
        'longitude': position.longitude,
        'clockInAt': DateTime.now().toUtc().toIso8601String(),
        'isMockLocation': position.isMocked,
        'source': 'mobile',
        if (selfieKey != null && selfieKey.isNotEmpty) 'selfieUrl': selfieKey,
      },
    );
    final Map<String, dynamic>? attendance = data['attendance'] is Map
        ? Map<String, dynamic>.from(data['attendance'] as Map)
        : null;
    if (attendance == null) {
      throw const AttendanceException(
        'Server tidak mengembalikan data absensi.',
      );
    }
    return AttendanceRecord.fromJson(attendance);
  }

  Future<AttendanceRecord> clockOut({
    required String employeeId,
    required String workDate,
    String? selfieKey,
  }) async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.postJson(
      '/attendance/clock-out',
      token: token,
      body: <String, Object?>{
        'employeeId': employeeId,
        'workDate': workDate,
        'clockOutAt': DateTime.now().toUtc().toIso8601String(),
        'source': 'mobile',
        if (selfieKey != null && selfieKey.isNotEmpty) 'selfieUrl': selfieKey,
      },
    );
    final Map<String, dynamic>? attendance = data['attendance'] is Map
        ? Map<String, dynamic>.from(data['attendance'] as Map)
        : null;
    if (attendance == null) {
      throw const AttendanceException(
        'Server tidak mengembalikan data absensi.',
      );
    }
    return AttendanceRecord.fromJson(attendance);
  }

  /// Rekap pribadi bulan `period` (`YYYY-MM`) — endpoint yang sama dengan
  /// `/attendance/history` di dashboard web.
  Future<AttendanceHistory> loadHistory(String period) async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/attendance/history?period=$period',
      token: token,
    );
    return AttendanceHistory.fromJson(
      data['history'] is Map
          ? Map<String, dynamic>.from(data['history'] as Map)
          : data,
    );
  }
}

/// Satu hari pada rekap presensi pribadi (`/attendance/history`).
class AttendanceHistoryDay {
  const AttendanceHistoryDay({
    required this.date,
    required this.day,
    required this.weekday,
    required this.isSunday,
    required this.status,
    required this.lateMinutes,
    required this.clockInAt,
    required this.clockOutAt,
  });

  factory AttendanceHistoryDay.fromJson(Map<String, dynamic> data) {
    DateTime? parse(Object? value) {
      final String text = value?.toString() ?? '';
      return text.isEmpty ? null : DateTime.tryParse(text)?.toLocal();
    }

    return AttendanceHistoryDay(
      date: data['date']?.toString() ?? '',
      day: (data['day'] as num?)?.toInt() ?? 0,
      weekday: (data['weekday'] as num?)?.toInt() ?? 0,
      isSunday: data['isSunday'] == true,
      status: data['status']?.toString(),
      lateMinutes: (data['lateMinutes'] as num?)?.toInt() ?? 0,
      clockInAt: parse(data['clockInAt']),
      clockOutAt: parse(data['clockOutAt']),
    );
  }

  final String date;
  final int day;
  final int weekday;
  final bool isSunday;
  final String? status;
  final int lateMinutes;
  final DateTime? clockInAt;
  final DateTime? clockOutAt;

  bool get hasRecord => status != null && status!.isNotEmpty;
}

/// Rekap presensi satu periode bulanan (`YYYY-MM`), personal per akun.
class AttendanceHistory {
  const AttendanceHistory({
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.employeeCode,
    required this.employeeName,
    required this.employeeType,
    required this.days,
    required this.counts,
  });

  factory AttendanceHistory.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic> employee = data['employee'] is Map
        ? Map<String, dynamic>.from(data['employee'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> counts = data['counts'] is Map
        ? Map<String, dynamic>.from(data['counts'] as Map)
        : const <String, dynamic>{};
    return AttendanceHistory(
      period: data['period']?.toString() ?? '',
      startDate: data['startDate']?.toString() ?? '',
      endDate: data['endDate']?.toString() ?? '',
      employeeCode: employee['code']?.toString(),
      employeeName: employee['name']?.toString(),
      employeeType: employee['type']?.toString(),
      days: (data['days'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) =>
                AttendanceHistoryDay.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(),
      counts: counts.map(
        (String key, Object? value) =>
            MapEntry<String, int>(key, (value as num?)?.toInt() ?? 0),
      ),
    );
  }

  final String period;
  final String startDate;
  final String endDate;
  final String? employeeCode;
  final String? employeeName;
  final String? employeeType;
  final List<AttendanceHistoryDay> days;
  final Map<String, int> counts;

  /// Hanya hari yang punya status tercatat (L/OFF tetap ditampilkan).
  List<AttendanceHistoryDay> get recordedDays =>
      days.where((AttendanceHistoryDay day) => day.hasRecord).toList();

  int count(Iterable<String> codes) =>
      codes.fold<int>(0, (int sum, String code) => sum + (counts[code] ?? 0));
}
