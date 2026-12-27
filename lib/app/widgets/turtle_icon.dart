import 'package:material_ui/material_ui.dart';

/// Simple original vector turtle icon used for the slow-speech replay button.
class TurtleIcon extends StatelessWidget {
  const TurtleIcon({
    super.key,
    this.size = 32,
    this.color = Colors.white,
  });

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _TurtlePainter(color: color),
      ),
    );
  }
}

class _TurtlePainter extends CustomPainter {
  const _TurtlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Shell dome
    final shellPath = Path()
      ..moveTo(w * 0.14, h * 0.64)
      ..quadraticBezierTo(w * 0.46, h * 0.16, w * 0.74, h * 0.64)
      ..close();
    canvas.drawPath(shellPath, paint);

    // Shell rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, h * 0.60, w * 0.64, h * 0.10),
        Radius.circular(h * 0.05),
      ),
      paint,
    );

    // Head
    canvas.drawCircle(Offset(w * 0.84, h * 0.54), w * 0.12, paint);

    // Feet
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.22, h * 0.68, w * 0.13, h * 0.16),
        Radius.circular(w * 0.06),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.56, h * 0.68, w * 0.13, h * 0.16),
        Radius.circular(w * 0.06),
      ),
      paint,
    );

    // Tail
    final tailPath = Path()
      ..moveTo(w * 0.14, h * 0.64)
      ..lineTo(w * 0.04, h * 0.60)
      ..lineTo(w * 0.12, h * 0.69)
      ..close();
    canvas.drawPath(tailPath, paint);
  }

  @override
  bool shouldRepaint(covariant _TurtlePainter oldDelegate) =>
      oldDelegate.color != color;
}
