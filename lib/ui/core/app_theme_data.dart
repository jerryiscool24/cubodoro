import 'package:cubodoro/ui/core/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The theme of the whole app, from the values in [AppTheme]: its
/// colours, fonts, shapes and tap targets.
ThemeData buildAppTheme() {
  final base = ThemeData(
    colorScheme: _colorScheme(),
    fontFamily: AppTheme.bodyFont,
  );
  return base.copyWith(
    scaffoldBackgroundColor: AppTheme.ground,
    canvasColor: AppTheme.ground,
    dividerColor: AppTheme.hairline,
    textTheme: _withHeadings(base.textTheme),
    dividerTheme: const DividerThemeData(color: AppTheme.hairline),
    cardTheme: _cards,
    bottomSheetTheme: _bottomSheets,
    filledButtonTheme: _filledButtons,
    textButtonTheme: _textButtons,
    outlinedButtonTheme: _outlinedButtons,
    iconButtonTheme: _iconButtons,
    segmentedButtonTheme: _segmentedButtons(),
  );
}

ColorScheme _colorScheme() =>
    ColorScheme.fromSeed(
      seedColor: AppTheme.accent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppTheme.accent,
      onPrimary: AppTheme.onAccent,
      error: AppTheme.danger,
      onError: AppTheme.onAccent,
      surface: AppTheme.sheet,
      onSurface: AppTheme.ink,
      onSurfaceVariant: AppTheme.textQuiet,
      surfaceContainerLowest: AppTheme.ground,
      surfaceContainerLow: AppTheme.sheet,
      surfaceContainer: AppTheme.sheet,
      surfaceContainerHigh: AppTheme.sheet,
      surfaceContainerHighest: AppTheme.sheet,
      outline: AppTheme.textQuiet,
      outlineVariant: AppTheme.hairline,
    );

/// [text] with its display, headline and title styles in the heading font.
TextTheme _withHeadings(TextTheme text) {
  TextStyle? heading(TextStyle? style) =>
      style?.copyWith(fontFamily: AppTheme.headingFont);
  return text.copyWith(
    displayLarge: heading(text.displayLarge),
    displayMedium: heading(text.displayMedium),
    displaySmall: heading(text.displaySmall),
    headlineLarge: heading(text.headlineLarge),
    headlineMedium: heading(text.headlineMedium),
    headlineSmall: heading(text.headlineSmall),
    titleLarge: heading(text.titleLarge),
    titleMedium: heading(text.titleMedium),
    titleSmall: heading(text.titleSmall),
  );
}

const CardThemeData _cards = CardThemeData(
  color: AppTheme.sheet,
  shape: RoundedRectangleBorder(borderRadius: _cardCorners),
);

const BottomSheetThemeData _bottomSheets = BottomSheetThemeData(
  backgroundColor: AppTheme.sheet,
  modalBackgroundColor: AppTheme.sheet,
  dragHandleColor: AppTheme.hairline,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(AppTheme.cardRadius),
    ),
  ),
);

const FilledButtonThemeData _filledButtons = FilledButtonThemeData(
  style: ButtonStyle(minimumSize: _minimumSize, shape: _buttonShape),
);

const TextButtonThemeData _textButtons = TextButtonThemeData(
  style: ButtonStyle(
    minimumSize: _minimumSize,
    shape: _buttonShape,
    foregroundColor: WidgetStatePropertyAll(AppTheme.ink),
  ),
);

const OutlinedButtonThemeData _outlinedButtons = OutlinedButtonThemeData(
  style: ButtonStyle(
    minimumSize: _minimumSize,
    shape: _buttonShape,
    foregroundColor: WidgetStatePropertyAll(AppTheme.ink),
    side: WidgetStatePropertyAll(BorderSide(color: AppTheme.hairline)),
  ),
);

const IconButtonThemeData _iconButtons = IconButtonThemeData(
  style: ButtonStyle(minimumSize: _minimumSize),
);

SegmentedButtonThemeData _segmentedButtons() => SegmentedButtonThemeData(
  style: ButtonStyle(
    minimumSize: _minimumSize,
    shape: _buttonShape,
    side: const WidgetStatePropertyAll(BorderSide(color: AppTheme.hairline)),
    backgroundColor: _whenSelected(AppTheme.accent, null),
    foregroundColor: _whenSelected(AppTheme.ground, AppTheme.ink),
    iconColor: _whenSelected(AppTheme.ground, AppTheme.ink),
  ),
);

const BorderRadius _cardCorners = BorderRadius.all(
  Radius.circular(AppTheme.cardRadius),
);

const WidgetStatePropertyAll<Size> _minimumSize = WidgetStatePropertyAll(
  Size.square(AppTheme.minTapTarget),
);

const WidgetStatePropertyAll<OutlinedBorder> _buttonShape =
    WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppTheme.buttonRadius)),
      ),
    );

/// [selected] for a selected control, [otherwise] for the rest.
WidgetStateProperty<Color?> _whenSelected(Color selected, Color? otherwise) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? selected : otherwise,
    );
