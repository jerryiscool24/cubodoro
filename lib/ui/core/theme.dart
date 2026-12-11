import 'package:material_ui/material_ui.dart';

/// The single home of Cubodoro's colours, sizes and timings, with light and
/// dark variants.
///
/// Widgets read values from here instead of using literal numbers or colours.
abstract final class AppTheme {
  /// Brand seed colour the light and dark colour schemes are derived from.
  static const Color seed = Color(0xFF3D5AFE);

  /// Background behind the cube in the light theme.
  static const Color lightBackground = Color(0xFFF5F5F7);

  /// Background behind the cube in the dark theme.
  static const Color darkBackground = Color(0xFF101114);

  /// Warm red used for the last minute of a countdown ring.
  static const Color warningRed = Color(0xFFE53935);

  /// Warm orange used for the last minute of a countdown ring.
  static const Color warningOrange = Color(0xFFFB8C00);

  /// Smallest tap target on any interactive widget, in logical pixels.
  static const double minTapTarget = 48;

  /// Standard spacing between elements, in logical pixels.
  static const double spacing = 16;

  /// Light theme for the whole app.
  static ThemeData get light => _build(Brightness.light, lightBackground);

  /// Dark theme for the whole app.
  static ThemeData get dark => _build(Brightness.dark, darkBackground);

  static ThemeData _build(Brightness brightness, Color background) {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: seed,
        brightness: brightness,
      ),
      scaffoldBackgroundColor: background,
    );
  }
}
