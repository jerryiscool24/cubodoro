import 'package:cubodoro/ui/core/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The main choice on a screen: tomato, dark label, 56 tall at least.
class PrimaryButton extends StatelessWidget {
  /// A primary button that calls [onPressed] (disabled when null).
  const PrimaryButton({
    required this.onPressed,
    required this.child,
    super.key,
  });

  /// Called when the button is pressed; null disables it.
  final VoidCallback? onPressed;

  /// The label.
  final Widget child;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: primaryButtonStyle,
    child: child,
  );
}

/// The second choice: outlined, transparent, 48 tall at least.
class SecondaryButton extends StatelessWidget {
  /// A secondary button that calls [onPressed] (disabled when null).
  const SecondaryButton({
    required this.onPressed,
    required this.child,
    super.key,
  });

  /// Called when the button is pressed; null disables it.
  final VoidCallback? onPressed;

  /// The label.
  final Widget child;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: secondaryButtonStyle,
    child: child,
  );
}

/// A dangerous choice: the secondary's size, filled with the danger tone.
class DestructiveButton extends StatelessWidget {
  /// A destructive button that calls [onPressed] (disabled when null).
  const DestructiveButton({
    required this.onPressed,
    required this.child,
    super.key,
  });

  /// Called when the button is pressed; null disables it.
  final VoidCallback? onPressed;

  /// The label.
  final Widget child;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: destructiveButtonStyle,
    child: child,
  );
}

const WidgetStatePropertyAll<Color> _onAccent = WidgetStatePropertyAll(
  AppTheme.onAccent,
);

RoundedRectangleBorder _corners(double radius) =>
    RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));

/// The look of a [PrimaryButton], and of the theme's filled buttons.
final ButtonStyle primaryButtonStyle = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(
    Size(AppTheme.minTapTarget, AppTheme.primaryButtonHeight),
  ),
  shape: WidgetStatePropertyAll(_corners(AppTheme.primaryButtonRadius)),
  backgroundColor: const WidgetStatePropertyAll(AppTheme.accent),
  foregroundColor: _onAccent,
  textStyle: const WidgetStatePropertyAll(
    TextStyle(
      fontSize: AppTheme.primaryButtonLabelSize,
      fontWeight: AppTheme.primaryButtonLabelWeight,
    ),
  ),
);

/// The look of a [SecondaryButton], and of the theme's outlined buttons.
final ButtonStyle secondaryButtonStyle = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(
    Size(AppTheme.minTapTarget, AppTheme.secondaryButtonHeight),
  ),
  shape: WidgetStatePropertyAll(_corners(AppTheme.buttonRadius)),
  backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
  foregroundColor: const WidgetStatePropertyAll(AppTheme.ink),
  side: const WidgetStatePropertyAll(
    BorderSide(
      color: AppTheme.lineStrong,
      width: AppTheme.secondaryButtonBorderWidth,
    ),
  ),
);

/// The look of a [DestructiveButton].
final ButtonStyle destructiveButtonStyle = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(
    Size(AppTheme.minTapTarget, AppTheme.secondaryButtonHeight),
  ),
  shape: WidgetStatePropertyAll(_corners(AppTheme.buttonRadius)),
  backgroundColor: const WidgetStatePropertyAll(AppTheme.dangerFill),
  foregroundColor: _onAccent,
);
