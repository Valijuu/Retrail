import 'dart:io' show Platform;

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Android 13+ notification permission, which keeps the recording service
/// (and so the announcements) reliable with the screen off (#166). iOS has no
/// such permission for the service and always counts as granted. A seam for
/// tests.
abstract interface class NotificationPermissionSource {
  Future<bool> isGranted();

  /// Asks once; false when refused or no longer askable.
  Future<bool> request();
}

class PlatformNotificationPermission implements NotificationPermissionSource {
  PlatformNotificationPermission({bool? isIos})
    : _isIos = isIos ?? Platform.isIOS;

  final bool _isIos;

  @override
  Future<bool> isGranted() async {
    if (_isIos) return true;
    try {
      return await FlutterForegroundTask.checkNotificationPermission() ==
          NotificationPermission.granted;
    } catch (_) {
      return true;
    }
  }

  @override
  Future<bool> request() async {
    if (_isIos) return true;
    try {
      return await FlutterForegroundTask.requestNotificationPermission() ==
          NotificationPermission.granted;
    } catch (_) {
      return false;
    }
  }
}

final notificationPermissionSourceProvider =
    Provider<NotificationPermissionSource>(
      (ref) => PlatformNotificationPermission(),
    );

/// Whether notifications are allowed; refreshed with `ref.invalidate` after
/// the rider changed it.
final notificationPermissionProvider = FutureProvider<bool>(
  (ref) => ref.watch(notificationPermissionSourceProvider).isGranted(),
);
