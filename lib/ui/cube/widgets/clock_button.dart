import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// A text button over the cube, such as Plan or Recap, shown only while
/// the Clock face is in front and at rest
/// ([CubeViewModel.isClockAtRest]), so never over a running session.
class ClockButton extends StatelessWidget {
  /// Creates a button reading [text], announced to a screen reader as
  /// [label], that calls [onPressed] with its context.
  const new({
    required this.label,
    required this.text,
    required this.onPressed,
    super.key,
  });

  /// What a screen reader announces.
  final String label;

  /// What the button reads.
  final String text;

  /// What a tap does, given the button's context.
  final void Function(BuildContext context) onPressed;

  @override
  Widget build(BuildContext context) {
    final visible = context.select<CubeViewModel, bool>(
      (viewModel) => viewModel.isClockAtRest,
    );
    if (!visible) return const SizedBox.shrink();
    return Semantics(
      label: label,
      button: true,
      excludeSemantics: true,
      child: TextButton(onPressed: () => onPressed(context), child: Text(text)),
    );
  }
}
