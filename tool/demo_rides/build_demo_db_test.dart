// Builds a demo database for store screenshots: rides on Tempelhofer Feld,
// Berlin (a public park, no one's home), written through the real
// repositories so stored stats match what the app computes.
//
//   flutter test tool/demo_rides/build_demo_db_test.dart
//   RETRAIL_DEMO_LANG=de flutter test tool/demo_rides/build_demo_db_test.dart
//
// RETRAIL_DEMO_FOLLOWS=1 adds followed rides (Spec 20) for device tests and
// the store screenshots (comparison sheet): rides linked to an original, with
// a partial one and one that rode to the route first (its time on the route
// still wins, #79).
//
// RETRAIL_DEMO_YEARS=1 adds older rides over about three years (skate from
// spring to autumn, snow in winter) for device tests of the period filters
// and the statistics (#203).
//
// Writes build/demo_rides/retrail_<lang>.sqlite with ride titles in that
// language (en by default). Ride dates are relative to now, so
// the home screen's week/day totals are filled. Route geometry in
// routes.json is from OpenStreetMap (© OpenStreetMap contributors, ODbL): the
// Tempelhofer Feld paths and two Kitzbühel pistes (Schroll, Kaser) for the winter
// rides; no ride is a real person's track.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/app_database.dart';
import 'package:retrail/data/repositories/ride_repository.dart';
import 'package:retrail/data/repositories/trackpoint_repository.dart';
import 'package:retrail/data/repositories/saved_route_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/domain/heading.dart' as geo;
import 'package:retrail/domain/shared_route.dart';
import 'package:retrail/domain/lift_classifier.dart';

typedef LatLng = List<double>;

class DemoRide {
  const DemoRide({
    required this.daysAgo,
    required this.hour,
    required this.minute,
    required this.type,
    required this.route,
    required this.cruiseKmh,
    this.title,
    this.comment,
    this.favorite = false,
    this.key,
    this.follows,
    this.approach = const [],
    this.altitudes,
    this.kmhs,
  });

  final int daysAgo;
  final int hour;
  final int minute;
  final ActivityType type;
  final List<LatLng> route;
  final double cruiseKmh;
  final String? title;
  final String? comment;
  final bool favorite;

  /// Names this ride so others can follow it.
  final String? key;

  /// The [key] of the original this ride was recorded following.
  final String? follows;

  /// Ridden before [route] (to reach it); not part of the time on the route.
  final List<LatLng> approach;

  /// Altitude in metres per vertex of [route]; null for rides without height.
  final List<double>? altitudes;

  /// Speed in km/h per vertex of [route], replacing [cruiseKmh] where set
  /// (lifts are slow, runs fast).
  final List<double>? kmhs;
}

