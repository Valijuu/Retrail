import 'dart:convert';

import 'activity_type.dart';
import 'distance_calculator.dart';
import 'heading.dart' show LatLng;
import 'ride_outline.dart';

/// Why a line cannot be a shared route.
enum SharedRouteFailure {
  tooFewPoints,
  tooManyPoints,
  invalidCoordinate,
  noLength,
}

/// The result of [SharedRoute.validate].
sealed class RouteCheck {
  const RouteCheck();
}

/// A line that passed; [points] may be a simplified version of the input.
final class RouteAccepted extends RouteCheck {
  const RouteAccepted(this.points);

  final List<LatLng> points;
}

/// A line that did not pass, with its reason.
final class RouteRejected extends RouteCheck {
  const RouteRejected(this.failure);

  final SharedRouteFailure failure;
}

/// A route one rider shares and another follows (#169, ADR 0003).
class SharedRoute {
  const SharedRoute({
    required this.title,
    required this.activityType,
    required this.points,
    this.distance = const HaversineDistanceCalculator(),
  });

  /// The cleaned title, possibly empty ([sanitizeTitle]).
  final String title;

  /// The activity the file names, or `null` for a file that names none.
  final ActivityType? activityType;

  final List<LatLng> points;

  final DistanceCalculator distance;

  /// A title is cut to this many characters.
  static const int maxTitleLength = 100;

  /// A line has at least this many points.
  static const int minPoints = 2;

  /// A line has at most this many points.
  static const int maxPoints = 200000;

  /// A line with more points than this is simplified.
  static const int simplifyAbovePoints = 20000;

  /// A simplified line stays within this of the original.
  static const double simplifyToleranceM = 1;

  /// The most point-to-line measurements one simplification may take.
  static const int simplifyWorkLimit = 5000000;

  static const int _maxLatitude = 90;
  static const int _maxLongitude = 180;

  /// Fingerprints round coordinates to this many decimals (1e-6 degrees).
  static const double _fingerprintScale = 1e6;

  static const int _fnvOffset = 0xcbf29ce484222325;
  static const int _fnvPrime = 0x100000001b3;
  static const int _halfBits = 32;
  static const int _halfMask = 0xffffffff;
  static const int _halfDigits = 8;
  static const int _hexRadix = 16;
  static const int _separator = 0x1f;
  static const String _coordinateJoiner = ',';
  static const String _hexPadding = '0';
  static const String _singleSpace = ' ';

  /// Control characters except whitespace, and the invisible characters that
  /// reorder or hide text (bidirectional embedding, override, isolate and
  /// mark characters).
  static final RegExp _removed = RegExp(
    r'[\u0000-\u0008\u000E-\u001F\u007F-\u0084\u0086-\u009F'
    r'\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]',
  );

  /// Whitespace, including the next-line character (U+0085) that `\s` misses.
  static final RegExp _whitespaceRun = RegExp(r'[\s\u0085]+');

  /// The length of the line in metres, from its points.
  double get distanceM {
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += distance.distanceBetween(
        points[i - 1].lat,
        points[i - 1].lng,
        points[i].lat,
        points[i].lng,
      );
    }
    return total;
  }

  /// A stable text that is the same for the same title and points, rounded to
  /// 1e-6 degrees. It spots a route that is already saved; it is not a secret.
  String get fingerprint {
    var hash = _fnvOffset;
    void mixText(String text) {
      for (final byte in utf8.encode(text)) {
        hash = (hash ^ byte) * _fnvPrime;
      }
    }

    mixText(title);
    for (final p in points) {
      hash = (hash ^ _separator) * _fnvPrime;
      mixText(
        '${(p.lat * _fingerprintScale).round()}$_coordinateJoiner'
        '${(p.lng * _fingerprintScale).round()}',
      );
    }
    // Two halves, because a 64-bit int is signed and would print a minus.
    return [hash >>> _halfBits, hash & _halfMask]
        .map(
          (half) =>
              half.toRadixString(_hexRadix).padLeft(_halfDigits, _hexPadding),
        )
        .join();
  }

  /// Whether [points] can be a shared route, and the line to use: the input,
  /// or a simplified one when it has more than [simplifyAbovePoints] points.
  static RouteCheck validate(List<LatLng> points) {
    if (points.length < minPoints) {
      return const RouteRejected(SharedRouteFailure.tooFewPoints);
    }
    if (points.length > maxPoints) {
      return const RouteRejected(SharedRouteFailure.tooManyPoints);
    }
    if (!points.every(_isValid)) {
      return const RouteRejected(SharedRouteFailure.invalidCoordinate);
    }
    final line = points.length > simplifyAbovePoints
        ? _simplified(points)
        : points;
    final probe = SharedRoute(title: '', activityType: null, points: line);
    if (probe.distanceM <= 0) {
      return const RouteRejected(SharedRouteFailure.noLength);
    }
    return RouteAccepted(line);
  }

  /// The title as shown: cleaned of control characters, whitespace runs and
  /// overlong text.
  static String sanitizeTitle(String raw) {
    final cleaned = raw
        .replaceAll(_removed, '')
        .replaceAll(_whitespaceRun, _singleSpace)
        .trim();
    final cut = String.fromCharCodes(cleaned.runes.take(maxTitleLength));
    return cut.trim();
  }

  static bool _isValid(LatLng p) =>
      p.lat.isFinite &&
      p.lng.isFinite &&
      p.lat.abs() <= _maxLatitude &&
      p.lng.abs() <= _maxLongitude;

  /// The line within [simplifyToleranceM], or, when that takes more than
  /// [simplifyWorkLimit] measurements, spread evenly down to
  /// [simplifyAbovePoints] points.
  static List<LatLng> _simplified(List<LatLng> points) {
    return RideOutline.simplifyWithin(
          points,
          toleranceM: simplifyToleranceM,
          maxWork: simplifyWorkLimit,
        ) ??
        _thinned(points);
  }

  static List<LatLng> _thinned(List<LatLng> points) {
    const count = simplifyAbovePoints;
    final last = points.length - 1;
    return [
      for (var i = 0; i < count; i++)
        points[(i * last / (count - 1)).round().clamp(0, last)],
    ];
  }
}
