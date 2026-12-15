import 'package:cubodoro/ui/core/app_buttons.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget button, {
  double textScale = 1,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.theme,
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(body: Center(child: button)),
    ),
  ),
);

void main() {
  testWidgets('primary: 56 tall, tomato fill, dark label', (tester) async {
    await _pump(
      tester,
      PrimaryButton(onPressed: () {}, child: const Text('Go')),
    );
    expect(tester.getSize(find.byType(PrimaryButton)).height, 56);
    final style = tester.widget<FilledButton>(find.byType(FilledButton)).style!;
    expect(style.backgroundColor!.resolve({}), AppTheme.accent);
    expect(style.foregroundColor!.resolve({}), AppTheme.onAccent);
    final label = style.textStyle!.resolve({})!;
    expect(label.fontSize, 17);
    expect(label.fontWeight, FontWeight.w600);
    final shape = style.shape!.resolve({})! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(16));
  });

  testWidgets('secondary: 48 tall, transparent, strong outline', (
    tester,
  ) async {
    await _pump(
      tester,
      SecondaryButton(onPressed: () {}, child: const Text('Back')),
    );
    expect(tester.getSize(find.byType(SecondaryButton)).height, 48);
    final button = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    final style = button.style!;
    expect(style.side!.resolve({})!.color, AppTheme.lineStrong);
    expect(style.side!.resolve({})!.width, 1);
    expect(style.backgroundColor!.resolve({}), Colors.transparent);
    final shape = style.shape!.resolve({})! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(12));
  });

  testWidgets('destructive: 48 tall, danger fill, dark label', (tester) async {
    await _pump(
      tester,
      DestructiveButton(onPressed: () {}, child: const Text('Delete')),
    );
    expect(tester.getSize(find.byType(DestructiveButton)).height, 48);
    final style = tester.widget<FilledButton>(find.byType(FilledButton)).style!;
    expect(style.backgroundColor!.resolve({}), AppTheme.dangerFill);
    expect(style.foregroundColor!.resolve({}), AppTheme.onAccent);
  });

  testWidgets('buttons grow with large text', (tester) async {
    await _pump(
      tester,
      PrimaryButton(
        onPressed: () {},
        child: const Text('A long label that wraps onto many lines of text'),
      ),
      textScale: 2,
    );
    expect(tester.getSize(find.byType(PrimaryButton)).height, greaterThan(56));
  });

  testWidgets('a button keeps its name and role', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      PrimaryButton(onPressed: () {}, child: const Text('Go')),
    );
    expect(
      tester.getSemantics(find.byType(PrimaryButton)),
      matchesSemantics(
        label: 'Go',
        isButton: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('a disabled button cannot be tapped', (tester) async {
    var taps = 0;
    await _pump(
      tester,
      Column(
        children: [
          const PrimaryButton(onPressed: null, child: Text('Off')),
          PrimaryButton(onPressed: () => taps++, child: const Text('On')),
        ],
      ),
    );
    await tester.tap(find.text('Off'), warnIfMissed: false);
    await tester.tap(find.text('On'));
    expect(taps, 1);
  });
}
