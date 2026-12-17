import 'dart:async';

import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

import '../models/nfc_card.dart';
import 'mifare_classic_parser.dart';

/// Status pembaca NFC untuk ditampilkan di UI.
enum NfcAvailabilityState {
  checking,
  idle,
  scanning,
  disabled,
  unavailable,
  unsupportedIos,
  failed,
}

class NfcReadException implements Exception {
  const NfcReadException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

/// Service NFC: sesi Android MIFARE Classic sesuai kontrak kartu desktop.
class MifareNfcService {
  MifareNfcService();

  static final MifareNfcService instance = MifareNfcService();

  /// Satu tap = satu hasil: UID yang sama dalam jendela ini diabaikan.
  static const Duration debounce = Duration(seconds: 2);

  bool _sessionOpen = false;
  bool _cancelled = false;
  String? _lastUid;
  DateTime? _lastUidAt;

  /// Cek ketersediaan tanpa membuka sesi.
  Future<NfcAvailabilityState> availability() async {
    if (kIsWeb) return NfcAvailabilityState.unavailable;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return NfcAvailabilityState.unsupportedIos;
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      return NfcAvailabilityState.unavailable;
    }
    try {
      final NfcAvailability availability = await NfcManager.instance
          .checkAvailability();
      return availability == NfcAvailability.enabled
          ? NfcAvailabilityState.idle
          : NfcAvailabilityState.disabled;
    } on PlatformException {
      return NfcAvailabilityState.unavailable;
    }
  }

  /// Buka halaman pengaturan NFC Android.
  Future<void> openSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await AndroidIntent(action: 'android.settings.NFC_SETTINGS').launch();
    } catch (_) {
      // Perangkat tanpa halaman pengaturan NFC: pesan di UI tetap tampil.
    }
  }

  Future<void> stop() async {
    if (!_sessionOpen) return;
    _sessionOpen = false;
    try {
      await NfcManager.instance.stopSession();
    } on PlatformException {
      // Sesi bisa sudah berakhir saat aplikasi keluar foreground.
    }
  }

  /// Batalkan pembacaan yang sedang berjalan.
  Future<void> cancel() async {
    _cancelled = true;
    await stop();
  }

  /// Baca satu kartu sampai payload valid, kartu kosong, batal, atau timeout.
  /// [requirePayload] false dipakai login: UID tetap dikembalikan walau isi
  /// kartu tidak terbaca, karena server mencocokkan UID terdaftar.
  Future<CardReadResult> readOnce({
    required MifareClassicParser parser,
    Duration timeout = const Duration(seconds: 60),
    bool requirePayload = true,
  }) async {
    final NfcAvailabilityState state = await availability();
    if (state != NfcAvailabilityState.idle) {
      throw NfcReadException(state.name, _messageFor(state));
    }
    if (!parser.isValid) {
      throw const NfcReadException(
        'settings_invalid',
        'Pengaturan NFC tidak valid: periksa Key A, sector awal, dan jumlah sector.',
      );
    }

    final Completer<CardReadResult> completer = Completer<CardReadResult>();
    _cancelled = false;

    try {
      await NfcManager.instance.startSession(
        pollingOptions: const <NfcPollingOption>{NfcPollingOption.iso14443},
        onDiscovered: (NfcTag tag) {
          // Callback sinkron: operasi kartu dijalankan di future terpisah.
          unawaited(_readTag(tag, parser, completer, requirePayload));
        },
      );
      _sessionOpen = true;
    } on PlatformException catch (error) {
      throw NfcReadException(
        'session_failed',
        'Sesi NFC gagal dimulai: ${error.message ?? error.code}',
      );
    }

    try {
      return await completer.future.timeout(
        timeout,
        onTimeout: () => throw const NfcReadException(
          'timeout',
          'Waktu scan habis. Tempelkan kartu lebih dekat lalu coba lagi.',
        ),
      );
    } finally {
      await stop();
    }
  }

  Future<void> _readTag(
    NfcTag tag,
    MifareClassicParser parser,
    Completer<CardReadResult> completer,
    bool requirePayload,
  ) async {
    if (completer.isCompleted || _cancelled) return;

    final NfcTagAndroid? androidTag = NfcTagAndroid.from(tag);
    final String uidHex = androidTag == null
        ? ''
        : _hex(androidTag.id, separator: '');

    // Debounce satu tap menjadi satu hasil.
    final DateTime now = DateTime.now();
    if (uidHex.isNotEmpty &&
        uidHex == _lastUid &&
        _lastUidAt != null &&
        now.difference(_lastUidAt!) < debounce) {
      return;
    }

    final MifareClassicAndroid? mifare = MifareClassicAndroid.from(tag);
    if (mifare == null) {
      _markUid(uidHex);
      if (!completer.isCompleted) {
        completer.completeError(
          const NfcReadException(
            'not_mifare_classic',
            'Kartu bukan MIFARE Classic. Gunakan kartu karyawan yang terdaftar.',
          ),
        );
      }
      return;
    }

    final List<int> bytes = <int>[];
    for (final int sector in parser.sectors) {
      bool authenticated;
      try {
        authenticated = await mifare.authenticateSectorWithKeyA(
          sectorIndex: sector,
          key: parser.keyABytes(),
        );
      } catch (_) {
        authenticated = false;
      }
      // Sector kosong / kunci berbeda: normal, hentikan pembacaan.
      if (!authenticated) break;

      for (final int block in MifareClassicParser.dataBlocksOf(sector)) {
        Uint8List? data;
        for (int attempt = 0; attempt < 3 && data == null; attempt += 1) {
          try {
            data = await mifare.readBlock(blockIndex: block);
          } catch (_) {
            data = null;
          }
        }
        if (data == null) break;

        bytes.addAll(data);
        final CardPayload? payload = MifareClassicParser.parseBytes(bytes);
        if (payload != null) {
          _markUid(uidHex);
          if (!completer.isCompleted) {
            completer.complete(
              CardReadResult(
                employeeId: payload.employeeId,
                uidHex: uidHex,
                readAt: DateTime.now(),
              ),
            );
          }
          return;
        }
      }
    }

    _markUid(uidHex);
    if (!completer.isCompleted) {
      // Login hanya butuh UID: isi kartu yang rusak/kosong tetap bisa dipakai
      // selama UID-nya sudah terdaftar di server.
      if (!requirePayload && uidHex.isNotEmpty) {
        completer.complete(
          CardReadResult(
            employeeId: '',
            uidHex: uidHex,
            readAt: DateTime.now(),
          ),
        );
        return;
      }
      completer.completeError(
        const NfcReadException(
          'empty_card',
          'Kartu tidak berisi data karyawan.',
        ),
      );
    }
  }

  void _markUid(String uidHex) {
    if (uidHex.isEmpty) return;
    _lastUid = uidHex;
    _lastUidAt = DateTime.now();
  }

  String _messageFor(NfcAvailabilityState state) => switch (state) {
    NfcAvailabilityState.disabled =>
      'NFC nonaktif. Aktifkan NFC di pengaturan perangkat lalu coba lagi.',
    NfcAvailabilityState.unsupportedIos =>
      'MIFARE Classic tidak didukung di iOS. Gunakan perangkat Android.',
    NfcAvailabilityState.unavailable =>
      'Perangkat ini tidak punya pembaca NFC.',
    NfcAvailabilityState.failed => 'Pembaca NFC gagal disiapkan.',
    _ => 'Pembaca NFC belum siap. Coba lagi.',
  };

  String _hex(Uint8List bytes, {String separator = ':'}) => bytes
      .map((int byte) => byte.toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(separator);
}
