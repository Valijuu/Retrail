import 'package:xml/xml.dart';

import '../../domain/shared_route.dart';

const _gpxNamespace = 'http://www.topografix.com/GPX/1/1';
const _gpxVersion = '1.1';
const _creator = 'Retrail';

/// Coordinates are written with this many decimals (about 0.1 m).
const _coordinateDecimals = 6;

/// A GPX 1.1 document of [route]: one track, one segment, points with only
/// `lat` and `lon` (#169, ADR 0003). Never limited or simplified.
String writeGpx(SharedRoute route) {
  final builder = XmlBuilder()
    ..processing('xml', 'version="1.0" encoding="UTF-8"');
  builder.element(
    'gpx',
    attributes: {
      'version': _gpxVersion,
      'creator': _creator,
      'xmlns': _gpxNamespace,
    },
    nest: () {
      builder.element(
        'trk',
        nest: () {
          builder.element('name', nest: SharedRoute.sanitizeTitle(route.title));
          final type = route.activityType;
          if (type != null) builder.element('type', nest: type.id);
          builder.element(
            'trkseg',
            nest: () {
              for (final p in route.points) {
                builder.element(
                  'trkpt',
                  attributes: {
                    'lat': p.lat.toStringAsFixed(_coordinateDecimals),
                    'lon': p.lng.toStringAsFixed(_coordinateDecimals),
                  },
                );
              }
            },
          );
        },
      );
    },
  );
  return builder.buildDocument().toXmlString();
}
