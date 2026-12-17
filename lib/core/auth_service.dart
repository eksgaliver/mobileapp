import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';
import 'app_role.dart';

class LoginSession {
  const LoginSession({
    required this.token,
    required this.expiresInSeconds,
    required this.mustChangePassword,
    required this.principal,
    required this.profile,
  });

  factory LoginSession.fromJson(Map<String, dynamic> data) {
    return LoginSession(
      token: data['token']?.toString().trim() ?? '',
      expiresInSeconds: _intValue(data['expiresIn'], fallback: 43200),
      mustChangePassword: _boolValue(data['mustChangePassword']),
      principal: _mapValue(data['principal']),
      profile: _mapValue(data['profile']),
    );
  }

  final String token;
  final int expiresInSeconds;
  final bool mustChangePassword;
  final Map<String, dynamic> principal;
  final Map<String, dynamic> profile;

  DateTime get expiresAt =>
      DateTime.now().add(Duration(seconds: expiresInSeconds));

  String get displayName {
    return _firstString(profile, <String>[
          'fullName',
          'full_name',
          'displayName',
          'display_name',
          'name',
          'nama',
          'employeeName',
        ]) ??
        _firstString(principal, <String>[
          'fullName',
          'full_name',
          'displayName',
          'display_name',
          'name',
          'nama',
          'username',
        ]) ??
        '';
  }

  /// Peran aplikasi dari data profil (lihat [deriveAppRole]).
  AppRole? get role => deriveAppRole(principal, profile);

  /// Peran akun backend (`super_admin`, `admin`, `hr_admin`, `staff`, ...).
  /// Workspace karyawan/supir tetap bisa dipakai super admin, jadi peran akun
  /// disimpan terpisah dari peran workspace.
  String get accountRole => (principal['role'] ?? profile['role'] ?? '')
      .toString()
      .trim()
      .toLowerCase();

  /// Akun tertaut ke baris karyawan; super admin dari `users:reset` tidak punya
  /// tautan ini sehingga workspace karyawan/supir hanya pratinjau.
  bool get hasEmployeeLink {
    final Object? id = principal['employeeId'];
    return id != null && id.toString().trim().isNotEmpty;
  }

  static Map<String, dynamic> _mapValue(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return const <String, dynamic>{};
  }

