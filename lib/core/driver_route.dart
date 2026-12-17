import 'dart:async';

import 'api_client.dart';
import 'auth_service.dart';
import 'image_upload.dart';
import 'offline_cache.dart';

/// Rute yang sedang dipegang supir (`GET /mobile/driver-route`).
class DriverRoute {
  const DriverRoute({
    required this.id,
    required this.status,
    required this.routeCode,
    required this.customer,
    required this.commodity,
    required this.originLabel,
    required this.destinationLabel,
    required this.originLat,
    required this.originLng,
    required this.destinationLat,
    required this.destinationLng,
    required this.km,
    required this.driverWage,
    required this.contractNumber,
    required this.unitPlate,
    required this.dispatchDate,
    required this.assignedAt,
    required this.spbLoad,
    required this.spbUnload,
    required this.verifiedAt,
  });

  factory DriverRoute.fromJson(Map<String, dynamic> data) {
    double? number(Object? value) =>
        value is num ? value.toDouble() : double.tryParse('${value ?? ''}');

    final Map<String, dynamic>? origin = data['origin'] is Map
        ? Map<String, dynamic>.from(data['origin'] as Map)
        : null;
    final Map<String, dynamic>? destination = data['destination'] is Map
        ? Map<String, dynamic>.from(data['destination'] as Map)
        : null;
    final Map<String, dynamic> spb = data['spb'] is Map
        ? Map<String, dynamic>.from(data['spb'] as Map)
        : const <String, dynamic>{};

    return DriverRoute(
      id: data['id']?.toString() ?? '',
      status: data['status']?.toString() ?? 'assigned',
      routeCode: data['routeCode']?.toString(),
      customer: data['customer']?.toString(),
      commodity: data['commodity']?.toString(),
      originLabel: data['originLabel']?.toString(),
      destinationLabel: data['destinationLabel']?.toString(),
      originLat: number(origin?['latitude']),
      originLng: number(origin?['longitude']),
      destinationLat: number(destination?['latitude']),
      destinationLng: number(destination?['longitude']),
      km: number(data['km']),
      driverWage: number(data['driverWage']),
      contractNumber: data['contractNumber']?.toString(),
      unitPlate: data['unitPlate']?.toString(),
      dispatchDate: data['dispatchDate']?.toString(),
      assignedAt: data['assignedAt']?.toString(),
      spbLoad: spb['load'] == true,
      spbUnload: spb['unload'] == true,
      verifiedAt: spb['verifiedAt']?.toString(),
    );
  }

  final String id;
  final String status;
  final String? routeCode;
  final String? customer;
  final String? commodity;
  final String? originLabel;
  final String? destinationLabel;
  final double? originLat;
  final double? originLng;
  final double? destinationLat;
  final double? destinationLng;
  final double? km;
  final double? driverWage;
  final String? contractNumber;
  final String? unitPlate;
  final String? dispatchDate;
  final String? assignedAt;
  final bool spbLoad;
  final bool spbUnload;
  final String? verifiedAt;

  bool get hasOrigin => originLat != null && originLng != null;
  bool get hasDestination => destinationLat != null && destinationLng != null;
  bool get hasMap => hasOrigin || hasDestination;

  /// Rute yang tujuannya belum diisi dianggap standby, bukan siap jalan.
  bool get isStandby => (destinationLabel ?? '').trim().isEmpty;

  String get displayStatusLabel => isStandby ? 'Standby' : statusLabel;

  /// Label status yang enak dibaca di kartu.
  String get statusLabel => switch (status) {
    'assigned' => 'Siap jalan',
    'pending' => 'Menunggu konfirmasi',
    'completed' => 'Selesai',
    'cancelled' => 'Dibatalkan',
    _ => status,
  };
}

/// Unggah bukti SPB (muat|bongkar) untuk baris matriks rute ini. Server
/// menyimpan satu foto per slot; aplikasi mengunci slot yang sudah terisi
/// sehingga supir tidak bisa mengunggah ulang.
Future<void> uploadDriverSpb({
  required String matrixId,
  required String slot,
  required String filePath,
}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final String uploadPath = await prepareImageForUpload(filePath);
  try {
    await ApiClient.instance.postMultipart(
      '/mobile/driver-route/spb',
      fields: <String, String>{'matrixId': matrixId, 'slot': slot},
      files: <String, String>{'file': uploadPath},
      token: token,
    );
  } finally {
    await discardPreparedImage(filePath, uploadPath);
  }
}

/// Ambil rute aktif supir; `null` bila belum ada penugasan (404).
/// [matrixId] berasal dari payload notifikasi DO supaya yang tampil tepat baris
/// matriks KM yang baru diterima.
Future<DriverRoute?> fetchDriverRoute({String? matrixId}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final String query = matrixId == null || matrixId.trim().isEmpty
      ? ''
      : '?matrixId=${Uri.encodeQueryComponent(matrixId.trim())}';
  try {
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/mobile/driver-route$query',
      token: token,
    );
    unawaited(writePayloadCache('driver_route', data));
    return DriverRoute.fromJson(data);
  } on ApiException catch (error) {
    if (error.statusCode == 404) {
      unawaited(clearPayloadCache('driver_route'));
      return null;
    }
    rethrow;
  }
}
