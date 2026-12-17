import 'api_client.dart';
import 'auth_service.dart';

/// URL foto profil karyawan.
///
/// Bucket S3 bersifat privat: `/people/employees/photo/<key>` membalas URL
/// presigned sebagai JSON (Accept: application/json). URL itu yang dipakai
/// `Image.network`, tanpa header Bearer — S3 menolak dua mekanisme auth dalam
/// satu request.
final class ProfilePhotoService {
  ProfilePhotoService._();

  static final ProfilePhotoService instance = ProfilePhotoService._();

  final Map<String, String> _urls = <String, String>{};
  final Map<String, DateTime> _expiresAt = <String, DateTime>{};

  /// Presigned URL berlaku singkat; cache 10 menit lalu ambil ulang.
  static const Duration _ttl = Duration(minutes: 10);

  Future<String?> urlFor(String? key) async {
    final String value = key?.trim() ?? '';
    if (value.isEmpty) return null;
    if (value.startsWith('http') || value.startsWith('data:')) return value;

    final String? objectKey = _objectKey(value);
    if (objectKey == null) return null;

    final String? cached = _urls[objectKey];
    final DateTime? expiry = _expiresAt[objectKey];
    if (cached != null && expiry != null && expiry.isAfter(DateTime.now())) {
      return cached;
    }

    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) return null;
    try {
      final Map<String, dynamic> data = await ApiClient.instance.getJson(
        '/people/employees/photo/${Uri.encodeComponent(objectKey)}',
        token: token,
      );
      final String url = data['url']?.toString() ?? '';
      if (url.isEmpty) return null;
      _urls[objectKey] = url;
      _expiresAt[objectKey] = DateTime.now().add(_ttl);
      return url;
    } catch (_) {
      // Foto bukan data kritis: biarkan avatar kembali ke inisial.
      return null;
    }
  }

  /// Menerima key bucket (`employees/...`) atau path API
  /// (`/people/employees/photo/employees/...`).
  static String? _objectKey(String value) {
    const String marker = '/people/employees/photo/';
    if (value.startsWith('employees/')) return value;
    final int index = value.indexOf(marker);
    if (index < 0) return null;
    final String key = Uri.decodeComponent(
      value.substring(index + marker.length),
    ).trim();
    return key.isEmpty ? null : key;
  }

  /// Dipanggil setelah foto profil baru disetujui/diunggah.
  void invalidate([String? key]) {
    if (key == null) {
      _urls.clear();
      _expiresAt.clear();
      return;
    }
    _urls.remove(key.trim());
    _expiresAt.remove(key.trim());
  }
}
