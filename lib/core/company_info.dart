import 'api_client.dart';
import 'auth_service.dart';
import 'driver_tier.dart';

/// Orang penting pada halaman Perusahaan (koordinator, kepala wilayah, pimpinan).
class InfoPerson {
  const InfoPerson({
    required this.id,
    required this.name,
    this.code,
    this.photo,
    this.position,
    this.phone,
    this.email,
  });

  factory InfoPerson.fromJson(Map<String, dynamic> data) => InfoPerson(
    id: data['id']?.toString() ?? '',
    name: data['name']?.toString() ?? '',
    code: data['code']?.toString(),
    photo: data['photo']?.toString(),
    position: data['position']?.toString(),
    phone: data['phone']?.toString(),
    email: data['email']?.toString(),
  );

  final String id;
  final String name;
  final String? code;
  final String? photo;
  final String? position;
  final String? phone;
  final String? email;

  String get initials {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ST';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }
}

/// Pool/titik absensi shift supir, lengkap dengan koordinat radius.
class InfoPool {
  const InfoPool({
    required this.id,
    required this.name,
    this.region,
    this.latitude,
    this.longitude,
    this.radiusMeters,
  });

  factory InfoPool.fromJson(Map<String, dynamic> data) => InfoPool(
    id: data['id']?.toString() ?? '',
    name: data['name']?.toString() ?? '',
    region: data['region']?.toString(),
    latitude: (data['latitude'] as num?)?.toDouble(),
    longitude: (data['longitude'] as num?)?.toDouble(),
    radiusMeters: (data['radiusMeters'] as num?)?.toDouble(),
  );

  final String id;
  final String name;
  final String? region;
  final double? latitude;
  final double? longitude;
  final double? radiusMeters;

  bool get hasCoordinates => latitude != null && longitude != null;
}

/// Target KM + capaian bulan berjalan.
class InfoKm {
  const InfoKm({
    required this.targetKm,
    required this.kmMonth,
    required this.tripsMonth,
    required this.tier,
    required this.silverKm,
    required this.goldKm,
    this.targetSource,
    this.region,
  });

  factory InfoKm.fromJson(Map<String, dynamic> data) {
    final double km = (data['kmMonth'] as num?)?.toDouble() ?? 0;
    final double silver =
        (data['silverKm'] as num?)?.toDouble() ?? kDriverSilverKm;
    final double gold = (data['goldKm'] as num?)?.toDouble() ?? kDriverGoldKm;
    final normalized = normalizeDriverMonth(
      km: km,
      silverKm: silver,
      goldKm: gold,
      tier: data['tier']?.toString() ?? 'bronze',
    );
    return InfoKm(
      targetKm: normalizeDriverTargetKm(
        (data['targetKm'] as num?)?.toDouble() ?? 0,
      ),
      kmMonth: km,
      tripsMonth: (data['tripsMonth'] as num?)?.toInt() ?? 0,
      tier: normalized.tier,
      silverKm: normalized.silverKm,
      goldKm: normalized.goldKm,
      targetSource: data['targetSource']?.toString(),
      region: data['region']?.toString(),
    );
  }

  final double targetKm;
  final double kmMonth;
  final int tripsMonth;
  final String tier;
  final double silverKm;
  final double goldKm;
  final String? targetSource;
  final String? region;

  double get progress => targetKm <= 0 ? 0 : (kmMonth / targetKm).clamp(0, 1);
}

class CompanyInfo {
  const CompanyInfo({
    required this.companyName,
    required this.companyCode,
    this.companyLegalName,
    required this.employeeName,
    required this.employeeCode,
    required this.employeeRegion,
    required this.unitPlate,
    required this.pools,
    required this.km,
    this.coordinator,
    this.regionalHead,
    this.regionalHeadW1,
    this.regionalHeadW3,
    this.ceo,
    this.chiefMarketing,
    this.chiefRelation,
    this.chiefInternal,
    this.kpi,
  });

  factory CompanyInfo.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic> company = data['company'] is Map
        ? Map<String, dynamic>.from(data['company'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> employee = data['employee'] is Map
        ? Map<String, dynamic>.from(data['employee'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> unit = data['unit'] is Map
        ? Map<String, dynamic>.from(data['unit'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> km = data['km'] is Map
        ? Map<String, dynamic>.from(data['km'] as Map)
        : const <String, dynamic>{};
    InfoPerson? person(Object? value) => value is Map
        ? InfoPerson.fromJson(Map<String, dynamic>.from(value))
        : null;

    return CompanyInfo(
      companyName: company['name']?.toString() ?? '',
      companyCode: company['code']?.toString() ?? '',
      companyLegalName: company['legalName']?.toString(),
      employeeName: employee['name']?.toString() ?? '',
      employeeCode: employee['code']?.toString() ?? '',
      employeeRegion: employee['region']?.toString(),
      unitPlate: unit['plate']?.toString(),
      pools: (data['pool'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map((Map row) => InfoPool.fromJson(Map<String, dynamic>.from(row)))
          .toList(),
      km: InfoKm.fromJson(km),
      coordinator: person(data['coordinator']),
      regionalHead: person(data['regionalHead']),
      regionalHeadW1: person(data['regionalHeadW1']),
      regionalHeadW3: person(data['regionalHeadW3']),
      ceo: person(data['ceo']),
      chiefMarketing: person(data['chiefMarketing']),
      chiefRelation: person(data['chiefRelation']),
      chiefInternal: person(data['chiefInternal']),
      kpi: person(data['kpi']),
    );
  }

  final String companyName;
  final String companyCode;
  final String? companyLegalName;
  final String employeeName;
  final String employeeCode;
  final String? employeeRegion;
  final String? unitPlate;
  final List<InfoPool> pools;
  final InfoKm km;
  final InfoPerson? coordinator;
  final InfoPerson? regionalHead;
  final InfoPerson? regionalHeadW1;
  final InfoPerson? regionalHeadW3;
  final InfoPerson? ceo;
  final InfoPerson? chiefMarketing;
  final InfoPerson? chiefRelation;
  final InfoPerson? chiefInternal;
  final InfoPerson? kpi;
}

/// Data halaman Perusahaan: pool, koordinator, kepala wilayah, pimpinan, KM.
Future<CompanyInfo> fetchCompanyInfo() async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/info',
    token: token,
  );
  return CompanyInfo.fromJson(data);
}
