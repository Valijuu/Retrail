import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/domain/navigation_cues.dart';
import 'package:retrail/l10n/app_localizations.dart';
import 'package:retrail/navigation/navigation_providers.dart';
import 'package:retrail/navigation/widgets/navigation_status.dart';

class _Controller extends NavigationController {
  @override
  NavigationState build() => const NavigationState();

  void set(NavigationState next) => state = next;
}

class _Screen extends ConsumerWidget {
  const _Screen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    listenNavigationEnded(ref, context);
    return const Scaffold(body: Center(child: NavigationStatusChip()));
  }
}

void main() {
  Future<_Controller> pump(WidgetTester tester, {Locale? locale}) async {
    final container = ProviderContainer(
      overrides: [navigationControllerProvider.overrideWith(_Controller.new)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale ?? const Locale('en'),
          home: const _Screen(),
        ),
      ),
    );
    return container.read(navigationControllerProvider.notifier) as _Controller;
  }

  testWidgets('no chip before the direction is decided', (tester) async {
    await pump(tester);

    expect(find.byKey(const ValueKey('navigation-chip')), findsNothing);
  });

  testWidgets('no chip while the time comparison runs', (tester) async {
    final c = await pump(tester);

    c.set(const NavigationState(comparison: TimeComparison.running));
    await tester.pump();

    expect(find.byKey(const ValueKey('navigation-chip')), findsNothing);
  });

  testWidgets('a route too coarse for turns shows its own chip (#193)', (
    tester,
  ) async {
    final c = await pump(tester);

    c.set(const NavigationState(turnsTooCoarse: true));
    await tester.pump();

    expect(
      find.byKey(const ValueKey('navigation-coarse-chip')),
      findsOneWidget,
    );
    expect(find.text('No turn hints: route too coarse'), findsOneWidget);
    expect(find.byKey(const ValueKey('navigation-chip')), findsNothing);
  });

  testWidgets('both chips together, in German too', (tester) async {
    final c = await pump(tester, locale: const Locale('de'));

    c.set(
      const NavigationState(
        comparison: TimeComparison.unavailable,
        turnsTooCoarse: true,
      ),
    );
    await tester.pump();

    expect(find.text('Ohne Zeitvergleich'), findsOneWidget);
    expect(find.text('Keine Abbiegehinweise: Strecke zu grob'), findsOneWidget);
  });

  testWidgets('no comparison only because of another activity: its own, more '
      'specific chip instead of "No time comparison" (#212)', (tester) async {
    final c = await pump(tester);

    c.set(
      const NavigationState(
        comparison: TimeComparison.unavailable,
        otherActivityOnly: true,
      ),
    );
    await tester.pump();

    expect(find.text('No time comparison: other activity'), findsOneWidget);
    expect(find.text('No time comparison'), findsNothing);
  });

  testWidgets('the other-activity chip in German (#212)', (tester) async {
    final c = await pump(tester, locale: const Locale('de'));

    c.set(
      const NavigationState(
        comparison: TimeComparison.unavailable,
        otherActivityOnly: true,
      ),
    );
    await tester.pump();

    expect(find.text('Zeitvergleich aus: andere Aktivität'), findsOneWidget);
    expect(find.text('Ohne Zeitvergleich'), findsNothing);
  });

  testWidgets('"No time comparison" when there is none (#214)', (tester) async {
    final c = await pump(tester);

    c.set(const NavigationState(comparison: TimeComparison.unavailable));
    await tester.pump();

    expect(find.text('No time comparison'), findsOneWidget);
  });

  testWidgets('refused notifications show why nothing is spoken (#214)', (
    tester,
  ) async {
    final c = await pump(tester);

    c.set(const NavigationState(notificationsRefused: true));
    await tester.pump();

    expect(
      find.byKey(const ValueKey('navigation-notifications-chip')),
      findsOneWidget,
    );
    expect(
      find.text('Announcements off: notifications not allowed'),
      findsOneWidget,
    );
  });

  testWidgets('"Time comparison off" once it ended, in German too', (
    tester,
  ) async {
    final c = await pump(tester, locale: const Locale('de'));

    c.set(
      const NavigationState(
        comparison: TimeComparison.off,
        offReason: TimeOffReason.shortcut,
        endedCount: 1,
      ),
    );
    await tester.pump();

    expect(find.text('Zeitvergleich aus'), findsOneWidget);
  });

  for (final (reason, text) in [
    (TimeOffReason.leftRoute, 'Time comparison ended: off route'),
    (TimeOffReason.shortcut, 'Time comparison ended: shortcut'),
    (TimeOffReason.turnaround, 'Time comparison ended: direction changed'),
  ]) {
    testWidgets('the snack bar says why: $reason', (tester) async {
      final c = await pump(tester);

      c.set(
        NavigationState(
          comparison: TimeComparison.off,
          offReason: reason,
          endedCount: 1,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(text), findsOneWidget);
    });
  }

  testWidgets('the snack bar comes once per ending, not per change', (
    tester,
  ) async {
    final c = await pump(tester);
    c.set(
      const NavigationState(
        comparison: TimeComparison.off,
        offReason: TimeOffReason.shortcut,
        endedCount: 1,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Time comparison ended: shortcut'), findsNothing);

    c.set(
      const NavigationState(
        comparison: TimeComparison.off,
        offReason: TimeOffReason.shortcut,
        endedCount: 1,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Time comparison ended: shortcut'), findsNothing);
  });
}
