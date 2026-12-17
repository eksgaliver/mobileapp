import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/app_role.dart';
import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/approval_data.dart';
import '../core/company_brand.dart';
import '../core/company_info.dart';
import '../core/connectivity_service.dart';
import '../core/document_scanner_service.dart';
import '../core/driver_history.dart';
import '../core/driver_route.dart';
import '../core/driver_tier.dart';
import '../core/formatters.dart';
import '../core/home_data.dart';
import '../core/notification_admin.dart';
import '../core/notification_line.dart';
import '../core/offline_cache.dart';
import '../core/spb_upload_queue.dart';
import '../core/theme.dart';
import '../widgets/cached_data_notice.dart';
import '../widgets/chrome.dart';
import '../widgets/company_brand_bar.dart';
import '../widgets/driver_tier_card.dart';
import '../widgets/profile_avatar.dart';
import 'app_shell.dart';
import 'approval_screen.dart';
import 'assets_screen.dart';
import 'attendance_history_screen.dart';
import 'complaint_screen.dart';
import 'company_info_screen.dart';
import 'coordinator_input_screen.dart';
import 'document_scanner_screen.dart';
import 'driver_kpi_screen.dart';
import 'driver_finance_screen.dart';
import 'driver_route_screen.dart';
import 'employees_directory_screen.dart';
import 'leave_screen.dart';
import 'pengajuan_screen.dart';
import 'lms_screen.dart';
import 'notification_send_screen.dart';
import 'onboarding_flow_screen.dart';
import 'struktur_screen.dart';
import 'team_screen.dart';

/// Palet tint ikon pintasan: satu warna untuk satu kelompok menu.
const Color _tintBlue = Color(0xFFE8F1FF);
const Color _tintPurple = Color(0xFFF0EDFF);
const Color _tintGreen = Color(0xFFE7F8EC);
const Color _tintAmber = Color(0xFFFFF1E6);
const Color _tintGray = Color(0xFFF1F4FA);

