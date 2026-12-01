import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:wireless_note/data/autosaver.dart';
import 'package:wireless_note/data/board_repository.dart';
import 'package:wireless_note/data/models.dart';
import 'package:wireless_note/data/winote_codec.dart';

void main() {
  late Directory tmp;
  late BoardRepository repo;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('wn_test_');
    repo = BoardRepository(tmp);
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('board json roundtrip keeps stickers and threads', () {
    final now = DateTime.utc(2026, 12, 1);
    final board = Board(
      id: 'b1',
      name: 'Test',
      createdAt: now,
      updatedAt: now,
      stickers: const [
        Sticker(id: 's1', x: 1, y: 2, w: 240, h: 135, title: 'A', body: 'B'),
        Sticker(id: 's2', x: 300, y: 2, w: 240, h: 135),
      ],
      threads: const [
        Thread(
          id: 't1',
          from: ThreadEnd(stickerId: 's1', anchor: ThreadAnchor.bottom),
          to: ThreadEnd(stickerId: 's2', u: 0.25, v: 0),
        ),
      ],
    );
    final back = Board.fromJson(board.toJson());
    expect(back.stickers.length, 2);
    expect(back.stickers.first.title, 'A');
    expect(back.threads.single.from.anchor, ThreadAnchor.bottom);
    expect(back.threads.single.to.anchor, isNull);
    expect(back.threads.single.to.u, 0.25);
  });

  test('Board.fromJson rejects foreign json', () {
    expect(() => Board.fromJson({'format': 'x'}), throwsFormatException);
  });

  test('repository create / list / delete', () async {
    final b = await repo.createBoard('One');
    expect((await repo.listBoards()).map((e) => e.id), [b.id]);
    await repo.deleteBoard(b.id);
    expect(await repo.listBoards(), isEmpty);
  });

  test('export then import creates a new board with attachments', () async {
    final b = await repo.createBoard('Exported');
    await repo.saveSheet(
      b.id,
      const Sheet(id: 'sh1', delta: [
        {'insert': 'hello\n'},
      ]),
    );
    final src = File(p.join(tmp.path, 'pic.png'))
      ..writeAsBytesSync([1, 2, 3, 4]);
    final att = await repo.addAttachment(b.id, src);

    final codec = WinoteCodec(repo);
    final out = p.join(tmp.path, 'out.winote');
    await codec.export(b.id, out);
    expect(File(out).existsSync(), isTrue);

    final imported = await codec.import(out);
    expect(imported.id, isNot(b.id));
    expect(imported.name, 'Exported');
    final sheet = await repo.loadSheet(imported.id, 'sh1');
    expect(sheet?.delta.first['insert'], 'hello\n');
    expect(repo.attachmentFile(imported.id, att).readAsBytesSync(),
        [1, 2, 3, 4]);
  });

  test('autosaver debounces and writes the latest value', () async {
    final saved = <int>[];
    final saver = Autosaver<int>(
      (v) async => saved.add(v),
      delay: const Duration(milliseconds: 50),
    );
    saver
      ..schedule(1)
      ..schedule(2)
      ..schedule(3);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await saver.flush();
    expect(saved, [3]);
    saver.dispose();
  });
}
