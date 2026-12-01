import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models.dart';

/// Board tile in the main grid. Tap opens; right click / long press opens the menu.
class BoardCard extends StatelessWidget {
  const BoardCard({
    super.key,
    required this.board,
    required this.onOpen,
    required this.onMenu,
  });

  final Board board;
  final VoidCallback onOpen;
  final void Function(Offset globalPosition) onMenu;

  @override
  Widget build(BuildContext context) {
    final color = board.color != null ? Color(board.color!) : context.wn.card;
    final onColor = ThemeData.estimateBrightnessForColor(color) ==
            Brightness.dark
        ? Colors.white
        : Colors.black87;
    final date =
        MaterialLocalizations.of(context).formatMediumDate(board.updatedAt);

    return GestureDetector(
      onSecondaryTapUp: (d) => onMenu(d.globalPosition),
      onLongPressStart: (d) => onMenu(d.globalPosition),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    board.name,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: onColor,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                Text(
                  date,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: onColor.withValues(alpha: 0.65),
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
