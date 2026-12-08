import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'profile_photo_paths.dart';

/// Local profile/settings store backed by [SharedPreferences], replacing the
/// original DataStore. Exposes reactive `Stream`s (seed current value, then
/// re-emit on any write) — mirroring the Kotlin `Flow` getters.
class PreferencesRepository {
  /// [photoRoot] is the app documents directory the profile photos live in.
  /// It is the folder of the *current* app container: on iOS that path
  /// changes with an update, so photo paths are stored relative to it and an
  /// absolute path from an older container is re-rooted on read (#134).
  PreferencesRepository(this._prefs, {String? photoRoot})
    : _photoPaths = ProfilePhotoPaths(photoRoot);

  final SharedPreferences _prefs;
  final ProfilePhotoPaths _photoPaths;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  static const _kUserName = 'user_name';
  static const _kOnboardingDone = 'onboarding_done';
  static const _kThemeMode = 'theme_mode';
  static const _kLanguage = 'app_language';
  static const _kLastActivityType = 'last_activity_type';
  static const _kCurrentPhoto = 'current_profile_photo';
  static const _kRecentPhotos = 'profile_photos';
  static const _kHomeStatsPeriod = 'home_stats_period';
  static const _kPendingRideDetails = 'pending_ride_details';
  static const _kBatteryHintDismissed = 'battery_hint_dismissed';
  static const _kCountdownCueEnabled = 'countdown_cue_enabled';
  static const _kNavigationAnnouncements = 'navigation_announcements_enabled';
  static const _kNavigationBestTime = 'navigation_best_time_enabled';
  static const _kNavigationTurnHints = 'navigation_turn_hints_enabled';
  static const _kLiftDetection = 'lift_detection';
  static const _kHistoryView = 'history_view';
  static const _kHistoryMapMode = 'history_map_mode';

  static const defaultUserName = 'Retrailer';
  static const defaultThemeMode = 'system';
  static const defaultLanguage = 'system';
  static const defaultActivityType = 'LONGBOARD';
  static const defaultHomeStatsPeriod = 'week';
  static const defaultHistoryView = 'list';
  static const defaultHistoryMapMode = 'lines';

  /// Max number of recent profile photos kept.
  static const maxRecentPhotos = 5;

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  Stream<String> get userName =>
      _watch(() => _prefs.getString(_kUserName) ?? defaultUserName);

  Stream<bool> get onboardingDone =>
      _watch(() => _prefs.getBool(_kOnboardingDone) ?? false);

  Stream<String> get themeMode =>
      _watch(() => _prefs.getString(_kThemeMode) ?? defaultThemeMode);

  /// App-interface language: `system` | `en` | `de`.
  Stream<String> get language =>
      _watch(() => _prefs.getString(_kLanguage) ?? defaultLanguage);

  /// Current user name synchronously (for seeding edit fields). Empty → blank.
  String get userNameNow => _prefs.getString(_kUserName) ?? '';

  /// Last activity type chosen in the picker — preselection for the next ride.
  Stream<String> get lastActivityType => _watch(() => lastActivityTypeNow);

  /// Current preselection synchronously — for the Start tap, which must not
  /// depend on a stream provider having emitted yet (issue #27).
  String get lastActivityTypeNow =>
      _prefs.getString(_kLastActivityType) ?? defaultActivityType;

  /// Period the Home hero card's stat row shows: `week` | `day` | `year`.
  Stream<String> get homeStatsPeriod => _watch(
    () => _prefs.getString(_kHomeStatsPeriod) ?? defaultHomeStatsPeriod,
  );

  Future<void> setHomeStatsPeriod(String period) async {
    await _prefs.setString(_kHomeStatsPeriod, period);
    _notify();
  }

  /// A ride stopped from the notification / Live Activity, saved without the
  /// post-ride summary: the app offers "Add details" next time it is in front
  /// (#75). Persisted — the process may die once the recording service stops.
  Stream<int?> get pendingRideDetails => _watch(() => pendingRideDetailsNow);
  int? get pendingRideDetailsNow => _prefs.getInt(_kPendingRideDetails);

  Future<void> setPendingRideDetails(int? rideId) async {
    if (rideId == null) {
      await _prefs.remove(_kPendingRideDetails);
    } else {
      await _prefs.setInt(_kPendingRideDetails, rideId);
    }
    _notify();
  }

  /// The user answered the battery-optimization hint with "Not now" (#68).
  bool get batteryHintDismissedNow =>
      _prefs.getBool(_kBatteryHintDismissed) ?? false;

  Future<void> setBatteryHintDismissed() async {
    await _prefs.setBool(_kBatteryHintDismissed, true);
    _notify();
  }

  /// Spoken 5…1 + "go" and vibration in the pre-ride countdown (#81). On
  /// unless switched off in the settings.
  Stream<bool> get countdownCueEnabled => _watch(() => countdownCueEnabledNow);

  bool get countdownCueEnabledNow =>
      _prefs.getBool(_kCountdownCueEnabled) ?? true;

