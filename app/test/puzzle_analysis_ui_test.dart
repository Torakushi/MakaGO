import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/daily.dart';
import 'package:makago/engine/katago_client.dart';
import 'package:makago/engine/puzzle_analysis.dart';
import 'package:makago/goban/goban_view.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/screens/puzzle_screen.dart';
import 'package:makago/screens/quick_play_screen.dart';

import 'fixtures/test_db.dart';

// answers every query at once: black winning, best move C3
class AutoTransport implements KatagoTransport {
  final controller = StreamController<String>.broadcast();
  int queries = 0;
  Map<String, dynamic>? lastQuery;

  @override
  Future<void> start() async {}

  @override
  Stream<String> get lines => controller.stream;

  @override
  void kill() {}

  @override
  void send(String line) {
    final json = jsonDecode(line) as Map<String, dynamic>;
    if (json.containsKey('action')) return;
    queries++;
    lastQuery = json;
    controller.add(
      jsonEncode({
        'id': json['id'],
        'isDuringSearch': false,
        'rootInfo': {'winrate': 0.62, 'scoreLead': 3.2, 'visits': 203},
        'moveInfos': [
          {'move': 'C3', 'winrate': 0.62, 'scoreLead': 3.2, 'order': 0},
        ],
      }),
    );
  }
}

// every query is an engine error
class ErrorTransport implements KatagoTransport {
  final controller = StreamController<String>.broadcast();

  @override
  Future<void> start() async {}

  @override
  Stream<String> get lines => controller.stream;

  @override
  void kill() {}

  @override
  void send(String line) {
    final json = jsonDecode(line) as Map<String, dynamic>;
    if (json.containsKey('action')) return;
    controller.add(jsonEncode({'id': json['id'], 'error': 'no such model'}));
  }
}

