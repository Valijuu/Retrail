import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:xml/xml.dart' show XmlException;
import 'package:xml/xml_events.dart';

import '../../domain/activity_type.dart';
import '../../domain/heading.dart' show LatLng;
import '../../domain/shared_route.dart';

/// Why a file is not a usable GPX route.
enum GpxFailure {
  notGpx,
  tooLarge,
  tooDeep,
  tooFewPoints,
  tooManyPoints,
  invalidCoordinate,
  noLength,
}

/// The result of reading a file: a route or the reason it is not one.
sealed class GpxRead {
  const GpxRead();
}

final class GpxRoute extends GpxRead {
  const GpxRoute(this.route);

  final SharedRoute route;
}

final class GpxRejected extends GpxRead {
  const GpxRejected(this.failure);

  final GpxFailure failure;
}

/// The largest file read, in bytes.
const int maxGpxBytes = 20 * 1024 * 1024;

/// The deepest element nesting read, counting the root as one.
const int maxGpxDepth = 16;

/// The longest title text kept before it is cleaned.
const int _maxRawTitleLength = 1000;

const _utf8Bom = [0xef, 0xbb, 0xbf];

/// A plain decimal number: no `NaN`, `Infinity`, hex or other spelling.
final _plainNumber = RegExp(r'^[+-]?(\d+(\.\d*)?|\.\d+)([eE][+-]?\d+)?$');

/// Reads a GPX file from [chunks], stopping at [maxGpxBytes] (#169). The XML
/// is parsed in another isolate, so a large or hostile file never freezes the
/// screen.
Future<GpxRead> readGpxStream(Stream<List<int>> chunks) async {
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in chunks) {
    bytes.add(chunk);
    if (bytes.length > maxGpxBytes) {
      return const GpxRejected(GpxFailure.tooLarge);
    }
  }
  final data = bytes.takeBytes();
  return Isolate.run(() => readGpxBytes(data));
}

/// Reads the bytes of one GPX file. Never throws.
GpxRead readGpxBytes(List<int> bytes) {
  if (bytes.length > maxGpxBytes) {
    return const GpxRejected(GpxFailure.tooLarge);
  }
  final String text;
  try {
    final start = _hasBom(bytes) ? _utf8Bom.length : 0;
    text = utf8.decode(bytes.sublist(start));
  } on FormatException {
    return const GpxRejected(GpxFailure.notGpx);
  }
  try {
    return _GpxWalker().walk(parseEvents(text));
  } on XmlException {
    return const GpxRejected(GpxFailure.notGpx);
  }
}

bool _hasBom(List<int> bytes) =>
    bytes.length >= _utf8Bom.length &&
    [
      for (var i = 0; i < _utf8Bom.length; i++) bytes[i] == _utf8Bom[i],
    ].every((same) => same);

/// Walks the XML events once, keeping only the first track's name, type and
/// points. Every other element is passed over, never opened or followed.
class _GpxWalker {
  final _path = <String>[];
  final _points = <LatLng>[];
  final _text = StringBuffer();

  var _rootSeen = false;
  var _trackCount = 0;
  String? _trackName;
  String? _metadataName;
  String? _type;

  GpxRead walk(Iterable<XmlEvent> events) {
    for (final event in events) {
      final failure = switch (event) {
        XmlDoctypeEvent() => GpxFailure.notGpx,
        XmlStartElementEvent() => _start(event),
        XmlEndElementEvent() => _end(event),
        XmlTextEvent() => _textOf(event.value),
        XmlCDATAEvent() => _textOf(event.value),
        _ => null,
      };
      if (failure != null) return GpxRejected(failure);
    }
    if (!_rootSeen || _path.isNotEmpty) {
      return const GpxRejected(GpxFailure.notGpx);
    }
    return _finish();
  }

  GpxRead _finish() {
    final check = SharedRoute.validate(_points);
    switch (check) {
      case RouteRejected(:final failure):
        return GpxRejected(_failureOf(failure));
      case RouteAccepted(:final points):
        return GpxRoute(
          SharedRoute(
            title: SharedRoute.sanitizeTitle(_trackName ?? _metadataName ?? ''),
            activityType: ActivityType.fromId(_type?.trim()),
            points: points,
          ),
        );
    }
  }

  GpxFailure? _start(XmlStartElementEvent event) {
    final name = event.localName;
    if (_path.isEmpty) {
      if (_rootSeen || name != 'gpx') return GpxFailure.notGpx;
      _rootSeen = true;
    }
    if (_path.length + 1 > maxGpxDepth) return GpxFailure.tooDeep;
    _path.add(name);
    _text.clear();
    if (_atPath(const ['gpx', 'trk'])) _trackCount++;
    final failure = _atPath(const ['gpx', 'trk', 'trkseg', 'trkpt'])
        ? _point(event)
        : null;
    if (event.isSelfClosing) _path.removeLast();
    return failure;
  }

  GpxFailure? _end(XmlEndElementEvent event) {
    if (_path.isEmpty || _path.last != event.localName) {
      return GpxFailure.notGpx;
    }
    // Name and type belong to the first track only, like its points.
    final inFirstTrack = _trackCount == 1;
    if (inFirstTrack && _atPath(const ['gpx', 'trk', 'name'])) {
      _trackName ??= _text.toString();
    } else if (_atPath(const ['gpx', 'metadata', 'name'])) {
      _metadataName ??= _text.toString();
    } else if (inFirstTrack && _atPath(const ['gpx', 'trk', 'type'])) {
      _type ??= _text.toString();
    }
    _path.removeLast();
    _text.clear();
    return null;
  }

  GpxFailure? _textOf(String value) {
    if (_text.length < _maxRawTitleLength) _text.write(value);
    return null;
  }

  GpxFailure? _point(XmlStartElementEvent event) {
    if (_trackCount != 1) return null;
    if (_points.length >= SharedRoute.maxPoints) {
      return GpxFailure.tooManyPoints;
    }
    final lat = _coordinate(event, 'lat');
    final lng = _coordinate(event, 'lon');
    if (lat == null || lng == null) return GpxFailure.invalidCoordinate;
    _points.add((lat: lat, lng: lng));
    return null;
  }

  double? _coordinate(XmlStartElementEvent event, String name) {
    final raw = event.attributes
        .where((a) => a.name == name)
        .map((a) => a.value.trim())
        .firstOrNull;
    if (raw == null || !_plainNumber.hasMatch(raw)) return null;
    return double.tryParse(raw);
  }

  bool _atPath(List<String> path) {
    if (_path.length != path.length) return false;
    for (var i = 0; i < path.length; i++) {
      if (_path[i] != path[i]) return false;
    }
    return true;
  }
}

GpxFailure _failureOf(SharedRouteFailure failure) => switch (failure) {
  SharedRouteFailure.tooFewPoints => GpxFailure.tooFewPoints,
  SharedRouteFailure.tooManyPoints => GpxFailure.tooManyPoints,
  SharedRouteFailure.invalidCoordinate => GpxFailure.invalidCoordinate,
  SharedRouteFailure.noLength => GpxFailure.noLength,
};
