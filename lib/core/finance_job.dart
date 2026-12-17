import 'api_client.dart';
import 'auth_service.dart';

/// Satu job finance: trip KM dari input koordinator dengan UJ & SJ.
class FinanceJob {
  const FinanceJob({
    required this.id,
    required this.date,
    required this.km,
    required this.uj,
    required this.sjNumber,
    required this.driver,
    required this.korlap,
    required this.unitPlate,
    required this.paid,
    required this.paidAt,
    required this.paidBy,
  });

  factory FinanceJob.fromJson(Map<String, dynamic> data) {
    double? number(Object? value) =>
        value is num ? value.toDouble() : double.tryParse('${value ?? ''}');
    String? text(Object? value) {
      final String parsed = value?.toString() ?? '';
      return parsed.isEmpty ? null : parsed;
    }

    return FinanceJob(
      id: data['id']?.toString() ?? '',
      date: text(data['date']),
      km: number(data['km']),
      uj: number(data['uj']),
      sjNumber: text(data['sjNumber']),
      driver: text(data['driver']),
      korlap: text(data['korlap']),
      unitPlate: text(data['unitPlate']),
      paid: data['paid'] == true,
      paidAt: text(data['paidAt']),
      paidBy: text(data['paidBy']),
    );
  }

  final String id;
  final String? date;
  final double? km;
  final double? uj;
  final String? sjNumber;
  final String? driver;
  final String? korlap;
  final String? unitPlate;

  /// UJ sudah ditransfer ke bank oleh finance.
  final bool paid;
  final String? paidAt;
  final String? paidBy;
}

Future<List<FinanceJob>> fetchFinanceJobs({String? month}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final String query = month == null || month.trim().isEmpty
      ? ''
      : '?month=${Uri.encodeQueryComponent(month.trim())}';
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/mobile/finance-jobs$query',
    token: token,
  );
  final Object? rows = data['rows'];
  if (rows is! List) return const <FinanceJob>[];
  return rows
      .whereType<Map>()
      .map((Map row) => FinanceJob.fromJson(Map<String, dynamic>.from(row)))
      .toList(growable: false);
}

/// Tandai UJ satu trip sudah (true) atau belum (false) masuk bank.
Future<void> verifyFinanceUj({
  required String jobId,
  required bool paid,
}) async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  await ApiClient.instance.postJson(
    '/mobile/finance-jobs/$jobId/verify',
    body: <String, Object?>{'paid': paid},
    token: token,
  );
}
