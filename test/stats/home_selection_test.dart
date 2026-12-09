import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/activity_group.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/features/stats/stats_providers.dart';

void main() {
  late ProviderContainer container;
  late HomeSelectionNotifier home;

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    home = container.read(homeSelectionProvider.notifier);
  });

  const skateAll = ActivitySelection.group(ActivityGroup.wheels);
  const snowAll = ActivitySelection.group(ActivityGroup.snow);
  final longboard = ActivitySelection.type(ActivityType.longboard);
  final ski = ActivitySelection.type(ActivityType.ski);

  test('switching to a group never picked uses the fallback', () {
    home.set(longboard);
    home.switchTo(ActivityGroup.snow, fallback: snowAll);
    expect(container.read(homeSelectionProvider), snowAll);
  });

  test('switching back brings the single type picked there before', () {
    home.set(longboard);
    home.switchTo(ActivityGroup.snow, fallback: snowAll);
    home.switchTo(ActivityGroup.wheels, fallback: skateAll);
    expect(container.read(homeSelectionProvider), longboard);
  });

  test('both groups keep their own last pick', () {
    home.set(longboard);
    home.set(ski);
    home.switchTo(ActivityGroup.wheels, fallback: skateAll);
    expect(container.read(homeSelectionProvider), longboard);
    home.switchTo(ActivityGroup.snow, fallback: snowAll);
    expect(container.read(homeSelectionProvider), ski);
  });

  test('a group picked as a whole is remembered as the whole group', () {
    home.set(longboard);
    home.set(skateAll);
    home.switchTo(ActivityGroup.snow, fallback: snowAll);
    home.switchTo(ActivityGroup.wheels, fallback: longboard);
    expect(container.read(homeSelectionProvider), skateAll);
  });
}
