import 'package:material_ui/material_ui.dart';

import 'app_identity.dart';
import 'app_role.dart';
import 'auth_service.dart';
import 'formatters.dart';
import 'models.dart';
import 'theme.dart';

/// Single source of truth for the demo dataset and the attendance session in
/// progress. Kept intentionally dependency-free so the app runs offline.
class AppState extends ChangeNotifier {
  AppState() : _students = List<Student>.of(_seedStudents);

  final List<Student> _students;
  final List<ActivityEntry> _activity = List<ActivityEntry>.of(_seedActivity);

  String _classFilter = 'Operasional';
  bool _sessionSaved = false;
  DateTime? _lastSavedAt;
  String? _signedInAs;
  DateTime? _presenceAt;
  String? _presencePhotoPath;

  /// Name used by greetings. Falls back to the product owner before sign-in.
  String get signedInAs => _signedInAs ?? AppIdentity.owner;

  void signIn(
    String identity, {
    AppRole role = AppRole.karyawan,
    String? displayName,
    String accountRole = '',
    bool hasEmployeeLink = true,
  }) {
    final String resolvedName = displayName?.trim() ?? '';
    _signedInAs = resolvedName.isEmpty ? _displayName(identity) : resolvedName;
    _role = role;
    _accountRole = accountRole.trim().toLowerCase();
    _hasEmployeeLink = hasEmployeeLink;
    notifyListeners();
  }

  void signOut() {
    _signedInAs = null;
    _role = AppRole.karyawan;
    _accountRole = '';
    _hasEmployeeLink = true;
    _hasTeamMembers = false;
    _presenceAt = null;
    _presencePhotoPath = null;
    notifyListeners();
  }

  /// Timestamp absensi pribadi hari ini, if the user already checked in.
  DateTime? get todayPresenceAt {
    final DateTime? at = _presenceAt;
    if (at == null) return null;
    final DateTime now = DateTime.now();
    final bool sameDay =
        at.year == now.year && at.month == now.month && at.day == now.day;
    return sameDay ? at : null;
  }

  String? get presencePhotoPath => _presencePhotoPath;

  void recordPresence({required DateTime at, required String photoPath}) {
    _presenceAt = at;
    _presencePhotoPath = photoPath;
    _activity.insert(
      0,
      ActivityEntry(
        title: 'Absensi pribadi tercatat',
        detail: 'Foto selfie dan timestamp ${formatClockWib(at)} WIB tersimpan',
        time: 'Baru saja',
        icon: Icons.camera_alt_rounded,
        tint: StarsPalette.primary,
      ),
    );
    if (_activity.length > 6) _activity.removeLast();
    notifyListeners();
  }

  /// "raihan.rivana@sman1jkt.sch.id" -> "Raihan Rivana".
  static String _displayName(String identity) {
    final String trimmed = identity.trim();
    if (trimmed.isEmpty) return AppIdentity.owner;
    final String local = trimmed.contains('@')
        ? trimmed.split('@').first
        : trimmed;
    final Iterable<String> words = local
        .split(RegExp(r'[._\-\s]+'))
        .where((String word) => word.isNotEmpty);
    if (words.isEmpty) return AppIdentity.owner;
    return words
        .map(
          (String word) =>
              word[0].toUpperCase() + word.substring(1).toLowerCase(),
        )
        .join(' ');
  }

  List<Student> get students => List<Student>.unmodifiable(_students);

  List<String> get classes {
    final List<String> result = <String>[];
    for (final Student student in _students) {
      if (!result.contains(student.className)) result.add(student.className);
    }
    return result;
  }

  String get classFilter => _classFilter;
  set classFilter(String value) {
    if (_classFilter == value) return;
    _classFilter = value;
    notifyListeners();
  }

  List<Student> get visibleStudents => _students
      .where((Student student) => student.className == _classFilter)
      .toList();

  bool get sessionSaved => _sessionSaved;
  DateTime? get lastSavedAt => _lastSavedAt;
  List<ActivityEntry> get activity =>
      List<ActivityEntry>.unmodifiable(_activity);

