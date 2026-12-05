import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/map/overview_map.dart';

void main() {
  test('the keyboard shortening the map keeps the full height', () {
    expect(
      fullMapViewport(const Size(400, 800), const Size(400, 450)),
      const Size(400, 800),
    );
  });

  test('a taller map raises the full height', () {
    expect(
      fullMapViewport(const Size(400, 450), const Size(400, 800)),
      const Size(400, 800),
    );
  });

  test('a new width starts over', () {
    expect(
      fullMapViewport(const Size(400, 800), const Size(800, 380)),
      const Size(800, 380),
    );
  });
}