void main() {
  sqfliteFfiInit();
  late PuzzleRepository repo;
  late UserRepository user;
  late AutoTransport transport;

  setUpAll(() async {
    repo = PuzzleRepository(await openFixtureDb());
  });

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await user.setBoolSetting(UserRepository.settingTapDirect, true);
    transport = AutoTransport();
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
    var region = view.board.regionOfInterest();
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

  Future<void> pumpPuzzle(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PuzzleScreen(
          repo: repo,
          user: user,
          playlist: const [19357],
          analysisClient: KatagoClient(transport),
        ),
      ),
    );
    await settleReal(tester);
  }

  testWidgets('the analyse toggle reads the sandbox position', (tester) async {
    await pumpPuzzle(tester);
    // nothing before the result
    expect(find.byIcon(Icons.insights), findsNothing);

    // the correct move sits on the corner of the region
    await tester.tapAt(spotAt(tester, col: 0, row: 0));
    await settleReal(tester);
    expect(find.textContaining('Solved'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.insights));
    await settleReal(tester);
    expect(transport.queries, 1);
    expect(find.textContaining('62%'), findsOneWidget);
    final marks = tester
        .widget<GobanView>(find.byType(GobanView))
        .marks
        .map((m) => m.symbol);
    expect(marks, contains('A'));

    // the query is fenced to the stones region, both colors avoid outside
    final avoid = transport.lastQuery!['avoidMoves'] as List;
    expect(avoid, hasLength(2));
    expect((avoid.first as Map)['moves'], isNotEmpty);

    // exploring re-queries on the new position
    await tester.tapAt(spotAt(tester, col: 4, row: 4));
    await settleReal(tester);
    expect(transport.queries, 2);

    // off clears the reading
    await tester.tap(find.byIcon(Icons.insights));
    await tester.pump();
    expect(find.textContaining('62%'), findsNothing);
  });

  test('without an engine the analyzer reports unavailable', () async {
    final analyzer = PuzzleAnalysis();
    await analyzer.init();
    expect(analyzer.available, isFalse);
    expect(analyzer.gone(), isTrue);
    analyzer.dispose();
  });

  testWidgets('walking back into the puzzle stops the reading', (tester) async {
    await pumpPuzzle(tester);
    // the flagged wrong move ends the puzzle at once
    await tester.tapAt(spotAt(tester, col: 0, row: 1));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.insights));
    await settleReal(tester);
    expect(find.textContaining('62%'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.undo));
    await settleReal(tester);
    expect(find.textContaining('62%'), findsNothing);
    expect(transport.queries, 1);
  });

  testWidgets('the hide button on the result stores the puzzle', (
    tester,
  ) async {
    await pumpPuzzle(tester);
    await tester.tapAt(spotAt(tester, col: 0, row: 0));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.block));
    await settleReal(tester);
    expect(await tester.runAsync(() => user.hiddenPuzzles()), {19357});
    await tester.tap(find.byIcon(Icons.block));
    await settleReal(tester);
    expect(await tester.runAsync(() => user.hiddenPuzzles()), isEmpty);
  });

  testWidgets('undoing a sandbox stone re-queries', (tester) async {
    await pumpPuzzle(tester);
    await tester.tapAt(spotAt(tester, col: 0, row: 0));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.insights));
    await settleReal(tester);
    expect(transport.queries, 1);

    await tester.tapAt(spotAt(tester, col: 4, row: 4));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.undo));
    await settleReal(tester);
    expect(transport.queries, 3);
  });

  testWidgets('an engine error turns the toggle back off', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PuzzleScreen(
          repo: repo,
          user: user,
          playlist: const [19357],
          analysisClient: KatagoClient(ErrorTransport()),
        ),
      ),
    );
    await settleReal(tester);
    await tester.tapAt(spotAt(tester, col: 0, row: 0));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.insights));
    await settleReal(tester);
    expect(find.text('The analysis engine stopped'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  group('quick play', () {
    Future<void> pumpDaily(
      WidgetTester tester, {
      KatagoTransport? failing,
    }) async {
      await tester.runAsync(() async {
        await user.setRating(15);
        await user.setStringSetting(
          UserRepository.kvDailyDate,
          dayKey(DateTime.now()),
        );
        await user.setStringSetting(
          UserRepository.kvDailyIds,
          '19357,19357,19357',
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
          home: QuickPlayScreen(
            repo: repo,
            user: user,
            dailyIds: const [19357, 19357, 19357],
            analysisClient: KatagoClient(failing ?? transport),
          ),
        ),
      );
      await settleReal(tester);
    }

    testWidgets('the toggle reads the result and follows the sandbox', (
      tester,
    ) async {
      await pumpDaily(tester);
      expect(find.byIcon(Icons.insights), findsNothing);

      await tester.tapAt(spotAt(tester, col: 0, row: 0));
      await settleReal(tester);
      expect(find.textContaining('Solved'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.insights));
      await settleReal(tester);
      expect(transport.queries, 1);
      expect(find.textContaining('62%'), findsOneWidget);
      final marks = tester
          .widget<GobanView>(find.byType(GobanView))
          .marks
          .map((m) => m.symbol);
      expect(marks, contains('A'));

      await tester.tapAt(spotAt(tester, col: 4, row: 4));
      await settleReal(tester);
      expect(transport.queries, 2);
      await tester.tap(find.byIcon(Icons.undo));
      await settleReal(tester);
      expect(transport.queries, 3);

      await tester.tap(find.byIcon(Icons.insights));
      await tester.pump();
      expect(find.textContaining('62%'), findsNothing);
    });

    testWidgets('retry and the back-into-the-puzzle undo stop it', (
      tester,
    ) async {
      await pumpDaily(tester);
      await tester.tapAt(spotAt(tester, col: 0, row: 1));
      await settleReal(tester);
      await tester.tap(find.byIcon(Icons.insights));
      await settleReal(tester);
      expect(find.textContaining('62%'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.undo));
      await settleReal(tester);
      expect(find.textContaining('62%'), findsNothing);

      await tester.tapAt(spotAt(tester, col: 0, row: 1));
      await settleReal(tester);
      await tester.tap(find.byIcon(Icons.insights));
      await settleReal(tester);
      await tester.tap(find.byIcon(Icons.replay));
      await settleReal(tester);
      expect(find.textContaining('62%'), findsNothing);
    });

    testWidgets('an engine error turns the toggle back off', (tester) async {
      await pumpDaily(tester, failing: ErrorTransport());
      await tester.tapAt(spotAt(tester, col: 0, row: 0));
      await settleReal(tester);
      await tester.tap(find.byIcon(Icons.insights));
      await settleReal(tester);
      expect(find.text('The analysis engine stopped'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    });
  });
}
