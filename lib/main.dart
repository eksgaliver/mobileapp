import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'core/api_config.dart';
import 'core/app_navigation.dart';
import 'core/app_preferences.dart';
import 'core/app_scope.dart';
import 'core/app_state.dart';
import 'core/app_update.dart';
import 'core/auth_service.dart';
import 'core/connectivity_service.dart';
import 'core/company_brand.dart';
import 'core/device_presence.dart';
import 'core/location_timeline.dart';
import 'core/notification_line.dart';
import 'core/notification_line_background.dart';
import 'core/push_notifications.dart';
import 'core/session_events.dart';
import 'core/session_keeper.dart';
import 'core/spb_upload_queue.dart';
import 'core/theme.dart';
import 'screens/login_screen.dart';
import 'screens/splash_screen.dart';
import 'widgets/connectivity_banner.dart';
import 'widgets/do_alert_host.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiConfig.loadSelected();
  await AppPreferences.instance.load();
  await CompanyBrandStore.instance.load();
  // Pantau koneksi ERP: banner offline + pemulihan otomatis saat sinyal kembali.
  ConnectivityService.instance.start();
  // Bukti SPB yang dipindai saat offline diunggah otomatis ketika sinyal pulih.
  unawaited(SpbUploadQueue.instance.start());
  await PushNotificationService.instance.initialize();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: StarsPalette.surface,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const StarsApp());
}

class StarsApp extends StatefulWidget {
  const StarsApp({super.key});

  @override
  State<StarsApp> createState() => _StarsAppState();
}

class _StarsAppState extends State<StarsApp> {
  final AppState _state = AppState();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycleChanged);
    // Notification line: cek berkala, dering "Terima DO" bila Id karyawan cocok.
    NotificationLineService.instance.start();
    // Layanan latar 24/7: tetap memindai walau aplikasi ditutup, agar DO
    // masuk on-time. Tanpa sesi, start() langsung kembali.
    unawaited(NotificationLineBackground.setAppForeground(true));
    unawaited(NotificationLineBackground.start());
    // Presence perangkat untuk halaman dev/tesnotifikasi.
    DevicePresenceService.instance.start();
    // Deteksi versi terbaru di Play Store (in-app update) sekali saat start.
    AppUpdateService.instance.refresh();
    // Lanjutkan rekaman linimasa lokasi bila pengguna pernah mengaktifkannya.
    unawaited(LocationTimelineService.instance.autoStart());
    SessionEvents.instance.addListener(_handleForcedLogout);
  }

  /// Tandai aplikasi di depan/latar supaya task latar tidak membunyikan
  /// notifikasi ganda saat dering in-app sudah tampil. Saat aplikasi masuk
  /// latar, poll in-app dihentikan dan tugas berpindah ke foreground service.
  void _onLifecycleChanged(AppLifecycleState state) {
    unawaited(
      NotificationLineBackground.setAppForeground(
        state == AppLifecycleState.resumed,
      ),
    );
    if (state == AppLifecycleState.resumed) {
      NotificationLineService.instance.start();
    } else if (state == AppLifecycleState.paused) {
      NotificationLineService.instance.stop();
    }
  }

  /// "Tendang logout" dari halaman dev: bersihkan sesi lalu kembali ke login.
  void _handleForcedLogout() {
    DoAlertCenter.instance.clear();
    unawaited(SpbUploadQueue.instance.clear());
    unawaited(AuthService.instance.logout());
    unawaited(NotificationLineBackground.stop());
    _state.signOut();
    appNavigatorKey.currentState?.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  void dispose() {
    SessionEvents.instance.removeListener(_handleForcedLogout);
    _lifecycle.dispose();
    NotificationLineService.instance.stop();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: MaterialApp(
        title: 'Portal Perusahaan',
        navigatorKey: appNavigatorKey,
        debugShowCheckedModeBanner: false,
        theme: buildStarsTheme(),
        darkTheme: buildStarsTheme(),
        themeMode: ThemeMode.light,
        scrollBehavior: const _StarsScrollBehavior(),
        builder: (BuildContext context, Widget? child) {
          return MediaQuery.withClampedTextScaling(
            minScaleFactor: 1,
            maxScaleFactor: 1.2,
            child: ConnectivityBannerHost(
              child: SessionKeeper(
                child: DoAlertHost(child: child ?? const SizedBox.shrink()),
              ),
            ),
          );
        },
        home: const SplashScreen(),
      ),
    );
  }
}

class _StarsScrollBehavior extends MaterialScrollBehavior {
  const _StarsScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
    PointerDeviceKind.trackpad,
  };
}
