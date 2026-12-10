import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Channel to the host apps: `isRingerNormal` (Android, `MainActivity.kt`) and
/// `releaseAudioSession` (iOS, `AppDelegate.swift`).
const audioChannel = MethodChannel('retrail/audio');

/// How long after the last clip ended the iOS audio session is released. A
/// cue of several clips starts its next clip well within this, so the music
/// does not come up and duck again between them.
const Duration audioSessionReleaseDelay = Duration(milliseconds: 500);

/// Gives the ducked audio of other apps back after a spoken clip (#209).
///
/// audioplayers_darwin 6.5.0 never deactivates the iOS audio session: on a
/// clip's end it asks for `setActive(anyIsPlaying)` while the clip still counts
/// as playing, and a stopped clip skips that call. With `duckOthers` the music
/// stays ducked until the session is deactivated, so the host deactivates it
/// (with `notifyOthersOnDeactivation`) once no clip has played for
/// [audioSessionReleaseDelay]. The next clip activates it again. Android needs
/// nothing: audioplayers_android gives the audio focus back itself.
///
/// One instance is shared by the countdown and the navigation clips, so a clip
/// of one cancels a release the other scheduled.
class AudioSessionRelease {
  AudioSessionRelease({
    this.channel = audioChannel,
    this.delay = audioSessionReleaseDelay,
    bool? isIos,
  }) : _isIos = isIos ?? Platform.isIOS;

  final MethodChannel channel;
  final Duration delay;
  final bool _isIos;
  Timer? _timer;

  /// A clip starts: a release still pending is called off.
  void clipStarted() {
    _timer?.cancel();
    _timer = null;
  }

  /// A clip ended or was stopped: the session is released after [delay],
  /// unless another clip starts first.
  void clipEnded() {
    if (!_isIos) return;
    _timer?.cancel();
    _timer = Timer(delay, () {
      _timer = null;
      unawaited(_release());
    });
  }

  /// Releases the session now (the player is going away).
  Future<void> releaseNow() async {
    if (!_isIos) return;
    clipStarted();
    await _release();
  }

  /// Best-effort: a failing release never reaches a ride or the countdown.
  Future<void> _release() async {
    try {
      await channel.invokeMethod<void>('releaseAudioSession');
    } catch (_) {}
  }
}

/// The release shared by every player that speaks with ducking.
final sharedAudioSessionRelease = AudioSessionRelease();
