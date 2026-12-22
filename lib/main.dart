import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'core/di/app_container.dart';
import 'core/voice/prompts.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await initializeDateFormatting();

  final phoneLocales = PlatformDispatcher.instance.locales;
  final language = basicLocaleListResolution(phoneLocales, AppStrings.supportedLocales);
  final prompts = Prompts(
    lookupAppStrings(language),
    dateLocale: Intl.verifiedLocale(
      phoneLocales.isEmpty ? null : phoneLocales.first.toLanguageTag(),
      DateFormat.localeExists,
      onFailure: (_) => 'en',
    )!,
  );
  final services = AppContainer(prompts: prompts);
  // Quick (a saved setting): the home screen says how to choose a contact if there is none.
  await services.sos.load();
  runApp(ZariyaApp(services: services));
}
