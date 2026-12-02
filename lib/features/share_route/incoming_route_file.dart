import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_file_handler/open_file_handler.dart';

/// More files than this in one pick are ignored.
const int maxPicked = 20;

/// A file another app opened or sent to Retrail. Only its content is used;
/// its name never is (#169).
class IncomingRouteFile {
  const IncomingRouteFile({required this.path, required this.isLocalCopy});

  final String path;

  /// True when [path] is a copy in the app cache, which is ours to delete.
  /// False for an iOS file opened in place, which is never deleted.
  final bool isLocalCopy;
}

/// Where opened and shared files come from. A seam so tests need no platform.
abstract interface class IncomingFileSource {
  /// Files that arrive, including the one that started the app. Nothing is
  /// delivered before the first listener.
  Stream<IncomingRouteFile> get files;

  /// Opens the system's file picker (the Import button). The chosen file
  /// arrives in [files] like an opened one; cancelling delivers nothing.
  Future<void> pickFile();

  /// Lets iOS drop its access to every file handed over so far. Called only
  /// when no file waits any more: it ends the access to all of them.
  Future<void> release();
}

/// Android: the app's own handoff (`IncomingRouteFiles.kt`), which copies each
/// file into a uniquely named cache file of at most 20 MB + 1 byte.
class AndroidIncomingFileSource implements IncomingFileSource {
  AndroidIncomingFileSource({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'retrail/incoming_route_files';

  final MethodChannel _channel;

  @override
  Stream<IncomingRouteFile> get files {
    late final StreamController<IncomingRouteFile> controller;
    void add(Object? path) {
      if (path is String) {
        controller.add(IncomingRouteFile(path: path, isLocalCopy: true));
      }
    }

    controller = StreamController<IncomingRouteFile>(
      onListen: () async {
        _channel.setMethodCallHandler((call) async {
          if (call.method == 'fileArrived') add(call.arguments);
        });
        final waiting = await _channel.invokeListMethod<Object?>('takePending');
        waiting?.forEach(add);
      },
      onCancel: () => _channel.setMethodCallHandler(null),
    );
    return controller.stream;
  }

  @override
  Future<void> pickFile() => _channel.invokeMethod<void>('pickFile');

  @override
  Future<void> release() async {}
}

/// iOS: the "open with" handoff of `open_file_handler`; files open in place.
class OpenFileHandlerSource implements IncomingFileSource {
  OpenFileHandlerSource() : _handler = OpenFileHandler();

  final OpenFileHandler _handler;
  StreamController<IncomingRouteFile>? _controller;

  @override
  Stream<IncomingRouteFile> get files {
    StreamSubscription<dynamic>? subscription;
    late final StreamController<IncomingRouteFile> controller;
    controller = StreamController<IncomingRouteFile>(
      onListen: () {
        subscription = _handler.listen((file) {
          final path = file.path;
          if (path != null) {
            controller.add(
              IncomingRouteFile(path: path, isLocalCopy: file.localCopy),
            );
          }
        }, onError: (_) {});
      },
      onCancel: () => subscription?.cancel(),
    );
    _controller = controller;
    return controller.stream;
  }

  /// The picker copies the chosen files into the app's temporary folder, so
  /// the copies are ours to delete after the read. At most [maxPicked] count.
  @override
  Future<void> pickFile() async {
    final files = await openFiles(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'GPX',
          extensions: ['gpx', 'zip'],
          uniformTypeIdentifiers: [
            'com.topografix.gpx',
            'public.xml',
            'public.zip-archive',
          ],
        ),
      ],
    );
    for (final file in files.take(maxPicked)) {
      _controller?.add(IncomingRouteFile(path: file.path, isLocalCopy: true));
    }
  }

  @override
  Future<void> release() async {
    if (Platform.isIOS) await _handler.releaseIosURIs();
  }
}

final incomingFileSourceProvider = Provider<IncomingFileSource>(
  (ref) => Platform.isAndroid
      ? AndroidIncomingFileSource()
      : OpenFileHandlerSource(),
);
