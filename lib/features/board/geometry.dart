import 'dart:math' as math;
import 'dart:ui';

import '../../data/models.dart';

/// Fixed connection points: two on the top edge, one on the bottom edge.
Offset anchorPoint(Sticker s, ThreadAnchor a) => switch (a) {
      ThreadAnchor.top1 => Offset(s.x + s.w * 0.3, s.y),
      ThreadAnchor.top2 => Offset(s.x + s.w * 0.7, s.y),
      ThreadAnchor.bottom => Offset(s.x + s.w * 0.5, s.y + s.h),
    };

/// World position of one end of a thread.
Offset endPoint(Sticker s, ThreadEnd e) => e.anchor != null
    ? anchorPoint(s, e.anchor!)
    : Offset(s.x + e.u * s.w, s.y + e.v * s.h);

/// Projects the world point [p] onto the border of [s]; returns relative (u, v).
(double, double) borderUV(Sticker s, Offset p) {
  var qx = p.dx.clamp(s.x, s.x + s.w).toDouble();
  var qy = p.dy.clamp(s.y, s.y + s.h).toDouble();
  final inside = p.dx > s.x && p.dx < s.x + s.w && p.dy > s.y && p.dy < s.y + s.h;
  if (inside) {
    // Push to the nearest edge.
    final dl = qx - s.x;
    final dr = s.x + s.w - qx;
    final dt = qy - s.y;
    final db = s.y + s.h - qy;
    final m = math.min(math.min(dl, dr), math.min(dt, db));
    if (m == dl) {
      qx = s.x;
    } else if (m == dr) {
      qx = s.x + s.w;
    } else if (m == dt) {
      qy = s.y;
    } else {
      qy = s.y + s.h;
    }
  }
  return ((qx - s.x) / s.w, (qy - s.y) / s.h);
}

/// The anchor of [s] closest to [p], if within [radius]; otherwise null.
ThreadAnchor? nearestAnchor(Sticker s, Offset p, double radius) {
  ThreadAnchor? best;
  var bestD = radius;
  for (final a in ThreadAnchor.values) {
    final d = (anchorPoint(s, a) - p).distance;
    if (d <= bestD) {
      bestD = d;
      best = a;
    }
  }
  return best;
}

Rect stickerRect(Sticker s) => Rect.fromLTWH(s.x, s.y, s.w, s.h);

/// Top-most sticker (last in the list) containing the world point [p].
Sticker? stickerAt(List<Sticker> stickers, Offset p) {
  for (var i = stickers.length - 1; i >= 0; i--) {
    if (stickerRect(stickers[i]).contains(p)) return stickers[i];
  }
  return null;
}

/// Distance from [p] to the polyline [pts].
double distanceToPolyline(Offset p, List<Offset> pts) {
  if (pts.isEmpty) return double.infinity;
  if (pts.length == 1) return (p - pts.first).distance;
  var best = double.infinity;
  for (var i = 0; i < pts.length - 1; i++) {
    best = math.min(best, _distToSegment(p, pts[i], pts[i + 1]));
  }
  return best;
}

double _distToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (len2 == 0) return (p - a).distance;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / len2)
      .clamp(0.0, 1.0);
  final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (p - proj).distance;
}

/// Hit area (the "Download" button) of a file card, in world coordinates.
Rect fileButtonRect(Sticker s) =>
    Rect.fromLTWH(s.x + s.w * 0.075, s.y + s.h * 0.74, s.w * 0.85, s.h * 0.19);
