import 'package:flutter/material.dart';

import '../../../core/theme/theme_context.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../domain/activity_group.dart';
import '../../../domain/stats_period.dart';
import '../../../l10n/app_localizations.dart';
import '../stats_labels.dart';

/// Lets the rider pick one of [periods] (newest first).
Future<StatsPeriod?> pickStatsPeriod(
  BuildContext context, {
  required List<StatsPeriod> periods,
  required StatsPeriod current,
  required String locale,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<StatsPeriod>(
    context: context,
    builder: (_) => _OptionList<StatsPeriod>(
      title: l10n.statsChoosePeriod,
      items: periods,
      selected: current,
      labelOf: (p) => periodTitle(p, l10n, locale),
    ),
  );
}

/// Lets the rider pick one of the activity [options].
Future<ActivitySelection?> pickStatsActivity(
  BuildContext context, {
  required List<ActivitySelection> options,
  required ActivitySelection current,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<ActivitySelection>(
    context: context,
    builder: (_) => _OptionList<ActivitySelection>(
      title: l10n.statsChooseActivity,
      items: options,
      selected: current,
      labelOf: (s) => selectionLabel(s, l10n),
    ),
  );
}

class _OptionList<T> extends StatelessWidget {
  const _OptionList({
    required this.title,
    required this.items,
    required this.selected,
    required this.labelOf,
  });

  final String title;
  final List<T> items;
  final T selected;
  final String Function(T) labelOf;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(color: colors.onSurface),
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final item in items)
                ListTile(
                  title: Text(labelOf(item)),
                  selected: item == selected,
                  trailing: item == selected ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.of(context).pop(item),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
