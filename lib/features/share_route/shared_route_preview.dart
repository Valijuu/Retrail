import 'package:flutter/material.dart';

import '../../data/gpx/gpx_reader.dart';
import '../../domain/activity_type.dart';
import '../../domain/formatters.dart';
import '../../domain/shared_route.dart';
import '../../l10n/app_localizations.dart';
import '../../map/live_map.dart';
import '../onboarding/activity_type_ui.dart';

/// The map's height in the preview.
const double _previewMapHeight = 240;

/// What the rider chose in the preview.
enum SharedRoutePreviewAction { follow, save, delete, close }

/// The choice and, for [SharedRoutePreviewAction.save], the activity type.
typedef SharedRoutePreviewResult = ({
  SharedRoutePreviewAction action,
  ActivityType? type,
});

/// A route's title, activity, distance and whole line, with what can be done
/// with it (#169). A route that just arrived offers Save (or says it is
/// already saved); a saved route offers Delete ([onSaved] true). Follow shows
/// unless a ride is recording ([canFollow] false). A route that names no
/// activity asks for one before it is saved.
class SharedRoutePreviewDialog extends StatefulWidget {
  const SharedRoutePreviewDialog({
    super.key,
    required this.route,
    required this.canFollow,
    this.alreadySaved = false,
    this.fromSaved = false,
    this.previewOnly = false,
  });

  final SharedRoute route;
  final bool canFollow;

  /// The route that arrived is already in the saved routes.
  final bool alreadySaved;

  /// The route is shown from the saved routes: Delete instead of Save.
  final bool fromSaved;

  /// Only to look at: no Follow, Save or Delete (a row of the import list).
  final bool previewOnly;

  @override
  State<SharedRoutePreviewDialog> createState() =>
      _SharedRoutePreviewDialogState();
}

class _SharedRoutePreviewDialogState extends State<SharedRoutePreviewDialog> {
  late ActivityType _type =
      widget.route.activityType ?? ActivityType.defaultType;

  void _pop(SharedRoutePreviewAction action) =>
      Navigator.pop(context, (action: action, type: _type));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final route = widget.route;
    final namesType = route.activityType != null;
    final canSave =
        !widget.previewOnly && !widget.fromSaved && !widget.alreadySaved;
    final canFollow = !widget.previewOnly && widget.canFollow;
    final details = [
      if (namesType) route.activityType!.label(l10n),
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
        child: SingleChildScrollView(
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
                    activityType: namesType ? route.activityType : _type,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(details),
              if (canSave && !namesType) ...[
                const SizedBox(height: 12),
                // A dropdown, not a row of chips: nine chips overloaded the
                // dialog.
                DropdownButtonFormField<ActivityType>(
                  initialValue: _type,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.selectActivityHint,
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    for (final type in ActivityType.values)
                      DropdownMenuItem(
                        value: type,
                        child: Row(
                          children: [
                            type.glyph(size: 20),
                            const SizedBox(width: 10),
                            Text(type.label(l10n)),
                          ],
                        ),
                      ),
                  ],
                  onChanged: (type) => setState(() => _type = type ?? _type),
                ),
              ],
              if (!widget.previewOnly &&
                  widget.alreadySaved &&
                  !widget.fromSaved) ...[
                const SizedBox(height: 8),
                Text(l10n.sharedRouteAlreadySaved),
              ],
              if (!widget.previewOnly && !widget.canFollow) ...[
                const SizedBox(height: 8),
                Text(l10n.sharedRouteFollowBusy),
              ],
            ],
          ),
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actionsOverflowDirection: VerticalDirection.down,
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canFollow)
              FilledButton(
                onPressed: () => _pop(SharedRoutePreviewAction.follow),
                child: Text(l10n.followRouteAction),
              ),
            if (canSave)
              FilledButton.tonal(
                onPressed: () => _pop(SharedRoutePreviewAction.save),
                child: Text(l10n.sharedRouteSave),
              ),
            if (!widget.previewOnly && widget.fromSaved)
              TextButton(
                onPressed: () => _pop(SharedRoutePreviewAction.delete),
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                child: Text(l10n.sharedRouteDelete),
              ),
            TextButton(
              onPressed: () => _pop(SharedRoutePreviewAction.close),
              child: Text(l10n.actionClose),
            ),
          ],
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
        GpxFailure.archiveLimit => l10n.sharedRouteFailedArchive,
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
