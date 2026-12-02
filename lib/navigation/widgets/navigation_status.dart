import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_shapes.dart';
import '../../core/theme/theme_context.dart';
import '../../core/widgets/app_snack_bar.dart';
import '../../domain/navigation_cues.dart';
import '../../l10n/app_localizations.dart';
import '../navigation_providers.dart';

/// The chip under the ride map while announcements run: "Time comparison off"
/// once it ended, "Distance only" when there is none (a loop, no best ride, or
/// switched off); nothing while it runs or before the direction is decided.
class NavigationStatusChip extends ConsumerWidget {
  const NavigationStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comparison = ref.watch(
      navigationControllerProvider.select((s) => s.comparison),
    );
    final label = switch (comparison) {
      TimeComparison.off => AppLocalizations.of(context).navigationChipTimeOff,
      TimeComparison.unavailable => AppLocalizations.of(
        context,
      ).navigationChipDistanceOnly,
      _ => null,
    };
    if (label == null) return const SizedBox.shrink();
    final colors = context.colors;
    return Container(
      key: const ValueKey('navigation-chip'),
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
