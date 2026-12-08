import 'dart:async';

import '../domain/navigation_cues.dart';
import '../domain/turn_cues.dart' show turnNowClipSuffix;

/// Plays one bundled clip. A platform seam: tests swap in a fake.
abstract interface class NavigationClipPlayer {
  /// Readies the player before the first cue: the audio settings and the
  /// clips of its language, so no sentence waits for them (#191).
  Future<void> prepare();

  /// Plays [clip] and completes when it has ended; throws when it cannot.
  Future<void> play(String clip);

  /// Cuts the clip being played.
  Future<void> stop();

  /// Releases the player; nothing is played after it.
  Future<void> dispose();
}

/// A cue waiting longer than this is stale and dropped.
const int navigationCueMaxWaitMs = 10000;

/// A finish sentence still being said when the ride ends is let finish for at
/// most this long, so "Ziel erreicht, Zeitvergleich beendet" is not cut when the
/// rider stops the recording right at the finish.
const Duration navigationFinishGrace = Duration(seconds: 8);

/// One clip that has not completed after this is given up on, so a hung native
/// player cannot hold back every cue after it (the iPhone fell silent after
/// about 3 km; audioplayers#1982). Longer than the start limit plus the
/// longest clip of the player.
const Duration navigationClipPlayMaxLength = Duration(seconds: 25);

/// A turn hint is time-critical: waiting longer than this makes it stale.
const int navigationTurnMaxWaitMs = 3000;

/// Speaks [NavigationCue]s one after the other (#166): distance cues first,
/// then time, then route (in [NavigationCueKind] order, a turn hint before all of them); a newer cue of the same kind replaces one still
/// waiting; a cue that waited too long is dropped; a clip that cannot play ends
/// its cue silently and is logged.
class NavigationAnnouncer {
  NavigationAnnouncer({
    required this.player,
    required this.nowMs,
    void Function(String message)? log,
    void Function(String message)? trace,
  }) : log = log ?? ((_) {}),
       trace = trace ?? ((_) {});

  final NavigationClipPlayer player;

  /// The ride clock in milliseconds; a cue's age is measured on it.
  final int Function() nowMs;
  final void Function(String message) log;

  /// Every cue queued, spoken or dropped, for evaluating a ride from the log.
  final void Function(String message) trace;
  final _waiting = <({NavigationCue cue, int atMs})>[];
  Future<void>? _draining;
  bool _stopped = false;

  /// [stop] was called and waits for a finish sentence: nothing new is queued.
  bool _ending = false;

  /// Bumped by [clear]: a cue being spoken stops after its current clip.
  int _generation = 0;

  /// Completes when everything queued so far has been spoken or dropped.
  Future<void> get idle => _draining ?? Future<void>.value();

  void enqueue(NavigationCue cue) {
    if (_stopped || _ending) return;
    // A newer cue replaces a waiting one of its kind, but a turn's "now" is
    // never replaced: the next turn's advance hint must not hide it (#193).
    _waiting.removeWhere(
      (entry) => entry.cue.kind == cue.kind && !_isTurnNow(entry.cue),
    );
    trace('queued ${cue.kind.name} ${cue.clips.join('+')}');
    // Kind order, first come first served within a kind.
    final at = _waiting.indexWhere(
      (entry) => entry.cue.kind.index > cue.kind.index,
    );
    final entry = (cue: cue, atMs: nowMs());
    if (at < 0) {
      _waiting.add(entry);
    } else {
      _waiting.insert(at, entry);
    }
    _draining ??= _drain();
  }

  static bool _isTurnNow(NavigationCue cue) =>
      cue.kind == NavigationCueKind.turn &&
      cue.clips.any((clip) => clip.endsWith(turnNowClipSuffix));

  /// Drops the waiting cues of [kind] (not the clip being played): the turns
  /// of another direction no longer apply.
  void dropWaiting(NavigationCueKind kind) {
    final before = _waiting.length;
    _waiting.removeWhere((entry) => entry.cue.kind == kind);
    if (_waiting.length != before) trace('dropped waiting ${kind.name}');
  }

  /// Readies the player; a failure is logged and the cues play anyway.
  Future<void> prepare() async {
    try {
      await player.prepare();
    } catch (error) {
      log('prepare failed: $error');
    }
  }

  /// Drops what is queued and cuts the clip being played (a pause or a jump:
  /// what was computed before is no longer true); later cues still play.
  Future<void> clear() async {
    _generation++;
    if (_waiting.isNotEmpty) trace('cleared ${_waiting.length} waiting');
    _waiting.clear();
    try {
      await player.stop();
    } catch (error) {
      log('stop failed: $error');
    }
  }

  /// Ends the ride's announcements: empties the queue, cuts the clip and
  /// releases the player.
  Future<void> stop() async {
    _ending = true;
    if (_finishPending) {
      await idle.timeout(navigationFinishGrace, onTimeout: () {});
    }
    _stopped = true;
    await clear();
    await idle;
    try {
      await player.dispose();
    } catch (error) {
      log('dispose failed: $error');
    }
  }

  Future<void> _drain() async {
    while (_waiting.isNotEmpty && !_stopped) {
      final entry = _waiting.removeAt(0);
      final maxWaitMs = entry.cue.kind == NavigationCueKind.turn
          ? navigationTurnMaxWaitMs
          : navigationCueMaxWaitMs;
      if (nowMs() - entry.atMs > maxWaitMs) {
        trace('dropped stale ${entry.cue.clips.join('+')}');
        continue;
      }
      await _speak(entry.cue);
    }
    _draining = null;
  }

  /// A finish sentence is waiting or being said.
  bool get _finishPending =>
      _speakingFinish || _waiting.any((entry) => _isFinish(entry.cue));
  bool _speakingFinish = false;

  static bool _isFinish(NavigationCue cue) => cue.clips.contains(finishClip);

  Future<void> _speak(NavigationCue cue) async {
    _speakingFinish = _isFinish(cue);
    try {
      await _speakClips(cue);
    } finally {
      _speakingFinish = false;
    }
  }

  Future<void> _speakClips(NavigationCue cue) async {
    final generation = _generation;
    for (final clip in cue.clips) {
      if (_stopped || generation != _generation) return;
      try {
        trace('playing $clip');
        await player.play(clip).timeout(navigationClipPlayMaxLength);
      } catch (error) {
        log('clip $clip failed: $error');
        return;
      }
    }
  }
}
