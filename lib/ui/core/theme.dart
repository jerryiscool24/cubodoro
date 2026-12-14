import 'package:cubodoro/ui/cube/cube_gesture_rules.dart';
import 'package:cubodoro/ui/cube/cube_motion.dart';
import 'package:material_ui/material_ui.dart';

/// The single home of Cubodoro's colours, type, shapes, sizes and timings:
/// the Phase 2 design language, as one dark theme.
///
/// Widgets read values from here instead of using literal numbers or colours.
abstract final class AppTheme {
  /// The near-black ground behind everything.
  static const Color ground = Color(0xFF0E0F12);

  /// Sheets, cards and cube faces, one step up from the [ground].
  static const Color sheet = Color(0xFF17191D);

  /// Dividers, outlines and the edges of sheets.
  static const Color hairline = Color(0xFF2A2D33);

  /// The tomato accent, used only for the primary action, the current
  /// selection and completed-Pomodoro dots.
  static const Color accent = Color(0xFFFF6A3D);

  /// A completed Pomodoro in today's dots.
  static const Color completedRoundColor = accent;

  /// Text and icons on the [ground] and on [sheet]s.
  static const Color ink = Color(0xFFF2F3F5);

  /// Secondary text and icons: captions, hints, unselected controls.
  static const Color mutedInk = Color(0xFF9EA2AA);

  /// The font family of headings and numbers in the UI, bundled in
  /// `assets/fonts/space_grotesk`.
  static const String headingFont = 'Space Grotesk';

  /// The font family of body text, bundled in `assets/fonts/inter`.
  static const String bodyFont = 'Inter';

  /// The corner radius of a card or sheet.
  static const double cardRadius = 16;

  /// The corner radius of a button.
  static const double buttonRadius = 12;

  /// Perspective entry of the cube's `Matrix4`: how strongly nearer parts of
  /// the cube look bigger.
  static const double cubePerspective = 0.0012;

  /// How dark a cube face gets, as the opacity of a black overlay, as it
  /// turns edge-on during a drag. A face straight on is not darkened.
  static const double cubeEdgeShade = 0.55;

  /// The cube's edge as a fraction of the screen's shorter side, so it fills
  /// a phone and scales up on tablets.
  static const double cubeScreenFraction = 0.8;

  /// Corner radius of a cube face, as a fraction of the cube's edge.
  static const double faceCornerFraction = 0.08;

  /// How far the Clock face's label keeps in from every edge, as a fraction
  /// of the cube's edge: well past the rounded corner.
  static const double faceLabelInsetFraction = 0.1;

  /// Height of the Clock face's label, as a fraction of the cube's edge.
  static const double faceLabelFraction = 0.28;

  /// How far a duration face's segment ring keeps in from every edge, as a
  /// fraction of the cube's edge.
  static const double faceRingInsetFraction = 0.06;

  /// The box a duration face's MM:SS digits fit in, as fractions of the
  /// cube's edge. Narrow enough that its corners clear the ring.
  static const double faceDigitsWidthFraction = 0.52;

  /// See [faceDigitsWidthFraction].
  static const double faceDigitsHeightFraction = 0.2;

  /// Height of a duration face's label under its digits, as a fraction of
  /// the cube's edge.
  static const double faceCaptionFraction = 0.08;

  /// The gap between a duration face's digits and its label, as a fraction
  /// of the cube's edge.
  static const double faceCaptionGapFraction = 0.03;

  /// The weight of all text on a face.
  static const FontWeight faceFontWeight = FontWeight.w600;

  /// The small type of a duration face's label and status, on a cube of
  /// edge [size].
  static TextStyle faceCaptionStyle(ColorScheme scheme, double size) =>
      TextStyle(
        fontFamily: headingFont,
        fontSize: size * faceCaptionFraction,
        fontWeight: faceFontWeight,
        color: scheme.onSurfaceVariant,
      );

  /// Opacity of a seven-segment digit's unlit segments, drawn in the text
  /// colour so the faint "8" behind every digit suits light and dark.
  static const double segmentOffOpacity = 0.08;

  /// Opacity of a ring segment that is not lit, drawn in the face's colour.
  static const double ringTrackOpacity = 0.25;

