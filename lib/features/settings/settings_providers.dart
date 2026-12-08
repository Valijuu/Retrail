import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/data_providers.dart';
import '../../data/repositories/preferences_repository.dart';
import '../../domain/activity_type.dart';
import '../../map/map_language.dart';

/// App-interface language. `system` follows the device locale; the others force
/// an override. Mirrors the original `AppLocale`, but Flutter applies it in-app.
enum AppLanguage { system, english, german }

/// Maps a stored language tag to [AppLanguage] (`en`→english, `de`→german).
AppLanguage appLanguageFromTag(String tag) => switch (tag) {
  'en' => AppLanguage.english,
  'de' => AppLanguage.german,
  _ => AppLanguage.system,
};

/// The stored tag for a language (system → 'system').
String tagFor(AppLanguage language) => switch (language) {
  AppLanguage.english => 'en',
  AppLanguage.german => 'de',
  AppLanguage.system => 'system',
};

/// The [Locale] override for a language; null = follow the system locale.
Locale? localeFor(AppLanguage language) => switch (language) {
  AppLanguage.english => const Locale('en'),
  AppLanguage.german => const Locale('de'),
  AppLanguage.system => null,
};

/// The user's selected interface language.
final appLanguageProvider = StreamProvider<AppLanguage>(
  (ref) =>
      ref.watch(preferencesRepositoryProvider).language.map(appLanguageFromTag),
);

/// The active [Locale] override for `MaterialApp` (null = system). Unknown
/// (loading) is treated as system.
final localeProvider = Provider<Locale?>(
  (ref) => localeFor(
    ref.watch(appLanguageProvider).asData?.value ?? AppLanguage.system,
  ),
);

/// The concrete effective [Locale] — the user's explicit override, or the
/// platform's own locale when set to "system". Unlike [localeProvider],
/// where null correctly means "let MaterialApp/Localizations resolve the
/// system locale" (Flutter does that resolution for free), code that isn't
/// itself resolved by MaterialApp — `DateFormat` calls, and the foreground-
/// service notification built without a `BuildContext` — has no such
/// fallback and needs a concrete locale to actually follow the device
/// instead of silently defaulting to English.
final effectiveLocaleProvider = Provider<Locale>(
  (ref) =>
      ref.watch(localeProvider) ??
      // `dart:ui`'s PlatformDispatcher, not `WidgetsBinding.instance` — this
      // provider can build before any Flutter binding exists (e.g. a plain
      // `ProviderContainer` in a non-widget test), and WidgetsBinding.instance
      // throws in that case.
      PlatformDispatcher.instance.locale,
);

/// The language of the place names on the map and in the previews: `de` or `en`
/// (#128), from the app language, or the device's on "system".
final mapLanguageProvider = Provider<String>(
  (ref) => mapLanguageFor(ref.watch(effectiveLocaleProvider)),
);

/// The concrete locale tag for `intl`'s `DateFormat` (ride titles, history
/// date labels).
final dateFormatLocaleProvider = Provider<String>(
  (ref) => ref.watch(effectiveLocaleProvider).toString(),
);

/// Whether the countdown speaks 5…1 + "go" and vibrates (#81).
final countdownCueEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(preferencesRepositoryProvider).countdownCueEnabled,
);

/// Whether the navigation announcements are switched on (#166).
final navigationAnnouncementsEnabledProvider = StreamProvider<bool>(
  (ref) =>
      ref.watch(preferencesRepositoryProvider).navigationAnnouncementsEnabled,
);

/// Whether the navigation announcements compare with the best ride (#166).
final navigationBestTimeEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(preferencesRepositoryProvider).navigationBestTimeEnabled,
);

/// Whether the navigation announcements speak the turns of the route (#193).
final navigationTurnHintsEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(preferencesRepositoryProvider).navigationTurnHintsEnabled,
);

/// Lift detection on ski and snowboard rides (#196). On by default.
final liftDetectionEnabledProvider = StreamProvider<bool>(
  (ref) => ref.watch(preferencesRepositoryProvider).liftDetectionEnabled,
);

/// Thin testable seam over the preference writers (mirrors `SettingsViewModel`).
/// DataStore stays the single source of truth — the screen reads the live
/// providers and the controller only writes back.
class SettingsController {
  SettingsController(this._prefs);

  final PreferencesRepository _prefs;

  Future<void> setTheme(ThemeMode mode) => _prefs.setThemeMode(switch (mode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  });

  Future<void> setLanguage(AppLanguage language) =>
      _prefs.setLanguage(tagFor(language));

  Future<void> setDefaultActivity(ActivityType type) =>
      _prefs.saveLastActivityType(type.id);

  Future<void> setCountdownCue(bool enabled) =>
      _prefs.setCountdownCueEnabled(enabled);

  Future<void> setNavigationAnnouncements(bool enabled) =>
      _prefs.setNavigationAnnouncementsEnabled(enabled);

  Future<void> setNavigationBestTime(bool enabled) =>
      _prefs.setNavigationBestTimeEnabled(enabled);

  Future<void> setNavigationTurnHints(bool enabled) =>
      _prefs.setNavigationTurnHintsEnabled(enabled);

  Future<void> setLiftDetection(bool enabled) =>
      _prefs.setLiftDetectionEnabled(enabled);
}

final settingsControllerProvider = Provider<SettingsController>(
  (ref) => SettingsController(ref.watch(preferencesRepositoryProvider)),
);
