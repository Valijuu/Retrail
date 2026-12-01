import 'dart:typed_data';

import 'heading.dart' show LatLng;

/// Stores a route's points as plain bytes and reads them back (#169): per
/// point two little-endian 64-bit floats, latitude then longitude. Exact, so a
/// saved route shares and follows as it came, and 16 bytes a point.
class RoutePointsCodec {
  const RoutePointsCodec._();

  /// Bytes per point.
  static const int bytesPerPoint = 16;

  static const int _coordinateBytes = 8;

  static Uint8List encode(List<LatLng> points) {
    final data = ByteData(points.length * bytesPerPoint);
    for (var i = 0; i < points.length; i++) {
      final offset = i * bytesPerPoint;
      data.setFloat64(offset, points[i].lat, Endian.little);
      data.setFloat64(offset + _coordinateBytes, points[i].lng, Endian.little);
    }
    return data.buffer.asUint8List();
  }

  /// The points in [bytes], or `null` when their length is not a whole number
  /// of points.
  static List<LatLng>? decode(Uint8List bytes) {
    if (bytes.length % bytesPerPoint != 0) return null;
    final data = ByteData.sublistView(bytes);
    return [
      for (var offset = 0; offset < bytes.length; offset += bytesPerPoint)
        (
          lat: data.getFloat64(offset, Endian.little),
          lng: data.getFloat64(offset + _coordinateBytes, Endian.little),
        ),
    ];
  }
}
