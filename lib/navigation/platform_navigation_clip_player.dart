import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

import '../domain/turn_cues.dart' show turnClipIds;
import '../tracking/countdown_announcer.dart'
    show audioChannel, speechAudioContext;
import 'navigation_announcer.dart';
import 'navigation_clip.dart';

/// A clip that has not ended after this is given up on.
const Duration navigationClipMaxLength = Duration(seconds: 15);

/// A clip whose native start has not answered after this is given up on and
/// the audio player is replaced (iOS: audioplayers_darwin can leave a start
/// waiting for ever, audioplayers#1982). A start takes well under a second.
const Duration navigationClipStartMaxLength = Duration(seconds: 5);

/// Plays the bundled navigation clips of one language through the countdown's
/// audio settings (music ducks for one sentence, media volume). Like the
/// countdown, Android speaks only with the ringer on; iOS plays either way.
class PlatformNavigationClipPlayer implements NavigationClipPlayer {
  PlatformNavigationClipPlayer({
    required this.language,
    this.turnHints = false,
    AudioPlayer? player,
    AudioPlayer Function()? playerFactory,
    this.channel = audioChannel,
    bool? isIos,
    void Function(String message)? log,
  }) : log = log ?? _debugLog,
       _newPlayer = playerFactory ?? AudioPlayer.new,
       _player = player ?? (playerFactory ?? AudioPlayer.new)(),
       _isIos = isIos ?? Platform.isIOS;

  /// `de` or `en`, fixed for the ride.
  final String language;

  /// Whether the turn clips are copied out of the bundle in [prepare] too.
  final bool turnHints;
  final MethodChannel channel;

  /// The app log; a clip skipped for the ringer goes there too (#213).
  final void Function(String message) log;
  final AudioPlayer Function() _newPlayer;
  AudioPlayer _player;
  final bool _isIos;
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
    if (!await _maySpeak()) {
      log('skipped $clip: ringer not normal');
      return;
    }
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

  /// iOS releases the ducking audio session only when a clip plays to its end
  /// (audioplayers_darwin), so iOS mutes the clip and lets it run out; a
  /// stopped clip would keep the rider's music ducked.
  @override
  Future<void> stop() async {
    _stops++;
    final cut = _cut;
    if (cut != null && !cut.isCompleted) cut.complete();
    await _silence();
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
  Future<void> _silence() => (_isIos ? _player.setVolume(0) : _player.stop())
      .timeout(navigationClipStartMaxLength, onTimeout: () {});

  /// iOS first lets a muted clip run out, for the reason given at [stop].
  @override
  Future<void> dispose() async {
    if (_isIos && _player.state == PlayerState.playing) {
      try {
        await _player.onPlayerComplete.first.timeout(navigationClipMaxLength);
      } catch (_) {}
    }
    await _player.dispose();
  }

  Future<bool> _maySpeak() async {
    if (_isIos) return true;
    try {
      return await channel.invokeMethod<bool>('isRingerNormal') ?? true;
    } catch (_) {
      return true;
    }
  }
}

void _debugLog(String message) => debugPrint('navigation: $message');
