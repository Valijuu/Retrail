import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/gpx/gpx_reader.dart';
import '../../tracking/tracking_providers.dart';
import '../follow/follow_route_launcher.dart';
import 'incoming_route_file.dart';
import 'read_incoming_route.dart';
import 'shared_route_preview.dart';

/// Takes the GPX files other apps open or send to Retrail and shows each one
/// as a preview or a message, one after the other (#169). Sits in the shell,
/// so nothing is handled during onboarding; files that arrived earlier wait in
/// the platform until this listens.
class IncomingRouteListener extends ConsumerStatefulWidget {
  const IncomingRouteListener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<IncomingRouteListener> createState() =>
      _IncomingRouteListenerState();
}

class _IncomingRouteListenerState extends ConsumerState<IncomingRouteListener> {
  final Queue<IncomingRouteFile> _waiting = Queue();
  StreamSubscription<IncomingRouteFile>? _subscription;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    final source = ref.read(incomingFileSourceProvider);
    _subscription = source.files.listen((file) {
      _waiting.add(file);
      unawaited(_drain(source));
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _drain(IncomingFileSource source) async {
    if (_busy) return;
    _busy = true;
    try {
      while (_waiting.isNotEmpty && mounted) {
        final read = await readIncomingRoute(_waiting.removeFirst(), source);
        if (!mounted) return;
        await _show(read);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _show(GpxRead read) async {
    switch (read) {
      case GpxRejected(:final failure):
        await showDialog<void>(
          context: context,
          builder: (_) => SharedRouteFailedDialog(failure: failure),
        );
      case GpxRoute(:final route):
        final follow = await showDialog<bool>(
          context: context,
          builder: (_) => SharedRoutePreviewDialog(
            route: route,
            canFollow: !ref.read(isTrackingProvider),
          ),
        );
        if (follow != true || !mounted) return;
        await launchFollowRoute(
          context,
          ref,
          reference: route.points,
          rideTitle: route.title.isEmpty ? null : route.title,
        );
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
