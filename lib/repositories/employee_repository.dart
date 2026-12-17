import '../core/api_client.dart';
import '../core/api_config.dart';
import '../core/auth_service.dart';
import '../models/nfc_card.dart';
import '../nfc/mifare_classic_parser.dart';

/// Memanggil backend kita sendiri (proxy) untuk profil karyawan dari kode kartu.
class EmployeeRepository {
  /// Null bila kode tidak valid atau tidak ada di perusahaan ini.
  Future<NfcEmployee?> findByCode(String code, {String baseUrl = ''}) async {
    if (!MifareClassicParser.employeeIdPattern.hasMatch(code)) return null;

    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
    }

    final String path = '/mobile/employee/${Uri.encodeComponent(code)}';
    final String override = baseUrl.trim();
    final Map<String, dynamic> data;
    try {
      if (override.isEmpty) {
        data = await ApiClient.instance.getJson(path, token: token);
      } else {
        final String? base = ApiConfig.normalizeUrl(override);
        if (base == null) {
          throw const ApiException(
            'Base URL NFC tidak valid. Periksa pengaturan.',
          );
        }
        data = await ApiClient.instance.getUrl('$base$path', token: token);
      }
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }

    final Map<String, dynamic>? employee = data['employee'] is Map
        ? Map<String, dynamic>.from(data['employee'] as Map)
        : null;
    return employee == null ? null : NfcEmployee.fromJson(employee);
  }
}
