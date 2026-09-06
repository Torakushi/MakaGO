import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/quick_play.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/main.dart';
import 'package:makago/screens/puzzle_list_screen.dart';
import 'package:makago/screens/settings_screen.dart';

import 'fixtures/test_db.dart';

void main() {
  late PuzzleRepository repo;
  late UserRepository user;

  setUpAll(() async {
    sqfliteFfiInit();
    repo = PuzzleRepository(await openFixtureDb());
  });

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
  });

  tearDown(() => user.db.close());

  test('hide, unhide and unhide all round trip', () async {
    expect(await user.hiddenPuzzles(), isEmpty);

    await user.setPuzzleHidden(19357, true);
    await user.setPuzzleHidden(91331, true);
    expect(await user.hiddenPuzzles(), {19357, 91331});

    await user.setPuzzleHidden(19357, true);
    expect(await user.hiddenPuzzles(), {19357, 91331});

    await user.setPuzzleHidden(19357, false);
    expect(await user.hiddenPuzzles(), {91331});

    await user.unhideAll();
    expect(await user.hiddenPuzzles(), isEmpty);
  });

  test('a stats reset keeps the hidden puzzles', () async {
    await user.setPuzzleHidden(19357, true);
    await user.resetStats();
    expect(await user.hiddenPuzzles(), {19357});
  });

  test('a hidden puzzle is never served', () async {
    final picker = QuickPlayPicker(puzzles: repo, user: user, rng: Random(1));
    expect((await picker.next(15))!.id, 91331);

    await user.setPuzzleHidden(91331, true);
    for (var i = 0; i < 10; i++) {
      final pick = await picker.next(15);
      expect(pick, isNotNull);
      expect(pick!.id, isNot(91331));
    }
  });

  testWidgets('the result button hides the served puzzle', (tester) async {
    // the home daily draw would empty the default pool before ranked starts
    final bigRepo = PuzzleRepository(
      (await tester.runAsync(() => openFixtureDb(extraPool: 14)))!,
    );
    await tester.runAsync(() async {
      await user.setRating(15);
      await user.setBoolSetting(UserRepository.kvMakaIntroduced, true);
      await user.setBoolSetting(UserRepository.kvSpeedupOffered, true);
    });
    await tester.pumpWidget(
      MakaGoApp(repo: bigRepo, user: user, onboarded: true),
    );
    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 80; i++) {
        if (finder.evaluate().isNotEmpty) return;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(finder, findsWidgets);
    }

    await waitFor(find.text('Quick Play'));
    await tester.tap(find.text('Quick Play'));
    await waitFor(find.text('Ranked'));
    await tester.tap(find.text('Ranked'));
    await waitFor(find.byIcon(Icons.flag_outlined));
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await waitFor(find.byIcon(Icons.block));

    await tester.tap(find.byIcon(Icons.block));
    await waitFor(
      find.byWidgetPredicate((w) => w is IconButton && w.isSelected == true),
    );
    expect(await tester.runAsync(() => user.hiddenPuzzles()), hasLength(1));
  });

  testWidgets('settings counts the hidden puzzles and brings them back', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await user.setPuzzleHidden(19357, true);
      await user.setPuzzleHidden(91331, true);
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsScreen(repo: repo, user: user),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    final tile = find.text('Hidden puzzles');
    await tester.scrollUntilVisible(tile, 200);
    await tester.pump();
    expect(find.textContaining('2 puzzles out of'), findsOneWidget);

    // cancel first, nothing moves
    await tester.tap(tile);
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(await tester.runAsync(() => user.hiddenPuzzles()), hasLength(2));

    await tester.tap(tile);
    await tester.pump();
    await tester.tap(find.text('Show them again'));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(await tester.runAsync(() => user.hiddenPuzzles()), isEmpty);
    expect(find.text('None'), findsOneWidget);
  });

  group('puzzle list', () {
    Future<void> settleReal(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> pumpList(WidgetTester tester) async {
      final collections = await tester.runAsync(() => repo.collections());
      final collection = collections!.firstWhere(
        (c) => c.name.contains('2021vs'),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: PuzzleListScreen(
            repo: repo,
            user: user,
            collection: collection,
          ),
        ),
      );
      await settleReal(tester);
    }

    testWidgets('a hidden puzzle leaves the list, the toggle brings it back', (
      tester,
    ) async {
      await pumpList(tester);
      final rows = find.byType(ListTile).evaluate().length;
      expect(find.byIcon(Icons.block), findsNothing);

      await tester.runAsync(() => user.setPuzzleHidden(19357, true));
      // a re-pump reuses the State, initState needs a blank tree in between
      await tester.pumpWidget(const SizedBox());
      await pumpList(tester);
      expect(find.byType(ListTile).evaluate().length, rows - 1);

      // the appbar toggle shows it again, greyed, with its unhide button
      await tester.tap(find.byIcon(Icons.block));
      await settleReal(tester);
      expect(find.byType(ListTile).evaluate().length, rows);

      final unhide = find.descendant(
        of: find.byType(ListTile),
        matching: find.byIcon(Icons.block),
      );
      await tester.tap(unhide);
      await settleReal(tester);
      expect(await tester.runAsync(() => user.hiddenPuzzles()), isEmpty);
    });
  });
}
