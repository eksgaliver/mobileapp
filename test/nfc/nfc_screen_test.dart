import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stars/models/nfc_card.dart';
import 'package:stars/nfc/mifare_classic_parser.dart';
import 'package:stars/nfc/nfc_controller.dart';
import 'package:stars/nfc/nfc_service.dart';
import 'package:stars/nfc/nfc_settings_store.dart';
import 'package:stars/repositories/employee_repository.dart';
import 'package:stars/screens/nfc_screen.dart';

class _FakeNfcService implements MifareNfcService {
  final Completer<CardReadResult> completer = Completer<CardReadResult>();
  bool cancelled = false;

  @override
  Future<NfcAvailabilityState> availability() async =>
      NfcAvailabilityState.idle;

  @override
  Future<CardReadResult> readOnce({
    required MifareClassicParser parser,
    Duration timeout = const Duration(seconds: 60),
    bool requirePayload = true,
  }) {
    return completer.future;
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
    if (!completer.isCompleted) {
      completer.completeError(
        const NfcReadException('cancelled', 'Pemindaian dibatalkan.'),
      );
    }
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> openSettings() async {}
}

class _FakeEmployeeRepository implements EmployeeRepository {
  @override
  Future<NfcEmployee?> findByCode(String code, {String baseUrl = ''}) async {
    return NfcEmployee(
      id: 'employee-1',
      code: code,
      name: 'RECCY NICHOLAS',
      position: 'Staff Operasional',
      department: 'Operasional',
    );
  }
}

/// Scanning state -> result state (kontrak widget test NFC).
void main() {
  testWidgets('scan kartu menampilkan state memindai lalu hasil', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final _FakeNfcService service = _FakeNfcService();
    final NfcController controller = NfcController(
      service: service,
      repository: _FakeEmployeeRepository(),
      store: NfcSettingsStore(),
    );

    await tester.pumpWidget(
      MaterialApp(home: NfcScreen(controller: controller)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Scan Kartu'), findsOneWidget);
    await tester.tap(find.text('Scan Kartu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.text('Tempelkan kartu karyawan'), findsOneWidget);

    service.completer.complete(
      CardReadResult(
        employeeId: 'PK.S.003',
        uidHex: 'AA:BB:CC:DD',
        readAt: DateTime(2026, 12, 4, 9, 41),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    expect(find.text('PK.S.003'), findsWidgets);
    expect(find.textContaining('RECCY NICHOLAS'), findsWidgets);
    expect(find.textContaining('AA:BB:CC:DD'), findsWidgets);
  });
}
