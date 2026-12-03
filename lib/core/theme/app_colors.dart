import 'package:flutter/material.dart';
import '../../domain/activity_type.dart';

/// Retrail's semantic color tokens, carried over verbatim from the original
/// Android app's `Color.kt`. Access via `context.colors` (see
/// `theme_context.dart`).
///
/// Dynamic color is intentionally OFF — Retrail uses its brand palette on both
/// light and dark themes. Route line colors are identical across themes.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.surface,
    required this.onSurface,
    required this.surfaceContainer,
    required this.onSurfaceVariant,
    required this.subtleText,
    required this.hintText,
    required this.chipSecondary,
    required this.chipSecondaryText,
    required this.editActionBg,
    required this.editActionText,
    required this.deleteActionBg,
    required this.deleteActionText,
    required this.liveIndicator,
    required this.mapTerrain,
    required this.mapTerrainGrid,
    required this.routeLineBlue,
    required this.routeLineHalo,
    required this.routeExtension,
    required this.markerStartGreen,
    required this.scrim,
    required this.onMap,
  });

  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color surface;
  final Color onSurface;
  final Color surfaceContainer;
  final Color onSurfaceVariant;
  final Color subtleText;
  final Color hintText;
  final Color chipSecondary;
  final Color chipSecondaryText;
  final Color editActionBg;
  final Color editActionText;
  final Color deleteActionBg;
  final Color deleteActionText;
  final Color liveIndicator;
  final Color mapTerrain;
  final Color mapTerrainGrid;
  final Color routeLineBlue;
  final Color routeLineHalo;

  /// A follow's stretch beyond its route on the History map: a near-black on
  /// the light map, near-white on the dark one, so it matches no activity colour (#190).
  final Color routeExtension;
  final Color markerStartGreen;

  /// Opaque black behind modal content: the fullscreen map dialog's backdrop,
  /// and — at reduced alpha — the barriers that block the ride screen while a
  /// dialog is up.
  final Color scrim;

  /// White drawn on top of map content: marker rings, the activity badge's
  /// glyph, and the translucent buttons floating over a map.
  final Color onMap;

  static const AppColors light = AppColors(
    primary: Color(0xFFB45309),
    onPrimary: Color(0xFFFFF8F5),
    primaryContainer: Color(0xFFFFEDD5),
    onPrimaryContainer: Color(0xFF431407),
    surface: Color(0xFFFFF8F5),
    onSurface: Color(0xFF1C1B1F),
    surfaceContainer: Color(0xFFF3EDE8),
    onSurfaceVariant: Color(0xFF857470),
    subtleText: Color(0xFFA89080),
    hintText: Color(0xFFC8B8A8),
    chipSecondary: Color(0xFFFED7AA),
    chipSecondaryText: Color(0xFF7C2D12),
    editActionBg: Color(0xFFFFEDD5),
    editActionText: Color(0xFF92400E),
    deleteActionBg: Color(0xFFFEE2E2),
    deleteActionText: Color(0xFFB91C1C),
    liveIndicator: Color(0xFFFFBB70),
    mapTerrain: Color(0xFFDDE8DD),
    mapTerrainGrid: Color(0xFFCCE0CC),
    routeLineBlue: Color(0xFF2563EB),
    routeLineHalo: Color(0xFFFFFFFF),
    routeExtension: Color(0xFF111827),
    markerStartGreen: Color(0xFF16A34A),
    scrim: Color(0xFF000000),
    onMap: Color(0xFFFFFFFF),
  );

  static const AppColors dark = AppColors(
    primary: Color(0xFFF59E42),
    onPrimary: Color(0xFF431407),
    primaryContainer: Color(0xFF7C3A0A),
    onPrimaryContainer: Color(0xFFFFEDD5),
    surface: Color(0xFF1C1B1F),
    onSurface: Color(0xFFF3EDE8),
    surfaceContainer: Color(0xFF2B2118),
    onSurfaceVariant: Color(0xFFB5A8A0),
    subtleText: Color(0xFF8A7C70),
    hintText: Color(0xFF6E6258),
    chipSecondary: Color(0xFF7C3A0A),
    chipSecondaryText: Color(0xFFFED7AA),
    editActionBg: Color(0xFF3A2A12),
    editActionText: Color(0xFFFCD9A6),
    deleteActionBg: Color(0xFF3A1A1A),
    deleteActionText: Color(0xFFFCA5A5),
    liveIndicator: Color(0xFFFFBB70),
    mapTerrain: Color(0xFF20292A),
    mapTerrainGrid: Color(0xFF2C3A3A),
    routeLineBlue: Color(0xFF2563EB),
    routeLineHalo: Color(0xFFFFFFFF),
    routeExtension: Color(0xFFF9FAFB),
    markerStartGreen: Color(0xFF16A34A),
    scrim: Color(0xFF000000),
    onMap: Color(0xFFFFFFFF),
  );

  @override
  AppColors copyWith({
    Color? primary,
    Color? onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? surface,
    Color? onSurface,
    Color? surfaceContainer,
    Color? onSurfaceVariant,
    Color? subtleText,
    Color? hintText,
    Color? chipSecondary,
    Color? chipSecondaryText,
    Color? editActionBg,
    Color? editActionText,
    Color? deleteActionBg,
    Color? deleteActionText,
    Color? liveIndicator,
    Color? mapTerrain,
    Color? mapTerrainGrid,
    Color? routeLineBlue,
    Color? routeLineHalo,
    Color? routeExtension,
    Color? markerStartGreen,
    Color? scrim,
    Color? onMap,
  }) {
    return AppColors(
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
      surface: surface ?? this.surface,
      onSurface: onSurface ?? this.onSurface,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
      subtleText: subtleText ?? this.subtleText,
      hintText: hintText ?? this.hintText,
      chipSecondary: chipSecondary ?? this.chipSecondary,
      chipSecondaryText: chipSecondaryText ?? this.chipSecondaryText,
      editActionBg: editActionBg ?? this.editActionBg,
      editActionText: editActionText ?? this.editActionText,
      deleteActionBg: deleteActionBg ?? this.deleteActionBg,
      deleteActionText: deleteActionText ?? this.deleteActionText,
      liveIndicator: liveIndicator ?? this.liveIndicator,
      mapTerrain: mapTerrain ?? this.mapTerrain,
      mapTerrainGrid: mapTerrainGrid ?? this.mapTerrainGrid,
      routeLineBlue: routeLineBlue ?? this.routeLineBlue,
      routeLineHalo: routeLineHalo ?? this.routeLineHalo,
      routeExtension: routeExtension ?? this.routeExtension,
      markerStartGreen: markerStartGreen ?? this.markerStartGreen,
      scrim: scrim ?? this.scrim,
      onMap: onMap ?? this.onMap,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      primaryContainer: Color.lerp(
        primaryContainer,
        other.primaryContainer,
        t,
      )!,
      onPrimaryContainer: Color.lerp(
        onPrimaryContainer,
        other.onPrimaryContainer,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      surfaceContainer: Color.lerp(
        surfaceContainer,
        other.surfaceContainer,
        t,
      )!,
      onSurfaceVariant: Color.lerp(
        onSurfaceVariant,
        other.onSurfaceVariant,
        t,
      )!,
      subtleText: Color.lerp(subtleText, other.subtleText, t)!,
      hintText: Color.lerp(hintText, other.hintText, t)!,
      chipSecondary: Color.lerp(chipSecondary, other.chipSecondary, t)!,
      chipSecondaryText: Color.lerp(
        chipSecondaryText,
        other.chipSecondaryText,
        t,
      )!,
      editActionBg: Color.lerp(editActionBg, other.editActionBg, t)!,
      editActionText: Color.lerp(editActionText, other.editActionText, t)!,
      deleteActionBg: Color.lerp(deleteActionBg, other.deleteActionBg, t)!,
      deleteActionText: Color.lerp(
        deleteActionText,
        other.deleteActionText,
        t,
      )!,
      liveIndicator: Color.lerp(liveIndicator, other.liveIndicator, t)!,
      mapTerrain: Color.lerp(mapTerrain, other.mapTerrain, t)!,
      mapTerrainGrid: Color.lerp(mapTerrainGrid, other.mapTerrainGrid, t)!,
      routeLineBlue: Color.lerp(routeLineBlue, other.routeLineBlue, t)!,
      routeLineHalo: Color.lerp(routeLineHalo, other.routeLineHalo, t)!,
      routeExtension: Color.lerp(routeExtension, other.routeExtension, t)!,
      markerStartGreen: Color.lerp(
        markerStartGreen,
        other.markerStartGreen,
        t,
      )!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      onMap: Color.lerp(onMap, other.onMap, t)!,
    );
  }
}

