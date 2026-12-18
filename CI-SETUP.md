# CI/CD iOS — S.T.A.R.S (GitHub Actions)

Alur: `push tag v*` atau tombol **Run workflow** → GitHub Actions (macOS runner) →
`flutter build ios` → archive + export IPA (cloud signing lewat App Store Connect API key) →
unggah ke **App Store Connect** → build muncul di **TestFlight** dan bisa dipilih untuk review App Store.

Yang **sudah** disiapkan di repo ini:

| File | Fungsi |
| --- | --- |
| `.github/workflows/ios-release.yml` | Workflow build + upload |
| `ios/Podfile` | Platform minimum iOS 16 + CocoaPods integration |
| `ios/ExportOptions.plist` | Opsi export IPA (`app-store-connect`) |
| `ios/Runner/PrivacyInfo.xcprivacy` | Privacy manifest (wajib sejak 2024) |
| `ios/Runner/Runner.entitlements` | `aps-environment` untuk push notifikasi |
| `ios/Runner.xcodeproj` | Deployment target 16.0, automatic signing, GoogleService-Info.plist & PrivacyInfo terdaftar di target Runner |

Yang **tidak bisa dibuat otomatis** (butuh akun Apple/Firebase/GitHub Anda) — ikuti bagian A–E.

---

## A. Data yang harus Anda ambil dari Apple (15 menit)

### A1. Team ID
1. Buka https://developer.apple.com/account → **Membership details**.
2. Catat **Team ID** (10 karakter, misal `A1B2C3D4E5`).

### A2. App Store Connect API Key (untuk upload otomatis)
1. Buka https://appstoreconnect.apple.com → **Users and Access** → tab **Integrations**
   (bagian **App Store Connect API**) → tombol **+**.
2. Name: `stars-ci`, Access/Role: **Admin**.
   Role Admin wajib — pembuatan **certificate & provisioning profile** ditolak (403)
   untuk key dengan role lebih rendah, dan upload `altool` butuh Admin/App Manager.
3. **Download** file `AuthKey_XXXXXXXXXX.p8` — file ini **hanya bisa diunduh sekali**.
4. Catat **Key ID** (10 karakter) dan **Issuer ID** (UUID, di atas daftar keys).

### A3. App ID & capability Push
1. https://developer.apple.com/account → **Identifiers** → cari `com.stars.raihanrivana`.
2. Jika belum ada: **+** → App IDs → App → Bundle ID `com.stars.raihanrivana`.
3. Pastikan **Push Notifications** tercentang (dibutuhkan entitlement `aps-environment`).

### A4. Kunci APNs (untuk push Firebase → iOS)
1. https://developer.apple.com/account → **Keys** → **+** → centang
   **Apple Push Notifications service (APNs)** → Download `AuthKey_YYYYYYYYYY.p8`.
2. Catat Key ID-nya. Kunci ini nanti diunggah ke Firebase (langkah C2), bukan ke GitHub.

---

## B. App Store Connect: buat record aplikasi (5 menit)

1. https://appstoreconnect.apple.com → **My Apps** → **+** → **New App**.
2. Platform **iOS**, Name: `S.T.A.R.S` (jika bentrok, misal `S.T.A.R.S ERP`),
   Primary Language: **Indonesian**, Bundle ID: `com.stars.raihanrivana`, SKU: `stars-mobile`.
3. **Wajib ada sebelum upload pertama**, kalau tidak `altool` menolak dengan
   *"No suitable application records were found"*.

---

## C. Firebase iOS + push (10 menit)

### C1. GoogleService-Info.plist
1. https://console.firebase.google.com → project `stars-a0c80` (sama dengan `google-services.json` Android) → **Project settings** → **Your apps** → **Add app** → **iOS**.
2. Bundle ID: `com.stars.raihanrivana` → Register → **Download GoogleService-Info.plist**.

