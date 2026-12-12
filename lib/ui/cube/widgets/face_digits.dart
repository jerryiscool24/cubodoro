import 'dart:math' as math;

import 'package:cubodoro/ui/core/painters/seven_segment_painter.dart';
import 'package:cubodoro/ui/core/run_while.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:material_ui/material_ui.dart';

/// [shown] in seven-segment digits, dimmed if [face] is paused. In the last
/// minute of a countdown they pulse, growing and settling back over
/// [AppTheme.lastMinutePulse], each time [shown] changes.
class FaceDigits extends StatefulWidget {
  /// Creates [face]'s digits showing [shown].
  const new({required this.face, required this.shown, super.key});

  /// The face the digits are on.
  final FaceWidget face;

  /// The time the digits show.
  final Duration shown;

  @override
  State<FaceDigits> createState() => _FaceDigitsState();
}

class _FaceDigitsState extends State<FaceDigits>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppTheme.lastMinutePulse,
  );

  bool get _pulses =>
      widget.face.running &&
      widget.face.lastMinute &&
      !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pulse.runWhile(_pulses, () {
      if (!_pulse.isAnimating) _pulse.forward(from: 0);
    });
  }

  @override
  void didUpdateWidget(FaceDigits oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pulse.runWhile(_pulses, () {
      if (widget.shown != oldWidget.shown || !oldWidget.face.lastMinute) {
        _pulse.forward(from: 0);
      }
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final face = widget.face;
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: face.size * AppTheme.faceDigitsWidthFraction,
      height: face.size * AppTheme.faceDigitsHeightFraction,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, child) => Transform.scale(
          scale:
              1 +
              AppTheme.lastMinuteDigitPulse * math.sin(_pulse.value * math.pi),
          child: child,
        ),
        // Its own layer, so the pulse scales the digits without repainting
        // them.
        child: RepaintBoundary(
          child: CustomPaint(
            painter: SevenSegmentPainter(
              text: _mmss(widget.shown),
              color: face.paused
                  ? AppTheme.pausedDigitColor(colors)
                  : AppTheme.digitColor(colors),
              offColor: AppTheme.digitOffColor(colors),
            ),
          ),
        ),
      ),
    );
  }

  /// [time] as minutes and seconds, each at least two digits: `05:00`,
  /// `120:00`.
  static String _mmss(Duration time) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(time.inMinutes)}:'
        '${twoDigits(time.inSeconds.remainder(60))}';
  }
}
