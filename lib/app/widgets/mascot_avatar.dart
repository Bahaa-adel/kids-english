import 'package:material_ui/material_ui.dart';

import '../constants.dart';

/// Original friendly bird-buddy mascot drawn purely with Flutter canvas primitives.
class MascotAvatar extends StatelessWidget {
  const MascotAvatar({
    super.key,
    this.size = 112,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MascotPainter(),
      ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    // Soft sunny halo
    final haloPaint = Paint()..color = const Color(0xFFFFE599);
    canvas.drawCircle(center, w * 0.48, haloPaint);

    // Rounded body
    final bodyPaint = Paint()..color = AppConstants.primaryTeal;
    final bodyRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.55),
      width: w * 0.66,
      height: h * 0.66,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bodyRect, Radius.circular(w * 0.32)),
      bodyPaint,
    );

    // Little wings
    final wingPaint = Paint()..color = const Color(0xFF157A6B);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.19, h * 0.58),
        width: w * 0.16,
        height: h * 0.28,
      ),
      wingPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.81, h * 0.58),
        width: w * 0.16,
        height: h * 0.28,
      ),
      wingPaint,
    );

    // Cream belly patch
    final bellyPaint = Paint()..color = const Color(0xFFFFFBF2);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.68),
        width: w * 0.40,
        height: h * 0.30,
      ),
      bellyPaint,
    );

    // Tuft on head
    final tuftPath = Path()
      ..moveTo(w * 0.44, h * 0.24)
      ..quadraticBezierTo(w * 0.50, h * 0.10, w * 0.56, h * 0.24)
      ..close();
    canvas.drawPath(tuftPath, Paint()..color = AppConstants.accentAmber);

    // Eyes
    final eyeWhite = Paint()..color = Colors.white;
    final pupil = Paint()..color = AppConstants.textDark;
    final leftEye = Offset(w * 0.39, h * 0.44);
    final rightEye = Offset(w * 0.61, h * 0.44);
    canvas.drawCircle(leftEye, w * 0.10, eyeWhite);
    canvas.drawCircle(rightEye, w * 0.10, eyeWhite);
    canvas.drawCircle(leftEye.translate(w * 0.015, 0), w * 0.05, pupil);
    canvas.drawCircle(rightEye.translate(-w * 0.015, 0), w * 0.05, pupil);
    canvas.drawCircle(leftEye.translate(-w * 0.01, -w * 0.02), w * 0.02, eyeWhite);
    canvas.drawCircle(rightEye.translate(-w * 0.03, -w * 0.02), w * 0.02, eyeWhite);

    // Friendly beak
    final beakPath = Path()
      ..moveTo(w * 0.44, h * 0.51)
      ..lineTo(w * 0.56, h * 0.51)
      ..lineTo(w * 0.50, h * 0.60)
      ..close();
    canvas.drawPath(beakPath, Paint()..color = AppConstants.accentAmber);

    // Rosy cheeks
    final cheekPaint = Paint()
      ..color = AppConstants.accentCoral.withValues(alpha: 0.45);
    canvas.drawCircle(Offset(w * 0.31, h * 0.53), w * 0.045, cheekPaint);
    canvas.drawCircle(Offset(w * 0.69, h * 0.53), w * 0.045, cheekPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
