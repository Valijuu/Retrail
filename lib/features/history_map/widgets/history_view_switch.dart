import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../history_map_providers.dart';

/// The switch is this wide (dp) or more before its icons are shown.
const double _iconsMinWidth = 340;

/// A segment's label: one line, scaled down when it would not fit.
class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, softWrap: false),
  );
}

/// The Liste/Karte/Strecken switch at the top of the History tab (#96). The choice is
/// stored, so it comes back after the app was closed or reopened.
class HistoryViewSwitch extends ConsumerWidget {
  const HistoryViewSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(historyViewProvider).value ?? HistoryView.list;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // On a narrow screen the icons go, so "Strecken" stays on one line.
          final icons = constraints.maxWidth >= _iconsMinWidth;
          return SizedBox(
            width: double.infinity,
            child: SegmentedButton<HistoryView>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: HistoryView.list,
                  icon: icons ? const Icon(Icons.view_list) : null,
                  label: _Label(l10n.historyViewList),
                ),
                ButtonSegment(
                  value: HistoryView.map,
                  icon: icons ? const Icon(Icons.map_outlined) : null,
                  label: _Label(l10n.historyViewMap),
                ),
                ButtonSegment(
                  value: HistoryView.routes,
                  icon: icons ? const Icon(Icons.route) : null,
                  label: _Label(l10n.historyViewRoutes),
                ),
              ],
              selected: {view},
              onSelectionChanged: (s) =>
                  ref.read(historyMapControllerProvider).setView(s.single),
            ),
          );
        },
      ),
    );
  }
}
