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

  group('ActivityChoices', () {
    test('the types of a group follow the order of ActivityType', () {
      expect(ActivityChoices.typesOf(ActivityGroup.snow), [
        ActivityType.snowboard,
        ActivityType.ski,
      ]);
      expect(
        ActivityChoices.typesOf(ActivityGroup.wheels),
        contains(ActivityType.other),
      );
      expect(ActivityChoices.typesOf(ActivityGroup.wheels), hasLength(7));
    });

    test('choices are offered once a ride exists', () {
      expect(ActivityChoices([]).hasRides, isFalse);
      expect(ActivityChoices(['LONGBOARD']).hasRides, isTrue);
    });

    test('only longboard: default is Longboard', () {
      expect(
        ActivityChoices(['LONGBOARD', 'LONGBOARD']).defaultSelection,
        t(ActivityType.longboard),
      );
    });

    test('two wheel types: default is the whole group', () {
      expect(
        ActivityChoices(['LONGBOARD', 'SKATEBOARD']).defaultSelection,
        wheels,
      );
    });

    test('newest ride is a ski ride: default is Ski', () {
      expect(
        ActivityChoices(['SKI', 'LONGBOARD']).defaultSelection,
        t(ActivityType.ski),
      );
    });

    test('a ride without a type counts as other for the default', () {
      expect(ActivityChoices([null, 'LONGBOARD']).defaultSelection, wheels);
    });

    test('no ride: default is Wheels', () {
      expect(ActivityChoices([]).defaultSelection, wheels);
    });
  });
}
