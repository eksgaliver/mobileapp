import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;

import '../core/app_identity.dart';
import '../core/api_config.dart';
import '../core/app_preferences.dart';
import '../core/app_role.dart';
import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/app_update.dart';
import '../core/auth_service.dart';
import '../core/company_brand.dart';
import '../core/connectivity_service.dart';
import '../core/notification_line.dart';
import '../core/notification_line_background.dart';
import '../core/notification_admin.dart';
import '../core/profile_photo.dart';
import '../core/profile_request.dart';
import '../core/server_health.dart';
import '../core/spb_upload_queue.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import '../widgets/company_logo.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/workspace_switcher.dart';
import 'change_password_screen.dart';
import 'document_scanner_screen.dart';
import 'edit_profile_screen.dart';
import 'location_timeline_screen.dart';
import 'login_screen.dart';
import 'nfc_screen.dart';
import 'notification_send_screen.dart';
import 'server_picker.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.embedded = false});

  /// Embedded screens are hosted directly by the shell tab instead of a route.
  final bool embedded;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with ConnectionRecovery<SettingsScreen>, WidgetsBindingObserver {
  bool _haptics = AppPreferences.instance.hapticsEnabled;
  MyProfile? _profile;
  ProfileChange? _profileChange;

  /// Peran akun backend; menu Notifikasi Send hanya untuk admin/opr admin.
  String _accountRole = '';
  bool _roleLoaded = false;

  /// Cek `/health` server aktif untuk badge status (bukan badge statis).
  late Future<ServerHealth> _serverHealth;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _serverHealth = checkServerHealth(ApiConfig.baseUrl);
    _loadProfile();
    _loadAccountRole();
    CompanyBrandStore.instance.addListener(_onBrandChanged);
    // Deteksi versi terbaru dari Play Store (in-app update).
    AppUpdateService.instance.addListener(_onUpdateChanged);
    AppUpdateService.instance.refresh();
  }

  void _onUpdateChanged() {
    if (mounted) setState(() {});
  }

  /// Kembali dari background: muat ulang profil agar foto yang baru disetujui
  /// HRD langsung tampil tanpa perlu keluar-masuk akun.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadProfile();
      AppUpdateService.instance.refresh();
    }
  }

  void _onBrandChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    CompanyBrandStore.instance.removeListener(_onBrandChanged);
    AppUpdateService.instance.removeListener(_onUpdateChanged);
    super.dispose();
  }

  /// Sinyal pulih: cek ulang /health server dan muat ulang profil.
  @override
  void onConnectionRestored() {
    setState(() => _serverHealth = checkServerHealth(ApiConfig.baseUrl));
    _loadProfile();
    _loadAccountRole();
  }

  /// Peran dari `/mobile/home`, dipakai menyembunyikan menu khusus admin.
  /// Super admin tidak butuh panggilan itu: perannya sudah ikut sesi.
  Future<void> _loadAccountRole() async {
    final String sessionRole = AppScope.read(context).accountRole;
    if (sessionRole.isNotEmpty) {
      setState(() {
        _accountRole = sessionRole;
        _roleLoaded = true;
      });
      return;
    }
    try {
      final String role = await fetchAccountRole();
      if (!mounted) return;
      setState(() {
        _accountRole = role;
        _roleLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _roleLoaded = true);
    }
  }

  /// Foto & nama dari profil karyawan (sumber yang sama dengan edit profil).
  Future<void> _loadProfile() async {
    try {
      final MyProfileBundle bundle = await fetchMyProfile();
      if (!mounted) return;
      setState(() {
        _profile = bundle.profile;
        _profileChange = bundle.latest;
      });
    } catch (_) {
      // Profil gagal dimuat: avatar tetap memakai inisial.
    }
  }

  Future<void> _refreshProfile() async {
    setState(() => _serverHealth = checkServerHealth(ApiConfig.baseUrl));
    await Future.wait(<Future<void>>[_loadProfile(), _loadAccountRole()]);
  }

  Future<void> _openEditProfile({bool focusPhoto = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditProfileScreen(focusPhoto: focusPhoto),
      ),
    );
    if (mounted) await _loadProfile();
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);

    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _refreshProfile,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                18,
                8,
                18,
                widget.embedded ? 132 : 40,
              ),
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
                          Text(
                            widget.embedded ? 'PROFIL' : 'PENGATURAN',
                            style: StarsText.overline,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.embedded
                                ? 'Akun & preferensi'
                                : 'Preferensi',
                            style: StarsText.display.copyWith(
                              fontSize: widget.embedded ? 26 : 30,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _ProfileCard(
                  name: _profile?.fullName ?? state.signedInAs,
                  role: state.role,
                  photoKey: _profile?.photo,
                  change: _profileChange,
                  onChangePhoto: () => _openEditProfile(focusPhoto: true),
                  brand: CompanyBrandStore.instance.brand,
                ),
                if (state.canSwitchWorkspace) ...<Widget>[
                  const SizedBox(height: 24),
                  const SectionHeader(
                    title: 'Ganti workspace',
                    eyebrow: 'Akun super admin',
                  ),
                  const WorkspaceSwitcherCard(),
                  const SizedBox(height: 8),
                  Text(
                    'Satu akun untuk tiga tampilan. Workspace super admin '
                    'tidak menampilkan presensi, KPI, dan job desk.',
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      height: 1.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                const SectionHeader(title: 'Umum'),
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.symmetric(
                    vertical: 2,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: <Widget>[
                      _SettingRow(
                        icon: Icons.manage_accounts_rounded,
                        title: 'Edit profil & foto',
                        subtitle: 'Nama panggilan, telepon, alamat, foto — lewat approval HRD',
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: StarsPalette.inkFaint,
                        ),
                        onTap: () async {
                          await _openEditProfile();
                        },
                      ),
                      if (state.role != AppRole.superAdmin) ...<Widget>[
                        const Hairline(),
                        _SettingRow(
                          icon: Icons.timeline_rounded,
                          title: 'Linimasa lokasi',
                          subtitle: 'Otomatis tiap 7 detik · status di dalam/di luar radius',
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: StarsPalette.inkFaint,
                          ),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const LocationTimelineScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                      const Hairline(),
                      _SettingRow(
                        icon: Icons.lock_reset_rounded,
                        title: 'Ganti kata sandi',
                        subtitle: 'Minimal 8 karakter, berbeda dari sandi lama',
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: StarsPalette.inkFaint,
                        ),
                        onTap: () async {
                          final bool? changed = await Navigator.of(context)
                              .push<bool>(
                                MaterialPageRoute<bool>(
                                  builder: (_) => ChangePasswordScreen(
                                    identity: state.signedInAs,
                                  ),
                                ),
                              );
                          if (changed != true || !context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Sandi baru aktif. Gunakan pada login berikutnya.',
                                ),
                              ),
                            );
                        },
                      ),
                      const Hairline(),
                      _SettingRow(
                        icon: Icons.system_update_rounded,
                        title: 'Versi aplikasi',
                        subtitle: _updateSubtitle(
                          AppUpdateService.instance.state,
                        ),
                        trailing: _updateBadge(AppUpdateService.instance.state),
                        onTap: _checkOrUpdate,
                      ),
                      const Hairline(),
                      _SettingRow(
                        icon: Icons.dns_rounded,
                        title: 'Server API',
                        subtitle: ApiConfig.selectedServer.label,
                        trailing: FutureBuilder<ServerHealth>(
                          future: _serverHealth,
                          builder:
                              (
                                BuildContext context,
                                AsyncSnapshot<ServerHealth> snapshot,
                              ) {
                                final bool pending =
                                    snapshot.connectionState !=
                                    ConnectionState.done;
                                final bool ok = snapshot.data?.ok == true;
                                return StatusBadge(
                                  label: pending
                                      ? 'cek…'
                                      : ok
                                      ? 'online'
                                      : 'offline',
                                  color: pending
                                      ? StarsPalette.inkFaint
                                      : ok
                                      ? StarsPalette.present
                                      : StarsPalette.absent,
                                  dense: true,
                                );
                              },
                        ),
                        onTap: () => _pickServer(state),
                      ),
                      const Hairline(),
                      _SettingRow(
                        icon: Icons.nfc_rounded,
                        title: 'Pembaca NFC',
                        subtitle:
                            'Tempelkan tag untuk melihat teks yang terbaca',
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: StarsPalette.inkFaint,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NfcScreen(),
                          ),
                        ),
                      ),
                      const Hairline(),
                      _SettingRow(
                        icon: Icons.document_scanner_rounded,
                        title: 'Pemindai dokumen',
                        subtitle: 'Scan dengan kamera, rapikan tepi seperti hasil scan',
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: StarsPalette.inkFaint,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DocumentScannerScreen(),
                          ),
                        ),
                      ),
                      const Hairline(),
                      _SettingRow(
                        icon: Icons.vibration_rounded,
                        title: 'Getaran',
                        subtitle: 'Umpan balik saat menandai',
                        trailing: ChromeSwitch(
                          value: _haptics,
                          onChanged: (bool value) {
                            setState(() => _haptics = value);
                            AppPreferences.instance.setHaptics(value);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                if (_roleLoaded && canSendBroadcasts(_accountRole)) ...<Widget>[
                  const SizedBox(height: 24),
                  const SectionHeader(
                    title: 'Admin',
                    eyebrow: 'Notifikasi massal',
                  ),
                  StarsCard(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                      vertical: 2,
                      horizontal: 16,
                    ),
                    child: _SettingRow(
                      icon: Icons.campaign_rounded,
                      title: 'Notifikasi Send',
                      subtitle: 'Kirim pengumuman ke semua orang atau karyawan terpilih',
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: StarsPalette.inkFaint,
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const NotificationSendScreen(),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                TextButton(
                  onPressed: () async {
                    DoAlertCenter.instance.clear();
                    await AuthService.instance.logout();
                    await SpbUploadQueue.instance.clear();
                    await NotificationLineBackground.stop();
                    if (!context.mounted) return;
                    state.signOut();
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute<void>(
                        builder: (_) => const LoginScreen(),
                      ),
                      (_) => false,
                    );
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: StarsPalette.inkMuted,
                    minimumSize: Size.fromHeight(46),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(Icons.logout_rounded, size: 15),
                      SizedBox(width: 8),
                      Text('Keluar dari sesi'),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Column(
                  children: <Widget>[
                    const Sparkle(size: 12, opacity: 0.35),
                    const SizedBox(height: 12),
                    Text(
                      CompanyBrandStore
                                  .instance
                                  .brand
                                  ?.displayName
                                  .isNotEmpty ==
                              true
                          ? CompanyBrandStore.instance.brand!.displayName
                          : 'Perusahaan',
                      textAlign: TextAlign.center,
                      style: StarsText.label.copyWith(fontSize: 11),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '© 2026 · ${AppIdentity.owner}',
                      style: StarsText.label.copyWith(
                        fontSize: 10,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Nama toko aplikasi sesuai platform (iOS: App Store, Android: Play Store).
  String get _storeName =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'App Store' : 'Play Store';

  /// Teks baris "Versi aplikasi" sesuai hasil cek toko aplikasi.
  String _updateSubtitle(AppUpdateState update) => switch (update.status) {
    AppUpdateStatus.checking => 'Memeriksa $_storeName…',
    AppUpdateStatus.available =>
      'Versi ${update.availableLabel} tersedia · ketuk untuk memperbarui',
    AppUpdateStatus.downloading => 'Update sedang diunduh $_storeName',
    AppUpdateStatus.upToDate =>
      'Instal ${update.currentLabel} · sudah versi terbaru',
    AppUpdateStatus.unavailable =>
      'Instal ${update.currentLabel} · cek manual lewat $_storeName',
    AppUpdateStatus.error =>
      'Instal ${update.currentLabel} · gagal memeriksa pembaruan',
    AppUpdateStatus.unknown => 'Instal ${update.currentLabel}',
  };

  Widget _updateBadge(AppUpdateState update) => switch (update.status) {
    AppUpdateStatus.checking => const StatusBadge(
      label: 'cek…',
      color: StarsPalette.inkFaint,
      dense: true,
    ),
    AppUpdateStatus.available => const StatusBadge(
      label: 'versi baru',
      color: StarsPalette.primary,
      dense: true,
    ),
    AppUpdateStatus.downloading => const StatusBadge(
      label: 'mengunduh',
      color: StarsPalette.late,
      dense: true,
    ),
    AppUpdateStatus.upToDate => const StatusBadge(
      label: 'terbaru',
      color: StarsPalette.present,
      dense: true,
    ),
    AppUpdateStatus.unavailable => StatusBadge(
      label: defaultTargetPlatform == TargetPlatform.iOS ? 'App' : 'Play',
      color: StarsPalette.inkFaint,
      dense: true,
    ),
    AppUpdateStatus.error => const StatusBadge(
      label: 'gagal',
      color: StarsPalette.absent,
      dense: true,
    ),
    AppUpdateStatus.unknown => const Icon(
      Icons.chevron_right_rounded,
      size: 18,
      color: StarsPalette.inkFaint,
    ),
  };

  /// Ketuk baris versi: perbarui lewat Play bila ada, atau cek ulang.
  Future<void> _checkOrUpdate() async {
    final AppUpdateService service = AppUpdateService.instance;
    final AppUpdateState current = service.state;
    if (current.status == AppUpdateStatus.checking) return;
    if (current.hasUpdate) {
      final bool started = await service.startUpdate();
      if (!started) await service.openStore();
      return;
    }
    await service.refresh();
    if (!mounted) return;
    final AppUpdateState next = service.state;
    if (next.hasUpdate) return; // Badge berubah menjadi "versi baru".
    if (next.status == AppUpdateStatus.upToDate) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Aplikasi sudah versi terbaru (${next.currentLabel}).',
            ),
          ),
        );
      return;
    }
    await service.openStore();
  }

  /// Pilih server lain: sesi lama tidak berlaku di server baru, jadi logout.
  Future<void> _pickServer(AppState state) async {
    final ApiServer? server = await showServerPicker(
      context,
      selectedId: ApiConfig.selectedServer.id,
    );
    if (server == null || server.id == ApiConfig.selectedServer.id) return;
    await ApiConfig.select(server);
    ProfilePhotoService.instance.invalidate();
    DoAlertCenter.instance.clear();
    await AuthService.instance.logout();
    await SpbUploadQueue.instance.clear();
    await NotificationLineBackground.stop();
    if (!mounted) return;
    setState(() => _serverHealth = checkServerHealth(ApiConfig.baseUrl));
    state.signOut();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.role,
    required this.change,
    required this.onChangePhoto,
    this.photoKey,
    this.brand,
  });

  final String name;
  final AppRole role;
  final ProfileChange? change;
  final VoidCallback onChangePhoto;
  final String? photoKey;
  final CompanyBrand? brand;

  String get _initials {
    final List<String> parts = name
        .split(' ')
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'ST';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final bool pending = change?.isPending == true;
    final bool pendingPhoto =
        pending && (change?.photo ?? '').trim().isNotEmpty;
    return StarsCard(
      radius: 22,
      padding: const EdgeInsets.all(18),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE8F1FF), Color(0xFFF7F9FE)],
      ),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: pending ? null : onChangePhoto,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                ProfileAvatar(
                  initials: _initials,
                  photoKey: photoKey,
                  size: 54,
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: pending
                          ? StarsPalette.late
                          : StarsPalette.chromeMid,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Icon(
                      pending
                          ? Icons.hourglass_top_rounded
                          : Icons.photo_camera_rounded,
                      size: 11,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: StarsText.headline.copyWith(fontSize: 17)),
                const SizedBox(height: 3),
                Text(
                  role.workspace,
                  style: StarsText.body.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    CompanyLogo(brand: brand, size: 16, radius: 5),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        brand?.displayName.isNotEmpty == true
                            ? brand!.displayName
                            : 'Perusahaan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StarsText.label.copyWith(
                          fontSize: 10.5,
                          color: brand?.primary ?? StarsPalette.inkFaint,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                TextButton.icon(
                  onPressed: pending ? null : onChangePhoto,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    alignment: Alignment.centerLeft,
                  ),
                  icon: Icon(
                    pending
                        ? Icons.hourglass_top_rounded
                        : Icons.photo_camera_rounded,
                    size: 14,
                  ),
                  label: Text(
                    pending
                        ? (pendingPhoto
                              ? 'Foto menunggu approval HRD'
                              : 'Pengajuan profil menunggu HRD')
                        : 'Ganti foto profil',
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          StatusBadge(
            label: role.label,
            color: StarsPalette.chromeMid,
            dense: true,
          ),
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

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
            trailing,
          ],
        ),
      ),
    );
  }
}
