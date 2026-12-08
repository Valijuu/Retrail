import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/data/repositories/preferences_repository.dart';
import 'package:retrail/domain/activity_type.dart';
import 'package:retrail/features/home/home_providers.dart';
import 'package:retrail/features/settings/settings_providers.dart';
import 'package:retrail/features/settings/widgets/settings_rows.dart';
import 'package:retrail/features/settings/settings_screen.dart';
import 'package:retrail/features/shell/theme_mode_provider.dart';
import 'package:retrail/l10n/app_localizations.dart';
import 'package:retrail/navigation/notification_permission.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSettingsController extends SettingsController {
  FakeSettingsController(super.prefs);
  final calls = <String>[];
  @override
  Future<void> setTheme(ThemeMode m) async => calls.add('theme:${m.name}');
  @override
  Future<void> setLanguage(AppLanguage l) async => calls.add('lang:${l.name}');
  @override
  Future<void> setDefaultActivity(ActivityType t) async =>
      calls.add('activity:${t.id}');
  @override
  Future<void> setCountdownCue(bool enabled) async => calls.add('cue:$enabled');
  @override
  Future<void> setLiftDetection(bool enabled) async =>
      calls.add('lift:$enabled');
  @override
  Future<void> setNavigationAnnouncements(bool enabled) async =>
      calls.add('nav:$enabled');
  @override
  Future<void> setNavigationBestTime(bool enabled) async =>
      calls.add('best:$enabled');
  @override
  Future<void> setNavigationTurnHints(bool enabled) async =>
      calls.add('turns:$enabled');
}

class _Notifications implements NotificationPermissionSource {
  _Notifications({this.granted = true});
  bool granted;
  int requests = 0;

  @override
  Future<bool> isGranted() async => granted;

  @override
  Future<bool> request() async {
    requests++;
    granted = true;
    return true;
  }
}

