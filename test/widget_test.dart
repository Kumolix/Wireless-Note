import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wireless_note/app.dart';
import 'package:wireless_note/core/settings.dart';
import 'package:wireless_note/data/models.dart';
import 'package:wireless_note/features/home/boards_controller.dart';

class _FakeBoards extends BoardsController {
  _FakeBoards(this.initial);

  final List<Board> initial;

  @override
  Future<List<Board>> build() async => initial;
}

Future<void> _pump(WidgetTester tester, List<Board> boards) async {
  SharedPreferences.setMockInitialValues({'locale': 'en'});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        boardsProvider.overrideWith(() => _FakeBoards(boards)),
      ],
      child: const WirelessNoteApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty home screen shows title, settings and add button',
      (tester) async {
    await _pump(tester, const []);
    expect(find.text('Wireless Note'), findsOneWidget);
    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    expect(find.text('No boards yet. Tap + to create one.'), findsOneWidget);
  });

  testWidgets('boards are listed as cards', (tester) async {
    final now = DateTime(2026, 12, 1);
    await _pump(tester, [
      Board(id: 'a', name: 'Alpha', createdAt: now, updatedAt: now),
      Board(id: 'b', name: 'Beta', createdAt: now, updatedAt: now),
    ]);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
  });

  test('grid columns and rows follow window width', () {
    expect(boardGridColumns(390), 2);
    expect(boardGridRows(2), 6);
    expect(boardGridColumns(1000), 4);
    expect(boardGridRows(4), 2);
    expect(boardGridColumns(1400), 6);
    expect(boardGridColumns(1920), 6);
    expect(boardGridRows(6), 2);
  });
}