  /// Colour of lit seven-segment digits in [scheme].
  static Color digitColor(ColorScheme scheme) => scheme.onSurface;

  /// How opaque a paused face's digits are, so they read as held.
  static const double pausedDigitsOpacity = 0.45;

  /// A paused face's lit digit segments.
  static Color pausedDigitColor(ColorScheme scheme) =>
      digitColor(scheme).withValues(alpha: pausedDigitsOpacity);

  /// Colour of unlit seven-segment digit segments in [scheme].
  static Color digitOffColor(ColorScheme scheme) =>
      scheme.onSurface.withValues(alpha: segmentOffOpacity);

  /// Colour of a ring segment in [ringColor] that is not lit.
  static Color ringTrackColor(Color ringColor) =>
      ringColor.withValues(alpha: ringTrackOpacity);

  /// The corner radius of a cube face of edge [size].
  static BorderRadius faceRadius(double size) =>
      BorderRadius.circular(size * faceCornerFraction);

  /// How the cube snaps and squashes. [CubeMotion] is the one place that
  /// motion is tuned; the theme only names it.
  static const CubeMotion cubeMotion = CubeMotion.standard;

  /// About how long the spring snap after a released drag takes to settle.
  static Duration get snapDuration => cubeMotion.snapDuration;

  /// Squash-and-stretch when the cube lands on a face.
  static Duration get squashDuration => cubeMotion.squashDuration;

  /// How far, in logical px, a drag moves before it locks to an axis.
  static const double directionLockDistance =
      CubeGestureRules.directionLockDistance;

  /// The fraction of a quarter-turn past which a released drag flips.
  static const double flipProgress = CubeGestureRules.flipProgress;

  /// The release speed, in logical px per second, that flips however short
  /// the drag.
  static const double flingVelocity = CubeGestureRules.flingVelocity;

  /// How long the ring takes to light up before a timer starts.
  static const Duration armDelay = Duration(milliseconds: 1500);

  /// One gentle pulse of the ring's leading segment during a countdown.
  static const Duration countdownPulse = Duration(milliseconds: 1200);

  /// One digit pulse during the last 60 seconds of a countdown.
  static const Duration lastMinutePulse = Duration(seconds: 1);

  /// How much time left counts as the last minute of a countdown: the ring
  /// turns warm and the digits pulse.
  static const Duration lastMinute = Duration(seconds: 60);

  /// The warm red a ring turns in the last minute, whatever its colour.
  static const Color lastMinuteRingColor = Color(0xFFE53935);

  /// The warm orange the leading segment glows in the last minute.
  static const Color lastMinuteGlowColor = Color(0xFFFF9800);

  /// How many times its usual thickness a ring is in the last minute: a
  /// change of shape, so the last minute shows without colour or motion,
  /// paused and under Reduce Motion too.
  static const double lastMinuteRingWeight = 1.5;

  /// How much bigger the digits grow at the peak of a last-minute pulse:
  /// 0.06 means 106%.
  static const double lastMinuteDigitPulse = 0.06;

  /// A face flipping over to its settings, and flipping back on save.
  static const Duration editFaceFlipDuration = Duration(milliseconds: 350);

  /// A simple eased flip when Reduce Motion is on: as long as a reduced
  /// snap of the cube.
  static const Duration reducedMotionFlipDuration = CubeMotion.reducedSnap;

  /// How a flip eases when Reduce Motion is on: as a reduced snap of the
  /// cube does, with no overshoot.
  static const Curve reducedMotionCurve = CubeMotion.reducedCurve;

  /// How long a face must be pressed to open its editor or app settings.
  static const Duration longPressDuration = Duration(milliseconds: 500);

  /// The daily quote card's entrance: a fade, with a rise of
  /// [quoteCardRise] unless Reduce Motion is on.
  static const Duration quoteCardEntrance = Duration(milliseconds: 600);

  /// How far, in logical px, the daily quote card rises as it fades in.
  static const double quoteCardRise = 24;

  /// How strongly the cube behind the daily quote is blurred, as the
  /// sigma of a Gaussian blur.
  static const double quoteBackdropBlur = 16;

  /// How opaque the frosted-glass quote card is over the blurred cube.
  static const double quoteCardOpacity = 0.6;

