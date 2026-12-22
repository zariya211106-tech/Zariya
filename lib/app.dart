import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/di/app_container.dart';
import 'core/ui/shapes.dart';
import 'feature/splash/splash_screen.dart';
import 'l10n/app_localizations.dart';
import 'shell/main_shell.dart';

class ZariyaApp extends StatefulWidget {
  const ZariyaApp({super.key, required this.services});

  /// Short, so the fingerprint prompt (asked for as soon as HOME shows) appears quickly.
  static const splashDuration = Duration(milliseconds: 900);

  final AppContainer services;

  @override
  State<ZariyaApp> createState() => _ZariyaAppState();
}

class _ZariyaAppState extends State<ZariyaApp> {
  bool _showSplash = true;
  late final Timer _splashTimer;

  @override
  void initState() {
    super.initState();
    _splashTimer = Timer(ZariyaApp.splashDuration, () => setState(() => _showSplash = false));
  }

  @override
  void dispose() {
    _splashTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ZARIYA New',
    debugShowCheckedModeBanner: false,
    localizationsDelegates: AppStrings.localizationsDelegates,
    supportedLocales: AppStrings.supportedLocales,
    theme: ThemeData(brightness: Brightness.dark, colorSchemeSeed: ZariyaColors.buttonPrimary),
    home: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Material(
        color: ZariyaColors.bgBottom,
        child: DefaultTextStyle(
          // Android's text boxes are this tall; using it everywhere keeps the layout identical.
          style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.327),
          child: _showSplash
              ? SplashScreen(strings: widget.services.prompts.strings)
              : MainShell(services: widget.services),
        ),
      ),
    ),
  );
}