void main() {
  test('build the demo database', () async {
    final routes =
        (jsonDecode(File('tool/demo_rides/routes.json').readAsStringSync())
                as Map<String, dynamic>)
            .map(
              (k, v) => MapEntry(k, [
                for (final p in v as List)
                  [(p as List)[0] as double, p[1] as double],
              ]),
            );
    List<LatLng> r(String name) => routes[name]!;
    List<LatLng> back(List<LatLng> l) => l.reversed.toList();
    List<LatLng> outAndBack(List<LatLng> l) => [...l, ...back(l).skip(1)];
    // South runway eastwards, across to the north runway, back west, and
    // across to the start again.
    final loop = [
      ...r('south_runway'),
      ...back(r('north_runway')),
      r('south_runway').first,
    ];

    final lang = Platform.environment['RETRAIL_DEMO_LANG'] ?? 'en';
    final de = lang == 'de';
    final withFollows = Platform.environment['RETRAIL_DEMO_FOLLOWS'] == '1';
    String? followOf(String key) => withFollows ? key : null;
    final withYears = Platform.environment['RETRAIL_DEMO_YEARS'] == '1';
    final today0 = DateTime.now();
    final skateTypes = [
      ActivityType.longboard,
      ActivityType.skateboard,
      ActivityType.rollerblades,
    ];
    final yearRides = <DemoRide>[
      if (withYears)
        for (var d = 45; d < 1100; d += 17)
          if (today0.subtract(Duration(days: d)).month case final m)
            if (m == 12 || m <= 3)
              DemoRide(
                daysAgo: d,
                hour: 10,
                minute: 15,
                title: de ? 'Pistentag' : 'Day on the slopes',
                type: d.isEven ? ActivityType.ski : ActivityType.snowboard,
                route: d.isEven ? r('schroll_piste') : r('kaser_piste'),
                cruiseKmh: 32,
              )
            else if (m >= 4 && m <= 10)
              DemoRide(
                daysAgo: d,
                hour: 18,
                minute: 5,
                title: de ? 'Abendrunde' : 'Evening ride',
                type: skateTypes[d % skateTypes.length],
                route: d.isEven ? loop : outAndBack(r('south_runway')),
                cruiseKmh: 17 + (d % 7).toDouble(),
                favorite: d % 5 == 0,
              ),
    ];
    final rides = [
      DemoRide(
        daysAgo: 0,
        hour: 8,
        minute: 40,
        title: de ? 'Runde übers Feld' : 'Runway loop',
        comment: de
            ? 'Glatter Asphalt und leichter Rückenwind auf der Südbahn.'
            : 'Smooth asphalt and a light tailwind on the south runway.',
        type: ActivityType.longboard,
        route: loop,
        cruiseKmh: 19,
        favorite: true,
        follows: followOf('loop'),
      ),
      DemoRide(
        daysAgo: 1,
        hour: 18,
        minute: 5,
        title: de ? 'Feierabendrunde' : 'Evening skate',
        comment: de
            ? 'Nach der Arbeit die Nordbahn hoch und runter.'
            : 'Up and down the north runway after work.',
        type: ActivityType.rollerblades,
        route: outAndBack(r('north_runway')),
        cruiseKmh: 17,
      ),
      DemoRide(
        daysAgo: 1,
        hour: 9,
        minute: 20,
        title: de ? 'Schroll-Abfahrt' : 'Schroll run',
        comment: de
            ? 'Griffige Piste am Vormittag, kaum los.'
            : 'Grippy snow in the morning, hardly anyone about.',
        type: ActivityType.ski,
        route: _smooth(r('schroll_piste')),
        cruiseKmh: 38,
      ),
      DemoRide(
        daysAgo: 3,
        hour: 11,
        minute: 5,
        title: de ? 'Kaser-Carving' : 'Kaser carving',
        comment: de
            ? 'Lange Schwünge bis ins Tal.'
            : 'Long turns all the way down.',
        type: ActivityType.snowboard,
        route: _smooth(r('kaser_piste')),
        cruiseKmh: 32,
      ),
      DemoRide(
        daysAgo: 2,
        hour: 13,
        minute: 10,
        title: de ? 'Lifttag' : 'Lift day',
        comment: de ? 'Zwei Lifte, drei Abfahrten.' : 'Two lifts, three runs.',
        type: ActivityType.ski,
        route: _skiDay().route,
        altitudes: _skiDay().alts,
        kmhs: _skiDay().kmhs,
        cruiseKmh: 20,
      ),
      DemoRide(
        daysAgo: 3,
        hour: 17,
        minute: 30,
        title: de ? 'Kurze Session' : 'Quick session',
        comment: de
            ? 'Pushen üben auf den Pflastersteinen.'
            : 'Practising pushes on the paving stones.',
        type: ActivityType.skateboard,
        route: r('middle_path'),
        cruiseKmh: 12,
        follows: followOf('skate'),
      ),
      DemoRide(
        daysAgo: 5,
        hour: 10,
        minute: 15,
        title: de ? 'Rollbahn-Cruise' : 'Runway cruise',
        comment: de
            ? 'Neue Rollen, merklich schneller.'
            : 'New wheels, noticeably faster.',
        type: ActivityType.longboard,
        route: outAndBack(r('south_runway')),
        cruiseKmh: 21,
        key: 'cruise',
      ),
      DemoRide(
        daysAgo: 8,
        hour: 19,
        minute: 0,
        title: de ? 'Über die Wiese' : 'Across the grass',
        comment: de
            ? 'Holprig, aber spaßig auf dem Wiesenweg.'
            : 'Bumpy but fun on the grass path.',
        type: ActivityType.mountainboard,
        route: r('grass_path'),
        cruiseKmh: 14,
      ),
      DemoRide(
        daysAgo: 12,
        hour: 16,
        minute: 45,
        title: de ? 'Rollerrunde' : 'Scooter laps',
        comment: de
            ? 'Entspannt den Südweg entlang.'
            : 'Easy ride along the southern path.',
        type: ActivityType.scooter,
        route: outAndBack(r('south_footway')),
        cruiseKmh: 13,
      ),
      DemoRide(
        daysAgo: 16,
        hour: 11,
        minute: 20,
        title: de ? 'Sonntagsrunde' : 'Sunday roll',
        comment: de ? 'Ganze Runde mit Freunden.' : 'Full loop with friends.',
        type: ActivityType.rollerskates,
        route: loop,
        cruiseKmh: 15,
        follows: followOf('loop'),
      ),
      DemoRide(
        daysAgo: 21,
        hour: 18,
        minute: 30,
        title: de ? 'Abendsonne' : 'Sunset ride',
        comment: de
            ? 'Goldene Stunde auf dem Feld.'
            : 'Golden hour on the field.',
        type: ActivityType.longboard,
        route: [...r('dirt_path'), ...back(r('south_runway'))],
        cruiseKmh: 18,
        favorite: true,
      ),
      DemoRide(
        daysAgo: 29,
        hour: 9,
        minute: 50,
        title: de ? 'Morgenrunden' : 'Morning laps',
        comment: de
            ? 'Früh unterwegs, bevor es voll wurde.'
            : 'Early laps before it got busy.',
        type: ActivityType.rollerblades,
        route: loop,
        cruiseKmh: 18,
        key: 'loop',
      ),
      DemoRide(
        daysAgo: 40,
        hour: 17,
        minute: 10,
        title: de ? 'Kurze Skaterunde' : 'Short skate',
        comment: de ? 'Viele Pausen für Tricks.' : 'Lots of stops for tricks.',
        type: ActivityType.skateboard,
        route: outAndBack(r('middle_path')),
        cruiseKmh: 11,
        key: 'skate',
      ),
      if (withFollows) ...[
        DemoRide(
          daysAgo: 2,
          hour: 17,
          minute: 45,
          title: de
              ? 'Rollbahn-Cruise, zweiter Versuch'
              : 'Runway cruise again',
          type: ActivityType.longboard,
          route: outAndBack(r('south_runway')),
          cruiseKmh: 23,
          follows: 'cruise',
        ),
        DemoRide(
          daysAgo: 9,
          hour: 18,
          minute: 20,
          title: de ? 'Runde mit Anfahrt' : 'Loop, riding there first',
          comment: de
              ? 'Über den Schotterweg zur Runde, dann Vollgas.'
              : 'Took the dirt path to the loop, then full speed.',
          type: ActivityType.longboard,
          approach: back(r('dirt_path')),
          route: loop,
          cruiseKmh: 21,
          follows: 'loop',
        ),
        DemoRide(
          daysAgo: 11,
          hour: 12,
          minute: 30,
          title: de ? 'Halbe Runde' : 'Half a loop',
          comment: de
              ? 'Nach der Südbahn abgebrochen, Regen.'
              : 'Gave up after the south runway, rain.',
          type: ActivityType.longboard,
          route: r('south_runway'),
          cruiseKmh: 24,
          follows: 'loop',
        ),
      ],
      ...yearRides,
    ];

    final file = File('build/demo_rides/retrail_$lang.sqlite');
    file.parent.createSync(recursive: true);
    if (file.existsSync()) file.deleteSync();
    final db = AppDatabase(NativeDatabase(file));
    final rideRepo = RideRepository(db.rideDao);
    final trackRepo = TrackpointRepository(db.trackpointDao);
    final random = math.Random(7);
    final today = DateTime.now();
    final idsByKey = <String, int>{};
    final followed = <(int, DemoRide, int)>[];

    for (final ride in rides) {
      final day = today.subtract(Duration(days: ride.daysAgo));
      final start = DateTime(
        day.year,
        day.month,
        day.day,
        ride.hour,
        ride.minute,
      ).millisecondsSinceEpoch;
      final id = await rideRepo.startRide(
        activityTypeId: ride.type.id,
        startedAtMs: start,
      );
      final approach = ride.approach.isEmpty
          ? const <_Fix>[]
          : _simulate(ride.approach, ride.cruiseKmh, random);
      final onRoute = _simulate(
        ride.route,
        ride.cruiseKmh,
        random,
        altitudes: ride.altitudes,
        kmhs: ride.kmhs,
      );
      final fixes = [...approach, ...onRoute];
      // The app marks lift points while recording; the demo does the same so
      // the stored ride gets its lift time, count and dashed lift lines.
      final lifts = ride.altitudes == null ? null : _liftFlags(fixes, start);
      await db.transaction(() async {
        for (var i = 0; i < fixes.length; i++) {
          await trackRepo.addTrackpoint(
            rideId: id,
            latitude: fixes[i].lat,
            longitude: fixes[i].lng,
            timestampMs: start + i * 1000,
            speedMs: fixes[i].speedMs,
            altitudeM: fixes[i].altitude,
            isLift: lifts?[i] ?? false,
          );
        }
      });
      await rideRepo.updateEndTime(id, start + fixes.length * 1000);
      if (ride.title != null || ride.comment != null) {
        await rideRepo.updateRideDetails(id, ride.title, ride.comment);
      }
      if (ride.favorite) await rideRepo.updateFavorite(id, true);
      if (ride.key != null) idsByKey[ride.key!] = id;
      if (ride.follows != null) followed.add((id, ride, onRoute.length * 1000));
    }
    final originals = {for (final ride in rides) ride.key: ride};
    for (final (id, ride, routeTimeMs) in followed) {
      final original = originals[ride.follows]!;
      await rideRepo.setFollowedRide(
        id,
        originalId: idsByKey[ride.follows]!,
        coverage: math.min(1, _length(ride.route) / _length(original.route)),
        routeTimeMs: routeTimeMs,
      );
    }
    // Saved routes (#169) for the Routes view: routes a rider saved, not
    // rides, on different days so the list shows its day groups.
    final savedLines = <(String, ActivityType, List<LatLng>, int)>[
      (de ? 'Rollbahn-Runde' : 'Runway loop', ActivityType.longboard, loop, 0),
      (
        de ? 'Schroll-Abfahrt' : 'Schroll run',
        ActivityType.ski,
        r('schroll_piste'),
        0,
      ),
      (
        de ? 'Kaser-Piste' : 'Kaser piste',
        ActivityType.snowboard,
        r('kaser_piste'),
        2,
      ),
      (
        de ? 'Nordbahn hin und zurück' : 'North runway and back',
        ActivityType.rollerblades,
        outAndBack(r('north_runway')),
        5,
      ),
      (
        de ? 'Pflasterweg' : 'Cobble path',
        ActivityType.skateboard,
        r('middle_path'),
        9,
      ),
    ];
    for (final (title, type, line, daysAgo) in savedLines) {
      final saved = SavedRouteRepository(
        db.savedRouteDao,
        nowMs: () => today
            .subtract(Duration(days: daysAgo, minutes: title.length))
            .millisecondsSinceEpoch,
      );
      await saved.save(
        SharedRoute(
          title: title,
          activityType: type,
          points: <geo.LatLng>[for (final p in line) (lat: p[0], lng: p[1])],
        ),
        type,
      );
    }
    await db.close();
  }, timeout: Timeout.none);
}

