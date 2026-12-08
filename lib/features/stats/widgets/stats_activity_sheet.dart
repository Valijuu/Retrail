import 'package:flutter/material.dart';

import '../../../core/theme/theme_context.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../domain/activity_group.dart';
import '../../../l10n/app_localizations.dart';
import '../../onboarding/activity_type_ui.dart';
import '../stats_labels.dart';

/// Lets the rider pick the whole Wheels or Snow group or one type of it. Two
/// headed sections, "All" first in each, the chosen row ticked (#198).
Future<ActivitySelection?> pickStatsActivity(
  BuildContext context, {
  required ActivitySelection current,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<ActivitySelection>(
    context: context,
    builder: (context) {
      final colors = context.colors;
      final text = Theme.of(context).textTheme;
      return ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              l10n.statsChooseActivity,
              style: text.titleLarge?.copyWith(color: colors.onSurface),
            ),
          ),
          for (final group in ActivityGroup.values) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(
                groupName(group, l10n),
                style: text.labelLarge?.copyWith(color: colors.primary),
              ),
            ),
            _row(
              context,
              label: l10n.statsAllInGroup,
              icon: groupIcon(group),
              selection: ActivitySelection.group(group),
              current: current,
            ),
            for (final type in ActivityChoices.typesOf(group))
              _row(
                context,
                label: type.label(l10n),
                glyph: type.glyph(size: 24),
                selection: ActivitySelection.type(type),
                current: current,
                indent: true,
              ),
          ],
        ],
      );
    },
  );
}

Widget _row(
  BuildContext context, {
  required String label,
  required ActivitySelection selection,
  required ActivitySelection current,
  IconData? icon,
  Widget? glyph,
  bool indent = false,
}) {
  final chosen = selection == current;
  return ListTile(
    contentPadding: EdgeInsets.only(left: indent ? 36 : 20, right: 20),
    leading: glyph ?? Icon(icon),
    title: Text(label),
    selected: chosen,
    trailing: chosen ? const Icon(Icons.check) : null,
    onTap: () => Navigator.of(context).pop(selection),
  );
}
