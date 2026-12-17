import 'package:material_ui/material_ui.dart';

import '../core/admin_companies.dart';
import '../core/approval_data.dart';
import '../core/connectivity_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import '../widgets/profile_avatar.dart';

const Map<String, String> _categoryLabel = <String, String>{
  'hrd': 'HRD',
  'operations': 'Operations',
  'management': 'Manajemen',
  'kpi': 'KPI',
};

/// Menu approval mobile. Kategori mengikuti peran akun: HRD (perubahan profil),
/// Operations (KM & permintaan), Manajemen, dan KPI. Keputusan hanya muncul
/// untuk peran yang diizinkan API. Antrean operasional & marketing khusus
/// PT. WMPL; tenant lain hanya memakai antrean HR.
class ApprovalScreen extends StatefulWidget {
  const ApprovalScreen({
    super.key,
    required this.role,
    this.companyId,
    this.operationsCompanyId,
    this.showOperations = true,
    this.embedded = false,
  });

  final String role;
  final String? companyId;

  /// Tenant pemilik antrean operasional/marketing (hanya PT. WMPL). Null pada
  /// super admin berarti tenant WMPL dicari otomatis dari daftar perusahaan.
  final String? operationsCompanyId;

  /// false menyembunyikan antrean operasional/management (tenant non-WMPL).
  final bool showOperations;

  /// true saat dipakai sebagai tab shell (tanpa tombol kembali).
  final bool embedded;

  @override
  State<ApprovalScreen> createState() => _ApprovalScreenState();
}

