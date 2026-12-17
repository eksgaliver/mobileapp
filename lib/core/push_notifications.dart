import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const String alertChannelId = 'stars_alerts';
const String alertChannelName = 'Peringatan Perusahaan';
const String alertChannelDescription =
    'Pemberitahuan penting dengan nada dering dan getaran.';

/// Dering "Terima DO" dan notifikasi urgent lain: memakai `res/raw/terimado.mp3`
/// (bukan nada bawaan HP).
const String doAlertChannelId = 'stars_do_v1';
const String doAlertChannelName = 'DO Perusahaan';
const String doAlertChannelDescription =
    'Dering Terima DO dengan nada terimaDO.';

/// Pemberitahuan kecil/pengumuman: `res/raw/notifikasi.mp3`, bunyi sekali.
const String infoAlertChannelId = 'stars_info_v1';
const String infoAlertChannelName = 'Pemberitahuan Perusahaan';
const String infoAlertChannelDescription =
    'Pemberitahuan kecil dengan nada notifikasi, sekali bunyi.';

const String silentAlertChannelId = 'stars_silent';
const String silentAlertChannelName = 'Pemberitahuan tanpa suara';

/// Nada yang dipakai satu notifikasi lokal.
enum AlertTone {
  /// Urgent (DO / tendang logout): dering `terimaDO.mp3` + getar.
  doAlert,

  /// Kecil (pengumuman/info): `notifikasi.mp3` sekali bunyi tanpa getar.
  info,

  /// Senyap.
  silent,
}

/// A normalized alert that can be rendered by the local notification plugin.
@immutable
class PushAlert {
  const PushAlert({
    required this.id,
    required this.title,
    required this.body,
    this.tone = AlertTone.info,
    this.fullScreen = false,
  });

  factory PushAlert.fromMessage(RemoteMessage message) {
    final Map<String, dynamic> data = message.data;
    final RemoteNotification? notification = message.notification;
    final String? messageId = message.messageId;
    final int? parsedId = int.tryParse(data['id']?.toString() ?? '');
    final int candidateId =
        parsedId ?? ((messageId?.hashCode ?? 7002) & 0x7fffffff);
    final int notificationId = candidateId & 0x7fffffff;

    return PushAlert(
      id: notificationId == 0 ? 7002 : notificationId,
      title: _text(
        data['title'],
        notification?.title,
        fallback: 'Pemberitahuan Perusahaan',
      ),
      body: _text(
        data['body'],
        notification?.body,
        fallback: 'Ada pembaruan yang perlu Anda periksa.',
      ),
      tone: _flag(data, 'ring', fallback: true)
          ? AlertTone.doAlert
          : AlertTone.info,
      fullScreen: _flag(data, 'full_screen'),
    );
  }

  final int id;
  final String title;
  final String body;
  final AlertTone tone;
  final bool fullScreen;

  /// Kompatibilitas: dering = nada DO.
  bool get ring => tone == AlertTone.doAlert;

  static String _text(
    Object? primary,
    Object? secondary, {
    required String fallback,
  }) {
    for (final Object? candidate in <Object?>[primary, secondary]) {
      final String value = candidate?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return fallback;
  }

  static bool _flag(
    Map<String, dynamic> data,
    String key, {
    bool fallback = false,
  }) {
    final String value = data[key]?.toString().trim().toLowerCase() ?? '';
    if (value.isEmpty) return fallback;
    return value == 'true' || value == '1' || value == 'yes' || value == 'on';
  }
}

/// Owns FCM registration and foreground/background alert presentation.
///
/// Remote push works after Firebase configuration is added; local alerts stay
/// usable when Firebase is not configured.
final class PushNotificationService {
  static final PushNotificationService instance = PushNotificationService._();

  PushNotificationService._();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  Future<void>? _localInitialization;
  bool _firebaseAttempted = false;
  bool _remotePushAvailable = false;
  String? _registrationId;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<String>? _registrationSubscription;

  bool get remotePushAvailable => _remotePushAvailable;
  String? get registrationId => _registrationId;

  Future<void> initialize() async {
    await _ensureLocalReady();
    await requestPermissions();
    await _initializeFirebase();
    await _requestFirebasePermissions();
  }

  Future<void> initializeForBackground() async {
    await _ensureLocalReady();
  }

  Future<void> dispose() async {
    await _messageSubscription?.cancel();
    await _registrationSubscription?.cancel();
  }

  Future<bool> requestPermissions({
    bool includeFullScreenIntent = false,
  }) async {
    if (kIsWeb) return false;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final AndroidFlutterLocalNotificationsPlugin? android = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final bool? granted = await android?.requestNotificationsPermission();
      if (includeFullScreenIntent) {
        await android?.requestFullScreenIntentPermission();
      }
      return granted ?? false;
    }

    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final IOSFlutterLocalNotificationsPlugin? ios = _notifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      final bool? granted = await ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return false;
  }

