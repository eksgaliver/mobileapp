import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stars/core/push_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PushAlert', () {
    test('uses data values and normalizes alert flags', () {
      const RemoteMessage message = RemoteMessage(
        messageId: 'message-1',
        data: <String, dynamic>{
          'id': '-42',
          'title': '  Data title  ',
          'body': 'Data body',
          'ring': 'OFF',
          'full_screen': 'YES',
        },
        notification: RemoteNotification(
          title: 'Notification title',
          body: 'Notification body',
        ),
      );

      final PushAlert alert = PushAlert.fromMessage(message);

      expect(alert.id, greaterThan(0));
      expect(alert.id, lessThanOrEqualTo(0x7fffffff));
      expect(alert.title, 'Data title');
      expect(alert.body, 'Data body');
      expect(alert.ring, isFalse);
      expect(alert.fullScreen, isTrue);
    });

    test('falls back to notification text and rings by default', () {
      const RemoteMessage message = RemoteMessage(
        messageId: 'message-2',
        data: <String, dynamic>{'title': '   '},
        notification: RemoteNotification(
          title: 'Notification title',
          body: 'Notification body',
        ),
      );

      final PushAlert alert = PushAlert.fromMessage(message);

      expect(alert.title, 'Notification title');
      expect(alert.body, 'Notification body');
      expect(alert.ring, isTrue);
      expect(alert.fullScreen, isFalse);
      expect(PushAlert.fromMessage(message).id, alert.id);
    });

    test('uses safe defaults when the payload has no text or id', () {
      final PushAlert alert = PushAlert.fromMessage(const RemoteMessage());

      expect(alert.id, 7002);
      expect(alert.title, 'Pemberitahuan S.T.A.R.S');
      expect(alert.body, 'Ada pembaruan yang perlu Anda periksa.');
      expect(alert.ring, isTrue);
    });
  });

  test(
    'configures ringing channels and avoids duplicate background alerts',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      FlutterLocalNotificationsPlatform.instance =
          AndroidFlutterLocalNotificationsPlugin();
      const MethodChannel channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final List<MethodCall> calls = <MethodCall>[];
      final TestDefaultBinaryMessenger messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        debugDefaultTargetPlatformOverride = null;
      });

      await PushNotificationService.instance.show(
        const PushAlert(
          id: 7002,
          title: 'Test alert',
          body: 'Background alert body',
          tone: AlertTone.doAlert,
          fullScreen: true,
        ),
      );

      final List<MethodCall> channelCalls = calls
          .where(
            (MethodCall call) => call.method == 'createNotificationChannel',
          )
          .toList();
      expect(
        channelCalls.map(
          (MethodCall call) =>
              (call.arguments as Map<dynamic, dynamic>)['id'] as String,
        ),
        <String>[
          doAlertChannelId,
          infoAlertChannelId,
          alertChannelId,
          silentAlertChannelId,
        ],
      );
      final Map<dynamic, dynamic> alertChannel =
          channelCalls.first.arguments as Map<dynamic, dynamic>;
      expect(alertChannel['importance'], Importance.max.value);
      expect(alertChannel['playSound'], isTrue);
      expect(alertChannel['enableVibration'], isTrue);

      MethodCall showCall() =>
          calls.singleWhere((MethodCall call) => call.method == 'show');
      Map<dynamic, dynamic> showArguments() =>
          showCall().arguments as Map<dynamic, dynamic>;
      Map<dynamic, dynamic> notificationDetails() =>
          showArguments()['platformSpecifics'] as Map<dynamic, dynamic>;

      expect(showArguments()['id'], 7002);
      expect(showArguments()['title'], 'Test alert');
      expect(showArguments()['payload'], 'stars_alert:7002');
      expect(notificationDetails()['channelId'], doAlertChannelId);
      expect(notificationDetails()['playSound'], isTrue);
      expect(notificationDetails()['enableVibration'], isTrue);
      expect(notificationDetails()['fullScreenIntent'], isTrue);

      await firebaseMessagingBackgroundHandler(
        const RemoteMessage(
          messageId: 'data-only',
          data: <String, dynamic>{'title': 'Data only'},
        ),
      );
      expect(
        calls.where((MethodCall call) => call.method == 'show'),
        hasLength(2),
      );

      await firebaseMessagingBackgroundHandler(
        const RemoteMessage(
          messageId: 'native-notification',
          notification: RemoteNotification(title: 'Native alert'),
          data: <String, dynamic>{'force_display': 'true'},
        ),
      );
      expect(
        calls.where((MethodCall call) => call.method == 'show'),
        hasLength(2),
      );
    },
  );
}
