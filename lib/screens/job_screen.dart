import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/connectivity_service.dart';
import '../core/finance_job.dart';
import '../core/job_overview.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import 'coordinator_input_screen.dart';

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
  final DateTime? parsed = iso == null ? null : DateTime.tryParse(iso);
  if (parsed == null) return '—';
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

/// Job desk adaptif: Finance Operasional (UJ), koordinator lapangan (unit),
/// Relation (DO), dan halaman kosong untuk divisi lain.
class JobScreen extends StatefulWidget {
  const JobScreen({super.key});

  @override
  State<JobScreen> createState() => _JobScreenState();
}

class _JobScreenState extends State<JobScreen>
    with ConnectionRecovery<JobScreen> {
  String _month = _nowMonth();
  JobOverview? _overview;
  bool _loading = true;
  String? _error;
  String? _busy;

  JobKind get _kind => _overview?.kind ?? JobKind.empty;
  List<FinanceJob> get _financeJobs =>
      _overview?.financeJobs ?? const <FinanceJob>[];
  List<RelationJob> get _relationJobs =>
      _overview?.relationJobs ?? const <RelationJob>[];
  List<CoordinatorJobUnit> get _coordinatorUnits =>
      _overview?.coordinatorUnits ?? const <CoordinatorJobUnit>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: job dimuat ulang otomatis.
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
      final JobOverview overview = await fetchJobOverview(month: _month);
      if (!mounted) return;
      setState(() {
        _overview = overview;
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
        _error = 'Job desk tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  Future<void> _verify(FinanceJob job, bool paid) async {
    if (_busy != null) return;
    setState(() => _busy = job.id);
    try {
      await verifyFinanceUj(jobId: job.id, paid: paid);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            paid
                ? 'UJ ditandai sudah masuk bank.'
                : 'Tanda sudah masuk bank dibatalkan.',
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan verifikasi: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = _shiftMonth(_month, delta);
    });
    _load();
  }

  String get _title => switch (_kind) {
    JobKind.finance => 'Finance & UJ',
    JobKind.coordinator => 'Koordinator lapangan',
    JobKind.relation => 'Relation',
    JobKind.empty => 'Job desk',
  };

  String get _description => switch (_kind) {
    JobKind.finance =>
      'KM, nama supir, nopol, UJ, dan SJ hasil input koordinator. '
          'Tandai UJ yang sudah ditransfer ke bank.',
    JobKind.coordinator =>
      'Unit yang Anda pegang, supir, serta status input matriks terbaru. '
          'Buka input koordinator untuk mencatat realisasi harian.',
    JobKind.relation =>
      'Daftar DO dan permintaan pada bulan ini beserta customer, rute, '
          'jumlah unit, dan statusnya.',
    JobKind.empty => 'Job desk untuk divisi atau jabatan ini belum dipetakan.',
  };

  Widget? _statusBadge() {
    if (_loading || _error != null) return null;
    return switch (_kind) {
      JobKind.finance => StatusBadge(
        label:
            '${_financeJobs.where((FinanceJob job) => !job.paid).length} belum',
        color: _financeJobs.any((FinanceJob job) => !job.paid)
            ? StarsPalette.late
            : StarsPalette.present,
        dense: true,
      ),
      JobKind.coordinator => StatusBadge(
        label: '${_coordinatorUnits.length} unit',
        color: StarsPalette.primary,
        dense: true,
      ),
      JobKind.relation => StatusBadge(
        label:
            '${_relationJobs.where((RelationJob job) => job.status == 'pending').length} menunggu',
        color: StarsPalette.primary,
        dense: true,
      ),
      JobKind.empty => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final Widget? badge = _statusBadge();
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text('JOB DESK', style: StarsText.overline),
                      const SizedBox(height: 7),
                      Text(
                        _title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StarsText.display,
                      ),
                    ],
                  ),
                ),
                ?badge,
              ],
            ),
            const SizedBox(height: 6),
            Text(_description, style: StarsText.body.copyWith(fontSize: 12.5)),
            if (_error == null && _kind != JobKind.empty) ...<Widget>[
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
            ] else
              const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              _ErrorCard(message: _error!, onRetry: _load)
            else if (_kind == JobKind.finance)
              ..._financeContent()
            else if (_kind == JobKind.coordinator)
              ..._coordinatorContent()
            else if (_kind == JobKind.relation)
              ..._relationContent()
            else
              ..._emptyContent(),
          ],
        ),
      ),
    );
  }

  List<Widget> _financeContent() {
    final List<FinanceJob> unpaid = _financeJobs
        .where((FinanceJob job) => !job.paid)
        .toList(growable: false);
    final List<FinanceJob> paid = _financeJobs
        .where((FinanceJob job) => job.paid)
        .toList(growable: false);
    final double unpaidUj = unpaid.fold<double>(
      0,
      (double sum, FinanceJob job) => sum + (job.uj ?? 0),
    );

    if (_financeJobs.isEmpty) {
      return <Widget>[
        _EmptyCard(
          icon: Icons.account_balance_rounded,
          title: 'Belum ada UJ/SJ',
          message:
              'Belum ada UJ/SJ dari input koordinator pada ${_monthLabel(_month)}.',
        ),
      ];
    }
    return <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: _SummaryCard(
              label: 'belum ke bank',
              value: '${unpaid.length}',
              detail: 'Rp ${_number(unpaidUj)}',
              color: StarsPalette.late,
              icon: Icons.account_balance_rounded,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _SummaryCard(
              label: 'sudah ke bank',
              value: '${paid.length}',
              detail:
                  'Rp ${_number(paid.fold<double>(0, (double sum, FinanceJob job) => sum + (job.uj ?? 0)))}',
              color: StarsPalette.present,
              icon: Icons.verified_rounded,
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      for (final FinanceJob job in _financeJobs)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _FinanceJobTile(
            job: job,
            busy: _busy == job.id,
            onVerify: _verify,
          ),
        ),
    ];
  }

  List<Widget> _relationContent() {
    if (_relationJobs.isEmpty) {
      return <Widget>[
        _EmptyCard(
          icon: Icons.description_outlined,
          title: 'Belum ada DO',
          message:
              'Belum ada permintaan/DO Relation pada ${_monthLabel(_month)}.',
        ),
      ];
    }
    final int pending = _relationJobs
        .where((RelationJob job) => job.status == 'pending')
        .length;
    final int units = _relationJobs.fold<int>(
      0,
      (int sum, RelationJob job) => sum + job.units,
    );
    return <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: _SummaryCard(
              label: 'total DO',
              value: '${_relationJobs.length}',
              detail: 'bulan ini',
              color: StarsPalette.primary,
              icon: Icons.description_rounded,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _SummaryCard(
              label: 'menunggu',
              value: '$pending',
              detail: '$units unit diminta',
              color: StarsPalette.late,
              icon: Icons.hourglass_bottom_rounded,
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      for (final RelationJob job in _relationJobs)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _RelationJobTile(job: job),
        ),
    ];
  }

  List<Widget> _coordinatorContent() {
    final CoordinatorJobSummary summary =
        _overview?.coordinatorSummary ?? const CoordinatorJobSummary.empty();
    final bool currentMonth = _month == _nowMonth();
    final int inputMonth = _coordinatorUnits
        .where((CoordinatorJobUnit unit) => unit.latestDate != null)
        .length;
    return <Widget>[
      Row(
        children: <Widget>[
          Expanded(
            child: _SummaryCard(
              label: 'unit saya',
              value: '${summary.units}',
              detail: '${summary.withDriver} bersupir',
              color: StarsPalette.primary,
              icon: Icons.local_shipping_rounded,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _SummaryCard(
              label: currentMonth ? 'input hari ini' : 'unit terinput',
              value: currentMonth ? '${summary.inputToday}' : '$inputMonth',
              detail: currentMonth
                  ? '${summary.tripsToday} trip KM'
                  : '$inputMonth unit punya data',
              color: (currentMonth ? summary.inputToday : inputMonth) > 0
                  ? StarsPalette.present
                  : StarsPalette.late,
              icon: Icons.edit_note_rounded,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      ChromeButton(
        label: 'Buka input koordinator',
        icon: Icons.list_alt_rounded,
        height: 44,
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const CoordinatorInputScreen(),
          ),
        ),
      ),
      const SizedBox(height: 18),
      if (_coordinatorUnits.isEmpty)
        _EmptyCard(
          icon: Icons.local_shipping_outlined,
          title: 'Belum ada unit',
          message:
              'Belum ada unit yang ditugaskan ke Anda. Hubungi admin operasional '
              'untuk memetakan unit ke akun koordinator ini.',
        )
      else
        for (final CoordinatorJobUnit unit in _coordinatorUnits)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CoordinatorUnitTile(unit: unit),
          ),
    ];
  }

  List<Widget> _emptyContent() {
    final String scope = <String?>[
      _overview?.department,
      _overview?.position,
    ].whereType<String>().where((String value) => value.isNotEmpty).join(' · ');
    return <Widget>[
      _EmptyCard(
        icon: Icons.work_outline_rounded,
        title: 'Belum ada job desk',
        message: scope.isEmpty
            ? 'Halaman Job untuk akun ini belum memiliki tugas. '
                  'Job desk akan tampil setelah divisi/jabatan dipetakan.'
            : 'Tidak ada job desk yang dipetakan untuk $scope. '
                  'Halaman ini sengaja kosong sampai admin menambahkan tugas '
                  'untuk divisi/jabatan tersebut.',
      ),
    ];
  }
}

class _FinanceJobTile extends StatelessWidget {
  const _FinanceJobTile({
    required this.job,
    required this.busy,
    required this.onVerify,
  });

  final FinanceJob job;
  final bool busy;
  final Future<void> Function(FinanceJob job, bool paid) onVerify;

  @override
  Widget build(BuildContext context) {
    final Color color = job.paid ? StarsPalette.present : StarsPalette.late;
    final String driver = <String?>[
      job.driver,
      job.unitPlate,
    ].whereType<String>().where((String value) => value.isNotEmpty).join(' · ');

    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(
                label: job.paid ? 'Sudah ke bank' : 'Belum ke bank',
                color: color,
                dense: true,
              ),
              const Spacer(),
              Text(
                _dateLabel(job.date),
                style: StarsText.label.copyWith(
                  fontSize: 10,
                  color: StarsPalette.inkMuted,
                ),
              ),
            ],
          ),
          if (driver.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(driver, style: StarsText.title.copyWith(fontSize: 12.5)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _Chip(text: job.km == null ? 'KM —' : '${_number(job.km!)} km'),
              _Chip(
                text: job.uj == null ? 'UJ —' : 'UJ Rp ${_number(job.uj!)}',
                color: color,
              ),
              _Chip(text: job.sjNumber == null ? 'SJ —' : 'SJ ${job.sjNumber}'),
            ],
          ),
          if (job.paid && job.paidAt != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Diverifikasi ${job.paidBy ?? 'finance'} · ${_timeLabel(job.paidAt)}',
              style: StarsText.label.copyWith(
                fontSize: 9.5,
                color: StarsPalette.inkFaint,
              ),
            ),
          ],
          if (job.korlap != null) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              'Input korlap ${job.korlap}',
              style: StarsText.label.copyWith(
                fontSize: 9.5,
                color: StarsPalette.inkFaint,
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (job.paid)
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton(
                onPressed: busy ? null : () => onVerify(job, false),
                style: OutlinedButton.styleFrom(
                  foregroundColor: StarsPalette.inkMuted,
                  side: const BorderSide(color: StarsPalette.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: Text(
                  busy ? 'Menyimpan…' : 'Batalkan tanda sudah',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            ChromeButton(
              label: busy ? 'Menyimpan…' : 'Tandai sudah ke bank',
              icon: Icons.account_balance_rounded,
              height: 42,
              onPressed: busy ? null : () => onVerify(job, true),
            ),
        ],
      ),
    );
  }
}

