import 'package:cubodoro/ui/core/fonts.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/helpers.dart';

/// The width [text] takes in [style].
double widthOf(String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(fontSize: 40)),
    textDirection: TextDirection.ltr,
  )..layout();
  addTearDown(painter.dispose);
  return painter.width;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFonts);

  const sample = 'Cubodoro 25:00';
  const fallback = TextStyle(fontFamily: 'FlutterTest');

  for (final family in [AppTheme.headingFont, AppTheme.bodyFont]) {
    group('$family is bundled with the app', () {
      test('and renders, not a fallback font', () {
        expect(
          widthOf(sample, TextStyle(fontFamily: family)),
          isNot(widthOf(sample, fallback)),
        );
      });

      test('in more than one weight', () {
        expect(
          widthOf(
            sample,
            TextStyle(fontFamily: family, fontWeight: FontWeight.w700),
          ),
          isNot(
            widthOf(
              sample,
              TextStyle(fontFamily: family, fontWeight: FontWeight.w400),
            ),
          ),
        );
      });
    });
  }

  test("registers both fonts' licences for the licence page", () async {
    registerFontLicences();

    final licences = await LicenseRegistry.licenses.toList();
    for (final family in [AppTheme.headingFont, AppTheme.bodyFont]) {
      final entry = licences.singleWhere(
        (licence) => licence.packages.contains(family),
      );
      final text = entry.paragraphs.map((p) => p.text).join('\n');
      expect(text, contains('SIL Open Font License, Version 1.1'));
    }
  });
}
