import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../data/models.dart';
import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import 'boards_controller.dart';

String _safeFileName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  return cleaned.isEmpty ? 'board' : cleaned;
}

/// Exports [board] to a user-chosen `.winote` file.
Future<void> exportBoardFlow(
  BuildContext context,
  WidgetRef ref,
  Board board,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final codec = ref.read(winoteCodecProvider);

  if (await codec.exceedsSoftLimit(board.id)) {
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.exportLarge),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.exportAnyway),
          ),
        ],
      ),
    );
    if (ok != true) return;
  }

  final fileName = '${_safeFileName(board.name)}.winote';
  final tmp = await Directory.systemTemp.createTemp('wn_export_');
  try {
    final tmpPath = p.join(tmp.path, fileName);
    await codec.export(board.id, tmpPath);
    final picker = FilePicker.platform;
    if (Platform.isAndroid || Platform.isIOS) {
      final saved = await picker.saveFile(
        dialogTitle: l10n.export,
        fileName: fileName,
        bytes: await File(tmpPath).readAsBytes(),
      );
      if (saved == null) return;
    } else {
      final dest = await picker.saveFile(
        dialogTitle: l10n.export,
        fileName: fileName,
      );
      if (dest == null) return;
      final target =
          dest.toLowerCase().endsWith('.winote') ? dest : '$dest.winote';
      await File(tmpPath).copy(target);
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.exportDone)));
  } on Object {
    messenger.showSnackBar(SnackBar(content: Text(l10n.exportFailed)));
  } finally {
    await tmp.delete(recursive: true);
  }
}

/// Lets the user pick a `.winote` file and imports it as a new board.
Future<void> importBoardFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final result = await FilePicker.platform.pickFiles(type: FileType.any);
  final path = result?.files.single.path;
  if (path == null) return;
  try {
    if (!path.toLowerCase().endsWith('.winote')) {
      throw const FormatException('Not a .winote file');
    }
    await ref.read(boardsProvider.notifier).import(path);
  } on Object {
    messenger.showSnackBar(SnackBar(content: Text(l10n.importFailed)));
  }
}
