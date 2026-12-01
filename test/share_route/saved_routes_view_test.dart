import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/repositories/data_providers.dart';
import 'package:retrail/data/repositories/saved_route_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/shared_route.dart';
import 'package:retrail/features/share_route/incoming_route_file.dart';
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
          home: const Scaffold(body: SavedRoutesView()),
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
    expect(find.textContaining('No saved routes yet'), findsOneWidget);
  });

  viewTest('a short text says what this view holds, with and without routes', (
    tester,
  ) async {
    await pump(tester);
    await settle(tester);
    expect(
      find.textContaining('Routes that other riders shared'),
      findsOneWidget,
    );
    await tester.runAsync(() => repo.save(_route('Loop'), ActivityType.ski));
    await settle(tester);
    expect(
      find.textContaining('Routes that other riders shared'),
      findsOneWidget,
    );
    expect(find.text('Loop'), findsOneWidget);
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

  viewTest('saved routes list newest first with type, distance and date', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await repo.save(_route('First'), ActivityType.longboard);
      await repo.save(_route('Second'), ActivityType.ski);
    });
    await pump(tester);
    await settle(tester);
    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title as Text).data);
    expect(titles, ['Second', 'First']);
    expect(find.textContaining('Ski'), findsOneWidget);
    expect(find.textContaining('km'), findsNWidgets(2));
    expect(find.textContaining('1/1/2026'), findsNWidgets(2));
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
    expect(find.textContaining('No saved routes yet'), findsOneWidget);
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
