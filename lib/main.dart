import 'package:cubodoro/config/dependencies.dart';
import 'package:cubodoro/ui/core/cubodoro_app.dart';
import 'package:cubodoro/ui/core/fonts.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicences();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(CubodoroApp(providers: buildProviders()));
}
