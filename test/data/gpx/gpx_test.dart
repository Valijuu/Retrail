import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/gpx/gpx_reader.dart';
import 'package:retrail/data/gpx/route_file_reader.dart';
import 'package:retrail/data/gpx/zip_writer.dart';
import 'package:retrail/data/gpx/gpx_writer.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/heading.dart' show LatLng;
import 'package:retrail/domain/shared_route.dart';

List<LatLng> _line(int n) => [
  for (var i = 0; i < n; i++) (lat: 50 + i * 1e-5, lng: 8.0 + i * 1e-5),
];

SharedRoute _route({
  String title = 'Loop',
  ActivityType? type = ActivityType.longboard,
  List<LatLng>? points,
}) => SharedRoute(title: title, activityType: type, points: points ?? _line(5));

String _gpx(String body, {String attrs = ''}) =>
    '<?xml version="1.0"?><gpx version="1.1" $attrs>$body</gpx>';

String _trkpts(int n) => [
  for (var i = 0; i < n; i++)
    '<trkpt lat="${50 + i * 1e-5}" lon="${8 + i * 1e-5}"/>',
].join();

GpxRead _read(String text) => readGpxBytes(utf8.encode(text));

GpxFailure? _failure(GpxRead r) => r is GpxRejected ? r.failure : null;

SharedRoute _ok(GpxRead r) {
  expect(r, isA<GpxRoute>());
  return (r as GpxRoute).route;
}

