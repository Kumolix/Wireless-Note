import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/color_dialog.dart';
import '../../core/constants.dart';
import '../../core/routes.dart';
import '../../core/settings.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../settings/settings_screen.dart';
import '../sheet/sheet_screen.dart';
import 'board_canvas.dart';
import 'editor.dart';
import 'file_download.dart';

class BoardScreen extends ConsumerStatefulWidget {
  const BoardScreen({super.key, required this.boardId});

  final String boardId;

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  final GlobalKey<BoardCanvasState> _canvas = GlobalKey();
  final TextEditingController _name = TextEditingController();
  bool _nameReady = false;

  BoardEditor get _ed => ref.read(boardEditorProvider(widget.boardId).notifier);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Offset _center() => _canvas.currentState?.viewCenterWorld() ?? Offset.zero;

  Future<void> _back() async {
    await _ed.flush();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _pickPhoto({String? forSticker}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final res = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = res?.files.single.path;
    if (path == null) return;
    try {
      if (forSticker != null) {
        await _ed.attachPhoto(forSticker, File(path));
      } else {
        await _ed.addPhotoSticker(File(path), _center());
      }
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.photoFailed)));
    }
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = res?.files.single.path;
    if (path == null) return;
    await _ed.addFileSticker(File(path), _center());
  }

  Future<void> _download(Sticker card) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final ok = await downloadFileCard(
        ref.read(boardRepositoryProvider),
        widget.boardId,
        card,
      );
      if (ok) {
        _ed.markDownloaded(card.id);
      } else {
        messenger.showSnackBar(SnackBar(content: Text(l10n.downloadFailed)));
      }
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.downloadFailed)));
    }
  }

  Future<void> _editText(Sticker s) async {
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _TextDialog(title: s.title, body: s.body),
    );
    if (r != null) _ed.updateText(s.id, r.$1, r.$2);
  }

  Future<void> _pickStickerColor(Sticker s) async {
    final c = await pickColor(context, ref, current: s.color);
    if (c != null) _ed.setStickerColor(s.id, c.value);
  }

  Future<void> _pickThreadColor(Thread t) async {
    final c = await pickColor(context, ref, current: t.color);
    if (c != null) _ed.setThreadColor(t.id, c.value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final async = ref.watch(boardEditorProvider(widget.boardId));
    final onboardingDone =
        ref.watch(settingsProvider.select((s) => s.onboardingDone));
    // System navigation bar height; the + button on the home screen gets the
    // same inset from Scaffold, so both buttons sit at the same height.
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.chevron_left, size: 30),
            onPressed: _back,
          ),
          titleSpacing: 0,
          title: async.maybeWhen(
            data: (ed) {
              if (!_nameReady) {
                _name.text = ed.board.name;
                _nameReady = true;
              }
              return ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: TextField(
                  controller: _name,
                  maxLength: 60,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleMedium,
                  decoration: InputDecoration(
                    hintText: l10n.boardName,
                    border: InputBorder.none,
                    counterText: '',
                  ),
                  onChanged: _ed.rename,
                ),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
          actions: [
            IconButton(
              tooltip: l10n.settings,
              icon: const Icon(Icons.settings_outlined),
              onPressed: () =>
                  Navigator.of(context).push(wnRoute(const SettingsScreen())),
            ),
          ],
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (ed) => Stack(
            children: [
              Positioned.fill(
                child: BoardCanvas(
                  key: _canvas,
                  boardId: widget.boardId,
                  editor: ed,
                  onFileDownload: _download,
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 88 + bottomInset,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!onboardingDone)
                      _OnboardingHint(
                        text: l10n.onboardingHint,
                        onClose: () => ref
                            .read(settingsProvider.notifier)
                            .dismissOnboarding(),
                      ),
                    if (!onboardingDone) const SizedBox(height: 8),
                    _ContextPanel(
                      ed: ed,
                      onOpenSheet: (s) => _openSheet(s),
                      onText: _editText,
                      onColor: _pickStickerColor,
                      onPhoto: (s) => _pickPhoto(forSticker: s.id),
                      onDeleteSticker: (s) => _ed.deleteSticker(s.id),
                      onThreadColor: _pickThreadColor,
                      onDeleteThread: (t) => _ed.deleteThread(t.id),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16 + bottomInset,
                child: _BottomBar(
                  ed: ed,
                  onToggle: () => _ed.setEditMode(!ed.editMode),
                  onAddCard: () => _ed.addSticker(_center()),
                  onAddPhoto: _pickPhoto,
                  onAddFile: _pickFile,
                  onUndo: _ed.undo,
                  onRedo: _ed.redo,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openSheet(Sticker s) async {
    final sheetId = await _ed.ensureSheet(s.id);
    if (!mounted) return;
    await Navigator.of(context).push(
      wnRoute(
        SheetScreen(
          boardId: widget.boardId,
          sheetId: sheetId,
          title: s.title,
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.ed,
    required this.onToggle,
    required this.onAddCard,
    required this.onAddPhoto,
    required this.onAddFile,
    required this.onUndo,
    required this.onRedo,
  });

  final EditorState ed;
  final VoidCallback onToggle;
  final VoidCallback onAddCard;
  final VoidCallback onAddPhoto;
  final VoidCallback onAddFile;
  final VoidCallback onUndo;
  final VoidCallback onRedo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final on = ed.editMode;

    Widget tool(IconData icon, String tip, VoidCallback? cb) => IconButton(
          tooltip: tip,
          icon: Icon(icon),
          onPressed: cb,
        );

    return Row(
      children: [
        FloatingActionButton(
          heroTag: 'edit-toggle',
          tooltip: l10n.editModeTooltip,
          shape: const CircleBorder(),
          backgroundColor: on ? scheme.primary : null,
          foregroundColor: on ? scheme.onPrimary : null,
          onPressed: onToggle,
          child: const Icon(Icons.edit_outlined),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: ClipRect(
            child: AnimatedSlide(
              duration: WnMotion.panel,
              curve: WnMotion.curve,
              offset: on ? Offset.zero : const Offset(-0.4, 0),
              child: AnimatedOpacity(
                duration: WnMotion.panel,
                curve: WnMotion.curve,
                opacity: on ? 1 : 0,
                child: IgnorePointer(
                  ignoring: !on,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Material(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(28),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              tool(Icons.add_box_outlined, l10n.addCard, onAddCard),
                              tool(Icons.image_outlined, l10n.addPhoto, onAddPhoto),
                              tool(Icons.attach_file, l10n.addFile, onAddFile),
                              const SizedBox(height: 28, child: VerticalDivider()),
                              tool(Icons.undo, l10n.undo, ed.canUndo ? onUndo : null),
                              tool(Icons.redo, l10n.redo, ed.canRedo ? onRedo : null),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Appears above the bottom bar when a card or a thread is selected.
class _ContextPanel extends StatelessWidget {
  const _ContextPanel({
    required this.ed,
    required this.onOpenSheet,
    required this.onText,
    required this.onColor,
    required this.onPhoto,
    required this.onDeleteSticker,
    required this.onThreadColor,
    required this.onDeleteThread,
  });

  final EditorState ed;
  final void Function(Sticker) onOpenSheet;
  final void Function(Sticker) onText;
  final void Function(Sticker) onColor;
  final void Function(Sticker) onPhoto;
  final void Function(Sticker) onDeleteSticker;
  final void Function(Thread) onThreadColor;
  final void Function(Thread) onDeleteThread;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final sticker = ed.selected;
    final thread = ed.selectedThread == null
        ? null
        : ed.board.threads.where((t) => t.id == ed.selectedThread).firstOrNull;

    Widget? content;
    String key = 'none';
    if (sticker != null) {
      key = 's${sticker.id}';
      final isNote = sticker.kind == StickerKind.note;
      content = _PanelRow(children: [
        if (isNote)
          _PanelButton(
            icon: Icons.article_outlined,
            label: l10n.edit,
            onTap: () => onOpenSheet(sticker),
          ),
        if (isNote)
          _PanelButton(
            icon: Icons.text_fields,
            label: l10n.editText,
            onTap: () => onText(sticker),
          ),
        if (isNote)
          _PanelButton(
            icon: Icons.image_outlined,
            label: l10n.addPhoto,
            onTap: () => onPhoto(sticker),
          ),
        _PanelButton(
          icon: Icons.palette_outlined,
          label: l10n.color,
          onTap: () => onColor(sticker),
        ),
        _PanelButton(
          icon: Icons.delete_outline,
          label: l10n.delete,
          onTap: () => onDeleteSticker(sticker),
        ),
      ]);
    } else if (thread != null) {
      key = 't${thread.id}';
      content = _PanelRow(children: [
        _PanelButton(
          icon: Icons.palette_outlined,
          label: l10n.color,
          onTap: () => onThreadColor(thread),
        ),
        _PanelButton(
          icon: Icons.delete_outline,
          label: l10n.delete,
          onTap: () => onDeleteThread(thread),
        ),
      ]);
    }

    return AnimatedSwitcher(
      duration: WnMotion.panel,
      switchInCurve: WnMotion.curve,
      switchOutCurve: WnMotion.curve,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.4), end: Offset.zero)
              .animate(anim),
          child: child,
        ),
      ),
      child: content == null
          ? const SizedBox.shrink(key: ValueKey('none'))
          : Center(key: ValueKey(key), child: content),
    );
  }
}

class _PanelRow extends StatelessWidget {
  const _PanelRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 3,
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22),
            const SizedBox(height: 2),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

/// Title / body editor with hard character limits (input is blocked at the limit).
class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.body});

  final String title;
  final String body;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final TextEditingController _title =
      TextEditingController(text: widget.title);
  late final TextEditingController _body =
      TextEditingController(text: widget.body);

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.editText),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              autofocus: true,
              maxLines: 2,
              minLines: 1,
              maxLength: WnLimits.titleMaxChars,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              decoration: InputDecoration(labelText: l10n.titleHint),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _body,
              maxLines: 6,
              minLines: 3,
              maxLength: WnLimits.bodyMaxChars,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              decoration: InputDecoration(labelText: l10n.bodyHint),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () =>
              Navigator.pop(context, (_title.text.trim(), _body.text.trim())),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// One-time dismissible hint shown at the bottom of the first board.
class _OnboardingHint extends StatelessWidget {
  const _OnboardingHint({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Material(
        elevation: 2,
        color: scheme.inverseSurface,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: scheme.onInverseSurface, fontSize: 13),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.close, size: 18, color: scheme.onInverseSurface),
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
