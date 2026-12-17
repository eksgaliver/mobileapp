import 'face_verification_types.dart';

/// Stub untuk platform tanpa `dart:ffi` (web).
///
/// Kontraknya sama dengan implementasi Android/iOS: layar Absensi tetap bisa
/// memanggil [isModelAvailable] dan [verify], tetapi hasilnya selalu
/// `unavailable` sehingga absensi berjalan tanpa pemeriksaan wajah.
final class FaceVerificationService {
  FaceVerificationService._();

  static final FaceVerificationService instance = FaceVerificationService._();

  static const String modelAsset = 'assets/models/mobilefacenet.tflite';

  /// Ambang cosine similarity; di bawah ini dianggap wajah berbeda.
  static const double matchThreshold = 0.60;

  Future<bool> isModelAvailable() async => false;

  void invalidateProfile([String? photo]) {}

  Future<FaceVerificationResult> verify({required String selfiePath}) async {
    return const FaceVerificationResult(
      status: FaceMatchStatus.unavailable,
      message:
          'Verifikasi wajah hanya tersedia di aplikasi Android/iOS. '
          'Di web, absensi berjalan tanpa pemeriksaan wajah.',
    );
  }
}
