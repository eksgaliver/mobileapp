import 'api_client.dart';
import 'auth_service.dart';

/// Kategori menu approval dan hak keputusan sesuai peran akun backend.
class ApprovalAccess {
  const ApprovalAccess(this.role);

  final String role;

  bool get hasAccess => role != 'staff' && role.isNotEmpty;

  List<String> get categories {
    switch (role) {
      case 'super_admin':
      case 'admin':
        return const <String>['hrd', 'operations', 'management', 'kpi'];
      case 'hr_admin':
        return const <String>['hrd'];
      case 'opr_admin':
        return const <String>['operations'];
      case 'manager':
        return const <String>['operations', 'management'];
      case 'kpi_admin':
        return const <String>['kpi'];
      default:
        return const <String>[];
    }
  }

  /// HRD (perubahan profil) diputuskan hr_admin/admin ke atas.
  bool get canDecideHrd =>
      const <String>['super_admin', 'hr_admin', 'admin'].contains(role);

  /// Operasional (KM, DO) diputuskan opr_admin/admin ke atas.
  bool get canDecideOperations =>
      const <String>['super_admin', 'opr_admin', 'admin'].contains(role);
}

class ProfileChangeRow {
  const ProfileChangeRow({
    required this.id,
    required this.employeeName,
    required this.employeeCode,
    required this.position,
    required this.current,
    required this.changes,
    required this.photo,
    required this.currentPhoto,
    required this.note,
    required this.requestedAt,
  });

  factory ProfileChangeRow.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic> payload = data['payload'] is Map
        ? Map<String, dynamic>.from(data['payload'] as Map)
        : const <String, dynamic>{};
    final Map<String, dynamic> current = data['current'] is Map
        ? Map<String, dynamic>.from(data['current'] as Map)
        : const <String, dynamic>{};
    final Map<String, String> changes = <String, String>{};
    for (final String key in <String>['nickname', 'phone', 'address']) {
      final String value = payload[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) changes[key] = value;
    }
    return ProfileChangeRow(
      id: data['id']?.toString() ?? '',
      employeeName: data['employeeName']?.toString() ?? 'Karyawan',
      employeeCode: data['employeeCode']?.toString(),
      position: data['position']?.toString(),
      current: <String, String?>{
        'nickname': current['nickname']?.toString(),
        'phone': current['phone']?.toString(),
        'address': current['address']?.toString(),
      },
      changes: changes,
      photo: data['photo']?.toString(),
      currentPhoto: data['currentPhoto']?.toString(),
      note: data['note']?.toString(),
      requestedAt: DateTime.tryParse(data['requestedAt']?.toString() ?? '')
          ?.toLocal(),
    );
  }

  final String id;
  final String employeeName;
  final String? employeeCode;
  final String? position;
  final Map<String, String?> current;
  final Map<String, String> changes;
  final String? photo;
  final String? currentPhoto;
  final String? note;
  final DateTime? requestedAt;
}

class KmChangeRow {
  const KmChangeRow({
    required this.id,
    required this.customer,
    required this.originLabel,
    required this.destinationLabel,
    required this.currentKm,
    required this.distanceKm,
    required this.effectiveDate,
    required this.note,
    required this.requestedAt,
  });

  factory KmChangeRow.fromJson(Map<String, dynamic> data) {
    return KmChangeRow(
      id: data['id']?.toString() ?? '',
      customer: data['customer']?.toString() ?? 'Tanpa customer',
      originLabel: data['originLabel']?.toString() ?? '—',
      destinationLabel: data['destinationLabel']?.toString() ?? '—',
      currentKm: data['currentKm']?.toString(),
      distanceKm: data['distanceKm']?.toString(),
      effectiveDate: data['effectiveDate']?.toString(),
      note: data['note']?.toString(),
      requestedAt: DateTime.tryParse(data['requestedAt']?.toString() ?? '')
          ?.toLocal(),
    );
  }

  final String id;
  final String customer;
  final String originLabel;
  final String destinationLabel;
  final String? currentKm;
  final String? distanceKm;
  final String? effectiveDate;
  final String? note;
  final DateTime? requestedAt;
}

