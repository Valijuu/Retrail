import 'navigation_cues.dart';
import 'turn_hints.dart';

/// The distances of the advance hint, metres, nearest last.
const List<int> turnAdvanceMarksM = [100, 50, 30];

/// The "now" hint comes this many seconds before the turn at the rider's
/// pace, kept between [turnNowMinM] and [turnNowMaxM] metres: the sentence
/// takes a second to say, so a car needs more room than a walker.
const double turnNowLookaheadS = 2.5;
const double turnNowMinM = 10;
const double turnNowMaxM = 20;

/// The advance hint looks this many seconds ahead at the rider's pace.
const double turnLookaheadS = 8;

/// A pace that reaches this far in [turnLookaheadS] says "in 100 m"; from
/// [turnMidFromM] on "in 50 m"; below that "in 30 m".
const double turnFarFromM = 75;
const double turnMidFromM = 40;

/// The second of two turns closer than this together gets only its "now" hint.
const double turnCloseM = 40;

const String turnClipPrefix = 'turn_';
const String _nowSuffix = 'now';

/// The end of every "now" clip id.
const String turnNowClipSuffix = '_$_nowSuffix';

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

  /// Starts over with [turns] (another direction, another route). With
  /// [keepPosition] the last fix still counts: the turns of the same
  /// direction arrived late, the rider did not move elsewhere.
  void setTurns(List<Turn> turns, {bool keepPosition = false}) {
    _turns = List.unmodifiable(turns);
    _advanceDone = List.filled(turns.length, false);
    _nowDone = List.filled(turns.length, false);
    if (!keepPosition) _previousM = null;
  }

  /// A fix that cannot be used (off the route, poor, old): what was crossed
  /// meanwhile is not announced late.
  void skip() => _previousM = null;

  /// The cues due at [doneM], the metres done so far. [speedMps] is the
  /// rider's pace. An unusable fix (off the route, poor, old) says nothing;
  /// after a [jumped] fix (gap, rejoin, pause, too fast) no advance hint is
  /// spoken late, but a turn within its "now" distance still gets its "now".
  List<NavigationCue> update({
    required double doneM,
    required double speedMps,
    required bool usable,
    bool jumped = false,
  }) {
    final previousM = _previousM;
    // An unusable fix leaves no position: what was crossed meanwhile is not
    // announced late.
    _previousM = usable ? doneM : null;
    if (!usable) return const [];
    final cues = <NavigationCue>[];
    final advanceM = _advanceMarkFor(speedMps);
    final nowM = _nowMarkFor(speedMps);
    for (var i = 0; i < _turns.length; i++) {
      final turn = _turns[i];
      final ahead = turn.alongM - doneM;
      if (ahead <= 0) {
        _advanceDone[i] = _nowDone[i] = true;
        continue;
      }
      if (!_advanceDone[i] && !_closeToPrevious(i)) {
        final before = previousM == null ? null : turn.alongM - previousM;
        // The mark crossed now, if the pace allows it: a pace that rises past
        // a threshold between two fixes still gets the nearer mark.
        final crossed = before == null || jumped
            ? null
            : turnAdvanceMarksM
                  .where(
                    (m) =>
                        m <= advanceM &&
                        before > m &&
                        ahead <= m &&
                        ahead > nowM,
                  )
                  .firstOrNull;
        if (crossed != null) {
          _advanceDone[i] = true;
          cues.add(_cue(turn, '$crossed'));
        }
      }
      if (!_nowDone[i] && ahead <= nowM && ahead > 0) {
        _advanceDone[i] = _nowDone[i] = true;
        cues.add(_cue(turn, _nowSuffix));
      }
    }
    return cues;
  }

  bool _closeToPrevious(int i) =>
      i > 0 && _turns[i].alongM - _turns[i - 1].alongM < turnCloseM;

  double _nowMarkFor(double speedMps) =>
      (speedMps * turnNowLookaheadS).clamp(turnNowMinM, turnNowMaxM);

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
