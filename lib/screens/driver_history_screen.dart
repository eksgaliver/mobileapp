import 'package:material_ui/material_ui.dart';

import '../core/connectivity_service.dart';
import '../core/driver_history.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import '../widgets/profile_avatar.dart';

/// Tab Histori supir: catatan KM & trip harian dari matriks operasional.
class DriverHistoryScreen extends StatefulWidget {
  const DriverHistoryScreen({super.key});

  @override
  State<DriverHistoryScreen> createState() => _DriverHistoryScreenState();
}

class _DriverHistoryScreenState extends State<DriverHistoryScreen>
    with ConnectionRecovery<DriverHistoryScreen> {
  DriverHistory? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: riwayat KM/trip dimuat ulang otomatis.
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
      final DriverHistory data = await DriverHistoryService.instance.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = driverHistoryErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final DriverHistory? data = _data;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 132),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: <Widget>[
            const Text('HISTORI SUPIR', style: StarsText.overline),
            const SizedBox(height: 7),
            const Text('Histori KM', style: StarsText.display),
            const SizedBox(height: 6),
            Text(
              'Catatan KM dan trip harian Anda dari matriks operasional. '
              'Sumber angka yang sama dengan rekap korlap dan dashboard web.',
              style: StarsText.body.copyWith(fontSize: 12.5, height: 1.55),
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
              _MonthCard(data: data),
              const SizedBox(height: 20),
              SectionHeader(
                title: 'Rincian harian',
                eyebrow: data.period.isEmpty ? 'Bulan ini' : data.period,
                trailing: Text(
                  '${data.days.length} hari',
                  style: StarsText.label.copyWith(fontSize: 10.5),
                ),
              ),
              if (data.days.isEmpty)
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Belum ada catatan KM bulan ini. Data muncul setelah '
                    'korlap mengisi matriks operasional.',
                    style: StarsText.body.copyWith(fontSize: 12),
                  ),
                )
              else
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 15,
                  ),
                  child: Column(
                    children: <Widget>[
                      for (int i = 0; i < data.days.length; i += 1) ...<Widget>[
                        if (i > 0) const Hairline(),
                        _DayRow(day: data.days[i]),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 22),
              SectionHeader(
                title: 'Respons DO',
                eyebrow: 'Terima · tolak · diabaikan',
                trailing: Text(
                  '${data.doHistory.length} DO',
                  style: StarsText.label.copyWith(fontSize: 10.5),
                ),
              ),
              if (data.doHistory.isEmpty)
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Belum ada DO. Respons terima, tolak, atau abaikan akan '
                    'tercatat di sini.',
                    style: StarsText.body.copyWith(fontSize: 12),
                  ),
                )
              else
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 15,
                  ),
                  child: Column(
                    children: <Widget>[
                      for (
                        int i = 0;
                        i < data.doHistory.length;
                        i += 1
                      ) ...<Widget>[
                        if (i > 0) const Hairline(),
                        _DoResponseRow(item: data.doHistory[i]),
                      ],
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.data});

  final DriverHistory data;

  String get _initials {
    final String name = data.employeeName?.trim() ?? 'Supir';
    final List<String> parts = name
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'SP';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final DriverMonthSummary month = data.month;
    final Color tone = switch (month.tier) {
      'gold' => const Color(0xFF9A6700),
      'silver' => const Color(0xFF51607A),
      _ => const Color(0xFF9A4E1E),
    };
    return StarsCard(
      radius: 22,
      padding: const EdgeInsets.all(18),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE8F1FF), Color(0xFFF7F9FE)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              ProfileAvatar(
                initials: _initials,
                photoKey: data.photo,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      data.employeeName ?? 'Supir',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.title.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.unit?.label ??
                          (data.employeeCode ?? 'Unit belum ditetapkan'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.label.copyWith(
                        fontSize: 10.5,
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: month.tier.toUpperCase(),
                color: tone,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _Metric(
                  label: 'KM BULAN INI',
                  value: formatKmValue(month.km),
                  caption: 'km',
                  color: StarsPalette.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Metric(
                  label: 'TRIP',
                  value: '${month.trips}',
                  caption: 'perjalanan',
                  color: StarsPalette.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: StarsPalette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'ESTIMASI PENDAPATAN KAMU ADALAH',
                  style: StarsText.overline.copyWith(
                    fontSize: 8.5,
                    color: StarsPalette.inkFaint,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatRupiah(month.wage),
                  style: StarsText.display.copyWith(
                    fontSize: 26,
                    color: StarsPalette.present,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Total upah ${month.trips} trip KM bulan ini',
                  style: StarsText.label.copyWith(
                    fontSize: 10,
                    color: StarsPalette.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.caption,
    required this.color,
  });

  final String label;
  final String value;
  final String caption;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: StarsText.overline.copyWith(
              fontSize: 8,
              color: StarsPalette.inkFaint,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Text(
                value,
                style: StarsText.numeric.copyWith(fontSize: 20, color: color),
              ),
              const SizedBox(width: 4),
              Text(
                caption,
                style: StarsText.label.copyWith(
                  fontSize: 9.5,
                  color: StarsPalette.inkMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day});

  final DriverDayStat day;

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

  static const List<String> _weekdays = <String>[
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  String get _label {
    final DateTime? parsed = DateTime.tryParse(day.date);
    if (parsed == null) return day.date;
    return '${_weekdays[parsed.weekday - 1]}, ${parsed.day} '
        '${_months[parsed.month - 1]} ${parsed.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: StarsPalette.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.route_rounded,
              size: 17,
              color: StarsPalette.primary,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.title.copyWith(fontSize: 12.5),
                ),
                const SizedBox(height: 2),
                Text(
                  '${day.trips} trip',
                  style: StarsText.label.copyWith(
                    fontSize: 10,
                    color: StarsPalette.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${formatKmValue(day.km)} km',
            style: StarsText.numeric.copyWith(fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _DoResponseRow extends StatelessWidget {
  const _DoResponseRow({required this.item});

  final DriverDoHistory item;

  String get _statusLabel => switch (item.status) {
    'accepted' => 'Diterima',
    'rejected' => 'Ditolak',
    'expired' => 'Diabaikan',
    _ => 'Menunggu',
  };

  Color get _color => switch (item.status) {
    'accepted' => StarsPalette.present,
    'rejected' => StarsPalette.absent,
    'expired' => StarsPalette.late,
    _ => StarsPalette.primary,
  };

  IconData get _icon => switch (item.status) {
    'accepted' => Icons.check_circle_rounded,
    'rejected' => Icons.cancel_rounded,
    'expired' => Icons.timer_off_rounded,
    _ => Icons.hourglass_top_rounded,
  };

  String get _route {
    final String origin = item.origin?.trim() ?? '';
    final String destination = item.destination?.trim() ?? '';
    if (origin.isNotEmpty || destination.isNotEmpty) {
      return '${origin.isEmpty ? '—' : origin} → '
          '${destination.isEmpty ? '—' : destination}';
    }
    return item.customer?.trim().isNotEmpty == true
        ? item.customer!
        : item.routeCode ?? 'DO';
  }

  String get _detail {
    final List<String> parts = <String>[
      if ((item.customer ?? '').trim().isNotEmpty) item.customer!,
      if ((item.sjNumber ?? '').trim().isNotEmpty) 'SJ ${item.sjNumber}',
      if ((item.plateNumber ?? '').trim().isNotEmpty)
        'Unit ${item.plateNumber}',
      if (item.createdAt != null)
        formatShortDate(item.createdAt!.toLocal())
      else if ((item.matrixDate ?? '').isNotEmpty)
        item.matrixDate!,
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(_icon, size: 17, color: _color),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  _route,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.title.copyWith(fontSize: 12.5),
                ),
                if (_detail.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    _detail,
                    style: StarsText.label.copyWith(
                      fontSize: 9.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              StatusBadge(label: _statusLabel, color: _color, dense: true),
              if (item.wage > 0) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  formatRupiah(item.wage),
                  style: StarsText.label.copyWith(
                    fontSize: 10.5,
                    color: StarsPalette.present,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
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
