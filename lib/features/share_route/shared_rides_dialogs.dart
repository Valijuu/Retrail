import 'package:flutter/material.dart';

import '../../core/theme/theme_context.dart';
import '../../domain/export_selection.dart';
import '../../l10n/app_localizations.dart';

/// A ride that is left out of a share, with what tells it from the others.
class SkippedRide {
  const SkippedRide(this.title, this.details);

  final String title;
  final String details;
}

/// Says which selected rides are not shared and why, before anything is sent
/// (#169). With [canShare] false it only explains; otherwise it offers to share
/// the [shareCount] rides that can go.
class ShareSkippedDialog extends StatelessWidget {
  const ShareSkippedDialog({
    super.key,
    required this.canShare,
    required this.shareCount,
    required this.overLimit,
    required this.noRoute,
  });

  final bool canShare;
  final int shareCount;
  final List<SkippedRide> overLimit;
  final List<SkippedRide> noRoute;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        canShare ? l10n.shareSkippedTitle : l10n.shareSelectedTooltip,
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!canShare && overLimit.isEmpty && noRoute.isEmpty)
                Text(l10n.shareNothing),
              if (!canShare && noRoute.isNotEmpty) ...[
                Text(l10n.shareNothing),
                const SizedBox(height: 12),
              ],
              if (overLimit.isNotEmpty)
                _Section(
                  heading: l10n.shareSkippedOverLimit(ExportSelection.maxRides),
                  rides: overLimit,
                ),
              if (noRoute.isNotEmpty)
                _Section(heading: l10n.shareSkippedNoRoute, rides: noRoute),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(canShare ? l10n.actionCancel : l10n.actionClose),
        ),
        if (canShare)
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.shareSkippedConfirm(shareCount)),
          ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.heading, required this.rides});

  final String heading;
  final List<SkippedRide> rides;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading, style: text.bodyMedium),
          const SizedBox(height: 6),
          for (final ride in rides)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ride.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    ride.details,
                    style: text.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
