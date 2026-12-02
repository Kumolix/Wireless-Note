import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/board_repository.dart';
import '../../data/models.dart';

/// Saves a copy of a file card's attachment.
///
/// Desktop: copies into the user's Downloads folder (never overwrites; adds
/// " (1)", " (2)"...). Mobile: asks where to save through the system picker.
/// Returns true when a copy was written.
Future<bool> downloadFileCard(
  BoardRepository repo,
  String boardId,
  Sticker card,
) async {
  final attachment = card.fileAttachment;
  final name = card.fileName;
  if (attachment == null || name == null) return false;
  final source = repo.attachmentFile(boardId, attachment);
  if (!await source.exists()) return false;

  if (Platform.isAndroid || Platform.isIOS) {
    final saved = await FilePicker.platform.saveFile(
      fileName: name,
      bytes: await source.readAsBytes(),
    );
    return saved != null;
  }

  final dir = await getDownloadsDirectory();
  if (dir == null) return false;
  await dir.create(recursive: true);
  final base = p.basenameWithoutExtension(name);
  final ext = p.extension(name);
  var target = File(p.join(dir.path, name));
  for (var i = 1; await target.exists(); i++) {
    target = File(p.join(dir.path, '$base ($i)$ext'));
  }
  await source.copy(target.path);
  return true;
}
