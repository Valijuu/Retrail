// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_route_dao.dart';

// ignore_for_file: type=lint
mixin _$SavedRouteDaoMixin on DatabaseAccessor<AppDatabase> {
  $SavedRoutesTable get savedRoutes => attachedDatabase.savedRoutes;
  SavedRouteDaoManager get managers => SavedRouteDaoManager(this);
}

class SavedRouteDaoManager {
  final _$SavedRouteDaoMixin _db;
  SavedRouteDaoManager(this._db);
  $$SavedRoutesTableTableManager get savedRoutes =>
      $$SavedRoutesTableTableManager(_db.attachedDatabase, _db.savedRoutes);
}
