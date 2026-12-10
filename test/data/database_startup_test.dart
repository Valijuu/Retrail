import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/database_startup.dart';

// #208: a launch after an update failed once and worked on the second try.
void main() {
  Future<void> noWait(Duration _) async {}

  test('a first attempt that works needs no reset', () async {
    var resets = 0;
    final failure = await openWithRetries(
      attempt: () async {},
      reset: () async => resets++,
      wait: noWait,
    );
    expect(failure, isNull);
    expect(resets, 0);
  });

  test('a fault that passes is retried after a reset', () async {
    var tries = 0;
    var resets = 0;
    final seen = <int>[];
    final failure = await openWithRetries(
      attempt: () async {
        if (++tries < 3) throw StateError('database is locked');
      },
      reset: () async => resets++,
      onFailure: (_, n) => seen.add(n),
      wait: noWait,
    );
    expect(failure, isNull);
    expect(tries, 3);
    expect(resets, 2);
    expect(seen, [1, 2]);
  });

  test('a lasting fault returns the last error with its details', () async {
    var tries = 0;
    final failure = await openWithRetries(
      attempt: () async => throw StateError('disk I/O error ${++tries}'),
      reset: () async {},
      wait: noWait,
    );
    expect(tries, 3);
    expect(failure!.details, 'StateError: Bad state: disk I/O error 3');
  });

  test('a hanging attempt counts as failed', () async {
    final failure = await openWithRetries(
      attempt: () => Completer<void>().future,
      reset: () async {},
      backoff: const [],
      timeout: const Duration(milliseconds: 10),
      wait: noWait,
    );
    expect(failure!.error, isA<TimeoutException>());
  });

  test('a failing reset still leads to the next attempt', () async {
    var tries = 0;
    final failure = await openWithRetries(
      attempt: () async {
        if (++tries == 1) throw StateError('first');
      },
      reset: () async => throw StateError('close failed'),
      wait: noWait,
    );
    expect(failure, isNull);
    expect(tries, 2);
  });

  test('a failing report does not stop the retries', () async {
    var tries = 0;
    final failure = await openWithRetries(
      attempt: () async {
        if (++tries == 1) throw StateError('first');
      },
      reset: () async {},
      onFailure: (_, _) => throw StateError('log failed'),
      wait: noWait,
    );
    expect(failure, isNull);
    expect(tries, 2);
  });
}
