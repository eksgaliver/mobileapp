import 'dart:async';

import 'api_client.dart';
import 'auth_service.dart';
import 'company_brand.dart';
import 'driver_tier.dart';
import 'offline_cache.dart';

/// Profil ringkas dari `/mobile/home`.
class HomeEmployee {
  const HomeEmployee({
    required this.id,
    required this.code,
    required this.name,
    required this.nickname,
    required this.type,
    required this.regionName,
    required this.departmentName,
    required this.positionName,
    required this.photo,
    required this.isFieldCoordinator,
  });

  factory HomeEmployee.fromJson(Map<String, dynamic> data) {
    return HomeEmployee(
      id: data['id']?.toString() ?? '',
      code: data['code']?.toString() ?? '',
      name: data['name']?.toString() ?? '',
      nickname: data['nickname']?.toString(),
      type: data['type']?.toString() ?? '',
      regionName: data['regionName']?.toString(),
      departmentName: data['departmentName']?.toString(),
      positionName: data['positionName']?.toString(),
      photo: data['photo']?.toString(),
      isFieldCoordinator: data['isFieldCoordinator'] == true,
    );
  }

  final String id;
  final String code;
  final String name;
  final String? nickname;

  /// `D` = supir.
  final String type;
  final String? regionName;
  final String? departmentName;
  final String? positionName;

  /// Bucket key foto profil (`employees/...`), null bila belum diunggah.
  final String? photo;

  /// Koordinator lapangan: boleh menulis matriks unit di wilayahnya.
  final bool isFieldCoordinator;

  bool get isDriver => type == 'D';

  String get displayName {
    final String nick = nickname?.trim() ?? '';
    return nick.isNotEmpty ? nick : name;
  }

  String get workspace {
    final String role = positionName?.trim().isNotEmpty == true
        ? positionName!.trim()
        : isDriver
        ? 'Supir'
        : 'Karyawan';
    final String region = regionName?.trim() ?? '';
    return region.isEmpty ? role : '$role · $region';
  }
}

class HomeAttendance {
  const HomeAttendance({
    required this.workDate,
    required this.clockInAt,
    required this.clockOutAt,
    required this.status,
    required this.lateMinutes,
  });

  factory HomeAttendance.fromJson(Map<String, dynamic> data) {
    DateTime? parse(Object? value) {
      final String text = value?.toString() ?? '';
      return text.isEmpty ? null : DateTime.tryParse(text)?.toLocal();
    }

    return HomeAttendance(
      workDate: data['workDate']?.toString() ?? '',
      clockInAt: parse(data['clockInAt']),
      clockOutAt: parse(data['clockOutAt']),
      status: data['status']?.toString() ?? '',
      lateMinutes: (data['lateMinutes'] as num?)?.toInt() ?? 0,
    );
  }

  final String workDate;
  final DateTime? clockInAt;
  final DateTime? clockOutAt;
  final String status;
  final int lateMinutes;

  bool get hasClockIn => clockInAt != null;
  bool get hasClockOut => clockOutAt != null;
}

class HomeShiftDay {
  const HomeShiftDay({
    required this.day,
    required this.label,
    required this.workDay,
    required this.start,
    required this.end,
  });

  factory HomeShiftDay.fromJson(Map<String, dynamic> data) {
    return HomeShiftDay(
      day: (data['day'] as num?)?.toInt() ?? 0,
      label: data['label']?.toString() ?? '',
      workDay: data['workDay'] == true,
      start: data['start']?.toString(),
      end: data['end']?.toString(),
    );
  }

  final int day;
  final String label;
  final bool workDay;
  final String? start;
  final String? end;
}

class HomeShift {
  const HomeShift({
    required this.id,
    required this.name,
    required this.days,
    required this.todayStart,
    required this.todayEnd,
  });

  factory HomeShift.fromJson(Map<String, dynamic> data) {
    return HomeShift(
      id: data['id']?.toString() ?? '',
      name: data['name']?.toString() ?? '',
      days: (data['days'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) => HomeShiftDay.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(),
      todayStart: data['todayStart']?.toString(),
      todayEnd: data['todayEnd']?.toString(),
    );
  }

  final String id;
  final String name;
  final List<HomeShiftDay> days;
  final String? todayStart;
  final String? todayEnd;
}

class HomeLeave {
  const HomeLeave({
    required this.entitled,
    required this.used,
    required this.remaining,
    required this.periodStart,
    required this.periodEnd,
  });

  factory HomeLeave.fromJson(Map<String, dynamic> data) {
    return HomeLeave(
      entitled: (data['entitled'] as num?)?.toInt() ?? 12,
      used: (data['used'] as num?)?.toInt() ?? 0,
      remaining: (data['remaining'] as num?)?.toInt() ?? 12,
      periodStart: data['periodStart']?.toString(),
      periodEnd: data['periodEnd']?.toString(),
    );
  }

