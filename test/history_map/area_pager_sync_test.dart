import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/domain/area_filter.dart';
import 'package:retrail/domain/area_route_pages.dart';
import 'package:retrail/features/history_map/area_route_pager.dart';
import 'package:retrail/features/history_map/map_selection.dart';

class _Pages extends Notifier<AreaPages> {
  @override
  AreaPages build() => AreaPages.none;

  void set(AreaPages pages) => state = pages;
}

final _pagesHolder = NotifierProvider<_Pages, AreaPages>(_Pages.new);

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  late ProviderContainer c;
  final first = AreaRoutePage(
    routeKey: 1,
    rideIds: const [7],
    distancesM: const [10],
    distanceM: 10,
  );
  final other = AreaRoutePage(
    routeKey: 2,
    rideIds: const [9],
    distancesM: const [30],
    distanceM: 30,
  );
  final area = AreaFilter(pin: (lat: 48, lng: 11));
  final otherArea = AreaFilter(pin: (lat: 49, lng: 12));

  setUp(() {
    c = ProviderContainer(
      overrides: [
        areaPagesProvider.overrideWith((ref) => ref.watch(_pagesHolder)),
      ],
    );
    // The map view watches the sync provider; keep it alive the same way.
    c.listen(areaPagerSyncProvider, (_, _) {});
  });

  tearDown(() => c.dispose());

  void setPages(AreaPages pages) => c.read(_pagesHolder.notifier).set(pages);

  test('an area whose pages arrive late still opens its first page', () async {
    setPages(AreaPages(area, const []));
    await _settle();
    expect(c.read(mapSelectionProvider).paged, isFalse);

    setPages(AreaPages(area, [first, other]));
    await _settle();
    final selection = c.read(mapSelectionProvider);
    expect(selection.paged, isTrue);
    expect(selection.rideIds, [7]);
  });

  test('a closed card stays closed until the area changes', () async {
    setPages(AreaPages(area, [first, other]));
    await _settle();
    c.read(mapSelectionProvider.notifier).clear();

    setPages(AreaPages(area, [first, other]));
    await _settle();
    expect(c.read(mapSelectionProvider).paged, isFalse);

    setPages(AreaPages(otherArea, [other, first]));
    await _settle();
    expect(c.read(mapSelectionProvider).rideIds, [9]);
  });
}
