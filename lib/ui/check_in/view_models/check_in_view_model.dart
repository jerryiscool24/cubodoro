import 'dart:async';

import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/task.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// When a check-in is asked.
enum CheckInKind {
  /// A focus session ran to its end: `Done with [task]?`, answered Keep
  /// going ([CheckInAnswer.stay]) or Done ([CheckInAnswer.moveOn]).
  afterFocus,

  /// A break ran to its end: `Back to [task]?`, answered Continue
  /// ([CheckInAnswer.stay]) or Switch task ([CheckInAnswer.moveOn]).
  afterBreak,
}

/// How a check-in was answered. What each means is up to whoever asked.
enum CheckInAnswer {
  /// Keep the task current: Keep going after focus, Continue after a
  /// break. Also what no answer
  /// before the deadline counts as.
  stay,

  /// Move off the task: Done after focus, Switch task after a break.
  moveOn,
}

/// A question about the current [task], asked as a session ends, waiting
/// for an answer until [deadline].
@immutable
final class CheckIn {
  /// Creates a check-in of [kind] about [task].
  const new({required this.kind, required this.task, required this.deadline});

  /// How long a check-in waits for an answer after its session ends.
  static const timeout = Duration(seconds: 10);

  /// When it is asked, and so what it asks.
  final CheckInKind kind;

  /// The task it asks about.
  final Task task;

  /// When no answer counts as [CheckInAnswer.stay], by the [Clock].
  final DateTime deadline;

  @override
  bool operator ==(Object other) =>
      other is CheckIn &&
      other.kind == kind &&
      other.task == task &&
      other.deadline == deadline;

  @override
  int get hashCode => Object.hash(kind, task, deadline);
}

/// The check-in card's view model: holds the one [pending] check-in and
/// times it out. Owned by `CubeViewModel`, which asks ([ask]) when a
/// session ends and forwards the user's [answer].
///
/// The timeout runs on the [Clock], never a wall-clock timer: while a
/// check-in is pending, a ticker reads the [Clock] each frame, and the
/// first frame at or past its [CheckIn.deadline] answers it
/// [CheckInAnswer.stay]. With the app in the background no frames run, so
/// a check-in still in time is waiting on return.
class CheckInViewModel extends ChangeNotifier {
  /// Creates a view model with nothing pending.
  new({required this._clock}) {
    _ticker = Ticker((_) => _checkDeadline());
  }

  final Clock _clock;
  late final Ticker _ticker;
  CheckIn? _pending;
  Completer<CheckInAnswer>? _answer;

  /// The check-in waiting for an answer, or null when none is.
  CheckIn? get pending => _pending;

  /// Asks [checkIn] and completes with its answer: the user's, or
  /// [CheckInAnswer.stay] once its deadline passes. One already past its
  /// deadline is never shown and answers [CheckInAnswer.stay] at once. A
  /// check-in still pending is answered [CheckInAnswer.stay] first.
  Future<CheckInAnswer> ask(CheckIn checkIn) {
    answer(CheckInAnswer.stay);
    if (!_clock.now().isBefore(checkIn.deadline)) {
      return SynchronousFuture(CheckInAnswer.stay);
    }
    final completer = _answer = Completer<CheckInAnswer>();
    _pending = checkIn;
    _ticker.start();
    notifyListeners();
    return completer.future;
  }

  /// Answers the [pending] check-in with [answer]. Does nothing when none
  /// is pending.
  void answer(CheckInAnswer answer) {
    final completer = _answer;
    if (completer == null) return;
    _answer = null;
    _pending = null;
    _ticker.stop();
    notifyListeners();
    completer.complete(answer);
  }

  void _checkDeadline() {
    final deadline = _pending?.deadline;
    if (deadline != null && !_clock.now().isBefore(deadline)) {
      answer(CheckInAnswer.stay);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
