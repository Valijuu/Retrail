import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/theme/app_colors.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/db/ride_with_trackpoints.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/ride_stats.dart';
import 'package:retrail/features/history/edit_ride_sheet.dart';
import 'package:retrail/features/history/ride_detail_dialog.dart';
import 'package:retrail/features/onboarding/activity_type_ui.dart';
import 'package:retrail/l10n/app_localizations.dart';
import 'package:retrail/map/live_map.dart';
import 'package:retrail/map/map_attribution.dart';

import '../support/live_map_stub.dart';

Widget _host(
  Widget child, {
  Locale? locale,
  Brightness brightness = Brightness.light,
}) => MaterialApp(
  locale: locale,
  theme: buildTheme(brightness),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

Ride _ride() => const Ride(
  rideId: 1,
  description: 'Morning roll',
  typ: 'LONGBOARD',
  startTime: 0,
  endTime: 600000,
  date: 1718193600000,
  comment: 'felt great',
  isFavorite: false,
  favoritedAt: null,
  hasRoute: false,
);

void main() {
  useStubLiveMap();

  group('EditRideSheet', () {
    testWidgets('renders and Save fires with entered values', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      String? savedTitle;
      ActivityType? savedType;
      await tester.pumpWidget(
        _host(
          EditRideSheet(
            initialDescription: 'Old title',
            initialType: ActivityType.longboard,
            onDismiss: () {},
            onSave: (t, c, type, _) {
              savedTitle = t;
              savedType = type;
            },
          ),
        ),
      );
      expect(find.text('Edit ride'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'New title');
      // Toggle the longboard chip off (selected → null).
      await tester.tap(find.text('Longboard'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      expect(savedTitle, 'New title');
      expect(savedType, isNull);
    });

    // Issue #76: favorite an older ride without hunting for the card heart.
    testWidgets('favorite toggle starts from the ride and is saved', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool? savedFavorite;
      await tester.pumpWidget(
        _host(
          EditRideSheet(
            initialFavorite: true,
            onDismiss: () {},
            onSave: (_, _, _, favorite) => savedFavorite = favorite,
          ),
        ),
      );
      expect(find.byIcon(Icons.favorite), findsOneWidget);

      await tester.tap(find.byIcon(Icons.favorite));
      await tester.pump();
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      expect(savedFavorite, isFalse);
    });

    testWidgets(
      'activity chips draw no checkmark over their glyph (issue #29) — '
      'selection shows through the chip fill instead',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _host(
            EditRideSheet(
              initialType: ActivityType.skateboard,
              onDismiss: () {},
              onSave: (_, _, _, _) {},
            ),
          ),
        );

        final chips = tester.widgetList<FilterChip>(find.byType(FilterChip));
        expect(chips, hasLength(ActivityType.values.length));
        expect(chips.every((c) => c.showCheckmark == false), isTrue);
      },
    );
  });

  group('every activity type (#94)', () {
    testWidgets('the detail dialog shows its label', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final l10n = lookupAppLocalizations(const Locale('en'));
      for (final type in ActivityType.values) {
        await tester.pumpWidget(
          _host(
            RideDetailDialog(
              rwt: RideWithTrackpoints(
                ride: _ride().copyWith(typ: Value(type.id)),
                trackpoints: const [],
              ),
              stats: const RideStats(
                durationMs: 600000,
                distanceMetres: 4200,
                maxSpeedKmh: 22,
                avgSpeedKmh: 15,
              ),
              onDismiss: () {},
            ),
          ),
        );
        expect(find.text(type.label(l10n)), findsOneWidget, reason: type.id);
      }
    });

    testWidgets('the edit sheet preselects it', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final l10n = lookupAppLocalizations(const Locale('en'));
      for (final type in ActivityType.values) {
        await tester.pumpWidget(
          _host(
            // A new key per type: the sheet reads initialType only once.
            EditRideSheet(
              key: ValueKey(type),
              initialType: type,
              onDismiss: () {},
              onSave: (_, _, _, _) {},
            ),
          ),
        );
        final selected = tester
            .widgetList<FilterChip>(find.byType(FilterChip))
            .where((chip) => chip.selected)
            .toList();
        expect(selected, hasLength(1), reason: type.id);
        expect(
          find.descendant(
            of: find.byWidget(selected.single),
            matching: find.text(type.label(l10n)),
          ),
          findsOneWidget,
          reason: type.id,
        );
      }
    });
  });

  group('RideDetailDialog elevation (#97)', () {
    Future<void> pumpDetail(WidgetTester tester, Ride ride) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(ride: ride, trackpoints: const []),
            stats: const RideStats(
              durationMs: 600000,
              distanceMetres: 4200,
              maxSpeedKmh: 22,
              avgSpeedKmh: 15,
            ),
            onDismiss: () {},
          ),
        ),
      );
    }

    testWidgets('shows both totals', (tester) async {
      await pumpDetail(
        tester,
        _ride().copyWith(
          ascentM: const Value(123.4),
          descentM: const Value(98),
        ),
      );
      expect(find.text('Ascent'), findsOneWidget);
      expect(find.text('123 m'), findsOneWidget);
      expect(find.text('Descent'), findsOneWidget);
      expect(find.text('98 m'), findsOneWidget);
    });

    testWidgets('a ride without elevation shows neither, never 0 m', (
      tester,
    ) async {
      await pumpDetail(tester, _ride());
      expect(find.text('Ascent'), findsNothing);
      expect(find.text('Descent'), findsNothing);
      expect(find.text('0 m'), findsNothing);
    });

    testWidgets('a ski ride with lifts shows lift time and lift rides (#196)', (
      tester,
    ) async {
      await pumpDetail(
        tester,
        _ride().copyWith(
          typ: const Value('SKI'),
          liftMs: const Value(1500000),
          liftCount: const Value(4),
        ),
      );
      expect(find.text('Lift time'), findsOneWidget);
      expect(find.text('25:00'), findsOneWidget);
      expect(find.text('Lift rides'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('a ride without lift data shows no lift rows (#196)', (
      tester,
    ) async {
      await pumpDetail(tester, _ride().copyWith(typ: const Value('SKI')));
      expect(find.text('Lift time'), findsNothing);
      expect(find.text('Lift rides'), findsNothing);
    });

    testWidgets('a flat ride with data shows 0 m for both', (tester) async {
      await pumpDetail(
        tester,
        _ride().copyWith(ascentM: const Value(0), descentM: const Value(0)),
      );
      expect(find.text('0 m'), findsNWidgets(2));
    });
  });

  group('RideDetailDialog', () {
    testWidgets('shows stats and the no-route placeholder when empty', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var dismissed = false;
      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(ride: _ride(), trackpoints: const []),
            stats: const RideStats(
              durationMs: 600000,
              distanceMetres: 4200,
              maxSpeedKmh: 22,
              avgSpeedKmh: 15,
            ),
            onDismiss: () => dismissed = true,
          ),
        ),
      );

      expect(find.text('No route'), findsOneWidget); // empty trackpoints
      expect(find.text('4.20 km'), findsOneWidget);
      expect(find.text('22.0 km/h'), findsOneWidget); // top speed
      expect(find.text('15.0 km/h'), findsOneWidget); // avg speed
      expect(find.text('felt great'), findsOneWidget);

      await tester.tap(find.text('Close'));
      expect(dismissed, isTrue);
    });

    testWidgets(
      'the activity row wraps instead of overflowing at 320 px, text scale '
      '2.0, German (issue #46)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _host(
            Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(2.0)),
                child: RideDetailDialog(
                  rwt: RideWithTrackpoints(
                    ride: _ride(),
                    trackpoints: const [],
                  ),
                  // Single-digit speeds: with the Ahem test font (1 em per glyph)
                  // a "22,0 km/h" value alone is wider than the dialog, which
                  // real fonts are not.
                  stats: const RideStats(
                    durationMs: 600000,
                    distanceMetres: 4200,
                    maxSpeedKmh: 9,
                    avgSpeedKmh: 5,
                  ),
                  onDismiss: () {},
                ),
              ),
            ),
            locale: const Locale('de'),
          ),
        );

        expect(find.text('Longboard'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'on a small screen (iPhone 8) the Close button stays visible and '
      'tappable',
      (tester) async {
        tester.view.physicalSize = const Size(375, 667);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        var dismissed = false;
        await tester.pumpWidget(
          _host(
            RideDetailDialog(
              rwt: RideWithTrackpoints(
                ride: _ride().copyWith(
                  comment: const Value(
                    'Lange Runde am Rhein entlang, erst '
                    'Rückenwind, dann Gegenwind, zweimal Pause am Kiosk.',
                  ),
                ),
                trackpoints: const [
                  Trackpoint(
                    isLift: false,
                    trackpointId: 0,
                    rideId: 1,
                    latitude: 52.0,
                    longitude: 13.0,
                    timestamp: 0,
                  ),
                  Trackpoint(
                    isLift: false,
                    trackpointId: 1,
                    rideId: 1,
                    latitude: 52.02,
                    longitude: 13.0,
                    timestamp: 1,
                  ),
                ],
              ),
              stats: const RideStats(
                durationMs: 600000,
                distanceMetres: 4200,
                maxSpeedKmh: 22,
                avgSpeedKmh: 15,
              ),
              onDismiss: () => dismissed = true,
            ),
            locale: const Locale('de'),
          ),
        );

        final close = find.text('Schließen');
        expect(close, findsOneWidget);
        final rect = tester.getRect(close);
        expect(
          rect.bottom,
          lessThanOrEqualTo(667),
          reason: 'Close must not be pushed below the screen',
        );
        await tester.tap(close);
        expect(dismissed, isTrue);
      },
    );

    testWidgets('frames the whole route (fitBounds) instead of the endpoint', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(
              ride: _ride(),
              trackpoints: const [
                Trackpoint(
                  isLift: false,
                  trackpointId: 0,
                  rideId: 1,
                  latitude: 52.0,
                  longitude: 13.0,
                  timestamp: 0,
                ),
                Trackpoint(
                  isLift: false,
                  trackpointId: 1,
                  rideId: 1,
                  latitude: 52.02,
                  longitude: 13.0,
                  timestamp: 1,
                ),
              ],
            ),
            stats: const RideStats(
              durationMs: 600000,
              distanceMetres: 4200,
              maxSpeedKmh: 22,
              avgSpeedKmh: 15,
            ),
            onDismiss: () {},
          ),
        ),
      );

      final map = tester.widget<LiveMap>(find.byType(LiveMap));
      expect(
        map.fitBounds,
        isTrue,
      ); // whole route, not centred on the last point
    });

    testWidgets('Follow route button shows with a route and fires', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var followed = false;
      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(
              ride: _ride(),
              trackpoints: const [
                Trackpoint(
                  isLift: false,
                  trackpointId: 0,
                  rideId: 1,
                  latitude: 48.0,
                  longitude: 11.0,
                  timestamp: 0,
                ),
                Trackpoint(
                  isLift: false,
                  trackpointId: 1,
                  rideId: 1,
                  latitude: 48.001,
                  longitude: 11.0,
                  timestamp: 1,
                ),
              ],
            ),
            stats: const RideStats(
              durationMs: 1,
              distanceMetres: 1,
              maxSpeedKmh: 1,
              avgSpeedKmh: 1,
            ),
            onDismiss: () {},
            onFollowRoute: () => followed = true,
          ),
        ),
      );
      final button = find.widgetWithText(FilledButton, 'Follow route');
      expect(button, findsOneWidget);
      await tester.tap(button);
      expect(followed, isTrue);
      await tester.tap(find.byIcon(Icons.fullscreen));
      await tester.pumpAndSettle();
      expect(find.text('Follow route'), findsNothing);
    });

    for (final (name, n, cb) in [
      ('no callback', 2, false),
      ('no points', 0, true),
    ]) {
      testWidgets('no Follow route button: $name', (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _host(
            RideDetailDialog(
              rwt: RideWithTrackpoints(
                ride: _ride(),
                trackpoints: [
                  for (var i = 0; i < n; i++)
                    Trackpoint(
                      isLift: false,
                      trackpointId: i,
                      rideId: 1,
                      latitude: 48.0 + i * 0.001,
                      longitude: 11.0,
                      timestamp: i,
                    ),
                ],
              ),
              stats: const RideStats(
                durationMs: 1,
                distanceMetres: 1,
                maxSpeedKmh: 1,
                avgSpeedKmh: 1,
              ),
              onDismiss: () {},
              onFollowRoute: cb ? () {} : null,
            ),
          ),
        );
        expect(find.text('Follow route'), findsNothing);
      });
    }

    testWidgets('one trackpoint + callback: Follow route button shown', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(
              ride: _ride(),
              trackpoints: const [
                Trackpoint(
                  isLift: false,
                  trackpointId: 0,
                  rideId: 1,
                  latitude: 48.0,
                  longitude: 11.0,
                  timestamp: 0,
                ),
              ],
            ),
            stats: const RideStats(
              durationMs: 1,
              distanceMetres: 0,
              maxSpeedKmh: 1,
              avgSpeedKmh: 1,
            ),
            onDismiss: () {},
            onFollowRoute: () {},
          ),
        ),
      );
      expect(find.widgetWithText(FilledButton, 'Follow route'), findsOneWidget);
    });

    for (final (label, size, locale, text) in [
      ('en 600x900', const Size(600, 900), const Locale('en'), 'Follow route'),
      (
        'de 375x667',
        const Size(375, 667),
        const Locale('de'),
        'Strecke nachfahren',
      ),
    ]) {
      testWidgets('Follow route label is not truncated ($label)', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _host(
            RideDetailDialog(
              rwt: RideWithTrackpoints(
                ride: _ride(),
                trackpoints: const [
                  Trackpoint(
                    isLift: false,
                    trackpointId: 0,
                    rideId: 1,
                    latitude: 48.0,
                    longitude: 11.0,
                    timestamp: 0,
                  ),
                  Trackpoint(
                    isLift: false,
                    trackpointId: 1,
                    rideId: 1,
                    latitude: 48.001,
                    longitude: 11.0,
                    timestamp: 1,
                  ),
                ],
              ),
              stats: const RideStats(
                durationMs: 1,
                distanceMetres: 1,
                maxSpeedKmh: 1,
                avgSpeedKmh: 1,
              ),
              onDismiss: () {},
              onFollowRoute: () {},
            ),
            locale: locale,
          ),
        );
        expect(find.text(text), findsOneWidget);
        expect(
          tester
              .renderObject<RenderParagraph>(find.text(text))
              .didExceedMaxLines,
          isFalse,
        );
      });
    }

    testWidgets('no Follow route button without a route or callback', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(ride: _ride(), trackpoints: const []),
            stats: const RideStats(
              durationMs: 1,
              distanceMetres: 1,
              maxSpeedKmh: 1,
              avgSpeedKmh: 1,
            ),
            onDismiss: () {},
            onFollowRoute: () {},
          ),
        ),
      );
      expect(find.text('Follow route'), findsNothing);
    });

    testWidgets('the map credits its tiles, tappable, in the dialog and '
        'in fullscreen', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(
              ride: _ride(),
              trackpoints: const [
                Trackpoint(
                  isLift: false,
                  trackpointId: 0,
                  rideId: 1,
                  latitude: 52.0,
                  longitude: 13.0,
                  timestamp: 0,
                ),
                Trackpoint(
                  isLift: false,
                  trackpointId: 1,
                  rideId: 1,
                  latitude: 52.02,
                  longitude: 13.0,
                  timestamp: 1,
                ),
              ],
            ),
            stats: const RideStats(
              durationMs: 1,
              distanceMetres: 1,
              maxSpeedKmh: 1,
              avgSpeedKmh: 1,
            ),
            onDismiss: () {},
          ),
        ),
      );
      final credit = tester.widget<MapAttribution>(find.byType(MapAttribution));
      expect(credit.onOpen, isNotNull);

      await tester.tap(find.byIcon(Icons.fullscreen));
      await tester.pump();
      final fullscreenCredit = tester.widget<MapAttribution>(
        find.byType(MapAttribution),
      );
      expect(fullscreenCredit.onOpen, isNotNull);
    });

    testWidgets('no route: no map credit', (tester) async {
      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(ride: _ride(), trackpoints: const []),
            stats: const RideStats(
              durationMs: 1,
              distanceMetres: 1,
              maxSpeedKmh: 1,
              avgSpeedKmh: 1,
            ),
            onDismiss: () {},
          ),
        ),
      );
      expect(find.byType(MapAttribution), findsNothing);
    });

    testWidgets(
      'fullscreen keeps the SAME map (state moves, no second native map '
      'to start) — there and back',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _host(
            RideDetailDialog(
              rwt: RideWithTrackpoints(
                ride: _ride(),
                trackpoints: const [
                  Trackpoint(
                    isLift: false,
                    trackpointId: 0,
                    rideId: 1,
                    latitude: 52.0,
                    longitude: 13.0,
                    timestamp: 0,
                  ),
                  Trackpoint(
                    isLift: false,
                    trackpointId: 1,
                    rideId: 1,
                    latitude: 52.02,
                    longitude: 13.0,
                    timestamp: 1,
                  ),
                ],
              ),
              stats: const RideStats(
                durationMs: 600000,
                distanceMetres: 4200,
                maxSpeedKmh: 22,
                avgSpeedKmh: 15,
              ),
              onDismiss: () {},
            ),
          ),
        );
        final dialogMap = tester.state(find.byType(LiveMap));

        await tester.tap(find.byIcon(Icons.fullscreen));
        await tester.pump();
        expect(
          identical(tester.state(find.byType(LiveMap)), dialogMap),
          isTrue,
          reason: 'fullscreen must reuse the dialog map',
        );

        await tester.tap(find.byIcon(Icons.close));
        await tester.pump();
        expect(
          identical(tester.state(find.byType(LiveMap)), dialogMap),
          isTrue,
          reason: 'closing fullscreen must keep the same map',
        );
      },
    );

    testWidgets(
      'a rebuild hands the map (dialog and fullscreen) the SAME points '
      'list, so it does not re-push the route source (issue #42)',
      (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _host(
            RideDetailDialog(
              rwt: RideWithTrackpoints(
                ride: _ride(),
                trackpoints: const [
                  Trackpoint(
                    isLift: false,
                    trackpointId: 0,
                    rideId: 1,
                    latitude: 52.0,
                    longitude: 13.0,
                    timestamp: 0,
                  ),
                  Trackpoint(
                    isLift: false,
                    trackpointId: 1,
                    rideId: 1,
                    latitude: 52.02,
                    longitude: 13.0,
                    timestamp: 1,
                  ),
                ],
              ),
              stats: const RideStats(
                durationMs: 600000,
                distanceMetres: 4200,
                maxSpeedKmh: 22,
                avgSpeedKmh: 15,
              ),
              onDismiss: () {},
            ),
          ),
        );
        final before = tester.widget<LiveMap>(find.byType(LiveMap)).points;

        tester.element(find.byType(RideDetailDialog)).markNeedsBuild();
        await tester.pump();

        final after = tester.widget<LiveMap>(find.byType(LiveMap)).points;
        expect(identical(before, after), isTrue);

        // Fullscreen: same list as the dialog map, and stable across rebuilds.
        await tester.tap(find.byIcon(Icons.fullscreen));
        await tester.pump();
        final fullscreen = tester.widget<LiveMap>(find.byType(LiveMap)).points;
        expect(identical(before, fullscreen), isTrue);

        tester.element(find.byType(RideDetailDialog)).markNeedsBuild();
        await tester.pump();
        expect(
          identical(
            fullscreen,
            tester.widget<LiveMap>(find.byType(LiveMap)).points,
          ),
          isTrue,
        );
      },
    );

    for (final (brightness, palette) in [
      (Brightness.light, AppColors.light),
      (Brightness.dark, AppColors.dark),
    ]) {
      testWidgets('fullscreen / close map buttons follow the theme '
          '(${brightness.name}), translucent over the map', (tester) async {
        tester.view.physicalSize = const Size(400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _host(
            RideDetailDialog(
              rwt: RideWithTrackpoints(
                ride: _ride(),
                trackpoints: const [
                  Trackpoint(
                    isLift: false,
                    trackpointId: 0,
                    rideId: 1,
                    latitude: 52.0,
                    longitude: 13.0,
                    timestamp: 0,
                  ),
                  Trackpoint(
                    isLift: false,
                    trackpointId: 1,
                    rideId: 1,
                    latitude: 52.02,
                    longitude: 13.0,
                    timestamp: 1,
                  ),
                ],
              ),
              stats: const RideStats(
                durationMs: 600000,
                distanceMetres: 4200,
                maxSpeedKmh: 22,
                avgSpeedKmh: 15,
              ),
              onDismiss: () {},
            ),
            brightness: brightness,
          ),
        );

        void expectThemed(IconData icon) {
          final button = find.byIcon(icon);
          final face = tester.widget<Material>(
            find.ancestor(
              of: button,
              matching: find.byWidgetPredicate(
                (w) => w is Material && w.shape is CircleBorder,
              ),
            ),
          );
          // App-surface face like the live map's recenter button and compass —
          // but see-through, so it doesn't hide the map corner beneath it.
          expect(face.color!.withValues(alpha: 1), palette.surface);
          expect(face.color!.a, lessThan(1));
          expect(tester.widget<Icon>(button).color, palette.primary);
        }

        expectThemed(Icons.fullscreen);
        await tester.tap(find.byIcon(Icons.fullscreen));
        await tester.pump();
        expectThemed(Icons.close);
      });
    }
  });

  testWidgets('RideDetailDialog: German uses the decimal comma in its stats', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _host(
        RideDetailDialog(
          rwt: RideWithTrackpoints(ride: _ride(), trackpoints: const []),
          stats: const RideStats(
            durationMs: 600000,
            distanceMetres: 4200,
            maxSpeedKmh: 22,
            avgSpeedKmh: 15,
          ),
          onDismiss: () {},
        ),
        locale: const Locale('de'),
      ),
    );
    expect(find.text('4,20 km'), findsOneWidget);
    expect(find.text('22,0 km/h'), findsOneWidget);
    expect(find.text('15,0 km/h'), findsOneWidget);
  });

  group('RideDetailDialog route link (Spec 20)', () {
    const stats = RideStats(
      durationMs: 600000,
      distanceMetres: 4200,
      maxSpeedKmh: 22,
      avgSpeedKmh: 15,
    );

    Future<void> pumpDialog(
      WidgetTester tester, {
      Ride? followedFrom,
      int followCount = 0,
      VoidCallback? onOpenOriginal,
      VoidCallback? onOpenGroup,
    }) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        _host(
          RideDetailDialog(
            rwt: RideWithTrackpoints(ride: _ride(), trackpoints: const []),
            stats: stats,
            onDismiss: () {},
            followedFrom: followedFrom,
            followCount: followCount,
            onOpenOriginal: onOpenOriginal,
            onOpenGroup: onOpenGroup,
          ),
        ),
      );
    }

    testWidgets('a follow names its original and opens it', (tester) async {
      var opened = false;
      await pumpDialog(
        tester,
        followedFrom: _ride().copyWith(
          rideId: 9,
          description: const Value('Hausrunde'),
        ),
        onOpenOriginal: () => opened = true,
      );
      final link = find.text('Followed from “Hausrunde” · 12.06.2024');
      expect(link, findsOneWidget);
      await tester.tap(link);
      expect(opened, isTrue);
    });

    testWidgets('an original without a title is named by its date', (
      tester,
    ) async {
      await pumpDialog(
        tester,
        followedFrom: _ride().copyWith(
          rideId: 9,
          description: const Value(null),
        ),
        onOpenOriginal: () {},
      );
      expect(
        find.textContaining('Followed from “Wednesday, June 12, 2024”'),
        findsOneWidget,
      );
    });

    testWidgets('an original shows how often it was followed and opens the '
        'group', (tester) async {
      var opened = false;
      await pumpDialog(
        tester,
        followCount: 2,
        onOpenGroup: () => opened = true,
      );
      await tester.tap(find.text('2× followed'));
      expect(opened, isTrue);
    });

    testWidgets('a plain ride has no link row', (tester) async {
      await pumpDialog(tester);
      expect(find.textContaining('followed'), findsNothing);
      expect(find.textContaining('Followed'), findsNothing);
    });
  });
}
