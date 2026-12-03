import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/core/widgets/date_section_header.dart';
import 'package:retrail/core/widgets/selection_bar.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/repositories/data_providers.dart';
import 'package:retrail/data/repositories/saved_route_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/shared_route.dart';
import 'package:retrail/features/share_route/incoming_route_file.dart';
import 'package:retrail/features/share_route/saved_route_filter.dart';
import 'package:retrail/features/share_route/saved_route_filter_providers.dart';
import 'package:retrail/features/share_route/widgets/saved_routes_view.dart';
import 'package:retrail/l10n/app_localizations.dart';
import 'package:retrail/tracking/tracking_providers.dart';

import '../support/live_map_stub.dart';

SharedRoute _route(String title) => SharedRoute(
  title: title,
  activityType: null,
  points: [for (var i = 0; i < 30; i++) (lat: 48 + i * 1e-4, lng: 11)],
);

class _PickSource implements IncomingFileSource {
  var picks = 0;

  @override
  Stream<IncomingRouteFile> get files => const Stream.empty();

  @override
  Future<void> pickFile() async => picks++;

  @override
  Future<void> release() async {}
}

void main() {
  useStubLiveMap();
  late AppDatabase db;
  late SavedRouteRepository repo;
  late _PickSource source;

  setUpAll(() => initializeDateFormatting('en'));
  setUp(() {
    source = _PickSource();
    db = AppDatabase.memory();
    // Noon, local time: the same calendar day in every time zone of the host.
    repo = SavedRouteRepository(
      db.savedRouteDao,
      nowMs: () => DateTime(2026, 1, 1, 12).millisecondsSinceEpoch,
    );
  });
  tearDown(() => db.close());

  bool Function()? back;

  Future<void> pump(WidgetTester tester, {bool tracking = false}) async {
    tester.view.physicalSize = const Size(900, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          isTrackingProvider.overrideWithValue(tracking),
          incomingFileSourceProvider.overrideWithValue(source),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SavedRoutesView(onRegisterBackHandler: (h) => back = h),
          ),
        ),
      ),
    );
  }

  /// Unmounts the tree and lets the database streams and timers end, so the
  /// database can close.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  void viewTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      await unmount(tester);
    });
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  viewTest('no saved route: a hint says how to get one', (tester) async {
    await pump(tester);
    await settle(tester);
    expect(find.text('No saved routes yet.'), findsOneWidget);
  });

  viewTest('a short text says what this view holds, with and without routes', (
    tester,
  ) async {
    await pump(tester);
    await settle(tester);
    expect(
      find.textContaining('Routes shared by other riders'),
      findsOneWidget,
    );
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await settle(tester);
    expect(
      find.textContaining('Routes shared by other riders'),
      findsOneWidget,
    );
    expect(find.text('Loop'), findsOneWidget);
  });

  viewTest('a filter that matches nothing says so, not "no routes yet"', (
    tester,
  ) async {
    await pump(tester);
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await settle(tester);
    ProviderScope.containerOf(
      tester.element(find.byType(SavedRoutesView)),
    ).read(savedRouteFilterProvider.notifier).setQuery('zzz');
    await settle(tester);
    expect(find.text('Loop'), findsNothing);
    expect(find.text('No saved route matches the filter.'), findsOneWidget);
    expect(find.text('No saved routes yet.'), findsNothing);
  });

  viewTest('the distance order lists the routes without day headers', (
    tester,
  ) async {
    await pump(tester);
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await settle(tester);
    expect(find.byType(DateSectionHeader), findsOneWidget);
    ProviderScope.containerOf(
      tester.element(find.byType(SavedRoutesView)),
    ).read(savedRouteFilterProvider.notifier).setSort(SavedRouteSort.distance);
    await settle(tester);
    expect(find.text('Loop'), findsOneWidget);
    expect(find.byType(DateSectionHeader), findsNothing);
  });

  viewTest('the Import button opens the file picker, with and without routes', (
    tester,
  ) async {
    await pump(tester);
    await settle(tester);
    await tester.tap(find.text('Import GPX file'));
    await tester.pump();
    expect(source.picks, 1);
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await settle(tester);
    await tester.tap(find.text('Import GPX file'));
    await tester.pump();
    expect(source.picks, 2);
  });

  viewTest('saved routes are grouped by day, newest first, like History', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await repo.save(_route('First'), ActivityType.longboard);
      await repo.save(_route('Second'), ActivityType.ski);
    });
    await pump(tester);
    await settle(tester);
    expect(find.byType(DateSectionHeader), findsOneWidget);
    expect(find.text('January 1, 2026'), findsOneWidget);
    final first = tester.getTopLeft(find.text('First')).dy;
    final second = tester.getTopLeft(find.text('Second')).dy;
    expect(second, lessThan(first));
    expect(find.textContaining('Ski'), findsOneWidget);
    expect(find.textContaining('km'), findsNWidgets(2));
    // The time it was saved, not only the day.
    expect(find.textContaining(RegExp(r'\d{1,2}:\d{2}')), findsNWidgets(2));
  });

  viewTest('a long press starts a selection; the bar replaces the import', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await repo.save(_route('One'), ActivityType.ski);
      await repo.save(_route('Two'), ActivityType.ski);
      await repo.save(_route('Three'), ActivityType.ski);
    });
    await pump(tester);
    await settle(tester);
    expect(find.byType(SelectionBar), findsNothing);
    await tester.longPress(find.text('One'));
    await tester.pump();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Import GPX file'), findsNothing);
    // A tap now toggles instead of opening the preview.
    await tester.tap(find.text('Two'));
    await tester.pump();
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Follow route'), findsNothing);
    await tester.tap(find.text('Two'));
    await tester.pump();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(find.byType(SelectionBar), findsNothing);
    expect(find.text('Import GPX file'), findsOneWidget);
  });

  viewTest('back ends the selection and is not handled otherwise', (
    tester,
  ) async {
    await tester.runAsync(() => repo.save(_route('One'), ActivityType.ski));
    await pump(tester);
    await settle(tester);
    expect(back!(), isFalse);
    await tester.longPress(find.text('One'));
    await tester.pump();
    expect(find.byType(SelectionBar), findsOneWidget);
    expect(back!(), isTrue);
    await tester.pump();
    expect(find.byType(SelectionBar), findsNothing);
    expect(find.text('One'), findsOneWidget);
    expect(back!(), isFalse);
  });

  viewTest('delete asks first, then removes exactly the selected routes', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await repo.save(_route('One'), ActivityType.ski);
      await repo.save(_route('Two'), ActivityType.ski);
      await repo.save(_route('Three'), ActivityType.ski);
    });
    await pump(tester);
    await settle(tester);
    await tester.longPress(find.text('One'));
    await tester.pump();
    await tester.tap(find.text('Three'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    expect(find.text('Delete 2 saved routes?'), findsOneWidget);
    // Cancel keeps everything and the selection.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.byType(SelectionBar), findsNothing);
    expect(find.text('Two'), findsOneWidget);
    expect(find.text('One'), findsNothing);
    expect(find.text('Three'), findsNothing);
  });

  viewTest('select all selects every route, again selects none', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await repo.save(_route('One'), ActivityType.ski);
      await repo.save(_route('Two'), ActivityType.ski);
    });
    await pump(tester);
    await settle(tester);
    await tester.longPress(find.text('One'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.select_all));
    await tester.pump();
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.select_all));
    await tester.pump();
    expect(find.text('0 selected'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.delete))
          .onPressed,
      isNull,
    );
  });

  viewTest('a tap opens the preview with Follow and Delete, no Save', (
    tester,
  ) async {
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await pump(tester);
    await settle(tester);
    await tester.tap(find.text('Loop'));
    await settle(tester);
    expect(find.text('Follow route'), findsOneWidget);
    expect(find.text('Delete route'), findsOneWidget);
    expect(find.text('Save route'), findsNothing);
    expect(find.text('Already saved in your routes'), findsNothing);
  });

  viewTest('Delete asks first and removes the route', (tester) async {
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await pump(tester);
    await settle(tester);
    await tester.tap(find.text('Loop'));
    await settle(tester);
    await tester.tap(find.text('Delete route'));
    await settle(tester);
    expect(find.text('Delete saved route?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('No saved routes yet.'), findsOneWidget);
  });

  viewTest('Cancel in the delete question keeps the route', (tester) async {
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await pump(tester);
    await settle(tester);
    await tester.tap(find.text('Loop'));
    await settle(tester);
    await tester.tap(find.text('Delete route'));
    await settle(tester);
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    expect(find.text('Loop'), findsOneWidget);
  });

  viewTest('while recording, a saved route has no Follow button', (
    tester,
  ) async {
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await pump(tester, tracking: true);
    await settle(tester);
    await tester.tap(find.text('Loop'));
    await settle(tester);
    expect(find.text('Follow route'), findsNothing);
    expect(find.text('Delete route'), findsOneWidget);
  });

  viewTest('a route whose points are damaged says so', (tester) async {
    final saved = await tester.runAsync(
      () => repo.save(_route('Loop'), ActivityType.ski),
    );
    await tester.runAsync(
      () => db.customStatement(
        "UPDATE saved_routes SET points = x'0102' WHERE saved_route_id = ?",
        [saved!.id],
      ),
    );
    await pump(tester);
    await settle(tester);
    await tester.tap(find.text('Loop'));
    await settle(tester);
    expect(
      find.text("This saved route can't be read any more."),
      findsOneWidget,
    );
  });
}
