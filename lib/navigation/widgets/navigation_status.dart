import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_shapes.dart';
import '../../core/theme/theme_context.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../domain/navigation_cues.dart';
import '../../l10n/app_localizations.dart';
import '../navigation_providers.dart';

/// The chips under the ride map while announcements run: "Time comparison off"
/// once it ended, "No time comparison" when there is none (a loop joined
/// mid-way or no best ride in this direction); nothing while it runs, before
/// the direction is decided, or when the rider switched the best-ride
/// comparison off (the controller then publishes no comparison, #215). Further
/// chips say the route is too coarse for turn hints (#193), that Android's
/// ringer is off so nothing is spoken, or that a recorded follow gets no
/// announcements because notifications are refused (#214).
class NavigationStatusChip extends ConsumerWidget {
  const NavigationStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comparison = ref.watch(
      navigationControllerProvider.select((s) => s.comparison),
    );
    final coarse = ref.watch(
      navigationControllerProvider.select((s) => s.turnsTooCoarse),
    );
    final ringerMuted = ref.watch(
      navigationControllerProvider.select((s) => s.ringerMuted),
    );
    final refused = ref.watch(
      navigationControllerProvider.select((s) => s.notificationsRefused),
    );
    final l10n = AppLocalizations.of(context);
    final label = switch (comparison) {
      TimeComparison.off => l10n.navigationChipTimeOff,
      TimeComparison.unavailable => l10n.navigationChipDistanceOnly,
      _ => null,
    };
    if (label == null && !coarse && !ringerMuted && !refused) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 6,
      children: [
        if (refused)
          _Chip(
            const ValueKey('navigation-notifications-chip'),
            l10n.navigationChipNotificationsRefused,
          ),
        if (ringerMuted)
          _Chip(
            const ValueKey('navigation-ringer-chip'),
            l10n.navigationChipRingerMuted,
          ),
        if (label != null) _Chip(const ValueKey('navigation-chip'), label),
        if (coarse)
          _Chip(
            const ValueKey('navigation-coarse-chip'),
            l10n.navigationChipTurnsCoarse,
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(Key key, this.label) : super(key: key);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: AppShapes.pill,
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant),
      ),
    );
  }
}

/// Tells the rider once, in a snack bar, why the time comparison ended. Call
/// from the build of the ride screen.
void listenNavigationEnded(WidgetRef ref, BuildContext context) {
  ref.listen(navigationControllerProvider.select((s) => s.endedCount), (
    prev,
    next,
  ) {
    if (prev == null || next <= prev) return;
    final reason = ref.read(navigationControllerProvider).offReason;
    if (reason == null) return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      appSnackBar(
        icon: Icons.timer_off_outlined,
        duration: const Duration(seconds: 4),
        message: switch (reason) {
          TimeOffReason.leftRoute => l10n.navigationTimeOffLeftRoute,
          TimeOffReason.shortcut => l10n.navigationTimeOffShortcut,
          TimeOffReason.turnaround => l10n.navigationTimeOffTurnaround,
        },
      ),
    );
  });
}
