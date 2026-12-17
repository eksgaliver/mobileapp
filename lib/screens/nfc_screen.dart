import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/auth_service.dart';
import '../core/theme.dart';
import '../models/nfc_card.dart';
import '../nfc/nfc_controller.dart';
import '../nfc/nfc_service.dart';
import '../widgets/chrome.dart';
import '../widgets/profile_avatar.dart';

/// Pembaca kartu karyawan MIFARE Classic 1K.
///
/// Kartu memuat `{"id":"PK.S.003"}` di sector 1 block 4 (lihat
/// `lib/nfc/mifare_classic_parser.dart`). Setelah terbaca, profil diambil dari
/// backend kita sendiri (`/mobile/employee/:code`) — bukan langsung ke Talenta.
class NfcScreen extends StatefulWidget {
  const NfcScreen({super.key, this.controller});

  /// Untuk widget test; produksi memakai controller default.
  final NfcController? controller;

  @override
  State<NfcScreen> createState() => _NfcScreenState();
}

class _NfcScreenState extends State<NfcScreen> {
  late final NfcController _controller = widget.controller ?? NfcController();
  late final bool _ownsController = widget.controller == null;
  bool _registering = false;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.init());
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    if (!_controller.canScan) {
      if (_controller.state == NfcAvailabilityState.disabled) {
        await _controller.openNfcSettings();
      }
      return;
    }

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        backgroundColor: Colors.transparent,
        builder: (BuildContext sheetContext) =>
            _ScanSheet(controller: _controller),
      ),
    );
    await _controller.startScan();
    if (!mounted) return;
    final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
    if (navigator.canPop()) navigator.pop();
  }

  Future<void> _openSettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) =>
          _SettingsSheet(controller: _controller),
    );
  }

  /// Daftarkan UID kartu yang baru terbaca ke akun yang sedang login, supaya
  /// kartu itu bisa dipakai di tombol "Masuk dengan kartu NFC" pada layar login.
  Future<void> _registerCard() async {
    final CardReadResult? result = _controller.lastResult;
    if (result == null || _registering) return;
    setState(() => _registering = true);
    try {
      final String? token = await AuthTokenStore.instance.readToken();
      if (token == null || token.isEmpty) {
        throw const ApiException('Sesi tidak ditemukan. Silakan login ulang.');
      }
      await ApiClient.instance.postJson(
        '/people/cards',
        token: token,
        body: <String, Object?>{'uidHex': result.uidHex},
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kartu terdaftar. Sekarang kartu ini bisa dipakai untuk login NFC.',
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      final String message = error.payload['error'] == 'card_uid_taken'
          ? 'Kartu ini sudah terdaftar untuk karyawan lain. Hubungi HRD.'
          : error.message;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mendaftarkan kartu: $error')),
      );
    } finally {
      if (mounted) setState(() => _registering = false);
    }
  }

  Future<void> _openEmployeeDetail() async {
    final NfcEmployee? employee = _controller.employee;
    if (employee == null) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => Container(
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
          22 + MediaQuery.paddingOf(sheetContext).bottom,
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
            Row(
              children: <Widget>[
                ProfileAvatar(
                  initials: employee.initials,
                  photoKey: employee.photo,
                  size: 52,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        employee.name,
                        style: StarsText.headline.copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        employee.position ?? '—',
                        style: StarsText.body.copyWith(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                if (employee.code != null)
                  StatusBadge(
                    label: employee.code!,
                    color: StarsPalette.chromeMid,
                    dense: true,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _DetailRow(label: 'Departemen', value: employee.department),
            const Hairline(),
            _DetailRow(label: 'Wilayah', value: employee.region),
            const Hairline(),
            _DetailRow(label: 'Status', value: employee.status),
            const Hairline(),
            _DetailRow(label: 'Bergabung', value: employee.joinDate),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: _controller,
            builder: (BuildContext context, _) {
              return ListView(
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'KARTU KARYAWAN',
                              style: StarsText.overline,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Pembaca NFC',
                              style: StarsText.display.copyWith(fontSize: 24),
                            ),
                          ],
                        ),
                      ),
                      GhostIconButton(
                        icon: Icons.tune_rounded,
                        onPressed: _openSettingsSheet,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _StatusCard(
                    controller: _controller,
                    onScan: _controller.canScan ? _scan : null,
                  ),
                  if (_controller.error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _ErrorCard(message: _controller.error!),
                  ],
                  if (_controller.lastResult != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _ResultCard(
                      result: _controller.lastResult!,
                      employee: _controller.employee,
                      onOpen: _controller.employee == null
                          ? null
                          : _openEmployeeDetail,
                      onRegister: _registerCard,
                      registering: _registering,
                    ),
                  ],
                  const SizedBox(height: 20),
                  _RecentSection(controller: _controller),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.controller, required this.onScan});

  final NfcController controller;
  final Future<void> Function()? onScan;

  String get _label => switch (controller.state) {
    NfcAvailabilityState.checking => 'Memeriksa…',
    NfcAvailabilityState.idle => 'Aktif',
    NfcAvailabilityState.scanning => 'Memindai…',
    NfcAvailabilityState.disabled => 'NFC nonaktif',
    NfcAvailabilityState.unavailable => 'Tidak tersedia',
    NfcAvailabilityState.unsupportedIos => 'Tidak didukung',
    NfcAvailabilityState.failed => 'Gagal',
  };

  Color get _tone => switch (controller.state) {
    NfcAvailabilityState.idle => StarsPalette.present,
    NfcAvailabilityState.disabled => StarsPalette.late,
    NfcAvailabilityState.scanning => StarsPalette.primary,
    _ => StarsPalette.absent,
  };

  String get _hint => switch (controller.state) {
    NfcAvailabilityState.idle =>
      'Tempelkan kartu karyawan MIFARE Classic ke bagian atas perangkat.',
    NfcAvailabilityState.disabled =>
      'Aktifkan NFC di pengaturan perangkat, lalu periksa lagi.',
    NfcAvailabilityState.unavailable =>
      'Perangkat ini tidak memiliki pembaca NFC. Gunakan perangkat lain.',
    NfcAvailabilityState.unsupportedIos =>
      'MIFARE Classic tidak didukung di iOS. Gunakan perangkat Android.',
    NfcAvailabilityState.failed =>
      'Pembaca gagal disiapkan. Periksa pengaturan NFC lalu coba lagi.',
    _ => 'Menyiapkan pembaca NFC…',
  };

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _tone.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(Icons.nfc_rounded, size: 20, color: _tone),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Status pembaca',
                      style: StarsText.title.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _hint,
                      style: StarsText.label.copyWith(
                        fontSize: 10.5,
                        height: 1.5,
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: _label, color: _tone, dense: true),
            ],
          ),
          const SizedBox(height: 14),
          if (controller.state == NfcAvailabilityState.disabled)
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton(
                    onPressed: () => controller.openNfcSettings(),
                    child: const Text('Buka pengaturan NFC'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => controller.refreshAvailability(),
                  child: const Text('Periksa lagi'),
                ),
              ],
            )
          else if (controller.state == NfcAvailabilityState.unavailable ||
              controller.state == NfcAvailabilityState.unsupportedIos)
            Text(
              'Fitur ini hanya berjalan di Android dengan NFC.',
              style: StarsText.label.copyWith(
                fontSize: 10.5,
                color: StarsPalette.inkFaint,
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onScan,
                icon: const Icon(Icons.nfc_rounded, size: 18),
                label: const Text('Scan Kartu'),
              ),
            ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.employee,
    required this.onOpen,
    required this.onRegister,
    required this.registering,
  });

  final CardReadResult result;
  final NfcEmployee? employee;
  final VoidCallback? onOpen;
  final VoidCallback? onRegister;
  final bool registering;

  String get _time {
    final DateTime value = result.readAt;
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(value.day)}/${two(value.month)}/${value.year} '
        '${two(value.hour)}:${two(value.minute)}:${two(value.second)}';
  }

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.check_circle_rounded,
                size: 16,
                color: StarsPalette.present,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Kartu terbaca',
                  style: StarsText.title.copyWith(fontSize: 12.5),
                ),
              ),
              Text(
                _time,
                style: StarsText.label.copyWith(
                  fontSize: 9.5,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              if (employee != null)
                ProfileAvatar(
                  initials: employee!.initials,
                  photoKey: employee!.photo,
                  size: 46,
                )
              else
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: StarsPalette.surfaceSunken,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: StarsPalette.border),
                  ),
                  child: const Icon(
                    Icons.badge_outlined,
                    size: 20,
                    color: StarsPalette.inkMuted,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      result.employeeId,
                      style: StarsText.headline.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      employee == null
                          ? 'Data karyawan tidak ditemukan'
                          : '${employee!.name}'
                                '${employee!.position == null ? '' : ' · ${employee!.position}'}',
                      style: StarsText.body.copyWith(fontSize: 11.5),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'UID ${result.uidHex}',
                      style: StarsText.mono.copyWith(
                        fontSize: 10,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                  ],
                ),
              ),
              if (onOpen != null)
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: StarsPalette.inkFaint,
                ),
            ],
          ),
          if (onOpen != null) ...<Widget>[
            const SizedBox(height: 10),
            TextButton(
              onPressed: onOpen,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 32),
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Lihat detail karyawan'),
            ),
          ],
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: registering ? null : onRegister,
              icon: registering
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_card_rounded, size: 16),
              label: Text(
                registering
                    ? 'Mendaftarkan kartu…'
                    : 'Daftarkan kartu ini untuk login NFC',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: StarsPalette.absent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: StarsText.body.copyWith(fontSize: 12, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentSection extends StatelessWidget {
  const _RecentSection({required this.controller});

  final NfcController controller;

  String _time(DateTime value) {
    final DateTime local = value.toLocal();
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text('SCAN TERAKHIR', style: StarsText.overline),
            ),
            if (controller.recent.isNotEmpty)
              TextButton(
                onPressed: controller.clearRecent,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Hapus'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (controller.recent.isEmpty)
          StarsCard(
            radius: 16,
            padding: const EdgeInsets.all(16),
            child: Text(
              'Belum ada kartu yang dipindai.',
              style: StarsText.body.copyWith(fontSize: 12),
            ),
          )
        else
          ...controller.recent.map(
            (RecentScan scan) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: StarsCard(
                radius: 14,
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                child: Row(
                  children: <Widget>[
                    ProfileAvatar(
                      initials: scan.initials,
                      photoKey: scan.photo,
                      size: 36,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            scan.name?.trim().isNotEmpty == true
                                ? scan.name!
                                : scan.employeeId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StarsText.title.copyWith(fontSize: 12),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${scan.employeeId} · UID ${scan.uidHex}',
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
                    Text(
                      _time(scan.readAt),
                      style: StarsText.label.copyWith(
                        fontSize: 9.5,
                        color: StarsPalette.inkFaint,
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: StarsText.label.copyWith(
                fontSize: 10.5,
                color: StarsPalette.inkFaint,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value?.trim().isNotEmpty == true ? value! : '—',
              style: StarsText.title.copyWith(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanSheet extends StatefulWidget {
  const _ScanSheet({required this.controller});

  final NfcController controller;

  @override
  State<_ScanSheet> createState() => _ScanSheetState();
}

class _ScanSheetState extends State<_ScanSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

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
        22,
        20,
        22 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedBuilder(
            animation: _pulse,
            builder: (BuildContext context, Widget? child) {
              return Container(
                width: 86 + 16 * _pulse.value,
                height: 86 + 16 * _pulse.value,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: StarsPalette.primary.withValues(
                    alpha: 0.10 + 0.06 * _pulse.value,
                  ),
                ),
                child: Center(child: child),
              );
            },
            child: const Icon(
              Icons.nfc_rounded,
              size: 36,
              color: StarsPalette.primary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Tempelkan kartu karyawan',
            style: StarsText.headline.copyWith(fontSize: 17),
          ),
          const SizedBox(height: 6),
          ListenableBuilder(
            listenable: widget.controller,
            builder: (BuildContext context, _) {
              return Text(
                'Dekatkan kartu MIFARE Classic ke bagian atas perangkat. '
                'Sisa waktu ${widget.controller.secondsLeft} detik.',
                textAlign: TextAlign.center,
                style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
              );
            },
          ),
          const SizedBox(height: 18),
          TextButton(
            onPressed: () => widget.controller.cancel(),
            style: TextButton.styleFrom(
              foregroundColor: StarsPalette.inkMuted,
              minimumSize: const Size(0, 36),
            ),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
  }
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.controller});

  final NfcController controller;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late final TextEditingController _baseUrl = TextEditingController(
    text: widget.controller.settings.baseUrl,
  );
  late final TextEditingController _keyA = TextEditingController(
    text: widget.controller.settings.keyAHex,
  );
  late final TextEditingController _start = TextEditingController(
    text: '${widget.controller.settings.startSector}',
  );
  late final TextEditingController _max = TextEditingController(
    text: '${widget.controller.settings.maxSectors}',
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _baseUrl.dispose();
    _keyA.dispose();
    _start.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final bool ok = await widget.controller.saveSettings(
      NfcSettings(
        baseUrl: _baseUrl.text,
        keyAHex: _keyA.text.trim().toUpperCase(),
        startSector: int.tryParse(_start.text.trim()) ?? 0,
        maxSectors: int.tryParse(_max.text.trim()) ?? 0,
      ),
    );
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _saving = false;
        _error = widget.controller.error;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    TextInputType? keyboardType,
    bool mono = false,
  }) {
    return StarsCard(
      radius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: TextField(
        controller: controller,
        autocorrect: false,
        keyboardType: keyboardType,
        style: mono
            ? StarsText.mono.copyWith(fontSize: 13, color: StarsPalette.ink)
            : StarsText.body.copyWith(fontSize: 13, color: StarsPalette.ink),
        decoration: InputDecoration(
          border: InputBorder.none,
          labelText: label,
          labelStyle: StarsText.label.copyWith(fontSize: 11),
          hintText: hint,
          hintStyle: StarsText.body.copyWith(
            fontSize: 12.5,
            color: StarsPalette.inkFaint,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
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
        child: SingleChildScrollView(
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
              const Text('PENGATURAN NFC', style: StarsText.overline),
              const SizedBox(height: 6),
              Text(
                'Pembaca kartu',
                style: StarsText.headline.copyWith(fontSize: 18),
              ),
              const SizedBox(height: 5),
              Text(
                'Base URL kosong = memakai server ERP yang aktif di aplikasi. '
                'Kartu desktop memakai Key A FFFFFFFFFFFF, mulai sector 1.',
                style: StarsText.body.copyWith(fontSize: 11.5, height: 1.5),
              ),
              const SizedBox(height: 14),
              _field(_baseUrl, 'Base URL (opsional)', 'https://api.contoh.id'),
              const SizedBox(height: 8),
              _field(_keyA, 'Key A (hex)', 'FFFFFFFFFFFF', mono: true),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _field(
                      _start,
                      'Sector awal',
                      '1',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _field(
                      _max,
                      'Maks. sector',
                      '10',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: StarsText.label.copyWith(
                    fontSize: 10.5,
                    color: StarsPalette.absent,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Simpan'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
