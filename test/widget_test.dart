import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wireless_note/app.dart';
import 'package:wireless_note/core/settings.dart';

void main() {
  testWidgets('home screen shows title and add button', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'en'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const WirelessNoteApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Wireless Note'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
  });
}
