import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../widgets/charts.dart';
import '../widgets/chrome.dart';
import 'login_screen.dart';

/// Three-slide product tour that mirrors the Stitch onboarding layout:
/// wordmark header, swipeable feature canvases, pagination pills and a chrome CTA.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  static const int _slideCount = 3;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    _controller.animateToPage(
      index,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _openLogin() async {
    await Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 480),
        pageBuilder: (_, _, _) => const LoginScreen(),
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _showEcosystem() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) {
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
              const SizedBox(height: 20),
              Text(
                'Ekosistem Perusahaan',
                style: StarsText.headline.copyWith(fontSize: 18),
              ),
              const SizedBox(height: 6),
              Text(
                'Satu akun untuk absensi, operasional lapangan, dan KPI.',
                style: StarsText.body.copyWith(fontSize: 12.5),
              ),
              const SizedBox(height: 18),
              const _EcosystemRow(
                icon: Icons.fact_check_rounded,
                title: 'Absensi terpadu',
                detail: 'Presensi selfie dengan geofence titik shift dan rekap harian otomatis.',
              ),
              const SizedBox(height: 14),
              const _EcosystemRow(
                icon: Icons.insights_rounded,
                title: 'Kinerja & target',
                detail: 'Target, realisasi tonase, dan KPI per wilayah dalam satu laporan.',
              ),
              const SizedBox(height: 14),
              const _EcosystemRow(
                icon: Icons.groups_rounded,
                title: 'Tim terhubung',
                detail: 'Direktori karyawan, approval, dan informasi perusahaan dalam satu aplikasi.',
              ),
              const SizedBox(height: 20),
              ChromeButton(
                label: 'Masuk ke akun',
                icon: Icons.arrow_forward_rounded,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _openLogin();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          child: Column(
            children: <Widget>[
              const _Wordmark(),
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (int index) => setState(() => _index = index),
                  children: const <Widget>[
                    _SlideAbsensi(),
                    _SlideRekap(),
                    _SlideLayanan(),
                  ],
                ),
              ),
              _Pagination(count: _slideCount, index: _index, onSelected: _goTo),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                child: Column(
                  children: <Widget>[
                    ChromeButton(
                      label: 'Masuk ke akun',
                      icon: Icons.arrow_forward_rounded,
                      onPressed: _openLogin,
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _showEcosystem,
                      style: TextButton.styleFrom(
                        foregroundColor: StarsPalette.inkMuted,
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.1,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text('Kenali ekosistem perusahaan'),
                          SizedBox(width: 6),
                          Icon(Icons.north_east_rounded, size: 14),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Column(
        children: <Widget>[
          Text(
            'WELCOME TO',
            style: StarsText.overline.copyWith(
              fontSize: 9.5,
              letterSpacing: 3.4,
            ),
          ),
          const SizedBox(height: 8),
          ChromeText(
            'Portal',
            style: const TextStyle(
              fontSize: 32,
              height: 1.05,
              fontWeight: FontWeight.w700,
              letterSpacing: 8,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Sparkle(size: 7, opacity: 0.55),
              const SizedBox(width: 8),
              Text(
                'EVERYTHING AT ONCE',
                style: StarsText.overline.copyWith(
                  fontSize: 9.5,
                  letterSpacing: 2.8,
                ),
              ),
              const SizedBox(width: 8),
              const Sparkle(size: 7, opacity: 0.55),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.count,
    required this.index,
    required this.onSelected,
  });

  final int count;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < count; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 6),
          GestureDetector(
            onTap: () => onSelected(i),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              width: i == index ? 22 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i == index
                    ? StarsPalette.silver
                    : StarsPalette.borderStrong,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Shared slide scaffold: mock canvas, floating capsule, headline and copy.
class _SlideFrame extends StatelessWidget {
  const _SlideFrame({
    required this.capsule,
    required this.capsuleColor,
    required this.title,
    required this.description,
    required this.child,
  });

  final String capsule;
  final Color capsuleColor;
  final String title;
  final String description;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                SizedBox(
                  width: double.infinity,
                  height: 262,
                  child: StarsCard(
                    radius: 28,
                    padding: const EdgeInsets.all(13),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[Color(0xFFE8F1FF), Color(0xFFF3EDFF)],
                    ),
                    borderGradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[Colors.white, Color(0xFFDCE7FF)],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 4),
                        child,
                        const Spacer(),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  bottom: -11,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _Capsule(text: capsule, color: capsuleColor),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            Text(
              title,
              textAlign: TextAlign.center,
              style: StarsText.headline.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                description,
                textAlign: TextAlign.center,
                style: StarsText.body.copyWith(fontSize: 12.5, height: 1.65),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: StarsPalette.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: StarsPalette.borderStrong),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF1B2A4A).withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 7),
          Text(
            text,
            style: StarsText.label.copyWith(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: StarsPalette.ink,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _MockTopBar extends StatelessWidget {
  const _MockTopBar({
    required this.icon,
    required this.label,
    required this.title,
    required this.badge,
    required this.badgeColor,
    required this.meta,
  });

  final IconData icon;
  final String label;
  final String title;
  final String badge;
  final Color badgeColor;
  final String meta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: Colors.white.withValues(alpha: 0.04),
                  border: Border.all(color: StarsPalette.borderStrong),
                ),
                child: Icon(icon, size: 16, color: StarsPalette.silver),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: StarsText.mono.copyWith(
                              fontSize: 8.5,
                              letterSpacing: 1.2,
                              color: StarsPalette.inkFaint,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Container(
                          width: 4,
                          height: 4,
                          decoration: const BoxDecoration(
                            color: StarsPalette.present,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: StarsText.title.copyWith(fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  StatusBadge(label: badge, color: badgeColor, dense: true),
                  const SizedBox(height: 4),
                  Text(
                    meta,
                    style: StarsText.label.copyWith(
                      fontSize: 8.5,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 11),
          const Hairline(),
        ],
      ),
    );
  }
}

class _SlideAbsensi extends StatelessWidget {
  const _SlideAbsensi();

  @override
  Widget build(BuildContext context) {
    return _SlideFrame(
      capsule: 'Presensi realtime & terverifikasi',
      capsuleColor: StarsPalette.present,
      title: 'Absensi Harian',
      description: 'Presensi dengan selfie, geofence titik shift, dan rekap otomatis — dari kantor maupun pool.',
      child: Column(
        children: <Widget>[
          const _MockTopBar(
            icon: Icons.calendar_today_rounded,
            label: 'NOVEMBER 2026',
            title: 'Siklus Absensi Terpadu',
            badge: '99,2% Presisi',
            badgeColor: StarsPalette.present,
            meta: 'ABSENSI HARIAN',
          ),
          const _MicroCalendar(),
          const SizedBox(height: 10),
          const _CheckInRow(),
        ],
      ),
    );
  }
}

class _MicroCalendar extends StatelessWidget {
  const _MicroCalendar();

  static const List<String> _days = <String>[
    'SEN',
    'SEL',
    'RAB',
    'KAM',
    'JUM',
    'SAB',
    'MIN',
  ];

  @override
  Widget build(BuildContext context) {
    const List<String> dates = <String>[
      '19',
      '20',
      '21',
      '22',
      '23',
      '24',
      '25',
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 9, 8, 8),
      decoration: BoxDecoration(
        color: StarsPalette.surfaceSunken,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              for (final String day in _days)
                Expanded(
                  child: Text(
                    day,
                    textAlign: TextAlign.center,
                    style: StarsText.label.copyWith(
                      fontSize: 7.5,
                      letterSpacing: 0.4,
                      color: StarsPalette.inkFaint,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              for (int i = 0; i < dates.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Container(
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i >= 2 && i <= 4
                            ? StarsPalette.present.withValues(alpha: 0.14)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: i == 5
                            ? Border.all(color: StarsPalette.silver)
                            : null,
                      ),
                      child: Text(
                        dates[i],
                        style: StarsText.mono.copyWith(
                          fontSize: 10.5,
                          color: i == 5
                              ? StarsPalette.ink
                              : i >= 2 && i <= 4
                              ? StarsPalette.present
                              : StarsPalette.inkFaint,
                          fontWeight: i == 5
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CheckInRow extends StatelessWidget {
  const _CheckInRow();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFFF0F5FF), Color(0xFFE8F1FF)],
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: StarsPalette.border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: StarsPalette.chromeSoft,
            ),
            child: const Icon(
              Icons.face_retouching_natural_rounded,
              size: 16,
              color: Color(0xFFFFFFFF),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '07.05 WIB',
                  style: StarsText.mono.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: StarsPalette.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.verified_user_rounded,
                      size: 10,
                      color: StarsPalette.present,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Biometrik terverifikasi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StarsText.label.copyWith(
                          fontSize: 9,
                          color: StarsPalette.present,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                'Shift Pagi',
                style: StarsText.title.copyWith(
                  fontSize: 11,
                  color: StarsPalette.silver,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Pool Pekanbaru',
                style: StarsText.label.copyWith(
                  fontSize: 8.5,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SlideRekap extends StatelessWidget {
  const _SlideRekap();

  @override
  Widget build(BuildContext context) {
    return _SlideFrame(
      capsule: 'Target & realisasi terpantau',
      capsuleColor: StarsPalette.present,
      title: 'Kinerja & Rekap Bulanan',
      description: 'Pantau target netto, realisasi tonase, dan omset per wilayah dengan angka yang sama seperti laporan operasional.',
      child: Column(
        children: <Widget>[
          const _MockTopBar(
            icon: Icons.insights_rounded,
            label: '#RPT-1204 · REKAP',
            title: 'Riau · November 2026',
            badge: 'Di atas target',
            badgeColor: StarsPalette.chromeMid,
            meta: 'Realisasi bulanan',
          ),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFFF0F5FF), Color(0xFFEAF1FF)],
              ),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: StarsPalette.border),
            ),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: StarsPalette.present,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Target 300.000 kg',
                      style: StarsText.title.copyWith(fontSize: 10.5),
                    ),
                    const Spacer(),
                    const StatusBadge(
                      label: '96%',
                      color: StarsPalette.present,
                      dense: true,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Text(
                      'Progres realisasi',
                      style: StarsText.label.copyWith(fontSize: 9),
                    ),
                    const Spacer(),
                    Text(
                      '95% tercapai',
                      style: StarsText.label.copyWith(
                        fontSize: 9,
                        color: StarsPalette.present,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Meter(value: 0.95, height: 7),
                const SizedBox(height: 9),
                const Hairline(),
                const SizedBox(height: 7),
                Row(
                  children: <Widget>[
                    Text(
                      'Wilayah Riau',
                      style: StarsText.mono.copyWith(
                        fontSize: 8.5,
                        color: StarsPalette.inkFaint,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'Sisa 5 hari',
                      style: StarsText.mono.copyWith(
                        fontSize: 8.5,
                        color: StarsPalette.late,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: StarsPalette.surfaceSunken,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: StarsPalette.border),
            ),
            child: Row(
              children: <Widget>[
                Text(
                  'Ambang KPI',
                  style: StarsText.label.copyWith(fontSize: 10),
                ),
                const Spacer(),
                Text(
                  '88% minimum',
                  style: StarsText.mono.copyWith(
                    fontSize: 9.5,
                    color: StarsPalette.late,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SlideLayanan extends StatelessWidget {
  const _SlideLayanan();

  @override
  Widget build(BuildContext context) {
    return _SlideFrame(
      capsule: 'Bantuan untuk semua peran',
      capsuleColor: StarsPalette.chromeMid,
      title: 'Layanan & Informasi',
      description: 'Kirim aduan, baca informasi perusahaan, dan ikuti materi onboarding — untuk karyawan, supir, maupun supervisor.',
      child: Column(
        children: <Widget>[
          const _MockTopBar(
            icon: Icons.support_agent_rounded,
            label: '#TK-2048 · BANTUAN',
            title: 'Layanan Staf',
            badge: 'SLA < 15 mnt',
            badgeColor: StarsPalette.permit,
            meta: 'Terbuka semua peran',
          ),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFFF1F5FF), Color(0xFFEAF1FF)],
              ),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: StarsPalette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: StarsPalette.borderStrong),
                      ),
                      child: Text(
                        'Kategori: Fasilitas',
                        style: StarsText.mono.copyWith(
                          fontSize: 8.5,
                          color: StarsPalette.silver,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: StarsPalette.present,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Prioritas otomatis',
                      style: StarsText.label.copyWith(
                        fontSize: 8.5,
                        color: StarsPalette.inkMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  '“Setiap peran—karyawan, supir, hingga supervisor—memiliki hak bantuan setara tanpa batasan hierarki.”',
                  style: StarsText.body.copyWith(
                    fontSize: 11,
                    height: 1.55,
                    color: StarsPalette.ink,
                  ),
                ),
                const SizedBox(height: 9),
                const Hairline(),
                const SizedBox(height: 7),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.lock_rounded,
                      size: 10,
                      color: StarsPalette.inkMuted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Anonim & terlindungi',
                      style: StarsText.label.copyWith(fontSize: 8.5),
                    ),
                    const Spacer(),
                    Text(
                      'Respon 24/7',
                      style: StarsText.label.copyWith(
                        fontSize: 8.5,
                        color: StarsPalette.present,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: StarsPalette.surfaceSunken,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: StarsPalette.border),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.confirmation_number_rounded,
                  size: 13,
                  color: StarsPalette.silver,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Kirim aspirasi sekali ketuk',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: StarsText.label.copyWith(
                      fontSize: 10,
                      color: StarsPalette.ink,
                    ),
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 13,
                  color: StarsPalette.silver,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EcosystemRow extends StatelessWidget {
  const _EcosystemRow({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: StarsPalette.surfaceSunken,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: StarsPalette.borderStrong),
          ),
          child: Icon(icon, size: 15, color: StarsPalette.silver),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: StarsText.title.copyWith(fontSize: 13)),
              const SizedBox(height: 2),
              Text(detail, style: StarsText.body.copyWith(fontSize: 11.5)),
            ],
          ),
        ),
      ],
    );
  }
}
