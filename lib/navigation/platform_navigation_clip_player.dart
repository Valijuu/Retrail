import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import '../domain/turn_cues.dart' show turnClipIds;
import '../tracking/audio_session_release.dart';
import '../tracking/countdown_announcer.dart' show speechAudioContext;
import 'navigation_announcer.dart';
import 'navigation_clip.dart';

/// A clip that has not ended after this is given up on.
const Duration navigationClipMaxLength = Duration(seconds: 15);

/// A clip whose native start has not answered after this is given up on and
/// the audio player is replaced (iOS: audioplayers_darwin can leave a start
/// waiting for ever, audioplayers#1982). A start takes well under a second.
const Duration navigationClipStartMaxLength = Duration(seconds: 5);

/// Plays the bundled navigation clips of one language through the countdown's
/// audio settings (media volume; music ducks for one sentence). Unlike the
/// countdown it speaks in Android's silent and vibrate mode too: the rider
/// switched the announcements on (#216). After the last clip the audio
/// session is released, so the music comes back (#209).
class PlatformNavigationClipPlayer implements NavigationClipPlayer {
  PlatformNavigationClipPlayer({
    required this.language,
    this.turnHints = false,
    AudioPlayer? player,
    AudioPlayer Function()? playerFactory,
    AudioSessionRelease? release,
  }) : _release = release ?? sharedAudioSessionRelease,
       _newPlayer = playerFactory ?? AudioPlayer.new,
       _player = player ?? (playerFactory ?? AudioPlayer.new)();

  /// `de` or `en`, fixed for the ride.
  final String language;

  /// Whether the turn clips are copied out of the bundle in [prepare] too.
  final bool turnHints;
  final AudioPlayer Function() _newPlayer;
  AudioPlayer _player;
  final AudioSessionRelease _release;
  bool _prepared = false;

  /// Completed by [stop], so a cut clip ends its [play] at once.
  Completer<void>? _cut;

  /// Bumped by [stop]: a [play] still preparing when it came gives up.
  int _stops = 0;

  Future<void>? _preparing;

  @override
  Future<void> prepare() => _preparing ??= _prepare();

  Future<void> _prepare() async {
    await _player.setAudioContext(speechAudioContext);
    _prepared = true;
    // Copies the clips out of the bundle now, so no sentence waits for it.
    try {
      await _player.audioCache.loadAll([
        for (final clip in navigationClipIds)
          if (turnHints || !turnClipIds.contains(clip))
            navigationClipPath(language, clip),
      ]);
    } catch (_) {}
  }

  @override
  Future<void> play(String clip) async {
    final stops = _stops;
    final player = _player;
    if (!_prepared) {
      try {
        await prepare().timeout(navigationClipStartMaxLength);
      } on TimeoutException {
        _replacePlayer(player);
        rethrow;
      }
    }
    if (stops != _stops) return;
    final token = _release.clipStarted();
    try {
      await _playStarted(player, clip, stops);
    } finally {
      _release.clipEnded(token);
    }
  }

  Future<void> _playStarted(AudioPlayer player, String clip, int stops) async {
    // A release still deactivating the session would cut this clip.
    await _release.pending.timeout(
      navigationClipStartMaxLength,
      onTimeout: () {},
    );
    // Cut while waiting: the clip must not start after the stop (#209).
    if (stops != _stops) return;
    final cut = _cut = Completer<void>();
    final ended = player.onPlayerComplete.first;
    try {
      await player
          .play(AssetSource(navigationClipPath(language, clip)), volume: 1)
          .timeout(navigationClipStartMaxLength);
    } on TimeoutException {
      // The disposed player closes its events, so the wait for the end fails.
      ended.ignore();
      _replacePlayer(player);
      rethrow;
    }
    if (stops != _stops) {
      await _silence();
      return;
    }
    await Future.any([ended, cut.future]).timeout(navigationClipMaxLength);
  }

  /// Stops the clip on both platforms; the audio session is released after it
  /// (#209), so a stopped clip no longer keeps the music ducked.
  @override
  Future<void> stop() async {
    _stops++;
    final cut = _cut;
    if (cut != null && !cut.isCompleted) cut.complete();
    await _silence();
    _release.settled();
  }

  /// A hung [broken] player is let go without waiting for it (it may hang on
  /// that too); the next clip gets a new one with the same audio settings.
  void _replacePlayer(AudioPlayer broken) {
    if (!identical(broken, _player)) return;
    unawaited(broken.dispose().catchError((Object _) {}));
    _player = _newPlayer();
    _prepared = false;
    _preparing = null;
  }

  /// A hung player may not answer this either; the ride does not wait for it.
  Future<void> _silence() =>
      _player.stop().timeout(navigationClipStartMaxLength, onTimeout: () {});

  /// Releases the player and, at once, the audio session.
  @override
  Future<void> dispose() async {
    try {
      await _player.dispose();
    } finally {
      await _release.releaseNow();
    }
  }
}
