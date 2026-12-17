import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/admin_companies.dart';
import '../core/admin_data.dart';
import '../core/api_client.dart';
import '../core/connectivity_service.dart';
import '../core/formatters.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import '../widgets/morph_route.dart';
import '../widgets/profile_avatar.dart';

enum _EmployeeFilter { all, staff, driver }

/// Data karyawan untuk workspace super admin. Tab ini tidak memuat presensi:
/// hanya direktori karyawan tenant (`GET /people/employees?mine=1`).
class AdminEmployeesScreen extends StatefulWidget {
  const AdminEmployeesScreen({super.key});

  @override
  State<AdminEmployeesScreen> createState() => _AdminEmployeesScreenState();
}

class _AdminEmployeesScreenState extends State<AdminEmployeesScreen>
    with ConnectionRecovery<AdminEmployeesScreen> {
  List<AdminEmployee>? _people;
  List<AdminCompanySummary>? _companies;
  AdminCompanySummary? _company;
  String? _error;
  String _query = '';
  _EmployeeFilter _filter = _EmployeeFilter.all;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: direktori dimuat ulang otomatis.
  @override
  void onConnectionRestored() => _load();

  /// Daftar karyawan selalu milik satu perusahaan terpilih, jadi data antar
  /// tenant tidak pernah tercampur di satu daftar.
  Future<void> _load() async {
    setState(() => _error = null);
    List<AdminCompanySummary>? companies;
    try {
      companies = await fetchAdminCompanies();
    } catch (_) {
      // Tanpa daftar perusahaan, pakai membership default seperti sebelumnya.
    }
    if (!mounted) return;
    final AdminCompanySummary? selected = _pickCompany(companies);
    setState(() {
      _companies = companies;
      _company = selected;
    });
    await _loadEmployees(selected?.id);
  }

  AdminCompanySummary? _pickCompany(List<AdminCompanySummary>? companies) {
    if (companies == null || companies.isEmpty) return null;
    final String? currentId = _company?.id;
    if (currentId != null) {
      for (final AdminCompanySummary company in companies) {
        if (company.id == currentId) return company;
      }
    }
    // WMPL sudah di urutan pertama dari server.
    return companies.first;
  }

  Future<void> _loadEmployees(String? companyId) async {
    try {
      final List<AdminEmployee> rows =
          await fetchAdminEmployees(companyId: companyId)
            ..sort(
              (AdminEmployee a, AdminEmployee b) => a.name.compareTo(b.name),
            );
      if (!mounted) return;
      setState(() => _people = rows);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _people = const <AdminEmployee>[];
        _error = error.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _people = const <AdminEmployee>[];
        _error = 'Data karyawan tidak dapat dimuat: $error';
      });
    }
  }

  Future<void> _selectCompany(AdminCompanySummary company) async {
    if (_company?.id == company.id) return;
    setState(() {
      _company = company;
      _people = null;
      _query = '';
      _error = null;
    });
    await _loadEmployees(company.id);
  }

  List<AdminEmployee> get _visible {
    final String query = _query.trim().toLowerCase();
    return (_people ?? const <AdminEmployee>[]).where((AdminEmployee person) {
      final bool matchesFilter = switch (_filter) {
        _EmployeeFilter.all => true,
        _EmployeeFilter.staff => !person.isDriver,
        _EmployeeFilter.driver => person.isDriver,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return person.name.toLowerCase().contains(query) ||
          person.code.toLowerCase().contains(query) ||
          (person.position ?? '').toLowerCase().contains(query);
    }).toList();
  }

  int get _activeCount => (_people ?? const <AdminEmployee>[])
      .where((AdminEmployee person) => person.isActive)
      .length;

  int get _driverCount => (_people ?? const <AdminEmployee>[])
      .where((AdminEmployee person) => person.isDriver && person.isActive)
      .length;

  /// Morph interaction: panel detail tumbuh dari rect kartu yang diketuk,
  /// bukan push halaman biasa.
  Future<void> _openDetail(AdminEmployee person, Rect origin) async {
    await Navigator.of(context).push<void>(
      MorphRoute<void>(
        origin: origin,
        page: _EmployeeDetailPanel(
          person: person,
          companyName: _company?.displayName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool loading = _people == null && _error == null;
    final List<AdminEmployee> rows = _visible;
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
            Text('SUPER ADMIN', style: StarsText.overline),
            const SizedBox(height: 6),
            Text(
              'Data karyawan',
              style: StarsText.display.copyWith(fontSize: 26),
            ),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _company?.displayName ?? 'Karyawan tenant default',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.body.copyWith(fontSize: 12),
                  ),
                ),
                Text(
                  _people == null
                      ? '…'
                      : '$_activeCount aktif · $_driverCount supir',
                  style: StarsText.label.copyWith(
                    fontSize: 10.5,
                    color: StarsPalette.inkFaint,
                  ),
                ),
              ],
            ),
            if ((_companies ?? const <AdminCompanySummary>[])
                .isNotEmpty) ...<Widget>[
              const SizedBox(height: 12),
              // Satu chip per tenant; daftar di bawah hanya berisi karyawan
              // dari tenant yang sedang dipilih.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final AdminCompanySummary company in _companies!)
                    _FilterChip(
                      label: company.code.isEmpty ? company.name : company.code,
                      active: _company?.id == company.id,
                      onTap: () => _selectCompany(company),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              onChanged: (String value) => setState(() => _query = value),
              style: StarsText.body.copyWith(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Cari nama, ID karyawan, atau jabatan…',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _FilterChip(
                  label: 'Semua',
                  active: _filter == _EmployeeFilter.all,
                  onTap: () => setState(() => _filter = _EmployeeFilter.all),
                ),
                _FilterChip(
                  label: 'Karyawan',
                  active: _filter == _EmployeeFilter.staff,
                  onTap: () => setState(() => _filter = _EmployeeFilter.staff),
                ),
                _FilterChip(
                  label: 'Supir',
                  active: _filter == _EmployeeFilter.driver,
                  onTap: () => setState(() => _filter = _EmployeeFilter.driver),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...<Widget>[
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
                const SizedBox(height: 14),
              ],
              if (rows.isEmpty)
                StarsCard(
                  radius: 18,
                  child: Column(
                    children: <Widget>[
                      const Icon(
                        Icons.groups_rounded,
                        size: 26,
                        color: StarsPalette.inkFaint,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Belum ada karyawan yang cocok.',
                        style: StarsText.body.copyWith(fontSize: 12.5),
                      ),
                    ],
                  ),
                )
              else
                for (final AdminEmployee person in rows) ...<Widget>[
                  _EmployeeCard(
                    person: person,
                    onOpen: (Rect origin) => _openDetail(person, origin),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? StarsPalette.primary.withValues(alpha: 0.10)
              : StarsPalette.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? StarsPalette.primary.withValues(alpha: 0.40)
                : StarsPalette.border,
          ),
        ),
        child: Text(
          label,
          style: StarsText.label.copyWith(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? StarsPalette.primary : StarsPalette.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  const _EmployeeCard({required this.person, required this.onOpen});

  final AdminEmployee person;

  /// Menerima rect global kartu supaya panel detail bisa morph dari sini.
  final ValueChanged<Rect> onOpen;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: () {
        final RenderBox? box = context.findRenderObject() as RenderBox?;
        if (box == null || !box.hasSize) return;
        onOpen(box.localToGlobal(Offset.zero) & box.size);
      },
      child: Row(
        children: <Widget>[
          ProfileAvatar(
            initials: person.initialsLabel,
            photoKey: person.photo,
            size: 42,
            circle: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.title.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  <String>[
                    if (person.code.isNotEmpty) person.code,
                    if ((person.position ?? '').trim().isNotEmpty)
                      person.position!.trim(),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.label.copyWith(
                    fontSize: 10.5,
                    color: StarsPalette.inkFaint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              StatusBadge(
                label: person.typeLabel,
                color: person.isDriver
                    ? StarsPalette.late
                    : StarsPalette.chromeMid,
                dense: true,
              ),
              const SizedBox(height: 5),
              StatusBadge(
                label: person.statusLabel,
                color: person.isActive
                    ? StarsPalette.present
                    : StarsPalette.inkFaint,
                dense: true,
              ),
            ],
          ),
          const SizedBox(width: 2),
          const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: StarsPalette.inkFaint,
          ),
        ],
      ),
    );
  }
}

/// Panel detail karyawan yang muncul lewat [MorphRoute]: header gradient berisi
/// foto + identitas, lalu baris data lengkap di bawahnya.
class _EmployeeDetailPanel extends StatelessWidget {
  const _EmployeeDetailPanel({required this.person, this.companyName});

  final AdminEmployee person;

  /// Perusahaan pemilik baris ini; mencegah detail antar-tenant tertukar.
  final String? companyName;

  String get _joined {
    final DateTime? date = person.joinDate;
    return date == null ? '—' : formatShortDate(date);
  }

  Future<void> _copyCode(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: person.code));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('ID karyawan disalin.')));
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: StarsPalette.surface,
      child: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 12, 12, 18),
            decoration: const BoxDecoration(gradient: StarsPalette.origamiSoft),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text('DETAIL KARYAWAN', style: StarsText.overline),
                    const Spacer(),
                    GhostIconButton(
                      icon: Icons.close_rounded,
                      size: 38,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    ProfileAvatar(
                      initials: person.initialsLabel,
                      photoKey: person.photo,
                      size: 64,
                      circle: true,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            person.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: StarsText.headline.copyWith(fontSize: 19),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            <String>[
                              if (person.code.isNotEmpty) person.code,
                              if ((person.position ?? '').trim().isNotEmpty)
                                person.position!.trim(),
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StarsText.label.copyWith(
                              fontSize: 11,
                              color: StarsPalette.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Row(
                            children: <Widget>[
                              StatusBadge(
                                label: person.typeLabel,
                                color: person.isDriver
                                    ? StarsPalette.late
                                    : StarsPalette.chromeMid,
                                dense: true,
                              ),
                              const SizedBox(width: 6),
                              StatusBadge(
                                label: person.statusLabel,
                                color: person.isActive
                                    ? StarsPalette.present
                                    : StarsPalette.inkFaint,
                                dense: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
              physics: const BouncingScrollPhysics(),
              children: <Widget>[
                _DetailRow(
                  icon: Icons.badge_outlined,
                  label: 'ID Karyawan',
                  value: person.code.isEmpty ? '—' : person.code,
                  trailing: person.code.isEmpty
                      ? null
                      : TextButton.icon(
                          onPressed: () => _copyCode(context),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 30),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 13),
                          label: const Text('Salin'),
                        ),
                ),
                if ((companyName ?? '').trim().isNotEmpty) ...<Widget>[
                  const Hairline(),
                  _DetailRow(
                    icon: Icons.apartment_rounded,
                    label: 'Perusahaan',
                    value: companyName!.trim(),
                  ),
                ],
                const Hairline(),
                _DetailRow(
                  icon: Icons.work_outline_rounded,
                  label: 'Jabatan',
                  value: (person.position ?? '').trim().isEmpty
                      ? '—'
                      : person.position!.trim(),
                ),
                const Hairline(),
                _DetailRow(
                  icon: Icons.category_outlined,
                  label: 'Tipe',
                  value: person.typeLabel,
                ),
                const Hairline(),
                _DetailRow(
                  icon: Icons.verified_user_outlined,
                  label: 'Status',
                  value: person.statusLabel,
                ),
                const Hairline(),
                _DetailRow(
                  icon: Icons.event_available_outlined,
                  label: 'Bergabung',
                  value: _joined,
                ),
                const Hairline(),
                _DetailRow(
                  icon: Icons.phone_outlined,
                  label: 'Telepon',
                  value: (person.phone ?? '').trim().isEmpty
                      ? '—'
                      : person.phone!.trim(),
                ),
                const Hairline(),
                _DetailRow(
                  icon: Icons.alternate_email_rounded,
                  label: 'Email',
                  value: (person.email ?? '').trim().isEmpty
                      ? '—'
                      : person.email!.trim(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: StarsPalette.surfaceSunken,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: StarsPalette.border),
            ),
            child: Icon(icon, size: 14, color: StarsPalette.inkMuted),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label.toUpperCase(),
                  style: StarsText.overline.copyWith(
                    fontSize: 8.5,
                    letterSpacing: 1.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(value, style: StarsText.title.copyWith(fontSize: 13)),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
