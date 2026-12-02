import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/settings.dart';
import '../../data/autosaver.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../board/editor.dart';
import 'sheet_text.dart';

/// A4 aspect ratio (height / width).
const double _a4 = 297 / 210;
const double _pageGap = 18;

/// Full-screen note: rich text plus free-floating photos on top of the text.
class SheetScreen extends ConsumerStatefulWidget {
  const SheetScreen({
    super.key,
    required this.boardId,
    required this.sheetId,
    required this.title,
  });

  final String boardId;
  final String sheetId;
  final String title;

  @override
  ConsumerState<SheetScreen> createState() => _SheetScreenState();
}

class _SheetScreenState extends ConsumerState<SheetScreen> {
  QuillController? _controller;
  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();
  late final Autosaver<Sheet> _saver;
  StreamSubscription<dynamic>? _sub;
  List<SheetImage> _images = [];
  String? _selectedImage;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _saver = Autosaver<Sheet>(
      (s) => ref.read(boardRepositoryProvider).saveSheet(widget.boardId, s),
    );
    _load();
  }

  Future<void> _load() async {
    final sheet = await ref
        .read(boardRepositoryProvider)
        .loadSheet(widget.boardId, widget.sheetId);
    Document doc;
    try {
      doc = (sheet == null || sheet.delta.isEmpty)
          ? Document()
          : Document.fromJson(sheet.delta);
    } on Object {
      doc = Document();
    }
    final controller = QuillController(
      document: doc,
      selection: const TextSelection.collapsed(offset: 0),
    );
    _sub = controller.document.changes.listen((_) => _changed());
    if (!mounted) {
      controller.dispose();
      return;
    }
    setState(() {
      _controller = controller;
      _images = [...?sheet?.images];
      _loading = false;
    });
  }

  Sheet _snapshot() => Sheet(
        id: widget.sheetId,
        delta: _controller!.document.toDelta().toJson(),
        images: _images,
      );

  void _changed() {
    final c = _controller;
    if (c == null) return;
    _saver.schedule(_snapshot());
    ref.read(boardEditorProvider(widget.boardId).notifier).setSheetPreview(
          widget.sheetId,
          sheetPlainText(c.document.toDelta().toJson()),
        );
  }

  void _imagesChanged() {
    setState(() {});
    if (_controller != null) _saver.schedule(_snapshot());
  }

  @override
  void dispose() {
    _sub?.cancel();
    _saver.flush();
    _saver.dispose();
    _controller?.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final res = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = res?.files.single.path;
    if (path == null) return;
    try {
      final repo = ref.read(boardRepositoryProvider);
      final bytes = await File(path).readAsBytes();
      final image = await decodeImageFromList(bytes);
      final w = math.min(image.width.toDouble(), 320.0);
      final h = w * image.height / image.width;
      image.dispose();
      final name = await repo.addAttachment(widget.boardId, File(path));
      final y = (_scroll.hasClients ? _scroll.offset : 0.0) + 80;
      final img = SheetImage(
        id: newId(),
        attachment: name,
        x: 40,
        y: y,
        w: w,
        h: h,
      );
      _images = [..._images, img];
      _selectedImage = img.id;
      _imagesChanged();
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.photoFailed)));
    }
  }

  void _updateImage(String id, SheetImage Function(SheetImage) f) {
    _images = [for (final i in _images) i.id == id ? f(i) : i];
    _imagesChanged();
  }

  void _deleteImage(String id) {
    _images = _images.where((i) => i.id != id).toList();
    _selectedImage = null;
    _imagesChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(settingsProvider).sheetMode;
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final paper = dark ? const Color(0xFF1C1C1E) : Colors.white;

    return PopScope(
      onPopInvokedWithResult: (_, __) => _saver.flush(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title.isEmpty ? l10n.edit : widget.title),
          actions: [
            IconButton(
              tooltip: l10n.addPhoto,
              icon: const Icon(Icons.image_outlined),
              onPressed: _loading ? null : _addPhoto,
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  QuillSimpleToolbar(
                    controller: _controller!,
                    config: const QuillSimpleToolbarConfig(
                      multiRowsDisplay: false,
                      showFontFamily: false,
                      showFontSize: true,
                      showBoldButton: true,
                      showItalicButton: true,
                      showUnderLineButton: true,
                      showStrikeThrough: true,
                      showListBullets: true,
                      showListNumbers: true,
                      showListCheck: true,
                      showLink: true,
                      showUndo: true,
                      showRedo: true,
                      showClearFormat: true,
                      showInlineCode: false,
                      showColorButton: false,
                      showBackgroundColorButton: false,
                      showAlignmentButtons: false,
                      showLeftAlignment: false,
                      showCenterAlignment: false,
                      showRightAlignment: false,
                      showJustifyAlignment: false,
                      showHeaderStyle: false,
                      showCodeBlock: false,
                      showQuote: false,
                      showIndent: false,
                      showSubscript: false,
                      showSuperscript: false,
                      showSmallButton: false,
                      showDirection: false,
                      showSearchButton: false,
                      buttonOptions: QuillSimpleToolbarButtonOptions(
                        fontSize: QuillToolbarFontSizeButtonOptions(
                          items: {
                            '10': '10',
                            '12': '12',
                            '14': '14',
                            '16': '16',
                            '20': '20',
                            '24': '24',
                            '32': '32',
                            '48': '48',
                          },
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final pageW = math.min(box.maxWidth - 24, 720.0);
                        final left = (box.maxWidth - pageW) / 2;
                        return Stack(
                          children: [
                            // Paper (one long sheet, or A4 pages) scrolling with the text.
                            Positioned.fill(
                              child: AnimatedBuilder(
                                animation: _scroll,
                                builder: (context, _) => CustomPaint(
                                  painter: _PaperPainter(
                                    offset:
                                        _scroll.hasClients ? _scroll.offset : 0,
                                    left: left,
                                    width: pageW,
                                    paged: mode == SheetMode.paged,
                                    paper: paper,
                                    shadow: scheme.shadow,
                                    background: scheme.surfaceContainerLowest,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: left,
                              width: pageW,
                              top: 0,
                              bottom: 0,
                              child: QuillEditor.basic(
                                controller: _controller!,
                                focusNode: _focus,
                                scrollController: _scroll,
                                config: QuillEditorConfig(
                                  padding: const EdgeInsets.fromLTRB(28, 28, 28, 120),
                                  expands: true,
                                  autoFocus: false,
                                  placeholder: l10n.sheetPlaceholder,
                                ),
                              ),
                            ),
                            // Free photo layer above the text.
                            Positioned.fill(
                              child: AnimatedBuilder(
                                animation: _scroll,
                                builder: (context, _) {
                                  final off =
                                      _scroll.hasClients ? _scroll.offset : 0.0;
                                  return Stack(
                                    clipBehavior: Clip.hardEdge,
                                    children: [
                                      for (final img in _images)
                                        _SheetImageView(
                                          key: ValueKey(img.id),
                                          image: img,
                                          file: ref
                                              .read(boardRepositoryProvider)
                                              .attachmentFile(
                                                widget.boardId,
                                                img.attachment,
                                              ),
                                          origin: Offset(left, -off),
                                          selected: img.id == _selectedImage,
                                          onSelect: () => setState(
                                            () => _selectedImage = img.id,
                                          ),
                                          onChange: (f) => _updateImage(img.id, f),
                                          onDelete: () => _deleteImage(img.id),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  _PaperPainter({
    required this.offset,
    required this.left,
    required this.width,
    required this.paged,
    required this.paper,
    required this.shadow,
    required this.background,
  });

  final double offset;
  final double left;
  final double width;
  final bool paged;
  final Color paper;
  final Color shadow;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final paperPaint = Paint()..color = paper;
    if (!paged) {
      canvas.drawRect(
        Rect.fromLTWH(left, -offset, width, size.height + offset + 4000),
        paperPaint,
      );
      return;
    }
    final pageH = width * _a4;
    final step = pageH + _pageGap;
    final first = (offset / step).floor();
    for (var i = math.max(first, 0); ; i++) {
      final top = i * step - offset;
      if (top > size.height) break;
      final r = Rect.fromLTWH(left, top, width, pageH);
      canvas.drawShadow(Path()..addRect(r), shadow, 3, false);
      canvas.drawRect(r, paperPaint);
    }
  }

  @override
  bool shouldRepaint(_PaperPainter o) =>
      o.offset != offset ||
      o.left != left ||
      o.width != width ||
      o.paged != paged ||
      o.paper != paper;
}

/// A movable / resizable photo. [origin] maps sheet coordinates to the viewport.
class _SheetImageView extends StatelessWidget {
  const _SheetImageView({
    super.key,
    required this.image,
    required this.file,
    required this.origin,
    required this.selected,
    required this.onSelect,
    required this.onChange,
    required this.onDelete,
  });

  final SheetImage image;
  final File file;
  final Offset origin;
  final bool selected;
  final VoidCallback onSelect;
  final void Function(SheetImage Function(SheetImage)) onChange;
  final VoidCallback onDelete;

  static const double _minSize = 60;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Positioned(
      left: origin.dx + image.x,
      top: origin.dy + image.y,
      width: image.w,
      height: image.h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSelect,
              onPanStart: (_) => onSelect(),
              onPanUpdate: (d) => onChange(
                (i) => SheetImage(
                  id: i.id,
                  attachment: i.attachment,
                  x: i.x + d.delta.dx,
                  y: i.y + d.delta.dy,
                  w: i.w,
                  h: i.h,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: selected
                      ? Border.all(color: scheme.primary, width: 2)
                      : null,
                ),
                child: Image.file(
                  file,
                  fit: BoxFit.fill,
                  cacheWidth: 1280,
                  errorBuilder: (_, __, ___) => const Icon(Icons.broken_image),
                ),
              ),
            ),
          ),
          if (selected) ...[
            Positioned(
              right: -6,
              bottom: -6,
              child: GestureDetector(
                onPanUpdate: (d) => onChange((i) {
                  final ratio = i.h / i.w;
                  final w = math.max(_minSize, i.w + d.delta.dx);
                  return SheetImage(
                    id: i.id,
                    attachment: i.attachment,
                    x: i.x,
                    y: i.y,
                    w: w,
                    h: w * ratio,
                  );
                }),
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: scheme.primary,
                  child: Icon(Icons.open_in_full, size: 12, color: scheme.onPrimary),
                ),
              ),
            ),
            Positioned(
              right: -6,
              top: -6,
              child: GestureDetector(
                onTap: onDelete,
                child: CircleAvatar(
                  radius: 11,
                  backgroundColor: scheme.error,
                  child: Icon(Icons.close, size: 13, color: scheme.onError),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
