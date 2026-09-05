import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/daily.dart';
import 'package:makago/goban/goban_view.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/screens/puzzle_screen.dart';
import 'package:makago/screens/quick_play_screen.dart';

import 'fixtures/test_db.dart';

// fixture 555006: black to play, (0,0) is suicide for black and (8,8) for
// white, the correct move is the centre
void main() {
  sqfliteFfiInit();
  late PuzzleRepository repo;
  late UserRepository user;

  setUpAll(() async {
    repo = PuzzleRepository(await openFixtureDb());
  });

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await user.setBoolSetting(UserRepository.settingTapDirect, true);
    await user.setRating(15);
  });

  tearDown(() => user.db.close());

  Future<void> settleReal(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Offset spotAt(WidgetTester tester, {required int col, required int row}) {
    final finder = find.byType(GobanView);
    final view = tester.widget<GobanView>(finder);
    final region = view.board.regionOfInterest();
    final cols = region.right - region.left + 1;
    final rows = region.bottom - region.top + 1;
    final size = tester.getSize(finder);
    final topLeft = tester.getTopLeft(finder);
    final cell = min(size.width / cols, size.height / rows);
    return Offset(
      topLeft.dx + (size.width - cell * cols) / 2 + (col + 0.5) * cell,
      topLeft.dy + (size.height - cell * rows) / 2 + (row + 0.5) * cell,
    );
  }

  testWidgets('browse refuses a suicide move and burns nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PuzzleScreen(repo: repo, user: user, playlist: const [555006]),
      ),
    );
    await settleReal(tester);

    await tester.tapAt(spotAt(tester, col: 0, row: 0));
    await settleReal(tester);
    expect(find.text('Suicide is not allowed'), findsOneWidget);
    final progress = await tester.runAsync(() => user.progressOf(555006));
    expect(progress, isNull);

    // the puzzle is still alive, the centre solves it
    await tester.tapAt(spotAt(tester, col: 4, row: 4));
    await settleReal(tester);
    expect(find.textContaining('Solved'), findsOneWidget);

    // the sandbox opens for white, the black eye stays forbidden
    await tester.tapAt(spotAt(tester, col: 8, row: 8));
    await settleReal(tester);
    final stones = tester
        .widget<GobanView>(find.byType(GobanView))
        .board
        .stones;
    expect(stones.containsKey(const Point(8, 8)), isFalse);
  });

  testWidgets('quick play refuses it too, in game and in the sandbox', (
    tester,
  ) async {
    // the daily screen reads the stored draw, seed it with the fixture
    await tester.runAsync(() async {
      await user.setStringSetting(
        UserRepository.kvDailyDate,
        dayKey(DateTime.now()),
      );
      await user.setStringSetting(
        UserRepository.kvDailyIds,
        '555006,555006,555006',
      );
      await user.setStringSetting(
        UserRepository.kvDailyState,
        'pending,pending,pending',
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: QuickPlayScreen(repo: repo, user: user, dailyIds: const [555006]),
      ),
    );
    await settleReal(tester);

    await tester.tapAt(spotAt(tester, col: 0, row: 0));
    await settleReal(tester);
    expect(find.text('Suicide is not allowed'), findsOneWidget);
    final progress = await tester.runAsync(() => user.progressOf(555006));
    expect(progress, isNull);

    await tester.tapAt(spotAt(tester, col: 4, row: 4));
    await settleReal(tester);
    expect(find.textContaining('Solved'), findsOneWidget);

    await tester.tapAt(spotAt(tester, col: 8, row: 8));
    await settleReal(tester);
    final stones = tester
        .widget<GobanView>(find.byType(GobanView))
        .board
        .stones;
    expect(stones.containsKey(const Point(8, 8)), isFalse);
  });
}
