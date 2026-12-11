import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:vibration/vibration.dart';

import 'audio_session_release.dart';

export 'audio_session_release.dart' show audioChannel;

/// Speaks and buzzes the pre-ride countdown's last seconds (#81). A platform
/// seam: the countdown drives it through `CountdownCueController`, tests
/// swap in a fake.
abstract interface class CountdownAnnouncer {
  /// Picks the clip set for [locale] before the first cue.
  Future<void> prepare(Locale locale);

  /// One of the last seconds: a short buzz and the number.
  Future<void> count(int second);

  /// The ride starts: a long buzz and the start clip.
  Future<void> go();

  /// Cuts a cue still being played (the countdown was left).
  Future<void> stop();
}

/// Buzz lengths: a tick per second, a longer one when the ride starts.
const _countBuzzMs = 80;
const _goBuzzMs = 400;

/// A cue waits at most this long for a release still on its way (#209).
const _releaseMaxWait = Duration(seconds: 1);

/// Bundled clips per language: `audio/countdown/<lang>/<n>.mp3` for 5 to 1
/// and `go.mp3` for the start. Recorded once with a fixed voice (see
/// `assets/audio/countdown/README.md`), so every device plays the same clip.
const _clipFolder = 'audio/countdown';

/// Speech over other apps' audio, shared by the countdown and the navigation
/// announcements. iOS: music ducks (`duckOthers`) and spoken audio (podcasts,
/// audiobooks, sessions in the `spokenAudio` mode) pauses
/// (`interruptSpokenAudioAndMixWithOthers`), as Apple advises for turn-by-turn
/// and exercise apps (#217). Both end when [AudioSessionRelease] deactivates
/// the session with `notifyOthersOnDeactivation` (#209), which also lets a
/// paused podcast resume by itself. The `playback` category keeps the clip
/// audible with the mute switch on and the screen locked (`audio` background
/// mode). Android plays on the media stream, so the clip follows the volume
/// the rider uses for music, and asks for a ducking focus: music ducks, and a
/// podcast app decides itself whether it pauses instead.
final speechAudioContext = AudioContext(
  iOS: AudioContextIOS(
    category: AVAudioSessionCategory.playback,
    options: const {
      AVAudioSessionOptions.duckOthers,
      AVAudioSessionOptions.interruptSpokenAudioAndMixWithOthers,
    },
  ),
  android: const AudioContextAndroid(
    contentType: AndroidContentType.speech,
    usageType: AndroidUsageType.media,
    audioFocus: AndroidAudioFocus.gainTransientMayDuck,
  ),
);

/// The bundled clips plus vibration. Android plays only with the ringer on:
/// silent and vibrate mode get the buzz alone. iOS can't read its mute switch
/// and plays either way (the `playback` category ignores it); switching the
/// cue off is the setting. Every platform call is best-effort: a missing
/// clip or vibrator never holds up the countdown.
class PlatformCountdownAnnouncer implements CountdownAnnouncer {
  PlatformCountdownAnnouncer({
    AudioPlayer? player,
    this._channel = audioChannel,
    Future<void> Function(int ms)? vibrate,
    bool? isIos,
    AudioSessionRelease? release,
  }) : _player = player ?? AudioPlayer(),
       _release = release ?? sharedAudioSessionRelease,
       _vibrate = vibrate ?? ((ms) => Vibration.vibrate(duration: ms)),
       _isIos = isIos ?? Platform.isIOS;

  final AudioPlayer _player;
  final MethodChannel _channel;
  final Future<void> Function(int ms) _vibrate;
  final bool _isIos;
  final AudioSessionRelease _release;
  StreamSubscription<void>? _completions;

  /// The token of the clip playing, from [AudioSessionRelease.clipStarted].
  /// Set only once its play or resume has answered: a late end of the clip
  /// before finds none and cannot end the new clip's token (#209).
  Object? _playing;
  String _language = 'en';

  /// Done when [prepare] has finished; a cue waits for it (#191).
  Future<void> _ready = Future<void>.value();

  /// The clip already set as the player's source by [prepare].
  String? _loadedClip;

  /// Bumped by [stop]: a cue that was still waiting for [prepare] gives up.
  int _stops = 0;

  @override
  Future<void> prepare(Locale locale) => _ready = _prepare(locale);

  Future<void> _prepare(Locale locale) async {
    _language = locale.languageCode == 'de' ? 'de' : 'en';
    _loadedClip = null;
    await _quietly(() async {
      _completions ??= _player.onPlayerComplete.listen((_) => _ended());
    });
    await _quietly(() => _player.setAudioContext(speechAudioContext));
    // Copies the clips out of the bundle now, so the first cue isn't late.
    await _quietly(
      () => _player.audioCache.loadAll([
        for (final clip in _clips) _clipPath(clip),
      ]),
    );
    // The first play of a fresh player also prepares the platform player
    // (Android MediaPlayer), which made the first number late (#191): set the
    // first clip as the source now, so the first cue only has to start it.
    await _quietly(() async {
      await _player.setSource(AssetSource(_clipPath(_clips.first)));
      _loadedClip = _clips.first;
    });
  }

  @override
  Future<void> count(int second) => _cue('$second', _countBuzzMs);

  @override
  Future<void> go() => _cue('go', _goBuzzMs);

  /// Stops the clip on both platforms; the audio session is released after
  /// it, so the rider's music comes back (#209).
  @override
  Future<void> stop() async {
    _stops++;
    await _quietly(_player.stop);
    _ended();
    _release.settled();
  }

  void _ended() {
    final token = _playing;
    _playing = null;
    if (token != null) _release.clipEnded(token);
  }

  Future<void> _cue(String clip, int buzzMs) async {
    final stops = _stops;
    await _quietly(() => _vibrate(buzzMs));
    await _ready;
    if (!await _maySpeak() || stops != _stops) return;
    final token = _release.clipStarted();
    _ended();
    // A release still deactivating the session would cut this clip.
    await _quietly(
      () => _release.pending.timeout(_releaseMaxWait, onTimeout: () {}),
    );
    // Left while waiting: no clip, and its token goes.
    if (stops != _stops) {
      _release.clipEnded(token);
      return;
    }
    final bool started;
    if (clip == _loadedClip) {
      _loadedClip = null;
      started = await _quietly(_player.resume);
    } else {
      // Any other source replaces the prepared one.
      _loadedClip = null;
      started = await _quietly(
        () => _player.play(AssetSource(_clipPath(clip)), volume: 1),
      );
    }
    // A clip that did not start never completes, and one stopped meanwhile
    // was ended by the stop: release after it anyway.
    if (!started || stops != _stops) {
      _release.clipEnded(token);
      return;
    }
    _playing = token;
  }

  String _clipPath(String clip) => '$_clipFolder/$_language/$clip.mp3';

  static const _clips = ['5', '4', '3', '2', '1', 'go'];

  Future<bool> _maySpeak() async {
    if (_isIos) return true;
    try {
      return await _channel.invokeMethod<bool>('isRingerNormal') ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Runs [call]; false when it failed.
  static Future<bool> _quietly(Future<void> Function() call) async {
    try {
      await call();
      return true;
    } catch (_) {
      return false;
    }
  }
}
