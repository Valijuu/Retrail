import 'activity_type.dart';

/// The two figures riders never add together: kilometres on wheels, descent
/// metres in the snow.
enum ActivityGroup { wheels, snow }

ActivityGroup groupOf(ActivityType type) =>
    type.isSnow ? ActivityGroup.snow : ActivityGroup.wheels;

/// A missing or unknown stored type counts as [ActivityType.other].
ActivityType typeOfId(String? id) =>
    ActivityType.fromId(id) ?? ActivityType.other;

/// What the statistics chip selects: a whole group or one single type.
class ActivitySelection {
  const ActivitySelection.group(ActivityGroup this._group) : type = null;
  const ActivitySelection.type(ActivityType this.type) : _group = null;

  final ActivityGroup? _group;
  final ActivityType? type;

  /// The group whose figure is shown; a single type uses its own group's.
  ActivityGroup get group => _group ?? groupOf(type!);

  bool matches(String? typeId) {
    final ride = typeOfId(typeId);
    return type != null ? ride == type : groupOf(ride) == _group;
  }

  @override
  bool operator ==(Object other) =>
      other is ActivitySelection &&
      other._group == _group &&
      other.type == type;

  @override
  int get hashCode => Object.hash(_group, type);

  @override
  String toString() => type?.id ?? _group!.name;
}

/// The options and the default of the statistics chip, from the stored types
/// of the finished rides, newest ride first.
class ActivityChoices {
  ActivityChoices(List<String?> typeIdsNewestFirst)
    : _newestFirst = typeIdsNewestFirst,
      hasRides = typeIdsNewestFirst.isNotEmpty;

  final List<String?> _newestFirst;

  /// True once one finished ride exists; the choices are offered then.
  final bool hasRides;

  /// The group of the newest ride, see [defaultFor]; Wheels without rides.
  ActivitySelection get defaultSelection => defaultFor(
    _newestFirst.isEmpty
        ? ActivityGroup.wheels
        : groupOf(typeOfId(_newestFirst.first)),
  );

  /// The types of [group], in the order of [ActivityType], used or not.
  static List<ActivityType> typesOf(ActivityGroup group) => [
    for (final type in ActivityType.values)
      if (groupOf(type) == group) type,
  ];

  /// [group] as a selection: its single used type when only one type of the
  /// group has rides, so Home and the chip name the sport, else the whole
  /// group (#198).
  ActivitySelection defaultFor(ActivityGroup group) {
    final used = {
      for (final id in _newestFirst)
        if (groupOf(typeOfId(id)) == group) typeOfId(id),
    };
    return used.length == 1
        ? ActivitySelection.type(used.single)
        : ActivitySelection.group(group);
  }
}
