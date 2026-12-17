import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Payload kartu yang valid: `{"id":"PK.S.003"}`.
class CardPayload {
  const CardPayload({required this.employeeId, required this.json});

  /// Kode karyawan dari field `id`.
  final String employeeId;

  /// Teks JSON yang valid (tanpa padding NUL).
  final String json;
}

/// Parser murni untuk kartu MIFARE Classic 1K yang ditulis aplikasi desktop.
///
/// Kontrak byte-for-byte:
/// - payload UTF-8 `{"id":"<employee_id>"}` mulai sector 1 block 4;
/// - maksimal 10 sector, tiap sector 3 block data (block trailer dilewati);
/// - payload di-zero-pad ke kelipatan 16 byte dan boleh melintasi sector;
/// - ambil substring dari `{` pertama sampai `}` terakhir, lalu JSON.parse.
class MifareClassicParser {
  const MifareClassicParser({
    this.keyAHex = 'FFFFFFFFFFFF',
    this.startSector = 1,
    this.maxSectors = 10,
  });

  static const int blockSize = 16;
  static const int blocksPerSector = 4;
  static const int sectorTrailerOffset = 3;

  /// MIFARE Classic 1K punya 16 sector (0..15); sector 0 untuk manufacturer.
  static const int sectorLimit = 16;

  static final RegExp keyAPattern = RegExp(r'^[0-9A-Fa-f]{12}$');
  static final RegExp employeeIdPattern = RegExp(r'^[A-Za-z0-9._-]{1,40}$');

  final String keyAHex;
  final int startSector;
  final int maxSectors;

  bool get isValid =>
      keyAPattern.hasMatch(keyAHex) &&
      startSector >= 1 &&
      maxSectors >= 1 &&
      startSector + maxSectors <= sectorLimit;

  /// Key A sebagai 6 byte (FFFFFFFFFFFF = default key).
  Uint8List keyABytes() {
    final String hex = keyAHex.toUpperCase();
    return Uint8List.fromList(<int>[
      for (int i = 0; i + 1 < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ]);
  }

  /// Sector yang dibaca, urut dan dibatasi 1..15.
  List<int> get sectors {
    final int end = math.min(startSector + maxSectors, sectorLimit);
    return <int>[
      for (int sector = math.max(startSector, 1); sector < end; sector += 1)
        sector,
    ];
  }

  /// Tiga block data satu sector; block ke-3 adalah trailer (kunci akses).
  static List<int> dataBlocksOf(int sector) => <int>[
    sector * blocksPerSector,
    sector * blocksPerSector + 1,
    sector * blocksPerSector + 2,
  ];

  /// Parse byte hasil baca berurutan.
  ///
  /// Null bila tidak ada JSON, `id` bukan string non-kosong, atau format id
  /// tidak sesuai [employeeIdPattern].
  static CardPayload? parseBytes(List<int> raw) {
    if (raw.isEmpty) return null;

    final List<int> bytes = List<int>.of(raw);
    while (bytes.isNotEmpty && bytes.last == 0) {
      bytes.removeLast();
    }
    if (bytes.isEmpty) return null;

    final String text = utf8.decode(bytes, allowMalformed: true);
    final int start = text.indexOf('{');
    final int end = text.lastIndexOf('}');
    if (start < 0 || end <= start) return null;

    final String json = text.substring(start, end + 1);
    try {
      final Object? decoded = jsonDecode(json);
      if (decoded is! Map) return null;
      final Object? id = decoded['id'];
      if (id is! String) return null;
      final String employeeId = id.trim();
      if (!employeeIdPattern.hasMatch(employeeId)) return null;
      return CardPayload(employeeId: employeeId, json: json);
    } catch (_) {
      return null;
    }
  }

  /// Zero-pad teks ke kelipatan [blockSize] (dipakai test & penulisan kartu).
  static List<int> paddedBytes(String text) {
    final List<int> bytes = utf8.encode(text);
    final int remainder = bytes.length % blockSize;
    if (remainder == 0) return bytes;
    return <int>[...bytes, ...List<int>.filled(blockSize - remainder, 0)];
  }
}
