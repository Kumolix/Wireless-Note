import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'models.dart';

/// Stores boards on disk:
///
///   <root>/boards/<boardId>/board.json
///   <root>/boards/<boardId>/sheets/<sheetId>.json
///   <root>/boards/<boardId>/attachments/<file>
class BoardRepository {
  BoardRepository(this.root);

  final Directory root;

  Directory get boardsDir => Directory(p.join(root.path, 'boards'));

  Directory boardDir(String id) => Directory(p.join(boardsDir.path, id));

  File _boardFile(String id) => File(p.join(boardDir(id).path, 'board.json'));

  File _sheetFile(String boardId, String sheetId) =>
      File(p.join(boardDir(boardId).path, 'sheets', '$sheetId.json'));

  File attachmentFile(String boardId, String name) =>
      File(p.join(boardDir(boardId).path, 'attachments', name));

  /// All boards, most recently updated first. Corrupt boards are skipped.
  Future<List<Board>> listBoards() async {
    if (!await boardsDir.exists()) return [];
    final boards = <Board>[];
    await for (final e in boardsDir.list()) {
      if (e is! Directory) continue;
      final board = await loadBoard(p.basename(e.path));
      if (board != null) boards.add(board);
    }
    boards.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return boards;
  }

  Future<Board?> loadBoard(String id) async {
    final f = _boardFile(id);
    if (!await f.exists()) return null;
    try {
      final json = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      return Board.fromJson(json);
    } on Object {
      return null;
    }
  }

  Future<Board> createBoard(String name) async {
    final now = DateTime.now();
    final board = Board(
      id: newId(),
      name: name,
      createdAt: now,
      updatedAt: now,
    );
    await saveBoard(board);
    return board;
  }

  Future<void> saveBoard(Board board) =>
      _writeJson(_boardFile(board.id), board.toJson());

  Future<void> deleteBoard(String id) async {
    final dir = boardDir(id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<Sheet?> loadSheet(String boardId, String sheetId) async {
    final f = _sheetFile(boardId, sheetId);
    if (!await f.exists()) return null;
    try {
      return Sheet.fromJson(
        jsonDecode(await f.readAsString()) as Map<String, dynamic>,
      );
    } on Object {
      return null;
    }
  }

  Future<void> saveSheet(String boardId, Sheet sheet) =>
      _writeJson(_sheetFile(boardId, sheet.id), sheet.toJson());

  /// Copies [source] into the board's attachments; returns the stored name
  /// (unique within the board, original extension kept).
  Future<String> addAttachment(String boardId, File source) async {
    final dir = Directory(p.join(boardDir(boardId).path, 'attachments'));
    await dir.create(recursive: true);
    final ext = p.extension(source.path);
    final name = '${newId()}$ext';
    await source.copy(p.join(dir.path, name));
    return name;
  }

  /// Total size in bytes of everything stored for the board.
  Future<int> boardSize(String id) async {
    final dir = boardDir(id);
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final e in dir.list(recursive: true, followLinks: false)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  /// Atomic write: temp file + rename, so a crash never leaves a half file.
  Future<void> _writeJson(File target, Map<String, dynamic> json) async {
    await target.parent.create(recursive: true);
    final tmp = File('${target.path}.tmp');
    await tmp.writeAsString(jsonEncode(json), flush: true);
    await tmp.rename(target.path);
  }
}
