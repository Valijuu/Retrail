import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../../core/theme/app_shapes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../domain/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../history/history_ride_card.dart';
import '../map_selection.dart';

/// What the preview card does with its ride; the History screen supplies
/// these, so the card behaves exactly as in the list.
class MapCardActions {
  const MapCardActions({
    required this.onOpenDetail,
    required this.onEdit,
    required this.onDelete,
    required this.onFollowRoute,
    required this.onShareRoute,
    required this.onOpenRouteGroup,
    required this.onToggleFavorite,
  });

  final void Function(SelectedRide ride) onOpenDetail;
  final void Function(SelectedRide ride) onEdit;
  final void Function(SelectedRide ride) onDelete;
  final void Function(SelectedRide ride) onFollowRoute;
  final void Function(SelectedRide ride, Rect? origin) onShareRoute;
  final void Function(SelectedRide ride) onOpenRouteGroup;
  final void Function(SelectedRide ride) onToggleFavorite;
}

/// Where the card stands in the area pager (#195).
class AreaPagerInfo {
  const AreaPagerInfo({
    required this.index,
    required this.count,
    required this.distanceM,
    required this.onPage,
    this.capped = false,
  });

  /// Zero-based page.
  final int index;
  final int count;

  /// More routes lie in the area than the pager holds: only the nearest
  /// [count] are paged (#195).
  final bool capped;

  /// How far the route passes from the pin, metres.
  final double distanceM;

  /// Moves by [delta] pages (`-1` previous, `1` next).
  final void Function(int delta) onPage;
}

/// The tapped ride at the bottom of the map: the History card itself, with a
/// header for the best-time badge, the route's ride count and a close
/// control. One card per tap: the nearest route's best ride; the route's other
/// rides open from the count (#96, #109).
class MapPreviewCard extends StatelessWidget {
  const MapPreviewCard({
    super.key,
    required this.ride,
    required this.actions,
    required this.onClose,
    this.pager,
  });

  final SelectedRide ride;
  final MapCardActions actions;

  /// Set while the card is a page of the area pager (#195): swiping sideways
  /// moves between the routes inside the circle.
  final AreaPagerInfo? pager;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final card = Material(
      color: colors.surface,
      elevation: 4,
      borderRadius: AppShapes.heroCard,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (ride.isBest) ...[
                  Icon(Icons.emoji_events, size: 18, color: colors.primary),
                  const SizedBox(width: 4),
                  Text(
                    l10n.historyMapBestTime,
                    style: text.labelMedium?.copyWith(color: colors.primary),
                  ),
                  const SizedBox(width: 8),
                ],
                // The route's ride count opens the whole route group; the
                // card shows one ride and never pages (#96, #109). The short
                // label stays on one line (#103).
                if (ride.groupSize > 1)
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      // The short label says how many; the tooltip and the
                      // screen reader say whose rides they are.
                      child: Tooltip(
                        message: l10n.historyMapRidesOnRoute(ride.groupSize),
                        child: TextButton.icon(
                          onPressed: () => actions.onOpenRouteGroup(ride),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.chevron_right, size: 18),
                          label: Text(
                            l10n.historyMapRideCount(ride.groupSize),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  const Spacer(),
                if (pager case final info?) _PagerLabel(pager: info),
                IconButton(
                  onPressed: onClose,
                  tooltip: l10n.historyMapCloseCard,
                  icon: Icon(Icons.close, color: colors.onSurface),
                ),
              ],
            ),
            HistoryRideCard(
              key: ValueKey('map_card_${ride.entry.ride.rideId}'),
              previewAspectScale: _previewAspectScale,
              entry: ride.entry,
              selectionMode: false,
              selected: false,
              highlighted: false,
              onTap: () => actions.onOpenDetail(ride),
              onOpenMap: () => actions.onOpenDetail(ride),
              onLongPress: () {},
              onEdit: () => actions.onEdit(ride),
              onDelete: () => actions.onDelete(ride),
              onFollowRoute: () => actions.onFollowRoute(ride),
              onShareRoute: (origin) => actions.onShareRoute(ride, origin),
              onOpenRouteGroup: () => actions.onOpenRouteGroup(ride),
              onToggleFavorite: () => actions.onToggleFavorite(ride),
            ),
          ],
        ),
      ),
    );
    final info = pager;
    if (info == null) return card;
    final distance = formatDistanceToRoute(
      info.distanceM,
      locale: Localizations.localeOf(context).toString(),
    );
    return Semantics(
      label: info.capped
          ? l10n.historyMapRoutePageCappedSemantics(
              info.index + 1,
              info.count,
              distance,
            )
          : l10n.historyMapRoutePageSemantics(
              info.index + 1,
              info.count,
              distance,
            ),
      customSemanticsActions: {
        if (info.index > 0)
          CustomSemanticsAction(label: l10n.historyMapPreviousRoute): () =>
              info.onPage(-1),
        if (info.index < info.count - 1)
          CustomSemanticsAction(label: l10n.historyMapNextRoute): () =>
              info.onPage(1),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity <= -_swipeVelocity && info.index < info.count - 1) {
            info.onPage(1);
          } else if (velocity >= _swipeVelocity && info.index > 0) {
            info.onPage(-1);
          }
        },
        child: card,
      ),
    );
  }
}

/// "2 of 7 · pin 1.2 km" in the card's header row, level with the close
/// control. The label says "from the pin" for screen readers.
class _PagerLabel extends StatelessWidget {
  const _PagerLabel({required this.pager});

  final AreaPagerInfo pager;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final distance = formatDistanceToRoute(
      pager.distanceM,
      locale: Localizations.localeOf(context).toString(),
    );
    final style = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: colors.onSurfaceVariant);
    return Tooltip(
      message: l10n.historyMapRouteFromPin(distance),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              pager.capped
                  ? l10n.historyMapRoutePageCapped(pager.index + 1, pager.count)
                  : l10n.historyMapRoutePage(pager.index + 1, pager.count),
              style: style,
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.place_outlined,
              size: 14,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 2),
            Text(distance, style: style),
          ],
        ),
      ),
    );
  }
}

/// A sideways fling at least this fast (logical px/s) turns the page.
const double _swipeVelocity = 300;

/// The map's card shows the preview a little lower than the list does: the
/// slot is this much wider than tall, so a little of the top and bottom is cut.
const double _previewAspectScale = 1.2;