  Future<void> _requestFirebasePermissions() async {
    if (!_remotePushAvailable || defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }

    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    } on FirebaseException {
      // Keep local notifications usable if APNs is not configured yet.
    } on PlatformException {
      // Permission prompts are optional on simulators without APNs access.
    }
  }

  Future<void> show(PushAlert alert) async {
    await _ensureLocalReady();

    // Nada ditentukan channel Android: DO memakai terimaDO.mp3, pemberitahuan
    // kecil memakai notifikasi.mp3 (sekali bunyi), bukan nada bawaan HP.
    final (
      String channelId,
      String channelName,
      bool sound,
    ) = switch (alert.tone) {
      AlertTone.doAlert => (doAlertChannelId, doAlertChannelName, true),
      AlertTone.info => (infoAlertChannelId, infoAlertChannelName, true),
      AlertTone.silent => (silentAlertChannelId, silentAlertChannelName, false),
    };

    final NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: alert.tone == AlertTone.doAlert
            ? doAlertChannelDescription
            : infoAlertChannelDescription,
        importance: Importance.max,
        priority: Priority.high,
        playSound: sound,
        enableVibration: alert.tone == AlertTone.doAlert,
        category: alert.tone == AlertTone.doAlert
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        fullScreenIntent: alert.fullScreen,
        visibility: NotificationVisibility.public,
        styleInformation: BigTextStyleInformation(alert.body),
        ticker: 'Peringatan Perusahaan',
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: sound,
        sound: sound ? 'default' : null,
      ),
    );

    await _notifications.show(
      id: alert.id,
      title: alert.title,
      body: alert.body,
      notificationDetails: details,
      payload: 'stars_alert:${alert.id}',
    );
  }

  Future<void> _ensureLocalReady() async {
    _localInitialization ??= _initializeLocalNotifications();
    try {
      await _localInitialization;
    } catch (_) {
      _localInitialization = null;
      rethrow;
    }
  }

  Future<void> _initializeLocalNotifications() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    const InitializationSettings settings = InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_stars'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _notifications.initialize(settings: settings);

    final AndroidFlutterLocalNotificationsPlugin? android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return;

    const List<AndroidNotificationChannel> channels =
        <AndroidNotificationChannel>[
          // Dering DO: file terimaDO.mp3 dari res/raw.
          AndroidNotificationChannel(
            doAlertChannelId,
            doAlertChannelName,
            description: doAlertChannelDescription,
            importance: Importance.max,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('terimado'),
            enableVibration: true,
            showBadge: true,
          ),
          // Pemberitahuan kecil: notifikasi.mp3, sekali bunyi, tanpa getar.
          AndroidNotificationChannel(
            infoAlertChannelId,
            infoAlertChannelName,
            description: infoAlertChannelDescription,
            importance: Importance.high,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('notifikasi'),
            enableVibration: false,
            showBadge: true,
          ),
          // Kanal lama tetap dibuat untuk push FCM yang masih memakainya.
          AndroidNotificationChannel(
            alertChannelId,
            alertChannelName,
            description: alertChannelDescription,
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
            showBadge: true,
          ),
          AndroidNotificationChannel(
            silentAlertChannelId,
            silentAlertChannelName,
            description: 'Pemberitahuan perusahaan tanpa suara dan getaran.',
            importance: Importance.max,
            playSound: false,
            enableVibration: false,
            showBadge: true,
          ),
        ];
    for (final AndroidNotificationChannel channel in channels) {
      await android.createNotificationChannel(channel);
    }
  }

  Future<void> _initializeFirebase() async {
    if (_firebaseAttempted || kIsWeb) return;
    _firebaseAttempted = true;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      _messageSubscription = FirebaseMessaging.onMessage.listen(
        _handleForegroundMessage,
      );
      _registrationSubscription = FirebaseMessaging.instance.onRegistered
          .listen((String registrationId) => _registrationId = registrationId);
      _remotePushAvailable = true;
      await FirebaseMessaging.instance.register();
    } catch (error) {
      _remotePushAvailable = false;
      debugPrint('Remote push is not configured: $error');
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    unawaited(_showForegroundAlert(message));
  }

  Future<void> _showForegroundAlert(RemoteMessage message) async {
    try {
      await show(PushAlert.fromMessage(message));
    } catch (error) {
      debugPrint('Unable to show foreground notification: $error');
    }
  }
}

/// FCM entry point used when the app is backgrounded or terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await PushNotificationService.instance.initializeForBackground();

  // Notification payloads are rendered by FCM through the native stars_alerts
  // channel. Data-only messages are rendered here so Dart can control ringing.
  if (message.notification == null) {
    await PushNotificationService.instance.show(PushAlert.fromMessage(message));
  }
}