/// Beranda karyawan & supir: sapaan, kartu presensi (karyawan) atau kartu
/// capaian KM saat belum ada DO lalu kartu peta & rute + unggah SPB setelah DO
/// diterima (supir), pintasan menu, lalu pengumuman.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with ConnectionRecovery<HomeScreen> {
  HomeData? _data;
  String? _error;
  bool _loading = true;
  DriverRoute? _route;
  CompanyInfo? _driverInfo;
  bool _spbBusy = false;

  /// Waktu data tersimpan dipakai saat server tidak terjangkau, supaya layar
  /// tetap terisi dan pengguna tahu angkanya bukan real-time.
  DateTime? _cachedAt;
  DateTime? _routeCachedAt;
  int _spbSyncedSeen = 0;

  @override
  void initState() {
    super.initState();
    _spbSyncedSeen = SpbUploadQueue.instance.syncedCount;
    SpbUploadQueue.instance.addListener(_onSpbQueue);
    DoResponseCenter.instance.addListener(_onDoResponse);
    _load();
  }

  @override
  void dispose() {
    SpbUploadQueue.instance.removeListener(_onSpbQueue);
    DoResponseCenter.instance.removeListener(_onDoResponse);
    super.dispose();
  }

  /// DO sudah dijawab/diabaikan: muat ulang rute agar kartu beranda sesuai
  /// status terbaru (ditolak/diabaikan tidak lagi menampilkan rute).
  void _onDoResponse() {
    if (!mounted) return;
    if (_data?.employee?.isDriver ?? false) {
      unawaited(_loadRoute());
    }
  }

  /// Antrean SPB berubah: perbarui tombol; muat ulang rute setelah tersinkron.
  void _onSpbQueue() {
    if (!mounted) return;
    final int synced = SpbUploadQueue.instance.syncedCount;
    setState(() {});
    if (synced != _spbSyncedSeen) {
      _spbSyncedSeen = synced;
      unawaited(_loadRoute());
      unawaited(_loadDriverInfo());
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final HomeData data = await fetchHomeData();
      if (!mounted) return;
      setState(() {
        _data = data;
        _cachedAt = null;
        _loading = false;
      });
      unawaited(CompanyBrandStore.instance.save(data.company));
      AppScope.read(context).setHasTeamMembers(data.teamCount > 0);
      // Supir: kartu beranda memakai rute aktif; selama belum ada DO kartu
      // berganti ke capaian KM.
      if (data.employee?.isDriver ?? false) {
        unawaited(_loadRoute());
        unawaited(_loadDriverInfo());
      }
    } on ApiException catch (error) {
      await _loadCached(error.message);
    } catch (error) {
      await _loadCached('Beranda tidak dapat dimuat: $error');
    }
  }

  /// Server tidak terjangkau: tampilkan data terakhir yang tersimpan.
  Future<void> _loadCached(String message) async {
    final CachedPayload? cached = await readPayloadCache('home');
    if (cached == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = message;
      });
      return;
    }
    final HomeData data = HomeData.fromJson(cached.data);
    if (!mounted) return;
    setState(() {
      _data = data;
      _error = null;
      _cachedAt = cached.savedAt;
      _loading = false;
    });
    unawaited(CompanyBrandStore.instance.save(data.company));
    AppScope.read(context).setHasTeamMembers(data.teamCount > 0);
    if (data.employee?.isDriver ?? false) {
      unawaited(_loadRoute());
      unawaited(_loadDriverInfo());
    }
  }

  /// Sinyal pulih: muat ulang beranda, rute, dan capaian KM sekaligus.
  @override
  void onConnectionRestored() {
    unawaited(_load());
  }

  Future<void> _loadRoute() async {
    try {
      final DriverRoute? route = await fetchDriverRoute();
      if (!mounted) return;
      setState(() {
        _route = route;
        _routeCachedAt = null;
      });
      if (route != null &&
          route.spbLoad &&
          route.spbUnload &&
          _driverInfo == null) {
        unawaited(_loadDriverInfo());
      }
    } catch (_) {
      final CachedPayload? cached = await readPayloadCache('driver_route');
      if (!mounted) return;
      setState(() {
        _route = cached == null ? null : DriverRoute.fromJson(cached.data);
        _routeCachedAt = cached?.savedAt;
      });
    }
  }

  /// Target, unit, dan capaian KM bulan berjalan dari `/mobile/info`.
  Future<void> _loadDriverInfo() async {
    try {
      final CompanyInfo info = await fetchCompanyInfo();
      if (!mounted) return;
      setState(() => _driverInfo = info);
    } catch (_) {
      // Biarkan data terakhir (bila ada) saat offline.
    }
  }

  /// Pindai SPB lalu unggah ke server untuk slot `load`/`unload`.
  Future<void> _uploadSpb(String slot) async {
    final DriverRoute? route = _route;
    if (route == null || _spbBusy) return;
    if (SpbUploadQueue.instance.isPending(route.id, slot)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bukti SPB sudah dipindai dan menunggu sinyal. Akan diunggah '
            'otomatis saat online.',
          ),
        ),
      );
      return;
    }
    final bool done = slot == 'load' ? route.spbLoad : route.spbUnload;
    if (done) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            slot == 'load'
                ? 'SPB muat sudah diunggah dan tidak bisa diganti.'
                : 'SPB bongkar sudah diunggah dan tidak bisa diganti.',
          ),
        ),
      );
      return;
    }

    final ScannedDocument? document = await Navigator.of(context)
        .push<ScannedDocument>(
          MaterialPageRoute<ScannedDocument>(
            builder: (_) => const DocumentScannerScreen(returnOnCapture: true),
          ),
        );
    if (document == null || !mounted) return;
    final String? path = document.previewPath;
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hasil pindai tidak tersedia. Coba lagi.'),
        ),
      );
      return;
    }

    setState(() => _spbBusy = true);
    try {
      await uploadDriverSpb(matrixId: route.id, slot: slot, filePath: path);
      await _loadRoute();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            slot == 'load' ? 'SPB muat terunggah.' : 'SPB bongkar terunggah.',
          ),
        ),
      );
    } on ApiException catch (error) {
      // Tanpa sinyal / server sibuk: simpan bukti ke antrean, kirim otomatis.
      if (error.statusCode == null || error.statusCode! >= 500) {
        final bool saved = await SpbUploadQueue.instance.enqueue(
          matrixId: route.id,
          slot: slot,
          sourcePath: path,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              saved
                  ? 'Koneksi belum stabil. Bukti SPB disimpan dan akan '
                        'diunggah otomatis.'
                  : 'Bukti gagal disimpan. Coba lagi.',
            ),
          ),
        );
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal mengunggah SPB: $error')));
    } finally {
      if (mounted) setState(() => _spbBusy = false);
    }
  }

  String get _greeting {
    final int hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  void _openTab(String label) => ShellController.goToNamed(context, label);

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppRole role = state.role;
    final HomeEmployee? employee = _data?.employee;
    final bool isDriver = employee?.isDriver ?? role == AppRole.supir;
    final String name = employee?.displayName ?? state.signedInAs;
    final ApprovalAccess approval = ApprovalAccess(_data?.role ?? 'staff');
    // Rute standby (tujuan belum diisi) tidak dihitung punya rute.
    final bool hasRoute = _route != null && !_route!.isStandby;
    final bool routeSpbComplete =
        _route != null && _route!.spbLoad && _route!.spbUnload;
    final CompanyBrand? brand =
        _data?.company ?? CompanyBrandStore.instance.brand;
    final String workspace =
        employee?.workspace ??
        (isDriver ? AppRole.supir.workspace : AppRole.karyawan.workspace);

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
            CompanyBrandBar(brand: brand),
            const SizedBox(height: 14),
            _Greeting(
              greeting: _greeting,
              name: name,
              workspace: workspace,
              initials: _initials(name),
              photoKey: employee?.photo,
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...<Widget>[
              if (_error != null) ...<Widget>[
                _ErrorCard(message: _error!, onRetry: _load),
                const SizedBox(height: 14),
              ],
              if (_cachedAt != null) ...<Widget>[
                CachedDataNotice(savedAt: _cachedAt!),
                const SizedBox(height: 14),
              ],
              if (isDriver && hasRoute && !routeSpbComplete)
                _RouteHomeCard(
                  route: _route,
                  busy: _spbBusy,
                  cachedAt: _routeCachedAt,
                  pendingLoad: SpbUploadQueue.instance.isPending(
                    _route!.id,
                    'load',
                  ),
                  pendingUnload: SpbUploadQueue.instance.isPending(
                    _route!.id,
                    'unload',
                  ),
                  onOpen: () => _open(DriverRouteScreen(matrixId: _route!.id)),
                  onUpload: _uploadSpb,
                )
              else if (isDriver)
                _KmHomeCard(
                  driver: _data?.driver,
                  info: _driverInfo,
                  brand: brand,
                  region: employee?.regionName,
                  spbComplete: routeSpbComplete,
                  onOpen: () => _open(const DriverKpiScreen()),
                )
              else
                _AttendanceCard(
                  attendance: _data?.attendance,
                  shift: _data?.shift,
                  onOpen: () => _openTab('Absensi'),
                ),
              const SizedBox(height: 18),
              _Shortcuts(
                isDriver: isDriver,
                isCoordinator: _data?.employee?.isFieldCoordinator ?? false,
                hasMembers: (_data?.teamCount ?? 0) > 0,
                assetCount: _data?.assetCount ?? 0,
                onShift: () => _showShift(_data?.shift),
                onHistory: () => _open(const AttendanceHistoryScreen()),
                onAssets: () => _open(const AssetsScreen()),
                onRequests: () => _open(const PengajuanScreen()),
                onLeave: () => _open(const LeaveScreen()),
                onApproval: approval.hasAccess
                    ? () => _open(
                        ApprovalScreen(
                          role: _data?.role ?? 'staff',
                          companyId: _data?.companyId,
                        ),
                      )
                    : null,
                onMore: _openLauncher,
                onComplaint: () => _open(const ComplaintScreen()),
                onFinance: () => _open(const DriverFinanceScreen()),
                onOnboarding: () => _open(const OnboardingFlowScreen()),
                onKmInput: () => _open(const CoordinatorInputScreen()),
                onStructure: () => _open(const StrukturScreen()),
                onMembers: () =>
                    _open(const EmployeesDirectoryScreen(showBack: true)),
                onCompanyInfo: () => _open(const CompanyInfoScreen()),
              ),
              const SizedBox(height: 22),
              _Announcements(
                items: _data?.announcements ?? const <HomeAnnouncement>[],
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

  Future<void> _showShift(HomeShift? shift) async {
    if (shift == null) {
      await _info(
        'Shift kerja',
        'Belum ada shift yang ditetapkan untuk akun ini. Hubungi HRD agar jadwal shift '
            'dan titik absensi dipasang.',
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => _Sheet(
        title: shift.name,
        subtitle: shift.todayStart == null
            ? 'Hari ini bukan hari kerja shift ini.'
            : 'Hari ini ${shift.todayStart}–${shift.todayEnd}.',
        children: shift.days
            .map(
              (HomeShiftDay day) => _SheetRow(
                icon: day.workDay
                    ? Icons.check_circle_rounded
                    : Icons.remove_circle_outline,
                title: day.label,
                detail: day.workDay
                    ? '${day.start ?? '—'} – ${day.end ?? '—'}'
                    : 'Libur',
                tone: day.workDay
                    ? StarsPalette.present
                    : StarsPalette.inkFaint,
              ),
            )
            .toList(),
      ),
    );
  }

  /// Launchpad gaya macOS: semua menu (termasuk pintasan beranda) tampil
  /// dalam satu layar penuh, bukan layer bottom sheet.
  Future<void> _openLauncher(List<_ShortcutData> shortcuts) async {
    final AppState state = AppScope.of(context);
    final bool isDriver =
        _data?.employee?.isDriver ?? state.role == AppRole.supir;
    final bool isCoordinator = _data?.employee?.isFieldCoordinator ?? false;
    final ApprovalAccess approval = ApprovalAccess(_data?.role ?? 'staff');
    final List<_ShortcutData> primary = isDriver
        ? <_ShortcutData>[
            _ShortcutData(
              Icons.home_rounded,
              'Beranda',
              () => _openTab('Beranda'),
              _tintBlue,
              StarsPalette.primary,
            ),
            _ShortcutData(
              Icons.history_rounded,
              'Histori',
              () => _openTab('Histori'),
              _tintPurple,
              StarsPalette.secondary,
            ),
            _ShortcutData(
              Icons.insights_rounded,
              'KPI',
              () => _openTab('KPI'),
              _tintGreen,
              StarsPalette.present,
            ),
            _ShortcutData(
              Icons.person_rounded,
              'Profil',
              () => _openTab('Profil'),
              _tintGray,
              StarsPalette.inkMuted,
            ),
          ]
        : <_ShortcutData>[
            _ShortcutData(
              Icons.home_rounded,
              'Beranda',
              () => _openTab('Beranda'),
              _tintBlue,
              StarsPalette.primary,
            ),
            _ShortcutData(
              Icons.work_rounded,
              'Job',
              () => _openTab('Job'),
              _tintPurple,
              StarsPalette.secondary,
            ),
            _ShortcutData(
              Icons.my_location_rounded,
              'Absensi',
              () => _openTab('Absensi'),
              _tintGreen,
              StarsPalette.present,
            ),
            _ShortcutData(
              Icons.insights_rounded,
              'KPI',
              () => _openTab('KPI'),
              _tintAmber,
              StarsPalette.late,
            ),
            _ShortcutData(
              Icons.person_rounded,
              'Profil',
              () => _openTab('Profil'),
              _tintGray,
              StarsPalette.inkMuted,
            ),
          ];
    // Menu sekunder: operasional → kepegawaian → perusahaan.
    final List<_ShortcutData> extras = <_ShortcutData>[
      if ((_data?.teamCount ?? 0) > 0)
        _ShortcutData(
          Icons.groups_2_rounded,
          'Tim saya',
          () => _open(const TeamScreen()),
          _tintPurple,
          StarsPalette.secondary,
        ),
      if (approval.hasAccess)
        _ShortcutData(
          Icons.task_alt_rounded,
          'Approval',
          () => _open(
            ApprovalScreen(
              role: _data?.role ?? 'staff',
              companyId: _data?.companyId,
            ),
          ),
          _tintBlue,
          StarsPalette.primary,
        ),
      if (isCoordinator)
        _ShortcutData(
          Icons.list_alt_rounded,
          'Input Koord.',
          () => _open(const CoordinatorInputScreen()),
          _tintPurple,
          StarsPalette.secondary,
        ),
      _ShortcutData(
        Icons.account_tree_rounded,
        'Struktur',
        () => _open(const StrukturScreen()),
        _tintPurple,
        StarsPalette.secondary,
      ),
      if ((_data?.teamCount ?? 0) > 0)
        _ShortcutData(
          Icons.groups_rounded,
          'Anggota',
          () => _open(const EmployeesDirectoryScreen(showBack: true)),
          _tintGray,
          StarsPalette.inkMuted,
        ),
      _ShortcutData(
        Icons.apartment_rounded,
        'Perusahaan',
        () => _open(const CompanyInfoScreen()),
        _tintPurple,
        StarsPalette.secondary,
      ),
      _ShortcutData(
        Icons.auto_stories_rounded,
        'LMS',
        () => _open(const LmsScreen()),
        _tintBlue,
        StarsPalette.primary,
      ),
      _ShortcutData(
        Icons.how_to_reg_rounded,
        'Onboarding',
        () => _open(const OnboardingFlowScreen()),
        _tintAmber,
        StarsPalette.late,
      ),
      _ShortcutData(
        Icons.feedback_rounded,
        'Aduan',
        () => _open(const ComplaintScreen()),
        _tintAmber,
        StarsPalette.late,
      ),
      // Cerminan panel "Notifikasi Send" di dashboard web: hanya admin sistem
      // dan admin operasional yang melihat pintasan ini.
      if (canSendBroadcasts(_data?.role ?? ''))
        _ShortcutData(
          Icons.notifications_active_rounded,
          'Notifikasi Send',
          () => _open(const NotificationSendScreen()),
          _tintBlue,
          StarsPalette.primary,
        ),
    ];
    final Set<String> seen = <String>{};
    final List<_ShortcutData> items = <_ShortcutData>[
      for (final _ShortcutData item in <_ShortcutData>[
        ...primary,
        ...shortcuts,
        ...extras,
      ])
        if (seen.add(item.label)) item,
    ];
    await Navigator.of(context).push<void>(_LauncherRoute(items: items));
  }

  Future<void> _info(String title, String body) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => _Sheet(
        title: title,
        subtitle: body,
        children: <Widget>[
          _SheetAction(
            icon: Icons.check_rounded,
            title: 'Mengerti',
            detail: 'Tutup informasi',
            onTap: () => Navigator.of(sheetContext).pop(),
          ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({
    required this.greeting,
    required this.name,
    required this.workspace,
    required this.initials,
    this.photoKey,
  });

  final String greeting;
  final String name;
  final String workspace;
  final String initials;
  final String? photoKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(greeting.toUpperCase(), style: StarsText.overline),
              const SizedBox(height: 5),
              Text(name, style: StarsText.display.copyWith(fontSize: 24)),
              const SizedBox(height: 4),
              Text(workspace, style: StarsText.body.copyWith(fontSize: 12)),
            ],
          ),
        ),
        ProfileAvatar(
          initials: initials,
          photoKey: photoKey,
          size: 46,
          circle: true,
        ),
      ],
    );
  }
}

class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard({
    required this.attendance,
    required this.shift,
    required this.onOpen,
  });

  final HomeAttendance? attendance;
  final HomeShift? shift;
  final VoidCallback onOpen;

  String _time(DateTime? value) {
    if (value == null) return '—';
    return '${value.hour.toString().padLeft(2, '0')}.${value.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final HomeAttendance? row = attendance;
    final bool hasIn = row?.hasClockIn ?? false;
    final bool hasOut = row?.hasClockOut ?? false;
    final String title = !hasIn
        ? 'Belum presensi hari ini'
        : hasOut
        ? 'Presensi selesai'
        : 'Sudah masuk, belum keluar';
    final String subtitle = hasIn
        ? 'Masuk ${_time(row?.clockInAt)}${hasOut ? ' · Pulang ${_time(row?.clockOutAt)}' : ''}'
        : 'Clock in dengan verifikasi wajah dan lokasi kerja.';
    final String action = !hasIn
        ? 'Clock In'
        : hasOut
        ? 'Lihat presensi'
        : 'Clock Out';
    final HomeShift? activeShift = shift;
    final String shiftText = activeShift?.todayStart != null
        ? '${activeShift!.name} · ${activeShift.todayStart}–${activeShift.todayEnd}'
        : 'Belum ada shift hari ini';

    return StarsCard(
      radius: 22,
      padding: const EdgeInsets.all(18),
      gradient: StarsPalette.origamiSoft,
      borderGradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Colors.white, Color(0xFFDCE7FF)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusBadge(
                label: row?.status ?? 'PRESENSI',
                color: hasIn ? StarsPalette.present : StarsPalette.primary,
                dense: true,
              ),
              const Spacer(),
              const Icon(Icons.location_on_rounded, size: 13),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  shiftText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StarsText.label.copyWith(fontSize: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(title, style: StarsText.headline.copyWith(fontSize: 19)),
          const SizedBox(height: 5),
          Text(subtitle, style: StarsText.body.copyWith(fontSize: 12)),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: _TimeBox(label: 'Masuk', value: _time(row?.clockInAt)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _TimeBox(label: 'Pulang', value: _time(row?.clockOutAt)),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ChromeButton(
                  label: action,
                  icon: Icons.fingerprint_rounded,
                  onPressed: onOpen,
                  height: 46,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Column(
        children: <Widget>[
          Text(
            label.toUpperCase(),
            style: StarsText.overline.copyWith(
              fontSize: 8,
              color: StarsPalette.inkFaint,
            ),
          ),
          const SizedBox(height: 2),
          Text(value, style: StarsText.mono.copyWith(fontSize: 12)),
        ],
      ),
    );
  }
}

/// Kartu beranda supir saat unit belum punya KM/rute aktif — atau setelah
/// SPB muat & bongkar lengkap: memakai kartu tier yang sama dengan tab KPI.
class _KmHomeCard extends StatelessWidget {
  const _KmHomeCard({
    required this.driver,
    required this.info,
    required this.spbComplete,
    required this.onOpen,
    this.brand,
    this.region,
  });

  final HomeDriver? driver;
  final CompanyInfo? info;

  /// Palet perusahaan untuk kartu origami (primary/secondary).
  final CompanyBrand? brand;

  /// Wilayah supir; target 6.000/7.000 km dihitung dari nama wilayah bila
  /// server belum mengirim target unit.
  final String? region;

  /// True bila kartu kembali tampil karena SPB muat & bongkar sudah lengkap.
  final bool spbComplete;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final InfoKm? km = info?.km;
    final bool hasData = driver != null || km != null;
    if (!hasData) {
      return StarsCard(
        radius: 22,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('TIER PERJALANAN', style: StarsText.overline),
            const SizedBox(height: 8),
            Text(
              'Belum ada KM tercatat. Capaian muncul setelah koordinator '
              'mengisi matriks KM untuk Anda.',
              style: StarsText.body.copyWith(fontSize: 12, height: 1.5),
            ),
          ],
        ),
      );
    }
    final double kmMonth = km?.kmMonth ?? driver?.kmMonth ?? 0;
    final String tier = (km?.tier ?? driver?.tier ?? 'bronze').toLowerCase();
    final int trips = km?.tripsMonth ?? driver?.tripsMonth ?? 0;
    final double silverKm = km?.silverKm ?? driver?.silverKm ?? kDriverSilverKm;
    final double goldKm = km?.goldKm ?? driver?.goldKm ?? kDriverGoldKm;
    final double? nextKm =
        driver?.nextKm ??
        switch (tier) {
          'gold' => null,
          'silver' => goldKm,
          _ => silverKm,
        };
    final double kmToNext =
        driver?.kmToNext ??
        (nextKm == null ? 0 : (nextKm - kmMonth).clamp(0.0, nextKm).toDouble());
    final DriverMonthSummary month = DriverMonthSummary(
      period: '',
      km: kmMonth,
      trips: trips,
      wage: 0,
      tier: tier,
      nextKm: nextKm,
      kmToNext: kmToNext,
      silverKm: silverKm,
      goldKm: goldKm,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DriverTierCard(
          month: month,
          unitPlate: info?.unitPlate,
          targetKm: km?.targetKm,
          region: km?.region ?? info?.employeeRegion ?? region,
          brand: brand,
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                spbComplete
                    ? 'SPB muat & bongkar lengkap. Kartu ini kembali tampil '
                          'sampai DO berikutnya masuk.'
                    : 'Belum ada KM/rute aktif. Peta & rute hanya tampil '
                          'setelah rute diisi koordinator.',
                style: StarsText.label.copyWith(
                  fontSize: 10.5,
                  height: 1.45,
                  color: StarsPalette.inkMuted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: onOpen, child: const Text('KPI supir')),
          ],
        ),
      ],
    );
  }
}

