import 'package:material_ui/material_ui.dart';

import 'shapes.dart';

/// The top bar: bold title on the left, decorative icon on the right.
class TopBar extends StatelessWidget {
  const TopBar(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 28, 20, 8),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.52,
              ),
            ),
          ),
        ),
        const ShapeBox(
          style: ShapeStyle.iconCircle,
          width: 44,
          height: 44,
          child: Icon(Icons.home, size: 24, color: Colors.white),
        ),
      ],
    ),
  );
}

/// The round icon at the bottom (rupee / lock). Decorative.
class BottomIcon extends StatelessWidget {
  const BottomIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 28),
    child: ShapeBox(
      style: ShapeStyle.orb,
      width: 84,
      height: 84,
      child: Icon(icon, size: 40, color: Colors.white),
    ),
  );
}

/// Title + message card in the middle of the screen. Used by Voice Payment and Processing.
class MessageLayout extends StatelessWidget {
  const MessageLayout({
    super.key,
    required this.title,
    required this.message,
    this.busy = false,
    this.bottomIcon,
  });

  final String title;
  final String message;
  final bool busy;
  final IconData? bottomIcon;

  @override
  Widget build(BuildContext context) => ZariyaBackground(
    child: Stack(
      children: [
        Align(alignment: Alignment.topCenter, child: TopBar(title)),
        if (bottomIcon != null)
          Align(alignment: Alignment.bottomCenter, child: BottomIcon(bottomIcon!)),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ShapeBox(
                  style: ShapeStyle.halo,
                  width: 180,
                  height: 180,
                  child: busy
                      ? const Center(
                          child: SizedBox.square(
                            dimension: 111, // 120 across including the 9 px stroke
                            child: CircularProgressIndicator(
                              strokeWidth: 9,
                              strokeCap: StrokeCap.round,
                              color: ZariyaColors.cyan,
                              backgroundColor: Color(0x22FFFFFF),
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 20),
                ShapeBox(
                  style: ShapeStyle.glass,
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, height: 1.36),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// The card shown after a payment: green for success, red for failure.
class ResultLayout extends StatelessWidget {
  const ResultLayout({
    super.key,
    required this.title,
    required this.statusCircle,
    required this.heading,
    required this.subtitle,
    this.details,
    required this.buttonLabel,
    required this.onButton,
  });

  final String title;
  final Widget statusCircle;
  final String heading;
  final String subtitle;
  final Widget? details;
  final String buttonLabel;
  final VoidCallback onButton;

  @override
  Widget build(BuildContext context) => ZariyaBackground(
    child: Stack(
      children: [
        Align(alignment: Alignment.topCenter, child: TopBar(title)),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: ShapeBox(
              style: ShapeStyle.resultCard,
              width: double.infinity,
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  statusCircle,
                  const SizedBox(height: 24),
                  Text(
                    heading,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: Color(0xFFCCCCCC)),
                  ),
                  if (details != null) ...[const SizedBox(height: 40), details!],
                  const SizedBox(height: 32),
                  Semantics(
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onButton,
                      child: ShapeBox(
                        style: ShapeStyle.blueButton,
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          buttonLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The 104 px circle with a tick or a cross.
class StatusCircle extends StatelessWidget {
  const StatusCircle({super.key, required this.style, required this.icon});

  final ShapeStyle style;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ShapeBox(
    style: style,
    width: 104,
    height: 104,
    child: Icon(icon, size: 56, color: Colors.white),
  );
}
