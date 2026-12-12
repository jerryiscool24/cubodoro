import 'package:cubodoro/data/database/database_service.dart';
import 'package:cubodoro/data/repositories/face_save_result.dart';
import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_problem.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DatabaseService database;
  late FacesRepository repository;
  final deepWork = Face.defaults[2].copyWith(
    minutes: 50,
    label: 'Deep work',
    ringColor: Face.palette.last,
  );

  setUp(() {
    database = DatabaseService.inMemory();
    repository = FacesRepository(database: database);
  });

  tearDown(() => database.close());

  test('returns the default faces on an empty database', () async {
    expect(await repository.loadFaces(), Face.defaults);
  });

  test('keeps a valid face across a restart', () async {
    final result = await repository.saveFace(deepWork);

    expect(result, isA<FaceSaved>().having((r) => r.face, 'face', deepWork));
    final restarted = FacesRepository(database: database);
    expect(await restarted.loadFaces(), [
      ...Face.defaults.take(2),
      deepWork,
      ...Face.defaults.skip(3),
    ]);
  });

  test('keeps earlier edits to other faces', () async {
    final shortBreak = Face.defaults.first.copyWith(
      minutes: 3,
      kind: FaceKind.focus,
    );

    await repository.saveFace(shortBreak);
    await repository.saveFace(deepWork);

    final faces = await repository.loadFaces();
    expect(faces.first, shortBreak);
    expect(faces[2], deepWork);
  });

  test('replaces an earlier edit to the same face', () async {
    await repository.saveFace(deepWork);
    final shorter = deepWork.copyWith(minutes: 40);

    await repository.saveFace(shorter);

    final faces = await repository.loadFaces();
    expect(faces.where((face) => face.slot == FaceSlot.third), [shorter]);
  });

  test('accepts the bounds of minutes and label', () async {
    final edge = Face.defaults[2].copyWith(
      minutes: 120,
      label: 'x' * Face.maxLabelLength,
    );

    expect(await repository.saveFace(edge), isA<FaceSaved>());
    expect(
      await repository.saveFace(edge.copyWith(minutes: 1)),
      isA<FaceSaved>(),
    );
  });

  test('rejects an invalid face with its problems, storing none', () async {
    final invalid = Face.defaults[2].copyWith(
      minutes: 121,
      label: 'x' * (Face.maxLabelLength + 1),
      ringColor: 0xFF123456,
    );

    final result = await repository.saveFace(invalid);

    expect(
      result,
      isA<FaceRejected>().having((r) => r.problems, 'problems', {
        FaceProblem.minutes,
        FaceProblem.label,
        FaceProblem.ringColor,
      }),
    );
    expect(await repository.loadFaces(), Face.defaults);
  });

  test('rejects the Clock face', () async {
    final clock = Face.defaults[2].copyWith(slot: FaceSlot.clock);

    final result = await repository.saveFace(clock);

    expect(
      result,
      isA<FaceRejected>().having((r) => r.problems, 'problems', {
        FaceProblem.slot,
      }),
    );
  });

  group('when the database fails', () {
    setUp(() => database.close());

    test('loads the default faces', () async {
      expect(await repository.loadFaces(), Face.defaults);
    });

    test('reports a failed save instead of throwing', () async {
      expect(await repository.saveFace(deepWork), isA<FaceSaveFailed>());
    });
  });
}