class _RelationJobTile extends StatelessWidget {
  const _RelationJobTile({required this.job});

  final RelationJob job;

  String get _statusLabel => switch (job.status) {
    'pending' => 'Menunggu',
    'priced' => 'Siap',
    'scheduled' => 'Terjadwal',
    'completed' => 'Selesai',
    'cancelled' => 'Dibatalkan',
    _ => job.status,
  };

  Color get _statusColor => switch (job.status) {
    'completed' => StarsPalette.present,
    'cancelled' => StarsPalette.inkMuted,
    'scheduled' || 'priced' => StarsPalette.primary,
    _ => StarsPalette.late,
  };

  @override
  Widget build(BuildContext context) {
    final String route = <String?>[
      job.origin,
      job.destination,
    ].whereType<String>().where((String value) => value.isNotEmpty).join(' → ');
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(
                label: _statusLabel,
                color: _statusColor,
                dense: true,
              ),
              const Spacer(),
              Text(
                _dateLabel(job.date),
                style: StarsText.label.copyWith(
                  fontSize: 10,
                  color: StarsPalette.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            job.doNumber ?? 'DO tanpa nomor',
            style: StarsText.title.copyWith(fontSize: 13),
          ),
          if (job.customer != null) ...<Widget>[
            const SizedBox(height: 2),
            Text(
              job.customer!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StarsText.body.copyWith(fontSize: 11.5),
            ),
          ],
          if (route.isNotEmpty) ...<Widget>[
            const SizedBox(height: 7),
            Text(
              route,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: StarsText.body.copyWith(fontSize: 11.5),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _Chip(text: '${job.units} unit'),
              if (job.routeCode != null) _Chip(text: job.routeCode!),
              if (job.cargoType != null) _Chip(text: job.cargoType!),
            ],
          ),
          if (job.notes != null) ...<Widget>[
            const SizedBox(height: 7),
            Text(
              job.notes!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: StarsText.label.copyWith(
                fontSize: 10,
                color: StarsPalette.inkFaint,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CoordinatorUnitTile extends StatelessWidget {
  const _CoordinatorUnitTile({required this.unit});

  final CoordinatorJobUnit unit;

  @override
  Widget build(BuildContext context) {
    final bool hasInput = unit.latestDate != null;
    final Color inputColor = hasInput
        ? StarsPalette.present
        : StarsPalette.late;
    final String inputLabel = unit.inputToday
        ? 'Sudah input'
        : hasInput
        ? 'Ada input'
        : 'Belum input';
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(
                label: unit.plate,
                color: StarsPalette.primary,
                dense: true,
              ),
              const Spacer(),
              StatusBadge(label: inputLabel, color: inputColor, dense: true),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            unit.hasDriver ? unit.driver! : 'TAS · tanpa supir',
            style: StarsText.title.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _Chip(text: unit.latestStatus ?? 'Status —'),
              if (unit.latestKm != null)
                _Chip(text: '${_number(unit.latestKm!)} km'),
              _Chip(text: _dateLabel(unit.latestDate)),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final String detail;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 10),
          Text(
            value,
            style: StarsText.numeric.copyWith(fontSize: 24, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            style: StarsText.overline.copyWith(fontSize: 9, letterSpacing: 1.1),
          ),
          const SizedBox(height: 3),
          Text(
            detail,
            style: StarsText.label.copyWith(
              fontSize: 10,
              color: StarsPalette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 24, color: StarsPalette.inkMuted),
          const SizedBox(height: 10),
          Text(title, style: StarsText.title.copyWith(fontSize: 14)),
          const SizedBox(height: 6),
          Text(
            message,
            style: StarsText.body.copyWith(fontSize: 12, height: 1.55),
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
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(message, style: StarsText.body),
          const SizedBox(height: 12),
          ChromeButton(
            label: 'Coba lagi',
            icon: Icons.refresh_rounded,
            onPressed: onRetry,
            height: 44,
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final Color tone = color ?? StarsPalette.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tone.withValues(alpha: 0.24)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: tone,
        ),
      ),
    );
  }
}
