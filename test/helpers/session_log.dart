import 'package:cubodoro/data/repositories/session_log_result.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/domain/models/session_record.dart';

/// Reading the session log in tests.
extension SessionLogInTests on SessionRepository {
  /// Every record that ended on [day]'s local date
  /// ([SessionRepository.recordsOn]); throws a [StateError] if the log
  /// could not be read, failing the test.
  Future<List<SessionRecord>> recordsRead(DateTime day) async =>
      switch (await recordsOn(day)) {
        SessionLogRead(:final records) => records,
        SessionLogUnreadable(:final error) => throw StateError(
          'Session log unreadable: $error',
        ),
      };
}