  static int _intValue(Object? value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static bool _boolValue(Object? value) {
    if (value is bool) return value;
    final String text = value?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1' || text == 'yes';
  }

  static String? _firstString(Map<String, dynamic> source, List<String> keys) {
    for (final String key in keys) {
      final String value = source[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return null;
  }
}

/// Sesi yang tersimpan di perangkat, dipakai untuk auto-login saat aplikasi
/// dibuka kembali tanpa meminta kata sandi lagi.
class StoredSession {
  const StoredSession({
    required this.token,
    required this.expiresAt,
    required this.role,
    required this.displayName,
    required this.identity,
    this.accountRole = '',
    this.hasEmployeeLink = true,
    this.mustChangePassword = false,
  });

  final String token;
  final DateTime? expiresAt;
  final AppRole role;
  final String? displayName;
  final String? identity;

  /// Peran akun backend; `super_admin` boleh berpindah workspace.
  final String accountRole;

  /// Akun tertaut ke baris karyawan (lihat [LoginSession.hasEmployeeLink]).
  final bool hasEmployeeLink;

  /// Akun yang masih memakai sandi sementara dari HRD: workspace dikunci
  /// sampai sandi pribadi dibuat (sama seperti guard Next.js ke /profile).
  final bool mustChangePassword;
}

/// Peran aplikasi dari profil ERP. Aturan utama: `employee.type == "D"`
/// berarti supir (sama dengan pemilihan workspace di PRD); tipe karyawan lain
/// (`S`, `MK`, `K`, `M`) memakai workspace karyawan. Teks role/jabatan hanya
/// dipakai bila tipe belum tersedia. Peran akun `super_admin` selalu menang:
/// akun itu masuk ke workspace administrasi dan boleh berpindah peran.
AppRole? deriveAppRole(
  Map<String, dynamic> principal,
  Map<String, dynamic> profile,
) {
  final String accountRole = (principal['role'] ?? '')
      .toString()
      .trim()
      .toLowerCase();
  if (accountRole == 'super_admin' || accountRole == 'superadmin') {
    return AppRole.superAdmin;
  }

  final Object? employee = profile['employee'];
  final String type =
      (employee is Map ? employee['type'] : profile['employeeType'])
          ?.toString()
          .trim()
          .toUpperCase() ??
      '';
  if (type == 'D') return AppRole.supir;
  if (type.isNotEmpty) return AppRole.karyawan;

  final List<Object?> candidates = <Object?>[
    for (final Map<String, dynamic> source in <Map<String, dynamic>>[
      principal,
      profile,
    ])
      for (final String key in <String>[
        'role',
        'roles',
        'roleCode',
        'roleName',
        'position',
        'jobTitle',
        'jabatan',
      ])
        source[key],
  ];
  final String haystack = jsonEncode(candidates).toLowerCase();

  if (RegExp(r'\b(supir|driver|kurir)\b').hasMatch(haystack)) {
    return AppRole.supir;
  }
  if (RegExp(r'\b(karyawan|employee|staff)\b').hasMatch(haystack)) {
    return AppRole.karyawan;
  }
  return null;
}

/// Persists the ERP access token in the platform keychain/keystore. Never store
/// bearer tokens in SharedPreferences.
final class AuthTokenStore {
  AuthTokenStore._();

  static final AuthTokenStore instance = AuthTokenStore._();

  static const String _tokenKey = 'stars_erp_access_token';
  static const String _expiresAtKey = 'stars_erp_expires_at';
  static const String _displayNameKey = 'stars_erp_display_name';
  static const String _roleKey = 'stars_erp_role';
  static const String _identityKey = 'stars_erp_identity';

  /// Peran akun backend; dipakai untuk membuka pemilih workspace super admin.
  static const String _accountRoleKey = 'stars_erp_account_role';

  /// `1` bila akun tertaut ke baris karyawan; `0` untuk super admin murni.
  static const String _employeeLinkKey = 'stars_erp_employee_link';

  /// Akun yang wajib ganti sandi tidak boleh auto-login sebelum sandinya diganti.
  static const String _mustChangeKey = 'stars_erp_must_change';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<void> save(
    LoginSession session, {
    required AppRole fallbackRole,
    String? identity,
  }) async {
    final AppRole effectiveRole = session.role ?? fallbackRole;
    await _storage.write(key: _tokenKey, value: session.token);
    await _storage.write(
      key: _expiresAtKey,
      value: session.expiresAt.toUtc().toIso8601String(),
    );
    await _storage.write(key: _roleKey, value: effectiveRole.name);
    await _storage.write(key: _accountRoleKey, value: session.accountRole);
    await _storage.write(
      key: _employeeLinkKey,
      value: session.hasEmployeeLink ? '1' : '0',
    );
    if (session.displayName.isNotEmpty) {
      await _storage.write(key: _displayNameKey, value: session.displayName);
    }
    final String trimmedIdentity = identity?.trim() ?? '';
    if (trimmedIdentity.isNotEmpty) {
      await _storage.write(key: _identityKey, value: trimmedIdentity);
    }
    await _storage.write(
      key: _mustChangeKey,
      value: session.mustChangePassword ? '1' : '0',
    );
  }

  /// Perbarui token hasil `/auth/refresh` tanpa menghapus identitas tersimpan.
  Future<void> renew({
    required String token,
    required int expiresInSeconds,
    required AppRole role,
    String accountRole = '',
    bool? hasEmployeeLink,
    String? displayName,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(
      key: _expiresAtKey,
      value: DateTime.now()
          .add(Duration(seconds: expiresInSeconds))
          .toUtc()
          .toIso8601String(),
    );
    await _storage.write(key: _roleKey, value: role.name);
    final String trimmedAccount = accountRole.trim().toLowerCase();
    if (trimmedAccount.isNotEmpty) {
      await _storage.write(key: _accountRoleKey, value: trimmedAccount);
    }
    if (hasEmployeeLink != null) {
      await _storage.write(
        key: _employeeLinkKey,
        value: hasEmployeeLink ? '1' : '0',
      );
    }
    final String trimmedName = displayName?.trim() ?? '';
    if (trimmedName.isNotEmpty) {
      await _storage.write(key: _displayNameKey, value: trimmedName);
    }
  }

  /// Pilihan workspace super admin (karyawan, supir, super admin).
  Future<void> setWorkspaceRole(AppRole role) =>
      _storage.write(key: _roleKey, value: role.name);

  /// Peran akun backend hasil login; kosong bila sesi belum pernah menyimpan.
  Future<String> readAccountRole() async =>
      await _storage.read(key: _accountRoleKey) ?? '';

  Future<String?> readToken() => _storage.read(key: _tokenKey);

  /// Ganti token saja (mis. setelah ganti sandi menaikkan versi token) tanpa
  /// menyentuh peran/identitas yang tersimpan.
  Future<void> renewToken({
    required String token,
    required int expiresInSeconds,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(
      key: _expiresAtKey,
      value: DateTime.now()
          .add(Duration(seconds: expiresInSeconds))
          .toUtc()
          .toIso8601String(),
    );
  }

  /// Baca sesi tersimpan. Token kedaluwarsa dihapus supaya aplikasi kembali ke
  /// halaman masuk, bukan menampilkan sesi mati.
  Future<StoredSession?> restore() async {
    try {
      final String? token = await _storage.read(key: _tokenKey);
      if (token == null || token.isEmpty) return null;

      final String? mustChange = await _storage.read(key: _mustChangeKey);
      final bool mustChangePassword = mustChange == '1';

      final String? expiryRaw = await _storage.read(key: _expiresAtKey);
      final DateTime? expiresAt = expiryRaw == null
          ? null
          : DateTime.tryParse(expiryRaw)?.toLocal();
      if (expiresAt != null && !expiresAt.isAfter(DateTime.now())) {
        await clear();
        return null;
      }

      final String? roleRaw = await _storage.read(key: _roleKey);
      final AppRole role = AppRole.values.firstWhere(
        (AppRole value) => value.name == roleRaw,
        orElse: () => AppRole.karyawan,
      );
      return StoredSession(
        token: token,
        expiresAt: expiresAt,
        role: role,
        displayName: await _storage.read(key: _displayNameKey),
        identity: await _storage.read(key: _identityKey),
        accountRole: await _storage.read(key: _accountRoleKey) ?? '',
        // Sesi lama tanpa penanda dianggap tertaut: akun staf selalu punya
        // baris karyawan, dan super admin lama akan diperbarui saat refresh.
        hasEmployeeLink: await _storage.read(key: _employeeLinkKey) != '0',
        mustChangePassword: mustChangePassword,
      );
    } catch (error) {
      debugPrint('Baca sesi tersimpan gagal: $error');
      return null;
    }
  }

  /// Dipanggil setelah sandi pribadi dibuat; guard onboarding dilepas.
  Future<void> markPasswordChanged() => setMustChangePassword(false);

  Future<void> setMustChangePassword(bool required) =>
      _storage.write(key: _mustChangeKey, value: required ? '1' : '0');

  Future<void> clear() async {
    await Future.wait(<Future<void>>[
      _storage.delete(key: _tokenKey),
      _storage.delete(key: _expiresAtKey),
      _storage.delete(key: _displayNameKey),
      _storage.delete(key: _roleKey),
      _storage.delete(key: _identityKey),
      _storage.delete(key: _accountRoleKey),
      _storage.delete(key: _employeeLinkKey),
      _storage.delete(key: _mustChangeKey),
    ]);
  }
}

final class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final ApiClient _api = ApiClient.instance;
  final AuthTokenStore _tokens = AuthTokenStore.instance;

  /// Login cepat lewat kartu NFC: cukup UID kartu yang terdaftar. Kode dari isi
  /// kartu (bila terbaca) dipakai server untuk mendaftarkan kartu baru otomatis
  /// pada tap pertama. Mengembalikan sesi + apakah kartu baru saja didaftarkan.
  Future<({LoginSession session, bool cardRegistered})> cardLogin({
    String? employeeCode,
    required String uidHex,
    required AppRole fallbackRole,
  }) async {
    final String code = employeeCode?.trim() ?? '';
    final Map<String, dynamic> payload = await _api.postJson(
      '/auth/card-login',
      body: <String, Object?>{
        if (code.isNotEmpty) 'employeeCode': code,
        'uidHex': uidHex.trim(),
      },
    );

    final LoginSession session = LoginSession.fromJson(payload);
    if (session.token.isEmpty) {
      throw const ApiException(
        'Login kartu berhasil tetapi token akses tidak diterima dari server.',
      );
    }

    try {
      await _tokens.save(
        session,
        fallbackRole: fallbackRole,
        identity: code.isNotEmpty ? code : uidHex.trim(),
      );
    } catch (error) {
      debugPrint('Unable to persist ERP token: $error');
      throw const ApiException(
        'Sesi berhasil dibuat, tetapi token tidak dapat disimpan dengan aman.',
      );
    }

    return (
      session: session,
      cardRegistered: payload['cardRegistered'] == true,
    );
  }

  /// Logs in through the public ERP endpoint. The selected role is only used
  /// when the ERP profile does not expose a recognizable role.
  Future<LoginSession> login({
    required String identifier,
    required String password,
    required AppRole fallbackRole,
  }) async {
    final Map<String, dynamic> payload = await _api.postJson(
      '/auth/login',
      body: <String, Object?>{
        'identifier': identifier.trim(),
        'password': password,
      },
    );

    final LoginSession session = LoginSession.fromJson(payload);
    if (session.token.isEmpty) {
      throw const ApiException(
        'Login berhasil tetapi token akses tidak diterima dari server.',
      );
    }

    try {
      await _tokens.save(
        session,
        fallbackRole: fallbackRole,
        identity: identifier.trim(),
      );
    } catch (error) {
      debugPrint('Unable to persist ERP token: $error');
      throw const ApiException(
        'Sesi berhasil dibuat, tetapi token tidak dapat disimpan dengan aman.',
      );
    }

    return session;
  }

  Future<String?> readToken() => _tokens.readToken();

  /// Sumber kebenaran guard onboarding: `mustChangePassword` di
  /// `/account/profile` (sama dengan sesi Better Auth yang dibaca Next.js).
  /// Null berarti offline; pemanggil memakai flag tersimpan.
  Future<bool?> mustChangePasswordOnServer({String? token}) async {
    final String? access = token ?? await _tokens.readToken();
    if (access == null || access.isEmpty) return null;
    try {
      final Map<String, dynamic> data = await _api
          .getJson('/account/profile', token: access)
          .timeout(const Duration(seconds: 6));
      final Object? profile = data['profile'];
      if (profile is Map) return profile['mustChangePassword'] == true;
    } catch (error) {
      debugPrint('Cek flag onboarding: $error');
    }
    return null;
  }

  /// Pulihkan sesi tersimpan untuk auto-login saat aplikasi dibuka kembali.
  Future<StoredSession?> restoreSession() => _tokens.restore();

  /// Perpanjang token yang masih berlaku (rolling 12 jam) sekaligus menyegarkan
  /// peran dari server. Null berarti sesi sudah tidak berlaku dan harus login.
  Future<StoredSession?> refreshSession() async {
    final StoredSession? current = await _tokens.restore();
    if (current == null) return null;

    try {
      // Batasi waktu: saat offline splash tidak boleh menunggu 20 detik.
      final Map<String, dynamic> data = await _api
          .postJson('/auth/refresh', token: current.token)
          .timeout(const Duration(seconds: 6));
      final String token = data['token']?.toString().trim() ?? '';
      if (token.isEmpty) return current;

      final Map<String, dynamic> principal = data['principal'] is Map
          ? Map<String, dynamic>.from(data['principal'] as Map)
          : const <String, dynamic>{};
      final Map<String, dynamic> profile = data['profile'] is Map
          ? Map<String, dynamic>.from(data['profile'] as Map)
          : const <String, dynamic>{};
      final String displayName =
          profile['fullName']?.toString().trim() ??
          principal['fullName']?.toString().trim() ??
          '';
      final String accountRole = (principal['role'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      // Super admin memilih workspace sendiri (karyawan/supir/super admin),
      // jadi pilihan tersimpan dipertahankan selama peran akunnya tetap.
      final AppRole workspaceRole = accountRole == 'super_admin'
          ? (current.accountRole == 'super_admin'
                ? current.role
                : AppRole.superAdmin)
          : (deriveAppRole(principal, profile) ?? current.role);

      await _tokens.renew(
        token: token,
        expiresInSeconds: LoginSession._intValue(
          data['expiresIn'],
          fallback: 43200,
        ),
        role: workspaceRole,
        accountRole: accountRole,
        hasEmployeeLink:
            principal['employeeId'] != null &&
            principal['employeeId'].toString().trim().isNotEmpty,
        displayName: displayName,
      );
      return await _tokens.restore();
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await _tokens.clear();
        return null;
      }
      debugPrint('Perpanjang sesi: ${error.message}');
      return current;
    } catch (error) {
      debugPrint('Perpanjang sesi gagal: $error');
      return current;
    }
  }

  Future<void> logout() async {
    try {
      await _tokens.clear();
    } catch (error) {
      debugPrint('Unable to clear ERP token: $error');
    }
  }
}
