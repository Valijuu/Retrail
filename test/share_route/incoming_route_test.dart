import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/gpx/gpx_reader.dart';
import 'package:retrail/features/share_route/incoming_route_file.dart';
import 'package:retrail/features/share_route/incoming_route_listener.dart';
import 'package:retrail/features/share_route/read_incoming_route.dart';
import 'package:retrail/l10n/app_localizations.dart';
import 'package:retrail/tracking/tracking_providers.dart';

import '../support/live_map_stub.dart';

class _FakeSource implements IncomingFileSource {
  final controller = StreamController<IncomingRouteFile>.broadcast();
  var released = 0;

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
    test(
      'reads a route, deletes its cache copy and releases the file',
      () async {
        final source = _FakeSource();
        final file = write('a.gpx', utf8.encode(_gpx(5)));
        final read = await readIncomingRoute(
          IncomingRouteFile(path: file.path, isLocalCopy: true),
          source,
        );
        expect(read, isA<GpxRoute>());
        expect(file.existsSync(), isFalse);
        expect(source.released, 1);
      },
    );

    test('a file opened in place is never deleted', () async {
      final source = _FakeSource();
      final file = write('b.gpx', utf8.encode(_gpx(5)));
      await readIncomingRoute(
        IncomingRouteFile(path: file.path, isLocalCopy: false),
        source,
      );
      expect(file.existsSync(), isTrue);
      expect(source.released, 1);
    });

    test('a file that is not GPX is rejected and still cleaned up', () async {
      final source = _FakeSource();
      final file = write('c.gpx', [0x25, 0x50, 0x44, 0x46, 0xff, 0x00]);
      final read = await readIncomingRoute(
        IncomingRouteFile(path: file.path, isLocalCopy: true),
        source,
      );
      expect((read as GpxRejected).failure, GpxFailure.notGpx);
      expect(file.existsSync(), isFalse);
    });

    test('a missing file reads as not a GPX file', () async {
      final read = await readIncomingRoute(
        IncomingRouteFile(path: '${dir.path}/none.gpx', isLocalCopy: true),
        _FakeSource(),
      );
      expect((read as GpxRejected).failure, GpxFailure.notGpx);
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
          _FakeSource(),
        );
        expect((read as GpxRoute).route.title, '../../x');
      },
    );
  });

  group('IncomingRouteListener', () {
    Future<_FakeSource> pump(
      WidgetTester tester, {
      bool tracking = false,
    }) async {
      final source = _FakeSource();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            incomingFileSourceProvider.overrideWithValue(source),
            isTrackingProvider.overrideWithValue(tracking),
          ],
          child: MaterialApp(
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
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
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

    testWidgets('two files are shown one after the other', (tester) async {
      final source = await pump(tester);
      source.controller
        ..add(
          IncomingRouteFile(
            path: write('j.gpx', utf8.encode(_gpx(30, name: 'First'))).path,
            isLocalCopy: true,
          ),
        )
        ..add(
          IncomingRouteFile(
            path: write('k.gpx', utf8.encode(_gpx(30, name: 'Second'))).path,
            isLocalCopy: true,
          ),
        );
      await settle(tester);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
      await tester.tap(find.text('Close'));
      await settle(tester);
      expect(find.text('Second'), findsOneWidget);
    });
  });
}
