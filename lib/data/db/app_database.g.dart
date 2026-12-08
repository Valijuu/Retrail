// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $RidesTable extends Rides with TableInfo<$RidesTable, Ride> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RidesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<int> rideId = GeneratedColumn<int>(
    'ride_id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typMeta = const VerificationMeta('typ');
  @override
  late final GeneratedColumn<String> typ = GeneratedColumn<String>(
    'typ',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startTimeMeta = const VerificationMeta(
    'startTime',
  );
  @override
  late final GeneratedColumn<int> startTime = GeneratedColumn<int>(
    'start_time',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endTimeMeta = const VerificationMeta(
    'endTime',
  );
  @override
  late final GeneratedColumn<int> endTime = GeneratedColumn<int>(
    'end_time',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<int> date = GeneratedColumn<int>(
    'date',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _commentMeta = const VerificationMeta(
    'comment',
  );
  @override
  late final GeneratedColumn<String> comment = GeneratedColumn<String>(
    'comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isFavoriteMeta = const VerificationMeta(
    'isFavorite',
  );
  @override
  late final GeneratedColumn<bool> isFavorite = GeneratedColumn<bool>(
    'is_favorite',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_favorite" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _favoritedAtMeta = const VerificationMeta(
    'favoritedAt',
  );
  @override
  late final GeneratedColumn<int> favoritedAt = GeneratedColumn<int>(
    'favorited_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _distanceMetresMeta = const VerificationMeta(
    'distanceMetres',
  );
  @override
  late final GeneratedColumn<double> distanceMetres = GeneratedColumn<double>(
    'distance_metres',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _avgSpeedKmhMeta = const VerificationMeta(
    'avgSpeedKmh',
  );
  @override
  late final GeneratedColumn<double> avgSpeedKmh = GeneratedColumn<double>(
    'avg_speed_kmh',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _maxSpeedKmhMeta = const VerificationMeta(
    'maxSpeedKmh',
  );
  @override
  late final GeneratedColumn<double> maxSpeedKmh = GeneratedColumn<double>(
    'max_speed_kmh',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hasRouteMeta = const VerificationMeta(
    'hasRoute',
  );
  @override
  late final GeneratedColumn<bool> hasRoute = GeneratedColumn<bool>(
    'has_route',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("has_route" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _followedRideIdMeta = const VerificationMeta(
    'followedRideId',
  );
  @override
  late final GeneratedColumn<int> followedRideId = GeneratedColumn<int>(
    'followed_ride_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES rides (ride_id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _followCoverageMeta = const VerificationMeta(
    'followCoverage',
  );
  @override
  late final GeneratedColumn<double> followCoverage = GeneratedColumn<double>(
    'follow_coverage',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _followRouteMsMeta = const VerificationMeta(
    'followRouteMs',
  );
  @override
  late final GeneratedColumn<int> followRouteMs = GeneratedColumn<int>(
    'follow_route_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ascentMMeta = const VerificationMeta(
    'ascentM',
  );
  @override
  late final GeneratedColumn<double> ascentM = GeneratedColumn<double>(
    'ascent_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descentMMeta = const VerificationMeta(
    'descentM',
  );
  @override
  late final GeneratedColumn<double> descentM = GeneratedColumn<double>(
    'descent_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _liftMsMeta = const VerificationMeta('liftMs');
  @override
  late final GeneratedColumn<int> liftMs = GeneratedColumn<int>(
    'lift_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _liftCountMeta = const VerificationMeta(
    'liftCount',
  );
  @override
  late final GeneratedColumn<int> liftCount = GeneratedColumn<int>(
    'lift_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    rideId,
    description,
    typ,
    startTime,
    endTime,
    date,
    comment,
    isFavorite,
    favoritedAt,
    distanceMetres,
    durationMs,
    avgSpeedKmh,
    maxSpeedKmh,
    hasRoute,
    followedRideId,
    followCoverage,
    followRouteMs,
    ascentM,
    descentM,
    liftMs,
    liftCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rides';
  @override
  VerificationContext validateIntegrity(
    Insertable<Ride> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('typ')) {
      context.handle(
        _typMeta,
        typ.isAcceptableOrUnknown(data['typ']!, _typMeta),
      );
    }
    if (data.containsKey('start_time')) {
      context.handle(
        _startTimeMeta,
        startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta),
      );
    }
    if (data.containsKey('end_time')) {
      context.handle(
        _endTimeMeta,
        endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta),
      );
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    }
    if (data.containsKey('comment')) {
      context.handle(
        _commentMeta,
        comment.isAcceptableOrUnknown(data['comment']!, _commentMeta),
      );
    }
    if (data.containsKey('is_favorite')) {
      context.handle(
        _isFavoriteMeta,
        isFavorite.isAcceptableOrUnknown(data['is_favorite']!, _isFavoriteMeta),
      );
    }
    if (data.containsKey('favorited_at')) {
      context.handle(
        _favoritedAtMeta,
        favoritedAt.isAcceptableOrUnknown(
          data['favorited_at']!,
          _favoritedAtMeta,
        ),
      );
    }
    if (data.containsKey('distance_metres')) {
      context.handle(
        _distanceMetresMeta,
        distanceMetres.isAcceptableOrUnknown(
          data['distance_metres']!,
          _distanceMetresMeta,
        ),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('avg_speed_kmh')) {
      context.handle(
        _avgSpeedKmhMeta,
        avgSpeedKmh.isAcceptableOrUnknown(
          data['avg_speed_kmh']!,
          _avgSpeedKmhMeta,
        ),
      );
    }
    if (data.containsKey('max_speed_kmh')) {
      context.handle(
        _maxSpeedKmhMeta,
        maxSpeedKmh.isAcceptableOrUnknown(
          data['max_speed_kmh']!,
          _maxSpeedKmhMeta,
        ),
      );
    }
    if (data.containsKey('has_route')) {
      context.handle(
        _hasRouteMeta,
        hasRoute.isAcceptableOrUnknown(data['has_route']!, _hasRouteMeta),
      );
    }
    if (data.containsKey('followed_ride_id')) {
      context.handle(
        _followedRideIdMeta,
        followedRideId.isAcceptableOrUnknown(
          data['followed_ride_id']!,
          _followedRideIdMeta,
        ),
      );
    }
    if (data.containsKey('follow_coverage')) {
      context.handle(
        _followCoverageMeta,
        followCoverage.isAcceptableOrUnknown(
          data['follow_coverage']!,
          _followCoverageMeta,
        ),
      );
    }
    if (data.containsKey('follow_route_ms')) {
      context.handle(
        _followRouteMsMeta,
        followRouteMs.isAcceptableOrUnknown(
          data['follow_route_ms']!,
          _followRouteMsMeta,
        ),
      );
    }
    if (data.containsKey('ascent_m')) {
      context.handle(
        _ascentMMeta,
        ascentM.isAcceptableOrUnknown(data['ascent_m']!, _ascentMMeta),
      );
    }
    if (data.containsKey('descent_m')) {
      context.handle(
        _descentMMeta,
        descentM.isAcceptableOrUnknown(data['descent_m']!, _descentMMeta),
      );
    }
    if (data.containsKey('lift_ms')) {
      context.handle(
        _liftMsMeta,
        liftMs.isAcceptableOrUnknown(data['lift_ms']!, _liftMsMeta),
      );
    }
    if (data.containsKey('lift_count')) {
      context.handle(
        _liftCountMeta,
        liftCount.isAcceptableOrUnknown(data['lift_count']!, _liftCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {rideId};
  @override
  Ride map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Ride(
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ride_id'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      typ: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}typ'],
      ),
      startTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_time'],
      ),
      endTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_time'],
      ),
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}date'],
      ),
      comment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}comment'],
      ),
      isFavorite: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_favorite'],
      )!,
      favoritedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}favorited_at'],
      ),
      distanceMetres: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_metres'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      avgSpeedKmh: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}avg_speed_kmh'],
      ),
      maxSpeedKmh: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}max_speed_kmh'],
      ),
      hasRoute: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}has_route'],
      )!,
      followedRideId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}followed_ride_id'],
      ),
      followCoverage: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}follow_coverage'],
      ),
      followRouteMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}follow_route_ms'],
      ),
      ascentM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}ascent_m'],
      ),
      descentM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}descent_m'],
      ),
      liftMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lift_ms'],
      ),
      liftCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lift_count'],
      ),
    );
  }

  @override
  $RidesTable createAlias(String alias) {
    return $RidesTable(attachedDatabase, alias);
  }
}

class Ride extends DataClass implements Insertable<Ride> {
  final int rideId;
  final String? description;
  final String? typ;
  final int? startTime;
  final int? endTime;
  final int? date;
  final String? comment;
  final bool isFavorite;
  final int? favoritedAt;
  final double? distanceMetres;
  final int? durationMs;
  final double? avgSpeedKmh;
  final double? maxSpeedKmh;
  final bool hasRoute;
  final int? followedRideId;
  final double? followCoverage;
  final int? followRouteMs;
  final double? ascentM;
  final double? descentM;
  final int? liftMs;
  final int? liftCount;
  const Ride({
    required this.rideId,
    this.description,
    this.typ,
    this.startTime,
    this.endTime,
    this.date,
    this.comment,
    required this.isFavorite,
    this.favoritedAt,
    this.distanceMetres,
    this.durationMs,
    this.avgSpeedKmh,
    this.maxSpeedKmh,
    required this.hasRoute,
    this.followedRideId,
    this.followCoverage,
    this.followRouteMs,
    this.ascentM,
    this.descentM,
    this.liftMs,
    this.liftCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ride_id'] = Variable<int>(rideId);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || typ != null) {
      map['typ'] = Variable<String>(typ);
    }
    if (!nullToAbsent || startTime != null) {
      map['start_time'] = Variable<int>(startTime);
    }
    if (!nullToAbsent || endTime != null) {
      map['end_time'] = Variable<int>(endTime);
    }
    if (!nullToAbsent || date != null) {
      map['date'] = Variable<int>(date);
    }
    if (!nullToAbsent || comment != null) {
      map['comment'] = Variable<String>(comment);
    }
    map['is_favorite'] = Variable<bool>(isFavorite);
    if (!nullToAbsent || favoritedAt != null) {
      map['favorited_at'] = Variable<int>(favoritedAt);
    }
    if (!nullToAbsent || distanceMetres != null) {
      map['distance_metres'] = Variable<double>(distanceMetres);
    }
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    if (!nullToAbsent || avgSpeedKmh != null) {
      map['avg_speed_kmh'] = Variable<double>(avgSpeedKmh);
    }
    if (!nullToAbsent || maxSpeedKmh != null) {
      map['max_speed_kmh'] = Variable<double>(maxSpeedKmh);
    }
    map['has_route'] = Variable<bool>(hasRoute);
    if (!nullToAbsent || followedRideId != null) {
      map['followed_ride_id'] = Variable<int>(followedRideId);
    }
    if (!nullToAbsent || followCoverage != null) {
      map['follow_coverage'] = Variable<double>(followCoverage);
    }
    if (!nullToAbsent || followRouteMs != null) {
      map['follow_route_ms'] = Variable<int>(followRouteMs);
    }
    if (!nullToAbsent || ascentM != null) {
      map['ascent_m'] = Variable<double>(ascentM);
    }
    if (!nullToAbsent || descentM != null) {
      map['descent_m'] = Variable<double>(descentM);
    }
    if (!nullToAbsent || liftMs != null) {
      map['lift_ms'] = Variable<int>(liftMs);
    }
    if (!nullToAbsent || liftCount != null) {
      map['lift_count'] = Variable<int>(liftCount);
    }
    return map;
  }

