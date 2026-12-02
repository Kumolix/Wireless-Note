import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Account sync (post-MVP). A real implementation (Firebase Auth +
/// Firestore/Storage with Google sign-in) will replace [NoopSyncService]
/// without touching UI code: screens only depend on this interface.
abstract class SyncService {
  /// Whether a user is signed in and sync is active.
  bool get isSignedIn;

  Future<void> signIn();

  Future<void> signOut();

  /// Pushes the local state of [boardId] to the cloud.
  Future<void> uploadBoard(String boardId);

  /// Pulls remote changes for all boards of the signed-in user.
  Future<void> pullAll();
}

/// MVP implementation: sync is not available, every call is a no-op.
class NoopSyncService implements SyncService {
  const NoopSyncService();

  @override
  bool get isSignedIn => false;

  @override
  Future<void> signIn() async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<void> uploadBoard(String boardId) async {}

  @override
  Future<void> pullAll() async {}
}

final syncServiceProvider = Provider<SyncService>(
  (ref) => const NoopSyncService(),
);
