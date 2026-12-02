import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notification_permission.dart';

/// Reads the notification permission again whenever the app comes back to the
/// foreground: the rider may have changed it in the system settings (#166).
class RefreshNotificationsOnResume extends ConsumerStatefulWidget {
  const RefreshNotificationsOnResume({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RefreshNotificationsOnResume> createState() =>
      _RefreshNotificationsOnResumeState();
}

class _RefreshNotificationsOnResumeState
    extends ConsumerState<RefreshNotificationsOnResume> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onResume: () => ref.invalidate(notificationPermissionProvider),
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
