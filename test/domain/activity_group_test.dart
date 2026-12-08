import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/activity_group.dart';
import 'package:retrail/domain/activity_type.dart';

ActivitySelection t(ActivityType type) => ActivitySelection.type(type);
const wheels = ActivitySelection.group(ActivityGroup.wheels);
const snow = ActivitySelection.group(ActivityGroup.snow);

void main() {
  group('ActivityGroup', () {
    test('every type but snowboard and ski is Wheels', () {
      for (final type in ActivityType.values) {
        expect(
          groupOf(type),
          type.isSnow ? ActivityGroup.snow : ActivityGroup.wheels,
        );
      }
    });

    test('a missing or unknown type counts as other, so as Wheels', () {
      expect(typeOfId(null), ActivityType.other);
      expect(typeOfId('NOPE'), ActivityType.other);
      expect(typeOfId('SKI'), ActivityType.ski);
    });

    test('a selection matches rides of its group or its single type', () {
      expect(wheels.matches('LONGBOARD'), isTrue);
      expect(wheels.matches(null), isTrue);
      expect(wheels.matches('SKI'), isFalse);
      expect(snow.matches('SNOWBOARD'), isTrue);
      expect(t(ActivityType.ski).matches('SKI'), isTrue);
      expect(t(ActivityType.ski).matches('SNOWBOARD'), isFalse);
    });

    test('a single type uses the group of its type', () {
      expect(t(ActivityType.ski).group, ActivityGroup.snow);
      expect(t(ActivityType.longboard).group, ActivityGroup.wheels);
    });
  });

  group('ActivityChoices options', () {
    test('only longboard: [Longboard], chip hidden', () {
      final c = ActivityChoices(['LONGBOARD', 'LONGBOARD']);
      expect(c.options, [t(ActivityType.longboard)]);
      expect(c.showChip, isFalse);
    });

    test('longboard and ski: [Longboard, Ski]', () {
      final c = ActivityChoices(['SKI', 'LONGBOARD']);
      expect(c.options, [t(ActivityType.longboard), t(ActivityType.ski)]);
      expect(c.showChip, isTrue);
    });

    test(
      'longboard, skateboard and ski: Wheels, Longboard, Skateboard, Ski',
      () {
        final c = ActivityChoices(['SKI', 'LONGBOARD', 'SKATEBOARD']);
        expect(c.options, [
          wheels,
          t(ActivityType.longboard),
          t(ActivityType.skateboard),
          t(ActivityType.ski),
        ]);
      },
    );

    test('two snow types offer Snow (all) and both types', () {
      final c = ActivityChoices(['SKI', 'SNOWBOARD', 'LONGBOARD']);
      expect(c.options, [
        t(ActivityType.longboard),
        snow,
        t(ActivityType.snowboard),
        t(ActivityType.ski),
      ]);
    });

    test('no ride: no option and the chip is hidden', () {
      final c = ActivityChoices([]);
      expect(c.options, isEmpty);
      expect(c.showChip, isFalse);
    });

    test('a ride without type counts in Wheels as other', () {
      final c = ActivityChoices([null, 'LONGBOARD']);
      expect(c.options, [
        wheels,
        t(ActivityType.longboard),
        t(ActivityType.other),
      ]);
    });
  });

  group('ActivityChoices default and fallback', () {
    test('default is the group of the newest ride', () {
      expect(ActivityChoices(['SKI', 'LONGBOARD']).defaultSelection, snow);
      expect(ActivityChoices(['LONGBOARD', 'SKI']).defaultSelection, wheels);
    });

    test('without rides the default is Wheels', () {
      expect(ActivityChoices([]).defaultSelection, wheels);
    });

    test('a stored selection with rides stays', () {
      final c = ActivityChoices(['SKI', 'LONGBOARD', 'SKATEBOARD']);
      expect(c.resolve(t(ActivityType.longboard)), t(ActivityType.longboard));
      expect(c.resolve(wheels), wheels);
    });

    test('a group with a single used type resolves to that type', () {
      final c = ActivityChoices(['SKI', 'LONGBOARD']);
      expect(c.resolve(snow), t(ActivityType.ski));
      expect(c.resolve(c.defaultSelection), t(ActivityType.ski));
    });

    test('a stored selection without rides becomes the default', () {
      final c = ActivityChoices(['LONGBOARD']);
      expect(c.resolve(t(ActivityType.ski)), t(ActivityType.longboard));
      expect(c.resolve(snow), t(ActivityType.longboard));
    });
  });
}
