import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/data/db/database_startup.dart';
import 'package:retrail/features/shell/startup_failure_screen.dart';

StartupFailure _fail(String text) =>
    StartupFailure(StateError(text), StackTrace.empty);

void main() {
  // #139: a failing database open used to leave the launch screen up for good.
  testWidgets('shows the message and a retry button', (tester) async {
    await tester.pumpWidget(
      StartupFailureApp(
        failure: _fail('disk I/O error'),
        retry: () async => _fail('again'),
        onRecovered: () {},
      ),
    );
    expect(find.text('Retrail can’t open your rides right now'), findsOne);
    expect(find.text('Try again'), findsOne);
  });

  testWidgets('a retry that works hands over to the app', (tester) async {
    var recovered = 0;
    await tester.pumpWidget(
      StartupFailureApp(
        failure: _fail('first'),
        retry: () async => null,
        onRecovered: () => recovered++,
      ),
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(recovered, 1);
  });

  testWidgets('a retry that fails again stays and can be repeated', (
    tester,
  ) async {
    var tries = 0;
    var recovered = 0;
    await tester.pumpWidget(
      StartupFailureApp(
        failure: _fail('first'),
        retry: () async => ++tries > 1 ? null : _fail('second'),
        onRecovered: () => recovered++,
      ),
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(recovered, 0);
    expect(find.text('Try again'), findsOne); // enabled again, not stuck busy
    expect(find.text('StateError: Bad state: second'), findsOne);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(recovered, 1);
  });

  // #208: the rider can see and copy the real error for a report.
  testWidgets('shows the error and copies its details', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await tester.pumpWidget(
      StartupFailureApp(
        failure: _fail('disk I/O error'),
        retry: () async => null,
        onRecovered: () {},
      ),
    );
    expect(find.text('StateError: Bad state: disk I/O error'), findsOne);
    await tester.tap(find.text('Copy error details'));
    await tester.pump();
    expect(copied, 'StateError: Bad state: disk I/O error');
    expect(find.text('Error details copied'), findsOne);
  });
}
