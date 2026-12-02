import 'dart:ui';

/// A light Verlet rope pinned at both ends. It "sleeps" once settled, so a
/// static board costs nothing; moving an end wakes it up.
class Rope {
  Rope(Offset a, Offset b)
      : _a = a,
        _b = b {
    _updateRest();
    for (var i = 0; i < nodes; i++) {
      final t = i / (nodes - 1);
      xs[i] = a.dx + (b.dx - a.dx) * t;
      ys[i] = a.dy + (b.dy - a.dy) * t;
      pxs[i] = xs[i];
      pys[i] = ys[i];
    }
  }

  static const int nodes = 14;

  final List<double> xs = List<double>.filled(nodes, 0);
  final List<double> ys = List<double>.filled(nodes, 0);
  final List<double> pxs = List<double>.filled(nodes, 0);
  final List<double> pys = List<double>.filled(nodes, 0);

  Offset _a;
  Offset _b;
  double _rest = 0;
  int _calm = 0;
  bool awake = true;

  void setEnds(Offset a, Offset b) {
    if (a == _a && b == _b) return;
    _a = a;
    _b = b;
    _updateRest();
    awake = true;
    _calm = 0;
  }

  /// A little slack so the rope hangs instead of being a taut line.
  void _updateRest() {
    final d = (_b - _a).distance;
    _rest = (d * 1.12 + 24) / (nodes - 1);
  }

  List<Offset> get points =>
      [for (var i = 0; i < nodes; i++) Offset(xs[i], ys[i])];

  void step() {
    if (!awake) return;
    const gravity = 0.9;
    const damping = 0.985;
    const last = nodes - 1;

    xs[0] = _a.dx;
    ys[0] = _a.dy;
    xs[last] = _b.dx;
    ys[last] = _b.dy;

    for (var i = 1; i < last; i++) {
      final vx = (xs[i] - pxs[i]) * damping;
      final vy = (ys[i] - pys[i]) * damping;
      pxs[i] = xs[i];
      pys[i] = ys[i];
      xs[i] += vx;
      ys[i] += vy + gravity;
    }

    for (var iter = 0; iter < 8; iter++) {
      for (var i = 0; i < last; i++) {
        final dx = xs[i + 1] - xs[i];
        final dy = ys[i + 1] - ys[i];
        final dist = Offset(dx, dy).distance;
        if (dist == 0) continue;
        final diff = (dist - _rest) / dist;
        final firstPinned = i == 0;
        final lastPinned = i + 1 == last;
        if (firstPinned && lastPinned) continue;
        final wA = firstPinned ? 0.0 : (lastPinned ? 1.0 : 0.5);
        final wB = lastPinned ? 0.0 : (firstPinned ? 1.0 : 0.5);
        xs[i] += dx * diff * wA;
        ys[i] += dy * diff * wA;
        xs[i + 1] -= dx * diff * wB;
        ys[i + 1] -= dy * diff * wB;
      }
      xs[0] = _a.dx;
      ys[0] = _a.dy;
      xs[last] = _b.dx;
      ys[last] = _b.dy;
    }

    var maxV = 0.0;
    for (var i = 1; i < last; i++) {
      final v = (xs[i] - pxs[i]).abs() + (ys[i] - pys[i]).abs();
      if (v > maxV) maxV = v;
    }
    if (maxV < 0.05) {
      if (++_calm > 20) awake = false;
    } else {
      _calm = 0;
    }
  }
}
