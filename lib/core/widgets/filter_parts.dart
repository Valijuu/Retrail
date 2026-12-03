import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/theme_context.dart';
import 'pill_dropdown.dart';

/// A small uppercase label above a filter section.
class FilterSectionLabel extends StatelessWidget {
  const FilterSectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Text(
      text.toUpperCase(),
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
    );
  }
}

/// One half (Von or Bis) of the month-range picker: a small dimmed label
/// above a [PillDropdown] of the 12 localized month names.
class MonthRangeDropdown extends StatelessWidget {
  const MonthRangeDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.locale,
    required this.onChanged,
  });

  final String label;
  final int value;
  final String locale;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final monthFormat = DateFormat.MMMM(locale);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        PillDropdown<int>(
          value: value,
          items: const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
          itemLabel: (month) => monthFormat.format(DateTime(2000, month)),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
