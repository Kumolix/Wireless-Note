import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'board_repository.dart';
import 'winote_codec.dart';

/// Must be overridden in `main()` with a repository rooted at the app folder.
final boardRepositoryProvider = Provider<BoardRepository>(
  (ref) => throw UnimplementedError('boardRepositoryProvider not overridden'),
);

final winoteCodecProvider = Provider<WinoteCodec>(
  (ref) => WinoteCodec(ref.watch(boardRepositoryProvider)),
);
