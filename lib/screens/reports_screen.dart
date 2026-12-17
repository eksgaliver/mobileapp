import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/charts.dart';
import '../widgets/chrome.dart';
import '../widgets/status_picker.dart';
import 'attendance_history_screen.dart';

const Map<String, List<TrendPoint>> _trends = <String, List<TrendPoint>>{
  'Minggu ini': <TrendPoint>[
    TrendPoint('Sen', 0.94),
    TrendPoint('Sel', 0.90),
    TrendPoint('Rab', 0.97),
    TrendPoint('Kam', 0.89),
    TrendPoint('Jum', 0.93),
  ],
  'Bulan ini': <TrendPoint>[
    TrendPoint('W1', 0.91),
    TrendPoint('W2', 0.95),
    TrendPoint('W3', 0.88),
    TrendPoint('W4', 0.96),
  ],
  'Semester': <TrendPoint>[
    TrendPoint('Jul', 0.92),
    TrendPoint('Agu', 0.95),
    TrendPoint('Sep', 0.90),
    TrendPoint('Okt', 0.93),
    TrendPoint('Nov', 0.96),
  ],
};

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _period = 'Minggu ini';

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AttendanceStats stats = state.schoolStats;
    final List<Student> attention = state.needsAttention;
    final int totalSessions = state.students.fold<int>(
      0,
      (int sum, Student student) => sum + student.sessions,
    );

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 132),
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: <Widget>[
          const Text('KPI & ANALISIS', style: StarsText.overline),
          const SizedBox(height: 7),
          const Text('Kinerja', style: StarsText.display),
          const SizedBox(height: 6),
          Text(
            'Ringkasan kehadiran dan indikator kinerja operasional terbaru.',
            style: StarsText.body.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          StarsCard(
            radius: 16,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AttendanceHistoryScreen(),
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F1FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.history_rounded,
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
                        'Riwayat presensi',
                        style: StarsText.title.copyWith(fontSize: 12.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Lihat log kehadiran dan ajukan koreksi',
                        style: StarsText.label.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 17,
                  color: StarsPalette.inkFaint,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          ClassSelector(
            classes: _trends.keys.toList(),
            selected: _period,
            onChanged: (String value) => setState(() => _period = value),
          ),
          const SizedBox(height: 16),
          _SummaryRow(stats: stats, totalSessions: totalSessions),
          const SizedBox(height: 16),
          _CompositionCard(stats: stats),
          const SizedBox(height: 16),
          StarsCard(
            radius: 20,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      'TREN KEHADIRAN',
                      style: StarsText.overline.copyWith(
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                    const Spacer(),
                    StatusBadge(
                      label: _period,
                      color: StarsPalette.chromeMid,
                      dense: true,
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TrendBars(points: _trends[_period]!),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SectionHeader(
            eyebrow: 'Perbandingan',
            title: 'Kehadiran per unit',
            trailing: Text(
              '${state.classes.length} unit',
              style: StarsText.label.copyWith(fontSize: 10.5),
            ),
          ),
          _ClassBreakdown(state: state),
          const SizedBox(height: 24),
          SectionHeader(
            eyebrow: 'Intervensi',
            title: 'Perlu perhatian',
            trailing: const StatusBadge(
              label: '< 88%',
              color: StarsPalette.late,
              dense: true,
            ),
          ),
          if (attention.isEmpty)
            StarsCard(
              radius: 18,
              padding: const EdgeInsets.all(18),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.verified_rounded,
                    size: 18,
                    color: StarsPalette.present,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Semua karyawan berada di atas ambang kehadiran.',
                      style: StarsText.body.copyWith(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            )
          else
            StarsCard(
              radius: 18,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
              child: Column(
                children: <Widget>[
                  for (
                    int i = 0;
                    i < attention.length && i < 4;
                    i++
                  ) ...<Widget>[
                    if (i > 0) const Hairline(),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: <Widget>[
                          StudentAvatar(
                            initials: attention[i].initials,
                            size: 34,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  attention[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: StarsText.title.copyWith(fontSize: 13),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${attention[i].className} · ${attention[i].attended}/${attention[i].sessions} sesi',
                                  style: StarsText.label.copyWith(
                                    fontSize: 10.5,
                                    color: StarsPalette.inkFaint,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            percent(attention[i].rate),
                            style: StarsText.title.copyWith(
                              fontSize: 13,
                              color: StarsPalette.late,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.stats, required this.totalSessions});

  final AttendanceStats stats;
  final int totalSessions;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _SummaryMetric(
              label: 'RATA-RATA',
              value: percent(stats.rate),
              caption: 'hadir',
            ),
          ),
          const _MetricDivider(),
          Expanded(
            child: _SummaryMetric(
              label: 'SESI',
              value: '$totalSessions',
              caption: 'tercatat',
            ),
          ),
          const _MetricDivider(),
          Expanded(
            child: _SummaryMetric(
              label: 'ALPA',
              value: '${stats.absent}',
              caption: 'hari ini',
              tint: stats.absent > 0 ? StarsPalette.absent : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.caption,
    this.tint,
  });

  final String label;
  final String value;
  final String caption;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          label,
          style: StarsText.overline.copyWith(fontSize: 8.5, letterSpacing: 1.4),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: StarsText.numeric.copyWith(fontSize: 22, color: tint),
        ),
        const SizedBox(height: 3),
        Text(caption, style: StarsText.label.copyWith(fontSize: 10)),
      ],
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 34, color: StarsPalette.border);
  }
}

class _CompositionCard extends StatelessWidget {
  const _CompositionCard({required this.stats});

  final AttendanceStats stats;

  @override
  Widget build(BuildContext context) {
    final List<RingSegment> segments = <RingSegment>[
      if (stats.present > 0)
        RingSegment(
          value: stats.present.toDouble(),
          color: StarsPalette.present,
        ),
      if (stats.late > 0)
        RingSegment(value: stats.late.toDouble(), color: StarsPalette.late),
      if (stats.permit > 0)
        RingSegment(value: stats.permit.toDouble(), color: StarsPalette.permit),
      if (stats.absent > 0)
        RingSegment(value: stats.absent.toDouble(), color: StarsPalette.absent),
      if (stats.unmarked > 0)
        RingSegment(
          value: stats.unmarked.toDouble(),
          color: StarsPalette.border,
        ),
    ];

    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.all(18),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE8F1FF), Color(0xFFF7F9FE)],
      ),
      child: Row(
        children: <Widget>[
          ActivityRing(
            segments: segments,
            size: 116,
            stroke: 11,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ChromeText(
                  '${stats.total}',
                  style: const TextStyle(
                    fontSize: 24,
                    height: 1,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text('karyawan', style: StarsText.label.copyWith(fontSize: 10)),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: <Widget>[
                _CompositionRow(
                  label: 'Hadir',
                  value: stats.present,
                  color: StarsPalette.present,
                ),
                const SizedBox(height: 9),
                _CompositionRow(
                  label: 'Terlambat',
                  value: stats.late,
                  color: StarsPalette.late,
                ),
                const SizedBox(height: 9),
                _CompositionRow(
                  label: 'Izin',
                  value: stats.permit,
                  color: StarsPalette.permit,
                ),
                const SizedBox(height: 9),
                _CompositionRow(
                  label: 'Alpa',
                  value: stats.absent,
                  color: StarsPalette.absent,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompositionRow extends StatelessWidget {
  const _CompositionRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(label, style: StarsText.label.copyWith(fontSize: 12)),
        ),
        Text(
          value.toString().padLeft(2, '0'),
          style: StarsText.title.copyWith(
            fontSize: 13,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ClassBreakdown extends StatelessWidget {
  const _ClassBreakdown({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < state.classes.length; i++) ...<Widget>[
            if (i > 0) const Hairline(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: _ClassRow(
                className: state.classes[i],
                stats: state.statsFor(
                  state.students.where(
                    (Student s) => s.className == state.classes[i],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow({required this.className, required this.stats});

  final String className;
  final AttendanceStats stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        SizedBox(
          width: 78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(className, style: StarsText.title.copyWith(fontSize: 12.5)),
              const SizedBox(height: 2),
              Text(
                '${stats.total} karyawan',
                style: StarsText.label.copyWith(
                  fontSize: 10,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
        ),
        Expanded(child: Meter(value: stats.rate, height: 5)),
        const SizedBox(width: 12),
        SizedBox(
          width: 38,
          child: Text(
            percent(stats.rate),
            textAlign: TextAlign.right,
            style: StarsText.label.copyWith(
              fontSize: 11.5,
              color: StarsPalette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
