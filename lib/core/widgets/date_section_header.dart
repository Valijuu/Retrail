import 'package:flutter/material.dart';

import '../../domain/formatters.dart';
import '../../l10n/app_localizations.dart';
import '../theme/theme_context.dart';

/// The day title above a group of cards (Today, Yesterday or the full date),
/// with a line after it. Shared by the History list and the saved routes.
class DateSectionHeader extends StatelessWidget {
  const DateSectionHeader({super.key, required this.dayKey});

  /// The day as `yyyy-MM-dd`.
  final String dayKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final label = formatDateLabel(
      dayKey,
      todayLabel: l10n.dateToday,
      yesterdayLabel: l10n.dateYesterday,
      locale: Localizations.localeOf(context).toString(),
    );
    // A section title, not a dimmed label: in labelSmall/onSurfaceVariant
    // it matched the cards' own metadata line and got lost between them.
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 12, bottom: 4),
      child: Row(
        children: [
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: colors.onSurface),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Divider(
              height: 1,
              thickness: 1,
              color: colors.onSurfaceVariant.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
    );
  }
}
