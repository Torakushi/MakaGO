import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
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

  Future<void> giveUpSession(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await waitFor(tester, find.byIcon(Icons.flag_outlined));
      await tester.tap(find.byIcon(Icons.flag_outlined));
      await waitFor(tester, find.byIcon(Icons.arrow_forward));
      await tester.tap(find.byIcon(Icons.arrow_forward));
      await settleReal(tester);
    }
    await waitFor(tester, find.text('Session done!'));
  }

  testWidgets('the speedup offer comes at the end of the first session', (
    tester,
  ) async {
    await startRanked(tester);
    expect(find.text('Play faster?'), findsNothing);

    await giveUpSession(tester);

    expect(find.text('Session done!'), findsOneWidget);
    await waitFor(tester, find.text('Play faster?'));

    await tester.tap(find.text('Turn both on'));
    await settleReal(tester);

    final autoNext = await tester.runAsync(
      () => user.boolSetting(UserRepository.settingAutoNext, fallback: false),
    );
    final tapDirect = await tester.runAsync(
      () => user.boolSetting(UserRepository.settingTapDirect, fallback: false),
    );
    expect(autoNext, isTrue);
    expect(tapDirect, isTrue);
  });

  testWidgets('declining the offer changes nothing and it never comes back', (
    tester,
  ) async {
    await startRanked(tester);
    await giveUpSession(tester);
    await waitFor(tester, find.text('Keep as is'));
    await tester.tap(find.text('Keep as is'));
    await settleReal(tester);

    final autoNext = await tester.runAsync(
      () => user.boolSetting(UserRepository.settingAutoNext, fallback: false),
    );
    expect(autoNext, isFalse);

    await waitFor(tester, find.text('Play again'));
    await tester.tap(find.text('Play again'));
    await waitFor(tester, find.byIcon(Icons.flag_outlined));
    await giveUpSession(tester);
    expect(find.text('Session done!'), findsOneWidget);
    expect(find.text('Play faster?'), findsNothing);
  });
}
