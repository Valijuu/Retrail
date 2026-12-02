import 'package:flutter/material.dart';

import '../../core/theme/theme_context.dart';
import '../../data/gpx/gpx_reader.dart';
import '../../domain/activity_type.dart';
import '../../domain/formatters.dart';
import '../../domain/shared_route.dart';
import '../../l10n/app_localizations.dart';
import '../onboarding/activity_type_ui.dart';
import 'shared_route_preview.dart';

/// What one file of an import batch turned out to be.
enum ImportRowKind { ready, alreadySaved, unreadable }

/// One row of the import list: a route that can be saved, one that is already
/// saved (or came twice in the batch), or a file that is no route.
class ImportRow {
  const ImportRow.ready(SharedRoute this.route)
    : kind = ImportRowKind.ready,
      failure = null;

  const ImportRow.alreadySaved(SharedRoute this.route)
    : kind = ImportRowKind.alreadySaved,
      failure = null;

  const ImportRow.unreadable(GpxFailure this.failure)
    : kind = ImportRowKind.unreadable,
      route = null;

  final ImportRowKind kind;
  final SharedRoute? route;
  final GpxFailure? failure;

  bool get canTick => kind == ImportRowKind.ready;
}

/// Several routes arrived at once: a scrollable list, every route that can be
/// saved ticked, and Save (n) for the ticked ones (#169). Returns the indices
/// of the rows to save, or null when closed.
class ImportReviewDialog extends StatefulWidget {
  const ImportReviewDialog({
    super.key,
    required this.rows,
    required this.fallbackType,
  });

  final List<ImportRow> rows;

  /// The activity a route without one is saved with (the last used).
  final ActivityType fallbackType;

  @override
  State<ImportReviewDialog> createState() => _ImportReviewDialogState();
}

class _ImportReviewDialogState extends State<ImportReviewDialog> {
  late final Set<int> _ticked = {
    for (var i = 0; i < widget.rows.length; i++)
      if (widget.rows[i].canTick) i,
  };

  int get _tickable => widget.rows.where((r) => r.canTick).length;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final height = MediaQuery.sizeOf(context).height * 0.5;
    final allTicked = _ticked.length == _tickable;
    return AlertDialog(
      title: Text(
        l10n.importReviewTitle(
          widget.rows.where((r) => r.route != null).length,
        ),
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      content: SizedBox(
        width: double.maxFinite,
        height: height,
        child: Column(
          children: [
            if (_tickable > 0)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: TextButton(
                    onPressed: () => setState(() {
                      if (allTicked) {
                        _ticked.clear();
                      } else {
                        for (var i = 0; i < widget.rows.length; i++) {
                          if (widget.rows[i].canTick) _ticked.add(i);
                        }
                      }
                    }),
                    child: Text(
                      allTicked ? l10n.importReviewSelectNone : l10n.selectAll,
                    ),
                  ),
                ),
              ),
            if (widget.rows.any(
              (r) => r.canTick && r.route!.activityType == null,
            ))
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    l10n.importReviewNoActivity(
                      widget.fallbackType.label(l10n),
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: context.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            // A column, not a ListView: a dialog measures its content's width
            // and a lazy list cannot answer that. A batch has a few dozen rows.
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < widget.rows.length; i++)
                      _Row(
                        row: widget.rows[i],
                        ticked: _ticked.contains(i),
                        onToggle: (on) => setState(() {
                          if (on) {
                            _ticked.add(i);
                          } else {
                            _ticked.remove(i);
                          }
                        }),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.actionClose),
        ),
        FilledButton(
          onPressed: _ticked.isEmpty
              ? null
              : () => Navigator.pop(context, (_ticked.toList()..sort())),
          child: Text(l10n.importReviewSave(_ticked.length)),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row, required this.ticked, required this.onToggle});

  final ImportRow row;
  final bool ticked;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final colors = context.colors;
    final route = row.route;
    final enabled = row.canTick;
    final title = route == null
        ? l10n.sharedRouteFailedTitle
        : route.title.isEmpty
        ? l10n.sharedRoutePreviewTitle
        : route.title;
    final subtitle = switch (row.kind) {
      ImportRowKind.unreadable => _reason(l10n, row.failure!),
      _ => [
        if (route!.activityType != null) route.activityType!.label(l10n),
        formatDistanceKm(route.distanceM, locale: locale),
        if (row.kind == ImportRowKind.alreadySaved) l10n.importRowAlreadySaved,
      ].join(' · '),
    };
    final style = enabled
        ? null
        : TextStyle(color: colors.onSurfaceVariant.withValues(alpha: 0.6));
    return ListTile(
      enabled: route != null,
      leading: Checkbox(
        value: ticked,
        onChanged: enabled ? (v) => onToggle(v ?? false) : null,
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
      subtitle: Text(subtitle, style: style),
      onTap: route == null
          ? null
          : () => showDialog<void>(
              context: context,
              builder: (_) => SharedRoutePreviewDialog(
                route: route,
                canFollow: false,
                previewOnly: true,
              ),
            ),
    );
  }

  static String _reason(AppLocalizations l10n, GpxFailure failure) =>
      switch (failure) {
        GpxFailure.notGpx || GpxFailure.tooDeep => l10n.sharedRouteFailedNotGpx,
        GpxFailure.tooLarge => l10n.sharedRouteFailedTooLarge,
        GpxFailure.archiveLimit => l10n.sharedRouteFailedArchive,
        GpxFailure.tooFewPoints ||
        GpxFailure.tooManyPoints ||
        GpxFailure.invalidCoordinate ||
        GpxFailure.noLength => l10n.sharedRouteFailedUnusable,
      };
}