  Future<void> setCountdownCueEnabled(bool enabled) async {
    await _prefs.setBool(_kCountdownCueEnabled, enabled);
    _notify();
  }

  /// Spoken distance and time cues while following a route with recording
  /// (#166). Off unless switched on in the settings.
  Stream<bool> get navigationAnnouncementsEnabled =>
      _watch(() => navigationAnnouncementsEnabledNow);

  bool get navigationAnnouncementsEnabledNow =>
      _prefs.getBool(_kNavigationAnnouncements) ?? false;

  Future<void> setNavigationAnnouncementsEnabled(bool enabled) async {
    await _prefs.setBool(_kNavigationAnnouncements, enabled);
    _notify();
  }

  /// The best-time comparison inside the navigation announcements (#166). On
  /// by default; off means distance cues only. Only meaningful while the
  /// announcements are on.
  Stream<bool> get navigationBestTimeEnabled =>
      _watch(() => navigationBestTimeEnabledNow);

  bool get navigationBestTimeEnabledNow =>
      _prefs.getBool(_kNavigationBestTime) ?? true;

  Future<void> setNavigationBestTimeEnabled(bool enabled) async {
    await _prefs.setBool(_kNavigationBestTime, enabled);
    _notify();
  }

  /// Spoken turn hints inside the navigation announcements (#193). Off by
  /// default; only meaningful while the announcements are on.
  Stream<bool> get navigationTurnHintsEnabled =>
      _watch(() => navigationTurnHintsEnabledNow);

  bool get navigationTurnHintsEnabledNow =>
      _prefs.getBool(_kNavigationTurnHints) ?? true;

  Future<void> setNavigationTurnHintsEnabled(bool enabled) async {
    await _prefs.setBool(_kNavigationTurnHints, enabled);
    _notify();
  }

  /// Lift detection on ski and snowboard rides (#196). On by default; applies
  /// to the next ride started.
  Stream<bool> get liftDetectionEnabled =>
      _watch(() => liftDetectionEnabledNow);

  bool get liftDetectionEnabledNow => _prefs.getBool(_kLiftDetection) ?? true;

  Future<void> setLiftDetectionEnabled(bool enabled) async {
    await _prefs.setBool(_kLiftDetection, enabled);
    _notify();
  }

  /// The History tab's view: `list` | `map` (#96).
  Stream<String> get historyView =>
      _watch(() => _prefs.getString(_kHistoryView) ?? defaultHistoryView);

  Future<void> setHistoryView(String view) async {
    await _prefs.setString(_kHistoryView, view);
    _notify();
  }

  /// How the History map draws the rides: `lines` | `heat` (#96).
  Stream<String> get historyMapMode =>
      _watch(() => _prefs.getString(_kHistoryMapMode) ?? defaultHistoryMapMode);

  Future<void> setHistoryMapMode(String mode) async {
    await _prefs.setString(_kHistoryMapMode, mode);
    _notify();
  }

  // ── Profile photo ────────────────────────────────────────────────────────

  String? _readCurrentPhoto() {
    final path = _prefs.getString(_kCurrentPhoto);
    return (path != null && path.isNotEmpty) ? _photoPaths.resolve(path) : null;
  }

  List<String> _readRecentPhotos() {
    final raw = _prefs.getString(_kRecentPhotos);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return [
        for (final stored in (jsonDecode(raw) as List).cast<String>())
          _photoPaths.resolve(stored),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// The selected profile photo path, or null when blank.
  Stream<String?> get currentProfilePhoto => _watch(_readCurrentPhoto);
  String? get currentProfilePhotoNow => _readCurrentPhoto();

  /// Up to [maxRecentPhotos] recent photo paths, newest first.
  Stream<List<String>> get recentProfilePhotos => _watch(_readRecentPhotos);
  List<String> get recentProfilePhotosNow => _readRecentPhotos();

  Future<void> setCurrentProfilePhoto(String? path) async {
    if (path == null || path.isEmpty) {
      await _prefs.remove(_kCurrentPhoto);
    } else {
      await _prefs.setString(_kCurrentPhoto, _photoPaths.store(path));
    }
    _notify();
  }

  Future<void> setRecentProfilePhotos(List<String> paths) async {
    await _prefs.setString(
      _kRecentPhotos,
      jsonEncode([for (final path in paths) _photoPaths.store(path)]),
    );
    _notify();
  }

  // ── Writers ──────────────────────────────────────────────────────────────

  Future<void> saveUserName(String name) async {
    await _prefs.setString(_kUserName, name);
    _notify();
  }

  Future<void> setOnboardingDone() async {
    await _prefs.setBool(_kOnboardingDone, true);
    _notify();
  }

  Future<void> setThemeMode(String mode) async {
    await _prefs.setString(_kThemeMode, mode);
    _notify();
  }

  Future<void> setLanguage(String tag) async {
    await _prefs.setString(_kLanguage, tag);
    _notify();
  }

  Future<void> saveLastActivityType(String id) async {
    await _prefs.setString(_kLastActivityType, id);
    _notify();
  }

  void _notify() => _changes.add(null);

  void dispose() => _changes.close();
}
