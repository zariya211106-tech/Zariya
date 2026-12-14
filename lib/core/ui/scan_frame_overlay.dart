import 'package:flutter/widgets.dart';

import 'shapes.dart';

/// Scanner overlay: dimmed surround, rounded frame with glowing corners and a moving scan line.
class ScanFrameOverlay extends StatefulWidget {
  const ScanFrameOverlay({super.key});

  @override
  State<ScanFrameOverlay> createState() => _ScanFrameOverlayState();
}

class _ScanFrameOverlayState extends State<ScanFrameOverlay> with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _FramePainter(
        CurvedAnimation(parent: _sweep, curve: Curves.easeInOut),
        MediaQuery.paddingOf(context),
      ),
    ),
  );
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.progress, this.safeArea) : super(repaint: progress);

  final Animation<double> progress;
  final EdgeInsets safeArea;

  static const _radius = 28.0;
  static const _arm = 44.0;

  @override
  void paint(Canvas canvas, Size size) {
    final area = safeArea.deflateRect(Offset.zero & size);
    final frame = Rect.fromLTRB(
      area.left + area.width * 0.07,
      area.top + area.height * 0.16,
      area.left + area.width * 0.93,
      area.top + area.height * 0.80,
    );
    final rounded = RRect.fromRectAndRadius(frame, const Radius.circular(_radius));

    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(rounded),
      Paint()..color = const Color(0xA607041A),
    );
    canvas.drawRRect(
      rounded,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0x66FFFFFF),
    );

    final cornerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = ZariyaColors.cyan;
    void corner(Offset at, double sx, double sy) {
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy + sy * (_radius + _arm))
          ..lineTo(at.dx, at.dy + sy * _radius)
          ..quadraticBezierTo(at.dx, at.dy, at.dx + sx * _radius, at.dy)
          ..lineTo(at.dx + sx * (_radius + _arm), at.dy),
        cornerPaint,
      );
    }

    corner(frame.topLeft, 1, 1);
    corner(frame.topRight, -1, 1);
    corner(frame.bottomLeft, 1, -1);
    corner(frame.bottomRight, -1, -1);

    final y = frame.top + _radius + (frame.height - 2 * _radius) * progress.value;
    final line = Rect.fromLTWH(frame.left, y, frame.width, 3);
    canvas.drawRect(
      line,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x0022D3EE), ZariyaColors.cyan, Color(0x0022D3EE)],
        ).createShader(line),
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.safeArea != safeArea || old.progress != progress;
}