/// Kartu beranda supir saat DO/rute aktif: peta & rute yang diterima dari
/// DO/matriks KM, lengkap dengan tombol unggah SPB muat & bongkar. Menggantikan
/// [_KmHomeCard] selama rute masih dipegang.
class _RouteHomeCard extends StatelessWidget {
  const _RouteHomeCard({
    required this.route,
    required this.busy,
    required this.onOpen,
    required this.onUpload,
    this.cachedAt,
    this.pendingLoad = false,
    this.pendingUnload = false,
  });

  final DriverRoute? route;
  final bool busy;
  final VoidCallback? onOpen;
  final void Function(String slot) onUpload;

  /// Terisi bila kartu memakai rute tersimpan karena server tidak terjangkau.
  final DateTime? cachedAt;

  /// Bukti sudah dipindai tetapi menunggu sinyal untuk diunggah.
  final bool pendingLoad;
  final bool pendingUnload;

  static LatLng _center(DriverRoute data) {
    if (data.hasOrigin && data.hasDestination) {
      return LatLng(
        (data.originLat! + data.destinationLat!) / 2,
        (data.originLng! + data.destinationLng!) / 2,
      );
    }
    if (data.hasOrigin) return LatLng(data.originLat!, data.originLng!);
    if (data.hasDestination) {
      return LatLng(data.destinationLat!, data.destinationLng!);
    }
    return const LatLng(-0.5, 102);
  }

