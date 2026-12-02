import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum GlassBackground {
  contours('Contours'),
  aurora('Aurora'),
  solid('Solid');

  const GlassBackground(this.label);
  final String label;
}

/// Original procedural artwork: no downloaded imagery or map coordinates.
class MeshGlassBackdrop extends StatelessWidget {
  const MeshGlassBackdrop({
    super.key,
    required this.background,
    required this.child,
  });
  final GlassBackground background;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xff09191d),
      gradient: background == GlassBackground.solid
          ? null
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff09191d), Color(0xff19413e), Color(0xff262a30)],
            ),
    ),
    child: CustomPaint(
      painter: background == GlassBackground.contours ? _Contours() : null,
      child: child,
    ),
  );
}

class _Contours extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xff7de0ce).withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var line = -8; line < 26; line++) {
      final path = Path();
      for (var step = 0; step <= 80; step++) {
        final x = size.width * step / 80;
        final y =
            line * 46 +
            math.sin(step / 11 + line * 0.18) * 58 +
            math.cos(step / 19 + line * 0.12) * 32;
        if (step == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_Contours oldDelegate) => false;
}
