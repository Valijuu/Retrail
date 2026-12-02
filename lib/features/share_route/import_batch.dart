import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/gpx/gpx_reader.dart';
import '../../data/repositories/data_providers.dart';
import '../../data/repositories/saved_route_repository.dart';
import '../../domain/activity_type.dart';
import '../../l10n/app_localizations.dart';
import 'import_review_dialog.dart';

/// Shows the import list for [reads] (two or more files that arrived together)
/// and saves the routes the rider ticked (#169). A route that is already
/// saved, or that came twice in the batch, and a file that is no route are
/// listed but cannot be ticked. A route without an activity gets the last used
/// one. Ends with one line saying how many were saved.
Future<void> showImportBatch(
  BuildContext context,
  WidgetRef ref,
  List<GpxRead> reads,
) async {
  // Everything that needs `context` or `ref` is read before the first await.
  final repository = ref.read(savedRouteRepositoryProvider);
  final preferences = ref.read(preferencesRepositoryProvider);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);

  final seen = <String>{};
  final rows = <ImportRow>[];
  for (final read in reads) {
    switch (read) {
      case GpxRejected(:final failure):
        rows.add(ImportRow.unreadable(failure));
      case GpxRoute(:final route):
        final first = seen.add(route.fingerprint);
        final saved = !first || await repository.isSaved(route);
        rows.add(
          saved ? ImportRow.alreadySaved(route) : ImportRow.ready(route),
        );
    }
  }
  if (!context.mounted) return;

  final fallback =
      ActivityType.fromId(preferences.lastActivityTypeNow) ??
      ActivityType.defaultType;
  final picked = await showDialog<List<int>>(
    context: context,
    builder: (_) => ImportReviewDialog(rows: rows, fallbackType: fallback),
  );
  if (picked == null || picked.isEmpty) return;
  var saved = 0;
  for (final index in picked) {
    final route = rows[index].route;
    if (route == null || !rows[index].canTick) continue;
    try {
      final result = await repository.save(
        route,
        route.activityType ?? fallback,
      );
      if (result is RouteSaved) saved++;
    } on Object catch (error) {
      // One route that fails must not lose the ones after it.
      debugPrint('Shared route not saved: $error');
    }
  }
  messenger?.showSnackBar(
    SnackBar(content: Text(l10n.importSavedCount(saved))),
  );
}
