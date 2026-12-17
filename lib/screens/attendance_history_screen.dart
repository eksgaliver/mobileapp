import 'package:material_ui/material_ui.dart';

import '../core/attendance_service.dart';
import '../core/connectivity_service.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

enum _HistoryFilter { all, present, late, leave, absent }

/// Riwayat presensi pribadi dari `GET /attendance/history` — sumber yang sama
/// dengan matriks presensi di dashboard web, tanpa data contoh.
class AttendanceHistoryScreen extends StatefulWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen>
    with ConnectionRecovery<AttendanceHistoryScreen> {
  late DateTime _period = DateTime(DateTime.now().year, DateTime.now().month);
  AttendanceHistory? _data;
  bool _loading = true;
  String? _error;
  _HistoryFilter _filter = _HistoryFilter.all;

  static const List<String> _months = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _weekdays = <String>[
    'Minggu',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _periodKey =>
      '${_period.year}-${_period.month.toString().padLeft(2, '0')}';

  bool get _isCurrentMonth {
    final DateTime now = DateTime.now();
    return _period.year == now.year && _period.month == now.month;
  }

  /// Sinyal pulih: riwayat presensi dimuat ulang otomatis.
  @override
  void onConnectionRestored() {
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final AttendanceHistory data = await AttendanceService.instance
          .loadHistory(_periodKey);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = attendanceErrorMessage(error);
      });
    }
  }

  void _shiftMonth(int delta) {
    final DateTime next = DateTime(_period.year, _period.month + delta);
    final DateTime now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month))) return;
    setState(() {
      _period = DateTime(next.year, next.month);
      _data = null;
    });
    _load();
  }

  /// Label aturan rekap — cermin `ATTENDANCE_LEGEND` di web.
  static String statusLabel(String? code) => switch (code) {
    'H' => 'Hadir',
    'H/LCI' => 'Terlambat',
    'H/NCO' => 'Tanpa clock-out',
    'H/NCI' => 'Tanpa clock-in',
    'A' => 'Alpa',
    'CUTI' => 'Cuti',
    'CDT' => 'Cuti tidak ditanggung',
    'SAKIT' => 'Sakit',
    'L' => 'Libur',
    'OFF' => 'OFF',
    'WFH' => 'WFH',
    'DINAS' => 'Dinas luar',
    _ => 'Tercatat',
  };

  static Color statusColor(String? code) => switch (code) {
    'H' => StarsPalette.present,
    'H/LCI' => StarsPalette.late,
    'H/NCO' || 'H/NCI' => StarsPalette.primary,
    'A' => StarsPalette.absent,
    'CUTI' || 'CDT' || 'SAKIT' => StarsPalette.secondary,
    'WFH' || 'DINAS' => StarsPalette.primary,
    'L' || 'OFF' => StarsPalette.inkMuted,
    _ => StarsPalette.inkMuted,
  };

  static _HistoryFilter? groupOf(String? code) => switch (code) {
    'H' => _HistoryFilter.present,
    'H/LCI' => _HistoryFilter.late,
    'CUTI' || 'CDT' || 'SAKIT' || 'WFH' || 'DINAS' => _HistoryFilter.leave,
    'A' => _HistoryFilter.absent,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final AttendanceHistory? data = _data;
    final List<AttendanceHistoryDay> recorded =
        data?.recordedDays ?? const <AttendanceHistoryDay>[];
    final List<AttendanceHistoryDay> visible = recorded.where((
      AttendanceHistoryDay day,
    ) {
      if (_filter == _HistoryFilter.all) return true;
      return groupOf(day.status) == _filter;
    }).toList();

    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    GhostIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('PRESENSI', style: StarsText.overline),
                          SizedBox(height: 6),
                          Text('Riwayat Presensi', style: StarsText.display),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Rekap personal Anda. Data ini sama dengan matriks presensi '
                  'yang dilihat HRD di dashboard web.',
                  style: StarsText.body.copyWith(fontSize: 12.5, height: 1.55),
                ),
                const SizedBox(height: 14),
                _MonthPicker(
                  label: '${_months[_period.month - 1]} ${_period.year}',
                  onPrevious: () => _shiftMonth(-1),
                  onNext: _isCurrentMonth ? null : () => _shiftMonth(1),
                ),
                const SizedBox(height: 16),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  _ErrorCard(message: _error!, onRetry: _load)
                else if (data != null) ...<Widget>[
                  _SummaryCard(history: data),
                  const SizedBox(height: 14),
                  _FilterRow(
                    selected: _filter,
                    counts: <_HistoryFilter, int>{
                      _HistoryFilter.all: recorded.length,
                      _HistoryFilter.present: recorded
                          .where(
                            (AttendanceHistoryDay day) =>
                                groupOf(day.status) == _HistoryFilter.present,
                          )
                          .length,
                      _HistoryFilter.late: recorded
                          .where(
                            (AttendanceHistoryDay day) =>
                                groupOf(day.status) == _HistoryFilter.late,
                          )
                          .length,
                      _HistoryFilter.leave: recorded
                          .where(
                            (AttendanceHistoryDay day) =>
                                groupOf(day.status) == _HistoryFilter.leave,
                          )
                          .length,
                      _HistoryFilter.absent: recorded
                          .where(
                            (AttendanceHistoryDay day) =>
                                groupOf(day.status) == _HistoryFilter.absent,
                          )
                          .length,
                    },
                    onChanged: (_HistoryFilter value) =>
                        setState(() => _filter = value),
                  ),
                  const SizedBox(height: 18),
                  SectionHeader(
                    title: 'Rekaman bulan ini',
                    eyebrow: '${data.startDate} – ${data.endDate}',
                    trailing: Text(
                      '${visible.length} hari',
                      style: StarsText.label.copyWith(fontSize: 10.5),
                    ),
                  ),
                  if (visible.isEmpty)
                    StarsCard(
                      radius: 18,
                      padding: const EdgeInsets.symmetric(
                        vertical: 26,
                        horizontal: 16,
                      ),
                      child: Column(
                        children: <Widget>[
                          const Icon(
                            Icons.event_busy_rounded,
                            size: 28,
                            color: StarsPalette.inkFaint,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Belum ada rekaman pada periode ini.',
                            style: StarsText.title.copyWith(fontSize: 13),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Rekaman muncul setelah clock-in atau tombol rekap '
                            'diisi HRD.',
                            textAlign: TextAlign.center,
                            style: StarsText.label.copyWith(
                              fontSize: 10.5,
                              color: StarsPalette.inkFaint,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final AttendanceHistoryDay day in visible)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _DayCard(day: day, weekdays: _weekdays),
                      ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthPicker extends StatelessWidget {
  const _MonthPicker({
    required this.label,
    required this.onPrevious,
    required this.onNext,
  });

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: StarsPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Row(
        children: <Widget>[
          GhostIconButton(
            icon: Icons.chevron_left_rounded,
            size: 34,
            onPressed: onPrevious,
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: StarsText.title.copyWith(fontSize: 13),
            ),
          ),
          GhostIconButton(
            icon: Icons.chevron_right_rounded,
            size: 34,
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.history});

  final AttendanceHistory history;

  @override
  Widget build(BuildContext context) {
    final int hadir = history.count(<String>['H', 'H/LCI', 'H/NCO', 'H/NCI']);
    final int terlambat = history.count(<String>['H/LCI']);
    final int cuti = history.count(<String>[
      'CUTI',
      'CDT',
      'SAKIT',
      'WFH',
      'DINAS',
    ]);
    final int alpa = history.count(<String>['A']);
    final int libur = history.count(<String>['L', 'OFF']);

    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F1FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  size: 18,
                  color: StarsPalette.primary,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'REKAP ${history.period}',
                      style: StarsText.overline.copyWith(fontSize: 8.5),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      history.employeeCode == null
                          ? 'Rekap personal'
                          : '${history.employeeCode} · '
                                '${history.employeeName ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.title.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: <Widget>[
              _SummaryCell(
                value: '$hadir',
                label: 'Hadir',
                color: StarsPalette.primary,
              ),
              _SummaryCell(
                value: '$terlambat',
                label: 'Terlambat',
                color: StarsPalette.late,
              ),
              _SummaryCell(
                value: '$cuti',
                label: 'Cuti/Izin',
                color: StarsPalette.secondary,
              ),
              _SummaryCell(
                value: '$alpa',
                label: 'Alpa',
                color: StarsPalette.absent,
              ),
            ],
          ),
          const SizedBox(height: 11),
          const Hairline(),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              const Icon(
                Icons.weekend_rounded,
                size: 13,
                color: StarsPalette.inkFaint,
              ),
              const SizedBox(width: 6),
              Text(
                '$libur hari libur (L/OFF)',
                style: StarsText.label.copyWith(fontSize: 10.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          children: <Widget>[
            Text(
              value,
              style: StarsText.numeric.copyWith(fontSize: 21, color: color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StarsText.label.copyWith(
                fontSize: 9.5,
                color: StarsPalette.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.selected,
    required this.counts,
    required this.onChanged,
  });

  final _HistoryFilter selected;
  final Map<_HistoryFilter, int> counts;
  final ValueChanged<_HistoryFilter> onChanged;

  static const List<(_HistoryFilter, String)> _items =
      <(_HistoryFilter, String)>[
        (_HistoryFilter.all, 'Semua'),
        (_HistoryFilter.present, 'Hadir'),
        (_HistoryFilter.late, 'Terlambat'),
        (_HistoryFilter.leave, 'Cuti/Izin'),
        (_HistoryFilter.absent, 'Alpa'),
      ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (final (_HistoryFilter, String) item in _items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => onChanged(item.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected == item.$1
                        ? StarsPalette.primary
                        : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected == item.$1
                          ? StarsPalette.primary
                          : StarsPalette.border,
                    ),
                  ),
                  child: Text(
                    '${item.$2} ${counts[item.$1] ?? 0}',
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: selected == item.$1
                          ? Colors.white
                          : StarsPalette.inkMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.weekdays});

  final AttendanceHistoryDay day;
  final List<String> weekdays;

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  String get _dateLabel {
    final DateTime? parsed = DateTime.tryParse(day.date);
    final String weekday = day.weekday >= 0 && day.weekday < weekdays.length
        ? weekdays[day.weekday]
        : '';
    final String date = parsed == null
        ? day.date
        : '${parsed.day} ${_months[parsed.month - 1]} ${parsed.year}';
    return weekday.isEmpty ? date : '$weekday, $date';
  }

  String _time(DateTime? value) => value == null ? '—' : formatClockWib(value);

  @override
  Widget build(BuildContext context) {
    final Color tone = _AttendanceHistoryScreenState.statusColor(day.status);
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _dateLabel,
                  style: StarsText.title.copyWith(fontSize: 13.5),
                ),
              ),
              StatusBadge(
                label: _AttendanceHistoryScreenState.statusLabel(day.status),
                color: tone,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
            decoration: BoxDecoration(
              color: StarsPalette.surfaceSunken,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _ClockCell(
                    label: 'MASUK',
                    value: _time(day.clockInAt),
                  ),
                ),
                Container(width: 1, height: 34, color: StarsPalette.border),
                Expanded(
                  child: _ClockCell(
                    label: 'PULANG',
                    value: _time(day.clockOutAt),
                  ),
                ),
                Container(width: 1, height: 34, color: StarsPalette.border),
                Expanded(
                  child: _ClockCell(
                    label: 'TERLAMBAT',
                    value: day.lateMinutes > 0 ? '${day.lateMinutes} mnt' : '—',
                    color: day.lateMinutes > 0
                        ? StarsPalette.late
                        : StarsPalette.ink,
                  ),
                ),
              ],
            ),
          ),
          if (day.status == 'H/NCO' || day.status == 'H/NCI') ...<Widget>[
            const SizedBox(height: 8),
            Text(
              day.status == 'H/NCO'
                  ? 'Clock-out belum tercatat. Ajukan koreksi presensi bila perlu.'
                  : 'Clock-in belum tercatat. Ajukan koreksi presensi bila perlu.',
              style: StarsText.label.copyWith(
                fontSize: 10,
                color: StarsPalette.late,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClockCell extends StatelessWidget {
  const _ClockCell({
    required this.label,
    required this.value,
    this.color = StarsPalette.ink,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          label,
          style: StarsText.overline.copyWith(fontSize: 7.5, letterSpacing: 1),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: StarsText.numeric.copyWith(fontSize: 15, color: color),
        ),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: StarsPalette.absent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: StarsText.body.copyWith(fontSize: 11.5),
            ),
          ),
          TextButton(
            onPressed: () => onRetry(),
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
