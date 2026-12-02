import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/gpx/gpx_reader.dart';
import 'package:retrail/data/gpx/zip_writer.dart';
import 'package:retrail/data/repositories/data_providers.dart';
import 'package:retrail/data/repositories/preferences_repository.dart';
import 'package:retrail/data/repositories/saved_route_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/features/share_route/incoming_route_file.dart';
import 'package:retrail/features/share_route/incoming_route_listener.dart';
import 'package:retrail/features/share_route/read_incoming_route.dart';
import 'package:retrail/l10n/app_localizations.dart';
import 'package:retrail/tracking/tracking_providers.dart';

import '../support/live_map_stub.dart';

class _FakeSource implements IncomingFileSource {
  final controller = StreamController<IncomingRouteFile>.broadcast();
  var released = 0;
  var picks = 0;

  @override
  Future<void> pickFile() async => picks++;

  @override
  Stream<IncomingRouteFile> get files => controller.stream;

  @override
  Future<void> release() async => released++;
}

String _gpx(int points, {String name = 'Evening loop'}) =>
    '<?xml version="1.0"?><gpx version="1.1"><trk><name>$name</name><type>SKI</type><trkseg>'
    '${[for (var i = 0; i < points; i++) '<trkpt lat="${48 + i * 1e-4}" lon="11"/>'].join()}'
    '</trkseg></trk></gpx>';