class _ApprovalScreenState extends State<ApprovalScreen>
    with ConnectionRecovery<ApprovalScreen> {
  late final ApprovalAccess _access = ApprovalAccess(widget.role);
  late String _category = _access.categories.isEmpty
      ? 'hrd'
      : _access.categories.first;

  /// Operasional/marketing hanya aktif untuk PT. WMPL (lihat
  /// [_resolveOperations]); tenant lain hanya mendapat antrean HR/KPI.
  bool _operationsEnabled = true;
  String? _opsCompanyId;
  bool _opsResolved = false;

  List<ProfileChangeRow>? _profiles;
  List<KmChangeRow>? _km;
  List<DeliveryChangeRow>? _delivery;
  String? _error;
  String? _notice;
  String? _busyId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sinyal pulih: daftar approval dimuat ulang otomatis.
  @override
  void onConnectionRestored() {
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _resolveOperations();
    try {
      List<ProfileChangeRow>? profiles;
      List<KmChangeRow>? km;
      List<DeliveryChangeRow>? delivery;
      final List<String> categories = _visibleCategories;

      if (_access.canDecideHrd) {
        profiles = await fetchPendingProfileChanges(widget.companyId);
      }
      if (categories.contains('operations')) {
        km = await fetchPendingKmChanges(_opsCompanyId);
        delivery = await fetchPendingDeliveryChanges(_opsCompanyId);
      }
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _km = km;
        _delivery = delivery;
        if (!categories.contains(_category)) {
          _category = categories.isEmpty ? 'hrd' : categories.first;
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = approvalErrorText(error);
      });
    }
  }

  /// Operasional & marketing hanya milik PT. WMPL. Super admin mencari tenant
  /// WMPL dari daftar perusahaan; bila tidak ada, antrean itu disembunyikan.
  Future<void> _resolveOperations() async {
    if (_opsResolved) return;
    bool enabled = widget.showOperations;
    String? companyId = widget.operationsCompanyId ?? widget.companyId;
    if (widget.role == 'super_admin' && widget.operationsCompanyId == null) {
      try {
        final List<AdminCompanySummary> companies = await fetchAdminCompanies();
        AdminCompanySummary? wmpl;
        for (final AdminCompanySummary company in companies) {
          if (company.isWmpl) {
            wmpl = company;
            break;
          }
        }
        enabled = wmpl != null;
        companyId = wmpl?.id;
      } catch (_) {
        // Tanpa kepastian tenant WMPL, jangan tampilkan antrean operasional.
        enabled = false;
        companyId = null;
      }
    }
    _operationsEnabled = enabled;
    _opsCompanyId = companyId;
    _opsResolved = true;
  }

  /// Kategori yang boleh tampil; operasional/management disembunyikan untuk
  /// tenant selain PT. WMPL.
  List<String> get _visibleCategories {
    if (_operationsEnabled) return _access.categories;
    return _access.categories
        .where(
          (String category) =>
              category != 'operations' && category != 'management',
        )
        .toList();
  }

  Future<void> _decide(
    String id,
    bool approve,
    Future<void> Function() action,
  ) async {
    if (_busyId != null) return;
    setState(() {
      _busyId = id;
      _error = null;
      _notice = null;
    });
    try {
      await action();
      if (!mounted) return;
      setState(() {
        _busyId = null;
        _profiles?.removeWhere((ProfileChangeRow row) => row.id == id);
        _km?.removeWhere((KmChangeRow row) => row.id == id);
        _delivery?.removeWhere((DeliveryChangeRow row) => row.id == id);
        _notice = approve ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyId = null;
        _error = approvalErrorText(error);
      });
    }
  }

  int get _pendingCount {
    switch (_category) {
      case 'hrd':
        return _profiles?.length ?? 0;
      case 'operations':
        return (_km?.length ?? 0) + (_delivery?.length ?? 0);
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<String> categories = _visibleCategories;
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
                    if (!widget.embedded) ...<Widget>[
                      GhostIconButton(
                        icon: Icons.arrow_back_rounded,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('APPROVAL', style: StarsText.overline),
                          const SizedBox(height: 6),
                          Text(
                            'Antrean persetujuan',
                            style: StarsText.display.copyWith(fontSize: 24),
                          ),
                        ],
                      ),
                    ),
                    if (_pendingCount > 0)
                      StatusBadge(
                        label: '$_pendingCount menunggu',
                        color: StarsPalette.late,
                        dense: true,
                      ),
                  ],
                ),
                if (widget.role == 'super_admin' && _opsResolved) ...<Widget>[
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Icon(
                        _operationsEnabled
                            ? Icons.info_outline_rounded
                            : Icons.visibility_off_rounded,
                        size: 13,
                        color: StarsPalette.inkFaint,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _operationsEnabled
                              ? 'Antrean operasional & marketing dikhususkan '
                                    'untuk PT. WMPL.'
                              : 'Antrean operasional & marketing '
                                    'disembunyikan: hanya untuk PT. WMPL.',
                          style: StarsText.label.copyWith(
                            fontSize: 10.5,
                            height: 1.4,
                            color: StarsPalette.inkFaint,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (categories.isEmpty)
                  _EmptyCard(
                    message: 'Akun ini tidak memiliki antrean persetujuan. Hubungi HRD bila akses ini dibutuhkan.',
                  )
                else ...<Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: categories
                        .map(
                          (String category) => _CategoryPill(
                            label: _categoryLabel[category] ?? category,
                            active: _category == category,
                            onTap: () => setState(() {
                              _category = category;
                              _notice = null;
                              _error = null;
                            }),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 36),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...<Widget>[
                    if (_notice != null)
                      _Banner(
                        tone: StarsPalette.present,
                        title: 'Tersimpan',
                        message: _notice!,
                      ),
                    if (_error != null)
                      _Banner(
                        tone: StarsPalette.absent,
                        title: 'Tidak bisa memuat',
                        message: _error!,
                        action: TextButton(
                          onPressed: _load,
                          child: const Text('Coba lagi'),
                        ),
                      ),
                    if (_category == 'hrd') _buildHrd(),
                    if (_category == 'operations') _buildOperations(),
                    if (_category == 'management')
                      _EmptyCard(
                        message: 'Belum ada jenis pengajuan yang diputuskan di tingkat manajemen. Antrean baru akan muncul di sini.',
                      ),
                    if (_category == 'kpi')
                      _EmptyCard(
                        message: 'Belum ada antrean KPI. Penilaian dan kunci periode akan muncul di sini.',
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

  Widget _buildHrd() {
    final List<ProfileChangeRow> rows = _profiles ?? const <ProfileChangeRow>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _SectionTitle(
          title: 'Perubahan profil',
          detail: rows.isEmpty ? 'Tidak ada' : '${rows.length} menunggu',
        ),
        const SizedBox(height: 10),
        if (rows.isEmpty)
          _EmptyCard(
            message: 'Tidak ada pengajuan edit profil/foto dari karyawan. Pengajuan dari aplikasi mobile akan tampil di sini.',
          )
        else
          ...rows.map(_profileCard),
        const SizedBox(height: 14),
        Text(
          'Pengajuan absensi dan transfer karyawan tetap diputuskan di halaman Approval web.',
          style: StarsText.body.copyWith(
            fontSize: 11,
            height: 1.45,
            color: StarsPalette.inkFaint,
          ),
        ),
      ],
    );
  }

  Widget _profileCard(ProfileChangeRow row) {
    const Map<String, String> labels = <String, String>{
      'nickname': 'Nama panggilan',
      'phone': 'Telepon',
      'address': 'Alamat',
    };
    final bool busy = _busyId == row.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StarsCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                _Avatar(initials: _initials(row.employeeName)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        row.employeeName,
                        style: StarsText.body.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: StarsPalette.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        <String?>[row.employeeCode, row.position]
                            .whereType<String>()
                            .where((String value) => value.trim().isNotEmpty)
                            .join(' · '),
                        style: StarsText.body.copyWith(
                          fontSize: 11.5,
                          color: StarsPalette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (row.photo != null)
                  const StatusBadge(
                    label: 'Foto baru',
                    color: StarsPalette.primary,
                    dense: true,
                  ),
              ],
            ),
            if (row.photo != null) ...<Widget>[
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  _ApprovalPhoto(
                    label: 'Saat ini',
                    photoKey: row.currentPhoto,
                    initials: _initials(row.employeeName),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                  _ApprovalPhoto(
                    label: 'Foto baru',
                    photoKey: row.photo,
                    initials: _initials(row.employeeName),
                    highlighted: true,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            if (row.changes.isEmpty)
              Text(
                'Hanya mengganti foto profil.',
                style: StarsText.body.copyWith(
                  fontSize: 12,
                  color: StarsPalette.inkMuted,
                ),
              )
            else
              ...row.changes.entries.map(
                (MapEntry<String, String> entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      SizedBox(
                        width: 104,
                        child: Text(
                          labels[entry.key] ?? entry.key,
                          style: StarsText.body.copyWith(
                            fontSize: 11.5,
                            color: StarsPalette.inkMuted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: <InlineSpan>[
                              TextSpan(
                                text:
                                    row.current[entry.key]?.trim().isNotEmpty ==
                                        true
                                    ? row.current[entry.key]
                                    : '—',
                                style: const TextStyle(
                                  color: StarsPalette.inkFaint,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                              const TextSpan(text: '  →  '),
                              TextSpan(
                                text: entry.value,
                                style: const TextStyle(
                                  color: StarsPalette.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          style: StarsText.body.copyWith(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if ((row.note ?? '').trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                row.note!,
                style: StarsText.body.copyWith(
                  fontSize: 11.5,
                  color: StarsPalette.inkMuted,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Diajukan ${_when(row.requestedAt)}',
              style: StarsText.body.copyWith(
                fontSize: 10.5,
                color: StarsPalette.inkFaint,
              ),
            ),
            if (_access.canDecideHrd) ...<Widget>[
              const SizedBox(height: 12),
              _DecisionRow(
                busy: busy,
                onReject: () => _decide(
                  row.id,
                  false,
                  () => decideProfileChange(row.id, false, widget.companyId),
                ),
                onApprove: () => _decide(
                  row.id,
                  true,
                  () => decideProfileChange(row.id, true, widget.companyId),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOperations() {
    final List<KmChangeRow> km = _km ?? const <KmChangeRow>[];
    final List<DeliveryChangeRow> delivery =
        _delivery ?? const <DeliveryChangeRow>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _SectionTitle(
          title: 'Perubahan KM rute',
          detail: km.isEmpty ? 'Tidak ada' : '${km.length} menunggu',
        ),
        const SizedBox(height: 10),
        if (km.isEmpty)
          _EmptyCard(message: 'Tidak ada perubahan KM yang menunggu keputusan.')
        else
          ...km.map(_kmCard),
        const SizedBox(height: 18),
        _SectionTitle(
          title: 'Perubahan permintaan (DO)',
          detail: delivery.isEmpty
              ? 'Tidak ada'
              : '${delivery.length} menunggu',
        ),
        const SizedBox(height: 10),
        if (delivery.isEmpty)
          _EmptyCard(
            message: 'Tidak ada perubahan permintaan yang menunggu keputusan.',
          )
        else
          ...delivery.map(_deliveryCard),
      ],
    );
  }

  Widget _kmCard(KmChangeRow row) {
    final bool busy = _busyId == row.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StarsCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              row.customer,
              style: StarsText.body.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: StarsPalette.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${row.originLabel} → ${row.destinationLabel}',
              style: StarsText.body.copyWith(
                fontSize: 11.5,
                color: StarsPalette.inkMuted,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                StatusBadge(
                  label: _kmLabel(row.currentKm),
                  color: StarsPalette.inkMuted,
                  dense: true,
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 14,
                  color: StarsPalette.inkFaint,
                ),
                StatusBadge(
                  label: _kmLabel(row.distanceKm),
                  color: StarsPalette.primary,
                  dense: true,
                ),
                Text(
                  'berlaku ${row.effectiveDate ?? '—'}',
                  style: StarsText.body.copyWith(
                    fontSize: 11.5,
                    color: StarsPalette.inkMuted,
                  ),
                ),
              ],
            ),
            if ((row.note ?? '').trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                row.note!,
                style: StarsText.body.copyWith(
                  fontSize: 11.5,
                  color: StarsPalette.inkMuted,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Diajukan ${_when(row.requestedAt)}',
              style: StarsText.body.copyWith(
                fontSize: 10.5,
                color: StarsPalette.inkFaint,
              ),
            ),
            if (_access.canDecideOperations) ...<Widget>[
              const SizedBox(height: 12),
              _DecisionRow(
                busy: busy,
                onReject: () => _decide(
                  row.id,
                  false,
                  () => decideKmChange(row.id, false, widget.companyId),
                ),
                onApprove: () => _decide(
                  row.id,
                  true,
                  () => decideKmChange(row.id, true, widget.companyId),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _deliveryCard(DeliveryChangeRow row) {
    final bool busy = _busyId == row.id;
    final List<String> changes = <String>[];
    final Object? doNumber = row.payload['doNumber'];
    if (doNumber != null) {
      changes.add('No. DO → ${doNumber.toString().isEmpty ? '—' : doNumber}');
    }
    final Object? units = row.payload['requestedUnits'];
    if (units != null) changes.add('Unit diminta → $units');
    final Object? cargo = row.payload['cargoType'];
    if (cargo != null) changes.add('Kargo → $cargo');
    final Object? notes = row.payload['notes'];
    if (notes != null && notes.toString().trim().isNotEmpty) {
      changes.add('Catatan → $notes');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: StarsCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              row.doNumber ?? 'Tanpa nomor DO',
              style: StarsText.body.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: StarsPalette.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              <String?>[
                row.customer,
                row.routeCode,
              ].whereType<String>().join(' · '),
              style: StarsText.body.copyWith(
                fontSize: 11.5,
                color: StarsPalette.inkMuted,
              ),
            ),
            const SizedBox(height: 10),
            ...changes.map(
              (String line) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  line,
                  style: StarsText.body.copyWith(
                    fontSize: 12,
                    color: StarsPalette.ink,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Diajukan ${_when(row.requestedAt)}',
              style: StarsText.body.copyWith(
                fontSize: 10.5,
                color: StarsPalette.inkFaint,
              ),
            ),
            if (_access.canDecideOperations) ...<Widget>[
              const SizedBox(height: 12),
              _DecisionRow(
                busy: busy,
                onReject: () => _decide(
                  row.id,
                  false,
                  () => decideDeliveryChange(row.id, false, widget.companyId),
                ),
                onApprove: () => _decide(
                  row.id,
                  true,
                  () => decideDeliveryChange(row.id, true, widget.companyId),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _initials(String name) {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ST';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  static String _kmLabel(String? value) {
    if (value == null || value.trim().isEmpty) return '—';
    final double? number = double.tryParse(value);
    return number == null
        ? value
        : '${number.toStringAsFixed(number % 1 == 0 ? 0 : 2)} km';
  }

  static String _when(DateTime? value) {
    if (value == null) return '—';
    final String day = value.day.toString().padLeft(2, '0');
    final String month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year} '
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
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
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? StarsPalette.primary : StarsPalette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? StarsPalette.primary : StarsPalette.border,
          ),
        ),
        child: Text(
          label,
          style: StarsText.body.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : StarsPalette.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            title,
            style: StarsText.body.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: StarsPalette.ink,
            ),
          ),
        ),
        Text(
          detail,
          style: StarsText.body.copyWith(
            fontSize: 11,
            color: StarsPalette.inkFaint,
          ),
        ),
      ],
    );
  }
}

class _DecisionRow extends StatelessWidget {
  const _DecisionRow({
    required this.busy,
    required this.onReject,
    required this.onApprove,
  });

  final bool busy;
  final VoidCallback onReject;
  final VoidCallback onApprove;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton(
            onPressed: busy ? null : onReject,
            style: OutlinedButton.styleFrom(
              foregroundColor: StarsPalette.absent,
              side: BorderSide(
                color: StarsPalette.absent.withValues(alpha: 0.3),
              ),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Tolak'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ChromeButton(
            label: busy ? 'Memproses…' : 'Setujui',
            height: 44,
            onPressed: busy ? null : onApprove,
          ),
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: StarsPalette.surfaceSunken,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: StarsText.body.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: StarsPalette.inkMuted,
        ),
      ),
    );
  }
}

class _ApprovalPhoto extends StatelessWidget {
  const _ApprovalPhoto({
    required this.label,
    required this.photoKey,
    required this.initials,
    this.highlighted = false,
  });

  final String label;
  final String? photoKey;
  final String initials;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: highlighted
                  ? StarsPalette.primary
                  : StarsPalette.borderStrong,
              width: highlighted ? 2 : 1,
            ),
          ),
          child: ProfileAvatar(
            initials: initials,
            photoKey: photoKey,
            size: 62,
            circle: false,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: StarsText.label.copyWith(
            fontSize: 9.5,
            color: highlighted ? StarsPalette.primary : StarsPalette.inkMuted,
            fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.inbox_rounded,
            size: 20,
            color: StarsPalette.inkFaint,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: StarsText.body.copyWith(
                fontSize: 12,
                height: 1.5,
                color: StarsPalette.inkMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.tone,
    required this.title,
    required this.message,
    this.action,
  });

  final Color tone;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tone.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 18, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: StarsText.body.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: StarsPalette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: StarsText.body.copyWith(
                    fontSize: 11.5,
                    height: 1.45,
                    color: StarsPalette.inkMuted,
                  ),
                ),
                ?action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
