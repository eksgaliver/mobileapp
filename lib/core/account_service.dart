import 'api_client.dart';
import 'auth_service.dart';

/// Satu aturan kekuatan sandi — cermin dari `ChangePasswordForm` Next.js
/// (`components/account/ChangePasswordForm.tsx`).
class PasswordRule {
  const PasswordRule({
    required this.id,
    required this.label,
    required this.test,
  });

  final String id;
  final String label;
  final bool Function(String value) test;
}

final List<PasswordRule> passwordRules = <PasswordRule>[
  PasswordRule(
    id: 'length',
    label: 'Minimal 8 karakter',
    test: (String value) => value.length >= 8,
  ),
  PasswordRule(
    id: 'case',
    label: 'Huruf besar & kecil',
    test: (String value) =>
        RegExp(r'[a-z]').hasMatch(value) && RegExp(r'[A-Z]').hasMatch(value),
  ),
  PasswordRule(
    id: 'digit',
    label: 'Mengandung angka',
    test: (String value) => RegExp(r'\d').hasMatch(value),
  ),
  PasswordRule(
    id: 'symbol',
    label: 'Mengandung simbol',
    test: (String value) => RegExp(r'[^A-Za-z0-9]').hasMatch(value),
  ),
];

/// Skor 0–100 seperti `scorePassword` di web.
int scorePassword(String value) {
  if (value.isEmpty) return 0;
  final int passed = passwordRules
      .where((PasswordRule rule) => rule.test(value))
      .length;
  return ((passed / passwordRules.length) * 100).round();
}

/// Pesan manusiawi untuk kode error `/account/change-password`.
String passwordErrorMessage(Object error) {
  if (error is ApiException) {
    return switch (error.message) {
      'wrong_current_password' => 'Sandi saat ini tidak sesuai.',
      'password_unchanged' => 'Sandi baru harus berbeda dari sandi saat ini.',
      'password_too_short' => 'Sandi baru minimal 8 karakter.',
      'password_onboarding' =>
        'Jangan memakai sandi sementara "onboarding". Pilih sandi pribadi.',
      'user_not_found' => 'Akun tidak ditemukan. Login ulang lalu coba lagi.',
      _ => error.message,
    };
  }
  return 'Gagal mengubah sandi. Periksa koneksi lalu coba lagi.';
}

/// Perubahan sandi lewat `POST /account/change-password` (endpoint yang sama
/// dengan dashboard Next.js). Server juga menyalin sandi ke Better Auth dan
/// mematikan flag `mustChangePassword`.
final class AccountService {
  AccountService._();

  static final AccountService instance = AccountService._();

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
    }

    final Map<String, dynamic> data = await ApiClient.instance.postJson(
      '/account/change-password',
      token: token,
      body: <String, Object?>{
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      },
    );
    // Server menaikkan versi token setiap sandi berubah; simpan tiket baru
    // supaya perangkat ini tidak langsung ditolak 401.
    final String renewed = data['token']?.toString().trim() ?? '';
    if (renewed.isNotEmpty) {
      final Object? rawExpiry = data['expiresIn'];
      await AuthTokenStore.instance.renewToken(
        token: renewed,
        expiresInSeconds: rawExpiry is num ? rawExpiry.toInt() : 43200,
      );
    }
    // Server sudah menghapus flag; simpan juga di perangkat agar splash tidak
    // mengunci workspace lagi.
    await AuthTokenStore.instance.markPasswordChanged();
  }
}
