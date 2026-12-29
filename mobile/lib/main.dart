import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'state/settings_controller.dart';
import 'utils/dates.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Yayın sürümünde çizilemeyen parça gri kutu yerine açıklama gösterir.
  if (kReleaseMode) {
    ErrorWidget.builder = (_) => const Material(
      type: MaterialType.transparency,
      child: EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Bu bölüm gösterilemedi',
        message: 'Geri dönüp yeniden açmayı dene.',
      ),
    );
  }

  Intl.defaultLocale = Dates.locale;
  await Dates.initialize();

  runApp(TakvimApp(settings: await SettingsController.load()));
}