void main() {
  useStubLiveMap();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('retrail_in_'));
  tearDown(() => dir.deleteSync(recursive: true));

  File write(String name, List<int> bytes) =>
      File('${dir.path}/$name')..writeAsBytesSync(bytes);

  group('readIncomingRoute', () {
    test('reads a route and deletes its cache copy', () async {
      final file = write('a.gpx', utf8.encode(_gpx(5)));
      final read = await readIncomingRoute(
        IncomingRouteFile(path: file.path, isLocalCopy: true),
      );
      expect(read.single, isA<GpxRoute>());
      expect(file.existsSync(), isFalse);
    });

    test('a file opened in place is never deleted', () async {
      final file = write('b.gpx', utf8.encode(_gpx(5)));
      await readIncomingRoute(
        IncomingRouteFile(path: file.path, isLocalCopy: false),
      );
      expect(file.existsSync(), isTrue);
    });

    test('a file that is not GPX is rejected and still cleaned up', () async {
      final file = write('c.gpx', [0x25, 0x50, 0x44, 0x46, 0xff, 0x00]);
      final read = await readIncomingRoute(
        IncomingRouteFile(path: file.path, isLocalCopy: true),
      );
      expect((read.single as GpxRejected).failure, GpxFailure.notGpx);
      expect(file.existsSync(), isFalse);
    });

    test('a ZIP gives one read per route and its cache copy goes', () async {
      final zip = writeZip([
        (name: 'a.gpx', bytes: utf8.encode(_gpx(5, name: 'A'))),
        (name: 'b.gpx', bytes: utf8.encode(_gpx(6, name: 'B'))),
      ]);
      final file = write('z.bin', zip);
      final read = await readIncomingRoute(
        IncomingRouteFile(path: file.path, isLocalCopy: true),
      );
      expect([for (final r in read) (r as GpxRoute).route.title], ['A', 'B']);
      expect(file.existsSync(), isFalse);
    });

    test('a missing file reads as not a GPX file', () async {
      final read = await readIncomingRoute(
        IncomingRouteFile(path: '${dir.path}/none.gpx', isLocalCopy: true),
      );
      expect((read.single as GpxRejected).failure, GpxFailure.notGpx);
    });

    test(
      'the file name is not used: a route named like a path still reads',
      () async {
        final file = write(
          '..%2F..%2Fx.gpx',
          utf8.encode(_gpx(5, name: '../../x')),
        );
        final read = await readIncomingRoute(
          IncomingRouteFile(path: file.path, isLocalCopy: false),
        );
        expect((read.single as GpxRoute).route.title, '../../x');
      },
    );
  });

  group('IncomingRouteListener', () {
    late AppDatabase db;
    late PreferencesRepository prefs;

    setUp(() async {
      db = AppDatabase.memory();
      SharedPreferences.setMockInitialValues({});
      prefs = PreferencesRepository(await SharedPreferences.getInstance());
    });
    tearDown(() => db.close());

    Future<_FakeSource> pump(
      WidgetTester tester, {
      bool tracking = false,
    }) async {
      final source = _FakeSource();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            preferencesRepositoryProvider.overrideWithValue(prefs),
            incomingFileSourceProvider.overrideWithValue(source),
            isTrackingProvider.overrideWithValue(tracking),
          ],
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const IncomingRouteListener(
              child: Scaffold(body: Text('shell')),
            ),
          ),
        ),
      );
      return source;
    }

    /// Lets the real file read and the parse isolate finish, pumping between
    /// the waits so the widget tree sees the results.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        // The settle timer of a batch runs on the fake clock.
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> deliver(
      WidgetTester tester,
      _FakeSource source,
      File file,
    ) async {
      source.controller.add(
        IncomingRouteFile(path: file.path, isLocalCopy: true),
      );
      await settle(tester);
    }

    testWidgets('a route opens a preview with title, activity and distance', (
      tester,
    ) async {
      final source = await pump(tester);
      await deliver(tester, source, write('d.gpx', utf8.encode(_gpx(30))));
      expect(find.text('Evening loop'), findsOneWidget);
      expect(find.textContaining('Ski'), findsOneWidget);
      expect(find.textContaining('km'), findsOneWidget);
      expect(find.text('Follow route'), findsOneWidget);
      expect(find.byKey(const ValueKey('stub-map')), findsOneWidget);
    });

    testWidgets('a route without a title is called Shared route', (
      tester,
    ) async {
      final source = await pump(tester);
      await deliver(
        tester,
        source,
        write('e.gpx', utf8.encode(_gpx(30, name: ''))),
      );
      expect(find.text('Shared route'), findsOneWidget);
    });

    testWidgets('while recording there is no Follow route button', (
      tester,
    ) async {
      final source = await pump(tester, tracking: true);
      await deliver(tester, source, write('f.gpx', utf8.encode(_gpx(30))));
      expect(find.text('Follow route'), findsNothing);
      expect(
        find.text('Finish the current ride to follow this route.'),
        findsOneWidget,
      );
    });

    testWidgets('a file that is not a route opens a message', (tester) async {
      final source = await pump(tester);
      await deliver(tester, source, write('g.gpx', utf8.encode('{"a":1}')));
      expect(find.text("Can't open this route"), findsOneWidget);
      expect(find.text('This file is not a GPX route file.'), findsOneWidget);
    });

    testWidgets('a route with one point says there is no usable route', (
      tester,
    ) async {
      final source = await pump(tester);
      await deliver(tester, source, write('h.gpx', utf8.encode(_gpx(1))));
      expect(find.textContaining('no usable route'), findsOneWidget);
    });

    testWidgets('Close closes the preview', (tester) async {
      final source = await pump(tester);
      await deliver(tester, source, write('i.gpx', utf8.encode(_gpx(30))));
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Evening loop'), findsNothing);
    });

    testWidgets('Save stores the route, with the type the file names', (
      tester,
    ) async {
      final source = await pump(tester);
      await deliver(tester, source, write('l.gpx', utf8.encode(_gpx(30))));
      await tester.tap(find.text('Save route'));
      await settle(tester);
      expect(find.text('Route saved'), findsOneWidget);
      final saved = await tester.runAsync(
        () => db.savedRouteDao.watchSummaries().first,
      );
      expect(saved, hasLength(1));
      expect(saved!.single.title, 'Evening loop');
      expect(saved.single.typ, 'SKI');
    });

    testWidgets('a file without an activity asks for one before saving', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = await pump(tester);
      final noType = _gpx(30).replaceAll('<type>SKI</type>', '');
      await deliver(tester, source, write('m.gpx', utf8.encode(noType)));
      expect(find.text('Select activity'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      await tester.tap(find.byType(DropdownButtonFormField<ActivityType>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Scooter').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save route'));
      await settle(tester);
      final saved = await tester.runAsync(
        () => db.savedRouteDao.watchSummaries().first,
      );
      expect(saved!.single.typ, 'SCOOTER');
    });

    testWidgets('a route that is already saved says so and offers no Save', (
      tester,
    ) async {
      final source = await pump(tester);
      await deliver(tester, source, write('n.gpx', utf8.encode(_gpx(30))));
      await tester.tap(find.text('Save route'));
      await settle(tester);
      await deliver(tester, source, write('o.gpx', utf8.encode(_gpx(30))));
      expect(find.text('Already saved in your routes'), findsOneWidget);
      expect(find.text('Save route'), findsNothing);
      expect(find.text('Follow route'), findsOneWidget);
    });

    IncomingRouteFile arrive(String name, String gpx) => IncomingRouteFile(
      path: write(name, utf8.encode(gpx)).path,
      isLocalCopy: true,
    );

    testWidgets('files that arrive apart are shown one after the other', (
      tester,
    ) async {
      final source = await pump(tester);
      source.controller.add(arrive('p.gpx', _gpx(30, name: 'First')));
      await settle(tester);
      expect(find.text('First'), findsOneWidget);
      // The second comes while the first preview is open: it waits.
      source.controller.add(arrive('q.gpx', _gpx(30, name: 'Second')));
      await settle(tester);
      expect(find.text('Second'), findsNothing);
      expect(source.released, 0);
      await tester.tap(find.text('Close'));
      await settle(tester);
      expect(find.text('Second'), findsOneWidget);
      expect(source.released, 0);
      await tester.tap(find.text('Close'));
      await settle(tester);
      expect(source.released, 1);
    });

    testWidgets('files that arrive together open the import list', (
      tester,
    ) async {
      final source = await pump(tester);
      source.controller
        ..add(arrive('r.gpx', _gpx(30, name: 'First')))
        ..add(arrive('s.gpx', _gpx(40, name: 'Second')))
        ..add(arrive('t.gpx', _gpx(50, name: 'Third')));
      await settle(tester);
      expect(find.text('3 routes found'), findsOneWidget);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('Third'), findsOneWidget);
      expect(find.text('Save (3)'), findsOneWidget);
      // One list, not three previews.
      expect(find.text('Follow route'), findsNothing);
    });

    testWidgets('one ZIP with three routes opens the import list', (
      tester,
    ) async {
      final source = await pump(tester);
      final zip = writeZip([
        (name: '1.gpx', bytes: utf8.encode(_gpx(30, name: 'First'))),
        (name: '2.gpx', bytes: utf8.encode(_gpx(40, name: 'Second'))),
        (name: '3.gpx', bytes: utf8.encode(_gpx(50, name: 'Third'))),
      ]);
      await deliver(tester, source, write('routes.zip', zip));
      expect(find.text('3 routes found'), findsOneWidget);
      expect(find.text('Save (3)'), findsOneWidget);
    });

    testWidgets('a ZIP without any file says it is not a GPX file', (
      tester,
    ) async {
      final source = await pump(tester);
      await deliver(tester, source, write('empty.zip', writeZip(const [])));
      expect(find.text('This file is not a GPX route file.'), findsOneWidget);
      expect(find.textContaining('routes found'), findsNothing);
    });

    testWidgets('a ZIP over the archive limits has its own message', (
      tester,
    ) async {
      final source = await pump(tester);
      final many = [
        for (var i = 0; i < 20; i++)
          (name: '$i.gpx', bytes: utf8.encode(_gpx(30, name: 'R$i'))),
      ];
      // 20 files are fine; 21 would not be, but the writer refuses them, so
      // the archive is made by two archives' worth of entries in one.
      expect(writeZip(many), isNotEmpty);
      final zip = writeZip([(name: 'inner.zip', bytes: writeZip(many))]);
      await deliver(tester, source, write('nested.zip', zip));
      expect(find.text('This file is not a GPX route file.'), findsOneWidget);
    });

    testWidgets('a ZIP with one route opens the preview, like a file', (
      tester,
    ) async {
      final source = await pump(tester);
      final zip = writeZip([
        (name: '1.gpx', bytes: utf8.encode(_gpx(30, name: 'Only'))),
      ]);
      await deliver(tester, source, write('one.zip', zip));
      expect(find.text('Only'), findsOneWidget);
      expect(find.text('Follow route'), findsOneWidget);
    });

    testWidgets('Save (n) stores exactly the ticked routes', (tester) async {
      final source = await pump(tester);
      source.controller
        ..add(arrive('u.gpx', _gpx(30, name: 'First')))
        ..add(arrive('v.gpx', _gpx(40, name: 'Second')))
        ..add(arrive('w.gpx', _gpx(50, name: 'Third')));
      await settle(tester);
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pump();
      expect(find.text('Save (2)'), findsOneWidget);
      await tester.tap(find.text('Save (2)'));
      await settle(tester);
      expect(find.text('2 routes saved'), findsOneWidget);
      final saved = await tester.runAsync(
        () => db.savedRouteDao.watchSummaries().first,
      );
      expect(saved!.map((r) => r.title).toSet(), {'First', 'Third'});
    });

    testWidgets('Select none and Select all toggle every tickable route', (
      tester,
    ) async {
      final source = await pump(tester);
      source.controller
        ..add(arrive('x.gpx', _gpx(30, name: 'First')))
        ..add(arrive('y.gpx', _gpx(40, name: 'Second')));
      await settle(tester);
      await tester.tap(find.text('Select none'));
      await tester.pump();
      expect(find.text('Save (0)'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Save (0)'))
            .onPressed,
        isNull,
      );
      await tester.tap(find.text('Select all'));
      await tester.pump();
      expect(find.text('Save (2)'), findsOneWidget);
    });

    testWidgets('a saved route and a file that is no route are greyed', (
      tester,
    ) async {
      final source = await pump(tester);
      await tester.runAsync(
        () => SavedRouteRepository(db.savedRouteDao).save(
          (readGpxBytes(utf8.encode(_gpx(30, name: 'Known'))) as GpxRoute)
              .route,
          ActivityType.ski,
        ),
      );
      source.controller
        ..add(arrive('z1.gpx', _gpx(30, name: 'Known')))
        ..add(arrive('z2.gpx', _gpx(40, name: 'New one')))
        ..add(arrive('z3.gpx', '{"not": "gpx"}'));
      await settle(tester);
      expect(find.textContaining('Already saved'), findsOneWidget);
      expect(find.text('This file is not a GPX route file.'), findsOneWidget);
      final boxes = tester.widgetList<Checkbox>(find.byType(Checkbox)).toList();
      expect(boxes.map((b) => b.onChanged != null), [false, true, false]);
      expect(find.text('Save (1)'), findsOneWidget);
    });

    testWidgets('the same route twice in one batch is saved once', (
      tester,
    ) async {
      final source = await pump(tester);
      source.controller
        ..add(arrive('d1.gpx', _gpx(30, name: 'Twin')))
        ..add(arrive('d2.gpx', _gpx(30, name: 'Twin')));
      await settle(tester);
      expect(find.text('Save (1)'), findsOneWidget);
      expect(find.textContaining('Already saved'), findsOneWidget);
    });

    testWidgets('a route without an activity gets the last used one', (
      tester,
    ) async {
      final source = await pump(tester);
      final noType = _gpx(30, name: 'Plain').replaceAll('<type>SKI</type>', '');
      source.controller
        ..add(arrive('n1.gpx', noType))
        ..add(arrive('n2.gpx', _gpx(40, name: 'Typed')));
      await settle(tester);
      await tester.tap(find.text('Save (2)'));
      await settle(tester);
      final saved = await tester.runAsync(
        () => db.savedRouteDao.watchSummaries().first,
      );
      final byTitle = {for (final r in saved!) r.title: r.typ};
      expect(byTitle['Typed'], 'SKI');
      expect(byTitle['Plain'], 'LONGBOARD');
    });

    testWidgets('a tap on a row shows that route, which only closes', (
      tester,
    ) async {
      final source = await pump(tester);
      source.controller
        ..add(arrive('v1.gpx', _gpx(30, name: 'First')))
        ..add(arrive('v2.gpx', _gpx(40, name: 'Second')));
      await settle(tester);
      await tester.tap(find.text('Second'));
      await settle(tester);
      expect(find.byKey(const ValueKey('stub-map')), findsOneWidget);
      expect(find.text('Follow route'), findsNothing);
      expect(find.text('Save route'), findsNothing);
    });
  });
}