  RidesCompanion toCompanion(bool nullToAbsent) {
    return RidesCompanion(
      rideId: Value(rideId),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      typ: typ == null && nullToAbsent ? const Value.absent() : Value(typ),
      startTime: startTime == null && nullToAbsent
          ? const Value.absent()
          : Value(startTime),
      endTime: endTime == null && nullToAbsent
          ? const Value.absent()
          : Value(endTime),
      date: date == null && nullToAbsent ? const Value.absent() : Value(date),
      comment: comment == null && nullToAbsent
          ? const Value.absent()
          : Value(comment),
      isFavorite: Value(isFavorite),
      favoritedAt: favoritedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(favoritedAt),
      distanceMetres: distanceMetres == null && nullToAbsent
          ? const Value.absent()
          : Value(distanceMetres),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      avgSpeedKmh: avgSpeedKmh == null && nullToAbsent
          ? const Value.absent()
          : Value(avgSpeedKmh),
      maxSpeedKmh: maxSpeedKmh == null && nullToAbsent
          ? const Value.absent()
          : Value(maxSpeedKmh),
      hasRoute: Value(hasRoute),
      followedRideId: followedRideId == null && nullToAbsent
          ? const Value.absent()
          : Value(followedRideId),
      followCoverage: followCoverage == null && nullToAbsent
          ? const Value.absent()
          : Value(followCoverage),
      followRouteMs: followRouteMs == null && nullToAbsent
          ? const Value.absent()
          : Value(followRouteMs),
      ascentM: ascentM == null && nullToAbsent
          ? const Value.absent()
          : Value(ascentM),
      descentM: descentM == null && nullToAbsent
          ? const Value.absent()
          : Value(descentM),
      liftMs: liftMs == null && nullToAbsent
          ? const Value.absent()
          : Value(liftMs),
      liftCount: liftCount == null && nullToAbsent
          ? const Value.absent()
          : Value(liftCount),
    );
  }

