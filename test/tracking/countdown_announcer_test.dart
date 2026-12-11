import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:retrail/tracking/audio_session_release.dart';
import 'package:retrail/tracking/countdown_announcer.dart';

class _MockPlayer extends Mock implements AudioPlayer {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockPlayer player;
  late List<int> buzzes;
  bool? ringerNormal;

  setUp(() {
    player = _MockPlayer();
    buzzes = [];
    ringerNormal = true;
    when(
      () => player.play(any(), volume: any(named: 'volume')),
    ).thenAnswer((_) async {});
    when(() => player.setVolume(any())).thenAnswer((_) async {});
    when(() => player.setAudioContext(any())).thenAnswer((_) async {});
    when(() => player.stop()).thenAnswer((_) async {});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, (call) async {
          if (call.method == 'isRingerNormal') return ringerNormal;
          return null;
        });
  });

  setUpAll(() {
    registerFallbackValue(AssetSource('audio/countdown/en/1.mp3'));
    registerFallbackValue(AudioContext());
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, null);
  });

  PlatformCountdownAnnouncer announcer({bool isIos = false}) =>
      PlatformCountdownAnnouncer(
        player: player,
        vibrate: (ms) async => buzzes.add(ms),
        isIos: isIos,
      );

  String playedClip() {
    final captured = verify(
      () => player.play(captureAny(), volume: 1),
    ).captured;
    return (captured.last as AssetSource).path;
  }

  test('count: a short buzz and the clip for the number', () async {
    final a = announcer();
    await a.prepare(const Locale('en'));
    await a.count(3);
    expect(buzzes, hasLength(1));
    expect(playedClip(), 'audio/countdown/en/3.mp3');
  });

  test('go: a longer buzz and the start clip', () async {
    final a = announcer();
    await a.prepare(const Locale('de'));
    await a.count(1);
    await a.go();
    expect(buzzes.last, greaterThan(buzzes.first));
    expect(playedClip(), 'audio/countdown/de/go.mp3');
  });

  test(
    'clip set follows the app language: de stays de, anything else is en',
    () async {
      final a = announcer();
      await a.prepare(const Locale('de', 'AT'));
      await a.count(5);
      expect(playedClip(), 'audio/countdown/de/5.mp3');

      final b = announcer();
      await b.prepare(const Locale('fr'));
      await b.count(4);
      expect(playedClip(), 'audio/countdown/en/4.mp3');
    },
  );

  test('prepare sets the ducking audio context once', () async {
    await announcer().prepare(const Locale('en'));
    verify(() => player.setAudioContext(any())).called(1);
  });

  test('the speech context ducks music and pauses spoken audio on iOS, and '
      'only ducks on Android (#217)', () {
    expect(speechAudioContext.iOS.category, AVAudioSessionCategory.playback);
    expect(speechAudioContext.iOS.options, {
      AVAudioSessionOptions.duckOthers,
      AVAudioSessionOptions.interruptSpokenAudioAndMixWithOthers,
    });
    expect(
      speechAudioContext.android.audioFocus,
      AndroidAudioFocus.gainTransientMayDuck,
    );
  });

  test('Android silent / vibrate ringer: buzz only, no clip', () async {
    ringerNormal = false;
    final a = announcer();
    await a.prepare(const Locale('en'));
    await a.count(5);
    await a.go();
    expect(buzzes, hasLength(2));
    verifyNever(() => player.play(any(), volume: any(named: 'volume')));
  });

  test('iOS plays without asking the ringer', () async {
    ringerNormal = false; // ignored on iOS
    final a = announcer(isIos: true);
    await a.prepare(const Locale('en'));
    await a.count(2);
    expect(playedClip(), 'audio/countdown/en/2.mp3');
  });

  test('a failing player never throws into the countdown', () async {
    when(
      () => player.play(any(), volume: any(named: 'volume')),
    ).thenThrow(Exception('audio'));
    when(() => player.setAudioContext(any())).thenThrow(Exception('ctx'));
    final a = announcer();
    await a.prepare(const Locale('en'));
    await a.count(4);
    await a.go();
    await a.stop();
    expect(buzzes, hasLength(2));
  });

  test('Android: stop cuts the clip', () async {
    await announcer().stop();
    verify(() => player.stop()).called(1);
  });

  test('iOS: stop cuts the clip and releases the audio session, so the '
      'music comes back (#209)', () async {
    final release = _FakeRelease();
    final a = PlatformCountdownAnnouncer(
      player: player,
      vibrate: (ms) async => buzzes.add(ms),
      isIos: true,
      release: release,
    );
    await a.prepare(const Locale('en'));
    await a.count(3);
    await a.stop();

    verify(() => player.stop()).called(1);
    verifyNever(() => player.setVolume(0));
    expect(release.events, ['started', 'ended', 'settled']);
  });

  group('the release and the clips (#209 review)', () {
    late _FakeRelease release;

    PlatformCountdownAnnouncer ios() => PlatformCountdownAnnouncer(
      player: player,
      vibrate: (ms) async => buzzes.add(ms),
      isIos: true,
      release: release,
    );

    setUp(() => release = _FakeRelease());

    test('a cue waits for a release still on its way', () async {
      final a = ios();
      await a.prepare(const Locale('en'));
      release.running = Completer<void>();
      final cue = a.count(3);
      await pumpEventQueue();
      verifyNever(() => player.play(any(), volume: any(named: 'volume')));

      release.running!.complete();
      await cue;
      expect(playedClip(), 'audio/countdown/en/3.mp3');
    });

    test('a stop while the cue waits for a release: nothing plays', () async {
      final a = ios();
      await a.prepare(const Locale('en'));
      release.running = Completer<void>();
      final cue = a.count(3);
      await pumpEventQueue();
      await a.stop();
      release.running!.complete();
      await cue;

      verifyNever(() => player.play(any(), volume: any(named: 'volume')));
      expect(release.events, ['started', 'settled', 'ended']);
    });

    test('a late end of the 3 does not end the 2', () async {
      final complete = StreamController<void>.broadcast();
      when(() => player.onPlayerComplete).thenAnswer((_) => complete.stream);
      final playStarted = Completer<void>();
      final a = ios();
      await a.prepare(const Locale('en'));
      await a.count(3);
      release.events.clear();

      // The 2 starts; its play has not answered when the 3's late end comes.
      when(
        () => player.play(any(), volume: any(named: 'volume')),
      ).thenAnswer((_) => playStarted.future);
      final next = a.count(2);
      await pumpEventQueue();
      complete.add(null);
      await pumpEventQueue();
      playStarted.complete();
      await next;

      expect(release.events, ['started', 'ended']);
      await complete.close();
    });
  });

  test(
    'a clip that fails to start still releases the session (#209)',
    () async {
      when(
        () => player.play(any(), volume: any(named: 'volume')),
      ).thenThrow(Exception('audio'));
      final release = _FakeRelease();
      final a = PlatformCountdownAnnouncer(
        player: player,
        vibrate: (ms) async => buzzes.add(ms),
        isIos: true,
        release: release,
      );
      await a.prepare(const Locale('en'));
      await a.go();

      expect(release.events, ['started', 'ended']);
    },
  );

  test('a clip that plays to its end releases the session (#209)', () async {
    final complete = StreamController<void>.broadcast();
    when(() => player.onPlayerComplete).thenAnswer((_) => complete.stream);
    final release = _FakeRelease();
    final a = PlatformCountdownAnnouncer(
      player: player,
      vibrate: (ms) async => buzzes.add(ms),
      isIos: true,
      release: release,
    );
    await a.prepare(const Locale('en'));
    await a.go();
    complete.add(null);
    await Future<void>.delayed(Duration.zero);

    expect(release.events, ['started', 'ended']);
    await complete.close();
  });

  test('every language has a clip for 5 to 1 and the start', () {
    for (final lang in ['de', 'en']) {
      for (final clip in ['5', '4', '3', '2', '1', 'go']) {
        expect(
          File('assets/audio/countdown/$lang/$clip.mp3').existsSync(),
          isTrue,
          reason: '$lang/$clip.mp3',
        );
      }
    }
  });

  group('the first number is not late (#191)', () {
    setUp(() {
      when(() => player.setSource(any())).thenAnswer((_) async {});
      when(() => player.resume()).thenAnswer((_) async {});
    });

    test('prepare sets the 5 as the source, so the 5 only starts it', () async {
      final a = announcer();
      await a.prepare(const Locale('de'));
      final source =
          verify(() => player.setSource(captureAny())).captured.single
              as AssetSource;
      expect(source.path, 'audio/countdown/de/5.mp3');

      await a.count(5);
      verify(() => player.resume()).called(1);
      verifyNever(() => player.play(any(), volume: any(named: 'volume')));
    });

    test('the next numbers play their own clip', () async {
      final a = announcer();
      await a.prepare(const Locale('en'));
      await a.count(5);
      await a.count(4);
      expect(playedClip(), 'audio/countdown/en/4.mp3');
    });

    test('a count that comes before prepare is done waits for it', () async {
      final a = announcer();
      unawaited(a.prepare(const Locale('en')));
      await a.count(5);
      verify(() => player.resume()).called(1);
    });

    test('a 5 that was silent (ringer) and a 4 that played: the 5 after +5 '
        'plays its own clip, not the replaced source', () async {
      final a = announcer();
      await a.prepare(const Locale('en'));
      ringerNormal = false;
      await a.count(5);
      ringerNormal = true;
      await a.count(4);
      await a.count(5);

      verifyNever(() => player.resume());
      final played = verify(
        () => player.play(captureAny(), volume: 1),
      ).captured.map((s) => (s as AssetSource).path).toList();
      expect(played, ['audio/countdown/en/4.mp3', 'audio/countdown/en/5.mp3']);
    });

    test('a cue still waiting for prepare when the countdown is left stays '
        'silent', () async {
      final ready = Completer<void>();
      when(() => player.setAudioContext(any())).thenAnswer((_) => ready.future);
      final a = announcer();
      unawaited(a.prepare(const Locale('en')));
      final cue = a.count(5);
      await a.stop();
      ready.complete();
      await cue;

      verifyNever(() => player.resume());
      verifyNever(() => player.play(any(), volume: any(named: 'volume')));
    });

    test(
      'a shorter countdown starting at 3: the 3 plays its own clip',
      () async {
        final a = announcer();
        await a.prepare(const Locale('en'));
        await a.count(3);
        expect(playedClip(), 'audio/countdown/en/3.mp3');
      },
    );
  });
}

class _FakeRelease extends AudioSessionRelease {
  _FakeRelease() : super(isIos: true);

  final events = <String>[];

  /// A release still on its way to the host until the test completes it.
  Completer<void>? running;

  @override
  Future<void> get pending => running?.future ?? Future<void>.value();

  @override
  Object clipStarted() {
    events.add('started');
    return Object();
  }

  @override
  void clipEnded(Object token) => events.add('ended');

  @override
  void settled() => events.add('settled');

  @override
  Future<void> releaseNow() async => events.add('now');
}
