import 'package:flutter/widgets.dart';

import '../../core/ui/shapes.dart';
import '../../l10n/app_localizations.dart';

/// "ZARIYA" + tagline fading in. ZariyaApp shows the main screen after [ZariyaApp.splashDuration].
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, required this.strings});

  final AppStrings strings;

  @override
  Widget build(BuildContext context) => ZariyaBackground(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: const OvershootCurve(),
            builder: (_, t, child) => Opacity(
              opacity: t.clamp(0, 1),
              child: Transform.scale(scale: 0.4 + 0.6 * t, child: child),
            ),
            child: const ExcludeSemantics(child: Center(child: _Logo())),
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOutSine,
            builder: (_, t, child) => Opacity(opacity: t, child: child),
            child: Column(
              children: [
                Text(
                  strings.appName,
                  style: const TextStyle(
                    fontSize: 44,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 12.3,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  strings.splashTagline,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: ZariyaColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => ShapeBox(
    style: ShapeStyle.halo,
    width: 190,
    height: 190,
    child: Center(
      child: ShapeBox(
        style: ShapeStyle.orb,
        width: 112,
        height: 112,
        child: const Center(
          child: Text(
            'Z',
            textScaler: TextScaler.noScaling,
            style: TextStyle(fontSize: 56, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    ),
  );
}