### C2. Upload APNs key ke Firebase
1. Firebase console → **Project settings** → tab **Cloud Messaging** → bagian aplikasi iOS → **APNs Authentication Key** → Upload.
2. Isi file `.p8` dari A4, Key ID (A4), dan Team ID (A1).
   Tanpa ini: aplikasi tetap jalan (push gagal ditangani graceful), tapi notifikasi iOS tidak akan terkirim.

---

## D. GitHub: repo + secrets (10 menit)

Repo **belum ada**. Buat repo kosong dulu (private disarankan), lalu dari folder `mobileapp`:

```bash
# dari /Users/it/Public/stars-new/mobileapp
git remote add origin https://github.com/<USERNAME>/stars-mobile.git
git push -u origin main
```

Lalu buka **Settings → Secrets and variables → Actions → New repository secret** dan isi 5 secret:

| Secret | Isi |
| --- | --- |
| `APPLE_TEAM_ID` | Team ID dari A1 |
| `ASC_KEY_ID` | Key ID dari A2 (key role **Admin**) |
| `ASC_ISSUER_ID` | Issuer ID dari A2 |
| `ASC_PRIVATE_KEY` | Isi teks penuh file `AuthKey_XXXXXXXXXX.p8` |
| `GOOGLE_SERVICE_INFO_PLIST` | base64 dari GoogleService-Info.plist |
| `BUILD_CERTIFICATE_BASE64` | base64 dari `stars_ci_dist.p12` (Apple Distribution) |
| `P12_PASSWORD` | password `.p12` |
| `PROVISIONING_PROFILE_BASE64` | base64 dari `stars_appstore.mobileprovision` |

Signing memakai **manual signing**: workflow memasang `.p12` ke keychain temporer dan
profile ke `~/Library/MobileDevice/Provisioning Profiles`, lalu `Release.xcconfig`
mengisi `PROVISIONING_PROFILE_SPECIFIER` dengan nama profile **`S.T.A.R.S App Store CI`**.
Artifact cert/profile tersimpan lokal di `cert/` (jangan di-commit; masa berlaku cert s.d. Des 2027).

Membuat nilai base64 (di Mac):

```bash
base64 -i ~/Downloads/GoogleService-Info.plist | pbcopy   # paste ke secret
cat ~/Downloads/AuthKey_XXXXXXXXXX.p8 | pbcopy            # paste ke secret ASC_PRIVATE_KEY
```

> File `GoogleService-Info.plist` sengaja **di-gitignore**: CI menulisnya dari secret
> setiap kali build, jadi jangan di-commit.

---

## E. Jalankan build pertama

1. GitHub → tab **Actions** → **iOS Release** → **Run workflow** (branch `main`, upload = true).
2. Yang dihasilkan:
   - Build `1.8.3 (42)` dst. — build number = angka di `pubspec.yaml` + nomor run, selalu naik.
   - IPA + dSYM tersimpan sebagai artifact 14 hari.
   - Metadata build terkirim ke App Store Connect (muncul di TestFlight setelah diproses ± 10–30 menit).
3. Untuk rilis berikutnya cukup ganti `version:` di `pubspec.yaml` (misal `1.8.4+41`) lalu jalankan lagi.
   Atau push tag: `git tag v1.8.4 && git push origin v1.8.4`.

---

## F. Metadata App Store (langsung submit review)

Setelah build muncul di App Store Connect → **App Store** tab:

1. **Screenshots** wajib: iPhone 6.9" (1320×2868) dan/atau 6.5" (1242×2688 atau 1284×2778).
   Cara cepat tanpa Xcode: install build via TestFlight di iPhone → screenshot → kirim ke Mac → upload (ukuran boleh di-resize, minimal sisi sesuai di atas).
2. **Description** — draft siap pakai:

   > S.T.A.R.S (Smart Terintegrasi Administrasi, Reporting & Sistem) adalah platform HRIS dan logistik
   > perusahaan: presensi dengan verifikasi wajah & geofence, absensi NFC, pengajuan cuti/izin,
   > slip & dokumen karyawan, feed internal, serta operasional armada — jadwal trip, pengiriman (DO),
   > bukti SPB dengan pemindaian dokumen, dan laporan KPI.
   >
   > Akun dibuat oleh admin perusahaan Anda. Hubungi HR/admin untuk mendapatkan akses.

