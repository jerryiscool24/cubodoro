import 'package:cubodoro/domain/models/session_record.dart';

/// What reading the session log came to
/// (`SessionRepository.recordsOn`).
sealed class SessionLogResult {
  const new();
}

/// The log was read.
final class SessionLogRead extends SessionLogResult {
  /// Creates the result for the [records] read.
  const new(this.records);

  /// The records read, in the order they ended.
  final List<SessionRecord> records;
}

/// The log could not be read: storage failed with [error].
final class SessionLogUnreadable extends SessionLogResult {
  /// Creates the result for a storage failure.
  const new(this.error);

  /// What storage raised.
  final Object error;
}
