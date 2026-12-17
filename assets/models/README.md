# Model verifikasi wajah absensi

`FaceVerificationService` (`lib/core/face_verification.dart`) memuat model dari:

```
assets/models/mobilefacenet.tflite
```

Taruh file model di folder ini. Tanpa file tersebut:

- absensi tetap bisa dilakukan; kartu verifikasi wajah **disembunyikan** dan
  verifikasi dilewati (tidak ada lagi kalimat "model belum aktif");
- saat model tersedia, selfie absensi **wajib cocok** dengan foto profil
  (cosine similarity >= `FaceVerificationService.matchThreshold`, default 0.60)
  sebelum clock-in dikirim ke server.

## Spesifikasi model

- Arsitektur: MobileFaceNet / face-embedding (bukan classifier wajah).
- Input: `[1, 112, 112, 3]` (NHWC) `float32`, nilai piksel dinormalisasi
  `(pixel - 127.5) / 128`.
- Output: `[1, N]` embedding (N = 128 atau 192), akan dinormalisasi L2 oleh app.
- Ukuran file sekitar 5 MB; kompatibel dengan `tflite_flutter` 0.12.

Deteksi & crop wajah memakai ML Kit (`google_mlkit_face_detection`); model hanya
menghitung embedding. Foto profil karyawan diambil dari
`/people/employees/photo/<key>` (presigned URL) sehingga perbandingan memakai
foto yang sama dengan yang dilihat HRD di dashboard.