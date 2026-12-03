import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_shapes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/widgets/date_section_header.dart';
import '../../../core/widgets/selection_bar.dart';
import '../../../data/db/saved_route_dao.dart';
import '../../../data/repositories/data_providers.dart';
import '../../../domain/activity_type.dart';
import '../../../domain/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../../onboarding/activity_type_ui.dart';
import '../incoming_route_file.dart';
import '../saved_route_filter.dart';
import '../saved_route_filter_providers.dart';
import '../saved_route_items.dart';
import '../saved_routes_providers.dart';
import '../shared_route_actions.dart';

/// The routes the rider saved from shared files, laid out like the History
/// list: grouped by the day they were saved, a long press starts a selection
/// to delete several at once (#169). They are not rides and never reach the
/// History list, the stats or the map.
class SavedRoutesView extends ConsumerStatefulWidget {
  const SavedRoutesView({super.key, this.onRegisterBackHandler});

  /// Hands the owner a handler that ends the selection (true when it did), and
  /// null when the view goes away.
  final void Function(bool Function()? handler)? onRegisterBackHandler;

  @override
  ConsumerState<SavedRoutesView> createState() => _SavedRoutesViewState();
}

class _SavedRoutesViewState extends ConsumerState<SavedRoutesView> {
  Set<int> _selected = {};
  var _selecting = false;

  @override
  void initState() {
    super.initState();
    widget.onRegisterBackHandler?.call(_handleBack);
  }

  @override
  void dispose() {
    widget.onRegisterBackHandler?.call(null);
    super.dispose();
  }

  bool _handleBack() {
    if (!_selecting) return false;
    _exitSelection();
    return true;
  }

  void _exitSelection() => setState(() {
    _selected = {};
    _selecting = false;
  });

  void _toggle(int id) => setState(() {
    _selecting = true;
    _selected = {..._selected};
    if (!_selected.remove(id)) _selected.add(id);
  });

  void _selectAll(List<SavedRouteSummary> routes) => setState(() {
    final all = {for (final r in routes) r.id};
    _selected = _selected.containsAll(all) ? {} : all;
  });

  Future<void> _deleteSelected() async {
    final ids = _selected.toList();
    final repository = ref.read(savedRouteRepositoryProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDeleteRoutes(count: ids.length),
    );
    if (confirmed != true) return;
    await repository.deleteMany(ids);
    if (mounted) _exitSelection();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final routes = ref.watch(filteredSavedRoutesProvider);
    final filter = ref.watch(savedRouteFilterProvider);
    // Nothing saved at all, or nothing that passes the filter.
    final noneSaved =
        (ref.watch(savedRoutesProvider).asData?.value.isEmpty ?? true) &&
        !narrowsSavedRoutes(filter);
    return routes.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (list) {
        final items = savedRouteItems(list, filter.sort);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_selecting)
              SelectionBar(
                count: _selected.length,
                onClose: _exitSelection,
                onSelectAll: () => _selectAll(list),
                onDelete: _deleteSelected,
              )
            else ...[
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
            ],
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          noneSaved
                              ? l10n.savedRoutesEmpty
                              : l10n.savedRoutesNoMatch,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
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
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, i) => switch (items[i]) {
                        SavedDayHeader(:final dayKey) => DateSectionHeader(
                          dayKey: dayKey,
                        ),
                        SavedRouteEntry(:final route) => _SavedRouteCard(
                          route: route,
                          selecting: _selecting,
                          selected: _selected.contains(route.id),
                          onTap: () => _selecting
                              ? _toggle(route.id)
                              : openSavedRoute(context, ref, route.id),
                          onLongPress: () => _toggle(route.id),
                        ),
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// One saved route in the History card look: the activity glyph, the title,
/// and a line with activity, distance and the time it was saved.
class _SavedRouteCard extends StatelessWidget {
  const _SavedRouteCard({
    required this.route,
    required this.selecting,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final SavedRouteSummary route;
  final bool selecting;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final type = ActivityType.fromId(route.typ);
    final details = [
      if (type != null) type.label(l10n),
      formatDistanceKm(route.distanceM, locale: locale),
      DateFormat.Hm(
        locale,
      ).format(DateTime.fromMillisecondsSinceEpoch(route.savedAt)),
    ].join(' · ');
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: AppShapes.heroCard,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: AppShapes.heroCard,
            border: selected
                ? Border.all(color: colors.primary, width: 2)
                : null,
          ),
          child: Row(
            children: [
              if (type != null) type.glyph(size: 28, color: colors.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      route.title.isEmpty
                          ? l10n.sharedRoutePreviewTitle
                          : route.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details,
                      style: text.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selecting)
                Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfirmDeleteRoutes extends StatelessWidget {
  const _ConfirmDeleteRoutes({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.sharedRoutesDeleteTitle(count)),
      content: Text(l10n.sharedRouteDeleteBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.actionCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.actionDelete),
        ),
      ],
    );
  }
}
