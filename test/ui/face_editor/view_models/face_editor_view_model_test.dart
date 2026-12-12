import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_problem.dart';
import 'package:cubodoro/ui/face_editor/view_models/face_editor_view_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/helpers.dart';

void main() {
  late MockSharedPreferencesAsync storage;
  late FaceEditorViewModel editor;

  /// The default 25-minute focus face.
  final pomodoro = Face.defaults[2];

  setUp(() {
    storage = memoryPrefs();
    editor = FaceEditorViewModel(
      face: pomodoro,
      facesRepository: FacesRepository(prefs: storage),
    );
  });

  test('starts from the face being edited', () {
    expect(editor.draft, pomodoro);
    expect(editor.canSave, isTrue);
  });

  test('saves every edited field and returns the stored face', () async {
    editor
      ..setMinutes(50)
      ..setLabel('Deep work')
      ..setRingColor(Face.palette.last)
      ..setKind(FaceKind.breakTime);

    final saved = await editor.save();

    final expected = pomodoro.copyWith(
      minutes: 50,
      label: 'Deep work',
      ringColor: Face.palette.last,
      kind: FaceKind.breakTime,
    );
    expect(saved, expected);
    expect(
      await FacesRepository(prefs: storage).loadFaces(),
      contains(expected),
    );
  });

  test('steps the minutes and keeps them within 1 to 120', () {
    editor.stepMinutes(1);
    expect(editor.draft.minutes, 26);

    editor.setMinutes(200);
    expect(editor.draft.minutes, 120);

    editor.stepMinutes(-500);
    expect(editor.draft.minutes, 1);
  });

  test('a label that just names the minutes follows them', () {
    editor.setMinutes(30);
    expect(editor.draft.label, '30');

    editor
      ..setLabel('Deep work')
      ..setMinutes(40);
    expect(editor.draft.label, 'Deep work');
  });

  test('trims the label when saving', () async {
    editor.setLabel('  Deep work ');

    expect((await editor.save())?.label, 'Deep work');
  });

  test('cannot save a blank label', () async {
    editor.setLabel('  ');

    expect(editor.problems, {FaceProblem.label});
    expect(editor.canSave, isFalse);
    expect(await editor.save(), isNull);
    verifyNever(() => storage.setString(any(), any()));
  });

  test('notifies listeners on every edit', () {
    var notified = 0;
    editor
      ..addListener(() => notified++)
      ..setMinutes(30)
      ..setLabel('x')
      ..setRingColor(Face.palette.first)
      ..setKind(FaceKind.breakTime);

    expect(notified, 4);
  });

  test('reports a failed save and lets the user try again', () async {
    final prefs = MockSharedPreferencesAsync();
    when(() => prefs.getString(any())).thenAnswer((_) async => null);
    when(() => prefs.setString(any(), any()))
        .thenThrow(PlatformException(code: 'io'));
    final failing = FaceEditorViewModel(
      face: pomodoro,
      facesRepository: FacesRepository(prefs: prefs),
    );

    expect(await failing.save(), isNull);
    expect(failing.saveFailed, isTrue);
    expect(failing.canSave, isTrue);
  });
}
