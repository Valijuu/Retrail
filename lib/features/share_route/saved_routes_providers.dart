import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/db/saved_route_dao.dart';
import '../../data/repositories/data_providers.dart';

/// The saved routes, newest first, without their points (#169).
final savedRoutesProvider = StreamProvider<List<SavedRouteSummary>>(
  (ref) => ref.watch(savedRouteRepositoryProvider).watchAll(),
);
