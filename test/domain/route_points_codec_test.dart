import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/route_points_codec.dart';

void main() {
  test('no points are 0 bytes and decode to an empty list', () {
    final bytes = RoutePointsCodec.encode(const []);
    expect(bytes, isEmpty);
    expect(RoutePointsCodec.decode(bytes), isEmpty);
  });

  test('3 points are 48 bytes and decode to the same points', () {
    const points = [
      (lat: 1.0, lng: 2.0),
      (lat: -3.5, lng: 4.25),
      (lat: 90.0, lng: -180.0),
    ];
    final bytes = RoutePointsCodec.encode(points);
    expect(bytes, hasLength(48));
    expect(RoutePointsCodec.decode(bytes), points);
  });

  test('a coordinate comes back bit for bit', () {
    const point = (lat: 48.123456789012, lng: -11.000000000001);
    final back = RoutePointsCodec.decode(RoutePointsCodec.encode([point]))!;
    expect(back.single, point);
  });

  test('bytes that are not a whole number of points decode to null', () {
    expect(RoutePointsCodec.decode(Uint8List(17)), isNull);
    expect(RoutePointsCodec.decode(Uint8List(15)), isNull);
  });

  test('latitude comes first, little-endian', () {
    final bytes = RoutePointsCodec.encode(const [(lat: 1.0, lng: 0.0)]);
    expect(bytes.sublist(0, 8), [0, 0, 0, 0, 0, 0, 0xf0, 0x3f]);
    expect(bytes.sublist(8), List.filled(8, 0));
  });
}
