import 'api_client.dart';
import 'auth_service.dart';

/// Satu isian koordinator di matriks harian (`GET /mobile/km-inputs`):
/// status apa pun (KM, batal, NUP/NUPL, S.T, ...) kecuali P.B/A.B.
class CoordinatorKmInput {
  const CoordinatorKmInput({
    required this.id,
    required this.date,
    required this.status,
    required this.km,
    required this.noteKm,
    required this.sjNumber,
    required this.info,
    required this.location,
    required this.unitPlate,
    required this.driver,
    required this.korlap,
    required this.updatedAt,
  });

  factory CoordinatorKmInput.fromJson(Map<String, dynamic> data) {
    double? number(Object? value) =>
        value is num ? value.toDouble() : double.tryParse('${value ?? ''}');
    String? text(Object? value) {
      final String parsed = value?.toString() ?? '';
      return parsed.isEmpty ? null : parsed;
    }

    return CoordinatorKmInput(
      id: data['id']?.toString() ?? '',
      date: text(data['date']),
      status: text(data['status']),
      km: number(data['km']),
      noteKm: number(data['noteKm']),
      sjNumber: text(data['sjNumber']),
      info: text(data['info']),
      location: text(data['location']),
      unitPlate: text(data['unitPlate']),
      driver: text(data['driver']),
      korlap: text(data['korlap']),
      updatedAt: text(data['updatedAt']),
    );
  }

  final String id;
  final String? date;
  final String? status;
  final double? km;
  final double? noteKm;
  final String? sjNumber;
  final String? info;
  final String? location;
  final String? unitPlate;
  final String? driver;
  final String? korlap;
  final String? updatedAt;
}

/// Hasil daftar: `scope` = `driver` (baris milik sendiri) atau `coordinator`
/// (seluruh supir di unit korlap yang login).
class CoordinatorKmResult {
  const CoordinatorKmResult({required this.scope, required this.rows});

  final String scope;
  final List<CoordinatorKmInput> rows;

  bool get isCoordinator => scope == 'coordinator';
}

Future<CoordinatorKmResult> fetchCoordinatorKmInputs({String? month}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final String query = month == null || month.trim().isEmpty
      ? ''
      : '?month=${Uri.encodeQueryComponent(month.trim())}';
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/km-inputs$query',
    token: token,
  );
  final Object? rows = data['rows'];
  return CoordinatorKmResult(
    scope: data['scope']?.toString() ?? 'driver',
    rows: rows is List
        ? rows
              .whereType<Map>()
              .map(
                (Map row) =>
                    CoordinatorKmInput.fromJson(Map<String, dynamic>.from(row)),
              )
              .toList(growable: false)
        : const <CoordinatorKmInput>[],
  );
}
