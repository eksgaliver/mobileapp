import 'dart:async';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/api_config.dart';
import '../core/app_preferences.dart';
import '../core/app_role.dart';
import '../core/app_scope.dart';
import '../core/auth_service.dart';
import '../core/device_presence.dart';
import '../core/notification_line_background.dart';
import '../core/profile_photo.dart';
import '../core/theme.dart';
import '../models/nfc_card.dart';
import '../nfc/mifare_classic_parser.dart';
import '../nfc/nfc_service.dart';
import '../nfc/nfc_settings_store.dart';
import '../widgets/chrome.dart';
import 'app_shell.dart';
import 'change_password_screen.dart';
import 'onboarding_screen.dart';
import 'server_picker.dart';

/// Authentication portal backed by the ERP `/auth/login` endpoint.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _identity = TextEditingController();
  final TextEditingController _password = TextEditingController();

  String? _identityError;
  String? _passwordError;
  bool _busy = false;

  @override
  void dispose() {
    _identity.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;

    final String identity = _identity.text.trim();
    final String password = _password.text;
    const AppRole selectedRole = AppRole.karyawan;

    String? identityError;
    String? passwordError;
    if (identity.isEmpty) {
      identityError = 'ID karyawan, email, atau ID-STARS wajib diisi.';
    }
    if (password.isEmpty) {
      passwordError = 'Kata sandi wajib diisi.';
    }

    setState(() {
      _identityError = identityError;
      _passwordError = passwordError;
    });
    if (identityError != null || passwordError != null) return;

    setState(() => _busy = true);
    try {
      final LoginSession session = await AuthService.instance.login(
        identifier: identity,
        password: password,
        fallbackRole: selectedRole,
      );
      if (!mounted) return;

      if (session.mustChangePassword) {
        setState(() => _busy = false);
        await _openPasswordChange(identity: identity, session: session);
        return;
      }

      await _enterWorkspace(
        identity: identity,
        displayName: session.displayName,
        role: session.role ?? selectedRole,
        accountRole: session.accountRole,
        hasEmployeeLink: session.hasEmployeeLink,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      await _showLoginError(error);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      await _showAlert(
        icon: Icons.cloud_off_rounded,
        tone: StarsPalette.inkMuted,
        title: 'Tidak dapat terhubung',
        message: 'Server ERP tidak merespons. Periksa koneksi internet Anda lalu coba lagi.',
      );
    }
  }

  /// Login cepat: tap kartu NFC → kode + UID kartu diverifikasi server.
  Future<void> _cardLogin() async {
    if (_busy) return;

    final MifareNfcService service = MifareNfcService.instance;
    final NfcAvailabilityState availability = await service.availability();
    if (availability != NfcAvailabilityState.idle) {
      if (!mounted) return;
      await _showAlert(
        icon: Icons.nfc_rounded,
        tone: StarsPalette.inkMuted,
        title: availability == NfcAvailabilityState.disabled
            ? 'NFC nonaktif'
            : 'NFC tidak tersedia',
        message: switch (availability) {
          NfcAvailabilityState.disabled =>
            'Aktifkan NFC di pengaturan perangkat lalu coba lagi.',
          NfcAvailabilityState.unsupportedIos =>
            'Kartu MIFARE Classic hanya bisa dibaca di Android.',
          _ => 'Perangkat ini tidak memiliki pembaca NFC.',
        },
      );
      if (availability == NfcAvailabilityState.disabled) {
        await service.openSettings();
      }
      return;
    }

    final NfcSettings settings = await NfcSettingsStore().loadSettings();
    if (!mounted) return;
    final MifareClassicParser parser = MifareClassicParser(
      keyAHex: settings.keyAHex,
      startSector: settings.startSector,
      maxSectors: settings.maxSectors,
    );

    bool dialogOpen = true;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dialogContext) =>
            _CardScanDialog(onCancel: () => service.cancel()),
      ).whenComplete(() => dialogOpen = false),
    );
    void closeDialog() {
      if (!mounted || !dialogOpen) return;
      dialogOpen = false;
      Navigator.of(context, rootNavigator: true).pop();
    }

    setState(() => _busy = true);
    try {
      final CardReadResult result = await service.readOnce(
        parser: parser,
        // Login cukup butuh UID; isi kartu yang tidak terbaca tetap bisa masuk
        // selama UID-nya terdaftar (atau diklaim otomatis pada tap pertama).
        requirePayload: false,
      );
      closeDialog();
      final ({LoginSession session, bool cardRegistered}) login =
          await AuthService.instance.cardLogin(
            employeeCode: result.employeeId,
            uidHex: result.uidHex,
            fallbackRole: AppRole.karyawan,
          );
      final LoginSession session = login.session;
      if (!mounted) return;
      final String identity = result.employeeId.trim().isNotEmpty
          ? result.employeeId.trim()
          : result.uidHex;
      if (session.mustChangePassword) {
        setState(() => _busy = false);
        // Akun masih memakai sandi sementara: sekali ganti sandi, lalu tap
        // kartu langsung masuk pada percobaan berikutnya.
        await _openPasswordChange(identity: identity, session: session);
        return;
      }
      await _enterWorkspace(
        identity: identity,
        displayName: session.displayName,
        role: session.role ?? AppRole.karyawan,
        accountRole: session.accountRole,
        hasEmployeeLink: session.hasEmployeeLink,
      );
    } on NfcReadException catch (error) {
      closeDialog();
      if (!mounted) return;
      setState(() => _busy = false);
      await _showAlert(
        icon: Icons.nfc_rounded,
        tone: StarsPalette.inkMuted,
        title: 'Kartu tidak terbaca',
        message: error.message,
      );
    } on ApiException catch (error) {
      closeDialog();
      if (!mounted) return;
      setState(() => _busy = false);
      await _showAlert(
        icon: Icons.badge_outlined,
        tone: StarsPalette.absent,
        title: 'Login kartu gagal',
        message: error.message == 'card_login_failed'
            ? 'Kartu ini belum terdaftar. Login dulu dengan sandi, lalu buka '
                  'menu Pembaca NFC dan tekan "Daftarkan kartu ini untuk login NFC".'
            : error.message,
      );
    } catch (_) {
      closeDialog();
      if (!mounted) return;
      setState(() => _busy = false);
      await _showAlert(
        icon: Icons.cloud_off_rounded,
        tone: StarsPalette.inkMuted,
        title: 'Tidak dapat terhubung',
        message: 'Server ERP tidak merespons. Periksa koneksi internet Anda lalu coba lagi.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enterWorkspace({
    required String identity,
    required String displayName,
    required AppRole role,
    String accountRole = '',
    bool hasEmployeeLink = true,
  }) async {
    AppScope.read(context).signIn(
      identity,
      role: role,
      displayName: displayName,
      accountRole: accountRole,
      hasEmployeeLink: hasEmployeeLink,
    );
    // Langsung laporkan perangkat agar muncul di halaman dev/tesnotifikasi.
    unawaited(DevicePresenceService.instance.sendNow());
    // Nyalakan pemindai notification line 24/7 untuk sesi ini.
    unawaited(NotificationLineBackground.start());
    await AppPreferences.instance.mediumImpact();
    if (!mounted) return;

    await Navigator.of(context).pushAndRemoveUntil<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (_, _, _) => const AppShell(),
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
      (_) => false,
    );
  }

  Future<void> _openPasswordChange({
    required String identity,
    required LoginSession session,
  }) async {
    AppScope.read(context).signIn(
      identity,
      role: session.role ?? AppRole.karyawan,
      displayName: session.displayName,
      accountRole: session.accountRole,
      hasEmployeeLink: session.hasEmployeeLink,
    );
    unawaited(DevicePresenceService.instance.sendNow());
    unawaited(NotificationLineBackground.start());
    await AppPreferences.instance.mediumImpact();
    if (!mounted) return;

    await Navigator.of(context).pushAndRemoveUntil<void>(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (_, _, _) =>
            ChangePasswordScreen(forced: true, identity: identity),
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
      (_) => false,
    );
  }

  Future<void> _showLoginError(ApiException error) {
    if (error.isUnauthorized) {
      return _showAlert(
        icon: Icons.lock_rounded,
        tone: StarsPalette.absent,
        title: 'Kata sandi tidak sesuai',
        message:
            'ID karyawan, email, atau ID-STARS tidak cocok dengan kata sandi. '
            'Periksa penulisan ID karyawan (mis. PK.D.020) atau pakai email, '
            'lalu coba lagi.',
      );
    }
    if (error.isRateLimited) {
      return _showAlert(
        icon: Icons.hourglass_top_rounded,
        tone: StarsPalette.late,
        title: 'Terlalu banyak percobaan',
        message:
            'Demi keamanan akun, tunggu beberapa menit sebelum mencoba '
            'masuk lagi.',
      );
    }
    return _showAlert(
      icon: Icons.warning_amber_rounded,
      tone: StarsPalette.late,
      title: 'Login gagal',
      message: error.message,
    );
  }

  Future<void> _showAlert({
    required IconData icon,
    required Color tone,
    required String title,
    required String message,
    String actionLabel = 'Coba lagi',
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup',
      barrierColor: StarsPalette.voidBlack.withValues(alpha: 0.58),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, _, _) => _LoginAlert(
        icon: icon,
        tone: tone,
        title: title,
        message: message,
        actionLabel: actionLabel,
      ),
      transitionBuilder: (_, Animation<double> animation, _, Widget child) {
        final CurvedAnimation curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.90, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Ganti server ERP sebelum login; pilihan disimpan di secure storage.
  Future<void> _pickServer() async {
    final ApiServer? server = await showServerPicker(
      context,
      selectedId: ApiConfig.selectedServer.id,
    );
    if (server == null || server.id == ApiConfig.selectedServer.id) return;
    await ApiConfig.select(server);
    ProfilePhotoService.instance.invalidate();
    await AuthService.instance.logout();
    if (!mounted) return;
    setState(() {});
    _showMessage('Server diganti ke ${server.label}. Silakan login kembali.');
  }

  void _backToOnboarding() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 420),
        pageBuilder: (_, _, _) => const OnboardingScreen(),
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: <Widget>[
              Center(
                child: GestureDetector(
                  onTap: _pickServer,
                  behavior: HitTestBehavior.opaque,
                  child: _StatusChip(
                    label:
                        'GERBANG ERP · ${ApiConfig.selectedServer.label.toUpperCase()}',
                    dotColor: StarsPalette.primary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Center(
                child: TextButton(
                  onPressed: _pickServer,
                  style: TextButton.styleFrom(
                    foregroundColor: StarsPalette.inkMuted,
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.dns_rounded, size: 12),
                      SizedBox(width: 6),
                      Text('Ganti server'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Center(child: _Emblem()),
              const SizedBox(height: 20),
              const _WelcomeCopy(),
              const SizedBox(height: 24),
              _AuthField(
                label: 'ID Karyawan / Email / ID-STARS',
                hint: 'Masukkan ID karyawan, email, atau ID-STARS...',
                icon: Icons.badge_rounded,
                controller: _identity,
                errorText: _identityError,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_identityError != null) {
                    setState(() => _identityError = null);
                  }
                },
              ),
              const SizedBox(height: 14),
              _AuthField(
                label: 'Kata Sandi',
                hint: 'Masukkan kata sandi...',
                icon: Icons.lock_rounded,
                controller: _password,
                obscure: true,
                errorText: _passwordError,
                textInputAction: TextInputAction.done,
                labelAction: 'Lupa Sandi?',
                onLabelAction: () => _showMessage(
                  'Pemulihan kata sandi dilakukan melalui admin ERP.',
                ),
                onSubmitted: (_) => _submit(),
                onChanged: (_) {
                  if (_passwordError != null) {
                    setState(() => _passwordError = null);
                  }
                },
              ),
              const SizedBox(height: 18),
              ChromeButton(
                label: _busy ? 'Menghubungi server ERP...' : 'Masuk',
                icon: _busy ? null : Icons.arrow_forward_rounded,
                onPressed: _busy ? null : _submit,
                height: 50,
              ),
              if (!kIsWeb &&
                  defaultTargetPlatform == TargetPlatform.android) ...<Widget>[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _cardLogin,
                  icon: const Icon(Icons.nfc_rounded, size: 18),
                  label: const Text('Masuk dengan kartu NFC'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    foregroundColor: StarsPalette.primary,
                    side: const BorderSide(color: StarsPalette.borderStrong),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Center(
                child: TextButton(
                  onPressed: _backToOnboarding,
                  style: TextButton.styleFrom(
                    foregroundColor: StarsPalette.inkMuted,
                    minimumSize: const Size(0, 36),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.arrow_back_rounded, size: 14),
                      SizedBox(width: 7),
                      Text('Kembali ke Onboarding'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeCopy extends StatelessWidget {
  const _WelcomeCopy();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          'Selamat datang kembali',
          textAlign: TextAlign.center,
          style: StarsText.display.copyWith(fontSize: 26, height: 1.15),
        ),
        const SizedBox(height: 7),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 310),
          child: Text(
            'Masuk untuk membuka dashboard sesuai akun Anda.',
            textAlign: TextAlign.center,
            style: StarsText.body.copyWith(fontSize: 12.5, height: 1.55),
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.dotColor});

  final String label;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: StarsPalette.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: StarsText.overline.copyWith(
              fontSize: 8.5,
              letterSpacing: 1.8,
              color: StarsPalette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Emblem extends StatelessWidget {
  const _Emblem();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      height: 104,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: <Color>[
                  StarsPalette.primary.withValues(alpha: 0.18),
                  StarsPalette.primary.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
          Container(
            width: 92,
            height: 92,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0xFFF7F8FA),
                  Color(0xFFB8BAC2),
                  Color(0xFF4B4E56),
                ],
              ),
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF07070B),
                border: Border.all(color: Colors.black.withValues(alpha: 0.4)),
              ),
              child: ClipOval(
                child: Center(
                  child: BrandMark(size: 74, glow: false, backdrop: false),
                ),
              ),
            ),
          ),
          Positioned(
            right: 2,
            bottom: 2,
            child: Container(
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFF6EE7A0), Color(0xFF22C55E)],
                ),
                border: Border.all(color: StarsPalette.voidBlack, width: 2.5),
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                size: 12,
                color: Color(0xFF06130A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthField extends StatefulWidget {
  const _AuthField({
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.obscure = false,
    this.errorText,
    this.labelAction,
    this.onLabelAction,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
  });

  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final bool obscure;
  final String? errorText;
  final String? labelAction;
  final VoidCallback? onLabelAction;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<_AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<_AuthField> {
  late bool _obscured = widget.obscure;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final bool hasError = widget.errorText != null;
    final Color borderColor = hasError
        ? StarsPalette.absent
        : _focused
        ? StarsPalette.chromeMid
        : StarsPalette.border;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 7),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  widget.label.toUpperCase(),
                  style: StarsText.overline.copyWith(
                    fontSize: 8.5,
                    letterSpacing: 1.5,
                    color: StarsPalette.inkMuted,
                  ),
                ),
              ),
              if (widget.labelAction != null)
                GestureDetector(
                  onTap: widget.onLabelAction,
                  behavior: HitTestBehavior.opaque,
                  child: Text(
                    widget.labelAction!,
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: StarsPalette.silver,
                    ),
                  ),
                ),
            ],
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _focused ? StarsPalette.surfaceRaised : StarsPalette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
            boxShadow: _focused
                ? <BoxShadow>[
                    BoxShadow(
                      color: StarsPalette.primary.withValues(alpha: 0.16),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: <Widget>[
              Icon(
                widget.icon,
                size: 17,
                color: _focused ? StarsPalette.silver : StarsPalette.inkFaint,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Focus(
                  onFocusChange: (bool value) =>
                      setState(() => _focused = value),
                  child: TextField(
                    controller: widget.controller,
                    obscureText: _obscured,
                    keyboardType: widget.keyboardType,
                    textInputAction: widget.textInputAction,
                    onSubmitted: widget.onSubmitted,
                    onChanged: widget.onChanged,
                    style: StarsText.body.copyWith(
                      fontSize: 13,
                      color: StarsPalette.ink,
                    ),
                    cursorColor: StarsPalette.silver,
                    decoration: InputDecoration(
                      isDense: true,
                      // Tema global memakai field berbingkai; di sini bingkai
                      // sudah dipegang container luar, jadi field dibuat polos
                      // agar tidak tampil sebagai input di dalam input.
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      hintText: widget.hint,
                      hintStyle: StarsText.body.copyWith(
                        fontSize: 13,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.obscure)
                GestureDetector(
                  onTap: () => setState(() => _obscured = !_obscured),
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(
                      _obscured
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      size: 17,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.error_outline_rounded,
                  size: 11,
                  color: StarsPalette.absent,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    widget.errorText!,
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      color: StarsPalette.absent,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Kartu alert login: ikon lembut, judul, pesan, dan satu tombol aksi.
class _LoginAlert extends StatelessWidget {
  const _LoginAlert({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
    required this.actionLabel,
  });

  final IconData icon;
  final Color tone;
  final String title;
  final String message;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 336),
            decoration: BoxDecoration(
              color: StarsPalette.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: Colors.white, width: 1.5),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: tone.withValues(alpha: 0.26),
                  blurRadius: 40,
                  offset: const Offset(0, 20),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          tone.withValues(alpha: 0.16),
                          tone.withValues(alpha: 0.03),
                        ],
                      ),
                    ),
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: <Color>[
                                Colors.white,
                                tone.withValues(alpha: 0.18),
                              ],
                            ),
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: tone.withValues(alpha: 0.22),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Icon(icon, size: 28, color: tone),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: StarsText.display.copyWith(
                            fontSize: 19,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
                    child: Column(
                      children: <Widget>[
                        Text(
                          message,
                          textAlign: TextAlign.center,
                          style: StarsText.body.copyWith(
                            fontSize: 12.5,
                            height: 1.6,
                            color: StarsPalette.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ChromeButton(
                          label: actionLabel,
                          icon: Icons.refresh_rounded,
                          onPressed: () => Navigator.of(context).pop(),
                          height: 46,
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: StarsPalette.inkFaint,
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            textStyle: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Tutup'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog pemindaian kartu saat login: hanya bisa ditutup lewat Batalkan.
class _CardScanDialog extends StatelessWidget {
  const _CardScanDialog({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: StarsPalette.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(height: 18),
              Text(
                'Tempelkan kartu NFC',
                style: StarsText.headline.copyWith(fontSize: 17),
              ),
              const SizedBox(height: 6),
              Text(
                'Dekatkan kartu karyawan MIFARE Classic ke bagian atas '
                'perangkat. Jangan lepaskan sampai terbaca.',
                textAlign: TextAlign.center,
                style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
              ),
              const SizedBox(height: 14),
              TextButton(onPressed: onCancel, child: const Text('Batalkan')),
            ],
          ),
        ),
      ),
    );
  }
}
