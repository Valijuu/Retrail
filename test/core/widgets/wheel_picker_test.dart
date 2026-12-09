import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrail/core/theme/app_theme.dart';
import 'package:retrail/core/widgets/wheel_picker.dart';
import 'package:retrail/l10n/app_localizations.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

Widget _app(Widget home) => MaterialApp(
  theme: buildTheme(Brightness.light),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: home),
);

/// A one-column month wheel in a sheet; the button stores what the sheet
/// returns.
class _Host extends StatefulWidget {
  const _Host({required this.initial});
  final int initial;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int? result;
  bool returned = false;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      TextButton(
        onPressed: () async {
          final picked = await showWheelSheet<int>(
            context: context,
            title: 'Month',
            initial: widget.initial,
            builder: (context, value, onChanged) => WheelPicker(
              columns: [
                WheelColumn(
                  itemCount: 12,
                  selected: value,
                  label: (i) => _months[i],
                  semanticLabel: 'Month',
                  onChanged: onChanged,
                ),
              ],
            ),
          );
          setState(() {
            result = picked;
            returned = true;
          });
        },
        child: const Text('open'),
      ),
      Text('result: $result'),
    ],
  );
}

Future<void> _drag(WidgetTester tester, int column, int rows) async {
  await tester.drag(
    find.byKey(WheelPicker.columnKey(column)),
    Offset(0, -WheelPicker.itemExtent * rows),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('dragging a wheel and confirming returns the new value', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _Host(initial: 2)));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await _drag(tester, 0, 2);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('result: 4'), findsOneWidget); // May
  });

  testWidgets('cancel returns nothing, whatever was turned', (tester) async {
    await tester.pumpWidget(_app(const _Host(initial: 2)));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await _drag(tester, 0, 2);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('result: null'), findsOneWidget);
  });

  testWidgets('the wheel opens on the selected row', (tester) async {
    await tester.pumpWidget(_app(const _Host(initial: 7)));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('result: 7'), findsOneWidget);
  });

  testWidgets('a snapped row gives a selection click', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(_app(const _Host(initial: 2)));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await _drag(tester, 0, 1);

    expect(
      calls.where(
        (c) =>
            c.method == 'HapticFeedback.vibrate' &&
            c.arguments == 'HapticFeedbackType.selectionClick',
      ),
      isNotEmpty,
    );
  });

  testWidgets('a column follows a selection changed from outside', (
    tester,
  ) async {
    var selected = 1;
    late StateSetter setOuter;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            setOuter = setState;
            return WheelPicker(
              columns: [
                WheelColumn(
                  itemCount: 12,
                  selected: selected,
                  label: (i) => _months[i],
                  semanticLabel: 'Month',
                  onChanged: (i) => selected = i,
                ),
              ],
            );
          },
        ),
      ),
    );
    setOuter(() => selected = 9);
    await tester.pumpAndSettle();

    final wheel = tester.widget<ListWheelScrollView>(
      find.byKey(WheelPicker.columnKey(0)),
    );
    expect((wheel.controller! as FixedExtentScrollController).selectedItem, 9);
  });

  testWidgets('a screen reader hears the column, its value and can step it', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var selected = 2;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => WheelPicker(
            columns: [
              WheelColumn(
                itemCount: 12,
                selected: selected,
                label: (i) => _months[i],
                semanticLabel: 'Month',
                onChanged: (i) => setState(() => selected = i),
              ),
            ],
          ),
        ),
      ),
    );
    final node = find.bySemanticsLabel('Month');
    expect(
      tester.getSemantics(node),
      matchesSemantics(
        label: 'Month',
        value: 'Mar',
        increasedValue: 'Apr',
        decreasedValue: 'Feb',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
      ),
    );
    tester.semantics.performAction(
      find.semantics.byLabel('Month'),
      SemanticsAction.increase,
    );
    await tester.pumpAndSettle();
    expect(selected, 3);
    semantics.dispose();
  });
}
