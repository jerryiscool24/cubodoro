import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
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
}
