import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'state/settings_controller.dart';
import 'utils/dates.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Intl.defaultLocale = Dates.locale;
  await Dates.initialize();

  runApp(TakvimApp(settings: await SettingsController.load()));
}
