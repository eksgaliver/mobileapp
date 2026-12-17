/// Titik masuk verifikasi wajah untuk semua layar.
///
/// `tflite_flutter` membutuhkan `dart:ffi` (dan ML Kit `dart:io`), yang tidak
/// tersedia di web. Karena itu implementasi dipilih saat compile: Android/iOS
/// memakai `face_verification_io.dart`, platform lain memakai stub yang
/// menjawab `unavailable` tanpa memuat model.
library;

export 'face_verification_types.dart';
export 'face_verification_stub.dart'
    if (dart.library.io) 'face_verification_io.dart';
