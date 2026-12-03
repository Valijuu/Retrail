import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme_context.dart';

/// The bar of a multi-selection: close, the count, optional extra actions
/// (such as share), select all and delete. Delete (and the extra actions, which add their own
/// state) stay off while nothing is selected (issue #30). History and the
/// saved routes share it.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.count,
    required this.onClose,
    required this.onSelectAll,
    required this.onDelete,
    this.actions = const [],
  });

  final int count;
  final VoidCallback onClose;
  final VoidCallback onSelectAll;
  final VoidCallback onDelete;

  /// Buttons before select all, such as share.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return Container(
      color: colors.primaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            icon: Icon(Icons.close, color: colors.onSurface),
            tooltip: l10n.a11yExitSelection,
          ),
          Expanded(
            child: Text(
              l10n.selectionCount(count),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(color: colors.onSurface),
            ),
          ),
          ...actions,
          IconButton(
            onPressed: onSelectAll,
            icon: Icon(Icons.select_all, color: colors.primary),
            tooltip: l10n.selectAll,
          ),
          IconButton(
            // Nothing to delete with an empty selection (issue #30).
            onPressed: count > 0 ? onDelete : null,
            icon: Icon(
              Icons.delete,
              color: count > 0
                  ? colors.primary
                  : colors.onSurfaceVariant.withValues(alpha: 0.38),
            ),
            tooltip: l10n.actionDelete,
          ),
        ],
      ),
    );
  }
}