  /// The widest the daily quote card grows, in logical px, on a tablet.
  static const double quoteCardMaxWidth = 480;

  /// The smallest tap target, in logical px, on each side: the design
  /// language's floor, which every button theme enforces.
  static const double minTapTarget = 44;

  /// The tap target of a ring colour swatch in the face editor: Android's
  /// 48 x 48, above the [minTapTarget] floor, as Material's own controls
  /// are on Android.
  static const double swatchTarget = 48;

  /// The gap between groups of controls in the face editor.
  static const double editorGap = 8;

  /// The radius of a ring colour swatch in the face editor: well inside
  /// its [swatchTarget].
  static const double swatchRadius = swatchTarget * 0.35;

  /// The tick on the chosen ring colour swatch, light on every palette
  /// colour.
  static const Color swatchTickColor = Colors.white;

  /// How far the settings sheet's content keeps in from its edges.
  static const double sheetPadding = 16;

  /// The theme of the whole app.
  static ThemeData get theme {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: accent,
          onPrimary: ground,
          surface: sheet,
          onSurface: ink,
          onSurfaceVariant: mutedInk,
          surfaceContainerLowest: ground,
          surfaceContainerLow: sheet,
          surfaceContainer: sheet,
          surfaceContainerHigh: sheet,
          surfaceContainerHighest: sheet,
          outline: mutedInk,
          outlineVariant: hairline,
        );
    final base = ThemeData(colorScheme: scheme, fontFamily: bodyFont);
    final text = base.textTheme;
    TextStyle? heading(TextStyle? style) =>
        style?.copyWith(fontFamily: headingFont);
    return base.copyWith(
      scaffoldBackgroundColor: ground,
      canvasColor: ground,
      dividerColor: hairline,
      textTheme: text.copyWith(
        displayLarge: heading(text.displayLarge),
        displayMedium: heading(text.displayMedium),
        displaySmall: heading(text.displaySmall),
        headlineLarge: heading(text.headlineLarge),
        headlineMedium: heading(text.headlineMedium),
        headlineSmall: heading(text.headlineSmall),
        titleLarge: heading(text.titleLarge),
        titleMedium: heading(text.titleMedium),
        titleSmall: heading(text.titleSmall),
      ),
      dividerTheme: const DividerThemeData(color: hairline),
      cardTheme: const CardThemeData(
        color: sheet,
        shape: RoundedRectangleBorder(borderRadius: _cardCorners),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: sheet,
        modalBackgroundColor: sheet,
        dragHandleColor: hairline,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(cardRadius)),
        ),
      ),
      filledButtonTheme: const FilledButtonThemeData(
        style: ButtonStyle(minimumSize: _minimumSize, shape: _buttonShape),
      ),
      textButtonTheme: const TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: _minimumSize,
          shape: _buttonShape,
          foregroundColor: WidgetStatePropertyAll(ink),
        ),
      ),
      outlinedButtonTheme: const OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: _minimumSize,
          shape: _buttonShape,
          foregroundColor: WidgetStatePropertyAll(ink),
          side: WidgetStatePropertyAll(BorderSide(color: hairline)),
        ),
      ),
      iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(minimumSize: _minimumSize),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: _minimumSize,
          shape: _buttonShape,
          side: const WidgetStatePropertyAll(BorderSide(color: hairline)),
          backgroundColor: _whenSelected(accent, null),
          foregroundColor: _whenSelected(ground, ink),
          iconColor: _whenSelected(ground, ink),
        ),
      ),
    );
  }

  static const BorderRadius _cardCorners = BorderRadius.all(
    Radius.circular(cardRadius),
  );

  static const WidgetStatePropertyAll<Size> _minimumSize =
      WidgetStatePropertyAll(Size.square(minTapTarget));

  static const WidgetStatePropertyAll<OutlinedBorder> _buttonShape =
      WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
        ),
      );

  /// [selected] for a selected control, [otherwise] for the rest.
  static WidgetStateProperty<Color?> _whenSelected(
    Color selected,
    Color? otherwise,
  ) => WidgetStateProperty.resolveWith(
    (states) => states.contains(WidgetState.selected) ? selected : otherwise,
  );
}
