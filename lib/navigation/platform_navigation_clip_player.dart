import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import '../tracking/countdown_announcer.dart'
    show audioChannel, speechAudioContext;
import 'navigation_announcer.dart';
import 'navigation_clip.dart';

/// A clip that has not ended after this is given up on.
const Duration navigationClipMaxLength = Duration(seconds: 15);

/// Plays the bundled navigation clips of one language through the countdown's
/// audio settings (music ducks for one sentence, media volume). Like the
/// countdown, Android speaks only with the ringer on; iOS plays either way.
class PlatformNavigationClipPlayer implements NavigationClipPlayer {
  PlatformNavigationClipPlayer({
    required this.language,
    AudioPlayer? player,
    this.channel = audioChannel,
    bool? isIos,
  }) : _player = player ?? AudioPlayer(),
       _isIos = isIos ?? Platform.isIOS;

  /// `de` or `en`, fixed for the ride.
  final String language;
  final MethodChannel channel;
  final AudioPlayer _player;
  final bool _isIos;
  bool _prepared = false;

  /// Completed by [stop], so a cut clip ends its [play] at once.
  Completer<void>? _cut;

  @override
  Future<void> play(String clip) async {
    if (!await _maySpeak()) return;
    if (!_prepared) {
      await _player.setAudioContext(speechAudioContext);
      _prepared = true;
    }
    final cut = _cut = Completer<void>();
    final ended = _player.onPlayerComplete.first;
    await _player.play(
      AssetSource(navigationClipPath(language, clip)),
      volume: 1,
    );
    await Future.any([ended, cut.future]).timeout(navigationClipMaxLength);
  }

  /// iOS releases the ducking audio session only when a clip plays to its end
  /// (audioplayers_darwin), so iOS mutes the clip and lets it run out; a
  /// stopped clip would keep the rider's music ducked.
  @override
  Future<void> stop() async {
    final cut = _cut;
    if (cut != null && !cut.isCompleted) cut.complete();
    await (_isIos ? _player.setVolume(0) : _player.stop());
  }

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
