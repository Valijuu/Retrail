import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/theme_context.dart';
import '../../../data/db/saved_route_dao.dart';
import '../../../domain/activity_type.dart';
import '../../../domain/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../onboarding/activity_type_ui.dart';
import '../incoming_route_file.dart';
import '../saved_routes_providers.dart';
import '../shared_route_actions.dart';

/// The routes the rider saved from shared files: a list with a tap to preview,
/// follow or delete one (#169). They are not rides and never reach the
/// History list, the stats or the map.
class SavedRoutesView extends ConsumerWidget {
  const SavedRoutesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final routes = ref.watch(savedRoutesProvider);
    return routes.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (list) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // What this view is: routes that came in from other riders.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              l10n.savedRoutesIntro,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: () =>
                    ref.read(incomingFileSourceProvider).pickFile(),
                icon: const Icon(Icons.file_open),
                label: Text(l10n.savedRoutesImport),
              ),
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        l10n.savedRoutesEmpty,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, i) =>
                        _SavedRouteTile(route: list[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _SavedRouteTile extends ConsumerWidget {
  const _SavedRouteTile({required this.route});

  final SavedRouteSummary route;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final type = ActivityType.fromId(route.typ);
    final details = [
      if (type != null) type.label(l10n),
      formatDistanceKm(route.distanceM, locale: locale),
      DateFormat.yMd(
        locale,
      ).format(DateTime.fromMillisecondsSinceEpoch(route.savedAt)),
    ].join(' · ');
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: type?.glyph(size: 28, color: colors.primary),
        title: Text(
          route.title.isEmpty ? l10n.sharedRoutePreviewTitle : route.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(details),
        onTap: () => openSavedRoute(context, ref, route.id),
      ),
    );
  }
}
