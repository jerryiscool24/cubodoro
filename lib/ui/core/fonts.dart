import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the licences of the bundled fonts to the app's licence page.
///
/// Space Grotesk and Inter ship in `assets/fonts/`, from the google/fonts
/// repository, under the SIL Open Font License, which asks that the licence
/// travel with the fonts. Call once at startup.
void registerFontLicences() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, licence) in _licences) {
      yield LicenseEntryWithLineBreaks([
        family,
      ], await rootBundle.loadString(licence));
    }
  });
}

const _licences = [
  ('Space Grotesk', 'assets/fonts/space_grotesk/OFL.txt'),
  ('Inter', 'assets/fonts/inter/OFL.txt'),
];
