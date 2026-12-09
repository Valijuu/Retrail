import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/features/history/filter_sheet.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/db/followed_route.dart';
import 'package:retrail/features/history/history_providers.dart';
import 'package:retrail/features/history/route_group_providers.dart';
import 'package:retrail/features/history/widgets/route_picker_sheet.dart';
import 'package:retrail/core/widgets/filter_parts.dart';
import 'package:retrail/core/widgets/wheel_picker.dart';
import 'package:retrail/features/history/history_filter.dart';
import 'package:retrail/l10n/app_localizations.dart';

/// Standalone widget tests for [HistoryFilterSheet], its period row and the
/// period wheels (#203). Stubs [availableHistoryYearsProvider]
/// with a finite stream (Drift `.watch()` never closes — see the
/// established test rule).
void main() {
  late ProviderContainer container;

  tearDown(() => container.dispose());

  Future<void> pump(
    WidgetTester tester, {
    List<int> years = const [2024, 2023],
    List<FollowedRoute> routes = const [],
    bool forMap = false,
  }) async {
    container = ProviderContainer(
      overrides: [
        availableHistoryYearsProvider.overrideWith(
          (ref) => Stream.value(years),
        ),
        followedRoutesProvider.overrideWith((ref) => Stream.value(routes)),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: HistoryFilterSheet(forMap: forMap)),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('opened from the map it hides sort and activities', (
    tester,
  ) async {
    await pump(tester, forMap: true);
    expect(find.text('PERIOD'), findsOneWidget);
    expect(find.text('SORT BY'), findsNothing);
    expect(find.text('ACTIVITY TYPE'), findsNothing);
    expect(find.byType(FilterChip), findsNothing);
    expect(find.byType(Switch), findsOneWidget); // favourites stay
  });

  testWidgets('opened from the list it keeps sort and activities', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('SORT BY'), findsOneWidget);
    expect(find.text('ACTIVITY TYPE'), findsOneWidget);
  });

  testWidgets(
    'activity chips with a glyph draw no checkmark over it (issue #29)',
    (tester) async {
      await pump(tester);
      final glyphChips = tester
          .widgetList<FilterChip>(find.byType(FilterChip))
          .where((c) => c.avatar != null)
          .toList();
      expect(glyphChips, isNotEmpty);
      expect(glyphChips.every((c) => c.showCheckmark == false), isTrue);
    },
  );

  Future<void> openPeriod(WidgetTester tester) async {
    await tester.tap(find.byType(FilterRowButton).first);
    await tester.pumpAndSettle();
  }

  Future<void> turn(WidgetTester tester, int column, int rows) async {
    await tester.drag(
      find.byKey(WheelPicker.columnKey(column)),
      Offset(0, -WheelPicker.itemExtent * rows),
    );
    await tester.pumpAndSettle();
  }

  HistoryFilter filter() => container.read(historyFilterProvider);

  testWidgets('the period row says "All years" by default', (tester) async {
    await pump(tester);
    expect(find.text('PERIOD'), findsOneWidget);
    expect(find.text('All years'), findsOneWidget);
  });

  testWidgets('the period row names year and months', (tester) async {
    await pump(tester);
    final notifier = container.read(historyFilterProvider.notifier);
    notifier.setPeriod(year: 2023, monthFrom: 3, monthTo: 8);
    await tester.pump();
    expect(find.text('March – August 2023'), findsOneWidget);

    notifier.setPeriod(monthFrom: 6, monthTo: 6);
    await tester.pump();
    expect(find.text('June, every year'), findsOneWidget);
  });

  testWidgets('picking a period: year and To on the wheels, then Confirm', (
    tester,
  ) async {
    await pump(tester, years: const [2024, 2023]);
    await openPeriod(tester);

    // Year wheel: All, 2023, 2024, … → two rows down is 2024.
    await turn(tester, 1, 2);
    await tester.tap(find.text('To · 2024'));
    await tester.pumpAndSettle();
    await turn(tester, 0, -4); // December back to August
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(
      (filter().year, filter().monthFrom, filter().monthTo),
      (2024, null, 8),
    );
    expect(find.text('January – August 2024'), findsOneWidget);
  });

  testWidgets('turning From past To carries To along', (tester) async {
    await pump(tester);
    container
        .read(historyFilterProvider.notifier)
        .setPeriod(year: 2023, monthFrom: 3, monthTo: 8);
    await tester.pump();
    await openPeriod(tester);

    await turn(tester, 0, 7); // March to October
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect((filter().monthFrom, filter().monthTo), (10, 10));
  });

  testWidgets('Cancel leaves the filter as it was', (tester) async {
    await pump(tester);
    await openPeriod(tester);
    await turn(tester, 1, 1);
    await turn(tester, 0, 3);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(filter(), const HistoryFilter());
  });

  testWidgets('a confirmed period clears the fixed range from the statistics', (
    tester,
  ) async {
    await pump(tester);
    container
        .read(historyFilterProvider.notifier)
        .replace(const HistoryFilter(range: (0, 1000)));
    await tester.pump();
    await openPeriod(tester);
    await turn(tester, 0, 2);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(filter().range, isNull);
    expect(filter().monthFrom, 3);
  });

  testWidgets(
    'does not crash when the selected year is no longer in the available '
    'years (e.g. its rides were just bulk-deleted)',
    (tester) async {
      await pump(tester, years: const [2024, 2023]);
      container.read(historyFilterProvider.notifier).setPeriod(year: 2023);
      await tester.pump();
      container.updateOverrides([
        availableHistoryYearsProvider.overrideWith(
          (ref) => Stream.value(const [2024]),
        ),
        followedRoutesProvider.overrideWith((ref) => Stream.value(const [])),
      ]);
      await tester.pump();
      await openPeriod(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('From · 2023'), findsOneWidget);
    },
  );

  testWidgets('there is visible spacing between PERIOD and SORT BY', (
    tester,
  ) async {
    await pump(tester);

    final sortLabelTop = tester.getTopLeft(find.text('SORT BY')).dy;
    final periodBottom = tester
        .getBottomLeft(find.byType(FilterRowButton).first)
        .dy;

    expect(sortLabelTop - periodBottom, greaterThanOrEqualTo(20));
  });

  group('followed routes (Spec 20)', () {
    FollowedRoute route(int id, String title) => FollowedRoute(
      original: Ride(
        rideId: id,
        description: title,
        date: 1718193600000,
        isFavorite: false,
        hasRoute: false,
      ),
      rideCount: 2,
      lastRiddenMs: 1718193600000,
    );
    final routes = [
      route(1, 'Hausrunde'),
      route(2, 'Rheinufer'),
      route(3, 'Stadt'),
    ];

    testWidgets('no followed routes: no section', (tester) async {
      await pump(tester);
      expect(find.text('FOLLOWED ROUTES'), findsNothing);
    });

    testWidgets('unfiltered, the row says all routes', (tester) async {
      await pump(tester, routes: routes);
      expect(find.text('FOLLOWED ROUTES'), findsOneWidget);
      expect(find.text('All routes'), findsOneWidget);
    });

    testWidgets('up to two chosen routes are named', (tester) async {
      await pump(tester, routes: routes);
      container.read(historyFilterProvider.notifier).setRouteIds({1, 2});
      await tester.pump();
      expect(find.text('Hausrunde, Rheinufer'), findsOneWidget);
    });

    testWidgets('more chosen routes are counted', (tester) async {
      await pump(tester, routes: routes);
      container.read(historyFilterProvider.notifier).setRouteIds({1, 2, 3});
      await tester.pump();
      expect(find.text('3 routes'), findsOneWidget);
    });

    testWidgets('tapping the row opens the route picker', (tester) async {
      await pump(tester, routes: routes);
      await tester.ensureVisible(find.text('All routes'));
      await tester.tap(find.text('All routes'));
      await tester.pumpAndSettle();
      expect(find.byType(RoutePickerSheet), findsOneWidget);
    });
  });
}
