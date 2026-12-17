import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../models/nfc_card.dart';
import '../repositories/employee_repository.dart';
import 'mifare_classic_parser.dart';
import 'nfc_service.dart';
import 'nfc_settings_store.dart';

/// State + alur bisnis pembaca NFC. Widget hanya merender, tidak menghitung.
class NfcController extends ChangeNotifier {
  NfcController({
    MifareNfcService? service,
    EmployeeRepository? repository,
    NfcSettingsStore? store,
  }) : _service = service ?? MifareNfcService.instance,
       _repository = repository ?? EmployeeRepository(),
       _store = store ?? NfcSettingsStore();

  final MifareNfcService _service;
  final EmployeeRepository _repository;
  final NfcSettingsStore _store;

  static const Duration scanTimeout = Duration(seconds: 60);

  NfcAvailabilityState _state = NfcAvailabilityState.checking;
  NfcSettings _settings = const NfcSettings();
  List<RecentScan> _recent = const <RecentScan>[];
  CardReadResult? _lastResult;
  NfcEmployee? _employee;
  String? _error;
  int _secondsLeft = scanTimeout.inSeconds;
  Timer? _countdown;
  bool _initialized = false;

  NfcAvailabilityState get state => _state;
  NfcSettings get settings => _settings;
  List<RecentScan> get recent => _recent;
  CardReadResult? get lastResult => _lastResult;
  NfcEmployee? get employee => _employee;
  String? get error => _error;
  int get secondsLeft => _secondsLeft;
  bool get scanning => _state == NfcAvailabilityState.scanning;
  bool get canScan =>
      _state == NfcAvailabilityState.idle ||
      _state == NfcAvailabilityState.failed;

  MifareClassicParser get parser => MifareClassicParser(
    keyAHex: _settings.keyAHex,
    startSector: _settings.startSector,
    maxSectors: _settings.maxSectors,
  );

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    _settings = await _store.loadSettings();
    _recent = await _store.loadRecent();
    _state = await _service.availability();
    notifyListeners();
  }

  /// Refresh status pembaca (mis. setelah pengguna mengaktifkan NFC).
  Future<void> refreshAvailability() async {
    if (scanning) return;
    _state = await _service.availability();
    notifyListeners();
  }

  Future<void> openNfcSettings() => _service.openSettings();

  /// Mulai satu pembacaan; selesai saat kartu terbaca / kosong / batal / timeout.
  Future<void> startScan() async {
    if (scanning) return;
    _error = null;
    _lastResult = null;
    _employee = null;
    _secondsLeft = scanTimeout.inSeconds;
    _state = NfcAvailabilityState.scanning;
    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (_secondsLeft > 0) _secondsLeft -= 1;
      if (_secondsLeft <= 0) {
        unawaited(cancel());
        return;
      }
      notifyListeners();
    });
    notifyListeners();

    try {
      final CardReadResult result = await _service.readOnce(
        parser: parser,
        timeout: scanTimeout,
      );
      _lastResult = result;
      try {
        _employee = await _repository.findByCode(
          result.employeeId,
          baseUrl: _settings.baseUrl,
        );
      } on ApiException catch (error) {
        _employee = null;
        _error = error.statusCode == null
            ? 'Kartu terbaca, tetapi server tidak dapat dihubungi.'
            : 'Kartu terbaca, tetapi profil gagal dimuat (HTTP ${error.statusCode}).';
      }
      if (_employee == null && _error == null) {
        _error =
            'Kartu tidak dikenal di perusahaan ini (${result.employeeId}).';
      }
      _recent = await _store.addRecent(
        RecentScan(
          employeeId: result.employeeId,
          uidHex: result.uidHex,
          readAt: result.readAt,
          name: _employee?.name,
          photo: _employee?.photo,
        ),
      );
      _state = await _service.availability();
    } on NfcReadException catch (error) {
      _error = error.message;
      _state = await _service.availability();
    } catch (error) {
      _error = 'Pembacaan kartu gagal: $error';
      _state = await _service.availability();
    } finally {
      _countdown?.cancel();
      _countdown = null;
      if (mounted) notifyListeners();
    }
  }

  Future<void> cancel() async {
    await _service.cancel();
    _countdown?.cancel();
    _countdown = null;
    _secondsLeft = 0;
    _state = await _service.availability();
    if (mounted) notifyListeners();
  }

  Future<bool> saveSettings(NfcSettings next) async {
    final MifareClassicParser candidate = MifareClassicParser(
      keyAHex: next.keyAHex,
      startSector: next.startSector,
      maxSectors: next.maxSectors,
    );
    final String? base = next.baseUrl.trim().isEmpty
        ? ''
        : _normalizeBase(next.baseUrl);
    if (!candidate.isValid) {
      _error = 'Key A harus 12 digit hex, sector 1..15, maksimal 10 sector.';
      notifyListeners();
      return false;
    }
    if (next.baseUrl.trim().isNotEmpty && base == null) {
      _error = 'Base URL tidak valid (gunakan http:// atau https://).';
      notifyListeners();
      return false;
    }

    _settings = next.copyWith(
      baseUrl: base ?? '',
      keyAHex: next.keyAHex.toUpperCase(),
    );
    await _store.saveSettings(_settings);
    _error = null;
    notifyListeners();
    return true;
  }

  Future<void> clearRecent() async {
    await _store.clearRecent();
    _recent = const <RecentScan>[];
    notifyListeners();
  }

  String? _normalizeBase(String raw) {
    String value = raw.trim();
    if (value.isEmpty) return '';
    if (!value.contains('://')) value = 'http://$value';
    final Uri? uri = Uri.tryParse(value);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return uri
        .replace(path: '', query: '', fragment: '')
        .toString()
        .replaceAll(RegExp(r'/+$'), '');
  }

  bool get mounted => !_disposed;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _countdown?.cancel();
    super.dispose();
  }
}
