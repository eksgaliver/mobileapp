import 'api_client.dart';
import 'auth_service.dart';
import 'finance_job.dart';

/// Jenis halaman Job yang ditentukan server dari divisi/jabatan akun.
enum JobKind { finance, coordinator, relation, empty }

JobKind _jobKind(String? value) {
  return switch (value) {
    'finance' => JobKind.finance,
    'coordinator' => JobKind.coordinator,
    'relation' => JobKind.relation,
    _ => JobKind.empty,
  };
}

String? _text(Object? value) {
  final String parsed = value?.toString().trim() ?? '';
  return parsed.isEmpty ? null : parsed;
}

double? _number(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

int _integer(Object? value) {
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

/// Satu DO di halaman Job divisi Relation (read-only).
class RelationJob {
  const RelationJob({
    required this.id,
    required this.doNumber,
    required this.date,
    required this.status,
    required this.customer,
    required this.routeCode,
    required this.origin,
    required this.destination,
    required this.units,
    required this.cargoType,
    required this.notes,
  });

  factory RelationJob.fromJson(Map<String, dynamic> data) {
    return RelationJob(
      id: data['id']?.toString() ?? '',
      doNumber: _text(data['doNumber']),
      date: _text(data['date']),
      status: _text(data['status']) ?? 'pending',
      customer: _text(data['customer']),
      routeCode: _text(data['routeCode']),
      origin: _text(data['origin']),
      destination: _text(data['destination']),
      units: _integer(data['units']),
      cargoType: _text(data['cargoType']),
      notes: _text(data['notes']),
    );
  }

  final String id;
  final String? doNumber;
  final String? date;
  final String status;
  final String? customer;
  final String? routeCode;
  final String? origin;
  final String? destination;
  final int units;
  final String? cargoType;
  final String? notes;
}

class CoordinatorJobUnit {
  const CoordinatorJobUnit({
    required this.id,
    required this.plate,
    required this.status,
    required this.driver,
    required this.latestStatus,
    required this.latestDate,
    required this.latestKm,
    required this.inputToday,
  });

  factory CoordinatorJobUnit.fromJson(Map<String, dynamic> data) {
    return CoordinatorJobUnit(
      id: data['id']?.toString() ?? '',
      plate: _text(data['plate']) ?? 'Unit',
      status: _text(data['status']) ?? 'active',
      driver: _text(data['driver']),
      latestStatus: _text(data['latestStatus']),
      latestDate: _text(data['latestDate']),
      latestKm: _number(data['latestKm']),
      inputToday: data['inputToday'] == true,
    );
  }

  final String id;
  final String plate;
  final String status;
  final String? driver;
  final String? latestStatus;
  final String? latestDate;
  final double? latestKm;
  final bool inputToday;

  bool get hasDriver => (driver ?? '').trim().isNotEmpty;
}

class CoordinatorJobSummary {
  const CoordinatorJobSummary({
    required this.units,
    required this.withDriver,
    required this.inputToday,
    required this.tripsToday,
  });

  const CoordinatorJobSummary.empty()
    : units = 0,
      withDriver = 0,
      inputToday = 0,
      tripsToday = 0;

  factory CoordinatorJobSummary.fromJson(Map<String, dynamic> data) {
    return CoordinatorJobSummary(
      units: _integer(data['units']),
      withDriver: _integer(data['withDriver']),
      inputToday: _integer(data['inputToday']),
      tripsToday: _integer(data['tripsToday']),
    );
  }

  final int units;
  final int withDriver;
  final int inputToday;
  final int tripsToday;
}

/// Payload `/mobile/job`: satu halaman yang menyesuaikan divisi akun.
class JobOverview {
  const JobOverview({
    required this.kind,
    required this.month,
    required this.employeeName,
    required this.department,
    required this.position,
    required this.financeJobs,
    required this.relationJobs,
    required this.coordinatorSummary,
    required this.coordinatorUnits,
  });

  factory JobOverview.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic> employee = data['employee'] is Map
        ? Map<String, dynamic>.from(data['employee'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> relation = data['relation'] is Map
        ? Map<String, dynamic>.from(data['relation'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> coordinator = data['coordinator'] is Map
        ? Map<String, dynamic>.from(data['coordinator'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> finance = data['finance'] is Map
        ? Map<String, dynamic>.from(data['finance'] as Map)
        : const <String, dynamic>{};

    final List<FinanceJob> financeJobs =
        (finance['rows'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map>()
            .map(
              (Map row) => FinanceJob.fromJson(Map<String, dynamic>.from(row)),
            )
            .where((FinanceJob job) => job.id.isNotEmpty)
            .toList();
    final List<RelationJob> relationJobs =
        (relation['rows'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map>()
            .map(
              (Map row) => RelationJob.fromJson(Map<String, dynamic>.from(row)),
            )
            .where((RelationJob job) => job.id.isNotEmpty)
            .toList();
    final List<CoordinatorJobUnit> coordinatorUnits =
        (coordinator['units'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<Map>()
            .map(
              (Map row) =>
                  CoordinatorJobUnit.fromJson(Map<String, dynamic>.from(row)),
            )
            .where((CoordinatorJobUnit unit) => unit.id.isNotEmpty)
            .toList();

    return JobOverview(
      kind: _jobKind(data['kind']?.toString()),
      month: data['month']?.toString() ?? '',
      employeeName: _text(employee['name']) ?? 'Karyawan',
      department: _text(employee['department']),
      position: _text(employee['position']),
      financeJobs: financeJobs,
      relationJobs: relationJobs,
      coordinatorSummary: coordinator.isEmpty
          ? const CoordinatorJobSummary.empty()
          : CoordinatorJobSummary.fromJson(
              coordinator['summary'] is Map
                  ? Map<String, dynamic>.from(coordinator['summary'] as Map)
                  : const <String, dynamic>{},
            ),
      coordinatorUnits: coordinatorUnits,
    );
  }

  final JobKind kind;
  final String month;
  final String employeeName;
  final String? department;
  final String? position;
  final List<FinanceJob> financeJobs;
  final List<RelationJob> relationJobs;
  final CoordinatorJobSummary coordinatorSummary;
  final List<CoordinatorJobUnit> coordinatorUnits;
}

/// Ambil isi halaman Job sesuai akun yang login.
Future<JobOverview> fetchJobOverview({String? month}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final String query = month == null || month.trim().isEmpty
      ? ''
      : '?month=${Uri.encodeQueryComponent(month.trim())}';
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/job$query',
    token: token,
  );
  return JobOverview.fromJson(data);
}
