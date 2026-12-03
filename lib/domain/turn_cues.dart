import 'navigation_cues.dart';
import 'turn_hints.dart';

/// The distances of the advance hint, metres, nearest last.
const List<int> turnAdvanceMarksM = [100, 50, 30];

/// The "now" hint comes this many metres before the turn.
const double turnNowM = 10;

/// The advance hint looks this many seconds ahead at the rider's pace.
const double turnLookaheadS = 8;

/// A pace that reaches this far in [turnLookaheadS] says "in 100 m"; from
/// [turnMidFromM] on "in 50 m"; below that "in 30 m".
const double turnFarFromM = 75;
const double turnMidFromM = 40;

/// The second of two turns closer than this together gets only its "now" hint.
const double turnCloseM = 40;

/// A turn this far behind the rider counts as passed.
const double _passedM = 5;

const String turnClipPrefix = 'turn_';
const String _nowSuffix = 'now';

/// The id part of each kind, as in the clip names.
const Map<TurnKind, String> _kindIds = {
  TurnKind.slightLeft: 'slight_left',
  TurnKind.left: 'left',
  TurnKind.sharpLeft: 'sharp_left',
  TurnKind.slightRight: 'slight_right',
  TurnKind.right: 'right',
  TurnKind.sharpRight: 'sharp_right',
  TurnKind.uTurn: 'u_turn',
};

/// Every turn clip by id: seven kinds, each in three distances and "now".
final List<String> turnClipIds = List.unmodifiable([
  for (final kind in _kindIds.values) ...[
    for (final m in turnAdvanceMarksM) '$turnClipPrefix${kind}_$m',
    '$turnClipPrefix${kind}_$_nowSuffix',
  ],
]);

/// When the turns of the followed route are spoken (#193): "in 50 m, right"
/// and "now, right", each once, never late. Distances are metres done in the
/// direction of travel, as @NavigationCuePlanner counts them.
class TurnCuePlanner {
  TurnCuePlanner(List<Turn> turns) {
    setTurns(turns);
  }

  List<Turn> _turns = const [];
  List<bool> _advanceDone = const [];
  List<bool> _nowDone = const [];
  double? _previousM;

  /// Starts over with [turns] (another direction, another route).
  void setTurns(List<Turn> turns) {
    _turns = List.unmodifiable(turns);
    _advanceDone = List.filled(turns.length, false);
    _nowDone = List.filled(turns.length, false);
    _previousM = null;
  }

  /// A fix that cannot be used (off the route, poor, old): what was crossed
  /// meanwhile is not announced late.
  void skip() => _previousM = null;

  /// The cues due at [doneM], the metres done so far. [speedMps] is the
  /// rider's pace. An unusable fix (off the route, poor, old) says nothing;
  /// after a [jumped] fix (gap, rejoin, pause, too fast) no advance hint is
  /// spoken late, but a turn within [turnNowM] still gets its "now".
  List<NavigationCue> update({
    required double doneM,
    required double speedMps,
    required bool usable,
    bool jumped = false,
  }) {
    final previousM = _previousM;
    _previousM = doneM;
    if (!usable) return const [];
    final cues = <NavigationCue>[];
    final advanceM = _advanceMarkFor(speedMps);
    for (var i = 0; i < _turns.length; i++) {
      final turn = _turns[i];
      final ahead = turn.alongM - doneM;
      if (ahead < -_passedM) {
        _advanceDone[i] = _nowDone[i] = true;
        continue;
      }
      if (!_advanceDone[i] && !_closeToPrevious(i)) {
        final before = previousM == null ? null : turn.alongM - previousM;
        if (!jumped &&
            before != null &&
            before > advanceM &&
            ahead <= advanceM &&
            ahead > turnNowM) {
          _advanceDone[i] = true;
          cues.add(_cue(turn, '$advanceM'));
        }
      }
      if (!_nowDone[i] && ahead <= turnNowM) {
        _advanceDone[i] = _nowDone[i] = true;
        cues.add(_cue(turn, _nowSuffix));
      }
    }
    return cues;
  }

  bool _closeToPrevious(int i) =>
      i > 0 && _turns[i].alongM - _turns[i - 1].alongM < turnCloseM;

  int _advanceMarkFor(double speedMps) {
    final reachM = speedMps * turnLookaheadS;
    if (reachM >= turnFarFromM) return turnAdvanceMarksM[0];
    if (reachM >= turnMidFromM) return turnAdvanceMarksM[1];
    return turnAdvanceMarksM[2];
  }

  NavigationCue _cue(Turn turn, String suffix) => NavigationCue(
    NavigationCueKind.turn,
    ['$turnClipPrefix${_kindIds[turn.kind]}_$suffix'],
  );
}
