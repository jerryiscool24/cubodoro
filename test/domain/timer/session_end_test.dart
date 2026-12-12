import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/timer/session.dart';
import 'package:cubodoro/domain/timer/session_end.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a focus face ends focus, a break face ends the break', () {
    expect(SessionEnd.of(FaceKind.focus), SessionEnd.focusOver);
    expect(SessionEnd.of(FaceKind.breakTime), SessionEnd.breakOver);
  });

  test('a session ends the way its face does', () {
    final focus = Face.defaults.firstWhere((f) => f.kind == FaceKind.focus);
    final rest = Face.defaults.firstWhere((f) => f.kind == FaceKind.breakTime);
    final now = DateTime(2026, 12, 12, 9);

    expect(Session.start(focus, at: now).end, SessionEnd.focusOver);
    expect(Session.start(rest, at: now).end, SessionEnd.breakOver);
  });
}
