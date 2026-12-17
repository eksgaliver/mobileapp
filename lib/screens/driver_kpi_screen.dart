import 'package:material_ui/material_ui.dart';

import '../core/connectivity_service.dart';
import '../core/driver_finance.dart';
import '../core/driver_history.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../widgets/charts.dart';
import '../widgets/chrome.dart';
import '../widgets/driver_tier_card.dart';

/// Tab KPI supir: satu-satunya indikator adalah KM (tier perjalanan) beserta
/// track record 6 bulan. Sumbernya status KM di matriks operasional; B.M/A.M
/// tidak pernah dihitung sebagai KM.
class DriverKpiScreen extends StatefulWidget {
  const DriverKpiScreen({super.key});

  @override
  State<DriverKpiScreen> createState() => _DriverKpiScreenState();
}

class _DriverKpiScreenState extends State<DriverKpiScreen>
    with ConnectionRecovery<DriverKpiScreen> {
  DriverHistory? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: KPI KM dimuat ulang otomatis.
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
            const Text('KPI SUPIR', style: StarsText.overline),
            const SizedBox(height: 7),
            const Text('Kinerja KM', style: StarsText.display),
            const SizedBox(height: 6),
            Text(
              'KPI supir dihitung dari KM terverifikasi per bulan. Tier naik '
              'setelah melewati ambang KM berjalan.',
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
              DriverTierCard(
                month: data.month,
                unitPlate: data.unit?.plateNumber,
              ),
              const SizedBox(height: 12),
              _KmRepairCard(kmRepair: data.kmRepair),
              const SizedBox(height: 16),
              _CriteriaCard(month: data.month),
              const SizedBox(height: 20),
              SectionHeader(
                title: 'Track record 6 bulan',
                eyebrow: 'KM per bulan',
                trailing: Text(
                  '${data.months.length} bulan',
                  style: StarsText.label.copyWith(fontSize: 10.5),
                ),
              ),
              if (data.months.isEmpty)
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Belum ada riwayat KM. Data muncul setelah korlap mengisi '
                    'matriks operasional.',
                    style: StarsText.body.copyWith(fontSize: 12),
                  ),
                )
              else
                _MonthlyBars(months: data.months),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 13,
                    color: StarsPalette.inkFaint,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'B.M dan A.M tidak pernah dihitung sebagai KM. Angka di '
                      'sini sama dengan tier pada beranda dan rekap dashboard web.',
                      style: StarsText.label.copyWith(
                        fontSize: 10.5,
                        height: 1.5,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _KmRepairCard extends StatelessWidget {
  const _KmRepairCard({required this.kmRepair});

  final DriverKmRepair? kmRepair;

  @override
  Widget build(BuildContext context) {
    final DriverKmRepair? row = kmRepair;
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.build_circle_rounded,
                size: 16,
                color: StarsPalette.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'KM/perbaikan',
                style: StarsText.title.copyWith(fontSize: 12.5),
              ),
              const Spacer(),
              if (row != null)
                const StatusBadge(
                  label: 'Aktif',
                  color: StarsPalette.present,
                  dense: true,
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Hairline(),
          if (row == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                'Belum ada data KM/perbaikan. Operasional belum mengunggah '
                'Excel untuk Anda.',
                style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
              ),
            )
          else ...<Widget>[
            _FinanceAmountRow(
              label: 'Nominal perbaikan',
              value: formatRupiah(row.repairAmount),
              color: StarsPalette.late,
            ),
            _FinanceAmountRow(
              label: 'KM/Price',
              value: formatRupiah(row.kmPrice),
              color: StarsPalette.primary,
            ),
            Text(
              <String>[
                if ((row.employeeCode ?? '').isNotEmpty)
                  'ID ${row.employeeCode}',
                if (row.updatedAt != null)
                  'diperbarui ${formatShortDate(row.updatedAt!.toLocal())}',
              ].join(' · '),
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

class _FinanceAmountRow extends StatelessWidget {
  const _FinanceAmountRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: StarsText.body.copyWith(
                fontSize: 12,
                color: StarsPalette.inkMuted,
              ),
            ),
          ),
          Text(
            value,
            style: StarsText.title.copyWith(fontSize: 13.5, color: color),
          ),
        ],
      ),
    );
  }
}

class _CriteriaCard extends StatelessWidget {
  const _CriteriaCard({required this.month});

  final DriverMonthSummary month;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'KRITERIA KPI SUPIR',
            style: StarsText.overline.copyWith(fontSize: 9),
          ),
          const SizedBox(height: 8),
          _Row(
            icon: Icons.speed_rounded,
            title: 'KM terverifikasi',
            detail: '${formatKmValue(month.km)} km bulan ini',
            color: StarsPalette.primary,
          ),
          _Row(
            icon: Icons.route_rounded,
            title: 'Trip',
            detail: '${month.trips} perjalanan tercatat',
            color: StarsPalette.secondary,
          ),
          _Row(
            icon: Icons.military_tech_rounded,
            title: 'Tier saat ini',
            detail: month.tier.toUpperCase(),
            color: StarsPalette.late,
          ),
          _Row(
            icon: Icons.flag_rounded,
            title: 'Ambang tier',
            detail:
                'Silver ${formatKmValue(month.silverKm)} km · Gold '
                '${formatKmValue(month.goldKm)} km',
            color: StarsPalette.present,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: StarsText.title.copyWith(fontSize: 12.5)),
                const SizedBox(height: 2),
                Text(
                  detail,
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

class _MonthlyBars extends StatelessWidget {
  const _MonthlyBars({required this.months});

  final List<DriverMonthStat> months;

  static const List<String> _monthNames = <String>[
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

  String _label(String period) {
    final List<String> parts = period.split('-');
    if (parts.length != 2) return period;
    final int month = int.tryParse(parts[1]) ?? 0;
    if (month < 1 || month > 12) return period;
    return '${_monthNames[month - 1]} ${parts[0]}';
  }

  @override
  Widget build(BuildContext context) {
    final double maxKm = months.fold<double>(
      0,
      (double max, DriverMonthStat row) => row.km > max ? row.km : max,
    );
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(15, 8, 15, 8),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < months.length; i += 1) ...<Widget>[
            if (i > 0) const Hairline(),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      SizedBox(
                        width: 74,
                        child: Text(
                          _label(months[i].period),
                          style: StarsText.title.copyWith(fontSize: 12),
                        ),
                      ),
                      Expanded(
                        child: Meter(
                          value: maxKm <= 0 ? 0 : months[i].km / maxKm,
                          height: 5,
                          color: StarsPalette.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 82,
                        child: Text(
                          '${formatKmValue(months[i].km)} km',
                          textAlign: TextAlign.right,
                          style: StarsText.label.copyWith(
                            fontSize: 10.5,
                            color: StarsPalette.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.only(left: 74),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${months[i].trips} trip',
                        style: StarsText.label.copyWith(
                          fontSize: 9.5,
                          color: StarsPalette.inkFaint,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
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
