import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

import 'board_repository.dart';
import 'models.dart';

/// Reads and writes `.winote` files: a ZIP of one board folder
/// (`board.json` manifest, `sheets/*.json`, `attachments/*`).
class WinoteCodec {
  WinoteCodec(this.repo);

  final BoardRepository repo;

  /// Exports above this size get a soft warning in the UI (never blocked).
  static const int softLimitBytes = 1024 * 1024 * 1024;

  Future<bool> exceedsSoftLimit(String boardId) async =>
      await repo.boardSize(boardId) > softLimitBytes;

  /// Writes the board to [outPath] (should end with `.winote`).
  Future<void> export(String boardId, String outPath) async {
    final dir = repo.boardDir(boardId);
    if (!await dir.exists()) {
      throw StateError('Board $boardId does not exist');
    }
    final out = File(outPath);
    await out.parent.create(recursive: true);

    final encoder = ZipFileEncoder();
    encoder.create(outPath);
    try {
      await for (final e in dir.list(recursive: true, followLinks: false)) {
        if (e is! File || e.path.endsWith('.tmp')) continue;
        final rel = p.relative(e.path, from: dir.path).replaceAll('\\', '/');
        encoder.addFile(e, rel);
      }
    } finally {
      encoder.close();
    }
  }

  /// Imports a `.winote` file as a NEW board (fresh id, so importing the same
  /// file twice, or a copy of an existing board, never overwrites anything).
  Future<Board> import(String winotePath) async {
    final archive = ZipDecoder().decodeBytes(
      await File(winotePath).readAsBytes(),
    );

    final manifest = archive.findFile('board.json');
    if (manifest == null) {
      throw const FormatException('board.json not found in .winote file');
    }
    final parsed = Board.fromJson(
      jsonDecode(utf8.decode(manifest.content as List<int>))
          as Map<String, dynamic>,
    );

    final newBoardId = newId();
    final dest = repo.boardDir(newBoardId);
    await dest.create(recursive: true);
    try {
      for (final f in archive) {
        if (!f.isFile) continue;
        final target = p.normalize(p.join(dest.path, f.name));
        // Zip-slip guard: never write outside the board folder.
        if (!p.isWithin(dest.path, target)) {
          throw FormatException('Unsafe path in archive: ${f.name}');
        }
        final file = File(target);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(f.content as List<int>, flush: true);
      }
      final board = parsed.copyWith(
        id: newBoardId,
        updatedAt: DateTime.now(),
      );
      await repo.saveBoard(board);
      return board;
    } on Object {
      await repo.deleteBoard(newBoardId);
      rethrow;
    }
  }
}