class _Fix {
  const _Fix(this.lat, this.lng, this.speedMs, this.altitude);
  final double lat;
  final double lng;
  final double speedMs;
  final double? altitude;
}

/// The lift flag of each fix, as the live classifier sees the ride.
List<bool> _liftFlags(List<_Fix> fixes, int startMs) {
  final classifier = LiftClassifier();
  for (var i = 0; i < fixes.length; i++) {
    classifier.add((
      timeMs: startMs + i * 1000,
      altitude: fixes[i].altitude,
      speedMs: fixes[i].speedMs,
    ));
  }
  return classifier.flags;
}

typedef _Leg = ({
  LatLng from,
  LatLng to,
  double altFrom,
  double altTo,
  double kmh,
  bool lift,
});

/// A made-up ski area (not a real track): two lifts (slow, rising) and three
/// runs (fast, falling). Returns the route with altitude and speed per vertex.
({List<LatLng> route, List<double> alts, List<double> kmhs}) _skiDay() {
  const valley = [47.4120, 12.3280];
  const top1 = [47.4190, 12.3390];
  const mid1 = [47.4150, 12.3360];
  const top2 = [47.4215, 12.3450];
  const mid2 = [47.4175, 12.3410];
  const legs = <_Leg>[
    (from: valley, to: top1, altFrom: 800, altTo: 1600, kmh: 7, lift: true),
    (from: top1, to: mid1, altFrom: 1600, altTo: 1250, kmh: 26, lift: false),
    (from: mid1, to: top2, altFrom: 1250, altTo: 1700, kmh: 7, lift: true),
    (from: top2, to: mid2, altFrom: 1700, altTo: 1300, kmh: 28, lift: false),
    (from: mid2, to: valley, altFrom: 1300, altTo: 800, kmh: 24, lift: false),
  ];
  final route = <LatLng>[];
  final alts = <double>[];
  final kmhs = <double>[];
  for (final (i, leg) in legs.indexed) {
    final n = leg.lift ? 2 : 30;
    // Runs wind a little; lifts are straight.
    for (var k = i == 0 ? 0 : 1; k <= n; k++) {
      final t = k / n;
      final wiggle = leg.lift ? 0.0 : 0.00025 * math.sin(t * math.pi * 6);
      route.add([
        leg.from[0] + (leg.to[0] - leg.from[0]) * t + wiggle,
        leg.from[1] + (leg.to[1] - leg.from[1]) * t,
      ]);
      alts.add(leg.altFrom + (leg.altTo - leg.altFrom) * t);
      kmhs.add(leg.kmh);
    }
  }
  return (route: route, alts: alts, kmhs: kmhs);
}

