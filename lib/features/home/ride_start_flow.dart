import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/connectivity/connectivity_providers.dart';
import '../../core/widgets/stacked_dialog_actions.dart';
import '../../l10n/app_localizations.dart';
import '../../navigation/notification_permission.dart';
import '../../data/repositories/data_providers.dart';
import '../../tracking/battery_optimization.dart';
import '../../tracking/location_permission.dart';
import '../../tracking/permission_gate_dialog.dart';
import '../../tracking/tracking_providers.dart';
import '../shell/routes.dart';
import 'home_providers.dart';

/// The Start-tracking sequence shared by Home and "Follow route → Record":
/// commits the pending activity, asks before an offline start, resolves
/// location (and notification) permission up front — before the countdown,
/// mirroring the original `HomePage` — and opens the countdown when granted.
/// A blocked gate surfaces the rationale / enable-location prompt instead; a
/// battery-restricted Android phone gets a hint first (#68).
/// [beforeCountdown] runs only when the countdown is about to open (the
/// follow launcher sets its reference there, so a blocked or declined start
/// never leaves one behind). Returns whether the countdown was opened.
Future<bool> runRideStartFlow(
  BuildContext context,
  WidgetRef ref, {
  VoidCallback? beforeCountdown,
}) async {
  ref.read(homeControllerProvider).beginTracking();
  final online = ref.read(isOnlineProvider).asData?.value ?? true;
  if (!online && !await _confirmOffline(context)) return false;
  if (!context.mounted) return false;
  final action = await ref.read(rideRecordingControllerProvider).prepare();
  // The gate may have just asked for notifications (#166).
  ref.invalidate(notificationPermissionProvider);
  if (!context.mounted) return false;
  if (action == LocationStartAction.proceed) {
    if (!await _tellNotificationsRefused(context, ref)) return false;
    if (!context.mounted) return false;
    if (!await _passBatteryHint(context, ref)) return false;
    if (!context.mounted) return false;
    beforeCountdown?.call();
    context.go(AppRoutes.timer);
    return true;
  }
  await showPermissionGateBlocked(context, ref, action);
  return false;
}

/// Shows the rationale / enable-location dialog for a blocked [action].
Future<void> showPermissionGateBlocked(
  BuildContext context,
  WidgetRef ref,
  LocationStartAction action,
) async {
  final recording = ref.read(rideRecordingControllerProvider);
  await showDialog<void>(
    context: context,
    builder: (c) => PermissionGateDialog(
      action: action,
      onOpenSettings: () {
        Navigator.pop(c);
        action == LocationStartAction.openLocationSettings
            ? recording.openLocationSettings()
            : recording.openAppSettings();
      },
      onDismiss: () => Navigator.pop(c),
    ),
  );
}

/// Android 13+: the rider refused notifications while the navigation
/// announcements are on. Says what that costs and that it can be allowed later
/// in the settings (#166); the ride still starts. Returns false only when the
/// screen went away.
Future<bool> _tellNotificationsRefused(
  BuildContext context,
  WidgetRef ref,
) async {
  final refused = !ref
      .read(rideRecordingControllerProvider)
      .notificationsGranted;
  final announcing = ref
      .read(preferencesRepositoryProvider)
      .navigationAnnouncementsEnabledNow;
  if (!refused || !announcing) return true;
  final l10n = AppLocalizations.of(context);
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l10n.permissionNotificationsRefusedTitle),
      content: Text(l10n.permissionNotificationsRefusedBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: Text(l10n.actionClose),
        ),
      ],
    ),
  );
  return context.mounted;
}

enum _BatteryHintChoice { openSettings, notNow }

/// The battery-optimization hint (#68), once permission is granted. Returns
/// whether to continue to the countdown: "Open settings" leaves the start so
/// the next Start re-checks the exemption; "Not now" is remembered.
Future<bool> _passBatteryHint(BuildContext context, WidgetRef ref) async {
  final hint = ref.read(batteryHintProvider);
  if (!await hint.shouldShow() || !context.mounted) return true;
  final l10n = AppLocalizations.of(context);
  final choice = await showDialog<_BatteryHintChoice>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l10n.batteryHintTitle),
      content: Text(l10n.batteryHintBody),
      actions: [
        StackedDialogActions(
          primaryLabel: l10n.permissionOpenSettings,
          onPrimary: () => Navigator.pop(c, _BatteryHintChoice.openSettings),
          secondaryLabel: l10n.actionNotNow,
          onSecondary: () => Navigator.pop(c, _BatteryHintChoice.notNow),
        ),
      ],
    ),
  );
  switch (choice) {
    case _BatteryHintChoice.openSettings:
      await ref.read(rideRecordingControllerProvider).openAppSettings();
      return false;
    case _BatteryHintChoice.notNow:
      await hint.dismiss();
      return true;
    case null: // dismissed by tapping outside: ask again next time
      return true;
  }
}

Future<bool> _confirmOffline(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l10n.offlineTrackingTitle),
      content: Text(l10n.offlineTrackingBody),
      actions: [
        StackedDialogActions(
          primaryLabel: l10n.offlineTrackingConfirm,
          onPrimary: () => Navigator.pop(c, true),
          secondaryLabel: l10n.actionSkip,
          onSecondary: () => Navigator.pop(c, false),
        ),
      ],
    ),
  );
  return confirmed == true;
}
