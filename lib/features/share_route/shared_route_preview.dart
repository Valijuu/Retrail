import 'package:flutter/material.dart';

import '../../core/widgets/stacked_dialog_actions.dart';
import '../../data/gpx/gpx_reader.dart';
import '../../domain/formatters.dart';
import '../../domain/shared_route.dart';
import '../../l10n/app_localizations.dart';
import '../../map/live_map.dart';
import '../onboarding/activity_type_ui.dart';

/// The map's height in the preview.
const double _previewMapHeight = 240;

/// What the rider sees of a route that was opened with Retrail: its title,
/// activity, distance and the whole line, with a button to follow it.
/// [canFollow] is false while a ride is recording (#169).
class SharedRoutePreviewDialog extends StatelessWidget {
  const SharedRoutePreviewDialog({
    super.key,
    required this.route,
    required this.canFollow,
  });

  final SharedRoute route;
  final bool canFollow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final type = route.activityType;
    final details = [
      if (type != null) type.label(l10n),
      formatDistanceKm(route.distanceM, locale: locale),
    ].join(' · ');
    return AlertDialog(
      title: Text(
        route.title.isEmpty ? l10n.sharedRoutePreviewTitle : route.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: _previewMapHeight,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LiveMap(
                  points: route.points,
                  fitBounds: true,
                  activityType: type,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(details),
            if (!canFollow) ...[
              const SizedBox(height: 8),
              Text(l10n.sharedRouteFollowBusy),
            ],
          ],
        ),
      ),
      actions: [
        if (canFollow)
          StackedDialogActions(
            primaryLabel: l10n.followRouteAction,
            onPrimary: () => Navigator.pop(context, true),
            secondaryLabel: l10n.actionClose,
            onSecondary: () => Navigator.pop(context, false),
          )
        else
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.actionClose),
          ),
      ],
    );
  }
}

/// The message for a file that is not a usable route.
class SharedRouteFailedDialog extends StatelessWidget {
  const SharedRouteFailedDialog({super.key, required this.failure});

  final GpxFailure failure;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.sharedRouteFailedTitle),
      content: Text(switch (failure) {
        GpxFailure.notGpx || GpxFailure.tooDeep => l10n.sharedRouteFailedNotGpx,
        GpxFailure.tooLarge => l10n.sharedRouteFailedTooLarge,
        GpxFailure.tooFewPoints ||
        GpxFailure.tooManyPoints ||
        GpxFailure.invalidCoordinate ||
        GpxFailure.noLength => l10n.sharedRouteFailedUnusable,
      }),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.actionClose),
        ),
      ],
    );
  }
}
