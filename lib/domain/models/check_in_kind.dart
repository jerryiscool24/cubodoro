import 'package:cubodoro/domain/models/check_in_answer.dart';

/// When a check-in is asked.
enum CheckInKind {
  /// A focus session ran to its end: `Done with [task]?`, answered Keep
  /// going ([CheckInAnswer.stay]) or Done ([CheckInAnswer.moveOn]).
  afterFocus,

  /// A break ran to its end: `Back to [task]?`, answered Continue
  /// ([CheckInAnswer.stay]) or Switch task ([CheckInAnswer.moveOn]).
  afterBreak,
}
