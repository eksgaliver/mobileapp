import 'package:material_ui/material_ui.dart';

import '../core/admin_companies.dart';
import '../core/api_client.dart';
import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/company_brand.dart';
import '../core/connectivity_service.dart';
import '../core/formatters.dart';
import '../core/support_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import '../widgets/company_brand_bar.dart';
import '../widgets/workspace_switcher.dart';
import 'app_shell.dart';
import 'notification_send_screen.dart';

/// Beranda workspace super admin: ringkasan grup dari banyak perusahaan,
/// satu kartu per tenant supaya angka tidak saling menimpa. Operasional &
/// marketing (armada, KM) hanya tampil untuk PT. WMPL; tenant lain memakai
/// aplikasi untuk absensi harian dan kebutuhan HR saja.
class SuperAdminHomeScreen extends StatefulWidget {
  const SuperAdminHomeScreen({super.key});

  @override
  State<SuperAdminHomeScreen> createState() => _SuperAdminHomeScreenState();
}

class _SuperAdminHomeScreenState extends State<SuperAdminHomeScreen>
    with ConnectionRecovery<SuperAdminHomeScreen> {
  List<AdminCompanySummary>? _companies;
  List<SupportTicket>? _tickets;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: ringkasan grup dimuat ulang otomatis.
  @override
  void onConnectionRestored() => _load();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    List<AdminCompanySummary>? companies;
    String? error;
    List<SupportTicket>? tickets;
    try {
      companies = await fetchAdminCompanies();
    } on ApiException catch (failure) {
      error = failure.message;
    } catch (_) {
      error = 'Ringkasan perusahaan tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
    }
    try {
      // Satu panggilan berisi aduan semua tenant; dikelompokkan per
      // `companyId` di kartu masing-masing, jadi tidak ada angka tertimpa.
      tickets = await SupportService.instance.listAll();
    } catch (_) {
      // Aduan opsional: kartu tetap tampil dengan tanda "—".
    }
    if (!mounted) return;
    setState(() {
      _companies = companies;
      _tickets = tickets;
      _error = error;
      _loading = false;
    });
  }

  int get _totalHeadcount => (_companies ?? const <AdminCompanySummary>[]).fold(
    0,
    (int sum, AdminCompanySummary row) => sum + row.headcount,
  );

  int? get _openTickets {
    final List<SupportTicket>? tickets = _tickets;
    if (tickets == null) return null;
    return tickets.where((SupportTicket ticket) => !ticket.isDone).length;
  }

  int? _openTicketsFor(String companyId) {
    final List<SupportTicket>? tickets = _tickets;
    if (tickets == null) return null;
    return tickets
        .where(
          (SupportTicket ticket) =>
              !ticket.isDone && ticket.companyId == companyId,
        )
        .length;
  }

  void _openTab(String label) => ShellController.goToNamed(context, label);

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<AdminCompanySummary> companies =
        _companies ?? const <AdminCompanySummary>[];
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 132),
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          children: <Widget>[
            CompanyBrandBar(brand: CompanyBrandStore.instance.brand),
            const SizedBox(height: 14),
            Text('SUPER ADMIN', style: StarsText.overline),
            const SizedBox(height: 6),
            Text('Pusat data', style: StarsText.display.copyWith(fontSize: 28)),
            const SizedBox(height: 4),
            Text(
              '${state.signedInAs} · ${formatLongDate(DateTime.now())}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StarsText.body.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 16),
            StarsCard(
              radius: 22,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
                      Text('RINGKASAN GRUP', style: StarsText.overline),
                      const Spacer(),
                      Text(
                        _companies == null
                            ? '—'
                            : '${_companies!.length} perusahaan',
                        style: StarsText.label.copyWith(
                          fontSize: 10,
                          color: StarsPalette.inkFaint,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      _SummaryTile(
                        label: 'Perusahaan',
                        value: _companies?.length,
                        tint: StarsPalette.primary,
                        icon: Icons.apartment_rounded,
                      ),
                      const SizedBox(width: 10),
                      _SummaryTile(
                        label: 'Karyawan aktif',
                        value: _companies == null ? null : _totalHeadcount,
                        tint: StarsPalette.present,
                        icon: Icons.groups_rounded,
                      ),
                      const SizedBox(width: 10),
                      _SummaryTile(
                        label: 'Aduan terbuka',
                        value: _openTickets,
                        tint: StarsPalette.absent,
                        icon: Icons.forum_rounded,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: 'Perusahaan',
              eyebrow: 'Data lintas tenant',
              trailing: _companies == null
                  ? null
                  : StatusBadge(
                      label: '${_companies!.length} aktif',
                      color: StarsPalette.chromeMid,
                      dense: true,
                    ),
            ),
            if (_error != null) ...<Widget>[
              StarsCard(
                radius: 18,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.wifi_off_rounded,
                      size: 18,
                      color: StarsPalette.absent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: StarsText.body.copyWith(fontSize: 12),
                      ),
                    ),
                    TextButton(onPressed: _load, child: const Text('Ulangi')),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_loading && _companies == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 34),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (companies.isEmpty)
              StarsCard(
                radius: 18,
                child: Column(
                  children: <Widget>[
                    const Icon(
                      Icons.apartment_rounded,
                      size: 26,
                      color: StarsPalette.inkFaint,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Belum ada perusahaan aktif.',
                      style: StarsText.body.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              )
            else
              for (final AdminCompanySummary company in companies) ...<Widget>[
                _CompanyCard(
                  company: company,
                  openTickets: _openTicketsFor(company.id),
                ),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 4),
            Text(
              'Operasional & marketing (armada, KM, approval operasional) '
              'hanya untuk PT. WMPL. Perusahaan lain memakai aplikasi untuk '
              'absensi harian dan kebutuhan HR.',
              style: StarsText.label.copyWith(
                fontSize: 10.5,
                height: 1.5,
                color: StarsPalette.inkFaint,
              ),
            ),
            const SizedBox(height: 22),
            const SectionHeader(title: 'Data & administrasi'),
            StarsCard(
              radius: 18,
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 16),
              child: Column(
                children: <Widget>[
                  _MenuRow(
                    icon: Icons.groups_rounded,
                    title: 'Data karyawan',
                    subtitle: 'Direktori karyawan per perusahaan',
                    onTap: () => _openTab('Karyawan'),
                  ),
                  const Hairline(),
                  _MenuRow(
                    icon: Icons.task_alt_rounded,
                    title: 'Approval',
                    subtitle: 'HRD semua perusahaan · operasional khusus WMPL',
                    onTap: () => _openTab('Approval'),
                  ),
                  const Hairline(),
                  _MenuRow(
                    icon: Icons.forum_rounded,
                    title: 'Data aduan',
                    subtitle: 'Inbox aduan karyawan lintas perusahaan',
                    onTap: () => _openTab('Aduan'),
                  ),
                  const Hairline(),
                  _MenuRow(
                    icon: Icons.campaign_rounded,
                    title: 'Notifikasi Send',
                    subtitle:
                        'Kirim pengumuman ke semua atau karyawan terpilih',
                    onTap: () => _open(NotificationSendScreen()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const SectionHeader(
              title: 'Ganti workspace',
              eyebrow: 'Satu akun, tiga tampilan',
            ),
            const WorkspaceSwitcherCard(),
            const SizedBox(height: 10),
            Text(
              'Presensi, KPI, dan job desk tidak tampil di workspace super '
              'admin. Pilih Karyawan atau Supir di atas untuk masuk ke '
              'workspace itu tanpa keluar akun.',
              style: StarsText.label.copyWith(
                fontSize: 10.5,
                height: 1.5,
                color: StarsPalette.inkFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.tint,
    required this.icon,
  });

  final String label;
  final int? value;
  final Color tint;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(11, 10, 11, 11),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StarsPalette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 16, color: tint),
            const SizedBox(height: 8),
            Text(
              value == null ? '—' : formatCount(value!),
              style: StarsText.numeric.copyWith(
                fontSize: 20,
                color: StarsPalette.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StarsText.label.copyWith(
                fontSize: 9.5,
                color: StarsPalette.inkFaint,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Satu kartu per perusahaan: semua angka milik tenant itu sendiri sehingga
/// tidak pernah tertukar dengan tenant lain.
class _CompanyCard extends StatelessWidget {
  const _CompanyCard({required this.company, this.openTickets});

  final AdminCompanySummary company;
  final int? openTickets;

  @override
  Widget build(BuildContext context) {
    final bool wmpl = company.isWmpl;
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: StarsPalette.origamiSoft,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: StarsPalette.border),
                ),
                child: Text(
                  company.initial,
                  style: StarsText.title.copyWith(
                    fontSize: 16,
                    color: StarsPalette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      company.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.title.copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      company.code.isEmpty ? '—' : company.code,
                      style: StarsText.mono.copyWith(
                        fontSize: 10,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: wmpl ? 'Operasional' : 'Absensi & HR',
                color: wmpl ? StarsPalette.primary : StarsPalette.chromeMid,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _StatChip(
                icon: Icons.groups_rounded,
                label: 'Karyawan',
                value: formatCount(company.headcount),
              ),
              _StatChip(
                icon: Icons.fact_check_rounded,
                label: 'Hadir',
                value: company.attendanceLabel,
              ),
              _StatChip(
                icon: Icons.percent_rounded,
                label: 'Rasio',
                value: company.rateLabel,
              ),
              _StatChip(
                icon: Icons.forum_rounded,
                label: 'Aduan',
                value: openTickets?.toString() ?? '—',
              ),
              // Armada & KM adalah data operasional: hanya PT. WMPL.
              if (wmpl) ...<Widget>[
                _StatChip(
                  icon: Icons.local_shipping_rounded,
                  label: 'Armada',
                  value: formatCount(company.fleet),
                ),
                _StatChip(
                  icon: Icons.route_rounded,
                  label: 'KM hari ini',
                  value: formatCount(company.totalKmToday),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: StarsPalette.surfaceSunken,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: StarsPalette.inkFaint),
          const SizedBox(width: 5),
          Text(
            '$label ',
            style: StarsText.label.copyWith(
              fontSize: 9.5,
              color: StarsPalette.inkFaint,
            ),
          ),
          Text(
            value,
            style: StarsText.label.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: StarsPalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: StarsPalette.surfaceSunken,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: StarsPalette.border),
              ),
              child: Icon(icon, size: 16, color: StarsPalette.inkMuted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: StarsText.title.copyWith(fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: StarsPalette.inkFaint,
            ),
          ],
        ),
      ),
    );
  }
}
