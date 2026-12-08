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
    : _used = {for (final id in typeIdsNewestFirst) typeOfId(id)},
      defaultSelection = typeIdsNewestFirst.isEmpty
          ? const ActivitySelection.group(ActivityGroup.wheels)
          : ActivitySelection.group(
              groupOf(typeOfId(typeIdsNewestFirst.first)),
            );

  final Set<ActivityType> _used;
  final ActivitySelection defaultSelection;

  /// Each group with two or more used types is offered as a whole, followed by
  /// those types; a group with one used type offers just that type.
  List<ActivitySelection> get options => [
    for (final group in ActivityGroup.values) ..._optionsOf(group),
  ];

  bool get showChip => options.length > 1;

  List<ActivitySelection> _optionsOf(ActivityGroup group) {
    final types = [
      for (final type in ActivityType.values)
        if (_used.contains(type) && groupOf(type) == group) type,
    ];
    return [
      if (types.length >= 2) ActivitySelection.group(group),
      for (final type in types) ActivitySelection.type(type),
    ];
  }

  /// Keeps [stored] while rides match it, else falls back to the default. A
  /// whole group with just one used type is shown as that type, since only the
  /// type is offered (#198).
  ActivitySelection resolve(ActivitySelection stored) {
    final hasRides = stored.type != null
        ? _used.contains(stored.type)
        : _used.any((type) => groupOf(type) == stored.group);
    final chosen = hasRides ? stored : defaultSelection;
    if (chosen.type != null) return chosen;
    final inGroup = [
      for (final type in _used)
        if (groupOf(type) == chosen.group) type,
    ];
    return inGroup.length == 1
        ? ActivitySelection.type(inGroup.single)
        : chosen;
  }
}
