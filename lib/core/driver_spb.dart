import 'api_client.dart';
import 'auth_service.dart';

/// Satu rute (baris matriks KM) yang diberikan koordinator, lengkap dengan
/// status bukti SPB muat/bongkar (`GET /mobile/driver-spb`).
class DriverSpbRoute {
  const DriverSpbRoute({
    required this.id,
    required this.dispatchDate,
    required this.routeCode,
    required this.customer,
    required this.origin,
    required this.destination,
    required this.region,
    required this.korlap,
    required this.km,
    required this.contractNumber,
    required this.unitPlate,
    required this.spbLoad,
    required this.spbUnload,
    required this.spbLoadAt,
    required this.spbUnloadAt,
  });

  factory DriverSpbRoute.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic> spb = data['spb'] is Map
        ? Map<String, dynamic>.from(data['spb'] as Map)
        : const <String, dynamic>{};
    double? number(Object? value) =>
        value is num ? value.toDouble() : double.tryParse('${value ?? ''}');
    String? text(Object? value) {
      final String parsed = value?.toString() ?? '';
      return parsed.isEmpty ? null : parsed;
    }

    return DriverSpbRoute(
      id: data['id']?.toString() ?? '',
      dispatchDate: text(data['dispatchDate']),
      routeCode: text(data['routeCode']),
      customer: text(data['customer']),
      origin: text(data['origin']),
      destination: text(data['destination']),
      region: text(data['region']),
      korlap: text(data['korlap']),
      km: number(data['km']),
      contractNumber: text(data['contractNumber']),
      unitPlate: text(data['unitPlate']),
      spbLoad: spb['load'] == true,
      spbUnload: spb['unload'] == true,
      spbLoadAt: text(spb['loadAt']),
      spbUnloadAt: text(spb['unloadAt']),
    );
  }

  final String id;
  final String? dispatchDate;
  final String? routeCode;
  final String? customer;
  final String? origin;
  final String? destination;
  final String? region;
  final String? korlap;
  final double? km;
  final String? contractNumber;
  final String? unitPlate;
  final bool spbLoad;
  final bool spbUnload;
  final String? spbLoadAt;
  final String? spbUnloadAt;

  /// Kedua bukti (muat + bongkar) sudah diunggah.
  bool get complete => spbLoad && spbUnload;
}

/// Ambil semua SPB/rute supir untuk satu bulan (default: bulan berjalan).
Future<List<DriverSpbRoute>> fetchDriverSpbRoutes({String? month}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final String query = month == null || month.trim().isEmpty
      ? ''
      : '?month=${Uri.encodeQueryComponent(month.trim())}';
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/driver-spb$query',
    token: token,
  );
  final Object? routes = data['routes'];
  if (routes is! List) return const <DriverSpbRoute>[];
  return routes
      .whereType<Map>()
      .map((Map row) => DriverSpbRoute.fromJson(Map<String, dynamic>.from(row)))
      .toList(growable: false);
}
