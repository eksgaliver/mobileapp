import 'package:flutter_test/flutter_test.dart';
import 'package:stars/core/app_role.dart';
import 'package:stars/core/auth_service.dart';
import 'package:stars/core/driver_tier.dart';
import 'package:stars/core/notification_line.dart';

void main() {
  group('LineNotification', () {
    test('memetakan payload DO dan sisa waktu', () {
      final DateTime expiry = DateTime.now().toUtc().add(
        const Duration(minutes: 3),
      );

      final LineNotification row = LineNotification.fromJson(<String, dynamic>{
        'id': 'n-1',
        'kind': 'do_accept',
        'title': 'Terima DO',
        'body': 'Unit BM 8002 NO',
        'sound': 'terimaDO',
        'expiresAt': expiry.toIso8601String(),
        'payload': <String, dynamic>{
          'plateNumber': 'BM 8002 NO',
          'sjNumber': 'SJ-9',
          'km': 200,
        },
      });

      expect(row.unitPlate, 'BM 8002 NO');
      expect(row.sjNumber, 'SJ-9');
      expect(row.km, 200);
      expect(row.remaining.inSeconds, inInclusiveRange(170, 180));
    });

    test('dering berhenti setelah lewat batas lima menit', () {
      final LineNotification row = LineNotification.fromJson(<String, dynamic>{
        'id': 'n-2',
        'expiresAt': DateTime.now()
            .toUtc()
            .subtract(const Duration(seconds: 5))
            .toIso8601String(),
      });

      expect(row.remaining, Duration.zero);
    });
  });

  group('deriveAppRole', () {
    test('tipe karyawan D memakai workspace supir', () {
      expect(
        deriveAppRole(const <String, dynamic>{}, <String, dynamic>{
          'employee': <String, dynamic>{'type': 'D'},
        }),
        AppRole.supir,
      );
    });

    test('tipe karyawan lain memakai workspace karyawan', () {
      expect(
        deriveAppRole(const <String, dynamic>{}, <String, dynamic>{
          'employee': <String, dynamic>{'type': 'S'},
        }),
        AppRole.karyawan,
      );
    });

    test('jatuh ke teks role bila tipe tidak ada', () {
      expect(
        deriveAppRole(const <String, dynamic>{
          'role': 'staff',
        }, const <String, dynamic>{}),
        AppRole.karyawan,
      );
      expect(
        deriveAppRole(const <String, dynamic>{}, const <String, dynamic>{}),
        isNull,
      );
    });

    test('peran akun super admin menang atas tipe karyawan', () {
      expect(
        deriveAppRole(
          const <String, dynamic>{'role': 'super_admin'},
          const <String, dynamic>{
            'employee': <String, dynamic>{'type': 'D'},
          },
        ),
        AppRole.superAdmin,
      );
    });
  });

  group('driverTargetForRegion', () {
    test('Riau & Kaltim 6.000 km, Kalteng & Kalbar 7.000 km', () {
      expect(driverTargetForRegion('Riau'), 6000);
      expect(driverTargetForRegion('Kalimantan Timur'), 6000);
      expect(driverTargetForRegion('PK'), 6000);
      expect(driverTargetForRegion('KT'), 6000);
      expect(driverTargetForRegion('Kalimantan Tengah'), 7000);
      expect(driverTargetForRegion('Kalimantan Barat'), 7000);
      expect(driverTargetForRegion('KH'), 7000);
      expect(driverTargetForRegion('KB'), 7000);
      expect(driverTargetForRegion(null), isNull);
    });
  });
}
