import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/face_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Shared by the face widget's tests.

/// The edge of the face under test, in logical px.
const faceSize = 200.0;

/// The ring colour of the duration faces under test.
const faceRed = Color(0xFFEF5350);

/// Pumps [face] alone, [faceSize] square, in [theme] (light by default).
Future<void> pumpFace(
  WidgetTester tester,
  FaceWidget face, {
  ThemeData? theme,
}) => tester.pumpWidget(
  MaterialApp(
    theme: theme ?? AppTheme.light,
    home: Center(
      child: SizedBox.square(dimension: faceSize, child: face),
    ),
  ),
);

/// An idle duration face labelled [label] showing [time].
FaceWidget durationFace(String label, Duration time) =>
    FaceWidget(label: label, size: faceSize, ringColor: faceRed, time: time);

/// Finds the [CustomPaint] whose painter is a [T].
Finder findPainter<T extends CustomPainter>() => find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is T,
);

/// The one [T] painting on screen.
T painterOf<T extends CustomPainter>(WidgetTester tester) =>
    tester.widget<CustomPaint>(findPainter<T>()).painter! as T;
