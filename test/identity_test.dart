import 'package:flutter_test/flutter_test.dart';
import 'package:stars/core/app_identity.dart';

void main() {
  test('package id matches the published identity', () {
    expect(AppIdentity.packageName, 'com.stars.raihanrivana');
    expect(AppIdentity.name, 'S.T.A.R.S');
  });

  test('certificate fingerprints match the published signing identity', () {
    expect(
      CertificateIdentity.sha1,
      '36:BF:2A:10:3C:8E:42:B3:F6:4D:4C:3F:38:1B:B0:88:61:9B:42:FA',
    );
    expect(
      CertificateIdentity.sha256,
      '9B:8A:55:8A:1E:B1:0F:87:B3:D9:BF:A5:87:15:7D:D7:F5:82:71:C3:F8:BE:6E:89:30:FF:6A:6B:F7:A1:0B:3D',
    );
  });
}
