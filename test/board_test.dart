import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:wireless_note/data/models.dart';
import 'package:wireless_note/features/board/geometry.dart';
import 'package:wireless_note/features/board/rope.dart';
import 'package:wireless_note/features/sheet/sheet_text.dart';

const _s = Sticker(id: 'a', x: 100, y: 100, w: 240, h: 135);

void main() {
  test('anchors: two on top, one on bottom', () {
    expect(anchorPoint(_s, ThreadAnchor.top1), const Offset(172, 100));
    expect(anchorPoint(_s, ThreadAnchor.top2), const Offset(268, 100));
    expect(anchorPoint(_s, ThreadAnchor.bottom), const Offset(220, 235));
  });

  test('nearestAnchor snaps only within the radius', () {
    expect(nearestAnchor(_s, const Offset(175, 105), 24), ThreadAnchor.top1);
    expect(nearestAnchor(_s, const Offset(220, 170), 24), isNull);
  });

  test('borderUV projects inside and outside points onto the border', () {
    // Outside, above the card.
    final out = borderUV(_s, const Offset(220, 40));
    expect(out.$2, 0);
    expect(out.$1, closeTo(0.5, 1e-9));
    // Inside, near the left edge.
    final inside = borderUV(_s, const Offset(110, 170));
    expect(inside.$1, 0);
  });

  test('free thread end stays on the border as the card moves', () {
    const end = ThreadEnd(stickerId: 'a', u: 0.25, v: 0);
    expect(endPoint(_s, end), const Offset(160, 100));
    final moved = _s.copyWith(x: 200, y: 50);
    expect(endPoint(moved, end), const Offset(260, 50));
  });

  test('stickerAt returns the top-most card', () {
    const below = Sticker(id: 'b', x: 100, y: 100, w: 240, h: 135);
    expect(stickerAt([below, _s], const Offset(150, 150))?.id, 'a');
    expect(stickerAt([_s, below], const Offset(150, 150))?.id, 'b');
    expect(stickerAt([_s], const Offset(0, 0)), isNull);
  });

  test('distanceToPolyline measures to the nearest segment', () {
    final d = distanceToPolyline(
      const Offset(5, 5),
      const [Offset(0, 0), Offset(10, 0)],
    );
    expect(d, 5);
  });

  test('rope settles and goes to sleep, ends stay pinned', () {
    final rope = Rope(const Offset(0, 0), const Offset(200, 0));
    for (var i = 0; i < 4000 && rope.awake; i++) {
      rope.step();
    }
    expect(rope.awake, isFalse);
    final pts = rope.points;
    expect(pts.first, const Offset(0, 0));
    expect(pts.last, const Offset(200, 0));
    // It sags below the straight line between the ends.
    expect(pts[pts.length ~/ 2].dy, greaterThan(5));
  });

  test('moving a rope end wakes it up', () {
    final rope = Rope(const Offset(0, 0), const Offset(200, 0));
    for (var i = 0; i < 4000 && rope.awake; i++) {
      rope.step();
    }
    rope.setEnds(const Offset(0, 0), const Offset(260, 40));
    expect(rope.awake, isTrue);
  });

  test('sheetPlainText flattens the beginning of a delta', () {
    final text = sheetPlainText(const [
      {'insert': 'Hello\n'},
      {'insert': 'world', 'attributes': {'bold': true}},
      {'insert': '\n'},
    ]);
    expect(text, 'Hello world');
  });
}
