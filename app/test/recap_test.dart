import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
import 'package:makago/goban/goban_view.dart';
import 'package:makago/main.dart';

import 'fixtures/test_db.dart';

// a whole session of ten needs a bigger pool than the other tests
void main() {
  late PuzzleRepository repo;
  late UserRepository user;

  setUpAll(() async {
    repo = PuzzleRepository(await openFixtureDb(extraPool: 14));
  });

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
  });

  tearDown(() => user.db.close());

  // a fixed number of pumps loses the race when the machine is busy:
  // wait for the widget itself
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 80; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(finder, findsWidgets);
  }

  Future<void> settleReal(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> startRanked(WidgetTester tester) async {
    await tester.runAsync(() async {
      await user.setRating(15);
      await user.setBoolSetting(UserRepository.kvMakaIntroduced, true);
    });
    await tester.pumpWidget(MakaGoApp(repo: repo, user: user, onboarded: true));
    await waitFor(tester, find.text('Quick Play'));
    await tester.tap(find.text('Quick Play'));
    await waitFor(tester, find.text('Ranked'));
    await tester.tap(find.text('Ranked'));
    await waitFor(tester, find.byIcon(Icons.flag_outlined));
  }

  testWidgets('the result shows the puzzle name', (tester) async {
    await startRanked(tester);
    // the picker serves a random puzzle, its name line is not up yet
    expect(find.textContaining('  \u00b7  '), findsNothing);

    await tester.tap(find.byIcon(Icons.flag_outlined));
    await waitFor(tester, find.textContaining('Wrong'));
    await waitFor(tester, find.textContaining('  \u00b7  '));
    final attempts = await tester.runAsync(() => user.allAttempts());
    final served = await tester.runAsync(
      () => repo.puzzle(attempts!.single['puzzle_id'] as int),
    );
    expect(find.textContaining(served!.name), findsOneWidget);
  });

  testWidgets('the recap lists the played puzzles and reopens one in browse', (
    tester,
  ) async {
    await startRanked(tester);
    for (var i = 0; i < 10; i++) {
      await waitFor(tester, find.byIcon(Icons.flag_outlined));
      await tester.tap(find.byIcon(Icons.flag_outlined));
      await waitFor(tester, find.byIcon(Icons.arrow_forward));
      await tester.tap(find.byIcon(Icons.arrow_forward));
      await settleReal(tester);
    }
    await waitFor(tester, find.text('Session done!'));
    // the first session ends under the speedup offer, close it
    await waitFor(tester, find.text('Keep as is'));
    await tester.tap(find.text('Keep as is'));
    await settleReal(tester);

    // every attempt was a give up, the rows carry the failed mark
    expect(find.byIcon(Icons.cancel), findsWidgets);
    expect(find.textContaining('Simple capture'), findsWidgets);

    await tester.tap(find.byType(ListTile).first);
    await settleReal(tester);
    expect(find.byType(GobanView), findsOneWidget);
    // browse mode: the app bar names the puzzle
    expect(find.textContaining('Simple capture'), findsWidgets);

    await tester.binding.handlePopRoute();
    await settleReal(tester);
    expect(find.text('Session done!'), findsOneWidget);
  });
}