  AttendanceStats statsFor(Iterable<Student> group) {
    int total = 0;
    int marked = 0;
    int present = 0;
    int late = 0;
    int permit = 0;
    int absent = 0;

    for (final Student student in group) {
      total++;
      switch (student.status) {
        case AttendanceStatus.present:
          marked++;
          present++;
        case AttendanceStatus.late:
          marked++;
          late++;
        case AttendanceStatus.permit:
          marked++;
          permit++;
        case AttendanceStatus.absent:
          marked++;
          absent++;
        case null:
          break;
      }
    }

    return AttendanceStats(
      total: total,
      marked: marked,
      present: present,
      late: late,
      permit: permit,
      absent: absent,
    );
  }

  AttendanceStats get classStats => statsFor(visibleStudents);
  AttendanceStats get schoolStats => statsFor(_students);

  AppRole _role = AppRole.karyawan;

  AppRole get role => _role;

  /// Peran akun backend hasil login (`super_admin`, `admin`, `staff`, ...).
  String _accountRole = '';

  String get accountRole => _accountRole;

  /// Super admin memakai satu akun tetapi boleh masuk ke workspace lain:
  /// karyawan, supir, atau kembali ke administrasi.
  bool get canSwitchWorkspace => _accountRole == 'super_admin';

  /// Akun tertaut ke baris karyawan; super admin murni hanya mendapat
  /// pratinjau saat masuk workspace karyawan/supir.
  bool _hasEmployeeLink = true;

  bool get hasEmployeeLink => _hasEmployeeLink;

  /// Berganti workspace tanpa keluar akun; pilihan disimpan supaya sesi
  /// otomatis berikutnya membuka workspace yang sama.
  Future<void> switchWorkspace(AppRole role) async {
    if (!canSwitchWorkspace || _role == role) return;
    _role = role;
    notifyListeners();
    await AuthTokenStore.instance.setWorkspaceRole(role);
  }

  /// Akun punya anggota (kepala departemen/atasan): halaman Anggota dan tab
  /// geser Karyawan hanya tersedia untuk mereka.
  bool _hasTeamMembers = false;

  bool get hasTeamMembers => _hasTeamMembers;

  void setHasTeamMembers(bool value) {
    if (_hasTeamMembers == value) return;
    _hasTeamMembers = value;
    notifyListeners();
  }

  void setRole(AppRole role) {
    if (_role == role) return;
    _role = role;
    notifyListeners();
  }

  List<Student> get needsAttention =>
      _students.where((Student student) => student.rate < 0.88).toList()
        ..sort((Student a, Student b) => a.rate.compareTo(b.rate));

  void cycleStatus(String studentId) {
    final int index = _students.indexWhere((Student s) => s.id == studentId);
    if (index == -1) return;
    final AttendanceStatus? current = _students[index].status;
    final int nextIndex = current == null
        ? 0
        : (current.index + 1) % AttendanceStatus.values.length;
    setStatus(studentId, AttendanceStatus.values[nextIndex]);
  }

  void setStatus(String studentId, AttendanceStatus status) {
    final int index = _students.indexWhere((Student s) => s.id == studentId);
    if (index == -1) return;
    if (_students[index].status == status) return;
    _students[index] = _students[index].copyWith(status: status);
    _sessionSaved = false;
    notifyListeners();
  }

  void saveSession() {
    _sessionSaved = true;
    _lastSavedAt = DateTime.now();
    _activity.insert(
      0,
      ActivityEntry(
        title: 'Absensi $_classFilter tersimpan',
        detail:
            '${classStats.marked} dari ${classStats.total} karyawan ditandai',
        time: 'Baru saja',
        icon: Icons.check_circle_rounded,
        tint: StarsPalette.present,
      ),
    );
    if (_activity.length > 6) _activity.removeLast();
    notifyListeners();
  }
}

