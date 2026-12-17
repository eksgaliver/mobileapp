/// Everything the app knows about itself and the certificate it ships with.
///
/// Fingerprints must stay in sync with the CERT_SHA1 / CERT_SHA256 meta-data in
/// `android/app/src/main/AndroidManifest.xml`.
abstract final class AppIdentity {
  static const String name = 'S.T.A.R.S';
  static const String expansion = 'Sistem Terpadu Absensi & Rekam Staf';
  static const String tagline = 'Presisi pada setiap kehadiran.';
  static const String packageName = 'com.stars.raihanrivana';
  static const String releaseChannel = 'Rilis produksi';
  static const String version = '1.8.1';
  static const String buildNumber = '39';
  static const String owner = 'Raihan Rivana';
  static const String ownerRole = 'Staf Operasional · DC-1';
}

/// Identity of the Google Play deployment certificate displayed to users.
abstract final class CertificateIdentity {
  static const String displayName = 'Google Play App Signing';
  static const String shortName = 'Google Play';
  static const String commonName = 'Android';
  static const String organization = 'Google Inc.';
  static const String subject =
      'CN=Android, OU=Android, O=Google Inc., L=Mountain View, ST=California, C=US';
  static const String issuer = subject;
  static const String serial =
      '00 8B BD 6F B8 12 B7 AA C7 2E B1 A0 69 A2 BA 0E E9 F1 5D 3C 53';

  /// SHA-1 and SHA-256 fingerprints from `deployment_cert.der`, exported from
  /// the Google Play App Signing certificate in Play Console.
  ///
  /// The upload key remains separate in
  /// `android/keystore/stars-upload.jks` and is guarded by `verifyReleaseSigning`.
  static const String sha1 =
      '36:BF:2A:10:3C:8E:42:B3:F6:4D:4C:3F:38:1B:B0:88:61:9B:42:FA';
  static const String sha256 =
      '9B:8A:55:8A:1E:B1:0F:87:B3:D9:BF:A5:87:15:7D:D7:F5:82:71:C3:F8:BE:6E:89:30:FF:6A:6B:F7:A1:0B:3D';

  static const String signatureAlgorithm = 'SHA256withRSA';
  static const String keyAlgorithm = 'RSA 4096-bit';
  static const String validFrom = '10 November 2026, 13:19';
  static const String validUntil = '10 November 2056, 13:19';
  static const bool selfSigned = true;

  /// Compact form used in chips: last bytes of the SHA-1.
  static String get sha1Short => sha1.substring(sha1.length - 17);
}
