import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/features/history_map/history_map_providers.dart';
import 'package:retrail/features/history_map/widgets/history_view_switch.dart';
import 'package:retrail/l10n/app_localizations.dart';

void main() {
  Future<void> pump(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          historyViewProvider.overrideWith(
            (ref) => Stream.value(HistoryView.list),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('de'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: HistoryViewSwitch()),
        ),
      ),
    );
    await tester.pump();
  }

  for (final width in [320.0, 375.0, 414.0]) {
    testWidgets('"Strecken" stays on one line at $width dp (German)', (
      tester,
    ) async {
      await pump(tester, width);

      final label = tester.getSize(find.text('Strecken'));
      final other = tester.getSize(find.text('Liste'));

      expect(label.height, closeTo(other.height, 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the icons show on a wide screen and go on a narrow one', (
    tester,
  ) async {
    await pump(tester, 414);
    expect(find.byIcon(Icons.route), findsOneWidget);

    await pump(tester, 300);
    expect(find.byIcon(Icons.route), findsNothing);
  });
}
