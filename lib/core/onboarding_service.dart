import 'api_client.dart';
import 'auth_service.dart';

/// Biodata yang dikonfirmasi saat onboarding — dicerminkan dari
/// `onboardingView` (`erp-backend-api/src/views/onboarding.view.ts`).
class OnboardingEmployee {
  const OnboardingEmployee({
    required this.code,
    required this.fullName,
    required this.nickname,
    required this.email,
    required this.phone,
    required this.address,
    required this.joinDate,
    required this.region,
    required this.department,
    required this.type,
    required this.status,
  });

  factory OnboardingEmployee.fromJson(Map<String, dynamic> data) {
    String? text(Object? value) {
      final String value2 = value?.toString().trim() ?? '';
      return value2.isEmpty ? null : value2;
    }

    return OnboardingEmployee(
      code: text(data['code']),
      fullName: text(data['fullName']) ?? 'Karyawan',
      nickname: text(data['nickname']),
      email: text(data['email']),
      phone: text(data['phone']),
      address: text(data['address']),
      joinDate: text(data['joinDate']),
      region: text(data['region']),
      department: text(data['department']),
      type: text(data['type']) ?? 'S',
      status: text(data['status']) ?? 'active',
    );
  }

  final String? code;
  final String fullName;
  final String? nickname;
  final String? email;
  final String? phone;
  final String? address;
  final String? joinDate;
  final String? region;
  final String? department;
  final String type;
  final String status;

  bool get isDriver => type == 'D';
}

class OnboardingProgress {
  const OnboardingProgress({
    required this.reviewedAt,
    required this.completedAt,
  });

  factory OnboardingProgress.fromJson(Map<String, dynamic>? data) {
    DateTime? parse(Object? value) {
      final String text = value?.toString() ?? '';
      return text.isEmpty ? null : DateTime.tryParse(text)?.toLocal();
    }

    return OnboardingProgress(
      reviewedAt: parse(data?['reviewedAt']),
      completedAt: parse(data?['completedAt']),
    );
  }

  final DateTime? reviewedAt;
  final DateTime? completedAt;

  bool get reviewed => reviewedAt != null;
  bool get completed => completedAt != null;
}

class OnboardingContent {
  const OnboardingContent({
    required this.id,
    required this.title,
    required this.body,
    required this.linkUrl,
    required this.videoTitle,
    required this.videoPath,
    required this.sortOrder,
  });

  factory OnboardingContent.fromJson(Map<String, dynamic> data) {
    final Map<String, dynamic>? video = data['video'] is Map
        ? Map<String, dynamic>.from(data['video'] as Map)
        : null;
    return OnboardingContent(
      id: data['id']?.toString() ?? '',
      title: data['title']?.toString() ?? 'Materi onboarding',
      body: data['body']?.toString() ?? '',
      linkUrl: data['linkUrl']?.toString(),
      videoTitle: video?['title']?.toString(),
      videoPath: video?['url']?.toString(),
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String title;
  final String body;
  final String? linkUrl;
  final String? videoTitle;

  /// Path API untuk memutar video (`/onboarding/contents/:id/video`).
  final String? videoPath;
  final int sortOrder;

  bool get hasVideo =>
      (videoPath?.trim().isNotEmpty ?? false) ||
      (videoTitle?.trim().isNotEmpty ?? false);
}

class OnboardingState {
  const OnboardingState({
    required this.employee,
    required this.progress,
    required this.contents,
  });

  factory OnboardingState.fromJson(Map<String, dynamic> data) {
    return OnboardingState(
      employee: OnboardingEmployee.fromJson(
        data['employee'] is Map
            ? Map<String, dynamic>.from(data['employee'] as Map)
            : const <String, dynamic>{},
      ),
      progress: OnboardingProgress.fromJson(
        data['status'] is Map
            ? Map<String, dynamic>.from(data['status'] as Map)
            : null,
      ),
      contents: (data['contents'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<Map>()
          .map(
            (Map row) =>
                OnboardingContent.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList(),
    );
  }

  final OnboardingEmployee employee;
  final OnboardingProgress progress;
  final List<OnboardingContent> contents;
}

/// Pesan manusiawi untuk error `/onboarding/*`.
String onboardingErrorMessage(Object error) {
  if (error is ApiException) {
    return switch (error.message) {
      'employee_required' => 'Akun ini belum terhubung ke data karyawan.',
      'employee_not_found' => 'Data karyawan tidak ditemukan. Hubungi HRD.',
      'biodata_review_required' =>
        'Konfirmasi biodata terlebih dahulu sebelum menyelesaikan onboarding.',
      _ => error.message,
    };
  }
  return 'Onboarding tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
}

/// Alur onboarding karyawan baru: baca biodata → review → materi HRD → selesai.
/// Endpoint dan urutannya sama dengan yang dipakai dashboard web.
final class OnboardingService {
  OnboardingService._();

  static final OnboardingService instance = OnboardingService._();

  Future<String> _token() async {
    final String? token = await AuthTokenStore.instance.readToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
    }
    return token;
  }

  Future<OnboardingState> load() async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/onboarding/me',
      token: token,
    );
    return OnboardingState.fromJson(data);
  }

  /// Konfirmasi biodata (mengisi `onboarding_reviewed_at`).
  Future<OnboardingState> review() async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.postJson(
      '/onboarding/review',
      token: token,
    );
    return OnboardingState.fromJson(data);
  }

  /// Tandai onboarding selesai; server menolak bila biodata belum direview.
  Future<OnboardingState> complete() async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.postJson(
      '/onboarding/complete',
      token: token,
    );
    return OnboardingState.fromJson(data);
  }

  /// URL presigned video edukasi satu kartu onboarding (null bila kosong).
  Future<String?> videoUrl(String contentId) async {
    final String token = await _token();
    final Map<String, dynamic> data = await ApiClient.instance.getJson(
      '/onboarding/contents/$contentId/video',
      token: token,
    );
    final String url = data['url']?.toString().trim() ?? '';
    return url.isEmpty ? null : url;
  }
}
