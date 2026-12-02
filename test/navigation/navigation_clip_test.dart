import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/navigation_cues.dart';
import 'package:retrail/navigation/navigation_clip.dart';

void main() {
  test('every gap the planner can speak has a clip', () {
    for (var gapMs = -200000; gapMs <= 200000; gapMs += 500) {
      expect(navigationClipIds, contains(gapClip(gapMs)), reason: '$gapMs ms');
    }
  });

  test('every distance mark has a clip', () {
    for (final m in distanceMarksM) {
      expect(navigationClipIds, contains('$remainingClipPrefix$m'));
    }
    for (final m in kmLeftMarksM) {
      expect(navigationClipIds, contains('$kmLeftClipPrefix${m ~/ mPerKm}'));
    }
  });

  test('the finish and the route and time-off clips are there', () {
    expect(
      navigationClipIds,
      containsAll([finishClip, routeLeftClip, routeBackClip, timeOffClip]),
    );
  });

  test('no clip id twice', () {
    expect(navigationClipIds.toSet(), hasLength(navigationClipIds.length));
  });

  test('clips live under the language folder', () {
    expect(
      navigationClipPath('de', 'finish'),
      'audio/navigation/de/finish.mp3',
    );
  });
}
