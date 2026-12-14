import 'dart:async';

import 'package:cubodoro/data/repositories/plan_repository.dart';
import 'package:cubodoro/data/repositories/session_repository.dart';
import 'package:cubodoro/data/services/clock.dart';
import 'package:cubodoro/domain/models/day_recap.dart';
import 'package:cubodoro/domain/models/session_record.dart';
import 'package:flutter/foundation.dart';

/// Makes the view model of one showing of the day recap; provided by the
/// composition root.
typedef CreateRecap = RecapViewModel Function();

/// The day recap screen's state: today's [recap], once read.
///
/// Reads today's plan from the [PlanRepository] and today's session log
/// from the [SessionRepository], by the [Clock], and works the figures out
/// with [DayRecap].
class RecapViewModel extends ChangeNotifier {
  /// Starts reading today's plan and session log at once.
  new({
    required this._planRepository,
    required this._sessionRepository,
    required this._clock,
  }) {
    unawaited(_load());
  }

  final PlanRepository _planRepository;
  final SessionRepository _sessionRepository;
  final Clock _clock;

  DayRecap? _recap;
  bool _disposed = false;

  /// Today's recap; null while it is still being read.
  DayRecap? get recap => _recap;

  Future<void> _load() async {
    final day = _clock.now();
    final plan = await _planRepository.planOn(day);
    final records = await _recordsOn(day);
    if (_disposed) return;
    _recap = DayRecap.of(plan: plan, records: records, day: day);
    notifyListeners();
  }

  /// [day]'s session log; an unreadable database reads as empty rather
  /// than failing the screen.
  Future<List<SessionRecord>> _recordsOn(DateTime day) async {
    try {
      return await _sessionRepository.recordsOn(day);
    } on Object catch (error) {
      debugPrint('RecapViewModel: reading no sessions ($error)');
      return const [];
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
