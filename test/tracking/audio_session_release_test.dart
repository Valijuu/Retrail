import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/tracking/audio_session_release.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> calls;

  setUp(() {
    calls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, (call) async {
          calls.add(call.method);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, null);
  });

  test('iOS: the session is released half a second after the last clip', () {
    fakeAsync((async) {
      final release = AudioSessionRelease(isIos: true);
      release.clipEnded(release.clipStarted());
      async.elapse(const Duration(milliseconds: 499));
      expect(calls, isEmpty);

      async.elapse(const Duration(milliseconds: 1));
      expect(calls, ['releaseAudioSession']);
    });
  });

  test('iOS: the next clip of a cue calls the release off, so the music '
      'does not come up between two clips', () {
    fakeAsync((async) {
      final release = AudioSessionRelease(isIos: true);
      release.clipEnded(release.clipStarted());
      async.elapse(const Duration(milliseconds: 100));
      final next = release.clipStarted();
      async.elapse(const Duration(seconds: 3));
      expect(calls, isEmpty);

      release.clipEnded(next);
      async.elapse(audioSessionReleaseDelay);
      expect(calls, ['releaseAudioSession']);
    });
  });

  test('a late end or stop of an old clip never releases while a newer clip '
      'plays (#209 review)', () {
    fakeAsync((async) {
      final release = AudioSessionRelease(isIos: true);
      final old = release.clipStarted();
      release.clipEnded(old);
      final current = release.clipStarted();
      release.clipEnded(old);
      release.settled();
      async.elapse(const Duration(seconds: 2));
      expect(calls, isEmpty);

      release.clipEnded(current);
      async.elapse(audioSessionReleaseDelay);
      expect(calls, ['releaseAudioSession']);
    });
  });

  test('a player going away does not release while another one speaks', () {
    fakeAsync((async) {
      final release = AudioSessionRelease(isIos: true);
      final speaking = release.clipStarted();
      release.releaseNow();
      async.flushMicrotasks();
      expect(calls, isEmpty);

      release.clipEnded(speaking);
      release.releaseNow();
      async.flushMicrotasks();
      expect(calls, ['releaseAudioSession']);
    });
  });

  test('a clip whose end is lost counts as ended after 20 s', () {
    fakeAsync((async) {
      final release = AudioSessionRelease(isIos: true);
      release.clipStarted();
      async.elapse(audioSessionClipMaxLength);
      expect(calls, isEmpty);

      async.elapse(audioSessionReleaseDelay);
      expect(calls, ['releaseAudioSession']);
    });
  });

  test('iOS: releaseNow releases at once and calls a pending one off', () {
    fakeAsync((async) {
      final release = AudioSessionRelease(isIos: true);
      release.settled();
      release.releaseNow();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 1));

      expect(calls, ['releaseAudioSession']);
    });
  });

  test('Android: nothing is called, the plugin gives the focus back', () {
    fakeAsync((async) {
      final release = AudioSessionRelease(isIos: false);
      release.clipEnded(release.clipStarted());
      release.releaseNow();
      async.elapse(const Duration(seconds: 1));

      expect(calls, isEmpty);
    });
  });

  test('a failing release never throws', () {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, (call) async {
          throw Exception('busy');
        });
    fakeAsync((async) {
      final release = AudioSessionRelease(isIos: true);
      release.settled();
      async.elapse(const Duration(seconds: 1));
      release.releaseNow();
      async.flushMicrotasks();
    });
  });
}
