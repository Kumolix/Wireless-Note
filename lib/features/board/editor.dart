import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show decodeImageFromList;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../core/constants.dart';
import '../../data/autosaver.dart';
import '../../data/board_repository.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../sheet/sheet_text.dart';

const Object _unset = Object();

class EditorState {
  const EditorState({
    required this.board,
    this.editMode = false,
    this.selectedSticker,
    this.selectedThread,
    this.canUndo = false,
    this.canRedo = false,
    this.sheetPreviews = const {},
  });

  final Board board;
  final bool editMode;
  final String? selectedSticker;
  final String? selectedThread;
  final bool canUndo;
  final bool canRedo;

  /// sheetId -> plain text from the start of the sheet.
  final Map<String, String> sheetPreviews;

  Sticker? get selected => selectedSticker == null
      ? null
      : board.stickers.where((s) => s.id == selectedSticker).firstOrNull;

  EditorState copyWith({
    Board? board,
    bool? editMode,
    Object? selectedSticker = _unset,
    Object? selectedThread = _unset,
    bool? canUndo,
    bool? canRedo,
    Map<String, String>? sheetPreviews,
  }) =>
      EditorState(
        board: board ?? this.board,
        editMode: editMode ?? this.editMode,
        selectedSticker: identical(selectedSticker, _unset)
            ? this.selectedSticker
            : selectedSticker as String?,
        selectedThread: identical(selectedThread, _unset)
            ? this.selectedThread
            : selectedThread as String?,
        canUndo: canUndo ?? this.canUndo,
        canRedo: canRedo ?? this.canRedo,
        sheetPreviews: sheetPreviews ?? this.sheetPreviews,
      );
}

final boardEditorProvider = AsyncNotifierProvider.autoDispose
    .family<BoardEditor, EditorState, String>(BoardEditor.new);

class BoardEditor extends AutoDisposeFamilyAsyncNotifier<EditorState, String> {
  late BoardRepository _repo;
  late Autosaver<Board> _saver;
  final List<Board> _undo = [];
  final List<Board> _redo = [];
  Board? _gestureStart;

  EditorState get _s => state.requireValue;

  @override
  Future<EditorState> build(String arg) async {
    _repo = ref.read(boardRepositoryProvider);
    _saver = Autosaver<Board>(_repo.saveBoard);
    ref.onDispose(() {
      _saver.flush();
      _saver.dispose();
    });
    final board = await _repo.loadBoard(arg);
    if (board == null) throw StateError('Board not found: $arg');
    return EditorState(board: board, sheetPreviews: await _loadPreviews(board));
  }

  Future<Map<String, String>> _loadPreviews(Board board) async {
    final out = <String, String>{};
    for (final s in board.stickers) {
      final id = s.sheetId;
      if (id == null) continue;
      final sheet = await _repo.loadSheet(arg, id);
      if (sheet != null) out[id] = sheetPlainText(sheet.delta);
    }
    return out;
  }

  Future<void> flush() => _saver.flush();

  // ---- core -----------------------------------------------------------

  void _push(Board b) {
    _undo.add(b);
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
  }

  void _apply(
    Board Function(Board) change, {
    bool undoable = true,
    bool touch = true,
  }) {
    final s = _s;
    var next = change(s.board);
    if (touch) next = next.copyWith(updatedAt: DateTime.now());
    if (undoable && _gestureStart == null) _push(s.board);
    state = AsyncData(
      s.copyWith(
        board: next,
        canUndo: _undo.isNotEmpty,
        canRedo: _redo.isNotEmpty,
      ),
    );
    _saver.schedule(next);
  }

  void _updSticker(String id, Sticker Function(Sticker) change) => _apply(
        (b) => b.copyWith(
          stickers: [for (final s in b.stickers) s.id == id ? change(s) : s],
        ),
      );

  /// Groups many live changes (drag / resize) into one undo step.
  void beginGesture() => _gestureStart = _s.board;

