import 'package:flutter/widgets.dart';

abstract final class ZariyaColors {
  static const bgTop = Color(0xFF1B0F3F);
  static const bgCenter = Color(0xFF120A2E);
  static const bgBottom = Color(0xFF07041A);
  static const textSecondary = Color(0xFFDCD2F2);
  static const textMuted = Color(0xFFB9A9D9);
  static const buttonPrimary = Color(0xFF6A3DE8);
  static const divider = Color(0x33FFFFFF);
  static const cyan = Color(0xFF22D3EE);
}

/// A gradient-filled, outlined rounded rectangle, or an oval when [radius] is null.
class ShapeStyle {
  const ShapeStyle(this.gradient, {this.radius, this.strokeWidth = 0, this.strokeColor});

  final Gradient gradient;
  final double? radius;
  final double strokeWidth;
  final Color? strokeColor;

  static LinearGradient _diagonal(List<int> colors) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [for (final c in colors) Color(c)],
  );

  static LinearGradient _vertical(int top, int bottom) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(top), Color(bottom)],
  );

  static final card = ShapeStyle(
    _diagonal([0xFF7C3AED, 0xFF4F46E5, 0xFF06B6D4]),
    radius: 26,
    strokeWidth: 1,
    strokeColor: const Color(0x55FFFFFF),
  );
  static final scanTile = ShapeStyle(
    _diagonal([0xFF14B8A6, 0xFF0F766E]),
    radius: 24,
    strokeWidth: 1,
    strokeColor: const Color(0x66FFFFFF),
  );
  static final voiceTile = ShapeStyle(
    _diagonal([0xFF8B5CF6, 0xFFDB2777]),
    radius: 24,
    strokeWidth: 1,
    strokeColor: const Color(0x66FFFFFF),
  );
  static final glass = ShapeStyle(
    _vertical(0x1FFFFFFF, 0x0AFFFFFF),
    radius: 22,
    strokeWidth: 1,
    strokeColor: const Color(0x2EFFFFFF),
  );
  static final resultCard = ShapeStyle(
    _vertical(0x26FFFFFF, 0x0DFFFFFF),
    radius: 28,
    strokeWidth: 1,
    strokeColor: const Color(0x40FFFFFF),
  );
  static const hintChip = ShapeStyle(
    LinearGradient(colors: [Color(0x24FFFFFF), Color(0x14FFFFFF)]),
    radius: 40,
    strokeWidth: 1,
    strokeColor: Color(0x33FFFFFF),
  );
  static final goldChip = ShapeStyle(_diagonal([0xFFFDE68A, 0xFFD97706]), radius: 8);
  static const blueButton = ShapeStyle(
    LinearGradient(colors: [Color(0xFF6366F1), Color(0xFF06B6D4)]),
    radius: 28,
  );
  static final orb = ShapeStyle(
    _diagonal([0xFF8B5CF6, 0xFF06B6D4]),
    strokeWidth: 6,
    strokeColor: const Color(0x2EFFFFFF),
  );
  static final successCircle = ShapeStyle(
    _diagonal([0xFF34D399, 0xFF059669]),
    strokeWidth: 6,
    strokeColor: const Color(0x3334D399),
  );
  static final failedCircle = ShapeStyle(
    _diagonal([0xFFFB7185, 0xFFE11D48]),
    strokeWidth: 6,
    strokeColor: const Color(0x33FB7185),
  );
  static const iconCircle = ShapeStyle(
    LinearGradient(colors: [Color(0x1FFFFFFF), Color(0x1FFFFFFF)]),
    strokeWidth: 1,
    strokeColor: Color(0x33FFFFFF),
  );
  static const halo = ShapeStyle(RadialGradient(colors: [Color(0x808B5CF6), Color(0x008B5CF6)]));
}

/// A box with a [ShapeStyle] background.
class ShapeBox extends StatelessWidget {
  const ShapeBox({
    super.key,
    required this.style,
    this.width,
    this.height,
    this.padding = EdgeInsets.zero,
    this.child,
  });

  final ShapeStyle style;
  final double? width;
  final double? height;
  final EdgeInsets padding;
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _ShapePainter(style),
    child: SizedBox(
      width: width,
      height: height,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// Draws the outline centred on the fill's edge, half of it outside. This is how Android draws
/// shape drawables, and what gives the orbs and status circles their soft ring.
class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.style);

  final ShapeStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(style.strokeWidth / 2);
    final radius = style.radius;
    final path = Path();
    if (radius == null) {
      path.addOval(rect);
    } else {
      path.addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)).scaleRadii());
    }
    canvas.drawPath(path, Paint()..shader = style.gradient.createShader(rect));
    final strokeColor = style.strokeColor;
    if (strokeColor != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = style.strokeWidth
          ..color = strokeColor,
      );
    }
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.style != style;
}

/// The dark purple background with three soft glows, with [child] kept clear of the system bars.
class ZariyaBackground extends StatelessWidget {
  const ZariyaBackground({super.key, required this.child, this.safeArea = true});

  final Widget child;
  final bool safeArea;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(
        child: CustomPaint(painter: _BackgroundPainter(MediaQuery.paddingOf(context))),
      ),
      if (safeArea) SafeArea(child: child) else child,
    ],
  );
}

class _BackgroundPainter extends CustomPainter {
  const _BackgroundPainter(this.safeArea);

  final EdgeInsets safeArea;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [ZariyaColors.bgTop, ZariyaColors.bgCenter, ZariyaColors.bgBottom],
        ).createShader(rect),
    );
    void glow(Offset center, double radius, Color color) {
      final circle = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(circle),
      );
    }

    final area = safeArea.deflateRect(rect);
    glow(area.topRight + const Offset(-180, 180), 180, const Color(0x668B5CF6));
    glow(area.centerLeft + const Offset(170, 0), 170, const Color(0x3322D3EE));
    glow(area.bottomRight + const Offset(-160, -160), 160, const Color(0x40EC4899));
  }

  @override
  bool shouldRepaint(_BackgroundPainter old) => old.safeArea != safeArea;
}

/// Android's OvershootInterpolator (tension 2): shoots past the end, then settles.
class OvershootCurve extends Curve {
  const OvershootCurve();

  @override
  double transformInternal(double t) {
    final u = t - 1;
    return u * u * (3 * u + 2) + 1;
  }
}
