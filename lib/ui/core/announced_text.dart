import 'package:cubodoro/ui/core/theme.dart';
import 'package:material_ui/material_ui.dart';

/// A message that appears on its own, above what comes next, so a screen
/// reader reads it out (a live region).
class AnnouncedText extends StatelessWidget {
  /// Creates the message [text].
  const new(this.text, {super.key});

  /// What it says.
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppTheme.sheetPadding),
    child: Semantics(liveRegion: true, child: Text(text)),
  );
}