  void endGesture() {
    final start = _gestureStart;
    _gestureStart = null;
    if (start == null) return;
    final now = _s.board;
    if (!identical(start.stickers, now.stickers) ||
        !identical(start.threads, now.threads)) {
      _push(start);
      state = AsyncData(
        _s.copyWith(canUndo: _undo.isNotEmpty, canRedo: _redo.isNotEmpty),
      );
    }
  }

  void undo() {
    if (_undo.isEmpty) return;
    final s = _s;
    _redo.add(s.board);
    _restore(_undo.removeLast().copyWith(camera: s.board.camera));
  }

  void redo() {
    if (_redo.isEmpty) return;
    final s = _s;
    _undo.add(s.board);
    _restore(_redo.removeLast().copyWith(camera: s.board.camera));
  }

  void _restore(Board b) {
    final s = _s;
    state = AsyncData(
      s.copyWith(
        board: b,
        selectedSticker:
            b.stickers.any((e) => e.id == s.selectedSticker) ? s.selectedSticker : null,
        selectedThread:
            b.threads.any((e) => e.id == s.selectedThread) ? s.selectedThread : null,
        canUndo: _undo.isNotEmpty,
        canRedo: _redo.isNotEmpty,
      ),
    );
    _saver.schedule(b);
  }

  // ---- view state -----------------------------------------------------

  void setEditMode(bool on) => state = AsyncData(_s.copyWith(editMode: on));

  void setCamera(Camera c) {
    final s = _s;
    final next = s.board.copyWith(camera: c);
    state = AsyncData(s.copyWith(board: next));
    _saver.schedule(next);
  }

  /// Selects a card (brought to front) or a thread; both null clears selection.
  void select({String? sticker, String? thread}) {
    final s = _s;
    var board = s.board;
    if (sticker != null) {
      final i = board.stickers.indexWhere((e) => e.id == sticker);
      if (i >= 0 && i != board.stickers.length - 1) {
        final list = [...board.stickers];
        list.add(list.removeAt(i));
        board = board.copyWith(stickers: list);
        _saver.schedule(board);
      }
    }
    state = AsyncData(
      s.copyWith(board: board, selectedSticker: sticker, selectedThread: thread),
    );
  }

  void setSheetPreview(String sheetId, String text) {
    final s = _s;
    state = AsyncData(
      s.copyWith(sheetPreviews: {...s.sheetPreviews, sheetId: text}),
    );
  }

  // ---- board ----------------------------------------------------------

  void rename(String name) =>
      _apply((b) => b.copyWith(name: name), undoable: false);

  // ---- stickers -------------------------------------------------------

  String addSticker(ui.Offset center) {
    final id = newId();
    final st = Sticker(
      id: id,
      x: center.dx - WnLimits.stickerW / 2,
      y: center.dy - WnLimits.stickerH / 2,
      w: WnLimits.stickerW,
      h: WnLimits.stickerH,
    );
    _apply((b) => b.copyWith(stickers: [...b.stickers, st]));
    select(sticker: id);
    return id;
  }

  void moveSticker(String id, double x, double y) =>
      _updSticker(id, (s) => s.copyWith(x: x, y: y));

  /// Resizes keeping the 16:9 proportion (or square for file cards) and top-left corner.
  void resizeSticker(String id, double w) => _updSticker(id, (s) {
        final ratio = s.h / s.w;
        final nw = w.clamp(WnLimits.minStickerW, WnLimits.maxStickerW).toDouble();
        return s.copyWith(w: nw, h: nw * ratio);
      });

  void updateText(String id, String title, String body) =>
      _updSticker(id, (s) => s.copyWith(title: title, body: body));

  void setStickerColor(String id, int? color) => _updSticker(
        id,
        (s) => s.copyWith(color: color, clearColor: color == null),
      );

