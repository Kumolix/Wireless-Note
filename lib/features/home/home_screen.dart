import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../l10n/app_localizations.dart';
import '../board/board_screen.dart';
import '../settings/settings_screen.dart';
import 'board_card.dart';
import 'board_io.dart';
import 'boards_controller.dart';

enum _BoardAction { rename, color, export, delete }

enum _EmptyAction { create, import }

class _ColorChoice {
  const _ColorChoice(this.value);
  final int? value;
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const double _pad = 16;
  static const double _gap = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final boards = ref.watch(boardsProvider);

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 16,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.appTitle),
            const SizedBox(width: 4),
            IconButton(
              tooltip: l10n.settings,
              icon: const Icon(Icons.settings_outlined),
              onPressed: () =>
                  Navigator.of(context).push(wnRoute(const SettingsScreen())),
            ),
          ],
        ),
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapUp: (d) => _emptyMenu(context, ref, d.globalPosition),
        onLongPressStart: (d) => _emptyMenu(context, ref, d.globalPosition),
        child: boards.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (list) => list.isEmpty
              ? Center(child: Text(l10n.emptyBoards))
              : _Grid(
                  boards: list,
                  onOpen: (b) => _open(context, ref, b),
                  onMenu: (b, pos) => _boardMenu(context, ref, b, pos),
                ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: FloatingActionButton(
        tooltip: l10n.newBoard,
        shape: const CircleBorder(),
        onPressed: () => _create(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final count = ref.read(boardsProvider).valueOrNull?.length ?? 0;
    await ref
        .read(boardsProvider.notifier)
        .create('${l10n.defaultBoardName} ${count + 1}');
  }

  Future<void> _open(BuildContext context, WidgetRef ref, Board board) async {
    await Navigator.of(context).push(wnRoute(BoardScreen(boardId: board.id)));
    // The board may have been edited; refresh the grid from disk.
    await ref.read(boardsProvider.notifier).reload();
  }

  Future<void> _emptyMenu(
    BuildContext context,
    WidgetRef ref,
    Offset pos,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showMenuAt<_EmptyAction>(context, pos, [
      PopupMenuItem(value: _EmptyAction.create, child: Text(l10n.newBoard)),
      PopupMenuItem(value: _EmptyAction.import, child: Text(l10n.importBoard)),
    ]);
    if (action == null || !context.mounted) return;
    switch (action) {
      case _EmptyAction.create:
        await _create(context, ref);
      case _EmptyAction.import:
        await importBoardFlow(context, ref);
    }
  }

  Future<void> _boardMenu(
    BuildContext context,
    WidgetRef ref,
    Board board,
    Offset pos,
  ) async {
    final l10n = AppLocalizations.of(context);
    final action = await showMenuAt<_BoardAction>(context, pos, [
      PopupMenuItem(value: _BoardAction.rename, child: Text(l10n.rename)),
      PopupMenuItem(value: _BoardAction.color, child: Text(l10n.color)),
      PopupMenuItem(value: _BoardAction.export, child: Text(l10n.export)),
      PopupMenuItem(value: _BoardAction.delete, child: Text(l10n.delete)),
    ]);
    if (action == null || !context.mounted) return;
    final controller = ref.read(boardsProvider.notifier);
    switch (action) {
      case _BoardAction.rename:
        final name = await showDialog<String>(
          context: context,
          builder: (_) => _NameDialog(initial: board.name),
        );
        if (name != null && name.trim().isNotEmpty) {
          await controller.rename(board.id, name.trim());
        }
      case _BoardAction.color:
        final choice = await showDialog<_ColorChoice>(
          context: context,
          builder: (_) => _ColorDialog(current: board.color),
        );
        if (choice != null) await controller.setColor(board.id, choice.value);
      case _BoardAction.export:
        await exportBoardFlow(context, ref, board);
      case _BoardAction.delete:
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.deleteBoardTitle),
            content: Text(l10n.deleteBoardBody(board.name)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(l10n.delete),
              ),
            ],
          ),
        );
        if (ok == true) await controller.delete(board.id);
    }
  }
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.boards,
    required this.onOpen,
    required this.onMenu,
  });

  final List<Board> boards;
  final void Function(Board) onOpen;
  final void Function(Board, Offset) onMenu;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const pad = HomeScreen._pad;
        const gap = HomeScreen._gap;
        final cols = boardGridColumns(c.maxWidth);
        final rows = boardGridRows(cols);
        final cellW = (c.maxWidth - pad * 2 - gap * (cols - 1)) / cols;
        final cellH = (c.maxHeight - pad * 2 - gap * (rows - 1)) / rows;
        final aspect = (cellW / cellH).clamp(0.6, 3.0);
        return GridView.builder(
          // Extra bottom padding keeps the last row clear of the + button.
          padding: const EdgeInsets.fromLTRB(pad, pad, pad, pad + 72),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            childAspectRatio: aspect,
          ),
          itemCount: boards.length,
          itemBuilder: (context, i) {
            final b = boards[i];
            return BoardCard(
              key: ValueKey(b.id),
              board: b,
              onOpen: () => onOpen(b),
              onMenu: (pos) => onMenu(b, pos),
            );
          },
        );
      },
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.rename),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(labelText: l10n.boardName),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class _ColorDialog extends StatelessWidget {
  const _ColorDialog({required this.current});

  final int? current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wn = context.wn;
    // Base colors; user-defined colors join in the settings commit.
    final options = <(String, int?, Color)>[
      (l10n.colorDefault, null, wn.card),
      ('1', wn.card.toARGB32(), wn.card),
      ('2', wn.cardAlt.toARGB32(), wn.cardAlt),
    ];
    return AlertDialog(
      title: Text(l10n.color),
      content: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final (label, value, color) in options)
            Tooltip(
              message: label,
              child: GestureDetector(
                onTap: () => Navigator.pop(context, _ColorChoice(value)),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: current == value
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).dividerColor,
                      width: current == value ? 3 : 1,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}
