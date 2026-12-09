import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../theme/theme_context.dart';
import 'app_bottom_sheet.dart';

/// One column of a [WheelPicker]: [itemCount] rows named by [label], the row
/// [selected] in the middle. [onChanged] gets the row a drag snaps to.
/// Screen readers announce [semanticLabel] with the selected row and can step
/// it up or down.
class WheelColumn {
  const WheelColumn({
    required this.itemCount,
    required this.selected,
    required this.label,
    required this.onChanged,
    required this.semanticLabel,
    this.flex = 1,
    this.rows,
  });

  final int itemCount;
  final int selected;
  final String Function(int index) label;
  final ValueChanged<int> onChanged;
  final String semanticLabel;
  final int flex;

  /// Names the set of rows: when it changes (another year's months), the
  /// column is built anew on [selected] instead of scrolling its old rows.
  final Object? rows;
}

/// Scrollable columns whose middle row is the selection, highlighted in the
/// primary colour on a band, fading out above and below; a snap gives a
/// selection click (#203). A column follows a [WheelColumn.selected] changed
/// from outside, so one column can carry another along.
class WheelPicker extends StatelessWidget {
  const WheelPicker({super.key, required this.columns});

  final List<WheelColumn> columns;

  static const itemExtent = 48.0;
  static const _visibleRows = 5;
  static const height = itemExtent * _visibleRows;
  static const _bandRadius = 12.0;
  static const _fadeStop = 0.3;

  /// Key of column [index]'s scroll view, for tests and device checks.
  static Key columnKey(int index) => ValueKey('wheel-column-$index');

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Center(
            child: Container(
              height: itemExtent,
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: BorderRadius.circular(_bandRadius),
              ),
            ),
          ),
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black,
                Colors.black,
                Colors.transparent,
              ],
              stops: [0, _fadeStop, 1 - _fadeStop, 1],
            ).createShader(rect),
            child: Row(
              children: [
                for (var i = 0; i < columns.length; i++)
                  Expanded(
                    flex: columns[i].flex,
                    child: _WheelColumnView(
                      key: ValueKey((i, columns[i].rows)),
                      scrollKey: columnKey(i),
                      column: columns[i],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WheelColumnView extends StatefulWidget {
  const _WheelColumnView({
    super.key,
    required this.scrollKey,
    required this.column,
  });

  final Key scrollKey;
  final WheelColumn column;

  @override
  State<_WheelColumnView> createState() => _WheelColumnViewState();
}

class _WheelColumnViewState extends State<_WheelColumnView> {
  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: widget.column.selected);

  @override
  void didUpdateWidget(covariant _WheelColumnView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.column.selected;
    // A drag reports each row it passes and the parent echoes it back; only a
    // change made elsewhere (the other side of a range, another column) moves
    // the wheel, after this frame, when the scroll view knows its new rows.
    if (target == oldWidget.column.selected &&
        widget.column.itemCount == oldWidget.column.itemCount) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      if (_controller.selectedItem == widget.column.selected) return;
      if (_controller.position.isScrollingNotifier.value) return;
      _controller.jumpToItem(widget.column.selected);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme.titleLarge;
    final column = widget.column;
    final wheel = ListWheelScrollView.useDelegate(
      key: widget.scrollKey,
      controller: _controller,
      itemExtent: WheelPicker.itemExtent,
      physics: const FixedExtentScrollPhysics(),
      diameterRatio: 1.6,
      overAndUnderCenterOpacity: 0.55,
      onSelectedItemChanged: (index) {
        if (index == column.selected) return;
        HapticFeedback.selectionClick();
        column.onChanged(index);
      },
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: column.itemCount,
        builder: (context, index) {
          final selected = index == column.selected;
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  column.label(index),
                  maxLines: 1,
                  style: text?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? colors.primary : colors.onSurface,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    final i = column.selected;
    final hasNext = i + 1 < column.itemCount;
    return Semantics(
      label: column.semanticLabel,
      value: column.label(i),
      increasedValue: hasNext ? column.label(i + 1) : null,
      decreasedValue: i > 0 ? column.label(i - 1) : null,
      onIncrease: hasNext ? () => _step(1) : null,
      onDecrease: i > 0 ? () => _step(-1) : null,
      child: ExcludeSemantics(child: wheel),
    );
  }

  void _step(int by) => _controller.animateToItem(
    widget.column.selected + by,
    duration: const Duration(milliseconds: 200),
    curve: Curves.easeOut,
  );
}

/// Builds a wheel sheet's content for the [value] chosen so far.
typedef WheelSheetBuilder<T> =
    Widget Function(BuildContext context, T value, ValueChanged<T> onChanged);

/// Opens [builder] in a bottom sheet with a [title], Cancel and Confirm.
/// Returns the value only on Confirm; Cancel and dragging down return null.
Future<T?> showWheelSheet<T>({
  required BuildContext context,
  required String title,
  required T initial,
  required WheelSheetBuilder<T> builder,
}) => showAppBottomSheet<T>(
  context: context,
  builder: (_) =>
      _WheelSheet<T>(title: title, initial: initial, builder: builder),
);

class _WheelSheet<T> extends StatefulWidget {
  const _WheelSheet({
    required this.title,
    required this.initial,
    required this.builder,
  });

  final String title;
  final T initial;
  final WheelSheetBuilder<T> builder;

  @override
  State<_WheelSheet<T>> createState() => _WheelSheetState<T>();
}

class _WheelSheetState<T> extends State<_WheelSheet<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final buttonStyle = text.titleMedium?.copyWith(fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              widget.title,
              style: text.titleLarge?.copyWith(color: colors.onSurface),
            ),
          ),
          widget.builder(
            context,
            _value,
            (value) => setState(() => _value = value),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    l10n.actionCancel,
                    style: buttonStyle?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 24,
                child: VerticalDivider(color: colors.hintText),
              ),
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(_value),
                  child: Text(
                    l10n.actionConfirm,
                    style: buttonStyle?.copyWith(color: colors.primary),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
