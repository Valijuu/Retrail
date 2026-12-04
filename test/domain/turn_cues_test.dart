import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/navigation_cues.dart';
import 'package:retrail/domain/turn_cues.dart';
import 'package:retrail/domain/turn_hints.dart';

Turn _turn(double alongM, [TurnKind kind = TurnKind.right]) =>
    Turn(alongM: alongM, kind: kind, angleDeg: 90);

List<String> _clips(List<NavigationCue> cues) => [
  for (final c in cues) ...c.clips,
];

void main() {
  group('the clip ids', () {
    test('28: seven kinds, three distances and now', () {
      expect(turnClipIds, hasLength(28));
      expect(turnClipIds.toSet(), hasLength(28));
      expect(turnClipIds, contains('turn_slight_left_100'));
      expect(turnClipIds, contains('turn_sharp_right_30'));
      expect(turnClipIds, contains('turn_u_turn_now'));
    });
  });

  group('the advance hint', () {
    test('at 5 m/s: "in 50 m" when the rider passes 50 m before the turn', () {
      final planner = TurnCuePlanner([_turn(500)]);

      expect(planner.update(doneM: 440, speedMps: 5, usable: true), isEmpty);
      final cues = planner.update(doneM: 452, speedMps: 5, usable: true);

      expect(_clips(cues), ['turn_right_50']);
      expect(cues.single.kind, NavigationCueKind.turn);
    });

    test('the pace picks the distance: 1.4 m/s 30, 5 m/s 50, 10 m/s 100', () {
      for (final (speed, expected) in [
        (1.4, '30'),
        (3.0, '30'),
        (5.0, '50'),
        (9.0, '50'),
        (10.0, '100'),
        (12.0, '100'),
      ]) {
        final planner = TurnCuePlanner([_turn(500)]);
        planner.update(doneM: 380, speedMps: speed, usable: true);
        final clips = <String>[];
        for (var d = 381.0; d < 500; d += 1) {
          clips.addAll(
            _clips(planner.update(doneM: d, speedMps: speed, usable: true)),
          );
        }

        expect(clips.first, 'turn_right_$expected', reason: 'speed $speed m/s');
      }
    });

    test('is spoken once', () {
      final planner = TurnCuePlanner([_turn(500)]);
      final spoken = <String>[];
      for (var d = 380.0; d < 495; d += 2) {
        spoken.addAll(
          _clips(planner.update(doneM: d, speedMps: 5, usable: true)),
        );
      }

      expect(spoken.where((c) => c.endsWith('_50')), hasLength(1));
    });

    test('is not spoken when the first fix is already closer than its '
        'distance', () {
      final planner = TurnCuePlanner([_turn(500)]);

      final cues = planner.update(doneM: 480, speedMps: 5, usable: true);

      expect(cues, isEmpty);
    });
  });

  group('the now hint', () {
    test('comes about 17 m before the turn at 5 m/s', () {
      final planner = TurnCuePlanner([_turn(500, TurnKind.slightLeft)]);
      planner.update(doneM: 470, speedMps: 5, usable: true);

      expect(planner.update(doneM: 480, speedMps: 5, usable: true), isEmpty);
      final cues = planner.update(doneM: 484, speedMps: 5, usable: true);

      expect(_clips(cues), ['turn_slight_left_now']);
    });

    test('is spoken once', () {
      final planner = TurnCuePlanner([_turn(500)]);
      planner.update(doneM: 470, speedMps: 5, usable: true);
      planner.update(doneM: 491, speedMps: 5, usable: true);

      expect(planner.update(doneM: 495, speedMps: 5, usable: true), isEmpty);
    });

    test('a U-turn has its own sentences', () {
      final planner = TurnCuePlanner([_turn(500, TurnKind.uTurn)]);
      planner.update(doneM: 470, speedMps: 5, usable: true);

      expect(_clips(planner.update(doneM: 492, speedMps: 5, usable: true)), [
        'turn_u_turn_now',
      ]);
    });
  });

  group('silence', () {
    test('a jump over the advance point: no late advance, now still comes', () {
      final planner = TurnCuePlanner([_turn(500)]);
      planner.update(doneM: 380, speedMps: 5, usable: true);

      final jumped = planner.update(
        doneM: 470,
        speedMps: 5,
        usable: true,
        jumped: true,
      );
      final next = planner.update(doneM: 472, speedMps: 5, usable: true);
      final close = planner.update(doneM: 491, speedMps: 5, usable: true);

      expect(jumped, isEmpty);
      expect(next, isEmpty);
      expect(_clips(close), ['turn_right_now']);
    });

    test('a jump that lands within 10 m still gets the now hint', () {
      final planner = TurnCuePlanner([_turn(500)]);
      planner.update(doneM: 380, speedMps: 5, usable: true);

      final cues = planner.update(
        doneM: 493,
        speedMps: 5,
        usable: true,
        jumped: true,
      );

      expect(_clips(cues), ['turn_right_now']);
    });

    test('off the route, nothing is spoken and a skipped advance does not '
        'come back', () {
      final planner = TurnCuePlanner([_turn(500)]);
      planner.update(doneM: 380, speedMps: 5, usable: true);

      expect(planner.update(doneM: 455, speedMps: 5, usable: false), isEmpty);
      expect(planner.update(doneM: 460, speedMps: 5, usable: true), isEmpty);
    });

    test('a turn the rider already passed is never spoken', () {
      final planner = TurnCuePlanner([_turn(500)]);
      planner.update(doneM: 380, speedMps: 5, usable: true);

      final cues = planner.update(doneM: 650, speedMps: 5, usable: true);

      expect(cues, isEmpty);
      expect(planner.update(doneM: 660, speedMps: 5, usable: true), isEmpty);
    });
  });

  group('turns close together', () {
    test('the second of two turns less than 40 m apart gets only now', () {
      final planner = TurnCuePlanner([_turn(500), _turn(530, TurnKind.left)]);
      final spoken = <String>[];
      for (var d = 380.0; d < 535; d += 1) {
        spoken.addAll(
          _clips(planner.update(doneM: d, speedMps: 5, usable: true)),
        );
      }

      expect(spoken, ['turn_right_50', 'turn_right_now', 'turn_left_now']);
    });

    test('two turns 60 m apart both get both hints', () {
      final planner = TurnCuePlanner([_turn(500), _turn(560, TurnKind.left)]);
      final spoken = <String>[];
      for (var d = 380.0; d < 565; d += 1) {
        spoken.addAll(
          _clips(planner.update(doneM: d, speedMps: 5, usable: true)),
        );
      }

      expect(spoken, [
        'turn_right_50',
        'turn_right_now',
        'turn_left_50',
        'turn_left_now',
      ]);
    });
  });

  group('new turns', () {
    test('setTurns starts over: the turns of the other direction', () {
      final planner = TurnCuePlanner([_turn(500)]);
      planner.update(doneM: 480, speedMps: 5, usable: true);

      planner.setTurns([_turn(300, TurnKind.left)]);
      planner.update(doneM: 240, speedMps: 5, usable: true);
      final cues = planner.update(doneM: 252, speedMps: 5, usable: true);

      expect(_clips(cues), ['turn_left_50']);
    });

    test('no turns: always silent', () {
      final planner = TurnCuePlanner(const []);

      expect(planner.update(doneM: 100, speedMps: 5, usable: true), isEmpty);
    });
  });

  group('review findings', () {
    test('a pace that rises past a threshold still gets the nearer mark', () {
      final planner = TurnCuePlanner([_turn(500)]);
      planner.update(doneM: 440, speedMps: 4.9, usable: true); // mark 30
      planner.update(doneM: 455, speedMps: 4.9, usable: true); // passed 50

      final cues = planner.update(doneM: 472, speedMps: 5.1, usable: true);

      expect(_clips(cues), ['turn_right_30']);
    });

    test('no "now" for a turn the rider has passed', () {
      final planner = TurnCuePlanner([_turn(500)]);
      planner.update(doneM: 380, speedMps: 5, usable: true);

      final cues = planner.update(
        doneM: 503,
        speedMps: 5,
        usable: true,
        jumped: true,
      );

      expect(cues, isEmpty);
    });

    test('turns arriving late keep the last fix: the advance still comes', () {
      final planner = TurnCuePlanner(const []);
      planner.update(doneM: 440, speedMps: 5, usable: true);

      planner.setTurns([_turn(500)], keepPosition: true);
      final cues = planner.update(doneM: 452, speedMps: 5, usable: true);

      expect(_clips(cues), ['turn_right_50']);
    });
  });

  test('an unusable update forgets the position: no late advance', () {
    final planner = TurnCuePlanner([_turn(500)]);
    planner.update(doneM: 440, speedMps: 5, usable: true);
    planner.update(doneM: 452, speedMps: 5, usable: false);

    expect(planner.update(doneM: 460, speedMps: 5, usable: true), isEmpty);
  });

  group('the now distance follows the pace', () {
    List<String> spokenAt(double speed, List<double> positions) {
      final planner = TurnCuePlanner([_turn(500)]);
      final spoken = <String>[];
      for (final d in positions) {
        for (final clip in _clips(
          planner.update(doneM: d, speedMps: speed, usable: true),
        )) {
          spoken.add('$clip@${(500 - d).round()}');
        }
      }
      return spoken;
    }

    test('walking: 15 m before the turn', () {
      final spoken = spokenAt(1.4, [for (var d = 460.0; d < 500; d += 1) d]);

      expect(spoken.last, 'turn_right_now@15');
    });

    test('at 5 m/s: 17.5 m, so 17 m before the turn', () {
      final spoken = spokenAt(5, [for (var d = 440.0; d < 500; d += 1) d]);

      expect(spoken.last, 'turn_right_now@17');
    });

    test('in a car at 14 m/s: 28 m before the turn', () {
      final spoken = spokenAt(14, [for (var d = 380.0; d < 500; d += 1) d]);

      expect(spoken.last, 'turn_right_now@28');
    });
  });
}
