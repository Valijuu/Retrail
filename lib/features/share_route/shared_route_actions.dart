import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/data_providers.dart';
import '../../domain/shared_route.dart';
import '../../l10n/app_localizations.dart';
import '../../tracking/tracking_providers.dart';
import '../follow/follow_route_launcher.dart';
import 'shared_route_preview.dart';

/// Shows [route] and does what the rider picks: follow it, save it, delete it
/// (#169). [savedId] is the id of a route shown from the saved routes (then
/// Delete is offered and Save is not); a route that just arrived has none.
/// [context] and [ref] must stay valid for the whole interaction.
Future<void> showSharedRoute(
  BuildContext context,
  WidgetRef ref,
  SharedRoute route, {
  int? savedId,
}) async {
  final repository = ref.read(savedRouteRepositoryProvider);
  final canFollow = !ref.read(isTrackingProvider);
  final alreadySaved = savedId != null || await repository.isSaved(route);
  if (!context.mounted) return;
  final result = await showDialog<SharedRoutePreviewResult>(
    context: context,
    builder: (_) => SharedRoutePreviewDialog(
      route: route,
      canFollow: canFollow,
      alreadySaved: alreadySaved,
      fromSaved: savedId != null,
    ),
  );
  if (result == null || !context.mounted) return;
  switch (result.action) {
    case SharedRoutePreviewAction.close:
      return;
    case SharedRoutePreviewAction.follow:
      await launchFollowRoute(
        context,
        ref,
        reference: route.points,
        rideTitle: route.title.isEmpty ? null : route.title,
      );
    case SharedRoutePreviewAction.save:
      final messenger = ScaffoldMessenger.maybeOf(context);
      final l10n = AppLocalizations.of(context);
      await repository.save(route, result.type ?? route.activityType!);
      messenger?.showSnackBar(SnackBar(content: Text(l10n.sharedRouteSaved)));
    case SharedRoutePreviewAction.delete:
      if (savedId == null) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => const _ConfirmDeleteRoute(),
      );
      if (confirmed == true) await repository.delete(savedId);
  }
}

/// Opens the saved route [id] from the list. A route that is gone or damaged
/// says so.
Future<void> openSavedRoute(BuildContext context, WidgetRef ref, int id) async {
  final repository = ref.read(savedRouteRepositoryProvider);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context);
  final route = await repository.load(id);
  if (!context.mounted) return;
  if (route == null) {
    messenger?.showSnackBar(SnackBar(content: Text(l10n.sharedRouteMissing)));
    return;
  }
  await showSharedRoute(context, ref, route, savedId: id);
}

class _ConfirmDeleteRoute extends StatelessWidget {
  const _ConfirmDeleteRoute();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.sharedRouteDeleteTitle),
      content: Text(l10n.sharedRouteDeleteBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.actionCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.actionDelete),
        ),
      ],
    );
  }
}
