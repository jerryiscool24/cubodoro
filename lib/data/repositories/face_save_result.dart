import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_problem.dart';

/// What saving a [Face] came to.
sealed class FaceSaveResult {
  const new();
}

/// The face was stored.
final class FaceSaved extends FaceSaveResult {
  /// Creates the result for a stored [face].
  const new(this.face);

  /// The face as stored.
  final Face face;
}

/// The face was not stored because of its [problems].
final class FaceRejected extends FaceSaveResult {
  /// Creates the result for a face with [problems].
  const new(this.problems);

  /// What is wrong with the face; never empty.
  final Set<FaceProblem> problems;
}

/// The face was valid but storage failed with [error].
final class FaceSaveFailed extends FaceSaveResult {
  /// Creates the result for a storage failure.
  const new(this.error);

  /// What storage raised.
  final Object error;
}
