import 'package:flutter/material.dart';

import '../theme/app_shapes.dart';
import '../theme/theme_context.dart';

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

/// A filled pill that shows a filter's current value and opens its picker:
/// the period wheels (#203) or the followed-route list.
class FilterRowButton extends StatelessWidget {
  const FilterRowButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.chevron_right,
  });

  final String label;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.surfaceContainer,
      borderRadius: AppShapes.pill,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppShapes.pill,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyLarge?.copyWith(color: colors.onSurface),
                ),
              ),
              const SizedBox(width: 4),
              Icon(icon, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
