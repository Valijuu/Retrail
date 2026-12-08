import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/lift_classifier.dart';

// EXACT tests for lib/domain/lift_classifier.sdd (#196). All tracks are
// synthetic; real traces never enter the repository.

/// Builds a synthetic track: each call appends samples [every] seconds apart.
class _Track {
  final samples = <LiftSample>[];
  int _t = 0;
  double _alt = 1000;

  int get length => samples.length;

  /// Appends samples for [seconds], each [rise] metres above the last, at
  /// [kmh]; [noAltitude] / [noSpeed] leave that value out.
  void ride({
    required int seconds,
    int every = 5,
    double rise = 0,
    double kmh = 0,
    bool noAltitude = false,
    bool noSpeed = false,
  }) {
    for (var i = 0; i < seconds ~/ every; i++) {
      _t += every * 1000;
      _alt += rise;
      samples.add((
        timeMs: _t,
        altitude: noAltitude ? null : _alt,
        speedMs: noSpeed ? null : kmh / 3.6,
      ));
    }
  }

  /// One sample [secondsLater] after the last, with the given values.
  void sample(int secondsLater, {double altOffset = 0, double? speedMs}) {
    _t += secondsLater * 1000;
    samples.add((timeMs: _t, altitude: _alt + altOffset, speedMs: speedMs));
  }

  /// No sample for [seconds].
  void silence(int seconds) => _t += seconds * 1000;
}

List<bool> _classify(List<LiftSample> samples) {
  final classifier = LiftClassifier();
  samples.forEach(classifier.add);
  return classifier.flags;
}

/// A chair lift: rising `3` m every `5` s at `12` km/h.
void _chair(_Track t, {int seconds = 240}) =>
    t.ride(seconds: seconds, rise: 3, kmh: 12);

/// A run downhill at `35` km/h.
void _downhill(_Track t, {int seconds = 120}) =>
    t.ride(seconds: seconds, rise: -6, kmh: 35);

/// The flags of samples [from] (inclusive) to [to] (exclusive).
List<bool> _range(List<bool> flags, int from, [int? to]) =>
    flags.sublist(from, to);

