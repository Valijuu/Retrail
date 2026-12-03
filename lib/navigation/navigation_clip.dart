import '../domain/navigation_cues.dart';
import '../domain/turn_cues.dart';

/// Every clip the planner can speak, by id: the clip set one language must have
/// (`assets/audio/navigation/<language>/<id>.mp3`).
final List<String> navigationClipIds = List.unmodifiable([
  for (final m in distanceMarksM) '$remainingClipPrefix$m',
  for (final m in kmLeftMarksM) '$kmLeftClipPrefix${m ~/ mPerKm}',
  finishClip,
  levelClip,
  for (
    var s = gapStepMs ~/ msPerSecond;
    s <= gapMaxMs ~/ msPerSecond;
    s += gapStepMs ~/ msPerSecond
  ) ...['${aheadSide}_$s', '${behindSide}_$s'],
  '${aheadSide}_$moreThanMinuteSuffix',
  '${behindSide}_$moreThanMinuteSuffix',
  routeLeftClip,
  routeBackClip,
  timeOffClip,
  ...turnClipIds,
]);

/// The bundle path of [clip] in [language] (`de` or `en`).
String navigationClipPath(String language, String clip) =>
    'audio/navigation/$language/$clip.mp3';
