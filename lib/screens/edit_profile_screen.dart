import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_client.dart';
import '../core/profile_photo.dart';
import '../core/profile_request.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Edit profil karyawan: nama panggilan, telepon, alamat, dan foto. Semua
/// perubahan dikirim sebagai pengajuan dan baru berlaku setelah HRD setuju.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, this.focusPhoto = false});

  /// Dibuka dari kartu profil: langsung tampilkan pilihan kamera/galeri.
  final bool focusPhoto;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _nickname = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _note = TextEditingController();

  MyProfileBundle? _bundle;
  String? _photoUrl;
  String? _photoPath;
  String? _error;
  String? _notice;
  bool _loading = true;
  bool _saving = false;
  bool _focusHandled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nickname.dispose();
    _phone.dispose();
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final MyProfileBundle bundle = await fetchMyProfile();
      // Foto privat: ambil presigned URL sekali, lalu Image.network tanpa
      // header Bearer (S3 menolak dua mekanisme auth pada satu request).
      final String? photoUrl = await ProfilePhotoService.instance.urlFor(
        bundle.profile.photo,
      );
      if (!mounted) return;
      setState(() {
        _bundle = bundle;
        _photoUrl = photoUrl;
        _nickname.text = bundle.profile.nickname ?? '';
        _phone.text = bundle.profile.phone ?? '';
        _address.text = bundle.profile.address ?? '';
        _loading = false;
      });
      if (widget.focusPhoto &&
          !_focusHandled &&
          bundle.latest?.isPending != true) {
        _focusHandled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _pickPhoto();
        });
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is ApiException
            ? error.message
            : 'Profil gagal dimuat: $error';
      });
    }
  }

  Future<void> _pickPhoto() async {
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: StarsPalette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Ambil dari kamera'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final XFile? photo = await _picker.pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.front,
      imageQuality: 78,
      maxWidth: 1280,
      requestFullMetadata: false,
    );
    if (photo == null || !mounted) return;
    setState(() {
      _photoPath = photo.path;
      _notice = null;
    });
  }

  Future<void> _submit() async {
    final MyProfileBundle? bundle = _bundle;
    if (bundle == null || _saving) return;
    if (bundle.latest?.isPending == true) return;

    final bool changed =
        _nickname.text.trim() != (bundle.profile.nickname ?? '').trim() ||
        _phone.text.trim() != (bundle.profile.phone ?? '').trim() ||
        _address.text.trim() != (bundle.profile.address ?? '').trim();
    if (!changed && _photoPath == null) {
      setState(() => _error = 'Ubah minimal satu isian atau pilih foto baru.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
      _notice = null;
    });
    try {
      final ProfileChange request = await submitProfileChange(
        nickname: _nickname.text,
        phone: _phone.text,
        address: _address.text,
        note: _note.text,
        photoPath: _photoPath,
      );
      if (!mounted) return;
      setState(() {
        _bundle = MyProfileBundle(profile: bundle.profile, latest: request);
        _photoPath = null;
        _saving = false;
        _notice = 'Pengajuan terkirim. HRD akan memeriksa perubahan ini sebelum berlaku.';
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Pengajuan profil menunggu approval HRD.'),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = profileErrorText(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final MyProfileBundle? bundle = _bundle;
    final ProfileChange? latest = bundle?.latest;
    final bool pending = latest?.isPending == true;

    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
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
                        Text('PROFIL', style: StarsText.overline),
                        const SizedBox(height: 6),
                        Text(
                          'Edit profil & foto',
                          style: StarsText.display.copyWith(fontSize: 24),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null && bundle == null)
                _Banner(
                  tone: StarsPalette.absent,
                  title: 'Tidak bisa memuat profil',
                  message: _error!,
                  action: TextButton(
                    onPressed: _load,
                    child: const Text('Coba lagi'),
                  ),
                )
              else if (bundle != null) ...<Widget>[
                _PhotoCard(
                  profile: bundle.profile,
                  remoteUrl: _photoUrl,
                  pickedPath: _photoPath,
                  enabled: !pending && !_saving,
                  onPick: _pickPhoto,
                  onClear: () => setState(() => _photoPath = null),
                ),
                const SizedBox(height: 16),
                if (pending)
                  _Banner(
                    tone: StarsPalette.late,
                    title: 'Menunggu approval HRD',
                    message:
                        'Pengajuan ${_when(latest?.requestedAt)} sedang diperiksa. '
                        'Kamu bisa mengajukan lagi setelah HRD memutuskan.',
                  )
                else if (latest?.status == 'rejected')
                  _Banner(
                    tone: StarsPalette.absent,
                    title: 'Pengajuan sebelumnya ditolak',
                    message:
                        '${latest?.decisionNote ?? 'Periksa kembali data yang diajukan.'} '
                        'Perbaiki lalu kirim ulang.',
                  ),
                if (_notice != null)
                  _Banner(
                    tone: StarsPalette.present,
                    title: 'Terkirim',
                    message: _notice!,
                  ),
                if (_error != null)
                  _Banner(
                    tone: StarsPalette.absent,
                    title: 'Gagal',
                    message: _error!,
                  ),
                const SizedBox(height: 16),
                StarsCard(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('DATA PROFIL', style: StarsText.overline),
                      const SizedBox(height: 14),
                      _InfoLine(
                        label: 'Nama lengkap',
                        value: bundle.profile.fullName,
                      ),
                      const SizedBox(height: 8),
                      _InfoLine(
                        label: 'ID karyawan',
                        value: bundle.profile.code.isEmpty
                            ? '—'
                            : bundle.profile.code,
                      ),
                      const SizedBox(height: 8),
                      _InfoLine(
                        label: 'Email',
                        value: (bundle.profile.email ?? '').isEmpty
                            ? 'Belum diisi'
                            : bundle.profile.email!,
                        hint: 'Email dikelola HRD',
                      ),
                      const SizedBox(height: 18),
                      const Hairline(),
                      const SizedBox(height: 16),
                      _Field(
                        label: 'Nama panggilan',
                        controller: _nickname,
                        enabled: !pending && !_saving,
                        hint: 'Nama yang tampil di beranda',
                        maxLength: 80,
                      ),
                      const SizedBox(height: 12),
                      _Field(
                        label: 'Telepon',
                        controller: _phone,
                        enabled: !pending && !_saving,
                        hint: '08xx xxxx xxxx',
                        keyboardType: TextInputType.phone,
                        maxLength: 32,
                      ),
                      const SizedBox(height: 12),
                      _Field(
                        label: 'Alamat',
                        controller: _address,
                        enabled: !pending && !_saving,
                        hint: 'Alamat domisili saat ini',
                        maxLines: 3,
                        maxLength: 500,
                      ),
                      const SizedBox(height: 12),
                      _Field(
                        label: 'Catatan untuk HRD (opsional)',
                        controller: _note,
                        enabled: !pending && !_saving,
                        hint: 'Mis. nomor telepon baru aktif bulan ini',
                        maxLines: 2,
                        maxLength: 500,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                ChromeButton(
                  label: _saving
                      ? 'Mengirim…'
                      : pending
                      ? 'Menunggu approval HRD'
                      : 'Kirim pengajuan ke HRD',
                  icon: Icons.verified_user_rounded,
                  onPressed: pending || _saving ? null : _submit,
                ),
                const SizedBox(height: 12),
                Text(
                  'Data lama tetap dipakai sampai HRD menyetujui pengajuan ini. '
                  'Perubahan foto juga mengikuti alur approval yang sama.',
                  style: StarsText.body.copyWith(
                    fontSize: 11.5,
                    color: StarsPalette.inkMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _when(DateTime? value) {
    if (value == null) return '';
    final String day = value.day.toString().padLeft(2, '0');
    final String month = value.month.toString().padLeft(2, '0');
    return '$day/$month/${value.year} '
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }
}

class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.profile,
    required this.remoteUrl,
    required this.pickedPath,
    required this.enabled,
    required this.onPick,
    required this.onClear,
  });

  final MyProfile profile;
  final String? remoteUrl;
  final String? pickedPath;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final String? remote = remoteUrl;
    final String initials = profile.fullName.trim().isEmpty
        ? 'ST'
        : profile.fullName
              .trim()
              .split(RegExp(r'\s+'))
              .take(2)
              .map((String part) => part.substring(0, 1))
              .join()
              .toUpperCase();

    Widget image;
    if (pickedPath != null) {
      image = Image.file(File(pickedPath!), fit: BoxFit.cover);
    } else if (remote != null) {
      image = Image.network(
        remote,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(initials),
      );
    } else {
      image = _fallback(initials);
    }

    return StarsCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: enabled ? onPick : null,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(width: 84, height: 84, child: image),
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: StarsPalette.chromeMid,
                      shape: BoxShape.circle,
                      border: Border.all(color: StarsPalette.surface, width: 2),
                    ),
                    child: const Icon(
                      Icons.photo_camera_rounded,
                      size: 15,
                      color: StarsPalette.voidBlack,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Foto profil',
                  style: StarsText.body.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: StarsPalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Foto baru dipakai setelah HRD menyetujui. JPG/PNG/WEBP, maks. 5 MB.',
                  style: StarsText.body.copyWith(
                    fontSize: 11.5,
                    color: StarsPalette.inkMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 4,
                  children: <Widget>[
                    TextButton(
                      onPressed: enabled ? onPick : null,
                      child: const Text('Ganti foto'),
                    ),
                    if (pickedPath != null)
                      TextButton(
                        onPressed: enabled ? onClear : null,
                        child: const Text('Batalkan'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallback(String initials) {
    return ColoredBox(
      color: StarsPalette.surfaceSunken,
      child: Center(
        child: Text(
          initials,
          style: StarsText.display.copyWith(
            fontSize: 26,
            color: StarsPalette.inkMuted,
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.enabled,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.maxLength,
  });

  final String label;
  final TextEditingController controller;
  final bool enabled;
  final String? hint;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: StarsText.label.copyWith(
            fontSize: 10.5,
            color: StarsPalette.inkMuted,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          decoration: BoxDecoration(
            color: StarsPalette.surfaceSunken,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: StarsPalette.border),
          ),
          child: TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: keyboardType,
            maxLines: maxLines,
            maxLength: maxLength,
            style: StarsText.body.copyWith(
              fontSize: 13,
              color: StarsPalette.ink,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              counterText: '',
              hintText: hint,
              hintStyle: StarsText.body.copyWith(
                fontSize: 12.5,
                color: StarsPalette.inkFaint,
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: StarsText.body.copyWith(
              fontSize: 12,
              color: StarsPalette.inkMuted,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                value,
                style: StarsText.body.copyWith(
                  fontSize: 12.5,
                  color: StarsPalette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hint != null)
                Text(
                  hint!,
                  style: StarsText.body.copyWith(
                    fontSize: 10.5,
                    color: StarsPalette.inkFaint,
                  ),
                ),
            ],
          ),
        ),
      ],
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
