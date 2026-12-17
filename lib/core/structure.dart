import 'api_client.dart';
import 'auth_service.dart';

/// Satu jabatan pada bagan organisasi (`/mobile/structure`).
class StructurePosition {
  const StructurePosition({
    required this.id,
    required this.name,
    required this.parentId,
    required this.level,
    required this.department,
    this.tier,
    this.jobdesk,
    this.linkKind,
    this.chartPlaced = false,
    this.chartX,
    this.chartY,
    this.linkOffsetY = 0,
    this.isActive = true,
  });

  factory StructurePosition.fromJson(Map<String, dynamic> data) {
    return StructurePosition(
      id: data['id']?.toString() ?? '',
      name: data['name']?.toString() ?? '',
      parentId: data['parentId']?.toString(),
      level: (data['level'] as num?)?.toInt(),
      department: data['department']?.toString(),
      tier: data['tier']?.toString(),
      jobdesk: data['jobdesk']?.toString(),
      linkKind: data['linkKind']?.toString(),
      chartPlaced: data['chartPlaced'] == true,
      chartX: (data['chartX'] as num?)?.toDouble(),
      chartY: (data['chartY'] as num?)?.toDouble(),
      linkOffsetY: (data['linkOffsetY'] as num?)?.toDouble() ?? 0,
      isActive: data['isActive'] != false,
    );
  }

  final String id;
  final String name;
  final String? parentId;
  final int? level;
  final String? department;

  /// F1–F4 (front), S1–S4 (support), OTH (others).
  final String? tier;

  /// Teks jobdesk yang dicetak di kartu bagan.
  final String? jobdesk;

  /// report | communication | functional | coordination
  final String? linkKind;

  /// Hanya jabatan yang ditempatkan yang digambar di kanvas.
  final bool chartPlaced;
  final double? chartX;
  final double? chartY;
  final double linkOffsetY;
  final bool isActive;
}

/// Garis tambahan (komunikasi/fungsional/koordinasi) antar kartu.
class StructureLink {
  const StructureLink({
    required this.id,
    required this.positionId,
    required this.targetId,
    required this.kind,
  });

  factory StructureLink.fromJson(Map<String, dynamic> data) {
    return StructureLink(
      id: data['id']?.toString() ?? '',
      positionId: data['positionId']?.toString() ?? '',
      targetId: data['targetId']?.toString() ?? '',
      kind: data['kind']?.toString() ?? 'communication',
    );
  }

  final String id;
  final String positionId;
  final String targetId;
  final String kind;
}

/// Anggota aktif yang memegang satu jabatan.
class StructureMember {
  const StructureMember({
    required this.id,
    required this.name,
    required this.positionId,
    this.code,
    this.photo,
    this.position,
    this.department,
    this.region,
    this.phone,
    this.email,
  });

  factory StructureMember.fromJson(Map<String, dynamic> data) {
    return StructureMember(
      id: data['id']?.toString() ?? '',
      name: data['name']?.toString() ?? '',
      positionId: data['positionId']?.toString(),
      code: data['code']?.toString(),
      photo: data['photo']?.toString(),
      position: data['position']?.toString(),
      department: data['department']?.toString(),
      region: data['region']?.toString(),
      phone: data['phone']?.toString(),
      email: data['email']?.toString(),
    );
  }

  final String id;
  final String name;
  final String? positionId;
  final String? code;
  final String? photo;
  final String? position;
  final String? department;
  final String? region;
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

class OrgStructure {
  const OrgStructure({
    required this.positions,
    required this.members,
    this.links = const <StructureLink>[],
    this.meId,
  });

  final List<StructurePosition> positions;
  final List<StructureMember> members;
  final List<StructureLink> links;

  /// ID karyawan yang sedang login (untuk penanda "Kamu ada di sini").
  final String? meId;

  List<StructureMember> membersOf(String positionId) =>
      members.where((StructureMember m) => m.positionId == positionId).toList();

  /// Jabatan yang dipegang karyawan yang login, bila ada di bagan.
  String? get myPositionId {
    final String? id = meId;
    if (id == null || id.isEmpty) return null;
    for (final StructureMember member in members) {
      if (member.id == id) return member.positionId;
    }
    return null;
  }
}

/// Bagan jabatan + pemegang jabatan perusahaan akun yang login.
Future<OrgStructure> fetchStructure() async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/structure',
    token: token,
  );
  final List<StructurePosition> positions =
      (data['positions'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) =>
                StructurePosition.fromJson(Map<String, dynamic>.from(row)),
          )
          .where((StructurePosition p) => p.id.isNotEmpty)
          .toList();
  final List<StructureMember> members =
      (data['members'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) =>
                StructureMember.fromJson(Map<String, dynamic>.from(row)),
          )
          .where((StructureMember m) => m.id.isNotEmpty)
          .toList();
  final List<StructureLink> links =
      (data['links'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) => StructureLink.fromJson(Map<String, dynamic>.from(row)),
          )
          .where((StructureLink link) => link.id.isNotEmpty)
          .toList();
  return OrgStructure(
    positions: positions,
    members: members,
    links: links,
    meId: data['me']?.toString(),
  );
}
