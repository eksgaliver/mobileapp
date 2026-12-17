import 'api_client.dart';
import 'auth_service.dart';

/// Anggota yang menjadi tanggung jawab akun ini (`GET /mobile/team`).
class TeamMember {
  const TeamMember({
    required this.id,
    required this.code,
    required this.name,
    required this.photo,
    required this.type,
    required this.position,
    required this.department,
    required this.region,
    required this.phone,
    required this.email,
    required this.joinDate,
    this.departmentId,
    this.managerName,
    this.approverName,
  });

  factory TeamMember.fromJson(Map<String, dynamic> data) {
    return TeamMember(
      id: data['id']?.toString() ?? '',
      code: data['code']?.toString(),
      name: data['name']?.toString() ?? 'Karyawan',
      photo: data['photo']?.toString(),
      type: data['type']?.toString(),
      position: data['position']?.toString(),
      department: data['department']?.toString(),
      region: data['region']?.toString(),
      phone: data['phone']?.toString(),
      email: data['email']?.toString(),
      joinDate: data['joinDate']?.toString(),
      departmentId: data['departmentId']?.toString(),
      managerName: data['managerName']?.toString(),
      approverName: data['approverName']?.toString(),
    );
  }

  final String id;
  final String? code;
  final String name;
  final String? photo;
  final String? type;
  final String? position;
  final String? department;
  final String? region;
  final String? phone;
  final String? email;
  final String? joinDate;
  final String? departmentId;
  final String? managerName;

  /// Atasan approval: manajer langsung atau kepala departemen.
  final String? approverName;

  String get initials {
    final List<String> parts = name
        .split(' ')
        .where((String part) => part.trim().isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ST';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }
}

/// Hasil `/mobile/team`: daftar anggota + cakupan yang dipakai server.
class TeamOverview {
  const TeamOverview({
    required this.members,
    this.scope = 'direct',
    this.department,
    this.headName,
    this.isDepartmentHead = false,
  });

  static const TeamOverview empty = TeamOverview(members: <TeamMember>[]);

  final List<TeamMember> members;

  /// `department` untuk kepala departemen, `direct` untuk atasan langsung.
  final String scope;
  final String? department;
  final String? headName;
  final bool isDepartmentHead;

  bool get isDepartmentScope => scope == 'department' || isDepartmentHead;
}

/// Ambil anggota tanggung jawab akun ini; kosong bila tidak punya anggota.
Future<TeamOverview> fetchTeam() async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/team',
    token: token,
  );
  final List<TeamMember> members =
      (data['team'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map((Map row) => TeamMember.fromJson(Map<String, dynamic>.from(row)))
          .where((TeamMember member) => member.id.isNotEmpty)
          .toList();
  return TeamOverview(
    members: members,
    scope: data['scope']?.toString() ?? 'direct',
    department: data['department']?.toString(),
    headName: data['headName']?.toString(),
    isDepartmentHead: data['isDepartmentHead'] == true,
  );
}
