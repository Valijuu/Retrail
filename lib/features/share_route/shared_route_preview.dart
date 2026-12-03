import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_shapes.dart';
import '../../core/theme/theme_context.dart';
import '../../data/gpx/gpx_reader.dart';
import '../../domain/activity_type.dart';
import '../../domain/formatters.dart';
import '../../domain/shared_route.dart';
import '../../l10n/app_localizations.dart';
import '../../map/live_map.dart';
import '../../map/map_overlays.dart';
import '../onboarding/activity_type_ui.dart';

/// The map's largest height in the preview, and its share of the screen.
const double _previewMapMaxHeight = 300;
const double _previewMapHeightShare = 0.4;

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
  final _mapKey = GlobalKey();
  var _fullscreen = false;

  void _pop(SharedRoutePreviewAction action) =>
      Navigator.pop(context, (action: action, type: _type));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final route = widget.route;
    final namesType = route.activityType != null;
    final canSave =
        !widget.previewOnly && !widget.fromSaved && !widget.alreadySaved;
    final canFollow = !widget.previewOnly && widget.canFollow;
    final map = LiveMap(
      key: _mapKey,
      points: route.points,
      fitBounds: true,
      activityType: namesType ? route.activityType : _type,
    );

    if (_fullscreen) {
      return Dialog.fullscreen(
        backgroundColor: colors.scrim,
        child: Stack(
          children: [
            Positioned.fill(child: map),
            const MapCreditOverlay(),
            Positioned(
              top: 16,
              right: 16,
              child: MapCircleButton(
                icon: Icons.close,
                tooltip: l10n.actionClose,
                onTap: () => setState(() => _fullscreen = false),
              ),
            ),
          ],
        ),
      );
    }

    // Built like the ride detail in History: the map runs to the edges of the
    // rounded card, the details scroll below it and the buttons stay pinned.
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppShapes.dialog,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: math.min(
                  _previewMapMaxHeight,
                  constraints.maxHeight * _previewMapHeightShare,
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: colors.mapTerrain, child: map),
                    ),
                    const MapCreditOverlay(),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: MapCircleButton(
                        icon: Icons.fullscreen,
                        tooltip: l10n.a11yFullscreen,
                        onTap: () => setState(() => _fullscreen = true),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        route.title.isEmpty
                            ? l10n.sharedRoutePreviewTitle
                            : route.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleLarge?.copyWith(
                          color: colors.onSurface,
                        ),
                      ),
                      if (namesType) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            route.activityType!.glyph(
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                route.activityType!.label(l10n),
                                style: text.bodyMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      Divider(
                        height: 1,
                        color: colors.onSurfaceVariant.withValues(alpha: 0.2),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.detailDistanceLabel,
                            style: text.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            formatDistanceKm(route.distanceM, locale: locale),
                            style: text.bodyMedium?.copyWith(
                              color: colors.onSurface,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      if (canSave && !namesType) ...[
                        const SizedBox(height: 16),
                        // A dropdown, not a row of chips: nine chips overloaded
                        // the dialog.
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
                          onChanged: (type) =>
                              setState(() => _type = type ?? _type),
                        ),
                      ],
                      if (!widget.previewOnly &&
                          widget.alreadySaved &&
                          !widget.fromSaved) ...[
                        const SizedBox(height: 12),
                        Text(
                          l10n.sharedRouteAlreadySaved,
                          style: text.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (!widget.previewOnly && !widget.canFollow) ...[
                        const SizedBox(height: 12),
                        Text(
                          l10n.sharedRouteFollowBusy,
                          style: text.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canFollow)
                      FilledButton.icon(
                        onPressed: () => _pop(SharedRoutePreviewAction.follow),
                        icon: const Icon(Icons.route),
                        label: Text(l10n.followRouteAction),
                      ),
                    if (canSave) ...[
                      if (canFollow) const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed: () => _pop(SharedRoutePreviewAction.save),
                        icon: const Icon(Icons.bookmark_add_outlined),
                        label: Text(l10n.sharedRouteSave),
                      ),
                    ],
                    if (!widget.previewOnly && widget.fromSaved) ...[
                      if (canFollow) const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => _pop(SharedRoutePreviewAction.delete),
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
                        child: Text(l10n.sharedRouteDelete),
                      ),
                    ],
                    TextButton(
                      onPressed: () => _pop(SharedRoutePreviewAction.close),
                      child: Text(l10n.actionClose),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
