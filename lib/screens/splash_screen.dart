import 'package:material_ui/material_ui.dart';

import '../core/app_identity.dart';
import '../core/app_scope.dart';
import '../core/auth_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';
import 'app_shell.dart';
import 'change_password_screen.dart';
import 'onboarding_screen.dart';

/// Brand splash: the chrome mark resolves out of black, then the wordmark.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  late final Animation<double> _markIn = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
  );

  late final Animation<double> _wordIn = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.28, 0.80, curve: Curves.easeOutCubic),
  );

  late final Animation<double> _footIn = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.55, 1.0, curve: Curves.easeOut),
  );

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 2550), _enter);
  }

  /// Auto-login: bila token masih tersimpan dan belum kedaluwarsa, langsung
  /// masuk ke workspace seperti web; hanya sesi kosong yang ke onboarding.
  Future<void> _enter() async {
    if (!mounted) return;
    final StoredSession? stored = await AuthService.instance.restoreSession();
    // Token yang masih berlaku diperpanjang (rolling 12 jam) sekaligus
    // menyegarkan role dari server; offline tetap memakai sesi tersimpan.
    final StoredSession? session = stored == null
        ? null
        : await AuthService.instance.refreshSession();
    if (!mounted) return;

    if (session != null) {
      AppScope.read(context).signIn(
        session.identity ?? session.displayName ?? 'Pengguna',
        role: session.role,
        displayName: session.displayName,
        accountRole: session.accountRole,
        hasEmployeeLink: session.hasEmployeeLink,
      );
      // Sinkronkan guard onboarding dengan server (mis. sandi sudah diganti
      // dari web), lalu kunci workspace bila masih wajib ganti sandi.
      bool mustChange = session.mustChangePassword;
      final bool? remote = await AuthService.instance
          .mustChangePasswordOnServer(token: session.token);
      if (!mounted) return;
      if (remote != null && remote != mustChange) {
        mustChange = remote;
        await AuthTokenStore.instance.setMustChangePassword(remote);
        if (!mounted) return;
      }
      if (mustChange) {
        _open(
          ChangePasswordScreen(
            forced: true,
            identity: session.identity ?? session.displayName,
          ),
        );
        return;
      }
      _open(const AppShell());
      return;
    }
    _open(const OnboardingScreen());
  }

  void _open(Widget page) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 620),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Center(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (BuildContext context, Widget? _) {
                  final double mark = _markIn.value;
                  final double word = _wordIn.value;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Transform.scale(
                        scale: 0.86 + 0.14 * mark,
                        child: Opacity(
                          opacity: mark,
                          child: const BrandMark(size: 168),
                        ),
                      ),
                      const SizedBox(height: 34),
                      Opacity(
                        opacity: word,
                        child: ChromeText(
                          AppIdentity.name,
                          style: StarsText.wordmark.copyWith(
                            fontSize: 30,
                            letterSpacing: 4 + 8 * (1 - word),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Opacity(
                        opacity: word * 0.9,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Text(
                            'STRIVE TO ACHIEVE REVOLUTIONARY SOLUTION',
                            textAlign: TextAlign.center,
                            style: StarsText.overline.copyWith(
                              fontSize: 10,
                              letterSpacing: 2.2,
                              height: 1.6,
                              color: StarsPalette.inkFaint,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            Positioned(
              left: 32,
              right: 32,
              bottom: 56,
              child: AnimatedBuilder(
                animation: _footIn,
                builder: (BuildContext context, Widget? _) {
                  return Opacity(
                    opacity: _footIn.value,
                    child: Column(
                      children: <Widget>[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: SizedBox(
                            height: 2,
                            child: LinearProgressIndicator(
                              value: _footIn.value,
                              backgroundColor: StarsPalette.border,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                StarsPalette.silver,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
