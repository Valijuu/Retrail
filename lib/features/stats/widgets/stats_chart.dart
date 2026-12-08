import 'package:flutter/material.dart';

import '../../../core/theme/theme_context.dart';
import '../../../domain/stats_buckets.dart';

/// Bar chart of the statistics screen: one bar per bucket, the [accentIndex]
/// bar in the primary colour, the rest quiet. A tap selects the nearest bar and
/// shows its label and value above the chart; a tap outside clears it. Pure:
/// it only draws what it is given, and picks no data itself.
class StatsChart extends StatefulWidget {
  const StatsChart({
    super.key,
    required this.buckets,
    required this.labelOf,
    required this.valueText,
    this.accentIndex,
    this.animationKey,
    this.height = 180,
  });

  final List<StatsBucket> buckets;
  final String Function(StatsBucket bucket) labelOf;
  final String Function(double value) valueText;
  final int? accentIndex;

  /// Bars grow in again and the selection resets only when this changes
  /// (period and selection), not on every rebuild of the data.
  final Object? animationKey;
  final double height;

  static const growDuration = Duration(milliseconds: 300);

  @override
  State<StatsChart> createState() => _StatsChartState();
}

class _StatsChartState extends State<StatsChart> {
  int? _selected;

  @override
  void didUpdateWidget(StatsChart old) {
    super.didUpdateWidget(old);
    if (old.animationKey != widget.animationKey) _selected = null;
  }

  int _nearest(double dx, double width) {
    final slot = width / widget.buckets.length;
    return (dx / slot).floor().clamp(0, widget.buckets.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final selected = _selected;
    final reduced = MediaQuery.of(context).disableAnimations;
    final peak = widget.buckets.fold<double>(
      0,
      (max, b) => b.value > max ? b.value : max,
    );

    return TapRegion(
      onTapOutside: (_) {
        if (_selected != null) setState(() => _selected = null);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 24,
            child: selected == null
                ? null
                : Text(
                    '${widget.labelOf(widget.buckets[selected])} · '
                    '${widget.valueText(widget.buckets[selected].value)}',
                    style: text.labelLarge?.copyWith(color: colors.onSurface),
                  ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: widget.height,
            child: LayoutBuilder(
              builder: (context, box) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => setState(
                  () => _selected = _nearest(d.localPosition.dx, box.maxWidth),
                ),
                child: Stack(
                  children: [
                    TweenAnimationBuilder<double>(
                      key: ValueKey(widget.animationKey),
                      tween: Tween(begin: reduced ? 1 : 0, end: 1),
                      duration: reduced
                          ? Duration.zero
                          : StatsChart.growDuration,
                      curve: Curves.easeOutCubic,
                      builder: (_, grow, _) => CustomPaint(
                        size: Size.infinite,
                        painter: _BarsPainter(
                          values: [for (final b in widget.buckets) b.value],
                          peak: peak,
                          grow: grow,
                          accentIndex: widget.accentIndex,
                          selected: selected,
                          accent: colors.primary,
                          quiet: colors.onSurfaceVariant.withValues(
                            alpha: 0.28,
                          ),
                          empty: colors.onSurfaceVariant.withValues(
                            alpha: 0.12,
                          ),
                          ink: colors.onSurface,
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < widget.buckets.length; i++)
                          Expanded(
                            child: Semantics(
                              label: widget.labelOf(widget.buckets[i]),
                              value: widget.valueText(widget.buckets[i].value),
                              selected: i == selected,
                              onTap: () => setState(() => _selected = i),
                              child: const SizedBox.expand(),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.values,
    required this.peak,
    required this.grow,
    required this.accentIndex,
    required this.selected,
    required this.accent,
    required this.quiet,
    required this.empty,
    required this.ink,
  });

  final List<double> values;
  final double peak;
  final double grow;
  final int? accentIndex;
  final int? selected;
  final Color accent;
  final Color quiet;
  final Color empty;
  final Color ink;

  static const _minBarHeight = 4.0;
  static const _gapShare = 0.3;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / values.length;
    final barWidth = slot * (1 - _gapShare);
    for (var i = 0; i < values.length; i++) {
      final share = peak > 0 ? values[i] / peak : 0.0;
      final height = values[i] > 0
          ? _minBarHeight + (size.height - _minBarHeight) * share * grow
          : _minBarHeight;
      // The current bar keeps its accent; a tapped bar is marked in the ink
      // colour, so both stay visible at once.
      final color = i == accentIndex
          ? accent
          : i == selected
          ? ink
          : (values[i] <= 0 ? empty : quiet);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          i * slot + (slot - barWidth) / 2,
          size.height - height,
          barWidth,
          height,
        ),
        Radius.circular(barWidth.clamp(0, 8) / 2),
      );
      canvas.drawRRect(rect, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.values != values ||
      old.grow != grow ||
      old.selected != selected ||
      old.accentIndex != accentIndex ||
      old.accent != accent ||
      old.quiet != quiet;
}
