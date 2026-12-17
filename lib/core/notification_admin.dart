import 'api_client.dart';
import 'auth_service.dart';

/// Notifikasi Send: pengumuman massal ke notification line aplikasi.
///
/// Cerminan `erp-web-dashboard/src/lib/notifications.ts` dan
/// `erp-backend-api/src/models/notification.model.ts`: tanpa daftar karyawan
/// berarti semua karyawan aktif (tag everyone), dengan daftar berarti hanya
/// karyawan itu. Perangkat menampilkannya sebagai notifikasi lokal tanpa dering.
class BroadcastLogRow {
  const BroadcastLogRow({
    required this.batchId,
    required this.title,
    required this.body,
    required this.audience,
    required this.recipients,
    required this.delivered,
    required this.createdAt,
    required this.expiresAt,
  });

  factory BroadcastLogRow.fromJson(Map<String, dynamic> data) {
    return BroadcastLogRow(
      batchId: data['batchId']?.toString(),
      title: data['title']?.toString() ?? '',
      body: data['body']?.toString(),
      audience: data['audience']?.toString() ?? 'everyone',
      recipients: (data['recipients'] as num?)?.toInt() ?? 0,
      delivered: (data['delivered'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(data['createdAt']?.toString() ?? '')
          ?.toLocal(),
      expiresAt: DateTime.tryParse(data['expiresAt']?.toString() ?? '')
          ?.toLocal(),
    );
  }

  final String? batchId;
  final String title;
  final String? body;
  final String audience;
  final int recipients;
  final int delivered;
  final DateTime? createdAt;
  final DateTime? expiresAt;

  bool get isEveryone => audience != 'selected';

  String get audienceLabel => isEveryone ? 'Semua orang' : 'Karyawan terpilih';
}

class BroadcastResult {
  const BroadcastResult({
    required this.batchId,
    required this.audience,
    required this.recipients,
  });

  factory BroadcastResult.fromJson(Map<String, dynamic> data) {
    return BroadcastResult(
      batchId: data['batchId']?.toString() ?? '',
      audience: data['audience']?.toString() ?? 'everyone',
      recipients: (data['recipients'] as num?)?.toInt() ?? 0,
    );
  }

  final String batchId;
  final String audience;
  final int recipients;

  bool get isEveryone => audience != 'selected';
}

/// Peran backend yang boleh mengirim pengumuman (super admin selalu boleh).
bool canSendBroadcasts(String role) =>
    const <String>{'admin', 'super_admin', 'opr_admin'}.contains(role);

/// Peran akun dari sesi tersimpan; fallback ke `/mobile/home` untuk sesi
/// lama yang belum menyimpan peran akun. Super admin tanpa data karyawan
/// tetap terbaca karena perannya ikut token, bukan profil karyawan.
Future<String> fetchAccountRole() async {
  final String stored = await AuthTokenStore.instance.readAccountRole();
  if (stored.trim().isNotEmpty) return stored.trim().toLowerCase();

  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) return '';
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/home',
    token: token,
  );
  return data['role']?.toString() ?? '';
}

/// Kirim pengumuman; `employeeIds` kosong = semua karyawan aktif.
Future<BroadcastResult> sendBroadcast({
  required String title,
  String? body,
  List<String> employeeIds = const <String>[],
  int ttlSeconds = 21600,
}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final Map<String, dynamic> data = await ApiClient.instance.postJson(
    '/notifications/broadcast',
    token: token,
    body: <String, Object?>{
      'title': title,
      if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
      if (employeeIds.isNotEmpty) 'employeeIds': employeeIds,
      'ttlSeconds': ttlSeconds,
    },
  );
  final Map<String, dynamic> broadcast = data['broadcast'] is Map
      ? Map<String, dynamic>.from(data['broadcast'] as Map)
      : const <String, dynamic>{};
  return BroadcastResult.fromJson(broadcast);
}

/// Riwayat pengumuman per batch (terbaru dulu).
Future<List<BroadcastLogRow>> fetchBroadcasts({int limit = 20}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/notifications/broadcasts?limit=$limit',
    token: token,
  );
  return (data['broadcasts'] as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map(
        (Map row) => BroadcastLogRow.fromJson(Map<String, dynamic>.from(row)),
      )
      .toList();
}

/// Format waktu lokal ringkas: "04 Des 14.05".
String broadcastTimeLabel(DateTime? value) {
  if (value == null) return '—';
  const List<String> months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final String day = value.day.toString().padLeft(2, '0');
  final String month = months[value.month - 1];
  final String hour = value.hour.toString().padLeft(2, '0');
  final String minute = value.minute.toString().padLeft(2, '0');
  return '$day $month $hour.$minute';
}