  final int entitled;
  final int used;
  final int remaining;
  final String? periodStart;
  final String? periodEnd;
}

class HomeAnnouncement {
  const HomeAnnouncement({
    required this.id,
    required this.title,
    required this.body,
    required this.publishedAt,
  });

  factory HomeAnnouncement.fromJson(Map<String, dynamic> data) {
    final String date = data['publishedAt']?.toString() ?? '';
    return HomeAnnouncement(
      id: data['id']?.toString() ?? '',
      title: data['title']?.toString() ?? '',
      body: data['body']?.toString() ?? '',
      publishedAt: date.isEmpty ? null : DateTime.tryParse(date)?.toLocal(),
    );
  }

  final String id;
  final String title;
  final String body;
  final DateTime? publishedAt;
}

class HomeDriver {
  const HomeDriver({
    required this.kmMonth,
    required this.tripsMonth,
    required this.tier,
    required this.nextKm,
    required this.kmToNext,
    required this.silverKm,
    required this.goldKm,
  });

  factory HomeDriver.fromJson(Map<String, dynamic> data) {
    final double km = (data['kmMonth'] as num?)?.toDouble() ?? 0;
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
    return HomeDriver(
      kmMonth: km,
      tripsMonth: (data['tripsMonth'] as num?)?.toInt() ?? 0,
      tier: normalized.tier,
      nextKm: normalized.nextKm,
      kmToNext: normalized.kmToNext,
      silverKm: normalized.silverKm,
      goldKm: normalized.goldKm,
    );
  }

  final double kmMonth;
  final int tripsMonth;
  final String tier;
  final double? nextKm;
  final double kmToNext;
  final double silverKm;
  final double goldKm;
}

class HomeData {
  const HomeData({
    required this.today,
    required this.role,
    required this.companyId,
    required this.company,
    required this.employee,
    required this.attendance,
    required this.shift,
    required this.leave,
    required this.announcements,
    required this.assetCount,
    required this.teamCount,
    required this.driver,
  });

  factory HomeData.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic>? employee = data['employee'] is Map
        ? Map<String, dynamic>.from(data['employee'] as Map)
        : null;
    final Map<String, dynamic>? attendance = data['attendance'] is Map
        ? Map<String, dynamic>.from(data['attendance'] as Map)
        : null;
    final Map<String, dynamic>? shift = data['shift'] is Map
        ? Map<String, dynamic>.from(data['shift'] as Map)
        : null;
    final Map<String, dynamic> leave = data['leave'] is Map
        ? Map<String, dynamic>.from(data['leave'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic>? driver = data['driver'] is Map
        ? Map<String, dynamic>.from(data['driver'] as Map)
        : null;
    final Map<String, dynamic>? company = data['company'] is Map
        ? Map<String, dynamic>.from(data['company'] as Map)
        : null;

    return HomeData(
      today: data['today']?.toString() ?? '',
      role: data['role']?.toString() ?? 'staff',
      companyId: data['companyId']?.toString(),
      company: company == null ? null : CompanyBrand.fromJson(company),
      employee: employee == null ? null : HomeEmployee.fromJson(employee),
      attendance: attendance == null
          ? null
          : HomeAttendance.fromJson(attendance),
      shift: shift == null ? null : HomeShift.fromJson(shift),
      leave: HomeLeave.fromJson(leave),
      announcements:
          (data['announcements'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<Map>()
              .map(
                (Map row) =>
                    HomeAnnouncement.fromJson(Map<String, dynamic>.from(row)),
              )
              .toList(),
      assetCount: (data['assetCount'] as num?)?.toInt() ?? 0,
      teamCount: (data['teamCount'] as num?)?.toInt() ?? 0,
      driver: driver == null ? null : HomeDriver.fromJson(driver),
    );
  }

  final String today;
  final HomeEmployee? employee;
  final HomeAttendance? attendance;
  final HomeShift? shift;
  final HomeLeave leave;
  final List<HomeAnnouncement> announcements;
  final int assetCount;

  /// Jumlah anggota tanggung jawab akun; menu Anggota/Tim saya tampil bila > 0.
  final int teamCount;
  final HomeDriver? driver;

  /// Identitas tenant + palet merek untuk logo beranda/profil.
  final CompanyBrand? company;

  /// Peran akun backend: staff, manager, hr_admin, opr_admin, kpi_admin,
  /// admin, super_admin. Menu approval memakai [ApprovalAccess].
  final String role;
  final String? companyId;
}

/// Ambil semua data beranda dalam satu panggilan.
Future<HomeData> fetchHomeData() async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/home',
    token: token,
  );
  unawaited(writePayloadCache('home', data));
  return HomeData.fromJson(data);
}
