import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/export_selection.dart';

List<ExportCandidate<int>> _rides(List<int> points) => [
  for (var i = 0; i < points.length; i++) (ride: i, pointCount: points[i]),
];

void main() {
  test('rides with a route are shared, one point or none are left out', () {
    final result = ExportSelection.of(_rides([5, 1, 0]));
    expect(result.shared, [0]);
    expect(result.noRoute, [1, 2]);
    expect(result.overLimit, isEmpty);
    expect(result.leavesOut, isTrue);
  });

  test('exactly 2 points make a line', () {
    expect(ExportSelection.of(_rides([2])).shared, [0]);
  });

  test(
    '23 rides with routes: the first 20 are shared, 3 are over the limit',
    () {
      final result = ExportSelection.of(_rides(List.filled(23, 10)));
      expect(result.shared, List.generate(20, (i) => i));
      expect(result.overLimit, [20, 21, 22]);
      expect(result.noRoute, isEmpty);
    },
  );

  test('exactly 20 rides are all shared and leave nothing out', () {
    final result = ExportSelection.of(_rides(List.filled(20, 10)));
    expect(result.shared, hasLength(20));
    expect(result.leavesOut, isFalse);
  });

  test(
    '25 rides of which 4 have one point: 20 of the 21 usable, 4 no route, 1 over',
    () {
      final points = List.filled(25, 10);
      for (final i in [1, 5, 9, 13]) {
        points[i] = 1;
      }
      final result = ExportSelection.of(_rides(points));
      expect(result.shared, hasLength(20));
      expect(result.noRoute, [1, 5, 9, 13]);
      expect(result.overLimit, [24]);
    },
  );

  test('a ride without a route never counts against the limit', () {
    final result = ExportSelection.of(_rides([0, 0, 10, 10]), limit: 2);
    expect(result.shared, [2, 3]);
    expect(result.overLimit, isEmpty);
  });

  test('order is kept in all three lists', () {
    final result = ExportSelection.of(_rides([9, 0, 9, 9, 0, 9]), limit: 2);
    expect(result.shared, [0, 2]);
    expect(result.overLimit, [3, 5]);
    expect(result.noRoute, [1, 4]);
  });

  test('no rides, or none with a route: nothing to share', () {
    expect(ExportSelection.of(<ExportCandidate<int>>[]).isEmpty, isTrue);
    expect(ExportSelection.of(_rides([0, 1])).isEmpty, isTrue);
  });

  test('the input list is not changed', () {
    final input = _rides([5, 0, 5]);
    ExportSelection.of(input, limit: 1);
    expect(input.map((c) => c.ride), [0, 1, 2]);
  });
}
