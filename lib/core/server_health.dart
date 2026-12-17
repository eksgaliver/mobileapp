import 'api_client.dart';

/// Hasil cek `GET /health` satu server.
///
/// Server lama yang belum punya `/health` tetap dikenali lewat halaman root
/// (`GET /`) supaya pemilih server tidak melaporkan "mati" hanya karena build
/// API-nya lebih tua.
class ServerHealth {
  const ServerHealth({
    required this.ok,
    required this.label,
    this.detail,
    this.latency,
    this.missingHealth = false,
  });

  final bool ok;

  /// Teks ringkas: `online`, `online · tanpa /health`, `tidak terjangkau`, …
  final String label;

  /// Keterangan tambahan (nama API atau pesan error), tidak wajib ditampilkan.
  final String? detail;

  final Duration? latency;

  /// True bila `/health` menjawab 404 dan status diambil dari root.
  final bool missingHealth;

  String get summary {
    if (!ok) return label;
    final int? ms = latency?.inMilliseconds;
    return ms == null ? label : '$label · $ms ms';
  }
}

/// Probe `/health` (timeout pendek, tidak memakai token).
Future<ServerHealth> checkServerHealth(
  String baseUrl, {
  bool fallbackToRoot = true,
  Duration timeout = const Duration(seconds: 5),
}) async {
  final String base = baseUrl.replaceAll(RegExp(r'/+$'), '');
  final Stopwatch watch = Stopwatch()..start();

  try {
    final Map<String, dynamic> data = await ApiClient.instance.getUrl(
      '$base/health',
      timeout: timeout,
    );
    watch.stop();

    final String status = data['status']?.toString() ?? '';
    final String database = data['database']?.toString() ?? '';
    final bool ok = status.isEmpty || status == 'ok';
    final String label = !ok
        ? status
        : database == 'empty'
        ? 'online · database kosong'
        : 'online';
    return ServerHealth(
      ok: ok,
      label: label,
      detail: database.isEmpty ? null : 'database $database',
      latency: watch.elapsed,
    );
  } on ApiException catch (error) {
    watch.stop();

    // 503 = layanan hidup tetapi database tidak terjangkau.
    if (error.statusCode == 503) {
      final String status = error.payload['status']?.toString() ?? '';
      return ServerHealth(
        ok: false,
        label: status.isEmpty ? 'HTTP 503' : status,
        detail: error.payload['database']?.toString(),
        latency: watch.elapsed,
      );
    }

    // Build API lama: /health belum ada, kenali dari halaman root.
    if (error.statusCode == 404 && fallbackToRoot) {
      try {
        final Map<String, dynamic> root = await ApiClient.instance.getUrl(
          '$base/',
          timeout: timeout,
        );
        final String name = root['name']?.toString() ?? '';
        return ServerHealth(
          ok: true,
          label: 'online · tanpa /health',
          detail: name.isEmpty ? null : name,
          latency: watch.elapsed,
          missingHealth: true,
        );
      } on ApiException catch (fallback) {
        return _failure(fallback, watch);
      }
    }

    return _failure(error, watch);
  }
}

ServerHealth _failure(ApiException error, Stopwatch watch) {
  final int? status = error.statusCode;
  return ServerHealth(
    ok: false,
    label: status == null ? 'tidak terjangkau' : 'HTTP $status',
    detail: error.message,
    latency: watch.elapsed,
  );
}