class DeliveryChangeRow {
  const DeliveryChangeRow({
    required this.id,
    required this.doNumber,
    required this.customer,
    required this.routeCode,
    required this.requestedUnits,
    required this.payload,
    required this.requestedAt,
  });

  factory DeliveryChangeRow.fromJson(Map<String, dynamic> data) {
    return DeliveryChangeRow(
      id: data['id']?.toString() ?? '',
      doNumber: data['doNumber']?.toString(),
      customer: data['customer']?.toString() ?? 'Tanpa customer',
      routeCode: data['routeCode']?.toString(),
      requestedUnits: (data['requestedUnits'] as num?)?.toInt() ?? 0,
      payload: data['payload'] is Map
          ? Map<String, dynamic>.from(data['payload'] as Map)
          : const <String, dynamic>{},
      requestedAt: DateTime.tryParse(data['requestedAt']?.toString() ?? '')
          ?.toLocal(),
    );
  }

  final String id;
  final String? doNumber;
  final String customer;
  final String? routeCode;
  final int requestedUnits;
  final Map<String, dynamic> payload;
  final DateTime? requestedAt;
}

Future<String> _token() async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  return token;
}

String _scope(String? companyId) =>
    companyId == null || companyId.isEmpty ? '' : '&companyId=$companyId';

Future<List<ProfileChangeRow>> fetchPendingProfileChanges(
  String? companyId,
) async {
  final String token = await _token();
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/people/profile-requests?status=pending${_scope(companyId)}',
    token: token,
  );
  return (data['requests'] as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map(
        (Map row) => ProfileChangeRow.fromJson(Map<String, dynamic>.from(row)),
      )
      .toList();
}

Future<List<KmChangeRow>> fetchPendingKmChanges(String? companyId) async {
  final String token = await _token();
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/marketing/route-km-requests?status=pending${_scope(companyId)}',
    token: token,
  );
  return (data['requests'] as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map((Map row) => KmChangeRow.fromJson(Map<String, dynamic>.from(row)))
      .toList();
}

Future<List<DeliveryChangeRow>> fetchPendingDeliveryChanges(
  String? companyId,
) async {
  final String token = await _token();
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/operations/delivery-order-changes?status=pending${_scope(companyId)}',
    token: token,
  );
  return (data['requests'] as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map(
        (Map row) => DeliveryChangeRow.fromJson(Map<String, dynamic>.from(row)),
      )
      .toList();
}

Future<void> decideProfileChange(
  String id,
  bool approve,
  String? companyId,
) async {
  final String token = await _token();
  final Map<String, Object?> body = <String, Object?>{'approve': approve};
  if (companyId != null) body['companyId'] = companyId;
  await ApiClient.instance.postJson(
    '/people/profile-requests/$id/decide',
    token: token,
    body: body,
  );
}

Future<void> decideKmChange(String id, bool approve, String? companyId) async {
  final String token = await _token();
  final Map<String, Object?> body = <String, Object?>{'approve': approve};
  if (companyId != null) body['companyId'] = companyId;
  await ApiClient.instance.postJson(
    '/marketing/route-km-requests/$id/decision',
    token: token,
    body: body,
  );
}

Future<void> decideDeliveryChange(
  String id,
  bool approve,
  String? companyId,
) async {
  final String token = await _token();
  final Map<String, Object?> body = <String, Object?>{'approve': approve};
  if (companyId != null) body['companyId'] = companyId;
  await ApiClient.instance.postJson(
    '/operations/delivery-order-changes/$id/decide',
    token: token,
    body: body,
  );
}

/// Pesan ramah untuk kode error yang mungkin muncul saat memutuskan.
String approvalErrorText(Object error) {
  if (error is ApiException) {
    switch (error.payload['error']?.toString()) {
      case 'already_decided':
      case 'request_not_found':
      case 'profile_request_not_found':
      case 'fifo_request_not_found':
        return 'Pengajuan ini sudah diputuskan atau tidak lagi tersedia.';
      case 'forbidden':
        return 'Peran akun ini tidak boleh memutuskan antrean tersebut.';
    }
    return error.message;
  }
  return 'Keputusan gagal dikirim: $error';
}
