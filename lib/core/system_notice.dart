import 'package:flutter/services.dart';

/// How the platform answered a request to post a tray notification.
enum SystemNoticeStatus {
  /// The notice is in the notification shade.
  shown,

  /// The OS asked the user for permission; the notice posts as soon as it is
  /// granted (Android 13+ first run).
  permissionRequested,

  /// Permission was refused, or the OS blocked the post.
  denied,

  /// No `system_notice` channel on this platform (iOS, desktop, web).
  unsupported,
}

/// Thin bridge to `MainActivity`'s `system_notice` channel.
///
/// Android is the only platform wired up today; everywhere else the calls
/// resolve to [SystemNoticeStatus.unsupported] so callers can fall back to the
/// in-app alert without a plugin dependency.
abstract final class SystemNotice {
  static const MethodChannel _channel = MethodChannel(
    'com.stars.raihanrivana/system_notice',
  );

  /// Posts the maintenance notice to the system tray.
  static Future<SystemNoticeStatus> showMaintenance({
    required String title,
    required String body,
  }) async {
    try {
      final String? status = await _channel.invokeMethod<String>(
        'showMaintenance',
        <String, String>{'title': title, 'body': body},
      );
      return switch (status) {
        'shown' => SystemNoticeStatus.shown,
        'permission_requested' => SystemNoticeStatus.permissionRequested,
        'denied' => SystemNoticeStatus.denied,
        _ => SystemNoticeStatus.unsupported,
      };
    } on MissingPluginException {
      return SystemNoticeStatus.unsupported;
    } on PlatformException {
      return SystemNoticeStatus.denied;
    }
  }
}
