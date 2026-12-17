// Model untuk fitur pembaca kartu NFC (MIFARE Classic 1K).

/// Pengaturan pembaca yang dipersist di perangkat.
class NfcSettings {
  const NfcSettings({
    this.baseUrl = '',
    this.keyAHex = 'FFFFFFFFFFFF',
    this.startSector = 1,
    this.maxSectors = 10,
  });

  factory NfcSettings.fromJson(Map<String, dynamic> data) {
    return NfcSettings(
      baseUrl: data['baseUrl']?.toString() ?? '',
      keyAHex: (data['keyAHex']?.toString() ?? 'FFFFFFFFFFFF').toUpperCase(),
      startSector: (data['startSector'] as num?)?.toInt() ?? 1,
      maxSectors: (data['maxSectors'] as num?)?.toInt() ?? 10,
    );
  }

  /// Kosong = pakai server ERP aktif di aplikasi.
  final String baseUrl;

  /// Key A 6 byte hex; default key pabrik FFFFFFFFFFFF.
  final String keyAHex;
  final int startSector;
  final int maxSectors;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'baseUrl': baseUrl,
    'keyAHex': keyAHex,
    'startSector': startSector,
    'maxSectors': maxSectors,
  };

  NfcSettings copyWith({
    String? baseUrl,
    String? keyAHex,
    int? startSector,
    int? maxSectors,
  }) {
    return NfcSettings(
      baseUrl: baseUrl ?? this.baseUrl,
      keyAHex: keyAHex ?? this.keyAHex,
      startSector: startSector ?? this.startSector,
      maxSectors: maxSectors ?? this.maxSectors,
    );
  }
}

/// Hasil satu pembacaan kartu.
class CardReadResult {
  const CardReadResult({
    required this.employeeId,
    required this.uidHex,
    required this.readAt,
  });

  final String employeeId;
  final String uidHex;
  final DateTime readAt;
}

/// Profil karyawan yang dipanggil setelah kartu terbaca.
class NfcEmployee {
  const NfcEmployee({
    required this.id,
    required this.code,
    required this.name,
    this.photo,
    this.position,
    this.department,
    this.region,
    this.type,
    this.joinDate,
    this.status,
  });

  factory NfcEmployee.fromJson(Map<String, dynamic> data) {
    return NfcEmployee(
      id: data['id']?.toString() ?? '',
      code: data['code']?.toString(),
      name: data['name']?.toString() ?? 'Karyawan',
      photo: data['photo']?.toString(),
      position: data['position']?.toString(),
      department: data['department']?.toString(),
      region: data['region']?.toString(),
      type: data['type']?.toString(),
      joinDate: data['joinDate']?.toString(),
      status: data['status']?.toString(),
    );
  }

  final String id;
  final String? code;
  final String name;
  final String? photo;
  final String? position;
  final String? department;
  final String? region;
  final String? type;
  final String? joinDate;
  final String? status;

  String get initials {
    final List<String> parts = name
        .split(' ')
        .where((String part) => part.trim().isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ST';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }
}

/// Baris riwayat scan (maks 20, disimpan lokal).
class RecentScan {
  const RecentScan({
    required this.employeeId,
    required this.uidHex,
    required this.readAt,
    this.name,
    this.photo,
  });

  factory RecentScan.fromJson(Map<String, dynamic> data) {
    return RecentScan(
      employeeId: data['employeeId']?.toString() ?? '',
      uidHex: data['uidHex']?.toString() ?? '',
      readAt:
          DateTime.tryParse(data['readAt']?.toString() ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      name: data['name']?.toString(),
      photo: data['photo']?.toString(),
    );
  }

  final String employeeId;
  final String uidHex;
  final DateTime readAt;
  final String? name;
  final String? photo;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'employeeId': employeeId,
    'uidHex': uidHex,
    'readAt': readAt.toUtc().toIso8601String(),
    'name': name,
    'photo': photo,
  };

  String get initials {
    final String value = name?.trim() ?? '';
    if (value.isEmpty) {
      return employeeId.isEmpty ? 'ST' : employeeId.substring(0, 1);
    }
    final List<String> parts = value.split(' ');
    return parts.length > 1
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : value.substring(0, 1).toUpperCase();
  }
}
