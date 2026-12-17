import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/coordinator_km.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

const List<String> _months = <String>[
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

String _nowMonth() {
  final DateTime now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}';
}

String _monthLabel(String month) {
  final int year = int.tryParse(month.substring(0, 4)) ?? 0;
  final int index = int.tryParse(month.substring(5, 7)) ?? 1;
  return '${_months[(index - 1).clamp(0, 11).toInt()]} $year';
}

String _shiftMonth(String month, int delta) {
  final int year = int.tryParse(month.substring(0, 4)) ?? DateTime.now().year;
  final int index = int.tryParse(month.substring(5, 7)) ?? 1;
  final DateTime shifted = DateTime(year, index + delta);
  return '${shifted.year}-${shifted.month.toString().padLeft(2, '0')}';
}

String _dateLabel(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  final DateTime? parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  return '${parsed.day} ${_months[parsed.month - 1]} ${parsed.year}';
}

String _timeLabel(String? iso) {
  final DateTime? parsed = iso == null
      ? null
      : DateTime.tryParse(iso)?.toLocal();
  if (parsed == null) return '—';
  final String hour = parsed.hour.toString().padLeft(2, '0');
  final String minute = parsed.minute.toString().padLeft(2, '0');
  return '${parsed.day} ${_months[parsed.month - 1]} $hour:$minute';
}

String _number(num value) {
  final String text = value.round().toString();
  return text.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (Match match) => '${match[1]}.',
  );
}

Color _statusColor(String? status) {
  return switch (status) {
    'KM' => StarsPalette.present,
    'REJECT' || 'INSIDEN' || 'RJ' => StarsPalette.absent,
    'NUP' || 'NUPL' || 'B.M' || 'A.M' || 'PR' => StarsPalette.late,
    'S.T' ||
    'TAS' ||
    'C' ||
    'PART' ||
    'BUBUT' ||
    'HUJAN' => StarsPalette.inkMuted,
    _ => StarsPalette.primary,
  };
}

/// Input koordinator: semua isian matriks harian pada satu bulan (KM, batal,
/// NUP/NUPL, S.T, dan status lain) kecuali P.B dan A.B. Korlap melihat seluruh
/// unitnya; supir melihat barisnya sendiri.
class CoordinatorInputScreen extends StatefulWidget {
  const CoordinatorInputScreen({super.key});

  @override
  State<CoordinatorInputScreen> createState() => _CoordinatorInputScreenState();
}

class _CoordinatorInputScreenState extends State<CoordinatorInputScreen> {
  String _month = _nowMonth();
  CoordinatorKmResult? _result;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final CoordinatorKmResult result = await fetchCoordinatorKmInputs(
        month: _month,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Daftar input koordinator tidak dapat dimuat. Coba lagi.';
      });
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = _shiftMonth(_month, delta);
      _result = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final List<CoordinatorKmInput> rows =
        _result?.rows ?? const <CoordinatorKmInput>[];
    final bool isCoordinator = _result?.isCoordinator ?? false;

    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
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
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('INPUT KOORDINATOR', style: StarsText.overline),
                          SizedBox(height: 6),
                          Text('Data KM supir', style: StarsText.display),
                        ],
                      ),
                    ),
                    if (!_loading && _error == null)
                      StatusBadge(
                        label: '${rows.length} baris',
                        color: rows.isEmpty
                            ? StarsPalette.inkMuted
                            : StarsPalette.primary,
                        dense: true,
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Semua isian koordinator di matriks harian: KM, batal, NUP/NUPL, '
                  'S.T, dan status lain. Status P.B dan A.B tidak ditampilkan.',
                  style: StarsText.body.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    GhostIconButton(
                      icon: Icons.chevron_left_rounded,
                      size: 38,
                      onPressed: () => _changeMonth(-1),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          _monthLabel(_month),
                          style: StarsText.title.copyWith(fontSize: 13),
                        ),
                      ),
                    ),
                    GhostIconButton(
                      icon: Icons.chevron_right_rounded,
                      size: 38,
                      onPressed: () => _changeMonth(1),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (isCoordinator && rows.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Anda koordinator: baris menampilkan semua km supir di unit Anda.',
                      style: StarsText.label.copyWith(
                        fontSize: 10,
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                  ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(_error!, style: StarsText.body),
                        const SizedBox(height: 12),
                        ChromeButton(
                          label: 'Coba lagi',
                          icon: Icons.refresh_rounded,
                          onPressed: _load,
                          height: 44,
                        ),
                      ],
                    ),
                  )
                else if (rows.isEmpty)
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Belum ada isian koordinator pada ${_monthLabel(_month)}.',
                      style: StarsText.body.copyWith(fontSize: 12),
                    ),
                  )
                else ...<Widget>[
                  Text(
                    'DAFTAR ISIAN',
                    style: StarsText.overline.copyWith(fontSize: 9.5),
                  ),
                  const SizedBox(height: 8),
                  for (int index = 0; index < rows.length; index++) ...<Widget>[
                    if (index == 0 ||
                        rows[index].date != rows[index - 1].date) ...<Widget>[
                      if (index > 0) const SizedBox(height: 12),
                      Text(
                        _dateLabel(rows[index].date),
                        style: StarsText.title.copyWith(fontSize: 12.5),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _InputTile(row: rows[index]),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InputTile extends StatelessWidget {
  const _InputTile({required this.row});

  final CoordinatorKmInput row;

  @override
  Widget build(BuildContext context) {
    final Color color = _statusColor(row.status);
    final String? kmText = row.km == null ? null : '${_number(row.km!)} km';
    final String? noteText = row.noteKm == null
        ? null
        : 'catatan ${_number(row.noteKm!)} km';
    final String meta = <String?>[
      row.unitPlate,
      row.driver,
    ].whereType<String>().where((String value) => value.isNotEmpty).join(' · ');
    final String footer = <String?>[
      row.korlap == null ? null : 'Korlap ${row.korlap}',
      row.updatedAt == null ? null : 'diperbarui ${_timeLabel(row.updatedAt)}',
    ].whereType<String>().join(' · ');

    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(label: row.status ?? '—', color: color, dense: true),
              if (row.sjNumber != null) ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'SJ ${row.sjNumber}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.label.copyWith(
                      fontSize: 10,
                      color: StarsPalette.inkMuted,
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              Text(
                kmText ?? noteText ?? '—',
                style: StarsText.title.copyWith(fontSize: 13.5, color: color),
              ),
            ],
          ),
          if (meta.isNotEmpty) ...<Widget>[
            const SizedBox(height: 7),
            Text(meta, style: StarsText.title.copyWith(fontSize: 12)),
          ],
          if (row.info != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              row.info!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: StarsText.body.copyWith(fontSize: 11.5),
            ),
          ],
          if (row.location != null) ...<Widget>[
            const SizedBox(height: 3),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.place_rounded,
                  size: 12,
                  color: StarsPalette.inkMuted,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    row.location!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.label.copyWith(
                      fontSize: 10,
                      color: StarsPalette.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (footer.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              footer,
              style: StarsText.label.copyWith(
                fontSize: 9.5,
                color: StarsPalette.inkFaint,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