void main() {
  late FakeSettingsController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    controller = FakeSettingsController(
      PreferencesRepository(await SharedPreferences.getInstance()),
    );
  });

  Future<void> pump(
    WidgetTester tester, {
    ThemeMode theme = ThemeMode.system,
    AppLanguage language = AppLanguage.system,
    ActivityType activity = ActivityType.longboard,
    bool countdownCue = true,
    bool announce = false,
    bool bestTime = true,
    bool turnHints = false,
    bool liftDetection = true,
    _Notifications? notifications,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = const Size(400, 1500);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeModeProvider.overrideWith((ref) => Stream.value(theme)),
          appLanguageProvider.overrideWith((ref) => Stream.value(language)),
          lastActivityTypeProvider.overrideWith(
            (ref) => Stream.value(activity),
          ),
          countdownCueEnabledProvider.overrideWith(
            (ref) => Stream.value(countdownCue),
          ),
          navigationAnnouncementsEnabledProvider.overrideWith(
            (ref) => Stream.value(announce),
          ),
          navigationBestTimeEnabledProvider.overrideWith(
            (ref) => Stream.value(bestTime),
          ),
          navigationTurnHintsEnabledProvider.overrideWith(
            (ref) => Stream.value(turnHints),
          ),
          liftDetectionEnabledProvider.overrideWith(
            (ref) => Stream.value(liftDetection),
          ),
          notificationPermissionSourceProvider.overrideWithValue(
            notifications ?? _Notifications(),
          ),
          settingsControllerProvider.overrideWithValue(controller),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          home: const Scaffold(body: SettingsScreen()),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('renders the three sections and option rows', (tester) async {
    await pump(tester);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('LANGUAGE'), findsOneWidget);
    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('Deutsch'), findsOneWidget);
    // The default-activity summary row shows the current activity.
    expect(find.text('Longboard'), findsOneWidget);
  });

  testWidgets('tapping a theme row calls setTheme', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Dark'));
    expect(controller.calls, contains('theme:dark'));
  });

  testWidgets('tapping a language row calls setLanguage', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Deutsch'));
    expect(controller.calls, contains('lang:german'));
  });

  testWidgets('activity row opens the picker; choosing a tile saves it', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Longboard'));
    await tester.pumpAndSettle();
    expect(find.text('Default activity'), findsOneWidget);
    await tester.tap(find.text('Scooter'));
    await tester.pumpAndSettle();
    expect(controller.calls, contains('activity:SCOOTER'));
  });

  group('countdown cue switch (#81)', () {
    testWidgets('shows the section with the switch on', (tester) async {
      await pump(tester);
      expect(find.text('COUNTDOWN'), findsOneWidget);
      expect(find.text('Count down out loud'), findsOneWidget);
      final toggle = tester.widget<Switch>(find.byType(Switch).first);
      expect(toggle.value, isTrue);
    });

    testWidgets('comes first, above the activity', (tester) async {
      await pump(tester);
      expect(
        tester.getTopLeft(find.text('COUNTDOWN')).dy,
        lessThan(tester.getTopLeft(find.text('Activity')).dy),
      );
    });

    testWidgets('one explanation only, as the section subtitle', (
      tester,
    ) async {
      await pump(tester);
      expect(
        find.textContaining('Speaks the last five seconds'),
        findsOneWidget,
      );
      expect(find.text('Before a ride starts.'), findsNothing);
    });

    testWidgets('reflects a switched-off cue', (tester) async {
      await pump(tester, countdownCue: false);
      expect(tester.widget<Switch>(find.byType(Switch).first).value, isFalse);
    });

    testWidgets('tapping the row switches the cue off', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text('Count down out loud'));
      await tester.tap(find.text('Count down out loud'));
      expect(controller.calls, contains('cue:false'));
    });

    testWidgets('German copy', (tester) async {
      await pump(tester, locale: const Locale('de'));
      expect(find.text('COUNTDOWN'), findsOneWidget);
      expect(find.text('Countdown ansagen'), findsOneWidget);
    });
  });

  group('lift detection (#196)', () {
    Switch liftSwitch(WidgetTester tester) => tester.widget<Switch>(
      find.descendant(
        of: find.ancestor(
          of: find.text('Detect lifts'),
          matching: find.byType(SettingsSwitchRow),
        ),
        matching: find.byType(Switch),
      ),
    );

    testWidgets(
      'has its own section after the navigation and before the activity, on by default',
      (tester) async {
        await pump(tester);
        expect(find.text('LIFT DETECTION'), findsOneWidget);
        expect(find.textContaining('Ski and snowboard only'), findsOneWidget);
        final activityY = tester.getTopLeft(find.text('Activity')).dy;
        final liftY = tester.getTopLeft(find.text('LIFT DETECTION')).dy;
        final languageY = tester.getTopLeft(find.text('LANGUAGE')).dy;
        final navigationY = tester
            .getTopLeft(find.text('NAVIGATION ANNOUNCEMENTS'))
            .dy;
        expect(liftY, greaterThan(navigationY));
        expect(liftY, lessThan(activityY));
        expect(activityY, lessThan(languageY));
        expect(liftSwitch(tester).value, isTrue);
      },
    );

    testWidgets('reflects a switched-off detection', (tester) async {
      await pump(tester, liftDetection: false);
      expect(liftSwitch(tester).value, isFalse);
    });

    testWidgets('tapping the row switches the detection off', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text('Detect lifts'));
      await tester.tap(find.text('Detect lifts'));
      expect(controller.calls, contains('lift:false'));
    });

    testWidgets('German copy', (tester) async {
      await pump(tester, locale: const Locale('de'));
      expect(find.text('LIFTERKENNUNG'), findsOneWidget);
      expect(find.text('Lifte erkennen'), findsOneWidget);
    });
  });

  group('navigation announcements (#166)', () {
    Switch switchAt(WidgetTester tester, int i) =>
        tester.widget<Switch>(find.byType(Switch).at(i));

    testWidgets('shows the section with both switches, off and on', (
      tester,
    ) async {
      await pump(tester);

      expect(find.text('NAVIGATION ANNOUNCEMENTS'), findsOneWidget);
      expect(find.text('Announce navigation'), findsOneWidget);
      expect(find.text('Compare with best ride'), findsOneWidget);
      expect(switchAt(tester, 1).value, isFalse);
      expect(switchAt(tester, 2).value, isFalse);
      expect(find.text('Announce turns'), findsOneWidget);
      expect(switchAt(tester, 3).value, isFalse);
    });

    testWidgets('the turn switch is greyed out while announcing is off', (
      tester,
    ) async {
      await pump(tester, turnHints: true);

      await tester.tap(find.text('Announce turns'));

      expect(switchAt(tester, 3).onChanged, isNull);
      expect(controller.calls, isNot(contains('turns:false')));
    });

    testWidgets('the turn switch works while announcing is on, also with the '
        'best-ride switch off', (tester) async {
      await pump(tester, announce: true, bestTime: false);

      await tester.tap(find.text('Announce turns'));

      expect(controller.calls, contains('turns:true'));
    });

    testWidgets('is explained in German too', (tester) async {
      await pump(tester, locale: const Locale('de'));

      expect(find.text('Navigation ansagen'), findsOneWidget);
      expect(find.text('Mit Bestzeit vergleichen'), findsOneWidget);
      expect(find.text('Abbiegen ansagen'), findsOneWidget);
    });

    testWidgets('the main switch saves', (tester) async {
      await pump(tester);

      await tester.tap(find.text('Announce navigation'));

      expect(controller.calls, contains('nav:true'));
    });

    testWidgets('the best-ride switch is greyed out while announcing is off', (
      tester,
    ) async {
      await pump(tester, bestTime: true);

      await tester.tap(find.text('Compare with best ride'));

      expect(switchAt(tester, 2).onChanged, isNull);
      expect(controller.calls, isNot(contains('best:false')));
    });

    testWidgets('the best-ride switch works while announcing is on', (
      tester,
    ) async {
      await pump(tester, announce: true);

      await tester.tap(find.text('Compare with best ride'));

      expect(controller.calls, contains('best:false'));
    });

    testWidgets('refused notifications — greyed out with a hint; a tap asks', (
      tester,
    ) async {
      final notifications = _Notifications(granted: false);
      await pump(tester, announce: true, notifications: notifications);
      await tester.pump();

      expect(find.text('Needs notifications. Tap to allow.'), findsOneWidget);
      expect(switchAt(tester, 1).onChanged, isNull);
      expect(switchAt(tester, 1).value, isFalse);
      expect(switchAt(tester, 2).onChanged, isNull);

      await tester.tap(find.text('Announce navigation'));
      await tester.pump();
      await tester.pump();

      expect(notifications.requests, 1);
      expect(find.text('Needs notifications. Tap to allow.'), findsNothing);
    });
  });
}
