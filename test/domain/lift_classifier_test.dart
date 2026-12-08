import 'package:flutter_test/flutter_test.dart';

// EXACT test list for lib/domain/lift_classifier.sdd (#196). The API under
// test: LiftClassifier.add(LiftSample) and LiftClassifier.flags, one flag per
// sample given so far, true when that sample is on a lift.
void main() {
  const todo = 'EXACT test list — not yet implemented';

  group('LiftClassifier', () {
    group('nothing to classify', () {
      test('no samples give no flags', () {}, skip: todo);
      test('one sample is not a lift point', () {}, skip: todo);
      test('flags has exactly one entry per sample given', () {}, skip: todo);
    });
    group('what is not a lift', () {
      test(
        'a standing queue for 3 minutes with altitude noise of ±2 m has no lift point',
        () {},
        skip: todo,
      );
      test(
        'climbing on skins, 40 m in 10 minutes at 2 km/h, has no lift point',
        () {},
        skip: todo,
      );
      test(
        'a 20 s uphill of 8 m at 10 km/h inside a downhill has no lift point',
        () {},
        skip: todo,
      );
      test(
        'pushing uphill for 30 s at 6 km/h at the start of a run is not a lift',
        () {},
        skip: todo,
      );
      test('riding a gondola down is not a lift', () {}, skip: todo);
      test('samples without altitude never start a lift', () {}, skip: todo);
      test('samples without speed never start a lift', () {}, skip: todo);
      test(
        'one altitude sample 40 m too high does not start a lift (median of 5)',
        () {},
        skip: todo,
      );
    });
    group('thresholds', () {
      test(
        'a window that rose 24 m net is not a lift, 25 m is',
        () {},
        skip: todo,
      );
      test(
        'a median speed of exactly 3 km/h is a lift, 2.9 km/h is not',
        () {},
        skip: todo,
      );
      test(
        'a median speed of exactly 45 km/h is a lift, 45.1 km/h is not',
        () {},
        skip: todo,
      );
      test(
        'speeds are in m/s: 3.33 m/s (12 km/h) is a lift, 13 m/s (46.8 km/h) is not',
        () {},
        skip: todo,
      );
      test(
        'a spread (90th minus 10th percentile) of exactly 5 km/h is a lift, 5.1 km/h is not',
        () {},
        skip: todo,
      );
      test(
        'one speed sample of 18 km/h inside a 12 km/h climb does not stop it being a lift',
        () {},
        skip: todo,
      );
      test(
        'a sample exactly 60 s before the newest is inside the window',
        () {},
        skip: todo,
      );
      test(
        'a window spanning less than 55 s does not qualify',
        () {},
        skip: todo,
      );
      test(
        'a window with only 3 good samples does not qualify',
        () {},
        skip: todo,
      );
    });
    group('a chair lift', () {
      test(
        'rising 3 m per 5 s at 12 km/h for 4 minutes marks the climb as lift',
        () {},
        skip: todo,
      );
      test(
        'the downhill at 35 km/h after the lift is not lift',
        () {},
        skip: todo,
      );
      test(
        'once the lift is confirmed the samples back to the window start are marked too',
        () {},
        skip: todo,
      );
      test('the queue before the lift stays unmarked', () {}, skip: todo);
      test(
        'sampled at irregular intervals of 1 to 10 s it is still a lift',
        () {},
        skip: todo,
      );
      test(
        'a funicular rising 40 m per minute at 36 km/h is a lift',
        () {},
        skip: todo,
      );
      test(
        'a 15 minute gondola stays lift from start to end',
        () {},
        skip: todo,
      );
    });
    group('continuing a lift', () {
      test(
        'a flatter part rising 10 m per minute keeps a confirmed lift',
        () {},
        skip: todo,
      );
      test(
        'one altitude sample 40 m too low inside a lift does not end it',
        () {},
        skip: todo,
      );
      test('the lift ends when the window no longer rises', () {}, skip: todo);
      test(
        'standing at the top for 2 minutes after a lift is not lift',
        () {},
        skip: todo,
      );
      test('a flag that is true never turns false', () {}, skip: todo);
    });
    group('gaps inside a lift', () {
      test(
        'a gap of 20 s without altitude inside a confirmed lift stays lift',
        () {},
        skip: todo,
      );
      test(
        'a gap of 20 s without speed inside a confirmed lift stays lift',
        () {},
        skip: todo,
      );
      test(
        'no sample for 25 s inside a confirmed lift keeps the lift',
        () {},
        skip: todo,
      );
      test('a gap of exactly 30 s stays lift', () {}, skip: todo);
      test(
        'in a 45 s gap the samples of the first 30 s stay lift, the later ones are not',
        () {},
        skip: todo,
      );
      test(
        'after a 40 s gap the lift is marked again from the restart once a new window qualifies',
        () {},
        skip: todo,
      );
    });
    group('two lifts', () {
      test(
        'two lifts with a 40 s walk at the top give two marked stretches and the walk is not lift',
        () {},
        skip: todo,
      );
      test(
        'a sample marked not lift when a lift ended is marked again when a confirmed window covers it',
        () {},
        skip: todo,
      );
    });
    group('time order and determinism', () {
      test(
        'a sample with the same time as the previous takes its flag and does not enter the window',
        () {},
        skip: todo,
      );
      test(
        'a sample earlier than the previous takes its flag and does not enter the window',
        () {},
        skip: todo,
      );
      test(
        'two classifiers fed the same samples give the same flags',
        () {},
        skip: todo,
      );
    });
  });
}
