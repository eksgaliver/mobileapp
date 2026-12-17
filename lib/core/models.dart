import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Daily attendance states used across the product.
enum AttendanceStatus {
  present('Hadir', 'H', Icons.check_rounded, StarsPalette.present),
  late('Terlambat', 'T', Icons.schedule_rounded, StarsPalette.late),
  permit('Izin', 'I', Icons.event_available_rounded, StarsPalette.permit),
  absent('Alpa', 'A', Icons.close_rounded, StarsPalette.absent);

  const AttendanceStatus(this.label, this.shortLabel, this.icon, this.color);

  final String label;
  final String shortLabel;
  final IconData icon;
  final Color color;
}

@immutable
class Student {
  const Student({
    required this.id,
    required this.name,
    required this.nis,
    required this.className,
    required this.present,
    required this.late,
    required this.permit,
    required this.absent,
    this.status,
  });

  final String id;
  final String name;
  final String nis;
  final String className;

  /// Sessions already recorded before today.
  final int present;
  final int late;
  final int permit;
  final int absent;

  /// Today's mark. `null` means the student has not been marked yet.
  final AttendanceStatus? status;

  int get sessions => present + late + permit + absent;
  int get attended => present + late;
  double get rate => sessions == 0 ? 0 : attended / sessions;

  String get initials {
    final List<String> parts = name
        .split(' ')
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts[1].characters.first)
        .toUpperCase();
  }

  Student copyWith({AttendanceStatus? status}) => Student(
    id: id,
    name: name,
    nis: nis,
    className: className,
    present: present,
    late: late,
    permit: permit,
    absent: absent,
    status: status ?? this.status,
  );
}

@immutable
class AttendanceStats {
  const AttendanceStats({
    required this.total,
    required this.marked,
    required this.present,
    required this.late,
    required this.permit,
    required this.absent,
  });

  final int total;
  final int marked;
  final int present;
  final int late;
  final int permit;
  final int absent;

  int get unmarked => total - marked;
  int get attended => present + late;

  /// Share of the class that showed up, over every student expected today.
  double get rate => total == 0 ? 0 : attended / total;

  /// Share of students already marked by the teacher.
  double get coverage => total == 0 ? 0 : marked / total;

  int countOf(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present => present,
    AttendanceStatus.late => late,
    AttendanceStatus.permit => permit,
    AttendanceStatus.absent => absent,
  };
}

@immutable
class ActivityEntry {
  const ActivityEntry({
    required this.title,
    required this.detail,
    required this.time,
    required this.icon,
    required this.tint,
  });

  final String title;
  final String detail;
  final String time;
  final IconData icon;
  final Color tint;
}

/// One point of the weekly attendance trend shown on the report screen.
@immutable
class TrendPoint {
  const TrendPoint(this.label, this.value);

  final String label;

  /// Attendance rate in the 0..1 range.
  final double value;
}
