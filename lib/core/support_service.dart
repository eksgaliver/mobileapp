import 'api_client.dart';
import 'auth_service.dart';

/// Aduan karyawan (support ticket) — bentuknya sama dengan `SupportTicket`
/// di dashboard web `/support` (`lib/support.ts`).
class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.kind,
    required this.message,
    required this.status,
    required this.note,
    required this.handledByName,
    required this.handledAt,
    required this.createdAt,
    this.companyId,
    this.companyName,
    this.companyCode,
  });

  factory SupportTicket.fromJson(Map<String, dynamic> data) {
    DateTime? parse(Object? value) {
      final String text = value?.toString() ?? '';
      return text.isEmpty ? null : DateTime.tryParse(text)?.toLocal();
    }

    final Map<String, dynamic> company = data['company'] is Map
        ? Map<String, dynamic>.from(data['company'] as Map)
        : const <String, dynamic>{};
    return SupportTicket(
      id: data['id']?.toString() ?? '',
      kind: data['kind']?.toString() ?? 'employee_complaint',
      message: data['message']?.toString() ?? '',
      status: data['status']?.toString() ?? 'open',
      note: data['note']?.toString(),
      handledByName: data['handledByName']?.toString(),
      handledAt: parse(data['handledAt']),
      createdAt: parse(data['createdAt']) ?? DateTime.now(),
      companyId: data['companyId']?.toString() ?? company['id']?.toString(),
      companyName: company['name']?.toString(),
      companyCode: company['code']?.toString(),
    );
  }

  final String id;
  final String kind;
  final String message;
  final String status;
  final String? note;
  final String? handledByName;
  final DateTime? handledAt;
  final DateTime createdAt;

  /// Tenant asal aduan; super admin melihat inbox lintas perusahaan.
  final String? companyId;
  final String? companyName;
  final String? companyCode;

  bool get isDone => status == 'resolved' || status == 'rejected';

  /// Label yang sama dengan `SUPPORT_STATUS_LABEL` di web.
  String get statusLabel => switch (status) {
    'in_progress' => 'Diproses',
    'resolved' => 'Selesai',
    'rejected' => 'Ditolak',
    _ => 'Baru',
  };

  /// Label yang sama dengan `KIND_LABEL` di inbox HR.
  String get kindLabel => switch (kind) {
    'resign_appeal' => 'Banding resign',
    _ => 'Aduan aplikasi',
  };
}

/// Pesan manusiawi untuk error `/appeals/me`.
String supportErrorMessage(Object error) {
  if (error is ApiException) {
    return switch (error.message) {
      'too_many_attempts' =>
        'Batas 5 aduan per hari sudah tercapai. Coba lagi besok.',
      'employee_required' => 'Akun ini belum terhubung ke data karyawan.',
      'ticket_create_failed' => 'Aduan gagal disimpan. Coba lagi.',
      _ => error.message,
    };
  }
  return 'Aduan gagal diproses. Periksa koneksi lalu coba lagi.';
}

/// Aduan quick action mobile: kirim dan baca balasan HRD dari `/support`.
final class SupportService {
  SupportService._();

  static final SupportService instance = SupportService._();

  Future<String> _token() async {
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
    }
    return token;
  }

  /// Aduan milik akun ini, terbaru dulu (maks 50 di server).
  Future<List<SupportTicket>> listMine() async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/appeals/me',
      token: token,
    );
    return (data['tickets'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map(
          (Map row) => SupportTicket.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList();
  }

  /// Inbox HRD (`GET /appeals`): seluruh aduan tenant. Super admin membaca
  /// semua perusahaan; peran hr_admin/admin membaca tenant-nya sendiri.
  Future<List<SupportTicket>> listAll() async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/appeals',
      token: token,
    );
    return (data['tickets'] as List<dynamic>? ?? const <dynamic>[])
        .whereType<Map>()
        .map(
          (Map row) => SupportTicket.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList();
  }

  /// Kirim aduan baru; server membatasi 5 aduan per hari.
  Future<SupportTicket> create(String message) async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.postJson(
      '/appeals/me',
      token: token,
      body: <String, Object?>{'message': message.trim()},
    );
    final Map<String, dynamic>? ticket = data['ticket'] is Map
        ? Map<String, dynamic>.from(data['ticket'] as Map)
        : null;
    if (ticket == null) {
      throw const ApiException('Server tidak mengembalikan data aduan.');
    }
    return SupportTicket.fromJson(ticket);
  }
}
