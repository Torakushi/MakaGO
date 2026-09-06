import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/language.dart';
import 'package:makago/domain/lexicon.dart';
import 'package:makago/goban/goban_view.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/main.dart';
import 'package:makago/goban/board.dart';
import 'package:makago/screens/free_board_screen.dart';
import 'package:makago/screens/puzzle_screen.dart';
import 'package:makago/widgets/mascot.dart';

import 'fixtures/test_db.dart';

void main() {
  late PuzzleRepository repo;
  late UserRepository user;

  setUpAll(() async {
    repo = PuzzleRepository(await openFixtureDb(extraRanked: true));
  });

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
  });

  tearDown(() {
    appLocale.value = null;
    return user.db.close();
  });

  Future<void> settleReal(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpApp(WidgetTester tester, {bool onboarded = true}) async {
    if (onboarded) {
      await tester.runAsync(() async {
        await user.setRating(15);
        await user.setBoolSetting(UserRepository.kvMakaIntroduced, true);
      });
    }
    await tester.pumpWidget(
      MakaGoApp(repo: repo, user: user, onboarded: onboarded),
    );
    await settleReal(tester);
  }

  Future<void> openFirstPuzzle(WidgetTester tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.tap(find.textContaining('2021vs'));
    await settleReal(tester);
    await tester.tap(find.textContaining('No'));
    await settleReal(tester);
  }

  Offset emptySpot(WidgetTester tester, {int col = 0, int row = 0}) {
    final finder = find.byType(GobanView);
    final view = tester.widget<GobanView>(finder);
    var region = view.board.regionOfInterest();
    // the view widens the region the same way, keep both in step
    for (final p in [...view.nextMoves, ...view.marks.map((m) => m.point)]) {
      region = (
        left: min(region.left, p.x),
        top: min(region.top, p.y),
        right: max(region.right, min(view.board.width - 1, p.x)),
        bottom: max(region.bottom, min(view.board.height - 1, p.y)),
      );
    }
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

  // picks the first empty point of the shown region
  Offset freeSpot(WidgetTester tester) {
    final board = tester.widget<GobanView>(find.byType(GobanView)).board;
    final region = board.regionOfInterest();
    for (var y = region.top; y <= region.bottom; y++) {
      for (var x = region.left; x <= region.right; x++) {
        if (!board.stones.containsKey(Point(x, y))) {
          return emptySpot(tester, col: x - region.left, row: y - region.top);
        }
      }
    }
    throw StateError('the region is full');
  }

  testWidgets('first launch shows the onboarding, picking a level lands home', (
    tester,
  ) async {
    await pumpApp(tester, onboarded: false);
    expect(find.text('How strong are you at Go?'), findsOneWidget);

    await tester.tap(find.text('Casual (15k)'));
    await settleReal(tester);

    expect(find.text('Quick Play'), findsOneWidget);
    expect(find.text('~15k'), findsOneWidget);
  });

  testWidgets('home shows the rating and the three entries', (tester) async {
    await pumpApp(tester);
    expect(find.text('~15k'), findsOneWidget);
    expect(find.text('Quick Play'), findsOneWidget);
    expect(find.text('Collections'), findsOneWidget);
    expect(find.text('Learn'), findsOneWidget);
  });

  testWidgets('learn lists the tutorials with a progress badge', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Learn'));
    await settleReal(tester);

    expect(find.text('Capturing Stones'), findsOneWidget);
    // one badge per tutorial collection in the fixture
    expect(find.text('0/1 solved'), findsNWidgets(3));

    await tester.tap(find.text('Capturing Stones'));
    await settleReal(tester);
    expect(find.text('Capture in atari'), findsOneWidget);
  });

  testWidgets('browse down to a puzzle shows the goban', (tester) async {
    await openFirstPuzzle(tester);
    expect(find.byType(GobanView), findsOneWidget);
    expect(find.text('White to play'), findsOneWidget);
  });

  testWidgets('solving in browse records progress without touching rating', (
    tester,
  ) async {
    await openFirstPuzzle(tester);

    final target = emptySpot(tester);
    await tester.tapAt(target);
    await tester.pump();
    await tester.tapAt(target);
    await settleReal(tester);

    expect(find.text('Solved! Explore or move on'), findsOneWidget);
    final progress = await tester.runAsync(() => user.progressOf(19357));
    expect(progress!.status, ProgressStatus.solved);
    expect(await tester.runAsync(() => user.rating()), 15);
  });

  testWidgets('a solved puzzle becomes a sandbox too', (tester) async {
    await openFirstPuzzle(tester);

    final target = emptySpot(tester);
    await tester.tapAt(target);
    await tester.pump();
    await tester.tapAt(target);
    await settleReal(tester);
    expect(find.text('Solved! Explore or move on'), findsOneWidget);

    int stones() =>
        tester.widget<GobanView>(find.byType(GobanView)).board.stones.length;
    final before = stones();
    final spot = freeSpot(tester);
    await tester.tapAt(spot);
    await tester.pump();
    await tester.tapAt(spot);
    await settleReal(tester);
    expect(stones(), before + 1);

    await tester.tap(find.byIcon(Icons.undo));
    await settleReal(tester);
    expect(stones(), before);
  });

  testWidgets('a guided puzzle only accepts the shown moves', (tester) async {
    await tester.runAsync(() => user.setRating(15));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PuzzleScreen(
          repo: repo,
          user: user,
          playlist: const [555003],
          mode: AttemptMode.browse,
        ),
      ),
    );
    await settleReal(tester);

    int stones() =>
        tester.widget<GobanView>(find.byType(GobanView)).board.stones.length;
    expect(stones(), 0);

    // two taps to confirm, still nothing off the shown moves
    final off = emptySpot(tester, col: 1, row: 1);
    await tester.tapAt(off);
    await tester.pump();
    await tester.tapAt(off);
    await settleReal(tester);
    expect(stones(), 0);

    // the shown move plays, no auto reply
    final on = emptySpot(tester, col: 2, row: 2);
    await tester.tapAt(on);
    await tester.pump();
    await tester.tapAt(on);
    await settleReal(tester);
    expect(stones(), 1);
    expect(find.text('White to play'), findsOneWidget);
  });

  testWidgets('the notes panel shows the current move, undo brings the last '
      'one back', (tester) async {
    await tester.runAsync(() => user.setRating(15));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PuzzleScreen(
          repo: repo,
          user: user,
          playlist: const [555003],
          mode: AttemptMode.browse,
        ),
      ),
    );
    await settleReal(tester);

    Future<void> play(int col, int row) async {
      final at = emptySpot(tester, col: col, row: row);
      await tester.tapAt(at);
      await tester.pump();
      await tester.tapAt(at);
      await settleReal(tester);
    }

    await play(2, 2);
    expect(find.text('Take the corner'), findsOneWidget);

    await play(6, 6);
    expect(find.text('White answers'), findsOneWidget);
    expect(find.text('Take the corner'), findsNothing);

    await play(6, 2);
    expect(find.text('Joseki done'), findsOneWidget);
    expect(find.text('White answers'), findsNothing);

    // the solve opened the sandbox, an exploring stone has no note of its own
    await play(0, 8);
    expect(find.text('Joseki done'), findsNothing);

    await tester.tap(find.byIcon(Icons.undo));
    await settleReal(tester);
    expect(find.text('Joseki done'), findsOneWidget);
  });

  testWidgets('maka introduces herself once to existing users', (tester) async {
    await tester.runAsync(() => user.setRating(15));
    await tester.pumpWidget(MakaGoApp(repo: repo, user: user, onboarded: true));
    await settleReal(tester);

    expect(find.text("Woof! I'm Maka, your Go tutor."), findsOneWidget);
    await tester.tap(find.text("Let's go!"));
    await settleReal(tester);
    expect(find.text("Woof! I'm Maka, your Go tutor."), findsNothing);

    final done = await tester.runAsync(
      () => user.boolSetting(UserRepository.kvMakaIntroduced, fallback: false),
    );
    expect(done, isTrue);
  });

  testWidgets('maka reacts when a puzzle is solved', (tester) async {
    await openFirstPuzzle(tester);
    final target = emptySpot(tester);
    await tester.tapAt(target);
    await tester.pump();
    await tester.tapAt(target);
    await settleReal(tester);

    expect(find.text('Solved! Explore or move on'), findsOneWidget);
    expect(find.byType(MascotAvatar), findsOneWidget);
  });

  testWidgets('maka can be turned off', (tester) async {
    await tester.runAsync(
      () => user.setBoolSetting(UserRepository.settingShowMascot, false),
    );
    await openFirstPuzzle(tester);
    final target = emptySpot(tester);
    await tester.tapAt(target);
    await tester.pump();
    await tester.tapAt(target);
    await settleReal(tester);

    expect(find.text('Solved! Explore or move on'), findsOneWidget);
    expect(find.byType(MascotAvatar), findsNothing);
  });

  testWidgets('collections search filters the list', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    expect(find.textContaining('2021vs'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'no such collection');
    await settleReal(tester);
    expect(find.textContaining('2021vs'), findsNothing);
  });

  testWidgets('settings toggles persist in the user db', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await settleReal(tester);

    expect(find.text('Auto next in Quick Play'), findsOneWidget);
    await tester.tap(find.text('Direct stone placement'));
    await settleReal(tester);

    final direct = await tester.runAsync(
      () => user.boolSetting(UserRepository.settingTapDirect, fallback: false),
    );
    expect(direct, isTrue);

    await tester.tap(find.text('Hide puzzle texts'));
    await settleReal(tester);
    final hide = await tester.runAsync(
      () => user.boolSetting(UserRepository.settingHideNotes, fallback: false),
    );
    expect(hide, isTrue);
  });

  testWidgets('hide puzzle texts folds browse but never learn', (tester) async {
    await tester.runAsync(
      () => user.setBoolSetting(UserRepository.settingHideNotes, true),
    );
    await openFirstPuzzle(tester);
    expect(find.text('Puzzle text'), findsOneWidget);
    expect(find.textContaining('kill black'), findsNothing);

    // unfolding is one tap, on the spot
    await tester.tap(find.text('Puzzle text'));
    await settleReal(tester);
    expect(find.textContaining('kill black'), findsOneWidget);

    // the tutorials teach through their texts, the setting leaves them alone
    for (var i = 0; i < 3; i++) {
      await tester.binding.handlePopRoute();
      await settleReal(tester);
    }
    await tester.tap(find.text('Learn'));
    await settleReal(tester);
    await tester.tap(find.textContaining('Capturing Stones').first);
    await settleReal(tester);
    await tester.tap(find.text('Capture in atari').first);
    await settleReal(tester);
    expect(find.text('Puzzle text'), findsNothing);
    expect(find.textContaining('one liberty'), findsOneWidget);
  });

  testWidgets('direct placement plays with a single tap', (tester) async {
    await tester.runAsync(() async {
      await user.setBoolSetting(UserRepository.settingTapDirect, true);
      await user.setBoolSetting(UserRepository.kvFreeIntroSeen, true);
    });
    await openFirstPuzzle(tester);

    await tester.tapAt(emptySpot(tester));
    await settleReal(tester);

    expect(find.text('Solved! Explore or move on'), findsOneWidget);
  });

  testWidgets('quick play ranked plays a session puzzle and moves the rating', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Quick Play'));
    await settleReal(tester);

    expect(find.text('Ranked'), findsOneWidget);
    await tester.tap(find.text('Ranked'));
    await settleReal(tester);

    expect(find.textContaining('1/10'), findsOneWidget);
    expect(find.byType(GobanView), findsOneWidget);

    await tester.tap(find.byIcon(Icons.flag_outlined));
    await settleReal(tester);

    expect(find.textContaining('Wrong'), findsOneWidget);
    final rating = await tester.runAsync(() => user.rating());
    expect(rating, lessThan(15));

    final attempts = await tester.runAsync(() => user.db.query('attempts'));
    expect(attempts!.single['mode'], 'ranked');
    expect(attempts.single['duration_ms'], isNotNull);
  });

  testWidgets('stats screen shows the played games', (tester) async {
    await tester.runAsync(
      () => user.recordAttempt(
        19357,
        solved: true,
        mode: AttemptMode.ranked,
        durationMs: 30000,
        ratingAfter: 15.3,
      ),
    );
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.show_chart));
    await settleReal(tester);

    expect(find.text('1'), findsOneWidget);
    expect(find.text('attempts'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('30k-20k'), findsOneWidget);
    expect(find.text('30s'), findsNWidgets(2));
  });

  testWidgets('a failed puzzle becomes a sandbox with one-stone undo', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Quick Play'));
    await settleReal(tester);
    await tester.tap(find.text('Ranked'));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await settleReal(tester);
    expect(find.textContaining('Wrong'), findsOneWidget);

    int stones() =>
        tester.widget<GobanView>(find.byType(GobanView)).board.stones.length;
    final before = stones();
    final spot = emptySpot(tester);
    await tester.tapAt(spot);
    await tester.pump();
    await tester.tapAt(spot);
    await settleReal(tester);
    expect(stones(), before + 1);

    await tester.tap(find.byIcon(Icons.undo));
    await settleReal(tester);
    expect(stones(), before);
  });

  testWidgets('free board plays a stone, passes twice and scores', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await user.setBoolSetting(UserRepository.settingTapDirect, true);
      await user.setBoolSetting(UserRepository.kvFreeIntroSeen, true);
    });
    await pumpApp(tester);
    // the daily card pushed this button below the test viewport
    await tester.ensureVisible(find.text('Free board'));
    await tester.tap(find.text('Free board'));
    await settleReal(tester);

    await tester.tap(find.text('9×9'));
    await tester.pump();
    await tester.tap(find.text('Start'));
    await settleReal(tester);
    expect(find.text('Black to play'), findsOneWidget);

    final goban = find.byType(GobanView);
    final size = tester.getSize(goban);
    final topLeft = tester.getTopLeft(goban);
    final cell = size.width / 9;
    // one black stone in the center
    await tester.tapAt(topLeft + Offset(cell * 4.5, cell * 4.5));
    await settleReal(tester);
    expect(find.text('White to play'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.skip_next));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.skip_next));
    await settleReal(tester);

    // one black stone, empty board otherwise: all territory is black
    expect(find.textContaining('Game over'), findsOneWidget);
    expect(find.text('Black 81 • White 7.5'), findsOneWidget);
    expect(find.text('Black wins by 73.5'), findsOneWidget);
  });

  testWidgets('the about screen carries the attribution the licence needs', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await settleReal(tester);
    while (find.text('About').evaluate().isEmpty) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await settleReal(tester);
    }
    await tester.ensureVisible(find.text('About'));
    await settleReal(tester);
    await tester.tap(find.text('About'));
    await settleReal(tester);

    expect(find.text('Based on MakaGO by Torakushi'), findsOneWidget);
    expect(find.text('https://github.com/Torakushi/MakaGO'), findsOneWidget);
    expect(find.textContaining('GPL-3.0-only'), findsOneWidget);
    expect(find.textContaining('CC BY-NC-SA 4.0'), findsOneWidget);
    expect(find.textContaining('claims no rights'), findsOneWidget);
    expect(find.text('Third party licences'), findsOneWidget);
  });

  testWidgets('the display sheet swaps the puzzle language mid game', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Learn'));
    await settleReal(tester);
    await tester.tap(find.text('Capturing Stones'));
    await settleReal(tester);
    await tester.tap(find.text('Capture in atari'));
    await settleReal(tester);
    expect(find.text('The white stone has one liberty left.'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.tune));
    await settleReal(tester);
    await tester.tap(find.text('Same as app'));
    await settleReal(tester);
    await tester.tap(find.text('Français').last);
    await settleReal(tester);
    // close the sheet by tapping its barrier
    await tester.tapAt(const Offset(200, 40));
    await settleReal(tester);

    expect(
      find.text("La pierre blanche n'a plus qu'une liberté."),
      findsOneWidget,
    );
  });

  testWidgets('the type filter also narrows the recommended row', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    expect(find.textContaining('Recommended for you'), findsOneWidget);
    // once in the recommended band, and no longer repeated below it
    expect(find.text('Popular tesuji set'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.tune));
    await settleReal(tester);
    await tester.tap(find.text('Joseki'));
    await settleReal(tester);
    await tester.tapAt(const Offset(20, 20)); // close the sheet
    await settleReal(tester);

    expect(find.textContaining('Recommended for you'), findsNothing);
    expect(find.text('Popular tesuji set'), findsNothing);
    expect(find.textContaining("Alex's Basic Shapes"), findsOneWidget);
  });

  testWidgets('the zoomed free board still plays under the finger', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await user.setBoolSetting(UserRepository.settingTapDirect, true);
      await user.setBoolSetting(UserRepository.kvFreeIntroSeen, true);
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(user: user),
      ),
    );
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);

    final goban = find.byType(GobanView);
    final before = tester.getRect(goban);
    final centre = before.center;

    final left = await tester.startGesture(centre - const Offset(24, 0));
    final right = await tester.startGesture(centre + const Offset(24, 0));
    for (var i = 0; i < 10; i++) {
      await left.moveBy(const Offset(-8, 0));
      await right.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await left.up();
    await right.up();
    await tester.pumpAndSettle();

    expect(tester.getRect(goban).width, greaterThan(before.width * 1.5));

    // the pinch keeps its focal point, so the centre is still tengen
    await tester.tapAt(centre);
    await settleReal(tester);
    final stones = tester.widget<GobanView>(goban).board.stones;
    expect(stones, {const Point(9, 9): Stone.black});

    await tester.tap(find.byIcon(Icons.zoom_out_map));
    await settleReal(tester);
    expect(tester.getRect(goban).width, before.width);
    expect(find.byIcon(Icons.zoom_out_map), findsNothing);
  });
  testWidgets('home shows the three dailies of the day', (tester) async {
    await pumpApp(tester);
    expect(find.text('Daily puzzles'), findsOneWidget);
    expect(find.byType(GobanView), findsNWidgets(3));
  });

  testWidgets('failing a daily marks its slot and moves the rating', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byType(GobanView).first);
    await settleReal(tester);

    expect(find.text('Daily puzzles • ~15k'), findsOneWidget);
    expect(find.textContaining('1/3'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await settleReal(tester);
    expect(find.textContaining('Wrong'), findsOneWidget);

    await tester.pageBack();
    await settleReal(tester);
    expect(find.byIcon(Icons.close), findsOneWidget);
    final rating = await tester.runAsync(() => user.rating());
    expect(rating, lessThan(15));
  });

  testWidgets('leaving a daily mid solve burns the attempt', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byType(GobanView).first);
    await settleReal(tester);
    expect(find.textContaining('1/3'), findsOneWidget);

    // the android back button asks first, the slot is at stake
    await tester.binding.handlePopRoute();
    await settleReal(tester);
    expect(find.text('Leave this one?'), findsOneWidget);
    await tester.tap(find.text('Leave'));
    await settleReal(tester);

    expect(find.text('Daily puzzles'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    final rating = await tester.runAsync(() => user.rating());
    expect(rating, lessThan(15));
  });

  testWidgets('an empty search says so instead of showing a blank page', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.enterText(find.byType(TextField), 'zzzzz');
    await settleReal(tester);

    expect(find.textContaining('No collection matches'), findsOneWidget);
  });

  testWidgets('favorites only explains itself when there is no favorite', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    // the rows carry the same icon, aim at the app bar toggle
    await tester.tap(find.byTooltip('Favorites only'));
    await settleReal(tester);

    expect(find.textContaining('No favorite yet'), findsOneWidget);
  });

  testWidgets('the filter sliders show their range without being touched', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await settleReal(tester);

    // the whole range at rest: weakest to strongest, and both star bounds
    expect(find.text('30k \u2192 9d'), findsOneWidget);
    expect(find.text('★ 3.0 \u2192 ★ 5.0'), findsOneWidget);
  });

  testWidgets('the sort menu ticks the sort in use', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.sort));
    await settleReal(tester);

    expect(find.byIcon(Icons.check), findsOneWidget);
    await tester.tap(find.text('Easiest first'));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.sort));
    await settleReal(tester);
    final ticked = tester.widget<Semantics>(
      find
          .ancestor(
            of: find.text('Easiest first'),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(ticked.properties.selected, isTrue);
  });

  testWidgets('showing the solution stops calling it wrong', (tester) async {
    await openFirstPuzzle(tester);
    // play away from the corner to fail
    final wrong = emptySpot(tester, col: 2, row: 2);
    await tester.tapAt(wrong);
    await tester.pump();
    await tester.tapAt(wrong);
    await settleReal(tester);
    expect(find.textContaining('Wrong'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Here is the solution'), findsOneWidget);
    expect(find.textContaining('Wrong'), findsNothing);

    await tester.tap(find.byIcon(Icons.replay));
    await settleReal(tester);
    expect(find.text('Here is the solution'), findsNothing);
  });

  Future<void> pumpFreeBoard(WidgetTester tester) async {
    await tester.runAsync(
      () => user.setBoolSetting(UserRepository.kvFreeIntroSeen, true),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(user: user),
      ),
    );
    await settleReal(tester);
  }

  testWidgets(
    'the free board hides the estimate until both colours are there',
    (tester) async {
      await pumpFreeBoard(tester);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await settleReal(tester);

      // an empty board counts entirely for one side, which says nothing
      expect(find.textContaining('Estimate'), findsNothing);
      for (var i = 0; i < 2; i++) {
        final spot = freeSpot(tester);
        await tester.tapAt(spot);
        await tester.pump();
        await tester.tapAt(spot);
        await settleReal(tester);
        expect(
          find.textContaining('Estimate'),
          i == 0 ? findsNothing : findsOneWidget,
        );
      }
    },
  );

  testWidgets('the free board remembers the last setup', (tester) async {
    await pumpFreeBoard(tester);
    await tester.tap(find.byTooltip('Less komi'));
    await settleReal(tester);
    await tester.tap(find.byTooltip('Less komi'));
    await settleReal(tester);
    expect(find.text('Komi: 6.5'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);
    expect(find.textContaining('Komi 6.5'), findsOneWidget);

    // a brand new screen must come back on the same setup. the blank pump
    // forces a fresh state, otherwise flutter reuses the old one
    await tester.pumpWidget(const SizedBox());
    await pumpFreeBoard(tester);
    expect(find.text('Komi: 6.5'), findsOneWidget);
  });

  testWidgets('the lexicon says when nothing matches', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Go lexicon'));
    await settleReal(tester);
    await tester.enterText(find.byType(TextField), 'zzzzz');
    await settleReal(tester);

    expect(find.textContaining('No term matches'), findsOneWidget);
  });

  testWidgets('an english gloss in brackets links in a puzzle text', (
    tester,
  ) async {
    final terms = await tester.runAsync(() => loadLexicon('en'));
    final shicho = terms!.firstWhere((e) => e.id == 'shicho');
    // the name is "Shicho (ladder)", so both words must be spellings
    expect(shicho.spellings, contains('ladder'));
    expect(shicho.spellings, contains('shicho'));
    final nobi = terms.firstWhere((e) => e.id == 'nobi');
    expect(nobi.spellings, contains('extension'));
    final semeai = terms.firstWhere((e) => e.id == 'semeai');
    expect(semeai.spellings, contains('capturing race'));
  });

  testWidgets('the basics have their own lexicon entries', (tester) async {
    final terms = await tester.runAsync(() => loadLexicon('en'));
    final ids = terms!.map((e) => e.id).toSet();
    for (final want in [
      'liberty',
      'capture',
      'group',
      'eye',
      'false_eye',
      'cut',
      'connection',
    ]) {
      expect(ids, contains(want), reason: 'missing lexicon entry $want');
    }
    // a beginner reading tutorial one must be able to tap the key word
    final liberty = terms.firstWhere((e) => e.id == 'liberty');
    expect(liberty.spellings, contains('liberties'));
    expect(liberty.diagram, isNotNull);
  });

  testWidgets('the last puzzle of a list says the list is over', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.tap(find.textContaining("Alex's Basic Shapes").first);
    await settleReal(tester);
    // ordered by id, the last row is the last simple capture
    await tester.tap(find.text('Simple capture 16'));
    await settleReal(tester);

    final spot = emptySpot(tester, col: 2, row: 3);
    await tester.tapAt(spot);
    await tester.pump();
    await tester.tapAt(spot);
    await settleReal(tester);

    expect(find.text('That was the last one'), findsOneWidget);
    expect(find.textContaining('solved'), findsOneWidget);
    await tester.tap(find.text('Stay here'));
    await settleReal(tester);
    expect(find.byType(GobanView), findsOneWidget);
  });

  testWidgets('a tutorial puzzle does not show a rank', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Learn'));
    await settleReal(tester);
    await tester.tap(find.textContaining('Capturing Stones').first);
    await settleReal(tester);

    // every tutorial puzzle is 30k, the label is noise
    expect(find.textContaining('30k'), findsNothing);
    await tester.tap(find.text('Capture in atari').first);
    await settleReal(tester);
    // the app bar would read "Capture in atari • 30k" otherwise
    expect(find.textContaining('•'), findsNothing);
  });

  testWidgets('the list says how many collections match', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    String countLine() => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>()
        .firstWhere((t) => RegExp(r'^\d+ collections?$').hasMatch(t));

    final all = countLine();

    await tester.enterText(find.byType(TextField), 'tesuji');
    await settleReal(tester);
    expect(countLine(), isNot(all));

    // one match must not read "1 collections"
    await tester.enterText(find.byType(TextField), 'Popular tesuji set');
    await settleReal(tester);
    expect(countLine(), '1 collection');
  });

  testWidgets('the not finished filter hides a collection with nothing left', (
    tester,
  ) async {
    // mark every puzzle of one collection solved: really finished
    final done = await tester.runAsync(() async {
      final all = await repo.collections();
      // this one declares as many puzzles as the fixture really inserts
      final target = all.firstWhere(
        (c) => c.name.contains('Popular tesuji set'),
      );
      for (final p in await repo.puzzlesOf(target.id)) {
        await user.recordAttempt(p.id, solved: true);
      }
      return target;
    });

    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.enterText(find.byType(TextField), 'tesuji set');
    await settleReal(tester);
    expect(find.textContaining(done!.name), findsWidgets);

    await tester.tap(find.byIcon(Icons.tune));
    await settleReal(tester);
    await tester.tap(find.text('Not finished yet'));
    await settleReal(tester);
    // tap the barrier above the sheet to close it
    await tester.tapAt(const Offset(20, 20));
    await settleReal(tester);

    // the row is gone, and the empty state proves the list is empty, since
    // the search field itself still holds the typed text
    expect(find.byType(ListTile), findsNothing);
    expect(find.textContaining('No collection matches'), findsOneWidget);
  });

  testWidgets('the search field lets go after a sort is picked', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.tap(find.byType(TextField));
    await settleReal(tester);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);

    await tester.tap(find.byIcon(Icons.sort));
    await settleReal(tester);
    await tester.tap(find.text('Most popular'));
    await settleReal(tester);

    // the closing menu hands focus back and the keyboard would come with it
    expect(field.focusNode!.hasFocus, isFalse);
  });

  testWidgets('a collection shows how many of its puzzles are solved', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.tap(find.textContaining('2021vs'));
    await settleReal(tester);

    // nothing solved yet, and the header says so
    expect(find.byIcon(Icons.check_circle), findsNothing);
    final header = tester.widget<Text>(find.textContaining('solved'));
    expect(header.data, startsWith('0/'));
    expect(header.data, endsWith(' solved'));
  });

  testWidgets('solving a puzzle ticks its row in the collection', (
    tester,
  ) async {
    await openFirstPuzzle(tester);
    // the corner solves this one
    final spot = emptySpot(tester, col: 0, row: 0);
    await tester.tapAt(spot);
    await tester.pump();
    await tester.tapAt(spot);
    await settleReal(tester);
    expect(find.textContaining('Solved'), findsOneWidget);

    await tester.pageBack();
    await settleReal(tester);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.textContaining('1/'), findsOneWidget);
  });

  testWidgets('the list ticks every puzzle solved through the next button', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.tap(find.textContaining("Alex's").first);
    await settleReal(tester);
    await tester.tap(find.text('Simple capture 6'));
    await settleReal(tester);

    Future<void> solve() async {
      final spot = emptySpot(tester, col: 2, row: 3);
      await tester.tapAt(spot);
      await tester.pump();
      await tester.tapAt(spot);
      await settleReal(tester);
      expect(find.textContaining('Solved'), findsOneWidget);
    }

    // next replaces the route, the await in the list resolved long ago
    await solve();
    await tester.tap(find.byIcon(Icons.arrow_forward));
    await settleReal(tester);
    // the replaced route lingers until its transition is done
    await tester.pumpAndSettle();
    await solve();

    await tester.pageBack();
    await settleReal(tester);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
    expect(find.textContaining('2/'), findsOneWidget);
  });

  testWidgets('the filters sheet stays reachable on a short screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2400, 1080);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.tune));
    await settleReal(tester);

    // landscape leaves no room for the whole sheet, it has to scroll
    await tester.ensureVisible(find.text('Reset'));
    await settleReal(tester);
    expect(find.text('Reset'), findsOneWidget);
  });

  testWidgets('leaving a ranked quick play puzzle burns the attempt', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Quick Play'));
    await settleReal(tester);
    await tester.tap(find.text('Ranked'));
    await settleReal(tester);

    // the rating is at stake, the back button must ask first
    await tester.binding.handlePopRoute();
    await settleReal(tester);
    expect(find.text('Leave this one?'), findsOneWidget);
    expect(find.textContaining('your rating moves'), findsOneWidget);
    await tester.tap(find.text('Leave'));
    await settleReal(tester);

    final rating = await tester.runAsync(() => user.rating());
    expect(rating, lessThan(15));
    final attempts = await tester.runAsync(() => user.allAttempts());
    expect(attempts!.length, 1);
    expect(attempts.single['solved'], 0);
  });

  testWidgets('cancelling keeps the ranked puzzle open', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Quick Play'));
    await settleReal(tester);
    await tester.tap(find.text('Ranked'));
    await settleReal(tester);

    await tester.binding.handlePopRoute();
    await settleReal(tester);
    await tester.tap(find.text('Cancel'));
    await settleReal(tester);

    expect(find.byType(GobanView), findsOneWidget);
    final attempts = await tester.runAsync(() => user.allAttempts());
    expect(attempts, isEmpty);
    expect(await tester.runAsync(() => user.rating()), 15);
  });

  testWidgets('leaving a training puzzle costs nothing', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Quick Play'));
    await settleReal(tester);
    await tester.tap(find.text('Training, no rating'));
    await settleReal(tester);

    await tester.binding.handlePopRoute();
    await settleReal(tester);

    expect(find.text('Leave this one?'), findsNothing);
    expect(find.text('Daily puzzles'), findsOneWidget);
    final attempts = await tester.runAsync(() => user.allAttempts());
    expect(attempts, isEmpty);
    expect(await tester.runAsync(() => user.rating()), 15);
  });

  testWidgets('a failed quick play puzzle can show its solution', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Quick Play'));
    await settleReal(tester);
    await tester.tap(find.text('Ranked'));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await settleReal(tester);

    int stones() =>
        tester.widget<GobanView>(find.byType(GobanView)).board.stones.length;
    final before = stones();
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    // the eye plays the first solution move at once
    await tester.pump();
    expect(stones(), greaterThan(before));
  });

  testWidgets('the browse solution replays from the start position', (
    tester,
  ) async {
    await openFirstPuzzle(tester);
    int stones() =>
        tester.widget<GobanView>(find.byType(GobanView)).board.stones.length;
    final initial = stones();

    // the corner solves this one, play away from it to fail
    Future<void> playAt(Offset spot) async {
      await tester.tapAt(spot);
      await tester.pump();
      await tester.tapAt(spot);
      await settleReal(tester);
    }

    await playAt(emptySpot(tester, col: 2, row: 2));
    expect(find.textContaining('Wrong'), findsOneWidget);
    // then a stone dropped in the sandbox on top of the failure
    await playAt(emptySpot(tester, col: 3, row: 3));
    expect(stones(), greaterThan(initial + 1));

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    // the board is rebuilt from the start, plus the first solution move
    await tester.pump();
    expect(stones(), initial + 1);
  });

  testWidgets('the sandbox after a replayed solution takes the next turn', (
    tester,
  ) async {
    await tester.runAsync(() => user.setRating(15));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PuzzleScreen(
          repo: repo,
          user: user,
          playlist: const [555005],
          mode: AttemptMode.browse,
        ),
      ),
    );
    await settleReal(tester);

    // fail without a refutation, so black put the last stone down
    final wrong = emptySpot(tester, col: 1, row: 3);
    await tester.tapAt(wrong);
    await tester.pump();
    await tester.tapAt(wrong);
    await settleReal(tester);
    expect(find.textContaining('Wrong'), findsOneWidget);

    int stones() =>
        tester.widget<GobanView>(find.byType(GobanView)).board.stones.length;

    // the eye rebuilds the board and plays the first solution move
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(stones(), 3);

    // the board takes no free stone in the middle of the line
    final free = emptySpot(tester, col: 4, row: 4);
    await tester.tapAt(free);
    await tester.pump();
    await tester.tapAt(free);
    await settleReal(tester);
    expect(stones(), 3);

    // one tap, one move, until the line is done and the button goes
    await tester.tap(find.byIcon(Icons.redo));
    await tester.pump();
    expect(stones(), 4);
    expect(find.byIcon(Icons.redo), findsNothing);

    // the replayed line ends on the white reply, black explores first
    expect(
      tester.widget<GobanView>(find.byType(GobanView)).toPlay,
      Stone.black,
    );
  });

  testWidgets('cancelling the leave dialog keeps the daily slot', (
    tester,
  ) async {
    await pumpApp(tester);
    // the tile only takes the tap once the daily draw is done
    for (
      var i = 0;
      i < 20 && find.textContaining('1/3').evaluate().isEmpty;
      i++
    ) {
      await tester.tap(find.byType(GobanView).first, warnIfMissed: false);
      await settleReal(tester);
    }

    await tester.binding.handlePopRoute();
    await settleReal(tester);
    await tester.tap(find.text('Cancel'));
    await settleReal(tester);

    // still on the puzzle, nothing recorded
    expect(find.textContaining('1/3'), findsOneWidget);
    final rating = await tester.runAsync(() => user.rating());
    expect(rating, 15);
  });

  testWidgets('the home points a fresh player at the tutorials', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Start here'), findsOneWidget);
  });

  testWidgets('the start here badge goes once something is solved', (
    tester,
  ) async {
    await tester.runAsync(() => user.recordAttempt(19357, solved: true));
    await pumpApp(tester);
    expect(find.text('Start here'), findsNothing);
  });

  testWidgets('locale fr translates the ui', (tester) async {
    appLocale.value = localeFor('fr');
    await pumpApp(tester);
    expect(find.text('Partie rapide'), findsOneWidget);
    expect(find.text('Apprendre'), findsOneWidget);
    expect(find.text('Quick Play'), findsNothing);
  });

  testWidgets('language fr translates the collection names', (tester) async {
    await tester.runAsync(
      () => user.setStringSetting(UserRepository.settingLanguage, 'fr'),
    );
    await pumpApp(tester);
    await tester.tap(find.text('Collections'));
    await settleReal(tester);

    // shown twice: once under recommended, once in the full list
    expect(find.text("Formes de base et déplacements d'Alex"), findsWidgets);
    expect(
      find.text("Alex's Basic Shapes and Motion Collection"),
      findsNothing,
    );

    // the puzzle list keeps the translated title
    await tester.tap(find.text("Formes de base et déplacements d'Alex").first);
    await settleReal(tester);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text("Formes de base et déplacements d'Alex"),
      ),
      findsOneWidget,
    );
  });

  testWidgets('language fr shows the translated description, english stays '
      'the fallback', (tester) async {
    await tester.runAsync(
      () => user.setStringSetting(UserRepository.settingLanguage, 'fr'),
    );
    await pumpApp(tester);
    await tester.tap(find.text('Learn'));
    await settleReal(tester);
    await tester.tap(find.text('Capturing Stones'));
    await settleReal(tester);
    await tester.tap(find.text('Capture in atari'));
    await settleReal(tester);

    expect(
      find.text("La pierre blanche n'a plus qu'une liberté."),
      findsOneWidget,
    );
    expect(find.text('The white stone has one liberty left.'), findsNothing);

    // the translate toggle brings the original back, then the translation
    await tester.tap(find.byIcon(Icons.translate));
    await tester.pump();
    expect(find.text('The white stone has one liberty left.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.translate));
    await tester.pump();
    expect(
      find.text("La pierre blanche n'a plus qu'une liberté."),
      findsOneWidget,
    );
  });

  testWidgets('undoing a ranked failure cannot win the rating back', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Quick Play'));
    await settleReal(tester);
    await tester.tap(find.text('Ranked'));
    await settleReal(tester);

    await tester.tap(find.byIcon(Icons.flag_outlined));
    await settleReal(tester);
    final afterFail = await tester.runAsync(() => user.rating());
    expect(afterFail, lessThan(15));

    // walk back into the puzzle and solve it: the rating must not move again
    await tester.tap(find.byIcon(Icons.undo));
    await settleReal(tester);
    final target = emptySpot(tester);
    await tester.tapAt(target);
    await tester.pump();
    await tester.tapAt(target);
    await settleReal(tester);

    expect(await tester.runAsync(() => user.rating()), afterFail);
  });

  testWidgets('training session never touches the rating', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Quick Play'));
    await settleReal(tester);

    await tester.tap(find.textContaining('Training'));
    await settleReal(tester);

    expect(find.textContaining('1/10'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.flag_outlined));
    await settleReal(tester);

    expect(find.textContaining('Wrong'), findsOneWidget);
    expect(await tester.runAsync(() => user.rating()), 15);
    final attempts = await tester.runAsync(() => user.db.query('attempts'));
    expect(attempts!.single['mode'], 'training');
  });
}
