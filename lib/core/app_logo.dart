import 'package:flutter/material.dart';

/// App mark: two cards joined by a rope. Drawn in code so it follows the theme
/// and can be replaced by a real asset later without touching the screens.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 30});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _LogoPainter(card: scheme.onSurface, accent: scheme.primary),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.card, required this.accent});

  final Color card;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final cardPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.08
      ..color = card;
    final r = Radius.circular(s * 0.14);

    final a = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.04, s * 0.06, s * 0.46, s * 0.36),
      r,
    );
    final b = RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.50, s * 0.58, s * 0.46, s * 0.36),
      r,
    );
    canvas.drawRRect(a, cardPaint);
    canvas.drawRRect(b, cardPaint);

    final from = Offset(s * 0.27, s * 0.42);
    final to = Offset(s * 0.73, s * 0.58);
    final rope = Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(from.dx, s * 0.78, to.dx, s * 0.22, to.dx, to.dy);
    canvas.drawPath(
      rope,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = s * 0.08
        ..color = accent,
    );
    final dot = Paint()..color = accent;
    canvas.drawCircle(from, s * 0.07, dot);
    canvas.drawCircle(to, s * 0.07, dot);
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.card != card || old.accent != accent;
}
