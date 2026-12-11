import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';

/// Channel to the host apps: `isRingerNormal` (Android, `MainActivity.kt`, read
/// by the countdown only) and `releaseAudioSession` (iOS, `AppDelegate.swift`).
const audioChannel = MethodChannel('retrail/audio');

/// How long after the last clip ended the iOS audio session is released. A
/// cue of several clips starts its next clip well within this, so the music
/// does not come up and duck again between them.
const Duration audioSessionReleaseDelay = Duration(milliseconds: 500);

/// A clip whose end was never reported counts as ended after this, so one lost
/// end cannot keep the music ducked. Longer than the longest navigation clip
/// path: waiting for a release (`5` s), its start (`5` s) and the clip (`15` s).
const Duration audioSessionClipMaxLength = Duration(seconds: 30);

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
/// One instance is shared by the countdown and the navigation clips. Each clip
/// holds a token from [clipStarted] until [clipEnded]; the session is released
/// only while no clip holds one, so a late end of a stopped clip or a player
/// going away never cuts a clip that started since.
class AudioSessionRelease {
  AudioSessionRelease({
    this.channel = audioChannel,
    this.delay = audioSessionReleaseDelay,
    bool? isIos,
    void Function(String message)? log,
  }) : _isIos = isIos ?? Platform.isIOS,
       log = log ?? debugPrint;

  final MethodChannel channel;
  final Duration delay;

  /// The app log: a release that fails goes there.
  final void Function(String message) log;

  /// The release on its way to the host; a clip waits for it ([pending]).
  Future<void>? _inFlight;
  final bool _isIos;

  /// The clips playing, each with the timer that ends it if its end is lost.
  final _playing = <Object, Timer>{};
  Timer? _timer;

  /// A clip starts: a release still pending is called off. Returns the token
  /// the clip hands to [clipEnded].
  Object clipStarted() {
    _cancel();
    final token = Object();
    _playing[token] = Timer(audioSessionClipMaxLength, () => clipEnded(token));
    return token;
  }

  /// The clip of [token] ended, failed or was stopped (more than once is
  /// harmless): the session is released after [delay] if no clip plays.
  void clipEnded(Object token) {
    _playing.remove(token)?.cancel();
    settled();
  }

  /// A player went quiet (a stop): the session is released after [delay] if
  /// no clip plays and none starts first.
  void settled() {
    if (!_isIos || _playing.isNotEmpty) return;
    _cancel();
    _timer = Timer(delay, () {
      _timer = null;
      if (_playing.isEmpty) unawaited(_release());
    });
  }

  /// Releases the session now (a player is going away), unless a clip of
  /// another player plays.
  Future<void> releaseNow() async {
    if (!_isIos || _playing.isNotEmpty) return;
    _cancel();
    await _release();
  }

  void _cancel() {
    _timer?.cancel();
    _timer = null;
  }

  /// Completes when no release is on its way to the host. A clip awaits it
  /// before it starts, so a deactivation still running cannot cut it.
  Future<void> get pending => _inFlight ?? Future<void>.value();

  Future<void> _release() {
    final call = _invoke();
    _inFlight = call;
    return call.whenComplete(() {
      if (identical(_inFlight, call)) _inFlight = null;
    });
  }

  /// Best-effort: a failing release is logged and never reaches a ride or the
  /// countdown.
  Future<void> _invoke() async {
    try {
      await channel.invokeMethod<void>('releaseAudioSession');
    } catch (error) {
      log('audio session release failed: $error');
    }
  }
}

/// The release shared by every player that speaks with ducking.
final sharedAudioSessionRelease = AudioSessionRelease();
