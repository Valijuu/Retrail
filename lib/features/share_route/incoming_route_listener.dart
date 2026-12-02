import 'dart:async';
import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/gpx/gpx_reader.dart';
import 'import_batch.dart';
import 'incoming_route_file.dart';
import 'read_incoming_route.dart';
import 'shared_route_actions.dart';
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

/// How long to wait for more files before a batch is handled.
const Duration batchSettle = Duration(milliseconds: 600);

class _IncomingRouteListenerState extends ConsumerState<IncomingRouteListener> {
  final Queue<IncomingRouteFile> _waiting = Queue();
  StreamSubscription<IncomingRouteFile>? _subscription;
  var _busy = false;
  Timer? _settle;
  late final IncomingFileSource _source;

  @override
  void initState() {
    super.initState();
    _source = ref.read(incomingFileSourceProvider);
    _subscription = _source.files.listen((file) {
      _waiting.add(file);
      // Files of one pick arrive one by one: wait until no more follow.
      _settle?.cancel();
      _settle = Timer(batchSettle, () => unawaited(_drain(_source)));
    });
  }

  @override
  void dispose() {
    _settle?.cancel();
    _subscription?.cancel();
    // Files that never got their turn: their cache copies go too.
    for (final file in _waiting) {
      unawaited(deleteCopy(file));
    }
    _waiting.clear();
    // iOS: no file is shown any more, so its access ends here too.
    unawaited(_release(_source));
    super.dispose();
  }

  Future<void> _drain(IncomingFileSource source) async {
    if (_busy) return;
    _busy = true;
    try {
      while (mounted) {
        if (_waiting.isEmpty) {
          // Only when nothing waits: on iOS this ends the access to every
          // file handed over so far.
          await _release(source);
          if (_waiting.isEmpty) break;
          continue;
        }
        // Everything that has arrived is one batch.
        final batch = _waiting.toList();
        _waiting.clear();
        // Read side by side: each file is parsed in its own isolate. A ZIP
        // gives several routes; all of them are one batch.
        final reads = [
          for (final list in await Future.wait([
            for (final file in batch) readIncomingRoute(file),
          ]))
            ...list,
        ];
        if (!mounted) return;
        try {
          if (reads.length == 1) {
            await _show(reads.single);
          } else {
            await showImportBatch(context, ref, reads);
          }
        } on Object catch (error) {
          // One batch that fails (a database error, say) must not stop the
          // ones behind it.
          debugPrint('Shared route not shown: $error');
        }
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _release(IncomingFileSource source) async {
    try {
      await source.release();
    } on Object catch (error) {
      debugPrint('Shared route files not released: $error');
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
        await showSharedRoute(context, ref, route);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
