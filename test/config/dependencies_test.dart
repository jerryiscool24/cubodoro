import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/data/services/system_clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('the composition root provides the system clock', (tester) async {
    late Clock clock;
    await tester.pumpWidget(
      MultiProvider(
        providers: buildProviders(),
        child: Builder(
          builder: (context) {
            clock = context.read<Clock>();
            return const SizedBox();
          },
        ),
      ),
    );

    expect(clock, isA<SystemClock>());
  });
}
