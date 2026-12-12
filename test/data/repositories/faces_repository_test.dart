import 'package:cubodoro/data/repositories/face_save_result.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_problem.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/helpers.dart';

void main() {
  late MockSharedPreferencesAsync prefs;
  late FacesRepository repository;

  setUp(() {
    prefs = MockSharedPreferencesAsync();
    repository = FacesRepository(prefs: prefs);
  });

  test('returns the default faces when nothing is stored', () async {
    when(() => prefs.getString(any())).thenAnswer((_) async => null);

    expect(await repository.loadFaces(), Face.defaults);
  });

  test('returns the stored faces', () async {
    when(() => prefs.getString('faces')).thenAnswer(
      (_) async =>
          '[{"slot":"third","minutes":30,"label":"Deep work", '
          '"ringColor":4278190335,"kind":"focus"}]',
    );

    final faces = await repository.loadFaces();

    expect(
      faces.singleWhere((face) => face.slot == FaceSlot.third),
      const Face(
        slot: FaceSlot.third,
        minutes: 30,
        label: 'Deep work',
        ringColor: 0xFF0000FF,
        kind: FaceKind.focus,
      ),
    );
    expect(
      faces.singleWhere((face) => face.slot == FaceSlot.first),
      Face.defaults.first,
      reason: 'slots missing from storage keep their defaults',
    );
  });

  test('falls back to the defaults when the stored value is corrupt', () async {
    when(() => prefs.getString('faces')).thenAnswer((_) async => '{not json');

    expect(await repository.loadFaces(), Face.defaults);
  });

  test('falls back to the defaults when storage fails', () async {
    when(() => prefs.getString('faces'))
        .thenThrow(PlatformException(code: 'io'));

    expect(await repository.loadFaces(), Face.defaults);
  });

  group('saveFace', () {
    late MockSharedPreferencesAsync storage;
    late FacesRepository saving;
    final deepWork = Face.defaults[2].copyWith(
      minutes: 50,
      label: 'Deep work',
      ringColor: Face.palette.last,
    );

    setUp(() {
      storage = memoryPrefs();
      saving = FacesRepository(prefs: storage);
    });

    test('keeps a valid face across a restart', () async {
      final result = await saving.saveFace(deepWork);

      expect(result, isA<FaceSaved>().having((r) => r.face, 'face', deepWork));
      final restarted = FacesRepository(prefs: storage);
      final faces = await restarted.loadFaces();
      expect(faces, [
        ...Face.defaults.take(2),
        deepWork,
        ...Face.defaults.skip(3),
      ]);
    });

    test('keeps earlier edits to other faces', () async {
      final shortBreak = Face.defaults.first.copyWith(minutes: 3);

      await saving.saveFace(shortBreak);
      await saving.saveFace(deepWork);

      final faces = await FacesRepository(prefs: storage).loadFaces();
      expect(faces.first, shortBreak);
      expect(faces[2], deepWork);
    });

    test('accepts the bounds of minutes and label', () async {
      final edge = Face.defaults[2].copyWith(
        minutes: 120,
        label: 'x' * Face.maxLabelLength,
      );

      expect(await saving.saveFace(edge), isA<FaceSaved>());
      expect(
        await saving.saveFace(edge.copyWith(minutes: 1)),
        isA<FaceSaved>(),
      );
    });

    test('rejects an invalid face with its problems, storing none', () async {
      final invalid = Face.defaults[2].copyWith(
        minutes: 121,
        label: 'x' * (Face.maxLabelLength + 1),
        ringColor: 0xFF123456,
      );

      final result = await saving.saveFace(invalid);

      expect(
        result,
        isA<FaceRejected>().having((r) => r.problems, 'problems', {
          FaceProblem.minutes,
          FaceProblem.label,
          FaceProblem.ringColor,
        }),
      );
      verifyNever(() => storage.setString(any(), any()));
    });

    test('rejects the Clock face', () async {
      final clock = Face.defaults[2].copyWith(slot: FaceSlot.clock);

      final result = await saving.saveFace(clock);

      expect(
        result,
        isA<FaceRejected>().having((r) => r.problems, 'problems', {
          FaceProblem.slot,
        }),
      );
    });

    test('reports a storage failure instead of throwing', () async {
      when(() => prefs.getString('faces')).thenAnswer((_) async => null);
      when(() => prefs.setString(any(), any()))
          .thenThrow(PlatformException(code: 'io'));

      expect(await repository.saveFace(deepWork), isA<FaceSaveFailed>());
    });
  });
}