const List<Student> _seedStudents = <Student>[
  // Unit Operasional
  Student(
    id: 'S-001',
    name: 'Aditya Pratama',
    nis: '2410 0112',
    className: 'Operasional',
    present: 21,
    late: 2,
    permit: 1,
    absent: 0,
    status: AttendanceStatus.present,
  ),
  Student(
    id: 'S-002',
    name: 'Nadia Salsabila',
    nis: '2410 0118',
    className: 'Operasional',
    present: 23,
    late: 0,
    permit: 1,
    absent: 0,
    status: AttendanceStatus.present,
  ),
  Student(
    id: 'S-003',
    name: 'Raihan Rivana',
    nis: '2410 0121',
    className: 'Operasional',
    present: 22,
    late: 1,
    permit: 0,
    absent: 1,
    status: AttendanceStatus.late,
  ),
  Student(
    id: 'S-004',
    name: 'Bunga Maharani',
    nis: '2410 0126',
    className: 'Operasional',
    present: 20,
    late: 1,
    permit: 3,
    absent: 0,
  ),
  Student(
    id: 'S-005',
    name: 'Fajar Nugroho',
    nis: '2410 0130',
    className: 'Operasional',
    present: 18,
    late: 3,
    permit: 1,
    absent: 2,
    status: AttendanceStatus.absent,
  ),
  Student(
    id: 'S-006',
    name: 'Kirana Ayu Lestari',
    nis: '2410 0134',
    className: 'Operasional',
    present: 24,
    late: 0,
    permit: 0,
    absent: 0,
    status: AttendanceStatus.present,
  ),
  Student(
    id: 'S-007',
    name: 'Rizky Ramadhan',
    nis: '2410 0139',
    className: 'Operasional',
    present: 19,
    late: 4,
    permit: 0,
    absent: 1,
    status: AttendanceStatus.present,
  ),
  Student(
    id: 'S-008',
    name: 'Zahra Amelia',
    nis: '2410 0143',
    className: 'Operasional',
    present: 22,
    late: 0,
    permit: 2,
    absent: 0,
    status: AttendanceStatus.permit,
  ),
  // Unit Gudang
  Student(
    id: 'S-009',
    name: 'Dimas Prakoso',
    nis: '2410 0207',
    className: 'Gudang',
    present: 20,
    late: 2,
    permit: 1,
    absent: 1,
  ),
  Student(
    id: 'S-010',
    name: 'Intan Permata',
    nis: '2410 0211',
    className: 'Gudang',
    present: 23,
    late: 0,
    permit: 1,
    absent: 0,
  ),
  Student(
    id: 'S-011',
    name: 'Bagas Wicaksono',
    nis: '2410 0215',
    className: 'Gudang',
    present: 17,
    late: 5,
    permit: 1,
    absent: 1,
  ),
  Student(
    id: 'S-012',
    name: 'Larasati Dewi',
    nis: '2410 0219',
    className: 'Gudang',
    present: 24,
    late: 0,
    permit: 0,
    absent: 0,
  ),
  Student(
    id: 'S-013',
    name: 'Farhan Maulana',
    nis: '2410 0224',
    className: 'Gudang',
    present: 21,
    late: 1,
    permit: 2,
    absent: 0,
  ),
  // XI IPS 1
  Student(
    id: 'S-014',
    name: 'Anindya Kirana',
    nis: '2310 0305',
    className: 'Distribusi',
    present: 22,
    late: 1,
    permit: 1,
    absent: 0,
  ),
  Student(
    id: 'S-015',
    name: 'Yoga Pratama',
    nis: '2310 0309',
    className: 'Distribusi',
    present: 18,
    late: 2,
    permit: 2,
    absent: 2,
  ),
  Student(
    id: 'S-016',
    name: 'Siti Nurhaliza',
    nis: '2310 0314',
    className: 'Distribusi',
    present: 23,
    late: 0,
    permit: 0,
    absent: 1,
  ),
  Student(
    id: 'S-017',
    name: 'Aldi Firmansyah',
    nis: '2310 0318',
    className: 'Distribusi',
    present: 19,
    late: 3,
    permit: 1,
    absent: 1,
  ),
  Student(
    id: 'S-018',
    name: 'Maya Anggraini',
    nis: '2310 0322',
    className: 'Distribusi',
    present: 24,
    late: 0,
    permit: 0,
    absent: 0,
  ),
];

final List<ActivityEntry> _seedActivity = <ActivityEntry>[
  const ActivityEntry(
    title: 'Rekap mingguan dibuat',
    detail: 'Operasional · pekan ke-12 bulan ini',
    time: '07.15',
    icon: Icons.insights_rounded,
    tint: StarsPalette.chromeMid,
  ),
  const ActivityEntry(
    title: '3 izin disetujui',
    detail: 'Bunga Maharani, Zahra Amelia, Intan Permata',
    time: 'Kemarin',
    icon: Icons.event_available_rounded,
    tint: StarsPalette.permit,
  ),
  const ActivityEntry(
    title: 'Absensi Gudang tersimpan',
    detail: '13 dari 13 karyawan ditandai',
    time: 'Kemarin',
    icon: Icons.check_circle_rounded,
    tint: StarsPalette.present,
  ),
];
