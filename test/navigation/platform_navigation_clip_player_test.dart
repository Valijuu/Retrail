import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:retrail/domain/turn_cues.dart';
import 'package:retrail/navigation/navigation_clip.dart';
import 'package:retrail/navigation/platform_navigation_clip_player.dart';
import 'package:retrail/tracking/audio_session_release.dart';

class _MockPlayer extends Mock implements AudioPlayer {}

class _MockCache extends Mock implements AudioCache {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockPlayer player;
  late _MockCache cache;
  late StreamController<void> complete;

  setUpAll(() {
    registerFallbackValue(AssetSource('x.mp3'));
    registerFallbackValue(AudioContext());
  });

  setUp(() {
    player = _MockPlayer();
    cache = _MockCache();
    complete = StreamController<void>.broadcast();
    when(() => player.audioCache).thenReturn(cache);
    when(() => cache.loadAll(any())).thenAnswer((_) async => []);
    when(() => player.setAudioContext(any())).thenAnswer((_) async {});
    when(() => player.onPlayerComplete).thenAnswer((_) => complete.stream);
    when(
      () => player.play(any(), volume: any(named: 'volume')),
    ).thenAnswer((_) async => complete.add(null));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, (call) async => true);
  });

  tearDown(() async {
    await complete.close();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioChannel, null);
  });

  PlatformNavigationClipPlayer build(String language) =>
      PlatformNavigationClipPlayer(
        language: language,
        player: player,
        isIos: false,
      );

  test('prepare sets the audio context and caches the clips of the language, '
      'without the turn clips', () async {
    await build('de').prepare();

    verify(() => player.setAudioContext(any())).called(1);
    final paths =
        verify(() => cache.loadAll(captureAny())).captured.single as List;
    expect(paths, [
      for (final id in navigationClipIds)
        if (!turnClipIds.contains(id)) navigationClipPath('de', id),
    ]);
  });

  test('prepare with turn hints on caches the turn clips too (#193)', () async {
    await PlatformNavigationClipPlayer(
      language: 'en',
      turnHints: true,
      player: player,
      isIos: false,
    ).prepare();

    final paths =
        verify(() => cache.loadAll(captureAny())).captured.single as List;
    expect(paths, [
      for (final id in navigationClipIds) navigationClipPath('en', id),
    ]);
    expect(paths, contains(navigationClipPath('en', 'turn_left_now')));
  });

  test('prepare twice does the work once', () async {
    final p = build('en');
    await p.prepare();
    await p.prepare();

    verify(() => player.setAudioContext(any())).called(1);
    verify(() => cache.loadAll(any())).called(1);
  });

  test('a clip played without prepare readies the player first', () async {
    await build('en').play('remaining_500');

    verify(() => cache.loadAll(any())).called(1);
    verify(() => player.play(any(), volume: 1)).called(1);
  });

  test(
    'Android with the ringer off skips the clip and logs it (#213)',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(audioChannel, (call) async => false);
      final log = <String>[];

      await PlatformNavigationClipPlayer(
        language: 'en',
        player: player,
        isIos: false,
        log: log.add,
      ).play('remaining_500');

      verifyNever(() => player.play(any(), volume: any(named: 'volume')));
      expect(log, ['skipped remaining_500: ringer not normal']);
    },
  );

  group('the audio session is released after the clips (#209)', () {
    late _FakeRelease release;

    PlatformNavigationClipPlayer ios() => PlatformNavigationClipPlayer(
      language: 'en',
      player: player,
      isIos: true,
      release: release,
    );

    setUp(() {
      release = _FakeRelease();
      when(() => player.stop()).thenAnswer((_) async {});
      when(() => player.dispose()).thenAnswer((_) async {});
    });

    test('a clip waits for a release still on its way', () async {
      release.running = Completer<void>();
      final playing = ios().play('level');
      await pumpEventQueue();
      verifyNever(() => player.play(any(), volume: any(named: 'volume')));

      release.running!.complete();
      await playing;
      verify(() => player.play(any(), volume: 1)).called(1);
    });

    test('a stop while the clip waits for a release: the clip never plays '
        '(#209 review)', () async {
      release.running = Completer<void>();
      final p = ios();
      final playing = p.play('level');
      await pumpEventQueue();
      await p.stop();
      release.running!.complete();
      await playing;

      verifyNever(() => player.play(any(), volume: any(named: 'volume')));
      expect(release.events, ['started', 'settled', 'ended']);
    });

    test('a clip that ends schedules the release', () async {
      await ios().play('level');

      expect(release.events, ['started', 'ended']);
    });

    test('iOS: stop really stops the clip and schedules the release', () async {
      await ios().stop();

      verify(() => player.stop()).called(1);
      verifyNever(() => player.setVolume(any()));
      expect(release.events, ['settled']);
    });

    test('dispose releases the session at once', () async {
      await ios().dispose();

      verify(() => player.dispose()).called(1);
      expect(release.events, ['now']);
    });
  });

  test('a cache that fails does not stop the clip', () async {
    when(() => cache.loadAll(any())).thenThrow(Exception('disk'));

    await build('en').play('level');

    verify(() => player.play(any(), volume: 1)).called(1);
  });

  test('a start that never answers is given up on and the player replaced', () {
    fakeAsync((async) {
      final fresh = _MockPlayer();
      final freshCache = _MockCache();
      when(() => fresh.audioCache).thenReturn(freshCache);
      when(() => freshCache.loadAll(any())).thenAnswer((_) async => []);
      when(() => fresh.setAudioContext(any())).thenAnswer((_) async {});
      when(() => fresh.onPlayerComplete).thenAnswer((_) => complete.stream);
      when(
        () => fresh.play(any(), volume: any(named: 'volume')),
      ).thenAnswer((_) async => complete.add(null));
      when(
        () => player.play(any(), volume: any(named: 'volume')),
      ).thenAnswer((_) => Completer<void>().future);
      when(() => player.dispose()).thenAnswer((_) async {});
      final p = PlatformNavigationClipPlayer(
        language: 'en',
        player: player,
        playerFactory: () => fresh,
        isIos: false,
      );

      Object? error;
      p.play('remaining_500').catchError((Object e) => error = e);
      async.elapse(navigationClipStartMaxLength + const Duration(seconds: 1));
      expect(error, isA<TimeoutException>());
      verify(() => player.dispose()).called(1);

      p.play('remaining_500');
      async.flushMicrotasks();
      verify(() => fresh.setAudioContext(any())).called(1);
      verify(() => fresh.play(any(), volume: 1)).called(1);
    });
  });

  test('a readying that never answers is given up on too', () {
    fakeAsync((async) {
      final fresh = _MockPlayer();
      when(() => fresh.audioCache).thenReturn(cache);
      when(() => fresh.setAudioContext(any())).thenAnswer((_) async {});
      when(() => fresh.onPlayerComplete).thenAnswer((_) => complete.stream);
      when(
        () => fresh.play(any(), volume: any(named: 'volume')),
      ).thenAnswer((_) async => complete.add(null));
      when(
        () => player.setAudioContext(any()),
      ).thenAnswer((_) => Completer<void>().future);
      when(() => player.dispose()).thenAnswer((_) async {});
      final p = PlatformNavigationClipPlayer(
        language: 'en',
        player: player,
        playerFactory: () => fresh,
        isIos: false,
      );

      Object? error;
      p.play('remaining_500').catchError((Object e) => error = e);
      async.elapse(navigationClipStartMaxLength + const Duration(seconds: 1));
      expect(error, isA<TimeoutException>());

      p.play('remaining_500');
      async.flushMicrotasks();
      verify(() => fresh.play(any(), volume: 1)).called(1);
    });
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