  @override
  Widget build(BuildContext context) {
    final DriverRoute? data = route;
    return StarsCard(
      radius: 22,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.alt_route_rounded,
                  size: 18,
                  color: StarsPalette.primary,
                ),
                const SizedBox(width: 8),
                const Text('MAP & RUTE', style: StarsText.overline),
                const Spacer(),
                StatusBadge(
                  label: data == null
                      ? 'Belum ada rute'
                      : data.displayStatusLabel,
                  color: data == null || data.isStandby
                      ? StarsPalette.inkMuted
                      : (data.status == 'assigned'
                            ? StarsPalette.present
                            : StarsPalette.late),
                  dense: true,
                ),
              ],
            ),
          ),
          if (data == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              child: Text(
                'Rute muncul di sini setelah koordinator menyimpan status KM '
                'atau Anda menerima DO.',
                style: StarsText.body.copyWith(fontSize: 12, height: 1.5),
              ),
            )
          else ...<Widget>[
            GestureDetector(
              onTap: onOpen,
              child: SizedBox(
                height: 168,
                child: Stack(
                  children: <Widget>[
                    if (data.hasOrigin || data.hasDestination)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: FlutterMap(
                            options: MapOptions(
                              initialCenter: _center(data),
                              initialZoom: data.hasOrigin && data.hasDestination
                                  ? 7.2
                                  : 11,
                              interactionOptions: const InteractionOptions(
                                flags: InteractiveFlag.none,
                              ),
                            ),
                            children: <Widget>[
                              TileLayer(
                                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName: 'com.stars.raihanrivana',
                              ),
                              if (data.hasOrigin && data.hasDestination)
                                PolylineLayer(
                                  polylines: <Polyline<Object>>[
                                    Polyline<Object>(
                                      points: <LatLng>[
                                        LatLng(
                                          data.originLat!,
                                          data.originLng!,
                                        ),
                                        LatLng(
                                          data.destinationLat!,
                                          data.destinationLng!,
                                        ),
                                      ],
                                      strokeWidth: 4,
                                      color: StarsPalette.primary,
                                    ),
                                  ],
                                ),
                              MarkerLayer(
                                markers: <Marker>[
                                  if (data.hasOrigin)
                                    Marker(
                                      point: LatLng(
                                        data.originLat!,
                                        data.originLng!,
                                      ),
                                      width: 32,
                                      height: 32,
                                      child: const _RoutePin(
                                        icon: Icons.storefront_rounded,
                                        color: StarsPalette.primary,
                                      ),
                                    ),
                                  if (data.hasDestination)
                                    Marker(
                                      point: LatLng(
                                        data.destinationLat!,
                                        data.destinationLng!,
                                      ),
                                      width: 32,
                                      height: 32,
                                      child: const _RoutePin(
                                        icon: Icons.location_on_rounded,
                                        color: StarsPalette.absent,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      const ColoredBox(
                        color: StarsPalette.surfaceSunken,
                        child: Center(
                          child: Text(
                            'Titik peta belum tersedia',
                            style: StarsText.label,
                          ),
                        ),
                      ),
                    Positioned(
                      left: 8,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '© OpenStreetMap',
                          style: StarsText.label.copyWith(
                            fontSize: 8.5,
                            color: StarsPalette.inkFaint,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    data.routeCode ?? 'Rute',
                    style: StarsText.title.copyWith(fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                  if (data.km != null)
                    Text(
                      '· ${data.km!.toStringAsFixed(0)} km',
                      style: StarsText.body.copyWith(fontSize: 11.5),
                    ),
                  const Spacer(),
                  if (data.unitPlate != null)
                    Text(
                      data.unitPlate!,
                      style: StarsText.mono.copyWith(
                        fontSize: 10,
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
              child: Text(
                data.destinationLabel ?? data.customer ?? 'Tujuan belum diisi',
                style: StarsText.body.copyWith(
                  fontSize: 11.5,
                  color: StarsPalette.inkMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (cachedAt != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.history_rounded,
                      size: 13,
                      color: StarsPalette.late,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Rute tersimpan · ${formatClockWib(cachedAt!)} WIB',
                        style: StarsText.label.copyWith(
                          fontSize: 10,
                          color: StarsPalette.late,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _spbButton(
                      'load',
                      'SPB muat',
                      data.spbLoad,
                      pendingLoad,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _spbButton(
                      'unload',
                      'SPB bongkar',
                      data.spbUnload,
                      pendingUnload,
                    ),
                  ),
                ],
              ),
            ),
            if (pendingLoad || pendingUnload)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.cloud_off_rounded,
                      size: 13,
                      color: StarsPalette.late,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Bukti SPB tersimpan dan menunggu sinyal. Akan '
                        'diunggah otomatis saat online.',
                        style: StarsText.label.copyWith(
                          fontSize: 10,
                          height: 1.4,
                          color: StarsPalette.late,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (data.spbLoad || data.spbUnload)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
                child: Text(
                  'SPB yang sudah diunggah terkunci dan tidak bisa diganti '
                  'dari aplikasi.',
                  style: StarsText.label.copyWith(
                    fontSize: 10,
                    height: 1.4,
                    color: StarsPalette.inkMuted,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 12, 8),
              child: Row(
                children: <Widget>[
                  TextButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(Icons.map_outlined, size: 16),
                    label: const Text('Detail rute'),
                  ),
                  const Spacer(),
                  if (busy)
                    const Padding(
                      padding: EdgeInsets.only(right: 10),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  Text(
                    'SPB per slot',
                    style: StarsText.label.copyWith(
                      fontSize: 9.5,
                      color: StarsPalette.inkFaint,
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

  Widget _spbButton(String slot, String label, bool done, bool pending) {
    // Satu SPB satu unggahan: slot yang sudah berisi bukti atau sedang
    // menunggu sinyal dikunci.
    final VoidCallback? onPressed = busy || done || pending
        ? null
        : () => onUpload(slot);
    final IconData icon = pending
        ? Icons.cloud_off_rounded
        : done
        ? Icons.check_circle_rounded
        : Icons.upload_file_rounded;
    final String text = pending
        ? '$label menunggu'
        : done
        ? '$label terunggah'
        : 'Upload $label';
    final Widget child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(icon, size: 15),
        const SizedBox(width: 6),
        Flexible(child: Text(text, overflow: TextOverflow.ellipsis)),
      ],
    );
    if (done || pending) {
      return OutlinedButton(onPressed: onPressed, child: child);
    }
    return FilledButton.tonal(onPressed: onPressed, child: child);
  }
}

class _RoutePin extends StatelessWidget {
  const _RoutePin({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
      ),
      child: Icon(icon, size: 15, color: color),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({
    required this.isDriver,
    required this.isCoordinator,
    required this.hasMembers,
    required this.assetCount,
    required this.onShift,
    required this.onHistory,
    required this.onAssets,
    required this.onRequests,
    required this.onLeave,
    required this.onMore,
    required this.onComplaint,
    required this.onFinance,
    required this.onOnboarding,
    required this.onKmInput,
    required this.onStructure,
    required this.onMembers,
    required this.onCompanyInfo,
    this.onApproval,
  });

  final bool isDriver;
  final bool isCoordinator;

  /// Hanya akun yang punya anggota (kepala departemen/atasan) yang melihat
  /// pintasan Anggota.
  final bool hasMembers;
  final int assetCount;
  final VoidCallback onShift;
  final VoidCallback onHistory;
  final VoidCallback onAssets;
  final VoidCallback onRequests;
  final VoidCallback onLeave;
  final void Function(List<_ShortcutData> items) onMore;
  final VoidCallback onComplaint;
  final VoidCallback onFinance;
  final VoidCallback onOnboarding;
  final VoidCallback onKmInput;
  final VoidCallback onStructure;
  final VoidCallback onMembers;
  final VoidCallback onCompanyInfo;

  /// Hanya terisi untuk akun di atas karyawan (punya antrean approval).
  final VoidCallback? onApproval;

  @override
  Widget build(BuildContext context) {
    // Supir: lima menu satu baris; karyawan: empat kolom per baris.
    final List<_ShortcutData> base = isDriver
        ? <_ShortcutData>[
            _ShortcutData(
              Icons.feedback_rounded,
              'Aduan',
              onComplaint,
              _tintAmber,
              StarsPalette.late,
            ),
            _ShortcutData(
              Icons.how_to_reg_rounded,
              'Onboarding',
              onOnboarding,
              _tintPurple,
              StarsPalette.secondary,
            ),
            _ShortcutData(
              Icons.inventory_2_rounded,
              'Aset',
              onAssets,
              _tintAmber,
              StarsPalette.late,
              badge: assetCount,
            ),
            _ShortcutData(
              Icons.apartment_rounded,
              'Perusahaan',
              onCompanyInfo,
              _tintPurple,
              StarsPalette.secondary,
            ),
            _ShortcutData(
              Icons.account_balance_wallet_rounded,
              'Tabungan',
              onFinance,
              _tintGreen,
              StarsPalette.present,
            ),
          ]
        : <_ShortcutData>[
            _ShortcutData(
              Icons.schedule_rounded,
              'Shift',
              onShift,
              _tintGreen,
              StarsPalette.present,
            ),
            _ShortcutData(
              Icons.event_available_rounded,
              'Kehadiran',
              onHistory,
              _tintGreen,
              StarsPalette.present,
            ),
            _ShortcutData(
              Icons.beach_access_rounded,
              'Cuti',
              onLeave,
              _tintGreen,
              StarsPalette.present,
            ),
            _ShortcutData(
              Icons.assignment_rounded,
              'Pengajuan',
              onRequests,
              _tintBlue,
              StarsPalette.primary,
            ),
            _ShortcutData(
              Icons.inventory_2_rounded,
              'Aset',
              onAssets,
              _tintAmber,
              StarsPalette.late,
              badge: assetCount,
            ),
            if (onApproval != null)
              _ShortcutData(
                Icons.task_alt_rounded,
                'Approval',
                onApproval!,
                _tintBlue,
                StarsPalette.primary,
              )
            else if (isCoordinator)
              _ShortcutData(
                Icons.list_alt_rounded,
                'Input Koord.',
                onKmInput,
                _tintPurple,
                StarsPalette.secondary,
              )
            else
              _ShortcutData(
                Icons.account_tree_rounded,
                'Struktur',
                onStructure,
                _tintPurple,
                StarsPalette.secondary,
              ),
            if (hasMembers)
              _ShortcutData(
                Icons.groups_rounded,
                'Anggota',
                onMembers,
                _tintGray,
                StarsPalette.inkMuted,
              ),
          ];

    final List<_ShortcutData> items = <_ShortcutData>[
      ...base,
      if (!isDriver)
        _ShortcutData(
          Icons.apps_rounded,
          'Lainnya',
          () => onMore(base),
          _tintGray,
          StarsPalette.inkMuted,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('PINTASAN', style: StarsText.overline.copyWith(fontSize: 9.5)),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // Supir lima menu satu baris; karyawan empat kolom.
            final int columns = isDriver ? 5 : 4;
            final double width =
                (constraints.maxWidth - (columns - 1) * 10) / columns;
            return Wrap(
              spacing: 10,
              runSpacing: 12,
              children: items
                  .map(
                    (_ShortcutData item) => SizedBox(
                      width: width,
                      child: _ShortcutTile(data: item),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _ShortcutData {
  const _ShortcutData(
    this.icon,
    this.label,
    this.onTap,
    this.tint,
    this.iconColor, {
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color tint;
  final Color iconColor;
  final int badge;
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.data});

  final _ShortcutData data;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: data.onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: data.tint,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.white),
                ),
                child: Icon(data.icon, size: 21, color: data.iconColor),
              ),
              if (data.badge > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: StarsPalette.primary,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      data.badge > 99 ? '99+' : '${data.badge}',
                      style: StarsText.label.copyWith(
                        fontSize: 8.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            data.label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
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

class _Announcements extends StatelessWidget {
  const _Announcements({required this.items});

  final List<HomeAnnouncement> items;

  String _date(DateTime? value) {
    if (value == null) return '';
    const List<String> months = <String>[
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
    return '${value.day} ${months[value.month - 1]} ${value.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'PENGUMUMAN',
                style: StarsText.overline.copyWith(fontSize: 9.5),
              ),
            ),
            if (items.isNotEmpty)
              StatusBadge(
                label: '${items.length} baru',
                color: StarsPalette.primary,
                dense: true,
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          StarsCard(
            radius: 16,
            padding: const EdgeInsets.all(16),
            child: Text(
              'Belum ada pengumuman perusahaan.',
              style: StarsText.body.copyWith(fontSize: 12),
            ),
          )
        else
          ...items.map(
            (HomeAnnouncement item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: StarsCard(
                radius: 16,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.campaign_rounded,
                          size: 14,
                          color: StarsPalette.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StarsText.title.copyWith(fontSize: 12.5),
                          ),
                        ),
                        if (item.publishedAt != null)
                          Text(
                            _date(item.publishedAt),
                            style: StarsText.label.copyWith(
                              fontSize: 9.5,
                              color: StarsPalette.inkFaint,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.body.copyWith(
                        fontSize: 11.5,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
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
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: StarsPalette.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.fromBorderSide(
          BorderSide(color: StarsPalette.borderStrong),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        22 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: StarsPalette.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(title, style: StarsText.headline.copyWith(fontSize: 18)),
          const SizedBox(height: 5),
          Text(subtitle, style: StarsText.body.copyWith(fontSize: 12)),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.tone,
  });

  final IconData icon;
  final String title;
  final String detail;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: tone),
          const SizedBox(width: 8),
          SizedBox(
            width: 78,
            child: Text(title, style: StarsText.title.copyWith(fontSize: 12)),
          ),
          Expanded(
            child: Text(detail, style: StarsText.body.copyWith(fontSize: 11.5)),
          ),
        ],
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  const _SheetAction({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Row(
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: StarsPalette.surfaceSunken,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: StarsPalette.border),
              ),
              child: Icon(icon, size: 16, color: StarsPalette.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: StarsText.title.copyWith(fontSize: 12.5)),
                  Text(detail, style: StarsText.body.copyWith(fontSize: 10.5)),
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

/// Rute layar penuh bergaya Launchpad: memudar dan membesar dari tengah.
class _LauncherRoute extends PageRouteBuilder<void> {
  _LauncherRoute({required List<_ShortcutData> items})
    : super(
        opaque: false,
        barrierColor: Colors.black.withValues(alpha: 0.25),
        barrierDismissible: true,
        transitionDuration: const Duration(milliseconds: 240),
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (_, _, _) => _Launcher(items: items),
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) {
          final CurvedAnimation curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
              child: child,
            ),
          );
        },
      );
}

/// Grid semua menu, tampil penuh seperti Launchpad macOS.
class _Launcher extends StatefulWidget {
  const _Launcher({required this.items});

  final List<_ShortcutData> items;

  @override
  State<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<_Launcher> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String query = _query.trim().toLowerCase();
    final List<_ShortcutData> items = query.isEmpty
        ? widget.items
        : widget.items
              .where(
                (_ShortcutData item) =>
                    item.label.toLowerCase().contains(query),
              )
              .toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
          child: Container(
            color: const Color(0xFFEDF2FA).withValues(alpha: 0.96),
            child: SafeArea(
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'SEMUA MENU',
                                style: StarsText.overline.copyWith(
                                  fontSize: 9.5,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'Launchpad',
                                style: StarsText.display.copyWith(fontSize: 26),
                              ),
                            ],
                          ),
                        ),
                        GhostIconButton(
                          icon: Icons.close_rounded,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: StarsPalette.border),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.search_rounded,
                            size: 18,
                            color: StarsPalette.inkFaint,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _search,
                              onChanged: (String value) =>
                                  setState(() => _query = value),
                              style: StarsText.body.copyWith(
                                fontSize: 13,
                                color: StarsPalette.ink,
                              ),
                              cursorColor: StarsPalette.primary,
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                                hintText: 'Cari menu...',
                                hintStyle: StarsText.body.copyWith(
                                  fontSize: 13,
                                  color: StarsPalette.inkFaint,
                                ),
                              ),
                            ),
                          ),
                          if (_query.isNotEmpty)
                            GestureDetector(
                              onTap: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                              behavior: HitTestBehavior.opaque,
                              child: const Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: StarsPalette.inkFaint,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Text(
                              'Menu tidak ditemukan.',
                              style: StarsText.body.copyWith(fontSize: 12.5),
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 4,
                                  mainAxisSpacing: 16,
                                  crossAxisSpacing: 10,
                                  mainAxisExtent: 96,
                                ),
                            itemCount: items.length,
                            itemBuilder: (BuildContext context, int index) =>
                                _LauncherTile(data: items[index]),
                          ),
                  ),
                  Text(
                    'Ketuk ikon untuk membuka menu.',
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LauncherTile extends StatelessWidget {
  const _LauncherTile({required this.data});

  final _ShortcutData data;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final VoidCallback action = data.onTap;
        Navigator.of(context).pop();
        WidgetsBinding.instance.addPostFrameCallback((_) => action());
      },
      child: Column(
        children: <Widget>[
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: data.tint,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: StarsPalette.chromeMid.withValues(alpha: 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(data.icon, size: 23, color: data.iconColor),
          ),
          const SizedBox(height: 7),
          Text(
            data.label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: StarsText.label.copyWith(
              fontSize: 10,
              color: StarsPalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
