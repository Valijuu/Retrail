/// Why the database could not be opened or migrated at launch (#208).
class StartupFailure {
  const StartupFailure(this.error, this.stack);

  final Object error;
  final StackTrace stack;

  /// One line for the rider to copy and send: the error type and its text.
  String get details => '${error.runtimeType}: $error';
}

/// Runs the first database access at launch, so migrations run here (#139).
///
/// A failing [attempt] is retried after each pause in [backoff]: before each
/// retry, [reset] closes the failed database and builds a new one, so a fault
/// that passes (a busy file, a short disk or memory pinch after an update) does
/// not reach the rider (#208). An attempt that takes longer than [timeout]
/// counts as failed, so a hanging open cannot keep the rider waiting for good.
/// Every failure goes to [onFailure] with its attempt number (1 = first).
///
/// Returns null when an attempt worked, otherwise the last failure.
Future<StartupFailure?> openWithRetries({
  required Future<void> Function() attempt,
  required Future<void> Function() reset,
  void Function(StartupFailure failure, int attemptNo)? onFailure,
  List<Duration> backoff = const [
    Duration(milliseconds: 500),
    Duration(seconds: 2),
  ],
  Duration timeout = const Duration(seconds: 30),
  Future<void> Function(Duration pause) wait = _delay,
}) async {
  StartupFailure? last;
  for (var n = 0; n <= backoff.length; n++) {
    if (n > 0) {
      await wait(backoff[n - 1]);
      try {
        await reset().timeout(timeout);
      } catch (_) {
        // A reset that fails leaves the next attempt to report the cause.
      }
    }
    try {
      await attempt().timeout(timeout);
      return null;
    } catch (e, s) {
      last = StartupFailure(e, s);
      try {
        onFailure?.call(last, n + 1);
      } catch (_) {
        // Reporting must never stop the next attempt.
      }
    }
  }
  return last;
}

Future<void> _delay(Duration pause) => Future<void>.delayed(pause);
