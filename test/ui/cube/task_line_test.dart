import 'package:cubodoro/ui/cube/task_line.dart';
import 'package:flutter_test/flutter_test.dart';

// Expected values follow the spec (#40): task names past 20 characters are
// cut to 20 and end in "…".
void main() {
  group('TaskLine.of', () {
    test('keeps a name of 20 characters or fewer as it is', () {
      expect(TaskLine.of('Write the report'), 'Write the report');
      expect(TaskLine.of('Exactly twenty chars'), 'Exactly twenty chars');
    });

    test('cuts a longer name to 20 characters and adds "…"', () {
      expect(TaskLine.of('Twenty-one characters'), 'Twenty-one character…');
      expect(
        TaskLine.of('Refactor the session repository'),
        'Refactor the session…',
      );
    });

    test('counts an emoji as one character and never splits it', () {
      expect(TaskLine.of('👩‍💻' * 21), '${'👩‍💻' * 20}…');
    });
  });
}
