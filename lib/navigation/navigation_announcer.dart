import '../domain/navigation_cues.dart';

/// Plays one bundled clip. A platform seam: tests swap in a fake.
abstract interface class NavigationClipPlayer {
  /// Plays [clip] and completes when it has ended; throws when it cannot.
  Future<void> play(String clip);

  /// Cuts the clip being played.
  Future<void> stop();
}

/// A cue waiting longer than this is stale and dropped.
const int navigationCueMaxWaitMs = 10000;

/// Speaks [NavigationCue]s one after the other (#166): route cues first, then
/// distance, then time; a newer cue of the same kind replaces one still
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

  /// Completes when everything queued so far has been spoken or dropped.
  Future<void> get idle => _draining ?? Future<void>.value();

  void enqueue(NavigationCue cue) {
    if (_stopped) return;
    _waiting.removeWhere((entry) => entry.cue.kind == cue.kind);
    trace('queued ${cue.kind.name} ${cue.clips.join('+')}');
    _waiting.add((cue: cue, atMs: nowMs()));
    _waiting.sort((a, b) => a.cue.kind.index.compareTo(b.cue.kind.index));
    _draining ??= _drain();
  }

  /// Ends the ride's announcements: empties the queue and cuts the clip.
  Future<void> stop() async {
    _stopped = true;
    _waiting.clear();
    try {
      await player.stop();
    } catch (error) {
      log('stop failed: $error');
    }
  }

  Future<void> _drain() async {
    while (_waiting.isNotEmpty && !_stopped) {
      final entry = _waiting.removeAt(0);
      if (nowMs() - entry.atMs > navigationCueMaxWaitMs) {
        trace('dropped stale ${entry.cue.clips.join('+')}');
        continue;
      }
      await _speak(entry.cue);
    }
    _draining = null;
  }

  Future<void> _speak(NavigationCue cue) async {
    for (final clip in cue.clips) {
      if (_stopped) return;
      try {
        trace('playing $clip');
        await player.play(clip);
      } catch (error) {
        log('clip $clip failed: $error');
        return;
      }
    }
  }
}
