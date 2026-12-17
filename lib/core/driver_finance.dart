import 'api_client.dart';
import 'auth_service.dart';

/// Tabungan & pinjaman aktif milik supir yang login.
class DriverSavingsLoan {
  const DriverSavingsLoan({
    required this.id,
    required this.employeeCode,
    required this.savings,
    required this.loan,
    required this.updatedAt,
  });

  factory DriverSavingsLoan.fromJson(Map<String, dynamic> data) {
    return DriverSavingsLoan(
      id: data['id']?.toString() ?? '',
      employeeCode: data['employeeCode']?.toString(),
      savings: (data['savings'] as num?)?.toDouble() ?? 0,
      loan: (data['loan'] as num?)?.toDouble() ?? 0,
      updatedAt: DateTime.tryParse(data['createdAt']?.toString() ?? ''),
    );
  }

  final String id;
  final String? employeeCode;
  final double savings;
  final double loan;
  final DateTime? updatedAt;
}

/// Nominal perbaikan & KM/Price aktif milik supir yang login.
class DriverKmRepair {
  const DriverKmRepair({
    required this.id,
    required this.employeeCode,
    required this.repairAmount,
    required this.kmPrice,
    required this.updatedAt,
  });

  factory DriverKmRepair.fromJson(Map<String, dynamic> data) {
    return DriverKmRepair(
      id: data['id']?.toString() ?? '',
      employeeCode: data['employeeCode']?.toString(),
      repairAmount: (data['repairAmount'] as num?)?.toDouble() ?? 0,
      kmPrice: (data['kmPrice'] as num?)?.toDouble() ?? 0,
      updatedAt: DateTime.tryParse(data['createdAt']?.toString() ?? ''),
    );
  }

  final String id;
  final String? employeeCode;
  final double repairAmount;
  final double kmPrice;
  final DateTime? updatedAt;
}

/// Payload `/driver-finance/me` — hanya tersedia untuk akun supir di mobile.
class DriverFinanceData {
  const DriverFinanceData({this.savingsLoan, this.kmRepair});

  factory DriverFinanceData.fromJson(Map<String, dynamic> data) {
    final Object? savings = data['savingsLoan'];
    final Object? repair = data['kmRepair'];
    return DriverFinanceData(
      savingsLoan: savings is Map
          ? DriverSavingsLoan.fromJson(Map<String, dynamic>.from(savings))
          : null,
      kmRepair: repair is Map
          ? DriverKmRepair.fromJson(Map<String, dynamic>.from(repair))
          : null,
    );
  }

  final DriverSavingsLoan? savingsLoan;
  final DriverKmRepair? kmRepair;

  bool get isEmpty => savingsLoan == null && kmRepair == null;
}

String driverFinanceErrorMessage(Object error) {
  if (error is ApiException) {
    return switch (error.message) {
      'driver_required' => 'Menu ini khusus akun supir.',
      'employee_required' => 'Akun ini belum terhubung ke data karyawan.',
      'employee_not_found' => 'Data supir tidak ditemukan. Hubungi HRD.',
      _ => error.message,
    };
  }
  return 'Data keuangan tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
}

final class DriverFinanceService {
  DriverFinanceService._();

  static final DriverFinanceService instance = DriverFinanceService._();

  Future<DriverFinanceData> load() async {
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
    }
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/driver-finance/me',
      token: token,
    );
    return DriverFinanceData.fromJson(data);
  }
}