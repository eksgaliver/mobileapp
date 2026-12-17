import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:stars/nfc/mifare_classic_parser.dart';

/// Kontrak kartu desktop: MIFARE Classic 1K, payload `{"id":"<employee_id>"}`
/// mulai sector 1 block 4, zero-pad ke kelipatan 16 byte.
void main() {
  test('JSON dalam satu sector', () {
    final List<int> bytes = MifareClassicParser.paddedBytes(
      '{"id":"PK.S.003"}',
    );
    expect(bytes.length, lessThanOrEqualTo(48));
    expect(MifareClassicParser.parseBytes(bytes)?.employeeId, 'PK.S.003');
  });

  test('JSON melintasi dua sector', () {
    final String text = '{"id":"PK.S.003","note":"${'x' * 60}"}';
    final List<int> bytes = MifareClassicParser.paddedBytes(text);
    expect(bytes.length, greaterThan(48));
    expect(MifareClassicParser.parseBytes(bytes)?.employeeId, 'PK.S.003');
  });

  test('padding NUL di belakang payload', () {
    final List<int> bytes = <int>[
      ...utf8.encode('{"id":"CDEF.S.004"}'),
      ...List<int>.filled(29, 0),
    ];
    expect(MifareClassicParser.parseBytes(bytes)?.employeeId, 'CDEF.S.004');
  });

  test('garbage bytes sebelum dan sesudah JSON', () {
    final List<int> bytes = <int>[
      ...utf8.encode('\u0001\u0002GARBAGE-'),
      ...utf8.encode('{"id":"PK.S.003"}'),
      ...utf8.encode('-TAIL\u0007'),
    ];
    expect(MifareClassicParser.parseBytes(bytes)?.employeeId, 'PK.S.003');
  });

  test('kartu kosong / hanya NUL', () {
    expect(MifareClassicParser.parseBytes(const <int>[]), isNull);
    expect(MifareClassicParser.parseBytes(List<int>.filled(48, 0)), isNull);
    expect(MifareClassicParser.parseBytes(utf8.encode('tanpa json')), isNull);
  });

  test('auth gagal di sector berikutnya: hasil sector 1 tetap dipakai', () {
    // Sector 2 tidak terautentikasi → hanya 3 block sector 1 yang terkumpul.
    final List<int> sector1 = MifareClassicParser.paddedBytes(
      '{"id":"PK.S.003"}',
    );
    final List<int> bytes = <int>[
      ...sector1,
      ...List<int>.filled(48 - sector1.length, 0),
    ];
    expect(MifareClassicParser.parseBytes(bytes)?.employeeId, 'PK.S.003');

    // Semua sector gagal dibaca (nol) → kartu dianggap kosong.
    expect(MifareClassicParser.parseBytes(List<int>.filled(48, 0)), isNull);
  });

  test('id tidak valid / bukan field id ditolak', () {
    expect(
      MifareClassicParser.parseBytes(utf8.encode('{"id":"../../etc/passwd"}')),
      isNull,
    );
    expect(MifareClassicParser.parseBytes(utf8.encode('{"id":""}')), isNull);
    expect(MifareClassicParser.parseBytes(utf8.encode('{"nama":"X"}')), isNull);
    expect(MifareClassicParser.parseBytes(utf8.encode('{"id":123}')), isNull);
  });

  test('pengaturan default: Key A FFFFFFFFFFFF, sector 1..10', () {
    const MifareClassicParser parser = MifareClassicParser();
    expect(parser.isValid, isTrue);
    expect(parser.keyABytes(), <int>[0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
    expect(parser.sectors, <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    expect(MifareClassicParser.dataBlocksOf(1), <int>[4, 5, 6]);
    expect(const MifareClassicParser(keyAHex: 'XYZ').isValid, isFalse);
    expect(
      const MifareClassicParser(startSector: 12, maxSectors: 10).isValid,
      isFalse,
    );
  });
}