  factory Ride.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Ride(
      rideId: serializer.fromJson<int>(json['rideId']),
      description: serializer.fromJson<String?>(json['description']),
      typ: serializer.fromJson<String?>(json['typ']),
      startTime: serializer.fromJson<int?>(json['startTime']),
      endTime: serializer.fromJson<int?>(json['endTime']),
      date: serializer.fromJson<int?>(json['date']),
      comment: serializer.fromJson<String?>(json['comment']),
      isFavorite: serializer.fromJson<bool>(json['isFavorite']),
      favoritedAt: serializer.fromJson<int?>(json['favoritedAt']),
      distanceMetres: serializer.fromJson<double?>(json['distanceMetres']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      avgSpeedKmh: serializer.fromJson<double?>(json['avgSpeedKmh']),
      maxSpeedKmh: serializer.fromJson<double?>(json['maxSpeedKmh']),
      hasRoute: serializer.fromJson<bool>(json['hasRoute']),
      followedRideId: serializer.fromJson<int?>(json['followedRideId']),
      followCoverage: serializer.fromJson<double?>(json['followCoverage']),
      followRouteMs: serializer.fromJson<int?>(json['followRouteMs']),
      ascentM: serializer.fromJson<double?>(json['ascentM']),
      descentM: serializer.fromJson<double?>(json['descentM']),
      liftMs: serializer.fromJson<int?>(json['liftMs']),
      liftCount: serializer.fromJson<int?>(json['liftCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'rideId': serializer.toJson<int>(rideId),
      'description': serializer.toJson<String?>(description),
      'typ': serializer.toJson<String?>(typ),
      'startTime': serializer.toJson<int?>(startTime),
      'endTime': serializer.toJson<int?>(endTime),
      'date': serializer.toJson<int?>(date),
      'comment': serializer.toJson<String?>(comment),
      'isFavorite': serializer.toJson<bool>(isFavorite),
      'favoritedAt': serializer.toJson<int?>(favoritedAt),
      'distanceMetres': serializer.toJson<double?>(distanceMetres),
      'durationMs': serializer.toJson<int?>(durationMs),
      'avgSpeedKmh': serializer.toJson<double?>(avgSpeedKmh),
      'maxSpeedKmh': serializer.toJson<double?>(maxSpeedKmh),
      'hasRoute': serializer.toJson<bool>(hasRoute),
      'followedRideId': serializer.toJson<int?>(followedRideId),
      'followCoverage': serializer.toJson<double?>(followCoverage),
      'followRouteMs': serializer.toJson<int?>(followRouteMs),
      'ascentM': serializer.toJson<double?>(ascentM),
      'descentM': serializer.toJson<double?>(descentM),
      'liftMs': serializer.toJson<int?>(liftMs),
      'liftCount': serializer.toJson<int?>(liftCount),
    };
  }

  Ride copyWith({
    int? rideId,
    Value<String?> description = const Value.absent(),
    Value<String?> typ = const Value.absent(),
    Value<int?> startTime = const Value.absent(),
    Value<int?> endTime = const Value.absent(),
    Value<int?> date = const Value.absent(),
    Value<String?> comment = const Value.absent(),
    bool? isFavorite,
    Value<int?> favoritedAt = const Value.absent(),
    Value<double?> distanceMetres = const Value.absent(),
    Value<int?> durationMs = const Value.absent(),
    Value<double?> avgSpeedKmh = const Value.absent(),
    Value<double?> maxSpeedKmh = const Value.absent(),
    bool? hasRoute,
    Value<int?> followedRideId = const Value.absent(),
    Value<double?> followCoverage = const Value.absent(),
    Value<int?> followRouteMs = const Value.absent(),
    Value<double?> ascentM = const Value.absent(),
    Value<double?> descentM = const Value.absent(),
    Value<int?> liftMs = const Value.absent(),
    Value<int?> liftCount = const Value.absent(),
  }) => Ride(
    rideId: rideId ?? this.rideId,
    description: description.present ? description.value : this.description,
    typ: typ.present ? typ.value : this.typ,
    startTime: startTime.present ? startTime.value : this.startTime,
    endTime: endTime.present ? endTime.value : this.endTime,
    date: date.present ? date.value : this.date,
    comment: comment.present ? comment.value : this.comment,
    isFavorite: isFavorite ?? this.isFavorite,
    favoritedAt: favoritedAt.present ? favoritedAt.value : this.favoritedAt,
    distanceMetres: distanceMetres.present
        ? distanceMetres.value
        : this.distanceMetres,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    avgSpeedKmh: avgSpeedKmh.present ? avgSpeedKmh.value : this.avgSpeedKmh,
    maxSpeedKmh: maxSpeedKmh.present ? maxSpeedKmh.value : this.maxSpeedKmh,
    hasRoute: hasRoute ?? this.hasRoute,
    followedRideId: followedRideId.present
        ? followedRideId.value
        : this.followedRideId,
    followCoverage: followCoverage.present
        ? followCoverage.value
        : this.followCoverage,
    followRouteMs: followRouteMs.present
        ? followRouteMs.value
        : this.followRouteMs,
    ascentM: ascentM.present ? ascentM.value : this.ascentM,
    descentM: descentM.present ? descentM.value : this.descentM,
    liftMs: liftMs.present ? liftMs.value : this.liftMs,
    liftCount: liftCount.present ? liftCount.value : this.liftCount,
  );
  Ride copyWithCompanion(RidesCompanion data) {
    return Ride(
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      description: data.description.present
          ? data.description.value
          : this.description,
      typ: data.typ.present ? data.typ.value : this.typ,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      date: data.date.present ? data.date.value : this.date,
      comment: data.comment.present ? data.comment.value : this.comment,
      isFavorite: data.isFavorite.present
          ? data.isFavorite.value
          : this.isFavorite,
      favoritedAt: data.favoritedAt.present
          ? data.favoritedAt.value
          : this.favoritedAt,
      distanceMetres: data.distanceMetres.present
          ? data.distanceMetres.value
          : this.distanceMetres,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      avgSpeedKmh: data.avgSpeedKmh.present
          ? data.avgSpeedKmh.value
          : this.avgSpeedKmh,
      maxSpeedKmh: data.maxSpeedKmh.present
          ? data.maxSpeedKmh.value
          : this.maxSpeedKmh,
      hasRoute: data.hasRoute.present ? data.hasRoute.value : this.hasRoute,
      followedRideId: data.followedRideId.present
          ? data.followedRideId.value
          : this.followedRideId,
      followCoverage: data.followCoverage.present
          ? data.followCoverage.value
          : this.followCoverage,
      followRouteMs: data.followRouteMs.present
          ? data.followRouteMs.value
          : this.followRouteMs,
      ascentM: data.ascentM.present ? data.ascentM.value : this.ascentM,
      descentM: data.descentM.present ? data.descentM.value : this.descentM,
      liftMs: data.liftMs.present ? data.liftMs.value : this.liftMs,
      liftCount: data.liftCount.present ? data.liftCount.value : this.liftCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Ride(')
          ..write('rideId: $rideId, ')
          ..write('description: $description, ')
          ..write('typ: $typ, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('date: $date, ')
          ..write('comment: $comment, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('favoritedAt: $favoritedAt, ')
          ..write('distanceMetres: $distanceMetres, ')
          ..write('durationMs: $durationMs, ')
          ..write('avgSpeedKmh: $avgSpeedKmh, ')
          ..write('maxSpeedKmh: $maxSpeedKmh, ')
          ..write('hasRoute: $hasRoute, ')
          ..write('followedRideId: $followedRideId, ')
          ..write('followCoverage: $followCoverage, ')
          ..write('followRouteMs: $followRouteMs, ')
          ..write('ascentM: $ascentM, ')
          ..write('descentM: $descentM, ')
          ..write('liftMs: $liftMs, ')
          ..write('liftCount: $liftCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    rideId,
    description,
    typ,
    startTime,
    endTime,
    date,
    comment,
    isFavorite,
    favoritedAt,
    distanceMetres,
    durationMs,
    avgSpeedKmh,
    maxSpeedKmh,
    hasRoute,
    followedRideId,
    followCoverage,
    followRouteMs,
    ascentM,
    descentM,
    liftMs,
    liftCount,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Ride &&
          other.rideId == this.rideId &&
          other.description == this.description &&
          other.typ == this.typ &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.date == this.date &&
          other.comment == this.comment &&
          other.isFavorite == this.isFavorite &&
          other.favoritedAt == this.favoritedAt &&
          other.distanceMetres == this.distanceMetres &&
          other.durationMs == this.durationMs &&
          other.avgSpeedKmh == this.avgSpeedKmh &&
          other.maxSpeedKmh == this.maxSpeedKmh &&
          other.hasRoute == this.hasRoute &&
          other.followedRideId == this.followedRideId &&
          other.followCoverage == this.followCoverage &&
          other.followRouteMs == this.followRouteMs &&
          other.ascentM == this.ascentM &&
          other.descentM == this.descentM &&
          other.liftMs == this.liftMs &&
          other.liftCount == this.liftCount);
}

class RidesCompanion extends UpdateCompanion<Ride> {
  final Value<int> rideId;
  final Value<String?> description;
  final Value<String?> typ;
  final Value<int?> startTime;
  final Value<int?> endTime;
  final Value<int?> date;
  final Value<String?> comment;
  final Value<bool> isFavorite;
  final Value<int?> favoritedAt;
  final Value<double?> distanceMetres;
  final Value<int?> durationMs;
  final Value<double?> avgSpeedKmh;
  final Value<double?> maxSpeedKmh;
  final Value<bool> hasRoute;
  final Value<int?> followedRideId;
  final Value<double?> followCoverage;
  final Value<int?> followRouteMs;
  final Value<double?> ascentM;
  final Value<double?> descentM;
  final Value<int?> liftMs;
  final Value<int?> liftCount;
  const RidesCompanion({
    this.rideId = const Value.absent(),
    this.description = const Value.absent(),
    this.typ = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.date = const Value.absent(),
    this.comment = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.favoritedAt = const Value.absent(),
    this.distanceMetres = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.avgSpeedKmh = const Value.absent(),
    this.maxSpeedKmh = const Value.absent(),
    this.hasRoute = const Value.absent(),
    this.followedRideId = const Value.absent(),
    this.followCoverage = const Value.absent(),
    this.followRouteMs = const Value.absent(),
    this.ascentM = const Value.absent(),
    this.descentM = const Value.absent(),
    this.liftMs = const Value.absent(),
    this.liftCount = const Value.absent(),
  });
  RidesCompanion.insert({
    this.rideId = const Value.absent(),
    this.description = const Value.absent(),
    this.typ = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.date = const Value.absent(),
    this.comment = const Value.absent(),
    this.isFavorite = const Value.absent(),
    this.favoritedAt = const Value.absent(),
    this.distanceMetres = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.avgSpeedKmh = const Value.absent(),
    this.maxSpeedKmh = const Value.absent(),
    this.hasRoute = const Value.absent(),
    this.followedRideId = const Value.absent(),
    this.followCoverage = const Value.absent(),
    this.followRouteMs = const Value.absent(),
    this.ascentM = const Value.absent(),
    this.descentM = const Value.absent(),
    this.liftMs = const Value.absent(),
    this.liftCount = const Value.absent(),
  });
  static Insertable<Ride> custom({
    Expression<int>? rideId,
    Expression<String>? description,
    Expression<String>? typ,
    Expression<int>? startTime,
    Expression<int>? endTime,
    Expression<int>? date,
    Expression<String>? comment,
    Expression<bool>? isFavorite,
    Expression<int>? favoritedAt,
    Expression<double>? distanceMetres,
    Expression<int>? durationMs,
    Expression<double>? avgSpeedKmh,
    Expression<double>? maxSpeedKmh,
    Expression<bool>? hasRoute,
    Expression<int>? followedRideId,
    Expression<double>? followCoverage,
    Expression<int>? followRouteMs,
    Expression<double>? ascentM,
    Expression<double>? descentM,
    Expression<int>? liftMs,
    Expression<int>? liftCount,
  }) {
    return RawValuesInsertable({
      if (rideId != null) 'ride_id': rideId,
      if (description != null) 'description': description,
      if (typ != null) 'typ': typ,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (date != null) 'date': date,
      if (comment != null) 'comment': comment,
      if (isFavorite != null) 'is_favorite': isFavorite,
      if (favoritedAt != null) 'favorited_at': favoritedAt,
      if (distanceMetres != null) 'distance_metres': distanceMetres,
      if (durationMs != null) 'duration_ms': durationMs,
      if (avgSpeedKmh != null) 'avg_speed_kmh': avgSpeedKmh,
      if (maxSpeedKmh != null) 'max_speed_kmh': maxSpeedKmh,
      if (hasRoute != null) 'has_route': hasRoute,
      if (followedRideId != null) 'followed_ride_id': followedRideId,
      if (followCoverage != null) 'follow_coverage': followCoverage,
      if (followRouteMs != null) 'follow_route_ms': followRouteMs,
      if (ascentM != null) 'ascent_m': ascentM,
      if (descentM != null) 'descent_m': descentM,
      if (liftMs != null) 'lift_ms': liftMs,
      if (liftCount != null) 'lift_count': liftCount,
    });
  }

  RidesCompanion copyWith({
    Value<int>? rideId,
    Value<String?>? description,
    Value<String?>? typ,
    Value<int?>? startTime,
    Value<int?>? endTime,
    Value<int?>? date,
    Value<String?>? comment,
    Value<bool>? isFavorite,
    Value<int?>? favoritedAt,
    Value<double?>? distanceMetres,
    Value<int?>? durationMs,
    Value<double?>? avgSpeedKmh,
    Value<double?>? maxSpeedKmh,
    Value<bool>? hasRoute,
    Value<int?>? followedRideId,
    Value<double?>? followCoverage,
    Value<int?>? followRouteMs,
    Value<double?>? ascentM,
    Value<double?>? descentM,
    Value<int?>? liftMs,
    Value<int?>? liftCount,
  }) {
    return RidesCompanion(
      rideId: rideId ?? this.rideId,
      description: description ?? this.description,
      typ: typ ?? this.typ,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      date: date ?? this.date,
      comment: comment ?? this.comment,
      isFavorite: isFavorite ?? this.isFavorite,
      favoritedAt: favoritedAt ?? this.favoritedAt,
      distanceMetres: distanceMetres ?? this.distanceMetres,
      durationMs: durationMs ?? this.durationMs,
      avgSpeedKmh: avgSpeedKmh ?? this.avgSpeedKmh,
      maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
      hasRoute: hasRoute ?? this.hasRoute,
      followedRideId: followedRideId ?? this.followedRideId,
      followCoverage: followCoverage ?? this.followCoverage,
      followRouteMs: followRouteMs ?? this.followRouteMs,
      ascentM: ascentM ?? this.ascentM,
      descentM: descentM ?? this.descentM,
      liftMs: liftMs ?? this.liftMs,
      liftCount: liftCount ?? this.liftCount,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (rideId.present) {
      map['ride_id'] = Variable<int>(rideId.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (typ.present) {
      map['typ'] = Variable<String>(typ.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<int>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<int>(endTime.value);
    }
    if (date.present) {
      map['date'] = Variable<int>(date.value);
    }
    if (comment.present) {
      map['comment'] = Variable<String>(comment.value);
    }
    if (isFavorite.present) {
      map['is_favorite'] = Variable<bool>(isFavorite.value);
    }
    if (favoritedAt.present) {
      map['favorited_at'] = Variable<int>(favoritedAt.value);
    }
    if (distanceMetres.present) {
      map['distance_metres'] = Variable<double>(distanceMetres.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (avgSpeedKmh.present) {
      map['avg_speed_kmh'] = Variable<double>(avgSpeedKmh.value);
    }
    if (maxSpeedKmh.present) {
      map['max_speed_kmh'] = Variable<double>(maxSpeedKmh.value);
    }
    if (hasRoute.present) {
      map['has_route'] = Variable<bool>(hasRoute.value);
    }
    if (followedRideId.present) {
      map['followed_ride_id'] = Variable<int>(followedRideId.value);
    }
    if (followCoverage.present) {
      map['follow_coverage'] = Variable<double>(followCoverage.value);
    }
    if (followRouteMs.present) {
      map['follow_route_ms'] = Variable<int>(followRouteMs.value);
    }
    if (ascentM.present) {
      map['ascent_m'] = Variable<double>(ascentM.value);
    }
    if (descentM.present) {
      map['descent_m'] = Variable<double>(descentM.value);
    }
    if (liftMs.present) {
      map['lift_ms'] = Variable<int>(liftMs.value);
    }
    if (liftCount.present) {
      map['lift_count'] = Variable<int>(liftCount.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RidesCompanion(')
          ..write('rideId: $rideId, ')
          ..write('description: $description, ')
          ..write('typ: $typ, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('date: $date, ')
          ..write('comment: $comment, ')
          ..write('isFavorite: $isFavorite, ')
          ..write('favoritedAt: $favoritedAt, ')
          ..write('distanceMetres: $distanceMetres, ')
          ..write('durationMs: $durationMs, ')
          ..write('avgSpeedKmh: $avgSpeedKmh, ')
          ..write('maxSpeedKmh: $maxSpeedKmh, ')
          ..write('hasRoute: $hasRoute, ')
          ..write('followedRideId: $followedRideId, ')
          ..write('followCoverage: $followCoverage, ')
          ..write('followRouteMs: $followRouteMs, ')
          ..write('ascentM: $ascentM, ')
          ..write('descentM: $descentM, ')
          ..write('liftMs: $liftMs, ')
          ..write('liftCount: $liftCount')
          ..write(')'))
        .toString();
  }
}

class $TrackpointsTable extends Trackpoints
    with TableInfo<$TrackpointsTable, Trackpoint> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackpointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackpointIdMeta = const VerificationMeta(
    'trackpointId',
  );
  @override
  late final GeneratedColumn<int> trackpointId = GeneratedColumn<int>(
    'trackpoint_id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<int> rideId = GeneratedColumn<int>(
    'ride_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES rides (ride_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _latitudeMeta = const VerificationMeta(
    'latitude',
  );
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
    'latitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _longitudeMeta = const VerificationMeta(
    'longitude',
  );
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
    'longitude',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _speedMeta = const VerificationMeta('speed');
  @override
  late final GeneratedColumn<double> speed = GeneratedColumn<double>(
    'speed',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _altitudeMeta = const VerificationMeta(
    'altitude',
  );
  @override
  late final GeneratedColumn<double> altitude = GeneratedColumn<double>(
    'altitude',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isLiftMeta = const VerificationMeta('isLift');
  @override
  late final GeneratedColumn<bool> isLift = GeneratedColumn<bool>(
    'is_lift',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_lift" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    trackpointId,
    rideId,
    latitude,
    longitude,
    timestamp,
    speed,
    altitude,
    isLift,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'trackpoints';
  @override
  VerificationContext validateIntegrity(
    Insertable<Trackpoint> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('trackpoint_id')) {
      context.handle(
        _trackpointIdMeta,
        trackpointId.isAcceptableOrUnknown(
          data['trackpoint_id']!,
          _trackpointIdMeta,
        ),
      );
    }
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rideIdMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(
        _latitudeMeta,
        latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(
        _longitudeMeta,
        longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta),
      );
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('speed')) {
      context.handle(
        _speedMeta,
        speed.isAcceptableOrUnknown(data['speed']!, _speedMeta),
      );
    }
    if (data.containsKey('altitude')) {
      context.handle(
        _altitudeMeta,
        altitude.isAcceptableOrUnknown(data['altitude']!, _altitudeMeta),
      );
    }
    if (data.containsKey('is_lift')) {
      context.handle(
        _isLiftMeta,
        isLift.isAcceptableOrUnknown(data['is_lift']!, _isLiftMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackpointId};
  @override
  Trackpoint map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Trackpoint(
      trackpointId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}trackpoint_id'],
      )!,
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ride_id'],
      )!,
      latitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}latitude'],
      )!,
      longitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}longitude'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      speed: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}speed'],
      ),
      altitude: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}altitude'],
      ),
      isLift: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_lift'],
      )!,
    );
  }

  @override
  $TrackpointsTable createAlias(String alias) {
    return $TrackpointsTable(attachedDatabase, alias);
  }
}

class Trackpoint extends DataClass implements Insertable<Trackpoint> {
  final int trackpointId;
  final int rideId;
  final double latitude;
  final double longitude;
  final int timestamp;
  final double? speed;
  final double? altitude;
  final bool isLift;
  const Trackpoint({
    required this.trackpointId,
    required this.rideId,
    required this.latitude,
    required this.longitude,
    required this.timestamp,
    this.speed,
    this.altitude,
    required this.isLift,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['trackpoint_id'] = Variable<int>(trackpointId);
    map['ride_id'] = Variable<int>(rideId);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    map['timestamp'] = Variable<int>(timestamp);
    if (!nullToAbsent || speed != null) {
      map['speed'] = Variable<double>(speed);
    }
    if (!nullToAbsent || altitude != null) {
      map['altitude'] = Variable<double>(altitude);
    }
    map['is_lift'] = Variable<bool>(isLift);
    return map;
  }

  TrackpointsCompanion toCompanion(bool nullToAbsent) {
    return TrackpointsCompanion(
      trackpointId: Value(trackpointId),
      rideId: Value(rideId),
      latitude: Value(latitude),
      longitude: Value(longitude),
      timestamp: Value(timestamp),
      speed: speed == null && nullToAbsent
          ? const Value.absent()
          : Value(speed),
      altitude: altitude == null && nullToAbsent
          ? const Value.absent()
          : Value(altitude),
      isLift: Value(isLift),
    );
  }

  factory Trackpoint.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Trackpoint(
      trackpointId: serializer.fromJson<int>(json['trackpointId']),
      rideId: serializer.fromJson<int>(json['rideId']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      speed: serializer.fromJson<double?>(json['speed']),
      altitude: serializer.fromJson<double?>(json['altitude']),
      isLift: serializer.fromJson<bool>(json['isLift']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackpointId': serializer.toJson<int>(trackpointId),
      'rideId': serializer.toJson<int>(rideId),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'timestamp': serializer.toJson<int>(timestamp),
      'speed': serializer.toJson<double?>(speed),
      'altitude': serializer.toJson<double?>(altitude),
      'isLift': serializer.toJson<bool>(isLift),
    };
  }

  Trackpoint copyWith({
    int? trackpointId,
    int? rideId,
    double? latitude,
    double? longitude,
    int? timestamp,
    Value<double?> speed = const Value.absent(),
    Value<double?> altitude = const Value.absent(),
    bool? isLift,
  }) => Trackpoint(
    trackpointId: trackpointId ?? this.trackpointId,
    rideId: rideId ?? this.rideId,
    latitude: latitude ?? this.latitude,
    longitude: longitude ?? this.longitude,
    timestamp: timestamp ?? this.timestamp,
    speed: speed.present ? speed.value : this.speed,
    altitude: altitude.present ? altitude.value : this.altitude,
    isLift: isLift ?? this.isLift,
  );
  Trackpoint copyWithCompanion(TrackpointsCompanion data) {
    return Trackpoint(
      trackpointId: data.trackpointId.present
          ? data.trackpointId.value
          : this.trackpointId,
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      speed: data.speed.present ? data.speed.value : this.speed,
      altitude: data.altitude.present ? data.altitude.value : this.altitude,
      isLift: data.isLift.present ? data.isLift.value : this.isLift,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Trackpoint(')
          ..write('trackpointId: $trackpointId, ')
          ..write('rideId: $rideId, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('timestamp: $timestamp, ')
          ..write('speed: $speed, ')
          ..write('altitude: $altitude, ')
          ..write('isLift: $isLift')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    trackpointId,
    rideId,
    latitude,
    longitude,
    timestamp,
    speed,
    altitude,
    isLift,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Trackpoint &&
          other.trackpointId == this.trackpointId &&
          other.rideId == this.rideId &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.timestamp == this.timestamp &&
          other.speed == this.speed &&
          other.altitude == this.altitude &&
          other.isLift == this.isLift);
}

class TrackpointsCompanion extends UpdateCompanion<Trackpoint> {
  final Value<int> trackpointId;
  final Value<int> rideId;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<int> timestamp;
  final Value<double?> speed;
  final Value<double?> altitude;
  final Value<bool> isLift;
  const TrackpointsCompanion({
    this.trackpointId = const Value.absent(),
    this.rideId = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.speed = const Value.absent(),
    this.altitude = const Value.absent(),
    this.isLift = const Value.absent(),
  });
  TrackpointsCompanion.insert({
    this.trackpointId = const Value.absent(),
    required int rideId,
    required double latitude,
    required double longitude,
    required int timestamp,
    this.speed = const Value.absent(),
    this.altitude = const Value.absent(),
    this.isLift = const Value.absent(),
  }) : rideId = Value(rideId),
       latitude = Value(latitude),
       longitude = Value(longitude),
       timestamp = Value(timestamp);
  static Insertable<Trackpoint> custom({
    Expression<int>? trackpointId,
    Expression<int>? rideId,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<int>? timestamp,
    Expression<double>? speed,
    Expression<double>? altitude,
    Expression<bool>? isLift,
  }) {
    return RawValuesInsertable({
      if (trackpointId != null) 'trackpoint_id': trackpointId,
      if (rideId != null) 'ride_id': rideId,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (timestamp != null) 'timestamp': timestamp,
      if (speed != null) 'speed': speed,
      if (altitude != null) 'altitude': altitude,
      if (isLift != null) 'is_lift': isLift,
    });
  }

  TrackpointsCompanion copyWith({
    Value<int>? trackpointId,
    Value<int>? rideId,
    Value<double>? latitude,
    Value<double>? longitude,
    Value<int>? timestamp,
    Value<double?>? speed,
    Value<double?>? altitude,
    Value<bool>? isLift,
  }) {
    return TrackpointsCompanion(
      trackpointId: trackpointId ?? this.trackpointId,
      rideId: rideId ?? this.rideId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      timestamp: timestamp ?? this.timestamp,
      speed: speed ?? this.speed,
      altitude: altitude ?? this.altitude,
      isLift: isLift ?? this.isLift,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackpointId.present) {
      map['trackpoint_id'] = Variable<int>(trackpointId.value);
    }
    if (rideId.present) {
      map['ride_id'] = Variable<int>(rideId.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (speed.present) {
      map['speed'] = Variable<double>(speed.value);
    }
    if (altitude.present) {
      map['altitude'] = Variable<double>(altitude.value);
    }
    if (isLift.present) {
      map['is_lift'] = Variable<bool>(isLift.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackpointsCompanion(')
          ..write('trackpointId: $trackpointId, ')
          ..write('rideId: $rideId, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('timestamp: $timestamp, ')
          ..write('speed: $speed, ')
          ..write('altitude: $altitude, ')
          ..write('isLift: $isLift')
          ..write(')'))
        .toString();
  }
}

class $RideOutlinesTable extends RideOutlines
    with TableInfo<$RideOutlinesTable, RideOutlineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RideOutlinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _rideIdMeta = const VerificationMeta('rideId');
  @override
  late final GeneratedColumn<int> rideId = GeneratedColumn<int>(
    'ride_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES rides (ride_id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _polylineMeta = const VerificationMeta(
    'polyline',
  );
  @override
  late final GeneratedColumn<String> polyline = GeneratedColumn<String>(
    'polyline',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _southMeta = const VerificationMeta('south');
  @override
  late final GeneratedColumn<double> south = GeneratedColumn<double>(
    'south',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _westMeta = const VerificationMeta('west');
  @override
  late final GeneratedColumn<double> west = GeneratedColumn<double>(
    'west',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _northMeta = const VerificationMeta('north');
  @override
  late final GeneratedColumn<double> north = GeneratedColumn<double>(
    'north',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _eastMeta = const VerificationMeta('east');
  @override
  late final GeneratedColumn<double> east = GeneratedColumn<double>(
    'east',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revisionMeta = const VerificationMeta(
    'revision',
  );
  @override
  late final GeneratedColumn<int> revision = GeneratedColumn<int>(
    'revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    rideId,
    polyline,
    south,
    west,
    north,
    east,
    revision,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ride_outlines';
  @override
  VerificationContext validateIntegrity(
    Insertable<RideOutlineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ride_id')) {
      context.handle(
        _rideIdMeta,
        rideId.isAcceptableOrUnknown(data['ride_id']!, _rideIdMeta),
      );
    }
    if (data.containsKey('polyline')) {
      context.handle(
        _polylineMeta,
        polyline.isAcceptableOrUnknown(data['polyline']!, _polylineMeta),
      );
    } else if (isInserting) {
      context.missing(_polylineMeta);
    }
    if (data.containsKey('south')) {
      context.handle(
        _southMeta,
        south.isAcceptableOrUnknown(data['south']!, _southMeta),
      );
    } else if (isInserting) {
      context.missing(_southMeta);
    }
    if (data.containsKey('west')) {
      context.handle(
        _westMeta,
        west.isAcceptableOrUnknown(data['west']!, _westMeta),
      );
    } else if (isInserting) {
      context.missing(_westMeta);
    }
    if (data.containsKey('north')) {
      context.handle(
        _northMeta,
        north.isAcceptableOrUnknown(data['north']!, _northMeta),
      );
    } else if (isInserting) {
      context.missing(_northMeta);
    }
    if (data.containsKey('east')) {
      context.handle(
        _eastMeta,
        east.isAcceptableOrUnknown(data['east']!, _eastMeta),
      );
    } else if (isInserting) {
      context.missing(_eastMeta);
    }
    if (data.containsKey('revision')) {
      context.handle(
        _revisionMeta,
        revision.isAcceptableOrUnknown(data['revision']!, _revisionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {rideId};
  @override
  RideOutlineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RideOutlineRow(
      rideId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ride_id'],
      )!,
      polyline: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}polyline'],
      )!,
      south: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}south'],
      )!,
      west: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}west'],
      )!,
      north: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}north'],
      )!,
      east: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}east'],
      )!,
      revision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}revision'],
      )!,
    );
  }

  @override
  $RideOutlinesTable createAlias(String alias) {
    return $RideOutlinesTable(attachedDatabase, alias);
  }
}

class RideOutlineRow extends DataClass implements Insertable<RideOutlineRow> {
  final int rideId;
  final String polyline;
  final double south;
  final double west;
  final double north;
  final double east;

  /// Raised on every rewrite of the row, so the in-memory outline cache sees
  /// a changed outline without reading the polyline again (#111).
  final int revision;
  const RideOutlineRow({
    required this.rideId,
    required this.polyline,
    required this.south,
    required this.west,
    required this.north,
    required this.east,
    required this.revision,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ride_id'] = Variable<int>(rideId);
    map['polyline'] = Variable<String>(polyline);
    map['south'] = Variable<double>(south);
    map['west'] = Variable<double>(west);
    map['north'] = Variable<double>(north);
    map['east'] = Variable<double>(east);
    map['revision'] = Variable<int>(revision);
    return map;
  }

  RideOutlinesCompanion toCompanion(bool nullToAbsent) {
    return RideOutlinesCompanion(
      rideId: Value(rideId),
      polyline: Value(polyline),
      south: Value(south),
      west: Value(west),
      north: Value(north),
      east: Value(east),
      revision: Value(revision),
    );
  }

  factory RideOutlineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RideOutlineRow(
      rideId: serializer.fromJson<int>(json['rideId']),
      polyline: serializer.fromJson<String>(json['polyline']),
      south: serializer.fromJson<double>(json['south']),
      west: serializer.fromJson<double>(json['west']),
      north: serializer.fromJson<double>(json['north']),
      east: serializer.fromJson<double>(json['east']),
      revision: serializer.fromJson<int>(json['revision']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'rideId': serializer.toJson<int>(rideId),
      'polyline': serializer.toJson<String>(polyline),
      'south': serializer.toJson<double>(south),
      'west': serializer.toJson<double>(west),
      'north': serializer.toJson<double>(north),
      'east': serializer.toJson<double>(east),
      'revision': serializer.toJson<int>(revision),
    };
  }

  RideOutlineRow copyWith({
    int? rideId,
    String? polyline,
    double? south,
    double? west,
    double? north,
    double? east,
    int? revision,
  }) => RideOutlineRow(
    rideId: rideId ?? this.rideId,
    polyline: polyline ?? this.polyline,
    south: south ?? this.south,
    west: west ?? this.west,
    north: north ?? this.north,
    east: east ?? this.east,
    revision: revision ?? this.revision,
  );
  RideOutlineRow copyWithCompanion(RideOutlinesCompanion data) {
    return RideOutlineRow(
      rideId: data.rideId.present ? data.rideId.value : this.rideId,
      polyline: data.polyline.present ? data.polyline.value : this.polyline,
      south: data.south.present ? data.south.value : this.south,
      west: data.west.present ? data.west.value : this.west,
      north: data.north.present ? data.north.value : this.north,
      east: data.east.present ? data.east.value : this.east,
      revision: data.revision.present ? data.revision.value : this.revision,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RideOutlineRow(')
          ..write('rideId: $rideId, ')
          ..write('polyline: $polyline, ')
          ..write('south: $south, ')
          ..write('west: $west, ')
          ..write('north: $north, ')
          ..write('east: $east, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(rideId, polyline, south, west, north, east, revision);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RideOutlineRow &&
          other.rideId == this.rideId &&
          other.polyline == this.polyline &&
          other.south == this.south &&
          other.west == this.west &&
          other.north == this.north &&
          other.east == this.east &&
          other.revision == this.revision);
}

class RideOutlinesCompanion extends UpdateCompanion<RideOutlineRow> {
  final Value<int> rideId;
  final Value<String> polyline;
  final Value<double> south;
  final Value<double> west;
  final Value<double> north;
  final Value<double> east;
  final Value<int> revision;
  const RideOutlinesCompanion({
    this.rideId = const Value.absent(),
    this.polyline = const Value.absent(),
    this.south = const Value.absent(),
    this.west = const Value.absent(),
    this.north = const Value.absent(),
    this.east = const Value.absent(),
    this.revision = const Value.absent(),
  });
  RideOutlinesCompanion.insert({
    this.rideId = const Value.absent(),
    required String polyline,
    required double south,
    required double west,
    required double north,
    required double east,
    this.revision = const Value.absent(),
  }) : polyline = Value(polyline),
       south = Value(south),
       west = Value(west),
       north = Value(north),
       east = Value(east);
  static Insertable<RideOutlineRow> custom({
    Expression<int>? rideId,
    Expression<String>? polyline,
    Expression<double>? south,
    Expression<double>? west,
    Expression<double>? north,
    Expression<double>? east,
    Expression<int>? revision,
  }) {
    return RawValuesInsertable({
      if (rideId != null) 'ride_id': rideId,
      if (polyline != null) 'polyline': polyline,
      if (south != null) 'south': south,
      if (west != null) 'west': west,
      if (north != null) 'north': north,
      if (east != null) 'east': east,
      if (revision != null) 'revision': revision,
    });
  }

  RideOutlinesCompanion copyWith({
    Value<int>? rideId,
    Value<String>? polyline,
    Value<double>? south,
    Value<double>? west,
    Value<double>? north,
    Value<double>? east,
    Value<int>? revision,
  }) {
    return RideOutlinesCompanion(
      rideId: rideId ?? this.rideId,
      polyline: polyline ?? this.polyline,
      south: south ?? this.south,
      west: west ?? this.west,
      north: north ?? this.north,
      east: east ?? this.east,
      revision: revision ?? this.revision,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (rideId.present) {
      map['ride_id'] = Variable<int>(rideId.value);
    }
    if (polyline.present) {
      map['polyline'] = Variable<String>(polyline.value);
    }
    if (south.present) {
      map['south'] = Variable<double>(south.value);
    }
    if (west.present) {
      map['west'] = Variable<double>(west.value);
    }
    if (north.present) {
      map['north'] = Variable<double>(north.value);
    }
    if (east.present) {
      map['east'] = Variable<double>(east.value);
    }
    if (revision.present) {
      map['revision'] = Variable<int>(revision.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RideOutlinesCompanion(')
          ..write('rideId: $rideId, ')
          ..write('polyline: $polyline, ')
          ..write('south: $south, ')
          ..write('west: $west, ')
          ..write('north: $north, ')
          ..write('east: $east, ')
          ..write('revision: $revision')
          ..write(')'))
        .toString();
  }
}

class $SavedRoutesTable extends SavedRoutes
    with TableInfo<$SavedRoutesTable, SavedRouteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavedRoutesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _savedRouteIdMeta = const VerificationMeta(
    'savedRouteId',
  );
  @override
  late final GeneratedColumn<int> savedRouteId = GeneratedColumn<int>(
    'saved_route_id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typMeta = const VerificationMeta('typ');
  @override
  late final GeneratedColumn<String> typ = GeneratedColumn<String>(
    'typ',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pointsMeta = const VerificationMeta('points');
  @override
  late final GeneratedColumn<Uint8List> points = GeneratedColumn<Uint8List>(
    'points',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pointCountMeta = const VerificationMeta(
    'pointCount',
  );
  @override
  late final GeneratedColumn<int> pointCount = GeneratedColumn<int>(
    'point_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fingerprintMeta = const VerificationMeta(
    'fingerprint',
  );
  @override
  late final GeneratedColumn<String> fingerprint = GeneratedColumn<String>(
    'fingerprint',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _savedAtMeta = const VerificationMeta(
    'savedAt',
  );
  @override
  late final GeneratedColumn<int> savedAt = GeneratedColumn<int>(
    'saved_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    savedRouteId,
    title,
    typ,
    points,
    pointCount,
    distanceM,
    fingerprint,
    savedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_routes';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavedRouteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('saved_route_id')) {
      context.handle(
        _savedRouteIdMeta,
        savedRouteId.isAcceptableOrUnknown(
          data['saved_route_id']!,
          _savedRouteIdMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('typ')) {
      context.handle(
        _typMeta,
        typ.isAcceptableOrUnknown(data['typ']!, _typMeta),
      );
    } else if (isInserting) {
      context.missing(_typMeta);
    }
    if (data.containsKey('points')) {
      context.handle(
        _pointsMeta,
        points.isAcceptableOrUnknown(data['points']!, _pointsMeta),
      );
    } else if (isInserting) {
      context.missing(_pointsMeta);
    }
    if (data.containsKey('point_count')) {
      context.handle(
        _pointCountMeta,
        pointCount.isAcceptableOrUnknown(data['point_count']!, _pointCountMeta),
      );
    } else if (isInserting) {
      context.missing(_pointCountMeta);
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    } else if (isInserting) {
      context.missing(_distanceMMeta);
    }
    if (data.containsKey('fingerprint')) {
      context.handle(
        _fingerprintMeta,
        fingerprint.isAcceptableOrUnknown(
          data['fingerprint']!,
          _fingerprintMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fingerprintMeta);
    }
    if (data.containsKey('saved_at')) {
      context.handle(
        _savedAtMeta,
        savedAt.isAcceptableOrUnknown(data['saved_at']!, _savedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_savedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {savedRouteId};
  @override
  SavedRouteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedRouteRow(
      savedRouteId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}saved_route_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      typ: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}typ'],
      )!,
      points: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}points'],
      )!,
      pointCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}point_count'],
      )!,
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      )!,
      fingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fingerprint'],
      )!,
      savedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}saved_at'],
      )!,
    );
  }

  @override
  $SavedRoutesTable createAlias(String alias) {
    return $SavedRoutesTable(attachedDatabase, alias);
  }
}

class SavedRouteRow extends DataClass implements Insertable<SavedRouteRow> {
  final int savedRouteId;
  final String title;

  /// The stored id of an `ActivityType`.
  final String typ;
  final Uint8List points;
  final int pointCount;
  final double distanceM;
  final String fingerprint;
  final int savedAt;
  const SavedRouteRow({
    required this.savedRouteId,
    required this.title,
    required this.typ,
    required this.points,
    required this.pointCount,
    required this.distanceM,
    required this.fingerprint,
    required this.savedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['saved_route_id'] = Variable<int>(savedRouteId);
    map['title'] = Variable<String>(title);
    map['typ'] = Variable<String>(typ);
    map['points'] = Variable<Uint8List>(points);
    map['point_count'] = Variable<int>(pointCount);
    map['distance_m'] = Variable<double>(distanceM);
    map['fingerprint'] = Variable<String>(fingerprint);
    map['saved_at'] = Variable<int>(savedAt);
    return map;
  }

  SavedRoutesCompanion toCompanion(bool nullToAbsent) {
    return SavedRoutesCompanion(
      savedRouteId: Value(savedRouteId),
      title: Value(title),
      typ: Value(typ),
      points: Value(points),
      pointCount: Value(pointCount),
      distanceM: Value(distanceM),
      fingerprint: Value(fingerprint),
      savedAt: Value(savedAt),
    );
  }

  factory SavedRouteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedRouteRow(
      savedRouteId: serializer.fromJson<int>(json['savedRouteId']),
      title: serializer.fromJson<String>(json['title']),
      typ: serializer.fromJson<String>(json['typ']),
      points: serializer.fromJson<Uint8List>(json['points']),
      pointCount: serializer.fromJson<int>(json['pointCount']),
      distanceM: serializer.fromJson<double>(json['distanceM']),
      fingerprint: serializer.fromJson<String>(json['fingerprint']),
      savedAt: serializer.fromJson<int>(json['savedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'savedRouteId': serializer.toJson<int>(savedRouteId),
      'title': serializer.toJson<String>(title),
      'typ': serializer.toJson<String>(typ),
      'points': serializer.toJson<Uint8List>(points),
      'pointCount': serializer.toJson<int>(pointCount),
      'distanceM': serializer.toJson<double>(distanceM),
      'fingerprint': serializer.toJson<String>(fingerprint),
      'savedAt': serializer.toJson<int>(savedAt),
    };
  }

  SavedRouteRow copyWith({
    int? savedRouteId,
    String? title,
    String? typ,
    Uint8List? points,
    int? pointCount,
    double? distanceM,
    String? fingerprint,
    int? savedAt,
  }) => SavedRouteRow(
    savedRouteId: savedRouteId ?? this.savedRouteId,
    title: title ?? this.title,
    typ: typ ?? this.typ,
    points: points ?? this.points,
    pointCount: pointCount ?? this.pointCount,
    distanceM: distanceM ?? this.distanceM,
    fingerprint: fingerprint ?? this.fingerprint,
    savedAt: savedAt ?? this.savedAt,
  );
  SavedRouteRow copyWithCompanion(SavedRoutesCompanion data) {
    return SavedRouteRow(
      savedRouteId: data.savedRouteId.present
          ? data.savedRouteId.value
          : this.savedRouteId,
      title: data.title.present ? data.title.value : this.title,
      typ: data.typ.present ? data.typ.value : this.typ,
      points: data.points.present ? data.points.value : this.points,
      pointCount: data.pointCount.present
          ? data.pointCount.value
          : this.pointCount,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      fingerprint: data.fingerprint.present
          ? data.fingerprint.value
          : this.fingerprint,
      savedAt: data.savedAt.present ? data.savedAt.value : this.savedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedRouteRow(')
          ..write('savedRouteId: $savedRouteId, ')
          ..write('title: $title, ')
          ..write('typ: $typ, ')
          ..write('points: $points, ')
          ..write('pointCount: $pointCount, ')
          ..write('distanceM: $distanceM, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('savedAt: $savedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    savedRouteId,
    title,
    typ,
    $driftBlobEquality.hash(points),
    pointCount,
    distanceM,
    fingerprint,
    savedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedRouteRow &&
          other.savedRouteId == this.savedRouteId &&
          other.title == this.title &&
          other.typ == this.typ &&
          $driftBlobEquality.equals(other.points, this.points) &&
          other.pointCount == this.pointCount &&
          other.distanceM == this.distanceM &&
          other.fingerprint == this.fingerprint &&
          other.savedAt == this.savedAt);
}

class SavedRoutesCompanion extends UpdateCompanion<SavedRouteRow> {
  final Value<int> savedRouteId;
  final Value<String> title;
  final Value<String> typ;
  final Value<Uint8List> points;
  final Value<int> pointCount;
  final Value<double> distanceM;
  final Value<String> fingerprint;
  final Value<int> savedAt;
  const SavedRoutesCompanion({
    this.savedRouteId = const Value.absent(),
    this.title = const Value.absent(),
    this.typ = const Value.absent(),
    this.points = const Value.absent(),
    this.pointCount = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.fingerprint = const Value.absent(),
    this.savedAt = const Value.absent(),
  });
  SavedRoutesCompanion.insert({
    this.savedRouteId = const Value.absent(),
    required String title,
    required String typ,
    required Uint8List points,
    required int pointCount,
    required double distanceM,
    required String fingerprint,
    required int savedAt,
  }) : title = Value(title),
       typ = Value(typ),
       points = Value(points),
       pointCount = Value(pointCount),
       distanceM = Value(distanceM),
       fingerprint = Value(fingerprint),
       savedAt = Value(savedAt);
  static Insertable<SavedRouteRow> custom({
    Expression<int>? savedRouteId,
    Expression<String>? title,
    Expression<String>? typ,
    Expression<Uint8List>? points,
    Expression<int>? pointCount,
    Expression<double>? distanceM,
    Expression<String>? fingerprint,
    Expression<int>? savedAt,
  }) {
    return RawValuesInsertable({
      if (savedRouteId != null) 'saved_route_id': savedRouteId,
      if (title != null) 'title': title,
      if (typ != null) 'typ': typ,
      if (points != null) 'points': points,
      if (pointCount != null) 'point_count': pointCount,
      if (distanceM != null) 'distance_m': distanceM,
      if (fingerprint != null) 'fingerprint': fingerprint,
      if (savedAt != null) 'saved_at': savedAt,
    });
  }

  SavedRoutesCompanion copyWith({
    Value<int>? savedRouteId,
    Value<String>? title,
    Value<String>? typ,
    Value<Uint8List>? points,
    Value<int>? pointCount,
    Value<double>? distanceM,
    Value<String>? fingerprint,
    Value<int>? savedAt,
  }) {
    return SavedRoutesCompanion(
      savedRouteId: savedRouteId ?? this.savedRouteId,
      title: title ?? this.title,
      typ: typ ?? this.typ,
      points: points ?? this.points,
      pointCount: pointCount ?? this.pointCount,
      distanceM: distanceM ?? this.distanceM,
      fingerprint: fingerprint ?? this.fingerprint,
      savedAt: savedAt ?? this.savedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (savedRouteId.present) {
      map['saved_route_id'] = Variable<int>(savedRouteId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (typ.present) {
      map['typ'] = Variable<String>(typ.value);
    }
    if (points.present) {
      map['points'] = Variable<Uint8List>(points.value);
    }
    if (pointCount.present) {
      map['point_count'] = Variable<int>(pointCount.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (fingerprint.present) {
      map['fingerprint'] = Variable<String>(fingerprint.value);
    }
    if (savedAt.present) {
      map['saved_at'] = Variable<int>(savedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedRoutesCompanion(')
          ..write('savedRouteId: $savedRouteId, ')
          ..write('title: $title, ')
          ..write('typ: $typ, ')
          ..write('points: $points, ')
          ..write('pointCount: $pointCount, ')
          ..write('distanceM: $distanceM, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('savedAt: $savedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $RidesTable rides = $RidesTable(this);
  late final $TrackpointsTable trackpoints = $TrackpointsTable(this);
  late final $RideOutlinesTable rideOutlines = $RideOutlinesTable(this);
  late final $SavedRoutesTable savedRoutes = $SavedRoutesTable(this);
  late final Index trackpointsRideId = Index(
    'trackpoints_ride_id',
    'CREATE INDEX trackpoints_ride_id ON trackpoints (ride_id)',
  );
  late final RideDao rideDao = RideDao(this as AppDatabase);
  late final TrackpointDao trackpointDao = TrackpointDao(this as AppDatabase);
  late final OutlineDao outlineDao = OutlineDao(this as AppDatabase);
  late final SavedRouteDao savedRouteDao = SavedRouteDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    rides,
    trackpoints,
    rideOutlines,
    savedRoutes,
    trackpointsRideId,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'rides',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('rides', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'rides',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('trackpoints', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'rides',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('ride_outlines', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$RidesTableCreateCompanionBuilder =
    RidesCompanion Function({
      Value<int> rideId,
      Value<String?> description,
      Value<String?> typ,
      Value<int?> startTime,
      Value<int?> endTime,
      Value<int?> date,
      Value<String?> comment,
      Value<bool> isFavorite,
      Value<int?> favoritedAt,
      Value<double?> distanceMetres,
      Value<int?> durationMs,
      Value<double?> avgSpeedKmh,
      Value<double?> maxSpeedKmh,
      Value<bool> hasRoute,
      Value<int?> followedRideId,
      Value<double?> followCoverage,
      Value<int?> followRouteMs,
      Value<double?> ascentM,
      Value<double?> descentM,
      Value<int?> liftMs,
      Value<int?> liftCount,
    });
typedef $$RidesTableUpdateCompanionBuilder =
    RidesCompanion Function({
      Value<int> rideId,
      Value<String?> description,
      Value<String?> typ,
      Value<int?> startTime,
      Value<int?> endTime,
      Value<int?> date,
      Value<String?> comment,
      Value<bool> isFavorite,
      Value<int?> favoritedAt,
      Value<double?> distanceMetres,
      Value<int?> durationMs,
      Value<double?> avgSpeedKmh,
      Value<double?> maxSpeedKmh,
      Value<bool> hasRoute,
      Value<int?> followedRideId,
      Value<double?> followCoverage,
      Value<int?> followRouteMs,
      Value<double?> ascentM,
      Value<double?> descentM,
      Value<int?> liftMs,
      Value<int?> liftCount,
    });

final class $$RidesTableReferences
    extends BaseReferences<_$AppDatabase, $RidesTable, Ride> {
  $$RidesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RidesTable _followedRideIdTable(_$AppDatabase db) =>
      db.rides.createAlias('rides__followed_ride_id__rides__ride_id');

  $$RidesTableProcessedTableManager? get followedRideId {
    final $_column = $_itemColumn<int>('followed_ride_id');
    if ($_column == null) return null;
    final manager = $$RidesTableTableManager(
      $_db,
      $_db.rides,
    ).filter((f) => f.rideId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_followedRideIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$TrackpointsTable, List<Trackpoint>>
  _trackpointsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.trackpoints,
    aliasName: 'rides__ride_id__trackpoints__ride_id',
  );

  $$TrackpointsTableProcessedTableManager get trackpointsRefs {
    final manager = $$TrackpointsTableTableManager(
      $_db,
      $_db.trackpoints,
    ).filter((f) => f.rideId.rideId.sqlEquals($_itemColumn<int>('ride_id')!));

    final cache = $_typedResult.readTableOrNull(_trackpointsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$RideOutlinesTable, List<RideOutlineRow>>
  _rideOutlinesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.rideOutlines,
    aliasName: 'rides__ride_id__ride_outlines__ride_id',
  );

  $$RideOutlinesTableProcessedTableManager get rideOutlinesRefs {
    final manager = $$RideOutlinesTableTableManager(
      $_db,
      $_db.rideOutlines,
    ).filter((f) => f.rideId.rideId.sqlEquals($_itemColumn<int>('ride_id')!));

    final cache = $_typedResult.readTableOrNull(_rideOutlinesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RidesTableFilterComposer extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get typ => $composableBuilder(
    column: $table.typ,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get favoritedAt => $composableBuilder(
    column: $table.favoritedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceMetres => $composableBuilder(
    column: $table.distanceMetres,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get avgSpeedKmh => $composableBuilder(
    column: $table.avgSpeedKmh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get maxSpeedKmh => $composableBuilder(
    column: $table.maxSpeedKmh,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hasRoute => $composableBuilder(
    column: $table.hasRoute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get followCoverage => $composableBuilder(
    column: $table.followCoverage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get followRouteMs => $composableBuilder(
    column: $table.followRouteMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get ascentM => $composableBuilder(
    column: $table.ascentM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get descentM => $composableBuilder(
    column: $table.descentM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get liftMs => $composableBuilder(
    column: $table.liftMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get liftCount => $composableBuilder(
    column: $table.liftCount,
    builder: (column) => ColumnFilters(column),
  );

  $$RidesTableFilterComposer get followedRideId {
    final $$RidesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.followedRideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableFilterComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> trackpointsRefs(
    Expression<bool> Function($$TrackpointsTableFilterComposer f) f,
  ) {
    final $$TrackpointsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.trackpoints,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackpointsTableFilterComposer(
            $db: $db,
            $table: $db.trackpoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> rideOutlinesRefs(
    Expression<bool> Function($$RideOutlinesTableFilterComposer f) f,
  ) {
    final $$RideOutlinesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.rideOutlines,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RideOutlinesTableFilterComposer(
            $db: $db,
            $table: $db.rideOutlines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RidesTableOrderingComposer
    extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get rideId => $composableBuilder(
    column: $table.rideId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get typ => $composableBuilder(
    column: $table.typ,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startTime => $composableBuilder(
    column: $table.startTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endTime => $composableBuilder(
    column: $table.endTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get favoritedAt => $composableBuilder(
    column: $table.favoritedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceMetres => $composableBuilder(
    column: $table.distanceMetres,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get avgSpeedKmh => $composableBuilder(
    column: $table.avgSpeedKmh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get maxSpeedKmh => $composableBuilder(
    column: $table.maxSpeedKmh,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hasRoute => $composableBuilder(
    column: $table.hasRoute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get followCoverage => $composableBuilder(
    column: $table.followCoverage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get followRouteMs => $composableBuilder(
    column: $table.followRouteMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get ascentM => $composableBuilder(
    column: $table.ascentM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get descentM => $composableBuilder(
    column: $table.descentM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get liftMs => $composableBuilder(
    column: $table.liftMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get liftCount => $composableBuilder(
    column: $table.liftCount,
    builder: (column) => ColumnOrderings(column),
  );

  $$RidesTableOrderingComposer get followedRideId {
    final $$RidesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.followedRideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableOrderingComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RidesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RidesTable> {
  $$RidesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get rideId =>
      $composableBuilder(column: $table.rideId, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get typ =>
      $composableBuilder(column: $table.typ, builder: (column) => column);

  GeneratedColumn<int> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<int> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<int> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<String> get comment =>
      $composableBuilder(column: $table.comment, builder: (column) => column);

  GeneratedColumn<bool> get isFavorite => $composableBuilder(
    column: $table.isFavorite,
    builder: (column) => column,
  );

  GeneratedColumn<int> get favoritedAt => $composableBuilder(
    column: $table.favoritedAt,
    builder: (column) => column,
  );

  GeneratedColumn<double> get distanceMetres => $composableBuilder(
    column: $table.distanceMetres,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get avgSpeedKmh => $composableBuilder(
    column: $table.avgSpeedKmh,
    builder: (column) => column,
  );

  GeneratedColumn<double> get maxSpeedKmh => $composableBuilder(
    column: $table.maxSpeedKmh,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hasRoute =>
      $composableBuilder(column: $table.hasRoute, builder: (column) => column);

  GeneratedColumn<double> get followCoverage => $composableBuilder(
    column: $table.followCoverage,
    builder: (column) => column,
  );

  GeneratedColumn<int> get followRouteMs => $composableBuilder(
    column: $table.followRouteMs,
    builder: (column) => column,
  );

  GeneratedColumn<double> get ascentM =>
      $composableBuilder(column: $table.ascentM, builder: (column) => column);

  GeneratedColumn<double> get descentM =>
      $composableBuilder(column: $table.descentM, builder: (column) => column);

  GeneratedColumn<int> get liftMs =>
      $composableBuilder(column: $table.liftMs, builder: (column) => column);

  GeneratedColumn<int> get liftCount =>
      $composableBuilder(column: $table.liftCount, builder: (column) => column);

  $$RidesTableAnnotationComposer get followedRideId {
    final $$RidesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.followedRideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableAnnotationComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> trackpointsRefs<T extends Object>(
    Expression<T> Function($$TrackpointsTableAnnotationComposer a) f,
  ) {
    final $$TrackpointsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.trackpoints,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackpointsTableAnnotationComposer(
            $db: $db,
            $table: $db.trackpoints,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> rideOutlinesRefs<T extends Object>(
    Expression<T> Function($$RideOutlinesTableAnnotationComposer a) f,
  ) {
    final $$RideOutlinesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.rideOutlines,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RideOutlinesTableAnnotationComposer(
            $db: $db,
            $table: $db.rideOutlines,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RidesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RidesTable,
          Ride,
          $$RidesTableFilterComposer,
          $$RidesTableOrderingComposer,
          $$RidesTableAnnotationComposer,
          $$RidesTableCreateCompanionBuilder,
          $$RidesTableUpdateCompanionBuilder,
          (Ride, $$RidesTableReferences),
          Ride,
          PrefetchHooks Function({
            bool followedRideId,
            bool trackpointsRefs,
            bool rideOutlinesRefs,
          })
        > {
  $$RidesTableTableManager(_$AppDatabase db, $RidesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RidesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RidesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RidesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> rideId = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> typ = const Value.absent(),
                Value<int?> startTime = const Value.absent(),
                Value<int?> endTime = const Value.absent(),
                Value<int?> date = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<int?> favoritedAt = const Value.absent(),
                Value<double?> distanceMetres = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<double?> avgSpeedKmh = const Value.absent(),
                Value<double?> maxSpeedKmh = const Value.absent(),
                Value<bool> hasRoute = const Value.absent(),
                Value<int?> followedRideId = const Value.absent(),
                Value<double?> followCoverage = const Value.absent(),
                Value<int?> followRouteMs = const Value.absent(),
                Value<double?> ascentM = const Value.absent(),
                Value<double?> descentM = const Value.absent(),
                Value<int?> liftMs = const Value.absent(),
                Value<int?> liftCount = const Value.absent(),
              }) => RidesCompanion(
                rideId: rideId,
                description: description,
                typ: typ,
                startTime: startTime,
                endTime: endTime,
                date: date,
                comment: comment,
                isFavorite: isFavorite,
                favoritedAt: favoritedAt,
                distanceMetres: distanceMetres,
                durationMs: durationMs,
                avgSpeedKmh: avgSpeedKmh,
                maxSpeedKmh: maxSpeedKmh,
                hasRoute: hasRoute,
                followedRideId: followedRideId,
                followCoverage: followCoverage,
                followRouteMs: followRouteMs,
                ascentM: ascentM,
                descentM: descentM,
                liftMs: liftMs,
                liftCount: liftCount,
              ),
          createCompanionCallback:
              ({
                Value<int> rideId = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> typ = const Value.absent(),
                Value<int?> startTime = const Value.absent(),
                Value<int?> endTime = const Value.absent(),
                Value<int?> date = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<bool> isFavorite = const Value.absent(),
                Value<int?> favoritedAt = const Value.absent(),
                Value<double?> distanceMetres = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<double?> avgSpeedKmh = const Value.absent(),
                Value<double?> maxSpeedKmh = const Value.absent(),
                Value<bool> hasRoute = const Value.absent(),
                Value<int?> followedRideId = const Value.absent(),
                Value<double?> followCoverage = const Value.absent(),
                Value<int?> followRouteMs = const Value.absent(),
                Value<double?> ascentM = const Value.absent(),
                Value<double?> descentM = const Value.absent(),
                Value<int?> liftMs = const Value.absent(),
                Value<int?> liftCount = const Value.absent(),
              }) => RidesCompanion.insert(
                rideId: rideId,
                description: description,
                typ: typ,
                startTime: startTime,
                endTime: endTime,
                date: date,
                comment: comment,
                isFavorite: isFavorite,
                favoritedAt: favoritedAt,
                distanceMetres: distanceMetres,
                durationMs: durationMs,
                avgSpeedKmh: avgSpeedKmh,
                maxSpeedKmh: maxSpeedKmh,
                hasRoute: hasRoute,
                followedRideId: followedRideId,
                followCoverage: followCoverage,
                followRouteMs: followRouteMs,
                ascentM: ascentM,
                descentM: descentM,
                liftMs: liftMs,
                liftCount: liftCount,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$RidesTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                followedRideId = false,
                trackpointsRefs = false,
                rideOutlinesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (trackpointsRefs) db.trackpoints,
                    if (rideOutlinesRefs) db.rideOutlines,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (followedRideId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.followedRideId,
                                    referencedTable: $$RidesTableReferences
                                        ._followedRideIdTable(db),
                                    referencedColumn: $$RidesTableReferences
                                        ._followedRideIdTable(db)
                                        .rideId,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (trackpointsRefs)
                        await $_getPrefetchedData<
                          Ride,
                          $RidesTable,
                          Trackpoint
                        >(
                          currentTable: table,
                          referencedTable: $$RidesTableReferences
                              ._trackpointsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RidesTableReferences(
                                db,
                                table,
                                p0,
                              ).trackpointsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.rideId == item.rideId,
                              ),
                          typedResults: items,
                        ),
                      if (rideOutlinesRefs)
                        await $_getPrefetchedData<
                          Ride,
                          $RidesTable,
                          RideOutlineRow
                        >(
                          currentTable: table,
                          referencedTable: $$RidesTableReferences
                              ._rideOutlinesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RidesTableReferences(
                                db,
                                table,
                                p0,
                              ).rideOutlinesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.rideId == item.rideId,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RidesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RidesTable,
      Ride,
      $$RidesTableFilterComposer,
      $$RidesTableOrderingComposer,
      $$RidesTableAnnotationComposer,
      $$RidesTableCreateCompanionBuilder,
      $$RidesTableUpdateCompanionBuilder,
      (Ride, $$RidesTableReferences),
      Ride,
      PrefetchHooks Function({
        bool followedRideId,
        bool trackpointsRefs,
        bool rideOutlinesRefs,
      })
    >;
typedef $$TrackpointsTableCreateCompanionBuilder =
    TrackpointsCompanion Function({
      Value<int> trackpointId,
      required int rideId,
      required double latitude,
      required double longitude,
      required int timestamp,
      Value<double?> speed,
      Value<double?> altitude,
      Value<bool> isLift,
    });
typedef $$TrackpointsTableUpdateCompanionBuilder =
    TrackpointsCompanion Function({
      Value<int> trackpointId,
      Value<int> rideId,
      Value<double> latitude,
      Value<double> longitude,
      Value<int> timestamp,
      Value<double?> speed,
      Value<double?> altitude,
      Value<bool> isLift,
    });

final class $$TrackpointsTableReferences
    extends BaseReferences<_$AppDatabase, $TrackpointsTable, Trackpoint> {
  $$TrackpointsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RidesTable _rideIdTable(_$AppDatabase db) =>
      db.rides.createAlias('trackpoints__ride_id__rides__ride_id');

  $$RidesTableProcessedTableManager get rideId {
    final $_column = $_itemColumn<int>('ride_id')!;

    final manager = $$RidesTableTableManager(
      $_db,
      $_db.rides,
    ).filter((f) => f.rideId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_rideIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TrackpointsTableFilterComposer
    extends Composer<_$AppDatabase, $TrackpointsTable> {
  $$TrackpointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get trackpointId => $composableBuilder(
    column: $table.trackpointId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get speed => $composableBuilder(
    column: $table.speed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isLift => $composableBuilder(
    column: $table.isLift,
    builder: (column) => ColumnFilters(column),
  );

  $$RidesTableFilterComposer get rideId {
    final $$RidesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableFilterComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackpointsTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackpointsTable> {
  $$TrackpointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get trackpointId => $composableBuilder(
    column: $table.trackpointId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get latitude => $composableBuilder(
    column: $table.latitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get longitude => $composableBuilder(
    column: $table.longitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get speed => $composableBuilder(
    column: $table.speed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get altitude => $composableBuilder(
    column: $table.altitude,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isLift => $composableBuilder(
    column: $table.isLift,
    builder: (column) => ColumnOrderings(column),
  );

  $$RidesTableOrderingComposer get rideId {
    final $$RidesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableOrderingComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackpointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackpointsTable> {
  $$TrackpointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get trackpointId => $composableBuilder(
    column: $table.trackpointId,
    builder: (column) => column,
  );

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<double> get speed =>
      $composableBuilder(column: $table.speed, builder: (column) => column);

  GeneratedColumn<double> get altitude =>
      $composableBuilder(column: $table.altitude, builder: (column) => column);

  GeneratedColumn<bool> get isLift =>
      $composableBuilder(column: $table.isLift, builder: (column) => column);

  $$RidesTableAnnotationComposer get rideId {
    final $$RidesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableAnnotationComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackpointsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackpointsTable,
          Trackpoint,
          $$TrackpointsTableFilterComposer,
          $$TrackpointsTableOrderingComposer,
          $$TrackpointsTableAnnotationComposer,
          $$TrackpointsTableCreateCompanionBuilder,
          $$TrackpointsTableUpdateCompanionBuilder,
          (Trackpoint, $$TrackpointsTableReferences),
          Trackpoint,
          PrefetchHooks Function({bool rideId})
        > {
  $$TrackpointsTableTableManager(_$AppDatabase db, $TrackpointsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackpointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackpointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackpointsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> trackpointId = const Value.absent(),
                Value<int> rideId = const Value.absent(),
                Value<double> latitude = const Value.absent(),
                Value<double> longitude = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<double?> speed = const Value.absent(),
                Value<double?> altitude = const Value.absent(),
                Value<bool> isLift = const Value.absent(),
              }) => TrackpointsCompanion(
                trackpointId: trackpointId,
                rideId: rideId,
                latitude: latitude,
                longitude: longitude,
                timestamp: timestamp,
                speed: speed,
                altitude: altitude,
                isLift: isLift,
              ),
          createCompanionCallback:
              ({
                Value<int> trackpointId = const Value.absent(),
                required int rideId,
                required double latitude,
                required double longitude,
                required int timestamp,
                Value<double?> speed = const Value.absent(),
                Value<double?> altitude = const Value.absent(),
                Value<bool> isLift = const Value.absent(),
              }) => TrackpointsCompanion.insert(
                trackpointId: trackpointId,
                rideId: rideId,
                latitude: latitude,
                longitude: longitude,
                timestamp: timestamp,
                speed: speed,
                altitude: altitude,
                isLift: isLift,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$TrackpointsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({rideId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (rideId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.rideId,
                                referencedTable: $$TrackpointsTableReferences
                                    ._rideIdTable(db),
                                referencedColumn: $$TrackpointsTableReferences
                                    ._rideIdTable(db)
                                    .rideId,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$TrackpointsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackpointsTable,
      Trackpoint,
      $$TrackpointsTableFilterComposer,
      $$TrackpointsTableOrderingComposer,
      $$TrackpointsTableAnnotationComposer,
      $$TrackpointsTableCreateCompanionBuilder,
      $$TrackpointsTableUpdateCompanionBuilder,
      (Trackpoint, $$TrackpointsTableReferences),
      Trackpoint,
      PrefetchHooks Function({bool rideId})
    >;
typedef $$RideOutlinesTableCreateCompanionBuilder =
    RideOutlinesCompanion Function({
      Value<int> rideId,
      required String polyline,
      required double south,
      required double west,
      required double north,
      required double east,
      Value<int> revision,
    });
typedef $$RideOutlinesTableUpdateCompanionBuilder =
    RideOutlinesCompanion Function({
      Value<int> rideId,
      Value<String> polyline,
      Value<double> south,
      Value<double> west,
      Value<double> north,
      Value<double> east,
      Value<int> revision,
    });

final class $$RideOutlinesTableReferences
    extends BaseReferences<_$AppDatabase, $RideOutlinesTable, RideOutlineRow> {
  $$RideOutlinesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $RidesTable _rideIdTable(_$AppDatabase db) =>
      db.rides.createAlias('ride_outlines__ride_id__rides__ride_id');

  $$RidesTableProcessedTableManager get rideId {
    final $_column = $_itemColumn<int>('ride_id')!;

    final manager = $$RidesTableTableManager(
      $_db,
      $_db.rides,
    ).filter((f) => f.rideId.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_rideIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RideOutlinesTableFilterComposer
    extends Composer<_$AppDatabase, $RideOutlinesTable> {
  $$RideOutlinesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get polyline => $composableBuilder(
    column: $table.polyline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get south => $composableBuilder(
    column: $table.south,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get west => $composableBuilder(
    column: $table.west,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get north => $composableBuilder(
    column: $table.north,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get east => $composableBuilder(
    column: $table.east,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnFilters(column),
  );

  $$RidesTableFilterComposer get rideId {
    final $$RidesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableFilterComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RideOutlinesTableOrderingComposer
    extends Composer<_$AppDatabase, $RideOutlinesTable> {
  $$RideOutlinesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get polyline => $composableBuilder(
    column: $table.polyline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get south => $composableBuilder(
    column: $table.south,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get west => $composableBuilder(
    column: $table.west,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get north => $composableBuilder(
    column: $table.north,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get east => $composableBuilder(
    column: $table.east,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get revision => $composableBuilder(
    column: $table.revision,
    builder: (column) => ColumnOrderings(column),
  );

  $$RidesTableOrderingComposer get rideId {
    final $$RidesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableOrderingComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RideOutlinesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RideOutlinesTable> {
  $$RideOutlinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get polyline =>
      $composableBuilder(column: $table.polyline, builder: (column) => column);

  GeneratedColumn<double> get south =>
      $composableBuilder(column: $table.south, builder: (column) => column);

  GeneratedColumn<double> get west =>
      $composableBuilder(column: $table.west, builder: (column) => column);

  GeneratedColumn<double> get north =>
      $composableBuilder(column: $table.north, builder: (column) => column);

  GeneratedColumn<double> get east =>
      $composableBuilder(column: $table.east, builder: (column) => column);

  GeneratedColumn<int> get revision =>
      $composableBuilder(column: $table.revision, builder: (column) => column);

  $$RidesTableAnnotationComposer get rideId {
    final $$RidesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.rideId,
      referencedTable: $db.rides,
      getReferencedColumn: (t) => t.rideId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RidesTableAnnotationComposer(
            $db: $db,
            $table: $db.rides,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RideOutlinesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RideOutlinesTable,
          RideOutlineRow,
          $$RideOutlinesTableFilterComposer,
          $$RideOutlinesTableOrderingComposer,
          $$RideOutlinesTableAnnotationComposer,
          $$RideOutlinesTableCreateCompanionBuilder,
          $$RideOutlinesTableUpdateCompanionBuilder,
          (RideOutlineRow, $$RideOutlinesTableReferences),
          RideOutlineRow,
          PrefetchHooks Function({bool rideId})
        > {
  $$RideOutlinesTableTableManager(_$AppDatabase db, $RideOutlinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RideOutlinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RideOutlinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RideOutlinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> rideId = const Value.absent(),
                Value<String> polyline = const Value.absent(),
                Value<double> south = const Value.absent(),
                Value<double> west = const Value.absent(),
                Value<double> north = const Value.absent(),
                Value<double> east = const Value.absent(),
                Value<int> revision = const Value.absent(),
              }) => RideOutlinesCompanion(
                rideId: rideId,
                polyline: polyline,
                south: south,
                west: west,
                north: north,
                east: east,
                revision: revision,
              ),
          createCompanionCallback:
              ({
                Value<int> rideId = const Value.absent(),
                required String polyline,
                required double south,
                required double west,
                required double north,
                required double east,
                Value<int> revision = const Value.absent(),
              }) => RideOutlinesCompanion.insert(
                rideId: rideId,
                polyline: polyline,
                south: south,
                west: west,
                north: north,
                east: east,
                revision: revision,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$RideOutlinesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({rideId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (rideId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.rideId,
                                referencedTable: $$RideOutlinesTableReferences
                                    ._rideIdTable(db),
                                referencedColumn: $$RideOutlinesTableReferences
                                    ._rideIdTable(db)
                                    .rideId,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RideOutlinesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RideOutlinesTable,
      RideOutlineRow,
      $$RideOutlinesTableFilterComposer,
      $$RideOutlinesTableOrderingComposer,
      $$RideOutlinesTableAnnotationComposer,
      $$RideOutlinesTableCreateCompanionBuilder,
      $$RideOutlinesTableUpdateCompanionBuilder,
      (RideOutlineRow, $$RideOutlinesTableReferences),
      RideOutlineRow,
      PrefetchHooks Function({bool rideId})
    >;
typedef $$SavedRoutesTableCreateCompanionBuilder =
    SavedRoutesCompanion Function({
      Value<int> savedRouteId,
      required String title,
      required String typ,
      required Uint8List points,
      required int pointCount,
      required double distanceM,
      required String fingerprint,
      required int savedAt,
    });
typedef $$SavedRoutesTableUpdateCompanionBuilder =
    SavedRoutesCompanion Function({
      Value<int> savedRouteId,
      Value<String> title,
      Value<String> typ,
      Value<Uint8List> points,
      Value<int> pointCount,
      Value<double> distanceM,
      Value<String> fingerprint,
      Value<int> savedAt,
    });

class $$SavedRoutesTableFilterComposer
    extends Composer<_$AppDatabase, $SavedRoutesTable> {
  $$SavedRoutesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get savedRouteId => $composableBuilder(
    column: $table.savedRouteId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get typ => $composableBuilder(
    column: $table.typ,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get points => $composableBuilder(
    column: $table.points,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get savedAt => $composableBuilder(
    column: $table.savedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SavedRoutesTableOrderingComposer
    extends Composer<_$AppDatabase, $SavedRoutesTable> {
  $$SavedRoutesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get savedRouteId => $composableBuilder(
    column: $table.savedRouteId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get typ => $composableBuilder(
    column: $table.typ,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get points => $composableBuilder(
    column: $table.points,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get savedAt => $composableBuilder(
    column: $table.savedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SavedRoutesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SavedRoutesTable> {
  $$SavedRoutesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get savedRouteId => $composableBuilder(
    column: $table.savedRouteId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get typ =>
      $composableBuilder(column: $table.typ, builder: (column) => column);

  GeneratedColumn<Uint8List> get points =>
      $composableBuilder(column: $table.points, builder: (column) => column);

  GeneratedColumn<int> get pointCount => $composableBuilder(
    column: $table.pointCount,
    builder: (column) => column,
  );

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<int> get savedAt =>
      $composableBuilder(column: $table.savedAt, builder: (column) => column);
}

class $$SavedRoutesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SavedRoutesTable,
          SavedRouteRow,
          $$SavedRoutesTableFilterComposer,
          $$SavedRoutesTableOrderingComposer,
          $$SavedRoutesTableAnnotationComposer,
          $$SavedRoutesTableCreateCompanionBuilder,
          $$SavedRoutesTableUpdateCompanionBuilder,
          (
            SavedRouteRow,
            BaseReferences<_$AppDatabase, $SavedRoutesTable, SavedRouteRow>,
          ),
          SavedRouteRow,
          PrefetchHooks Function()
        > {
  $$SavedRoutesTableTableManager(_$AppDatabase db, $SavedRoutesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SavedRoutesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SavedRoutesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavedRoutesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> savedRouteId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> typ = const Value.absent(),
                Value<Uint8List> points = const Value.absent(),
                Value<int> pointCount = const Value.absent(),
                Value<double> distanceM = const Value.absent(),
                Value<String> fingerprint = const Value.absent(),
                Value<int> savedAt = const Value.absent(),
              }) => SavedRoutesCompanion(
                savedRouteId: savedRouteId,
                title: title,
                typ: typ,
                points: points,
                pointCount: pointCount,
                distanceM: distanceM,
                fingerprint: fingerprint,
                savedAt: savedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> savedRouteId = const Value.absent(),
                required String title,
                required String typ,
                required Uint8List points,
                required int pointCount,
                required double distanceM,
                required String fingerprint,
                required int savedAt,
              }) => SavedRoutesCompanion.insert(
                savedRouteId: savedRouteId,
                title: title,
                typ: typ,
                points: points,
                pointCount: pointCount,
                distanceM: distanceM,
                fingerprint: fingerprint,
                savedAt: savedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SavedRoutesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SavedRoutesTable,
      SavedRouteRow,
      $$SavedRoutesTableFilterComposer,
      $$SavedRoutesTableOrderingComposer,
      $$SavedRoutesTableAnnotationComposer,
      $$SavedRoutesTableCreateCompanionBuilder,
      $$SavedRoutesTableUpdateCompanionBuilder,
      (
        SavedRouteRow,
        BaseReferences<_$AppDatabase, $SavedRoutesTable, SavedRouteRow>,
      ),
      SavedRouteRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$RidesTableTableManager get rides =>
      $$RidesTableTableManager(_db, _db.rides);
  $$TrackpointsTableTableManager get trackpoints =>
      $$TrackpointsTableTableManager(_db, _db.trackpoints);
  $$RideOutlinesTableTableManager get rideOutlines =>
      $$RideOutlinesTableTableManager(_db, _db.rideOutlines);
  $$SavedRoutesTableTableManager get savedRoutes =>
      $$SavedRoutesTableTableManager(_db, _db.savedRoutes);
}
