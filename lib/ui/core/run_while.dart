import 'package:flutter/animation.dart';

/// Runs an [AnimationController] only while it should.
extension RunWhile on AnimationController {
  /// Calls [run] to start or keep this animation going while [on];
  /// otherwise stops it at 0, so nothing is left half-drawn or ticking.
  ///
  /// For an effect that only plays in some states and must stay still
  /// under Reduce Motion.
  void runWhile(bool on, void Function() run) {
    if (on) {
      run();
    } else {
      stop();
      value = 0;
    }
  }
}
