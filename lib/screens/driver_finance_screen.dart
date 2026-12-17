import 'package:material_ui/material_ui.dart';

import '../core/connectivity_service.dart';
import '../core/driver_finance.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Layar keuangan khusus supir: tabungan & pinjaman serta KM/perbaikan.
/// Datanya berasal dari unggahan Excel HRD/operasional di dashboard web.
class DriverFinanceScreen extends StatefulWidget {
  const DriverFinanceScreen({super.key});

  @override
  State<DriverFinanceScreen> createState() => _DriverFinanceScreenState();
}

class _DriverFinanceScreenState extends State<DriverFinanceScreen>
    with ConnectionRecovery<DriverFinanceScreen> {
  DriverFinanceData? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: data keuangan dimuat ulang otomatis.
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
      final DriverFinanceData data = await DriverFinanceService.instance.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = driverFinanceErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final DriverFinanceData? data = _data;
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
                          Text('KEUANGAN SUPIR', style: StarsText.overline),
                          SizedBox(height: 6),
                          Text('Tabungan & pinjaman', style: StarsText.display),
                        ],
                      ),
                    ),
                  ],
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
                  _SavingsCard(savingsLoan: data.savingsLoan),
                  const SizedBox(height: 14),
                  Text(
                    'Data mengikuti unggahan HRD/operasional. Hubungi admin '
                    'perusahaan bila ada nilai yang perlu diperbaiki.',
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      height: 1.5,
                      color: StarsPalette.inkFaint,
                    ),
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

class _SavingsCard extends StatelessWidget {
  const _SavingsCard({required this.savingsLoan});

  final DriverSavingsLoan? savingsLoan;

  @override
  Widget build(BuildContext context) {
    final DriverSavingsLoan? row = savingsLoan;
    if (row == null) {
      return const _EmptyCard(
        icon: Icons.savings_rounded,
        title: 'Tabungan & pinjaman',
        message:
            'Belum ada data tabungan & pinjaman. Data muncul setelah HRD '
            'mengunggah Excel.',
      );
    }
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _CardHeader(
            icon: Icons.savings_rounded,
            title: 'Tabungan & pinjaman',
          ),
          const SizedBox(height: 6),
          const Hairline(),
          _AmountRow(
            label: 'Tabungan',
            value: formatRupiah(row.savings),
            color: StarsPalette.present,
          ),
          _AmountRow(
            label: 'Pinjaman',
            value: formatRupiah(row.loan),
            color: StarsPalette.late,
          ),
          const SizedBox(height: 6),
          _UpdatedLabel(updatedAt: row.updatedAt, code: row.employeeCode),
        ],
      ),
    );
  }
}

class _CardHeader extends StatelessWidget {
  const _CardHeader({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: StarsPalette.primary),
        const SizedBox(width: 8),
        Text(title, style: StarsText.title.copyWith(fontSize: 12.5)),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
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

class _UpdatedLabel extends StatelessWidget {
  const _UpdatedLabel({required this.updatedAt, required this.code});

  final DateTime? updatedAt;
  final String? code;

  @override
  Widget build(BuildContext context) {
    final String date = updatedAt == null
        ? 'belum ada tanggal unggah'
        : 'diperbarui ${formatShortDate(updatedAt!.toLocal())}';
    return Text(
      <String>[if ((code ?? '').isNotEmpty) 'ID $code', date].join(' · '),
      style: StarsText.label.copyWith(
        fontSize: 9.5,
        color: StarsPalette.inkFaint,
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
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _CardHeader(icon: icon, title: title),
          const SizedBox(height: 8),
          Text(
            message,
            style: StarsText.body.copyWith(fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Data keuangan tidak dapat dimuat',
            style: StarsText.title.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: StarsText.body.copyWith(fontSize: 12, height: 1.5),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}
