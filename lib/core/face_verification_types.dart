/// Tipe hasil verifikasi wajah yang dipakai semua platform (tanpa dart:ffi).
enum FaceMatchStatus {
  /// Wajah selfie cocok dengan foto profil.
  matched,

  /// Wajah terdeteksi di dua foto, tetapi orangnya berbeda.
  mismatch,

  /// Selfie atau foto profil tidak memuat wajah yang bisa dibaca.
  noFace,

  /// Karyawan belum punya foto profil sehingga tidak ada pembanding.
  noProfilePhoto,

  /// Model/bucket belum siap; verifikasi tidak dapat dijalankan.
  unavailable,
}

class FaceVerificationResult {
  const FaceVerificationResult({
    required this.status,
    this.similarity,
    this.message,
  });

  final FaceMatchStatus status;

  /// Cosine similarity 0..1 (null bila tidak dihitung).
  final double? similarity;
  final String? message;

  bool get matched => status == FaceMatchStatus.matched;

  bool get blocked =>
      status == FaceMatchStatus.mismatch ||
      status == FaceMatchStatus.noFace ||
      status == FaceMatchStatus.noProfilePhoto;
}
