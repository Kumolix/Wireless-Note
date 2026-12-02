import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import 'editor.dart';
import 'geometry.dart';
import 'rope.dart';
import 'sticker_card.dart';
import 'thread_painter.dart';

sealed class _Hit {
  const _Hit();
}

class _HitNone extends _Hit {
  const _HitNone();
}

class _HitSticker extends _Hit {
  const _HitSticker(this.id);
  final String id;
}

class _HitFileButton extends _Hit {
  const _HitFileButton(this.id);
  final String id;
}

class _HitAnchor extends _Hit {
  const _HitAnchor(this.id, this.anchor);
  final String id;
  final ThreadAnchor anchor;
}

class _HitResize extends _Hit {
  const _HitResize(this.id);
  final String id;
}

class _HitThread extends _Hit {
  const _HitThread(this.id);
  final String id;
}

enum _Drag { none, pan, move, resize, thread, pinch }

/// Infinite canvas: pan / zoom, cards, threads. All pointer input is handled
/// here (manual hit-testing) so touch, mouse and pinch behave consistently.
class BoardCanvas extends ConsumerStatefulWidget {
  const BoardCanvas({
    super.key,
    required this.boardId,
    required this.editor,
    required this.onFileDownload,
  });

  final String boardId;
  final EditorState editor;
  final void Function(Sticker file) onFileDownload;

  @override
  ConsumerState<BoardCanvas> createState() => BoardCanvasState();
}

