import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'auth_service.dart';
import 'connectivity_service.dart';
import 'driver_route.dart';

/// Satu bukti SPB yang sudah dipindai tetapi belum berhasil diunggah.
class PendingSpbUpload {
  const PendingSpbUpload({
    required this.matrixId,
    required this.slot,
    required this.filePath,
    required this.queuedAt,
    required this.owner,
  });

  factory PendingSpbUpload.fromJson(Map<String, dynamic> data) {
    return PendingSpbUpload(
      matrixId: data['matrixId']?.toString() ?? '',
      slot: data['slot']?.toString() ?? '',
      filePath: data['filePath']?.toString() ?? '',
      queuedAt:
          DateTime.tryParse(data['queuedAt']?.toString() ?? '') ??
          DateTime.now(),
      owner: data['owner']?.toString() ?? '',
    );
  }

  final String matrixId;
  final String slot;
  final String filePath;
  final DateTime queuedAt;

  /// Identitas pemilik antrean supaya bukti tidak terkirim oleh akun lain.
  final String owner;

  Map<String, Object?> toJson() => <String, Object?>{
    'matrixId': matrixId,
    'slot': slot,
    'filePath': filePath,
    'queuedAt': queuedAt.toUtc().toIso8601String(),
    'owner': owner,
  };
}

/// Antrean bukti SPB saat sinyal hilang: hasil pindai disalin ke direktori
/// aplikasi, lalu diunggah otomatis begitu koneksi kembali. Slot yang sedang
/// menunggu ditampilkan sebagai "menunggu sinyal" dan tidak bisa dipindai ulang.
final class SpbUploadQueue extends ChangeNotifier {
  SpbUploadQueue._();

  static final SpbUploadQueue instance = SpbUploadQueue._();

  static const String _storageKey = 'stars_spb_upload_queue';
  static const String _folder = 'spb_pending';

  final List<PendingSpbUpload> _items = <PendingSpbUpload>[];
  bool _started = false;
  bool _flushing = false;
  int _synced = 0;

  List<PendingSpbUpload> get items =>
      List<PendingSpbUpload>.unmodifiable(_items);

  int get pendingCount => _items.length;

  /// Bertambah setiap satu bukti berhasil dikirim; layar memakainya untuk
  /// memuat ulang status SPB dari server.
  int get syncedCount => _synced;

  bool get hasPending => _items.isNotEmpty;

  bool isPending(String matrixId, String slot) => _items.any(
    (PendingSpbUpload item) => item.matrixId == matrixId && item.slot == slot,
  );

  /// Panggil sekali saat aplikasi mulai; aman dipanggil berulang.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    ConnectivityService.instance.addListener(_onConnection);
    await _load();
    unawaited(flush());
  }

  void _onConnection() {
    if (!ConnectivityService.instance.isOffline) {
      unawaited(flush());
    }
  }

  /// Simpan hasil pindai + catat antrean. False bila file sumber tidak ada.
  Future<bool> enqueue({
    required String matrixId,
    required String slot,
    required String sourcePath,
  }) async {
    try {
      final File source = File(sourcePath);
      if (!await source.exists()) return false;
      final Directory dir = await _queueDirectory();
      final File target = File(
        '${dir.path}${Platform.pathSeparator}'
        '${DateTime.now().millisecondsSinceEpoch}_$slot.jpg',
      );
      await source.copy(target.path);
      _items.add(
        PendingSpbUpload(
          matrixId: matrixId,
          slot: slot,
          filePath: target.path,
          queuedAt: DateTime.now(),
          owner: await _owner(),
        ),
      );
      await _save();
      notifyListeners();
      return true;
    } catch (error) {
      debugPrint('Antrean SPB gagal disimpan: $error');
      return false;
    }
  }

  /// Kirim semua antrean milik akun aktif. Berhenti saat sinyal putus lagi.
  Future<void> flush() async {
    if (_flushing || _items.isEmpty) return;
    if (ConnectivityService.instance.isOffline) return;
    final String owner = await _owner();
    _flushing = true;
    try {
      for (final PendingSpbUpload item in List<PendingSpbUpload>.of(_items)) {
        if (item.owner != owner) continue;
        try {
          await uploadDriverSpb(
            matrixId: item.matrixId,
            slot: item.slot,
            filePath: item.filePath,
          );
          await _remove(item);
          _synced += 1;
        } on ApiException catch (error) {
          // Tanpa sinyal atau server sibuk: coba lagi nanti, jangan buang bukti.
          final int? status = error.statusCode;
          if (status == null ||
              status == 401 ||
              status == 429 ||
              status >= 500) {
            break;
          }
          // Ditolak permanen (mis. slot sudah terisi): jangan ulang terus.
          await _remove(item);
        } catch (_) {
          break;
        }
      }
    } finally {
      _flushing = false;
      notifyListeners();
    }
  }

  /// Bersihkan antrean (dipakai saat logout / ganti server).
  Future<void> clear() async {
    for (final PendingSpbUpload item in List<PendingSpbUpload>.of(_items)) {
      try {
        await File(item.filePath).delete();
      } catch (_) {
        // File mungkin sudah hilang.
      }
    }
    _items.clear();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {
      // Penyimpanan tidak tersedia: antrean tetap kosong di sesi ini.
    }
    notifyListeners();
  }

  Future<void> _remove(PendingSpbUpload item) async {
    _items.remove(item);
    try {
      await File(item.filePath).delete();
    } catch (_) {
      // File mungkin sudah hilang.
    }
    await _save();
    notifyListeners();
  }

  Future<void> _load() async {
    final String owner = await _owner();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return;
      for (final Map row in decoded.whereType<Map>()) {
        final PendingSpbUpload item = PendingSpbUpload.fromJson(
          Map<String, dynamic>.from(row),
        );
        final bool usable =
            item.matrixId.isNotEmpty &&
            item.slot.isNotEmpty &&
            item.filePath.isNotEmpty &&
            item.owner == owner &&
            File(item.filePath).existsSync();
        if (!usable) {
          try {
            await File(item.filePath).delete();
          } catch (_) {
            // File asing/tidak ada: cukup diabaikan.
          }
          continue;
        }
        _items.add(item);
      }
    } catch (error) {
      debugPrint('Antrean SPB tidak dapat dibaca: $error');
    }
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(
          _items.map((PendingSpbUpload item) => item.toJson()).toList(),
        ),
      );
    } catch (_) {
      // Antrean tetap jalan untuk sesi ini walau gagal disimpan.
    }
  }

  Future<Directory> _queueDirectory() async {
    final Directory base = await getApplicationSupportDirectory();
    final Directory dir = Directory(
      '${base.path}${Platform.pathSeparator}$_folder',
    );
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<String> _owner() async {
    final StoredSession? session = await AuthTokenStore.instance.restore();
    return (session?.identity ?? session?.displayName ?? '')
        .trim()
        .toLowerCase();
  }
}