void main() {
  group('writeGpx', () {
    test('writes one GPX 1.1 document with one track and one segment', () {
      final text = writeGpx(_route());
      expect(text, contains('version="1.1"'));
      expect(text, contains('creator="Retrail"'));
      expect(RegExp('<trk>').allMatches(text), hasLength(1));
      expect(RegExp('<trkseg>').allMatches(text), hasLength(1));
      expect(text, contains('<name>Loop</name>'));
      expect(text, contains('<type>LONGBOARD</type>'));
    });

    test('a point has only lat and lon with 6 decimals', () {
      final text = writeGpx(_route(points: [_line(2)[0], _line(2)[1]]));
      expect(text, contains('<trkpt lat="50.000000" lon="8.000000"'));
      expect(text, contains('lat="50.000010" lon="8.000010"'));
      expect(text, isNot(contains('<ele')));
      expect(text, isNot(contains('<time')));
      expect(text, isNot(contains('<extensions')));
    });

    test('no type element when the route names no activity', () {
      expect(writeGpx(_route(type: null)), isNot(contains('<type>')));
    });

    test('markup in the title is escaped and round-trips', () {
      final text = writeGpx(_route(title: '<b>Hi</b> & "co"'));
      expect(text, contains('&lt;b>Hi&lt;/b> &amp;'));
      expect(_ok(_read(text)).title, '<b>Hi</b> & "co"');
    });

    test('writing is never simplified: 30000 points stay 30000', () {
      final route = _route(points: _line(30000));
      expect(RegExp('<trkpt ').allMatches(writeGpx(route)), hasLength(30000));
    });

    test('the title written is already cleaned', () {
      final text = writeGpx(_route(title: 'a${String.fromCharCode(0)}b'));
      expect(text, contains('<name>ab</name>'));
    });
  });

  group('readGpxBytes', () {
    test('a file from another app: segments join, ele and time are ignored', () {
      final seg = [
        for (var s = 0; s < 2; s++)
          '<trkseg>${[for (var i = 0; i < 100; i++) '<trkpt lat="${50 + (s * 100 + i) * 1e-5}" lon="8.0"><ele>12.5</ele><time>2026-01-01T00:00:00Z</time></trkpt>'].join()}</trkseg>',
      ].join();
      final route = _ok(_read(_gpx('<trk><name>Foreign</name>$seg</trk>')));
      expect(route.points, hasLength(200));
      expect(route.activityType, isNull);
      expect(route.title, 'Foreign');
      expect(route.points.first.lat, 50.0);
    });

    test('a written route reads back the same', () {
      final original = _route(title: 'Night <ride>');
      final back = _ok(_read(writeGpx(original)));
      expect(back.title, original.title);
      expect(back.activityType, original.activityType);
      expect(back.points, hasLength(original.points.length));
      for (var i = 0; i < back.points.length; i++) {
        expect(back.points[i].lat, closeTo(original.points[i].lat, 1e-6));
        expect(back.points[i].lng, closeTo(original.points[i].lng, 1e-6));
      }
    });

    test('an XML bomb is rejected as not a GPX file', () {
      const bomb =
          '<?xml version="1.0"?><!DOCTYPE gpx [<!ENTITY a "aaaaaaaaaa">'
          '<!ENTITY b "&a;&a;&a;&a;&a;&a;&a;&a;&a;&a;">'
          '<!ENTITY c "&b;&b;&b;&b;&b;&b;&b;&b;&b;&b;">]>'
          '<gpx><trk><name>&c;</name><trkseg>'
          '<trkpt lat="1" lon="1"/><trkpt lat="2" lon="2"/></trkseg></trk></gpx>';
      expect(_failure(_read(bomb)), GpxFailure.notGpx);
    });

    test('an external entity is rejected as not a GPX file', () {
      for (final target in ['file:///etc/passwd', 'http://example.com/x']) {
        final text =
            '<?xml version="1.0"?><!DOCTYPE gpx [<!ENTITY x SYSTEM "$target">]>'
            '<gpx><trk><name>&x;</name></trk></gpx>';
        expect(_failure(_read(text)), GpxFailure.notGpx);
      }
    });

    test('a DOCTYPE without entities is rejected too', () {
      expect(
        _failure(_read('<!DOCTYPE gpx><gpx><trk/></gpx>')),
        GpxFailure.notGpx,
      );
    });

    test('JSON, ZIP and HTML are not GPX files', () {
      expect(_failure(_read('{"a": 1}')), GpxFailure.notGpx);
      expect(
        _failure(readGpxBytes([0x50, 0x4b, 0x03, 0x04, 0xff, 0xfe, 0x00])),
        GpxFailure.notGpx,
      );
      expect(
        _failure(_read('<html><body>hi</body></html>')),
        GpxFailure.notGpx,
      );
      expect(_failure(_read('')), GpxFailure.notGpx);
    });

    test('a truncated or mismatched document is not a GPX file', () {
      expect(_failure(_read('<gpx><trk>')), GpxFailure.notGpx);
      expect(_failure(_read('<gpx><trk></gpx></trk>')), GpxFailure.notGpx);
      expect(_failure(_read('<gpx/><gpx/>')), GpxFailure.notGpx);
    });

    test('a file over 20 MB is rejected as too large', () {
      expect(
        _failure(readGpxBytes(List.filled(maxGpxBytes + 1, 0x20))),
        GpxFailure.tooLarge,
      );
    });

    test('bad coordinates make the file invalid', () {
      for (final bad in ['abc', 'NaN', 'Infinity', '0x10', '1,5', '']) {
        final text = _gpx(
          '<trk><trkseg><trkpt lat="$bad" lon="1"/>'
          '<trkpt lat="2" lon="2"/></trkseg></trk>',
        );
        expect(
          _failure(_read(text)),
          GpxFailure.invalidCoordinate,
          reason: bad,
        );
      }
      expect(
        _failure(
          _read(
            _gpx(
              '<trk><trkseg><trkpt lat="1"/><trkpt lat="2" lon="2"/>'
              '</trkseg></trk>',
            ),
          ),
        ),
        GpxFailure.invalidCoordinate,
      );
      expect(
        _failure(
          _read(
            _gpx(
              '<trk><trkseg><trkpt lat="91" lon="1"/>'
              '<trkpt lat="2" lon="2"/></trkseg></trk>',
            ),
          ),
        ),
        GpxFailure.invalidCoordinate,
      );
    });

    test('a route (rte) and no track: too few points', () {
      final text = _gpx(
        '<rte><rtept lat="1" lon="1"/><rtept lat="2" lon="2"/></rte>',
      );
      expect(_failure(_read(text)), GpxFailure.tooFewPoints);
    });

    test('waypoints are not read as a line', () {
      final text = _gpx('<wpt lat="1" lon="1"/><wpt lat="2" lon="2"/>');
      expect(_failure(_read(text)), GpxFailure.tooFewPoints);
    });

    test('only the first track is read', () {
      final text = _gpx(
        '<trk><name>One</name><trkseg>${_trkpts(3)}</trkseg></trk>'
        '<trk><name>Two</name><trkseg>${_trkpts(7)}</trkseg></trk>',
      );
      final route = _ok(_read(text));
      expect(route.title, 'One');
      expect(route.points, hasLength(3));
    });

    test('name and type of a second track are not used', () {
      final text = _gpx(
        '<metadata><name>Meta</name></metadata>'
        '<trk><trkseg>${_trkpts(3)}</trkseg></trk>'
        '<trk><name>Other</name><type>SKI</type>'
        '<trkseg>${_trkpts(7)}</trkseg></trk>',
      );
      final route = _ok(_read(text));
      expect(route.title, 'Meta');
      expect(route.activityType, isNull);
      expect(route.points, hasLength(3));
    });

    test('metadata name serves when the track has none', () {
      final text = _gpx(
        '<metadata><name>Meta</name></metadata>'
        '<trk><trkseg>${_trkpts(3)}</trkseg></trk>',
      );
      expect(_ok(_read(text)).title, 'Meta');
    });

    test('the track name wins over the metadata name', () {
      final text = _gpx(
        '<metadata><name>Meta</name></metadata>'
        '<trk><name>Track</name><trkseg>${_trkpts(3)}</trkseg></trk>',
      );
      expect(_ok(_read(text)).title, 'Track');
    });

    test('a known type becomes that activity, other text becomes null', () {
      String withType(String t) =>
          _gpx('<trk><type>$t</type><trkseg>${_trkpts(3)}</trkseg></trk>');
      expect(_ok(_read(withType('SKI'))).activityType, ActivityType.ski);
      expect(_ok(_read(withType('cycling'))).activityType, isNull);
    });

    test('extensions, links and descriptions are skipped', () {
      final text = _gpx(
        '<trk><desc>x</desc><link href="http://evil.example"/>'
        '<extensions><foo><bar/></foo></extensions>'
        '<trkseg>${_trkpts(3)}</trkseg></trk>',
      );
      expect(_ok(_read(text)).points, hasLength(3));
    });

    test('a title is cleaned: markup stays text, control characters go', () {
      final text = _gpx(
        '<trk><name>&lt;script&gt; ${String.fromCharCode(1)}x</name>'
        '<trkseg>${_trkpts(3)}</trkseg></trk>',
      );
      expect(_failure(_read(text)), isNull);
    });

    test('nesting deeper than 16 levels stops the read', () {
      final deep = '${'<a>' * 16}${'</a>' * 16}';
      final text = _gpx('<trk><trkseg>${_trkpts(3)}</trkseg></trk>$deep');
      expect(_failure(_read(text)), GpxFailure.tooDeep);
    });

    test('nesting of 16 levels including the root is read', () {
      final ok = '${'<a>' * 15}${'</a>' * 15}';
      final text = _gpx('<trk><trkseg>${_trkpts(3)}</trkseg></trk>$ok');
      expect(_failure(_read(text)), isNull);
    });

    test('the 200001st point stops the read', () {
      final text = _gpx('<trk><trkseg>${_trkpts(200001)}</trkseg></trk>');
      expect(_failure(_read(text)), GpxFailure.tooManyPoints);
    });

    test('a UTF-8 byte order mark is accepted', () {
      final bytes = [
        0xef,
        0xbb,
        0xbf,
        ...utf8.encode(_gpx('<trk><trkseg>${_trkpts(3)}</trkseg></trk>')),
      ];
      expect(readGpxBytes(bytes), isA<GpxRoute>());
    });

    test('identical points give no length', () {
      final text = _gpx(
        '<trk><trkseg><trkpt lat="1" lon="1"/><trkpt lat="1" lon="1"/></trkseg></trk>',
      );
      expect(_failure(_read(text)), GpxFailure.noLength);
    });
  });

  group('readRouteFile', () {
    test('a stream over 20 MB is rejected and the read stops', () async {
      var pulled = 0;
      Stream<List<int>> chunks() async* {
        for (var i = 0; i < 100; i++) {
          pulled++;
          yield List.filled(1024 * 1024, 0x20);
        }
      }

      final result = await readRouteFile(chunks());
      expect(_failure(result.single), GpxFailure.tooLarge);
      expect(pulled, lessThanOrEqualTo(22));
    });

    test('a small stream is read like its bytes', () async {
      final bytes = utf8.encode(writeGpx(_route()));
      final result = await readRouteFile(
        Stream.fromIterable([bytes.sublist(0, 10), bytes.sublist(10)]),
      );
      expect(result.single, isA<GpxRoute>());
    });

    test('a ZIP is told by its bytes, whatever the name', () async {
      final zip = writeZip([
        (name: 'a.gpx', bytes: utf8.encode(writeGpx(_route()))),
        (name: 'b.gpx', bytes: utf8.encode(writeGpx(_route()))),
      ]);
      final result = await readRouteFile(Stream.value(zip));
      expect(result, hasLength(2));
      expect(result, everyElement(isA<GpxRoute>()));
    });
  });
}
