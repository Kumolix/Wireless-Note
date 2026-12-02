import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/settings.dart';
import '../../data/models.dart';
import 'geometry.dart';
import 'rope.dart';

/// World-space polyline of a thread for the current [style].
/// Returns an empty list if an endpoint's card no longer exists.
List<Offset> threadPoints(
  Thread t,
  Map<String, Sticker> byId,
  Map<String, Rope> ropes,
  ThreadStyle style,
) {
  final a = byId[t.from.stickerId];
  final b = byId[t.to.stickerId];
  if (a == null || b == null) return const [];
  final pa = endPoint(a, t.from);
  final pb = endPoint(b, t.to);
  switch (style) {
    case ThreadStyle.straight:
      return [pa, pb];
    case ThreadStyle.curved:
      return cableCurve(pa, pb);
    case ThreadStyle.rope:
      return ropes[t.id]?.points ?? [pa, pb];
  }
}

/// A smooth cable hanging between two points (cubic Bézier sampled).
List<Offset> cableCurve(Offset a, Offset b, {int samples = 24}) {
  final k = 60 + (b - a).distance * 0.15;
  final c1 = Offset(a.dx, a.dy + k);
  final c2 = Offset(b.dx, b.dy + k);
  return [
    for (var i = 0; i <= samples; i++)
      () {
        final t = i / samples;
        final u = 1 - t;
        return a * (u * u * u) +
            c1 * (3 * u * u * t) +
            c2 * (3 * u * t * t) +
            b * (t * t * t);
      }(),
  ];
}

class ThreadPainter extends CustomPainter {
  ThreadPainter({
    required this.cam,
    required this.frame,
    required this.preview,
    required this.byId,
    required this.threads,
    required this.ropes,
    required this.style,
    required this.arrows,
    required this.selectedThread,
    required this.defaultColor,
    required this.selectionColor,
  }) : super(repaint: Listenable.merge([cam, frame, preview]));

  final ValueNotifier<Camera> cam;
  final ValueNotifier<int> frame;
  final ValueNotifier<(Offset, Offset)?> preview;
  final Map<String, Sticker> byId;
  final List<Thread> threads;
  final Map<String, Rope> ropes;
  final ThreadStyle style;
  final bool arrows;
  final String? selectedThread;
  final Color defaultColor;
  final Color selectionColor;

  @override
  void paint(Canvas canvas, Size size) {
    final c = cam.value;
    canvas.save();
    canvas.translate(c.x, c.y);
    canvas.scale(c.zoom);

    for (final t in threads) {
      final pts = threadPoints(t, byId, ropes, style);
      if (pts.length < 2) continue;
      final color = t.color != null ? Color(t.color!) : defaultColor;
      final path = _smoothPath(pts, style != ThreadStyle.straight);

      if (t.id == selectedThread) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 9
            ..color = selectionColor.withValues(alpha: 0.4),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = style == ThreadStyle.rope ? 4 : 3
          ..color = color,
      );
      if (style == ThreadStyle.rope) {
        // Twisted-rope look: a lighter dashed strand over the base.
        canvas.drawPath(
          _dash(path, 4, 5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = Colors.white.withValues(alpha: 0.35),
        );
      }
      if (arrows) _drawArrow(canvas, pts, color);
    }

    final pv = preview.value;
    if (pv != null) {
      final pts = style == ThreadStyle.straight
          ? [pv.$1, pv.$2]
          : cableCurve(pv.$1, pv.$2);
      canvas.drawPath(
        _dash(_smoothPath(pts, style != ThreadStyle.straight), 8, 6),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..color = selectionColor,
      );
    }
    canvas.restore();
  }

  Path _smoothPath(List<Offset> pts, bool smooth) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (!smooth || pts.length < 3) {
      for (var i = 1; i < pts.length; i++) {
        path.lineTo(pts[i].dx, pts[i].dy);
      }
      return path;
    }
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = (pts[i] + pts[i + 1]) / 2;
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    return path;
  }

  Path _dash(Path src, double on, double off) {
    final out = Path();
    for (final m in src.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        out.addPath(m.extractPath(d, math.min(d + on, m.length)), Offset.zero);
        d += on + off;
      }
    }
    return out;
  }

  void _drawArrow(Canvas canvas, List<Offset> pts, Color color) {
    final tip = pts.last;
    Offset? from;
    for (var i = pts.length - 2; i >= 0; i--) {
      if ((tip - pts[i]).distance > 6) {
        from = pts[i];
        break;
      }
    }
    if (from == null) return;
    final dir = (tip - from) / (tip - from).distance;
    final perp = Offset(-dir.dy, dir.dx);
    final base = tip - dir * 14;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo((base + perp * 6).dx, (base + perp * 6).dy)
        ..lineTo((base - perp * 6).dx, (base - perp * 6).dy)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(ThreadPainter old) => true;
}