/// Line colours of the nine activity types on the History map (#96). One hue
/// per type, a deeper tone on the light map style and a lighter one on the
/// dark style; the legend adds the icon, so colour is never the only cue.
abstract final class ActivityMapColors {
  static const Map<ActivityType, Color> light = {
    ActivityType.longboard: Color(0xFF2563EB),
    ActivityType.skateboard: Color(0xFFDC2626),
    ActivityType.mountainboard: Color(0xFF16A34A),
    ActivityType.rollerblades: Color(0xFF9333EA),
    ActivityType.rollerskates: Color(0xFFDB2777),
    ActivityType.scooter: Color(0xFF0891B2),
    ActivityType.snowboard: Color(0xFFEA580C),
    ActivityType.ski: Color(0xFFCA8A04),
    ActivityType.other: Color(0xFF475569),
  };

  static const Map<ActivityType, Color> dark = {
    ActivityType.longboard: Color(0xFF60A5FA),
    ActivityType.skateboard: Color(0xFFF87171),
    ActivityType.mountainboard: Color(0xFF4ADE80),
    ActivityType.rollerblades: Color(0xFFC084FC),
    ActivityType.rollerskates: Color(0xFFF472B6),
    ActivityType.scooter: Color(0xFF22D3EE),
    ActivityType.snowboard: Color(0xFFFB923C),
    ActivityType.ski: Color(0xFFFACC15),
    ActivityType.other: Color(0xFFCBD5E1),
  };

  /// The colour of [type] on a map of the given [brightness].
  static Color of(ActivityType type, Brightness brightness) =>
      (brightness == Brightness.dark ? dark : light)[type]!;
}
