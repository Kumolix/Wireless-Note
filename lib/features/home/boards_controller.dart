import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/board_repository.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Boards shown on the main screen (most recently updated first).
class BoardsController extends AsyncNotifier<List<Board>> {
  BoardRepository get _repo => ref.read(boardRepositoryProvider);

  @override
  Future<List<Board>> build() => _repo.listBoards();

  List<Board> get _current => state.valueOrNull ?? const [];

  Future<Board> create(String name) async {
    final board = await _repo.createBoard(name);
    state = AsyncData([board, ..._current]);
    return board;
  }

  Future<void> rename(String id, String name) =>
      _update(id, (b) => b.copyWith(name: name));

  /// [color] == null resets to the theme default.
  Future<void> setColor(String id, int? color) => _update(
        id,
        (b) => b.copyWith(color: color, clearColor: color == null),
      );

  Future<void> delete(String id) async {
    await _repo.deleteBoard(id);
    state = AsyncData(_current.where((b) => b.id != id).toList());
  }

  Future<Board> import(String winotePath) async {
    final board = await ref.read(winoteCodecProvider).import(winotePath);
    state = AsyncData([board, ..._current]);
    return board;
  }

  /// Re-reads everything from disk (e.g. after editing a board).
  Future<void> reload() async {
    state = AsyncData(await _repo.listBoards());
  }

  Future<void> _update(String id, Board Function(Board) change) async {
    final list = _current;
    final i = list.indexWhere((b) => b.id == id);
    if (i < 0) return;
    final updated = change(list[i]).copyWith(updatedAt: DateTime.now());
    await _repo.saveBoard(updated);
    state = AsyncData([updated, ...list.where((b) => b.id != id)]);
  }
}

final boardsProvider =
    AsyncNotifierProvider<BoardsController, List<Board>>(BoardsController.new);

/// Number of grid columns for a window [width] (dp).
/// Phone / narrow: 2 columns x 6 rows; desktop: 4 columns (6 when >= 1400) x 2 rows.
int boardGridColumns(double width) {
  if (width < 600) return 2;
  if (width < 1400) return 4;
  return 6;
}

int boardGridRows(int columns) => columns == 2 ? 6 : 2;
