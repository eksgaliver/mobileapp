import 'api_client.dart';
import 'auth_service.dart';

/// URL presigned logo perusahaan.
///
/// Bucket S3 privat: `/master/companies/logo/<key>` membalas JSON `{url}` bila
/// `Accept: application/json` (aplikasi mobile), dan 302 untuk browser. URL
/// presigned tidak boleh menerima header Bearer lagi.
final class CompanyLogoService {
  CompanyLogoService._();

  static final CompanyLogoService instance = CompanyLogoService._();

  final Map<String, String> _urls = <String, String>{};
  final Map<String, DateTime> _expiresAt = <String, DateTime>{};

  static const Duration _ttl = Duration(minutes: 10);

  Future<String?> urlFor(String? path) async {
    final String value = path?.trim() ?? '';
    if (value.isEmpty) return null;
    if (value.startsWith('http') || value.startsWith('data:')) return value;

    final String? key = _objectKey(value);
    if (key == null) return null;

    final String? cached = _urls[key];
    final DateTime? expiry = _expiresAt[key];
    if (cached != null && expiry != null && expiry.isAfter(DateTime.now())) {
      return cached;
    }

    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) return null;
    try {
      final Map<String, dynamic> data = await ApiClient.instance.getJson(
        '/master/companies/logo/${Uri.encodeComponent(key)}',
        token: token,
      );
      final String url = data['url']?.toString() ?? '';
      if (url.isEmpty) return null;
      _urls[key] = url;
      _expiresAt[key] = DateTime.now().add(_ttl);
      return url;
    } catch (_) {
      // Logo bukan data kritis: avatar/monogram tetap tampil.
      return null;
    }
  }

  void invalidate() {
    _urls.clear();
    _expiresAt.clear();
  }

  static String? _objectKey(String value) {
    const String marker = '/master/companies/logo/';
    if (value.startsWith('logos/')) return value;
    final int index = value.indexOf(marker);
    if (index < 0) return null;
    final String key = Uri.decodeComponent(
      value.substring(index + marker.length),
    ).trim();
    return key.isEmpty ? null : key;
  }
}