3. **Privacy Policy URL** (wajib) — hosting statis sederhana, misal GitHub Pages/repo publik berisi `privacy.html` yang menjelaskan: data karyawan, lokasi saat absensi, kamera (selfie + dokumen), disimpan di server perusahaan Anda. Bisa saya buatkan filenya bila diminta.
4. **App Privacy** (nutrition labels): kumpulkan data *Contact Info, Identifiers, Location, Photos, User Content* — semuanya **linked to user**, tujuan **App Functionality**.
5. **Kategori**: Business. **Support URL**: boleh sama dengan privacy policy.
6. **App Review Information**: isi akun demo (**wajib** — aplikasi tidak bisa dipakai tanpa login) + catatan: "Multi-company HRIS; akun demo: user demo, password: …".
7. Pilih build (dari TestFlight) → **Add for Review** → **Submit**.

Catatan guideline: bila reviewer menilai aplikasi ini eksklusif milik satu perusahaan, Apple bisa
mengarahkan distribusi lewat **Apple Business Manager (custom app)**. Untuk menghindari itu, pastikan
deskripsi menegaskan produk B2B multi-perusahaan yang bisa dipakai perusahaan mana pun.

---

## Troubleshooting

| Gejala | Penyebab & solusi |
| --- | --- |
| `Signing for "Runner" requires a development team` | Secret `APPLE_TEAM_ID` salah/kosong. |
| `No Accounts / Cloud signing permission error` | Role API key bukan Admin/App Manager, atau `.p8` tidak utuh saat dipaste (harus termasuk BEGIN/END). |
| `No profiles for 'com.stars.raihanrivana' were found` | App ID belum ada / capability Push belum aktif di portal (A3). Buat sekali via https://developer.apple.com/account → Identifiers. |
| `No suitable application records were found` saat upload | Record aplikasi belum dibuat di App Store Connect (bagian B). |
| `ITMS-91055/91053` (privacy manifest) | Sudah dimitigasi `PrivacyInfo.xcprivacy`; kalau warning menyebut SDK pihak ketiga, update plugin terkait. |
| `Pod install` gagal menyebut deployment target | Ada plugin baru yang butuh > iOS 16 — naikkan bersama: `ios/Podfile`, pbxproj (3 tempat), `AppFrameworkInfo.plist`. |
| Build number ditolak `already used` | Jalankan ulang workflow (run number naik otomatis) atau naikkan angka `+x` di `pubspec.yaml`. |
| `altool` tidak ditemukan (Xcode baru) | Ganti langkah upload dengan fastlane `pilot`/Transporter; jalankan `xcrun altool --help` di runner untuk memastikan. |
| `has conflicting provisioning settings` | `CODE_SIGN_STYLE` di `project.pbxproj` target Runner harus `Manual` (nilai pbxproj mengalahkan xcconfig). Lihat commit c7e36f4. |
| `requires a provisioning profile with the Push Notifications feature` saat export | `ExportOptions.plist` wajib memuat `provisioningProfiles` (map bundle ID → nama profile). |
| `Invalid large app icon ... alpha channel` | Ikon App Store tidak boleh transparan; ratakan semua PNG `AppIcon.appiconset` ke RGB tanpa alpha. |
| `The job was not acquired by Runner` | Kapasitas runner GitHub sedang penuh — bukan error kode; dispatch ulang. |

## Catatan penting

- **Xcode tidak terpasang di Mac ini** — semua build iOS memang harus lewat CI. Jangan jalankan `flutter build ipa` lokal sebelum Xcode di-install.
- `assets/models/` hanya berisi README; `mobilefacenet.tflite` tidak ada di repo. Face verification akan gagal degrade ke stub di perangkat — lengkapi sebelum rilis produksi.
- API ERP saat ini HTTP (`NSAllowsArbitraryLoads=true`); aman untuk review, tapi idealnya HTTPS sebelum skala produksi.