const double _mPerDegLat = 111320;

/// [route]'s length in metres (flat-earth, fine across a park).
double _length(List<LatLng> route) {
  final mPerDegLng = _mPerDegLat * math.cos(route.first[0] * math.pi / 180);
  var metres = 0.0;
  for (var i = 1; i < route.length; i++) {
    final dy = (route[i][0] - route[i - 1][0]) * _mPerDegLat;
    final dx = (route[i][1] - route[i - 1][1]) * mPerDegLng;
    metres += math.sqrt(dx * dx + dy * dy);
  }
  return metres;
}

/// Corner-cutting smoothing (Chaikin): OpenStreetMap pistes are drawn with
/// sparse, slightly kinked nodes that show as angles at the follow screen's
/// zoom. Each pass replaces every corner by two points at 1/4 and 3/4 of its
/// segments; the ends stay.
List<LatLng> _smooth(List<LatLng> route, {int passes = 2}) {
  var line = route;
  for (var i = 0; i < passes; i++) {
    final next = <LatLng>[line.first];
    for (var j = 0; j < line.length - 1; j++) {
      final a = line[j];
      final b = line[j + 1];
      next.add([a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25]);
      next.add([a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75]);
    }
    next.add(line.last);
    line = next;
  }
  return line;
}

/// One fix per second along [route] at a speed that swells and dips around
/// [cruiseKmh] (pushes, gentle slopes, slowing for turns). The fixes sit exactly
/// on the route: any scatter shows as a zigzag at the follow screen's zoom.
List<_Fix> _simulate(
  List<LatLng> route,
  double cruiseKmh,
  math.Random random, {
  List<double>? altitudes,
  List<double>? kmhs,
}) {
  final mPerDegLng = _mPerDegLat * math.cos(route.first[0] * math.pi / 180);
  final cumulative = <double>[0];
  for (var i = 1; i < route.length; i++) {
    final dy = (route[i][0] - route[i - 1][0]) * _mPerDegLat;
    final dx = (route[i][1] - route[i - 1][1]) * mPerDegLng;
    cumulative.add(cumulative.last + math.sqrt(dx * dx + dy * dy));
  }
  final total = cumulative.last;
  final fixes = <_Fix>[];
  var along = 0.0;
  var t = 0;
  var seg = 0;
  while (along < total) {
    while (seg < route.length - 2 && cumulative[seg + 1] < along) {
      seg++;
    }
    final segLen = cumulative[seg + 1] - cumulative[seg];
    final f = segLen == 0 ? 0.0 : (along - cumulative[seg]) / segLen;
    final a = route[seg];
    final b = route[seg + 1];
    final lat = a[0] + (b[0] - a[0]) * f;
    final lng = a[1] + (b[1] - a[1]) * f;
    final base = kmhs == null
        ? cruiseKmh
        : kmhs[seg] + (kmhs[seg + 1] - kmhs[seg]) * f;
    final kmh = math.max(
      4.0,
      base * (1 + 0.18 * math.sin(t / 23) + 0.08 * math.sin(t / 7)) +
          (random.nextDouble() - 0.5) * 2.5,
    );
    final ms = kmh / 3.6;
    final altitude = altitudes == null
        ? null
        : altitudes[seg] + (altitudes[seg + 1] - altitudes[seg]) * f;
    fixes.add(_Fix(lat, lng, ms, altitude));
    along += ms;
    t++;
  }
  return fixes;
}
