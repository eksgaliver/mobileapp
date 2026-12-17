import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_identity.dart';

/// Satu endpoint ERP yang bisa dipilih dari aplikasi.
class ApiServer {
  const ApiServer({
    required this.id,
    required this.label,
    required this.baseUrl,
    required this.detail,
  });

  final String id;
  final String label;
  final String baseUrl;

  /// Metadata internal; sengaja tidak ditampilkan di pemilih server.
  final String detail;
}

/// Public ERP gateway used by the Flutter client. The base URL is the origin
/// only; endpoint paths (`/auth/login`, `/mobile/home`, …) are appended as is.
/// Health check of the same host: `GET /health`.
///
/// Server bisa diganti saat runtime dari layar login / Profil; pilihan
/// disimpan di secure storage sehingga bertahan setelah aplikasi ditutup.
abstract final class ApiConfig {
  /// Server 1 (187) adalah server utama/default aplikasi.
  /// API `http://187.53.134.179:4000`, notification line otomatis `:4001`.
  static const String defaultServerId = 'prod-187';
  static const String _storageKey = 'stars_api_server';

  /// `localhost` di Android emulator adalah perangkat itu sendiri; host mesin
  /// dijangkau lewat 10.0.2.2.
  static String get _localBaseUrl {
    if (kIsWeb) return 'http://localhost:4000';
    return defaultTargetPlatform == TargetPlatform.android
        ? 'http://10.0.2.2:4000'
        : 'http://localhost:4000';
  }

  /// Server 1 = produksi 187, server 2 = starsgroup.id, server 3 = lokal adb.
  static final List<ApiServer> _builtIn = <ApiServer>[
    const ApiServer(
      id: 'prod-187',
      label: 'Utama',
      baseUrl: 'http://187.53.134.179:4000',
      detail: '',
    ),
    const ApiServer(
      id: 'starsgroup',
      label: 'Backup',
      baseUrl: 'https://api.starsgroup.id',
      detail: '',
    ),
    ApiServer(id: 'local', label: 'adb', baseUrl: _localBaseUrl, detail: ''),
  ];

  /// Tiga server bawaan; daftar tetap agar tidak ada alamat yang bisa ditambah
  /// pengguna dari aplikasi produksi.
  static List<ApiServer> get servers => List<ApiServer>.unmodifiable(_builtIn);

  static final FlutterSecureStorage _storage = const FlutterSecureStorage();
  static String _selectedId = defaultServerId;

  /// Origin yang dipakai [ApiClient]; berubah setelah [select].
  static String baseUrl = selectedServer.baseUrl;

  /// Halaman struktur publik dilayani web dashboard server utama (nginx :80),
  /// bukan API :4000 dan bukan localhost mesin pengembang. Aplikasi memuat
  /// halaman ini di WebView supaya bagan APK selalu sama dengan web.
  static const String publicStructureBaseUrl = 'http://187.53.134.179';

  /// URL halaman struktur read-only untuk WebView.
  static String publicStructureUrl({String? companyCode}) {
    final String code = companyCode?.trim() ?? '';
    final Uri base = Uri.parse(publicStructureBaseUrl)
        .replace(path: '/struktur');
    return (code.isEmpty
            ? base
            : base.replace(queryParameters: <String, String>{'company': code}))
        .toString();
  }

  static String get selectedId => _selectedId;

  static ApiServer get selectedServer => servers.firstWhere(
    (ApiServer server) => server.id == _selectedId,
    orElse: () => servers.first,
  );

  /// Baca pilihan server tersimpan; panggil sekali sebelum `runApp`.
  static Future<void> loadSelected() async {
    try {
      final String? saved = await _storage.read(key: _storageKey);
      if (saved != null &&
          servers.any((ApiServer server) => server.id == saved)) {
        _selectedId = saved;
      } else {
        _selectedId = defaultServerId;
      }
    } catch (_) {
      // Secure storage tidak tersedia: tetap pakai server default.
    }
    // Selalu turunkan baseUrl dari pilihan aktif.
    baseUrl = selectedServer.baseUrl;
  }

  /// Rapikan input pengguna: tambah skema bila belum ada, buang path/query.
  static String? normalizeUrl(String raw) {
    String value = raw.trim();
    if (value.isEmpty) return null;
    if (!value.contains('://')) value = 'http://$value';
    final Uri? uri = Uri.tryParse(value);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    // Endpoint dipanggil dengan path absolut, jadi hanya origin yang dipakai.
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
    ).toString();
  }

  /// Ganti server aktif dan simpan pilihannya.
  static Future<void> select(ApiServer server) async {
    _selectedId = server.id;
    baseUrl = server.baseUrl;
    try {
      await _storage.write(key: _storageKey, value: server.id);
    } catch (_) {
      // Pilihan tetap berlaku untuk sesi ini walau gagal disimpan.
    }
  }

  static const Duration requestTimeout = Duration(seconds: 20);
  static const String platform = 'mobile';

  /// Port layanan "notification line" = port API + 1 (mis. API :4000 → :4001).
  /// Server tanpa port eksplisit memakai port default skemanya (80/443) + 1.
  static int notificationLinePortFor(ApiServer server) {
    final Uri uri =
        Uri.tryParse(server.baseUrl) ?? Uri.parse(_builtIn.first.baseUrl);
    final int apiPort = uri.hasPort
        ? uri.port
        : (uri.scheme == 'https' ? 443 : 80);
    return apiPort + 1;
  }

  /// Origin layanan notification line untuk [server] (port API + 1).
  static String notificationLineUrlFor(ApiServer server) {
    final Uri uri =
        Uri.tryParse(server.baseUrl) ?? Uri.parse(_builtIn.first.baseUrl);
    return uri
        .replace(
          path: '',
          query: '',
          fragment: '',
          port: notificationLinePortFor(server),
        )
        .toString()
        .replaceAll(RegExp(r'/+$'), '');
  }

  /// Origin layanan notification line untuk server yang sedang aktif.
  ///
  /// Host sama dengan API, skema diikuti, port = port API + 1
  /// ([notificationLinePortFor]). Bila layanan belum dipasang, pemanggil jatuh
  /// ke endpoint `/notifications/line` di API utama.
  static String get notificationLineBaseUrl =>
      notificationLineUrlFor(selectedServer);

  static String get clientVersion => AppIdentity.version;
}
