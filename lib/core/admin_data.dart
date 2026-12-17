import 'api_client.dart';
import 'auth_service.dart';

/// Satu baris direktori karyawan untuk workspace super admin. Datanya dari
/// `GET /people/employees?mine=1`: membership tenant milik akun, jadi super
/// admin tetap mendapat daftar walau bukan kepala departemen.
class AdminEmployee {
  const AdminEmployee({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.status,
    this.photo,
    this.position,
    this.phone,
    this.email,
    this.joinDate,
  });

  factory AdminEmployee.fromJson(Map<String, dynamic> data) {
    return AdminEmployee(
      id: data['id']?.toString() ?? '',
      code: data['employeeCode']?.toString() ?? '',
      name: data['fullName']?.toString() ?? '',
      type: data['type']?.toString() ?? '',
      status: data['status']?.toString() ?? 'active',
      photo: data['photo']?.toString(),
      position: data['position']?.toString(),
      phone: data['phone']?.toString(),
      email: data['email']?.toString(),
      joinDate: DateTime.tryParse(data['joinDate']?.toString() ?? ''),
    );
  }

  final String id;
  final String code;
  final String name;

  /// Tipe karyawan ERP: `D` supir, `S`/`MK`/`K`/`M` karyawan kantor.
  final String type;
  final String status;
  final String? photo;
  final String? position;
  final String? phone;
  final String? email;
  final DateTime? joinDate;

  bool get isDriver => type == 'D';
  bool get isActive => status == 'active';

  String get typeLabel => isDriver ? 'Supir' : 'Karyawan';

  String get statusLabel => switch (status) {
    'active' => 'Aktif',
    'resigned' => 'Resign',
    'inactive' => 'Nonaktif',
    _ => status,
  };

  String get initialsLabel {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ST';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }
}

/// Direktori karyawan satu tenant untuk workspace super admin. `companyId`
/// dipilih dari daftar perusahaan; tanpa itu server memakai membership default.
Future<List<AdminEmployee>> fetchAdminEmployees({String? companyId}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final String scope = companyId == null || companyId.isEmpty
      ? 'mine=1'
      : 'companyId=${Uri.encodeQueryComponent(companyId)}';
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/people/employees?$scope',
    token: token,
  );
  return (data['employees'] as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map((Map row) => AdminEmployee.fromJson(Map<String, dynamic>.from(row)))
      .where((AdminEmployee row) => row.id.isNotEmpty && row.name.isNotEmpty)
      .toList();
}
