import 'api_client.dart';
import 'auth_service.dart';

/// Aset yang sedang dipegang karyawan yang login.
class EmployeeAsset {
  const EmployeeAsset({
    required this.id,
    required this.name,
    required this.code,
    required this.category,
    required this.serialNumber,
    required this.description,
    required this.assignedAt,
    required this.status,
    required this.condition,
  });

  factory EmployeeAsset.fromJson(Map<String, dynamic> data) {
    return EmployeeAsset(
      id: data['id']?.toString() ?? '',
      name: data['name']?.toString() ?? '',
      code: data['code']?.toString() ?? '',
      category: data['category']?.toString(),
      serialNumber: data['serialNumber']?.toString(),
      description: data['description']?.toString(),
      assignedAt: data['assignedAt']?.toString(),
      status: data['status']?.toString() ?? '',
      condition: data['condition']?.toString() ?? 'good',
    );
  }

  final String id;
  final String name;
  final String code;
  final String? category;
  final String? serialNumber;
  final String? description;
  final String? assignedAt;
  final String status;
  final String condition;

  String get conditionLabel {
    switch (condition) {
      case 'good':
        return 'Baik';
      case 'fair':
        return 'Cukup';
      case 'damaged':
        return 'Rusak';
      default:
        return condition;
    }
  }
}

Future<List<EmployeeAsset>> fetchMyAssets() async {
  final String? token = await AuthTokenStore.instance.readToken();
  if (token == null || token.isEmpty) {
    throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
  }
  final Map<String, dynamic> data = await ApiClient.instance.getJson(
    '/content/assets/mine',
    token: token,
  );
  return (data['assets'] as List<dynamic>? ?? const <dynamic>[])
      .whereType<Map>()
      .map((Map row) => EmployeeAsset.fromJson(Map<String, dynamic>.from(row)))
      .toList();
}
