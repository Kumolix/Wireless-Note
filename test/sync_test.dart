import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wireless_note/sync/sync_service.dart';

void main() {
  test('default sync service is a signed-out no-op', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final sync = container.read(syncServiceProvider);
    expect(sync.isSignedIn, isFalse);
    await sync.signIn();
    await sync.uploadBoard('x');
    await sync.pullAll();
    expect(sync.isSignedIn, isFalse);
  });
}
