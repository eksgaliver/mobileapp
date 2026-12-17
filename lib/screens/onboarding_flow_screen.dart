import 'package:material_ui/material_ui.dart';

import '../core/onboarding_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import 'onboarding_video_screen.dart';

/// Onboarding karyawan baru: konfirmasi biodata, baca materi HRD, lalu
/// selesaikan onboarding. Semua langkah memakai endpoint yang sama dengan
/// dashboard web (`/onboarding/me`, `/review`, `/complete`).
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  OnboardingState? _data;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final OnboardingState data = await OnboardingService.instance.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = onboardingErrorMessage(error);
      });
    }
  }

  Future<void> _review() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      final OnboardingState data = await OnboardingService.instance.review();
      if (!mounted) return;
      setState(() {
        _data = data;
        _busy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Biodata dikonfirmasi. Lanjut baca materi HRD.'),
          ),
        );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _actionError = onboardingErrorMessage(error);
      });
    }
  }

  Future<void> _complete() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      final OnboardingState data = await OnboardingService.instance.complete();
      if (!mounted) return;
      setState(() {
        _data = data;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _actionError = onboardingErrorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final OnboardingState? data = _data;
    final OnboardingProgress? progress = data?.progress;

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
                    GhostIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('KARYAWAN BARU', style: StarsText.overline),
                          SizedBox(height: 6),
                          Text('Onboarding', style: StarsText.display),
                        ],
                      ),
                    ),
                    if (progress != null)
                      StatusBadge(
                        label: progress.completed
                            ? 'Selesai'
                            : progress.reviewed
                            ? 'Berjalan'
                            : 'Biodata',
                        color: progress.completed
                            ? StarsPalette.present
                            : StarsPalette.primary,
                        dense: true,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Konfirmasi biodata Anda, baca materi dari HRD, lalu tutup '
                  'onboarding. Status ini sama dengan yang dilihat HRD di web.',
                  style: StarsText.body.copyWith(fontSize: 12.5, height: 1.55),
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
                  _Steps(progress: data.progress),
                  const SizedBox(height: 16),
                  _BiodataCard(
                    employee: data.employee,
                    progress: data.progress,
                    busy: _busy,
                    onReview: _review,
                  ),
                  const SizedBox(height: 20),
                  SectionHeader(
                    title: 'Materi dari HRD',
                    eyebrow: 'Langkah 2',
                    trailing: Text(
                      '${data.contents.length} materi',
                      style: StarsText.label.copyWith(fontSize: 10.5),
                    ),
                  ),
                  if (data.contents.isEmpty)
                    StarsCard(
                      radius: 16,
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Belum ada materi onboarding yang dipublikasikan HRD.',
                        style: StarsText.body.copyWith(fontSize: 12),
                      ),
                    )
                  else
                    for (final OnboardingContent content in data.contents)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ContentCard(content: content),
                      ),
                  const SizedBox(height: 16),
                  if (_actionError != null) ...<Widget>[
                    _ErrorCard(message: _actionError!, onRetry: _load),
                    const SizedBox(height: 14),
                  ],
                  if (data.progress.completed)
                    _CompletedCard(completedAt: data.progress.completedAt!)
                  else ...<Widget>[
                    ChromeButton(
                      label: _busy
                          ? 'Menyimpan...'
                          : data.progress.reviewed
                          ? 'Selesaikan onboarding'
                          : 'Konfirmasi biodata dulu',
                      icon: data.progress.reviewed
                          ? Icons.verified_user_rounded
                          : Icons.lock_clock_rounded,
                      onPressed: data.progress.reviewed && !_busy
                          ? _complete
                          : null,
                      height: 50,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      data.progress.reviewed
                          ? 'Setelah selesai, onboarding tertutup dan HRD '
                                'melihat status lengkap di dashboard.'
                          : 'Tombol aktif setelah biodata dikonfirmasi.',
                      textAlign: TextAlign.center,
                      style: StarsText.label.copyWith(
                        fontSize: 10.5,
                        color: StarsPalette.inkFaint,
                      ),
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
}

class _Steps extends StatelessWidget {
  const _Steps({required this.progress});

  final OnboardingProgress progress;

  @override
  Widget build(BuildContext context) {
    final List<(String, bool)> steps = <(String, bool)>[
      ('Biodata', progress.reviewed),
      ('Materi', progress.reviewed),
      ('Selesai', progress.completed),
    ];
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < steps.length; i += 1) ...<Widget>[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  color: steps[i].$2
                      ? StarsPalette.present
                      : StarsPalette.border,
                ),
              ),
            Column(
              children: <Widget>[
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: steps[i].$2
                        ? StarsPalette.present
                        : StarsPalette.surfaceSunken,
                    border: Border.all(
                      color: steps[i].$2
                          ? StarsPalette.present
                          : StarsPalette.border,
                    ),
                  ),
                  child: steps[i].$2
                      ? const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        )
                      : Text(
                          '${i + 1}',
                          style: StarsText.label.copyWith(
                            fontSize: 10.5,
                            color: StarsPalette.inkMuted,
                          ),
                        ),
                ),
                const SizedBox(height: 5),
                Text(
                  steps[i].$1,
                  style: StarsText.label.copyWith(
                    fontSize: 9.5,
                    color: steps[i].$2
                        ? StarsPalette.present
                        : StarsPalette.inkMuted,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BiodataCard extends StatelessWidget {
  const _BiodataCard({
    required this.employee,
    required this.progress,
    required this.busy,
    required this.onReview,
  });

  final OnboardingEmployee employee;
  final OnboardingProgress progress;
  final bool busy;
  final Future<void> Function() onReview;

  static const List<String> _months = <String>[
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

  String? _date(String? value) {
    if (value == null) return null;
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return '${parsed.day} ${_months[parsed.month - 1]} ${parsed.year}';
  }

  @override
  Widget build(BuildContext context) {
    final List<(String, String?)> rows = <(String, String?)>[
      ('ID karyawan', employee.code),
      ('Nama lengkap', employee.fullName),
      ('Nama panggilan', employee.nickname),
      ('Jabatan', employee.department),
      ('Wilayah', employee.region),
      ('Email', employee.email),
      ('Telepon', employee.phone),
      ('Alamat', employee.address),
      ('Tanggal gabung', _date(employee.joinDate)),
    ];

    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text('BIODATA KARYAWAN', style: StarsText.overline),
              ),
              if (progress.reviewed)
                StatusBadge(
                  label: progress.reviewedAt == null
                      ? 'Dikonfirmasi'
                      : 'Dikonfirmasi ${_date(progress.reviewedAt!.toIso8601String())}',
                  color: StarsPalette.present,
                  dense: true,
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (final (String, String?) row in rows)
            if (row.$2 != null && row.$2!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 96,
                      child: Text(
                        row.$1,
                        style: StarsText.label.copyWith(
                          fontSize: 10.5,
                          color: StarsPalette.inkFaint,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        row.$2!,
                        style: StarsText.body.copyWith(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 6),
          if (!progress.reviewed)
            ChromeButton(
              label: busy ? 'Menyimpan...' : 'Biodata sudah sesuai',
              icon: busy ? null : Icons.fact_check_rounded,
              onPressed: busy ? null : () => onReview(),
              height: 46,
            )
          else
            Text(
              'Biodata sudah dikonfirmasi. Bila ada yang salah, ajukan '
              'perubahan lewat HRD.',
              style: StarsText.label.copyWith(
                fontSize: 10.5,
                height: 1.5,
                color: StarsPalette.inkFaint,
              ),
            ),
        ],
      ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({required this.content});

  final OnboardingContent content;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(content.title, style: StarsText.title.copyWith(fontSize: 13.5)),
          const SizedBox(height: 6),
          Text(
            content.body,
            style: StarsText.body.copyWith(fontSize: 12, height: 1.55),
          ),
          if (content.hasVideo) ...<Widget>[
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => OnboardingVideoScreen(
                    contentId: content.id,
                    title: content.videoTitle?.trim().isNotEmpty == true
                        ? content.videoTitle!
                        : content.title,
                  ),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: StarsPalette.secondary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: StarsPalette.secondary.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.play_circle_fill_rounded,
                      size: 18,
                      color: StarsPalette.secondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        content.videoTitle?.trim().isNotEmpty == true
                            ? 'Tonton video · ${content.videoTitle}'
                            : 'Tonton video edukasi',
                        style: StarsText.label.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: StarsPalette.secondary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: StarsPalette.secondary,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (content.linkUrl != null &&
              content.linkUrl!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(
                  Icons.link_rounded,
                  size: 14,
                  color: StarsPalette.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    content.linkUrl!,
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      color: StarsPalette.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CompletedCard extends StatelessWidget {
  const _CompletedCard({required this.completedAt});

  final DateTime completedAt;

  static const List<String> _months = <String>[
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

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(16),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFE9F9EF), Color(0xFFF7FBF8)],
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.verified_rounded,
            size: 22,
            color: StarsPalette.present,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Onboarding selesai',
                  style: StarsText.title.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  'Dikonfirmasi ${completedAt.day} '
                  '${_months[completedAt.month - 1]} ${completedAt.year}. '
                  'HRD melihat status lengkap di dashboard.',
                  style: StarsText.body.copyWith(fontSize: 11.5),
                ),
              ],
            ),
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
          TextButton(
            onPressed: () => onRetry(),
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}
