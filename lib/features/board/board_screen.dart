import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../home/boards_controller.dart';

/// Placeholder; the canvas arrives in the next commits.
class BoardScreen extends ConsumerWidget {
  const BoardScreen({super.key, required this.boardId});

  final String boardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boards = ref.watch(boardsProvider).valueOrNull ?? const [];
    final name = boards.where((b) => b.id == boardId).firstOrNull?.name ?? '';
    return Scaffold(
      appBar: AppBar(
        leading: const BackButton(),
        title: Text(name),
      ),
      body: const SizedBox.expand(),
    );
  }
}