  void deleteSticker(String id) {
    _apply(
      (b) => b.copyWith(
        stickers: b.stickers.where((s) => s.id != id).toList(),
        threads: b.threads
            .where((t) => t.from.stickerId != id && t.to.stickerId != id)
            .toList(),
      ),
    );
    state = AsyncData(_s.copyWith(selectedSticker: null));
  }

  // ---- threads --------------------------------------------------------

  void addThread(ThreadEnd from, ThreadEnd to) {
    if (from.stickerId == to.stickerId) return;
    final t = Thread(id: newId(), from: from, to: to);
    _apply((b) => b.copyWith(threads: [...b.threads, t]));
  }

  void setThreadColor(String id, int? color) => _apply(
        (b) => b.copyWith(
          threads: [
            for (final t in b.threads)
              t.id == id ? t.copyWith(color: color, clearColor: color == null) : t,
          ],
        ),
      );

  void deleteThread(String id) {
    _apply(
      (b) => b.copyWith(threads: b.threads.where((t) => t.id != id).toList()),
    );
    state = AsyncData(_s.copyWith(selectedThread: null));
  }

  // ---- sheets, photos, files -----------------------------------------

  /// Returns the card's sheet id, creating an empty sheet if it has none.
  Future<String> ensureSheet(String stickerId) async {
    final st = _s.board.stickers.firstWhere((s) => s.id == stickerId);
    if (st.sheetId != null) return st.sheetId!;
    final id = newId();
    await _repo.saveSheet(arg, Sheet(id: id));
    _updSticker(stickerId, (s) => s.copyWith(sheetId: id));
    return id;
  }

  Future<ui.Size> _imageSize(File f) async {
    final img = await decodeImageFromList(await f.readAsBytes());
    final size = ui.Size(img.width.toDouble(), img.height.toDouble());
    img.dispose();
    return size;
  }

  /// Small photo (<= 512 px) becomes the card preview; a bigger one also
  /// creates the card's sheet (if missing) and is placed on it.
  Future<void> attachPhoto(String stickerId, File file) async {
    final size = await _imageSize(file);
    final name = await _repo.addAttachment(arg, file);
    final big = size.width > WnLimits.photoSheetThreshold ||
        size.height > WnLimits.photoSheetThreshold;
    if (big) {
      final sheetId = await ensureSheet(stickerId);
      final sheet = await _repo.loadSheet(arg, sheetId) ?? Sheet(id: sheetId);
      final w = math.min(size.width, 360.0);
      final h = w * size.height / size.width;
      final y = sheet.images.fold<double>(24, (m, i) => math.max(m, i.y + i.h + 16));
      final img = SheetImage(id: newId(), attachment: name, x: 24, y: y, w: w, h: h);
      await _repo.saveSheet(arg, sheet.copyWith(images: [...sheet.images, img]));
    }
    _updSticker(stickerId, (s) => s.copyWith(previewAttachment: name));
  }

  /// New card made from a photo (same small / big rules as [attachPhoto]).
  Future<void> addPhotoSticker(File file, ui.Offset center) async {
    final id = addSticker(center);
    await attachPhoto(id, file);
  }

  Future<void> addFileSticker(File file, ui.Offset center) async {
    final name = await _repo.addAttachment(arg, file);
    final size = await file.length();
    final id = newId();
    final st = Sticker(
      id: id,
      kind: StickerKind.file,
      x: center.dx - WnLimits.fileCardSize / 2,
      y: center.dy - WnLimits.fileCardSize / 2,
      w: WnLimits.fileCardSize,
      h: WnLimits.fileCardSize,
      fileAttachment: name,
      fileName: p.basename(file.path),
      fileSize: size,
    );
    _apply((b) => b.copyWith(stickers: [...b.stickers, st]));
    select(sticker: id);
  }

  void markDownloaded(String id) => _apply(
        (b) => b.copyWith(
          stickers: [
            for (final s in b.stickers) s.id == id ? s.copyWith(downloaded: true) : s,
          ],
        ),
        undoable: false,
        touch: false,
      );
}
