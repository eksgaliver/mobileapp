import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../widgets/charts.dart';
import '../widgets/chrome.dart';
import '../widgets/status_picker.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<Student> _results(AppState state) {
    final String query = _query.trim().toLowerCase();
    if (query.isEmpty) return state.visibleStudents;
    return state.students
        .where(
          (Student student) =>
              student.name.toLowerCase().contains(query) ||
              student.nis
                  .replaceAll(' ', '')
                  .contains(query.replaceAll(' ', '')),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<Student> results = _results(state);
    final bool searching = _query.trim().isNotEmpty;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 132),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('DIREKTORI', style: StarsText.overline),
                    SizedBox(height: 7),
                    Text('Data karyawan', style: StarsText.display),
                  ],
                ),
              ),
              StatusBadge(
                label: '${state.students.length} karyawan',
                color: StarsPalette.chromeMid,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _SearchField(
            controller: _controller,
            onChanged: (String value) => setState(() => _query = value),
            onClear: () {
              _controller.clear();
              setState(() => _query = '');
            },
          ),
          const SizedBox(height: 14),
          if (!searching)
            ClassSelector(
              classes: state.classes,
              selected: state.classFilter,
              onChanged: (String value) => state.classFilter = value,
            )
          else
            Row(
              children: <Widget>[
                const Sparkle(size: 9, opacity: 0.6),
                const SizedBox(width: 8),
                Text(
                  '${results.length} hasil untuk "${_query.trim()}"',
                  style: StarsText.label.copyWith(fontSize: 11.5),
                ),
              ],
            ),
          const SizedBox(height: 16),
          if (results.isEmpty)
            _EmptyState(query: _query.trim())
          else
            for (int i = 0; i < results.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: 10),
              _StudentTile(
                student: results[i],
                showClass: searching,
                onTap: () => _openSheet(results[i].id),
              ),
            ],
        ],
      ),
    );
  }

  Future<void> _openSheet(String studentId) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _StudentSheet(studentId: studentId),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: StarsPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Row(
        children: <Widget>[
          const SizedBox(width: 14),
          const Icon(
            Icons.search_rounded,
            size: 18,
            color: StarsPalette.inkFaint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: StarsText.body.copyWith(
                color: StarsPalette.ink,
                fontSize: 13.5,
              ),
              cursorColor: StarsPalette.silver,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Cari nama atau NIS',
                hintStyle: StarsText.body.copyWith(
                  fontSize: 13.5,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (BuildContext context, TextEditingValue value, Widget? _) {
              if (value.text.isEmpty) return const SizedBox(width: 14);
              return IconButton(
                onPressed: onClear,
                splashRadius: 18,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: StarsPalette.inkFaint,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StudentTile extends StatelessWidget {
  const _StudentTile({
    required this.student,
    required this.showClass,
    required this.onTap,
  });

  final Student student;
  final bool showClass;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AttendanceStatus? status = student.status;

    return StarsCard(
      onTap: onTap,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              StudentAvatar(
                initials: student.initials,
                statusColor: status?.color,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      student.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.title.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      showClass
                          ? '${student.className} · ${student.nis}'
                          : 'NIK ${student.nis}',
                      style: StarsText.label.copyWith(
                        fontSize: 11,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (status == null)
                const StatusBadge(
                  label: 'Belum ditandai',
                  color: StarsPalette.inkFaint,
                  dense: true,
                )
              else
                StatusBadge(
                  label: status.label,
                  color: status.color,
                  dense: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: Meter(
                  value: student.rate,
                  color: student.rate >= 0.9
                      ? StarsPalette.silver
                      : student.rate >= 0.8
                      ? StarsPalette.late
                      : StarsPalette.absent,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                percent(student.rate),
                style: StarsText.label.copyWith(
                  fontSize: 11,
                  color: StarsPalette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
      child: Column(
        children: <Widget>[
          const Icon(
            Icons.search_off_rounded,
            size: 26,
            color: StarsPalette.inkFaint,
          ),
          const SizedBox(height: 12),
          Text(
            'Tidak ada karyawan yang cocok',
            style: StarsText.title.copyWith(fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            query.isEmpty
                ? 'Coba kata kunci lain.'
                : 'Tidak ditemukan nama atau NIS "$query".',
            textAlign: TextAlign.center,
            style: StarsText.body.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _StudentSheet extends StatelessWidget {
  const _StudentSheet({required this.studentId});

  final String studentId;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final Student student = state.students.firstWhere(
      (Student item) => item.id == studentId,
    );
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    return Container(
      decoration: const BoxDecoration(
        color: StarsPalette.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.fromBorderSide(
          BorderSide(color: StarsPalette.borderStrong),
        ),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          20 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: StarsPalette.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: <Widget>[
                StudentAvatar(
                  initials: student.initials,
                  size: 54,
                  statusColor: student.status?.color,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        student.name,
                        style: StarsText.headline.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${student.className} · NIS ${student.nis}',
                        style: StarsText.body.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                GhostIconButton(
                  icon: Icons.close_rounded,
                  size: 36,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                ActivityRing(
                  size: 104,
                  stroke: 10,
                  segments: <RingSegment>[
                    if (student.present > 0)
                      RingSegment(
                        value: student.present.toDouble(),
                        color: StarsPalette.present,
                      ),
                    if (student.late > 0)
                      RingSegment(
                        value: student.late.toDouble(),
                        color: StarsPalette.late,
                      ),
                    if (student.permit > 0)
                      RingSegment(
                        value: student.permit.toDouble(),
                        color: StarsPalette.permit,
                      ),
                    if (student.absent > 0)
                      RingSegment(
                        value: student.absent.toDouble(),
                        color: StarsPalette.absent,
                      ),
                  ],
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      ChromeText(
                        percent(student.rate),
                        style: const TextStyle(
                          fontSize: 22,
                          height: 1.05,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${student.sessions} sesi',
                        style: StarsText.label.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    children: <Widget>[
                      _HistoryRow(
                        label: 'Hadir',
                        value: student.present,
                        color: StarsPalette.present,
                      ),
                      const SizedBox(height: 8),
                      _HistoryRow(
                        label: 'Terlambat',
                        value: student.late,
                        color: StarsPalette.late,
                      ),
                      const SizedBox(height: 8),
                      _HistoryRow(
                        label: 'Izin',
                        value: student.permit,
                        color: StarsPalette.permit,
                      ),
                      const SizedBox(height: 8),
                      _HistoryRow(
                        label: 'Alpa',
                        value: student.absent,
                        color: StarsPalette.absent,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'TANDAI UNTUK HARI INI',
                style: StarsText.overline.copyWith(
                  color: StarsPalette.inkMuted,
                ),
              ),
            ),
            const SizedBox(height: 10),
            StatusPicker(
              value: student.status,
              height: 40,
              onChanged: (AttendanceStatus status) =>
                  state.setStatus(student.id, status),
            ),
            const SizedBox(height: 18),
            ChromeButton(
              label: 'Simpan perubahan',
              icon: Icons.check_rounded,
              onPressed: () {
                state.saveSession();
                Navigator.of(context).pop();
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text('Absensi ${student.name} diperbarui.'),
                    ),
                  );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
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
          '$value sesi',
          style: StarsText.label.copyWith(
            fontSize: 11,
            color: StarsPalette.ink,
          ),
        ),
      ],
    );
  }
}
