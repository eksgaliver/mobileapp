import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'api_config.dart';
import 'connectivity_service.dart';

class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.payload = const <String, dynamic>{},
  });

  final String message;
  final int? statusCode;
  final Map<String, dynamic> payload;

  bool get isUnauthorized => statusCode == 401;
  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => message;
}

/// Minimal JSON client for the public ERP gateway.
final class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  final http.Client _client = http.Client();

  Future<Map<String, dynamic>> getJson(String path, {String? token}) {
    return _send('GET', Uri.parse('${ApiConfig.baseUrl}$path'), token: token);
  }

  /// GET ke URL absolut (layanan terpisah), dengan timeout & dekode yang sama.
  Future<Map<String, dynamic>> getUrl(
    String url, {
    String? token,
    Duration? timeout,
  }) {
    return _send('GET', Uri.parse(url), token: token, timeout: timeout);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, Object?>? body,
    String? token,
  }) {
    return _send(
      'POST',
      Uri.parse('${ApiConfig.baseUrl}$path'),
      body: body,
      token: token,
    );
  }

  /// Unggah multipart: field teks + satu/lebih file (mis. foto profil).
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    Map<String, String> fields = const <String, String>{},
    Map<String, String> files = const <String, String>{},
    String? token,
  }) async {
    final Uri uri = Uri.parse('${ApiConfig.baseUrl}$path');
    final http.MultipartRequest request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.fields.addAll(fields);
    for (final MapEntry<String, String> entry in files.entries) {
      request.files.add(
        await http.MultipartFile.fromPath(
          entry.key,
          entry.value,
          contentType: _mimeFor(entry.value),
        ),
      );
    }

    late final http.Response response;
    try {
      final http.StreamedResponse streamed = await _client
          .send(request)
          .timeout(ApiConfig.requestTimeout);
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      _noteUnreachable(uri);
      throw const ApiException(
        'Server tidak merespons. Periksa koneksi lalu coba lagi.',
      );
    } on http.ClientException {
      _noteUnreachable(uri);
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa internet Anda.',
      );
    } catch (_) {
      _noteUnreachable(uri);
      throw const ApiException('Koneksi ke server gagal. Coba lagi.');
    }
    _noteReachable(uri);
    return _decode(response);
  }

  static MediaType _mimeFor(String path) {
    final String lower = path.toLowerCase();
    if (lower.endsWith('.png')) return MediaType('image', 'png');
    if (lower.endsWith('.webp')) return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }

  Future<Map<String, dynamic>> _send(
    String method,
    Uri uri, {
    Map<String, Object?>? body,
    String? token,
    Duration? timeout,
  }) async {
    final Map<String, String> headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };

    final Future<http.Response> request = switch (method) {
      'GET' => _client.get(uri, headers: headers),
      'POST' => _client.post(
        uri,
        headers: headers,
        body: jsonEncode(body ?? const <String, Object?>{}),
      ),
      _ => throw UnsupportedError('Metode HTTP $method belum didukung.'),
    };

    late final http.Response response;
    try {
      response = await request.timeout(timeout ?? ApiConfig.requestTimeout);
    } on TimeoutException {
      _noteUnreachable(uri);
      throw const ApiException(
        'Server tidak merespons. Periksa koneksi lalu coba lagi.',
      );
    } on http.ClientException {
      _noteUnreachable(uri);
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa internet Anda.',
      );
    } catch (_) {
      _noteUnreachable(uri);
      throw const ApiException('Koneksi ke server gagal. Coba lagi.');
    }
    _noteReachable(uri);
    return _decode(response);
  }

  /// Hanya origin API aktif yang boleh mengubah status koneksi global;
  /// probe server lain (pemilih server) atau notification line tidak ikut.
  bool _isActiveServer(Uri uri) {
    try {
      return uri.origin == Uri.parse(ApiConfig.baseUrl).origin;
    } catch (_) {
      return false;
    }
  }

  void _noteReachable(Uri uri) {
    if (_isActiveServer(uri)) ConnectivityService.instance.noteReachable();
  }

  void _noteUnreachable(Uri uri) {
    if (_isActiveServer(uri)) ConnectivityService.instance.noteUnreachable();
  }

  Map<String, dynamic> _decode(http.Response response) {
    final String rawBody = utf8.decode(response.bodyBytes);
    Map<String, dynamic> payload = <String, dynamic>{};
    if (rawBody.trim().isNotEmpty) {
      try {
        final Object? decoded = jsonDecode(rawBody);
        if (decoded is Map<String, dynamic>) {
          payload = decoded;
        } else if (decoded is Map) {
          payload = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        if (response.statusCode >= 200 && response.statusCode < 300) {
          throw const ApiException('Respons server tidak dapat dibaca.');
        }
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return payload;
    }

    throw ApiException(
      _messageFor(response.statusCode, payload),
      statusCode: response.statusCode,
      payload: payload,
    );
  }

  String _messageFor(int statusCode, Map<String, dynamic> payload) {
    for (final String key in <String>[
      'error',
      'message',
      'detail',
      'description',
    ]) {
      final String value = payload[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }

    final Object? errors = payload['errors'];
    if (errors is List && errors.isNotEmpty) {
      final Object? first = errors.first;
      if (first is Map) {
        final String value =
            first['message']?.toString().trim() ??
            first['detail']?.toString().trim() ??
            '';
        if (value.isNotEmpty) return value;
      }
    }

    return switch (statusCode) {
      401 => 'Sesi atau kredensial tidak valid.',
      403 => 'Akun tidak memiliki akses ke layanan ini.',
      422 => 'Data yang dikirim tidak valid.',
      429 => 'Terlalu banyak percobaan. Coba lagi beberapa menit lagi.',
      >= 500 => 'Layanan sedang bermasalah. Coba lagi nanti.',
      _ => 'Permintaan gagal ($statusCode).',
    };
  }
}