class BoardCanvasState extends ConsumerState<BoardCanvas>
    with SingleTickerProviderStateMixin {
  late final ValueNotifier<Camera> _cam =
      ValueNotifier(widget.editor.board.camera);
  final ValueNotifier<int> _frame = ValueNotifier(0);
  final ValueNotifier<(Offset, Offset)?> _preview = ValueNotifier(null);
  final Map<String, Rope> _ropes = {};
  late final Ticker _ticker = createTicker(_onTick);
  final FocusNode _focus = FocusNode(debugLabel: 'board-canvas');

  Timer? _keyTimer;
  Timer? _camSaveTimer;
  Timer? _longPress;
  Size _size = Size.zero;

  // Pointer / gesture state.
  final Map<int, Offset> _pointers = {};
  int? _primary;
  int? _secondary;
  Offset _secondaryPos = Offset.zero;
  Offset _downPos = Offset.zero;
  Offset _lastPos = Offset.zero;
  bool _moved = false;
  bool _consumed = false;
  _Hit _downHit = const _HitNone();
  _Drag _drag = _Drag.none;

  String? _dragId;
  Offset _grab = Offset.zero;
  double _startW = 0;
  Offset _startPointerWorld = Offset.zero;
  _HitAnchor? _threadFrom;

  double _pinchStartDist = 1;
  double _pinchStartZoom = 1;
  Offset _pinchFocalWorld = Offset.zero;
  double _pzScale = 1;

  BoardEditor get _ed => ref.read(boardEditorProvider(widget.boardId).notifier);

  /// Center of the visible area in world coordinates.
  Offset viewCenterWorld() => _toWorld(Offset(_size.width / 2, _size.height / 2));

  Offset _toWorld(Offset s) {
    final c = _cam.value;
    return (s - Offset(c.x, c.y)) / c.zoom;
  }

  void _setCam(Camera c) {
    _cam.value = c;
    _camSaveTimer?.cancel();
    _camSaveTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _ed.setCamera(_cam.value);
    });
  }

  Camera _zoomAbout(Camera c, Offset focal, double factor) {
    final z = (c.zoom * factor).clamp(WnLimits.minZoom, WnLimits.maxZoom).toDouble();
    final wp = (focal - Offset(c.x, c.y)) / c.zoom;
    return Camera(x: focal.dx - wp.dx * z, y: focal.dy - wp.dy * z, zoom: z);
  }

  @override
  void dispose() {
    _keyTimer?.cancel();
    _camSaveTimer?.cancel();
    _longPress?.cancel();
    _ticker.dispose();
    _focus.dispose();
    _cam.dispose();
    _frame.dispose();
    _preview.dispose();
    super.dispose();
  }

  // ---- ropes ----------------------------------------------------------

  void _onTick(Duration _) {
    var any = false;
    for (final r in _ropes.values) {
      r.step();
      if (r.awake) any = true;
    }
    _frame.value++;
    if (!any) _ticker.stop();
  }

  void _syncRopes(Board board, ThreadStyle style) {
    if (style != ThreadStyle.rope) {
      _ropes.clear();
      return;
    }
    final byId = {for (final s in board.stickers) s.id: s};
    final alive = <String>{};
    var wake = false;
    for (final t in board.threads) {
      final a = byId[t.from.stickerId];
      final b = byId[t.to.stickerId];
      if (a == null || b == null) continue;
      alive.add(t.id);
      final pa = endPoint(a, t.from);
      final pb = endPoint(b, t.to);
      final rope = _ropes[t.id];
      if (rope == null) {
        _ropes[t.id] = Rope(pa, pb);
        wake = true;
      } else {
        rope.setEnds(pa, pb);
        if (rope.awake) wake = true;
      }
    }
    _ropes.removeWhere((k, _) => !alive.contains(k));
    if (wake && !_ticker.isActive) _ticker.start();
  }

  // ---- hit testing ----------------------------------------------------

  _Hit _hit(Offset w) {
    final z = _cam.value.zoom;
    final ed = widget.editor;
    final b = ed.board;
    if (ed.editMode) {
      final r = 14 / z;
      for (var i = b.stickers.length - 1; i >= 0; i--) {
        final s = b.stickers[i];
        for (final a in ThreadAnchor.values) {
          if ((anchorPoint(s, a) - w).distance <= r) return _HitAnchor(s.id, a);
        }
      }
      final sel = ed.selected;
      if (sel != null &&
          sel.kind == StickerKind.note &&
          (Offset(sel.x + sel.w, sel.y + sel.h) - w).distance <= r) {
        return _HitResize(sel.id);
      }
    }
    final s = stickerAt(b.stickers, w);
    if (s != null) {
      if (s.kind == StickerKind.file && fileButtonRect(s).contains(w)) {
        return _HitFileButton(s.id);
      }
      return _HitSticker(s.id);
    }
    final byId = {for (final s in b.stickers) s.id: s};
    final style = ref.read(settingsProvider).threadStyle;
    for (final t in b.threads) {
      final pts = threadPoints(t, byId, _ropes, style);
      if (distanceToPolyline(w, pts) <= 10 / z) return _HitThread(t.id);
    }
    return const _HitNone();
  }

  String? _hitStickerId(_Hit h) => switch (h) {
        _HitSticker(:final id) => id,
        _HitFileButton(:final id) => id,
        _ => null,
      };

  Sticker? _sticker(String id) =>
      widget.editor.board.stickers.where((s) => s.id == id).firstOrNull;

  // ---- pointer handling -------------------------------------------------

  void _onDown(PointerDownEvent e) {
    _focus.requestFocus();
    if (e.kind == PointerDeviceKind.mouse &&
        (e.buttons & kSecondaryMouseButton) != 0) {
      _secondary = e.pointer;
      _secondaryPos = e.localPosition;
      return;
    }
    _pointers[e.pointer] = e.localPosition;
    if (_pointers.length == 2) {
      _startPinch();
      return;
    }
    if (_pointers.length > 2) return;
    _primary = e.pointer;
    _downPos = e.localPosition;
    _lastPos = e.localPosition;
    _moved = false;
    _consumed = false;
    _drag = _Drag.none;
    _downHit = _hit(_toWorld(e.localPosition));
    if (_downHit is _HitNone && e.kind == PointerDeviceKind.touch) {
      _longPress = Timer(const Duration(milliseconds: 550), () {
        if (_moved || _pointers.length != 1 || !mounted) return;
        _consumed = true;
        _ed.addSticker(_toWorld(_downPos));
      });
    }
  }

  void _startPinch() {
    _longPress?.cancel();
    _cancelSingleDrag();
    final pts = _pointers.values.take(2).toList();
    final focal = (pts[0] + pts[1]) / 2;
    _pinchStartDist = math.max((pts[0] - pts[1]).distance, 1);
    _pinchStartZoom = _cam.value.zoom;
    _pinchFocalWorld = _toWorld(focal);
    _drag = _Drag.pinch;
    _moved = true;
  }

  void _cancelSingleDrag() {
    if (_drag == _Drag.move || _drag == _Drag.resize) _ed.endGesture();
    if (_drag == _Drag.thread) _preview.value = null;
    _drag = _Drag.none;
  }

  void _onMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.localPosition;

    if (_drag == _Drag.pinch && _pointers.length >= 2) {
      final pts = _pointers.values.take(2).toList();
      final focal = (pts[0] + pts[1]) / 2;
      final dist = (pts[0] - pts[1]).distance;
      final z = (_pinchStartZoom * dist / _pinchStartDist)
          .clamp(WnLimits.minZoom, WnLimits.maxZoom)
          .toDouble();
      _setCam(
        Camera(
          x: focal.dx - _pinchFocalWorld.dx * z,
          y: focal.dy - _pinchFocalWorld.dy * z,
          zoom: z,
        ),
      );
      return;
    }
    if (e.pointer != _primary) return;

    final pos = e.localPosition;
    if (!_moved) {
      if ((pos - _downPos).distance < 8) return;
      _moved = true;
      _longPress?.cancel();
      _beginDrag();
    }
    final world = _toWorld(pos);
    switch (_drag) {
      case _Drag.pan:
        final d = pos - _lastPos;
        final c = _cam.value;
        _setCam(Camera(x: c.x + d.dx, y: c.y + d.dy, zoom: c.zoom));
      case _Drag.move:
        _ed.moveSticker(_dragId!, world.dx - _grab.dx, world.dy - _grab.dy);
      case _Drag.resize:
        _ed.resizeSticker(_dragId!, _startW + (world.dx - _startPointerWorld.dx));
      case _Drag.thread:
        final s = _sticker(_threadFrom!.id);
        if (s != null) {
          _preview.value = (anchorPoint(s, _threadFrom!.anchor), world);
        }
      case _Drag.none:
      case _Drag.pinch:
        break;
    }
    _lastPos = pos;
  }

  void _beginDrag() {
    final h = _downHit;
    final ed = widget.editor;
    final downWorld = _toWorld(_downPos);
    if (h is _HitAnchor) {
      _drag = _Drag.thread;
      _threadFrom = h;
    } else if (h is _HitResize) {
      final s = _sticker(h.id);
      if (s == null) {
        _drag = _Drag.pan;
        return;
      }
      _drag = _Drag.resize;
      _dragId = h.id;
      _startW = s.w;
      _startPointerWorld = downWorld;
      _ed.beginGesture();
    } else if ((h is _HitSticker || h is _HitFileButton) &&
        ed.selectedSticker == _hitStickerId(h)) {
      // A selected card can be dragged in any mode (no edit mode needed).
      final id = _hitStickerId(h)!;
      final s = _sticker(id);
      if (s == null) {
        _drag = _Drag.pan;
        return;
      }
      _drag = _Drag.move;
      _dragId = id;
      _grab = downWorld - Offset(s.x, s.y);
      _ed.beginGesture();
    } else {
      _drag = _Drag.pan;
    }
  }

  void _onUp(PointerUpEvent e) {
    if (_secondary == e.pointer) {
      _secondary = null;
      if ((e.localPosition - _secondaryPos).distance < 8) {
        _secondaryTap(_toWorld(e.localPosition));
      }
      return;
    }
    final wasPinch = _drag == _Drag.pinch;
    _pointers.remove(e.pointer);
    if (wasPinch) {
      if (_pointers.isEmpty) {
        _drag = _Drag.none;
        _primary = null;
        _ed.setCamera(_cam.value);
      } else if (_pointers.length == 1) {
        _primary = _pointers.keys.first;
        _lastPos = _pointers.values.first;
        _drag = _Drag.pan;
        _moved = true;
      }
      return;
    }
    if (e.pointer != _primary) return;
    _longPress?.cancel();
    switch (_drag) {
      case _Drag.thread:
        _finishThread(_toWorld(e.localPosition));
        _preview.value = null;
      case _Drag.move:
      case _Drag.resize:
        _ed.endGesture();
      case _Drag.pan:
        _ed.setCamera(_cam.value);
      case _Drag.none:
      case _Drag.pinch:
        break;
    }
    if (!_moved && !_consumed) _tap(_downHit);
    _drag = _Drag.none;
    _primary = null;
  }

  void _onCancel(PointerCancelEvent e) {
    _pointers.remove(e.pointer);
    if (_secondary == e.pointer) _secondary = null;
    if (e.pointer == _primary || _drag == _Drag.pinch) {
      _longPress?.cancel();
      _cancelSingleDrag();
      _primary = null;
    }
  }

  void _tap(_Hit h) {
    switch (h) {
      case _HitSticker(:final id):
        _ed.select(sticker: id);
      case _HitAnchor(:final id):
        _ed.select(sticker: id);
      case _HitFileButton(:final id):
        _ed.select(sticker: id);
        final s = _sticker(id);
        if (s != null) widget.onFileDownload(s);
      case _HitThread(:final id):
        _ed.select(thread: id);
      case _HitResize():
        break;
      case _HitNone():
        _ed.select();
    }
  }

  /// Right click: create a card on empty space, select what was clicked otherwise.
  void _secondaryTap(Offset world) {
    final h = _hit(world);
    switch (h) {
      case _HitNone():
        _ed.addSticker(world);
      default:
        _tap(h);
    }
  }

  void _finishThread(Offset world) {
    final from = _threadFrom;
    _threadFrom = null;
    if (from == null) return;
    final target = stickerAt(widget.editor.board.stickers, world);
    if (target == null || target.id == from.id) return;
    final z = _cam.value.zoom;
    final snap = nearestAnchor(target, world, 24 / z);
    final ThreadEnd end;
    if (snap != null) {
      end = ThreadEnd(stickerId: target.id, anchor: snap);
    } else {
      final uv = borderUV(target, world);
      end = ThreadEnd(stickerId: target.id, u: uv.$1, v: uv.$2);
    }
    _ed.addThread(ThreadEnd(stickerId: from.id, anchor: from.anchor), end);
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      final factor = math.exp(-e.scrollDelta.dy * 0.0016);
      _setCam(_zoomAbout(_cam.value, e.localPosition, factor));
    }
  }

  void _onPanZoomStart(PointerPanZoomStartEvent e) => _pzScale = 1;

  void _onPanZoomUpdate(PointerPanZoomUpdateEvent e) {
    var c = _cam.value;
    c = Camera(x: c.x + e.panDelta.dx, y: c.y + e.panDelta.dy, zoom: c.zoom);
    final ratio = e.scale / _pzScale;
    _pzScale = e.scale;
    if ((ratio - 1).abs() > 1e-4) c = _zoomAbout(c, e.localPosition, ratio);
    _setCam(c);
  }

  // ---- keyboard ---------------------------------------------------------

  static final _panKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.keyW,
    LogicalKeyboardKey.keyA,
    LogicalKeyboardKey.keyS,
    LogicalKeyboardKey.keyD,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowRight,
  };

  bool _isTyping() =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>() !=
      null;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (_isTyping() || !_panKeys.contains(event.logicalKey)) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      _keyTimer ??= Timer.periodic(const Duration(milliseconds: 16), _keyTick);
    }
    return KeyEventResult.handled;
  }

  void _keyTick(Timer timer) {
    final kb = HardwareKeyboard.instance;
    bool down(LogicalKeyboardKey a, LogicalKeyboardKey b) =>
        kb.isLogicalKeyPressed(a) || kb.isLogicalKeyPressed(b);
    var dx = 0.0;
    var dy = 0.0;
    if (down(LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft)) dx += 1;
    if (down(LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowRight)) dx -= 1;
    if (down(LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp)) dy += 1;
    if (down(LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown)) dy -= 1;
    if (dx == 0 && dy == 0) {
      timer.cancel();
      _keyTimer = null;
      return;
    }
    const speed = 11.0;
    final c = _cam.value;
    _setCam(Camera(x: c.x + dx * speed, y: c.y + dy * speed, zoom: c.zoom));
  }

  // ---- build ------------------------------------------------------------

  String _bodyFor(Sticker s, EditorState ed, PreviewSource source) {
    final sheetText = s.sheetId == null ? '' : (ed.sheetPreviews[s.sheetId] ?? '');
    if (source == PreviewSource.sheet) {
      return sheetText.isNotEmpty ? sheetText : s.body;
    }
    return s.body.isNotEmpty ? s.body : sheetText;
  }

  @override
  Widget build(BuildContext context) {
    final ed = widget.editor;
    final board = ed.board;
    final settings = ref.watch(settingsProvider);
    final wn = context.wn;
    final scheme = Theme.of(context).colorScheme;
    final repo = ref.watch(boardRepositoryProvider);
    _syncRopes(board, settings.threadStyle);
    final byId = {for (final s in board.stickers) s.id: s};

    final cards = <Widget>[
      for (final s in board.stickers)
        Positioned(
          left: s.x,
          top: s.y,
          width: s.w,
          height: s.h,
          child: s.kind == StickerKind.file
              ? FileCard(
                  sticker: s,
                  color: s.color != null ? Color(s.color!) : wn.card,
                )
              : StickerCard(
                  sticker: s,
                  bodyText: _bodyFor(s, ed, settings.previewSource),
                  color: s.color != null ? Color(s.color!) : wn.card,
                  image: s.previewAttachment == null
                      ? null
                      : repo.attachmentFile(widget.boardId, s.previewAttachment!),
                ),
        ),
    ];

    final overlays = <Widget>[];
    for (final s in board.stickers) {
      if (s.id == ed.selectedSticker) {
        overlays.add(
          Positioned(
            left: s.x - 4,
            top: s.y - 4,
            width: s.w + 8,
            height: s.h + 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: scheme.primary, width: 2.5),
              ),
            ),
          ),
        );
      }
      if (ed.editMode) {
        for (final a in ThreadAnchor.values) {
          final p = anchorPoint(s, a);
          overlays.add(_dot(p, 7, scheme.primary, wn.boardBackground));
        }
      }
    }
    final sel = ed.selected;
    if (ed.editMode && sel != null && sel.kind == StickerKind.note) {
      overlays.add(
        _dot(Offset(sel.x + sel.w, sel.y + sel.h), 9, scheme.primary,
            wn.boardBackground),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: _onCancel,
          onPointerSignal: _onSignal,
          onPointerPanZoomStart: _onPanZoomStart,
          onPointerPanZoomUpdate: _onPanZoomUpdate,
          child: Focus(
            focusNode: _focus,
            autofocus: true,
            onKeyEvent: _onKey,
            child: ClipRect(
              child: ColoredBox(
                color: wn.boardBackground,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: ThreadPainter(
                          cam: _cam,
                          frame: _frame,
                          preview: _preview,
                          byId: byId,
                          threads: board.threads,
                          ropes: _ropes,
                          style: settings.threadStyle,
                          arrows: settings.arrows,
                          selectedThread: ed.selectedThread,
                          defaultColor: wn.thread,
                          selectionColor: scheme.primary,
                        ),
                      ),
                    ),
                    ValueListenableBuilder<Camera>(
                      valueListenable: _cam,
                      child: IgnorePointer(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [...cards, ...overlays],
                        ),
                      ),
                      builder: (context, cam, child) => Transform(
                        transform: Matrix4.identity()
                          ..translate(cam.x, cam.y)
                          ..scale(cam.zoom, cam.zoom, 1.0),
                        child: child,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _dot(Offset center, double r, Color fill, Color ring) => Positioned(
        left: center.dx - r,
        top: center.dy - r,
        width: r * 2,
        height: r * 2,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            border: Border.all(color: ring, width: 2),
          ),
        ),
      );
}
