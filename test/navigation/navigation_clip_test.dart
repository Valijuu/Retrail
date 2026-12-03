import 'dart:io';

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

  test('every clip id has its file, in both languages', () {
    for (final language in ['de', 'en']) {
      for (final id in navigationClipIds) {
        final file = File('assets/${navigationClipPath(language, id)}');
        expect(file.existsSync(), isTrue, reason: file.path);
        expect(file.lengthSync(), greaterThan(1000), reason: file.path);
      }
    }
  });

  test('no file without a clip id', () {
    for (final language in ['de', 'en']) {
      final names = Directory('assets/audio/navigation/$language')
          .listSync()
          .map((f) => f.uri.pathSegments.last.replaceAll('.mp3', ''))
          .toSet();
      expect(names, navigationClipIds.toSet());
    }
  });

  test('the generator script lists exactly the clip ids', () {
    final script = File('tool/generate_navigation_clips.sh').readAsStringSync();
    final ids = RegExp(
      r"^\s+'([a-z0-9_]+)\|",
      multiLine: true,
    ).allMatches(script).map((m) => m.group(1)!).toList();

    expect(ids.toSet(), navigationClipIds.toSet());
    expect(ids, hasLength(navigationClipIds.length));
  });
}
