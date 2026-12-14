import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_slot.dart';
import 'package:cubodoro/domain/models/plan_session.dart';
import 'package:cubodoro/domain/timer/timer_state.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/task_line.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:cubodoro/ui/cube/widgets/face_phase.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The face of the cube in [slot], as [CubeViewModel] has it: the Clock
/// face, with today's rounds against the daily goal, or a duration face,
/// showing the timer if it is the timed face.
///
/// Rebuilds only when its own face, upright turn or timer state changes,
/// not on every frame the cube moves. While its face is timed, the ring
/// follows [CubeViewModel.ringLit] by repainting alone, and the digits
/// rebuild only when [CubeViewModel.remaining] ticks over a second. A face
/// that has finished follows [CubeViewModel.finishProgress] instead.
class CubeFace extends StatelessWidget {
  /// Creates the face in [slot] for a cube of edge [size].
  const new({required this.slot, required this.size, super.key});

  /// Which side of the cube this is.
  final FaceSlot slot;

  /// The cube's edge in logical px.
  final double size;

  @override
  Widget build(BuildContext context) {
    final (face, quarterTurns, timer) = context
        .select<CubeViewModel, (Face?, int, TimerState?)>(
          (viewModel) => (
            viewModel.faceIn(slot),
            viewModel.uprightQuarterTurns(slot),
            viewModel.timer.face?.slot == slot ? viewModel.timer : null,
          ),
        );
    if (face == null) {
      return _ClockFace(size: size, quarterTurns: quarterTurns);
    }
    if (timer == null || timer is TimerIdle) {
      return _DurationFace(
        face: face,
        size: size,
        quarterTurns: quarterTurns,
        time: face.duration,
      );
    }
    return _TimedFace(
      face: face,
      size: size,
      quarterTurns: quarterTurns,
      timer: timer,
    );
  }
}

/// The Clock face, with today's rounds as dots against the daily goal.
class _ClockFace extends StatelessWidget {
  const new({required this.size, required this.quarterTurns});

  final double size;
  final int quarterTurns;

  @override
  Widget build(BuildContext context) {
    final (rounds, goal) = context.select<CubeViewModel, (int, int)>(
      (viewModel) => (viewModel.today.roundsToday, viewModel.today.goal),
    );
    final strings = AppLocalizations.of(context);
    return FaceWidget(
      label: strings.clockFace,
      size: size,
      quarterTurns: quarterTurns,
      dailyRounds: (
        rounds: rounds,
        goal: goal,
        semanticsLabel: strings.clockDailyRounds(rounds, goal),
      ),
    );
  }
}

/// A duration [face] that [timer] is about: arming, running, paused or
/// finished. A focus face counting down with a plan shows the current task
/// and, while running, its session N of M.
class _TimedFace extends StatelessWidget {
  const new({
    required this.face,
    required this.size,
    required this.quarterTurns,
    required this.timer,
  });

  final Face face;
  final double size;
  final int quarterTurns;
  final TimerState timer;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>();
    final strings = AppLocalizations.of(context);
    final planned = context.select<CubeViewModel, (String?, PlanSession?)>(
      (viewModel) =>
          (viewModel.today.currentTask?.title, viewModel.today.session),
    );
    final counting = timer is TimerRunning || timer is TimerPaused;
    final (task, session) = face.kind == FaceKind.focus && counting
        ? planned
        : (null, null);
    final (status, lit) = switch (timer) {
      TimerArming() => (strings.timerStarting, true),
      TimerRunning() => (
        session == null
            ? null
            : strings.timerPlanSession(session.number, session.of),
        true,
      ),
      TimerPaused() => (strings.timerPaused, true),
      TimerIdle() || TimerFinished() => (null, false),
    };
    return ValueListenableBuilder<Duration>(
      valueListenable: viewModel.remaining,
      builder: (context, remaining, _) => _DurationFace(
        face: face,
        size: size,
        quarterTurns: quarterTurns,
        time: remaining,
        ringLit: lit ? viewModel.ringLit : null,
        status: status,
        task: task == null ? null : TaskLine.of(task),
        phase: switch (timer) {
          TimerRunning() || TimerPaused() => FaceCounting(
            paused: timer is TimerPaused,
            lastMinute: remaining <= AppTheme.lastMinute,
          ),
          TimerFinished() => FaceFinishing(viewModel.finishProgress),
          TimerIdle() || TimerArming() => const FaceStill(),
        },
      ),
    );
  }
}

/// [face] drawn as a [FaceWidget] showing [time], and whether it times
/// focus or a break.
class _DurationFace extends StatelessWidget {
  const new({
    required this.face,
    required this.size,
    required this.quarterTurns,
    required this.time,
    this.ringLit,
    this.status,
    this.task,
    this.phase = const FaceStill(),
  });

  final Face face;
  final double size;
  final int quarterTurns;
  final Duration time;
  final ValueListenable<double>? ringLit;
  final String? status;
  final String? task;
  final FacePhase phase;

  @override
  Widget build(BuildContext context) => FaceWidget(
    label: face.label,
    size: size,
    ringColor: Color(face.ringColor),
    time: time,
    kind: switch (face.kind) {
      FaceKind.focus => AppLocalizations.of(context).faceKindFocus,
      FaceKind.breakTime => AppLocalizations.of(context).faceKindBreak,
    },
    ringLit: ringLit,
    status: status,
    task: task,
    phase: phase,
    quarterTurns: quarterTurns,
  );
}
