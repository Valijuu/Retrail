import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_file_handler/open_file_handler.dart';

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

  /// Lets iOS drop its access to the files read so far.
  Future<void> release();
}

/// The platform's "open with" and share handoff (`open_file_handler`).
class OpenFileHandlerSource implements IncomingFileSource {
  OpenFileHandlerSource() : _handler = OpenFileHandler();

  final OpenFileHandler _handler;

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
    return controller.stream;
  }

  @override
  Future<void> release() async {
    if (Platform.isIOS) await _handler.releaseIosURIs();
  }
}

final incomingFileSourceProvider = Provider<IncomingFileSource>(
  (ref) => OpenFileHandlerSource(),
);
