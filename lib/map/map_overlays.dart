import 'package:flutter/material.dart';

import '../core/theme/theme_context.dart';
import 'map_attribution.dart';

/// A round button on a map (fullscreen, close). Themed like the live map's
/// recenter button and compass (app surface, primary icon), but translucent, so
/// it does not hide the map corner.
class MapCircleButton extends StatelessWidget {
  const MapCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.surface.withValues(alpha: 0.6),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onTap,
        icon: Icon(icon, color: colors.primary),
        tooltip: tooltip,
      ),
    );
  }
}

/// The tile credit at the bottom centre of a preview or fullscreen map. Place
/// it inside a [Stack].
class MapCreditOverlay extends StatelessWidget {
  const MapCreditOverlay({super.key});

  @override
  Widget build(BuildContext context) => const Positioned(
    left: 0,
    right: 0,
    bottom: kMapAttributionInset,
    child: Center(child: MapAttribution(onOpen: openMapCopyright)),
  );
}
