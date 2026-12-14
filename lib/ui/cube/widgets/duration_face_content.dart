import 'package:cubodoro/ui/core/painters/segment_ring_painter.dart';
import 'package:cubodoro/ui/core/run_while.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_digits.dart';
import 'package:cubodoro/ui/cube/widgets/face_phase.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:material_ui/material_ui.dart';

/// A duration [face]'s ring in [ring], with [shown] in digits and the
/// label centred inside it.
class DurationFaceContent extends StatefulWidget {
  /// Creates [face]'s content: its ring in [ring], showing [shown].
  const new({
    required this.face,
    required this.ring,
    required this.shown,
    super.key,
  });

  /// The face this fills.
  final FaceWidget face;

  /// The ring's colour outside the last minute.
  final Color ring;

  /// The time the digits show.
  final Duration shown;

  @override
  State<DurationFaceContent> createState() => _DurationFaceContentState();
}

class _DurationFaceContentState extends State<DurationFaceContent>
    with SingleTickerProviderStateMixin {
  /// The leading segment's glow pulse, repeating while counting down.
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: AppTheme.countdownPulse,
  );

  /// Whether the device asks for reduced motion
  /// ([MediaQuery.disableAnimationsOf]): nothing glows or bursts.
  bool _reduced = false;

  /// Whether the leading segment glows: while counting down, unless
  /// [_reduced].
  bool _glows = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateGlow();
  }

  @override
  void didUpdateWidget(DurationFaceContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateGlow();
  }

  void _updateGlow() {
    _reduced = MediaQuery.disableAnimationsOf(context);
    _glows = widget.face.running && !_reduced;
    _glow.runWhile(_glows, () {
      if (!_glow.isAnimating) _glow.repeat();
    });
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final face = widget.face;
    return Padding(
      padding: EdgeInsets.all(face.size * AppTheme.faceRingInsetFraction),
      // The ring repaints every frame while timed: its own layer, with the
      // digits and label in another, keeps that from repainting them.
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ringPainter(),
          child: RepaintBoundary(
            child: Center(
              child: _Readout(face: face, shown: widget.shown),
            ),
          ),
        ),
      ),
    );
  }

  /// The ring: bursting (unless [_reduced]) and refilling as a finish
  /// runs, otherwise following
  /// the face's ring light if given, glowing while counting down; unlit
  /// with neither. Warm and heavier in the last minute.
  SegmentRingPainter _ringPainter() {
    final face = widget.face;
    final ring = face.lastMinute ? AppTheme.lastMinuteRingColor : widget.ring;
    final track = AppTheme.ringTrackColor(ring);
    final weight = face.lastMinute ? AppTheme.lastMinuteRingWeight : 1.0;
    if (face.phase case FaceFinishing(progress: final finish)) {
      return SegmentRingPainter.live(
        lit: finish,
        burst: _reduced ? null : finish,
        color: ring,
        trackColor: track,
      );
    }
    final lit = face.ringLit;
    if (lit == null) {
      return SegmentRingPainter(
        lit: 0,
        color: ring,
        trackColor: track,
        weight: weight,
      );
    }
    return SegmentRingPainter.live(
      lit: lit,
      color: ring,
      trackColor: track,
      glow: _glows ? _glow : null,
      glowColor: face.lastMinute ? AppTheme.lastMinuteGlowColor : null,
      weight: weight,
    );
  }
}

/// A duration [face]'s status, digits showing [shown] and label, stacked.
class _Readout extends StatelessWidget {
  const new({required this.face, required this.shown});

  final FaceWidget face;
  final Duration shown;

  @override
  Widget build(BuildContext context) {
    final size = face.size;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            FaceDigits(face: face, shown: shown),
            if (face.status case final status?)
              // Above the digits without moving them, so they stay put
              // when the status goes.
              Positioned(
                left: 0,
                right: 0,
                bottom:
                    size *
                    (AppTheme.faceDigitsHeightFraction +
                        AppTheme.faceCaptionGapFraction),
                child: _Status(face: face, status: status),
              ),
          ],
        ),
        SizedBox(height: size * AppTheme.faceCaptionGapFraction),
        if (face.task case final task?) _Caption(task, size: size),
        _Caption(face.label, size: size),
        if (face.kind case final kind?) _Caption(kind, size: size),
      ],
    );
  }
}

/// [text] in caption type under a duration face's digits, on a cube of
/// edge [size], shrunk to fit as wide as the digits.
class _Caption extends StatelessWidget {
  const new(this.text, {required this.size});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * AppTheme.faceDigitsWidthFraction,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        style: AppTheme.faceCaptionStyle(Theme.of(context).colorScheme, size),
      ),
    ),
  );
}

/// [status] in caption type above a duration [face]'s digits, fading out
/// as its ring lights while it arms; steady once it counts down.
class _Status extends StatelessWidget {
  const new({required this.face, required this.status});

  final FaceWidget face;
  final String status;

  @override
  Widget build(BuildContext context) {
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        status,
        maxLines: 1,
        style: AppTheme.faceCaptionStyle(
          Theme.of(context).colorScheme,
          face.size,
        ),
      ),
    );
    final lit = face.ringLit;
    if (lit == null || face.phase is FaceCounting) return text;
    return ValueListenableBuilder<double>(
      valueListenable: lit,
      builder: (context, value, child) =>
          Opacity(opacity: (1 - value).clamp(0.0, 1.0), child: child),
      child: text,
    );
  }
}
