/// Application roles. Each role owns its dashboard content while sharing the
/// same reusable template and visual system.
enum AppRole { karyawan, supir, superAdmin }

extension AppRoleInfo on AppRole {
  String get label => switch (this) {
    AppRole.karyawan => 'Karyawan',
    AppRole.supir => 'Supir',
    AppRole.superAdmin => 'Super Admin',
  };

  String get description => switch (this) {
    AppRole.karyawan => 'Operasional kantor, shift, dan administrasi HR',
    AppRole.supir => 'Armada, manifest perjalanan, dan presensi lapangan',
    AppRole.superAdmin =>
      'Data karyawan, aduan, dan approval lintas perusahaan',
  };

  String get workspace => switch (this) {
    AppRole.karyawan => 'Divisi Operasional · DC-1',
    AppRole.supir => 'Armada & Distribusi · Pool DC-1',
    AppRole.superAdmin => 'Administrasi sistem · semua perusahaan',
  };
}