void main() {
  group('LiftClassifier', () {
    group('nothing to classify', () {
      test('no samples give no flags', () {
        expect(LiftClassifier().flags, isEmpty);
      });

      test('one sample is not a lift point', () {
        final t = _Track()..ride(seconds: 5, rise: 3, kmh: 12);
        expect(_classify(t.samples), [false]);
      });

      test('flags has exactly one entry per sample given', () {
        final t = _Track();
        _chair(t, seconds: 120);
        final classifier = LiftClassifier();
        for (var i = 0; i < t.length; i++) {
          classifier.add(t.samples[i]);
          expect(classifier.flags, hasLength(i + 1));
        }
      });
    });

    group('what is not a lift', () {
      test(
        'a standing queue for 3 minutes with altitude noise of ±2 m has no lift point',
        () {
          final t = _Track();
          for (var i = 0; i < 36; i++) {
            t.sample(5, altOffset: i.isEven ? 2 : -2, speedMs: 0);
          }
          expect(_classify(t.samples), everyElement(isFalse));
        },
      );

      test(
        'climbing on skins, 40 m in 10 minutes at 2 km/h, has no lift point',
        () {
          final t = _Track()..ride(seconds: 600, rise: 40 / 120, kmh: 2);
          expect(_classify(t.samples), everyElement(isFalse));
        },
      );

      test(
        'a 20 s uphill of 8 m at 10 km/h inside a downhill has no lift point',
        () {
          final t = _Track();
          _downhill(t, seconds: 60);
          t.ride(seconds: 20, rise: 2, kmh: 10);
          _downhill(t, seconds: 60);
          expect(_classify(t.samples), everyElement(isFalse));
        },
      );

      test(
        'pushing uphill for 30 s at 6 km/h at the start of a run is not a lift',
        () {
          final t = _Track()..ride(seconds: 30, rise: 1, kmh: 6);
          _downhill(t);
          expect(_classify(t.samples), everyElement(isFalse));
        },
      );

      test('riding a gondola down is not a lift', () {
        final t = _Track()..ride(seconds: 240, rise: -3, kmh: 12);
        expect(_classify(t.samples), everyElement(isFalse));
      });

      test('samples without altitude never start a lift', () {
        final t = _Track()
          ..ride(seconds: 240, rise: 3, kmh: 12, noAltitude: true);
        expect(_classify(t.samples), everyElement(isFalse));
      });

      test('samples without speed never start a lift', () {
        final t = _Track()..ride(seconds: 240, rise: 3, noSpeed: true);
        expect(_classify(t.samples), everyElement(isFalse));
      });

      test(
        'one altitude sample 40 m too high does not start a lift (median of 5)',
        () {
          final t = _Track()..ride(seconds: 60, kmh: 12);
          t.sample(5, altOffset: 40, speedMs: 12 / 3.6);
          t.ride(seconds: 90, kmh: 12);
          expect(_classify(t.samples), everyElement(isFalse));
        },
      );
    });

    group('thresholds', () {
      test('a window that rose 24 m net is not a lift, 25 m is', () {
        final rose24 = _Track()..ride(seconds: 120, rise: 2, kmh: 12);
        final rose25 = _Track()..ride(seconds: 120, rise: 25.001 / 12, kmh: 12);
        expect(_classify(rose24.samples), everyElement(isFalse));
        expect(_classify(rose25.samples), contains(isTrue));
      });

      test('a median speed of exactly 3 km/h is a lift, 2.9 km/h is not', () {
        final at3 = _Track()..ride(seconds: 120, rise: 3, kmh: 3);
        final at29 = _Track()..ride(seconds: 120, rise: 3, kmh: 2.9);
        expect(_classify(at3.samples), contains(isTrue));
        expect(_classify(at29.samples), everyElement(isFalse));
      });

      test('a median speed of exactly 45 km/h is a lift, 45.1 km/h is not', () {
        final at45 = _Track()..ride(seconds: 120, rise: 3, kmh: 45);
        final at451 = _Track()..ride(seconds: 120, rise: 3, kmh: 45.1);
        expect(_classify(at45.samples), contains(isTrue));
        expect(_classify(at451.samples), everyElement(isFalse));
      });

      test(
        'speeds are in m/s: 3.33 m/s (12 km/h) is a lift, 13 m/s (46.8 km/h) is not',
        () {
          final slow = _Track();
          final fast = _Track();
          for (var i = 0; i < 24; i++) {
            slow.sample(5, altOffset: 3.0 * i, speedMs: 3.33);
            fast.sample(5, altOffset: 3.0 * i, speedMs: 13);
          }
          expect(_classify(slow.samples), contains(isTrue));
          expect(_classify(fast.samples), everyElement(isFalse));
        },
      );

      test(
        'a spread (90th minus 10th percentile) of exactly 5 km/h is a lift, 5.1 km/h is not',
        () {
          _Track alternating(double high) {
            final t = _Track();
            for (var i = 0; i < 24; i++) {
              t.sample(
                5,
                altOffset: 3.0 * i,
                speedMs: (i.isEven ? 10 : high) / 3.6,
              );
            }
            return t;
          }

          expect(_classify(alternating(15).samples), contains(isTrue));
          expect(_classify(alternating(15.1).samples), everyElement(isFalse));
        },
      );

      test(
        'one speed sample of 18 km/h inside a 12 km/h climb does not stop it being a lift',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          t.ride(seconds: 5, rise: 3, kmh: 18);
          _chair(t, seconds: 120);
          expect(_classify(t.samples), everyElement(isTrue));
        },
      );

      test('a sample exactly 60 s before the newest is inside the window', () {
        final t = _Track();
        for (var i = 0; i < 4; i++) {
          t.sample(i == 0 ? 0 : 20, altOffset: 15.0 * i, speedMs: 12 / 3.6);
        }
        expect(_classify(t.samples).last, isTrue);
      });

      test('a window spanning less than 55 s does not qualify', () {
        final t = _Track()..ride(seconds: 50, rise: 5, kmh: 12);
        expect(_classify(t.samples), everyElement(isFalse));
      });

      test('a window with only 3 good samples does not qualify', () {
        final t = _Track()..ride(seconds: 90, every: 30, rise: 30, kmh: 12);
        expect(_classify(t.samples), everyElement(isFalse));
      });
    });

    group('a chair lift', () {
      // A minute in the queue, four minutes up, two minutes down.
      late _Track t;
      late int liftStart;
      late int liftEnd;
      setUp(() {
        t = _Track()..ride(seconds: 60);
        liftStart = t.length;
        _chair(t);
        liftEnd = t.length;
        _downhill(t);
      });

      test(
        'rising 3 m per 5 s at 12 km/h for 4 minutes marks the climb as lift',
        () {
          expect(
            _range(_classify(t.samples), liftStart, liftEnd),
            everyElement(isTrue),
          );
        },
      );

      test('the downhill at 35 km/h after the lift is not lift', () {
        // The end shows up to 15 s late (3 samples), see the spec.
        expect(
          _range(_classify(t.samples), liftEnd + 3),
          everyElement(isFalse),
        );
      });

      test(
        'once the lift is confirmed the samples back to the window start are marked too',
        () {
          final classifier = LiftClassifier();
          for (var i = 0; i < liftStart + 6; i++) {
            classifier.add(t.samples[i]);
          }
          expect(classifier.flags[liftStart], isFalse);
          for (var i = liftStart + 6; i < liftEnd; i++) {
            classifier.add(t.samples[i]);
          }
          expect(classifier.flags[liftStart], isTrue);
        },
      );

      test('the queue before the lift stays unmarked', () {
        expect(
          _range(_classify(t.samples), 0, liftStart),
          everyElement(isFalse),
        );
      });

      test(
        'sampled at irregular intervals of 1 to 10 s it is still a lift',
        () {
          const gaps = [1, 3, 7, 10, 2, 5, 9, 4, 6, 8];
          final irregular = _Track();
          var seconds = 0;
          for (var i = 0; seconds < 240; i++) {
            final gap = gaps[i % gaps.length];
            seconds += gap;
            irregular.sample(gap, altOffset: 0.6 * seconds, speedMs: 12 / 3.6);
          }
          expect(_classify(irregular.samples), everyElement(isTrue));
        },
      );

      test('a funicular rising 40 m per minute at 36 km/h is a lift', () {
        final funicular = _Track()..ride(seconds: 180, rise: 40 / 12, kmh: 36);
        expect(_classify(funicular.samples), everyElement(isTrue));
      });

      test('a 15 minute gondola stays lift from start to end', () {
        final gondola = _Track()..ride(seconds: 900, rise: 2.5, kmh: 20);
        expect(_classify(gondola.samples), everyElement(isTrue));
      });
    });

    group('continuing a lift', () {
      test('a flatter part rising 10 m per minute keeps a confirmed lift', () {
        final t = _Track();
        _chair(t, seconds: 120);
        t.ride(seconds: 120, rise: 10 / 12, kmh: 12);
        _chair(t, seconds: 60);
        expect(_classify(t.samples), everyElement(isTrue));
      });

      test(
        'one altitude sample 40 m too low inside a lift does not end it',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          t.sample(5, altOffset: -40, speedMs: 12 / 3.6);
          _chair(t, seconds: 120);
          expect(_classify(t.samples), everyElement(isTrue));
        },
      );

      test('the lift ends when the window no longer rises', () {
        final t = _Track();
        _chair(t, seconds: 120);
        final flatStart = t.length;
        t.ride(seconds: 180, kmh: 12);
        // A full window after the climb stopped, nothing rises any more.
        expect(
          _range(_classify(t.samples), flatStart + 13),
          everyElement(isFalse),
        );
      });

      test('standing at the top for 2 minutes after a lift is not lift', () {
        final t = _Track();
        _chair(t, seconds: 120);
        final top = t.length;
        t.ride(seconds: 120);
        expect(_range(_classify(t.samples), top + 3), everyElement(isFalse));
      });

      test('a flag that is true never turns false', () {
        final t = _Track();
        _chair(t, seconds: 120);
        _downhill(t);
        _chair(t, seconds: 120);
        final classifier = LiftClassifier();
        var before = <bool>[];
        for (final sample in t.samples) {
          classifier.add(sample);
          for (var i = 0; i < before.length; i++) {
            if (before[i]) expect(classifier.flags[i], isTrue);
          }
          before = [...classifier.flags];
        }
      });
    });

    group('gaps inside a lift', () {
      test(
        'a gap of 20 s without altitude inside a confirmed lift stays lift',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          t.ride(seconds: 20, rise: 3, kmh: 12, noAltitude: true);
          _chair(t, seconds: 60);
          expect(_classify(t.samples), everyElement(isTrue));
        },
      );

      test(
        'a gap of 20 s without speed inside a confirmed lift stays lift',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          t.ride(seconds: 20, rise: 3, noSpeed: true);
          _chair(t, seconds: 60);
          expect(_classify(t.samples), everyElement(isTrue));
        },
      );

      test('no sample for 25 s inside a confirmed lift keeps the lift', () {
        final t = _Track();
        _chair(t, seconds: 120);
        t.silence(20);
        _chair(t, seconds: 60);
        expect(_classify(t.samples), everyElement(isTrue));
      });

      test('a gap of exactly 30 s stays lift', () {
        final t = _Track();
        _chair(t, seconds: 120);
        t.ride(seconds: 25, rise: 3, kmh: 12, noAltitude: true);
        _chair(t, seconds: 60);
        expect(_classify(t.samples), everyElement(isTrue));
      });

      test(
        'in a 45 s gap the samples of the first 30 s stay lift, the later ones are not',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          final gapStart = t.length;
          t.ride(seconds: 45, rise: 3, kmh: 12, noAltitude: true);
          final gapEnd = t.length;
          // The lift goes on after the gap; it must not mark the gap again.
          _chair(t, seconds: 120);
          final flags = _classify(t.samples);
          expect(_range(flags, gapStart, gapStart + 6), everyElement(isTrue));
          expect(_range(flags, gapStart + 6, gapEnd), everyElement(isFalse));
        },
      );

      test(
        'after a 40 s gap the lift is marked again from the restart once a new window qualifies',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          t.silence(35);
          final restart = t.length;
          _chair(t, seconds: 120);
          final flags = _classify(t.samples);
          expect(_range(flags, restart), everyElement(isTrue));
        },
      );
    });

    group('two lifts', () {
      test(
        'two lifts with a 40 s walk at the top give two marked stretches and the walk is not lift',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          final walk = t.length;
          t.ride(seconds: 40, kmh: 4);
          final second = t.length;
          _chair(t, seconds: 120);
          final flags = _classify(t.samples);
          expect(_range(flags, 0, walk), everyElement(isTrue));
          expect(_range(flags, walk + 3, second), everyElement(isFalse));
          expect(_range(flags, second), everyElement(isTrue));
        },
      );

      test(
        'a sample marked not lift when a lift ended is marked again when a confirmed window covers it',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          final flatStart = t.length;
          t.ride(seconds: 90, kmh: 12);
          final flatEnd = t.length;
          t.ride(seconds: 120, rise: 5, kmh: 12);
          final classifier = LiftClassifier();
          final everFalse = <int>{};
          for (final sample in t.samples) {
            classifier.add(sample);
            for (var i = flatStart; i < classifier.flags.length; i++) {
              if (i < flatEnd && !classifier.flags[i]) everFalse.add(i);
            }
          }
          final remarked = everFalse.where((i) => classifier.flags[i]);
          expect(remarked, isNotEmpty);
        },
      );
    });

    group('time order and determinism', () {
      test(
        'a sample with the same time as the previous takes its flag and does not enter the window',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          // Three of them: one outlier alone would pass the robust spread.
          for (var i = 0; i < 3; i++) {
            t.sample(0, altOffset: -500, speedMs: 0);
          }
          _chair(t, seconds: 60);
          expect(_classify(t.samples), everyElement(isTrue));
        },
      );

      test(
        'a sample earlier than the previous takes its flag and does not enter the window',
        () {
          final t = _Track();
          _chair(t, seconds: 120);
          final last = t.samples.last;
          for (var i = 0; i < 3; i++) {
            t.samples.add((
              timeMs: last.timeMs - 30000,
              altitude: -500,
              speedMs: 0,
            ));
          }
          _chair(t, seconds: 60);
          expect(_classify(t.samples), everyElement(isTrue));
        },
      );

      test('two classifiers fed the same samples give the same flags', () {
        final t = _Track()..ride(seconds: 60);
        _chair(t);
        _downhill(t);
        expect(_classify(t.samples), _classify(t.samples));
      });
    });
  });
}
