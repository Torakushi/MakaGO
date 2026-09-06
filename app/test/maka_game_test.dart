import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';
import 'package:makago/engine/katago_client.dart';
import 'package:makago/goban/goban_view.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/screens/free_board_screen.dart';

// point mode answers every bot query with one free corner point, pass
// mode only offers pass. Ownership is all black
class GameTransport implements KatagoTransport {
  final controller = StreamController<String>.broadcast();
  final bool passOnly;
  final bool hold;
  final _held = <String>[];
  int queries = 0;

  GameTransport({this.passOnly = false, this.hold = false});

  void release() {
    for (final line in _held) {
      controller.add(line);
    }
    _held.clear();
  }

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
    final w = json['boardXSize'] as int;
    final h = json['boardYSize'] as int;
    final policy = List<double>.filled(w * h + 1, -1.0);
    if (passOnly) {
      policy[w * h] = 1.0;
    } else {
      // a free corner point, far from the test taps in the centre
      final taken = (json['initialStones'] as List)
          .map((s) => (s as List)[1])
          .toSet();
      for (final v in ['A1', 'B1', 'C1', 'D1', 'E1']) {
        if (!taken.contains(v)) {
          final p = parseGtpVertex(v, h)!;
          policy[p.y * w + p.x] = 1.0;
          break;
        }
      }
    }
    final reply = jsonEncode({
      'id': json['id'],
      'isDuringSearch': false,
      'rootInfo': {'winrate': 0.5, 'scoreLead': 0.0, 'visits': 8},
      'moveInfos': const [],
      'ownership': List.filled(w * h, 1.0),
      'policy': policy,
    });
    hold ? _held.add(reply) : controller.add(reply);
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
  late UserRepository user;

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await user.setBoolSetting(UserRepository.settingTapDirect, true);
    await user.setBoolSetting(UserRepository.kvFreeIntroSeen, true);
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

  Future<void> pumpVsBot(
    WidgetTester tester,
    KatagoTransport transport, {
    bool friendly = false,
    bool playWhite = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(user: user, testClient: KatagoClient(transport)),
      ),
    );
    await settleReal(tester);
    await tester.ensureVisible(find.text('Maka'));
    await tester.tap(find.text('Maka'));
    await settleReal(tester);
    if (playWhite) {
      await tester.ensureVisible(find.text('White'));
      await tester.tap(find.text('White'));
      await settleReal(tester);
    }
    if (friendly) {
      await tester.ensureVisible(find.text('Friendly game'));
      await tester.tap(find.text('Friendly game'));
      await settleReal(tester);
    }
    await tester.ensureVisible(find.byIcon(Icons.play_arrow));
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);
  }

  testWidgets('the bot answers the player move with a stone', (tester) async {
    final transport = GameTransport();
    await pumpVsBot(tester, transport);

    final goban = find.byType(GobanView);
    await tester.tapAt(tester.getCenter(goban));
    await settleReal(tester);

    final stones = tester.widget<GobanView>(goban).board.stones;
    expect(stones, hasLength(2));
    expect(transport.queries, 1);
  });

  testWidgets('undo takes the exchange back and warns once', (tester) async {
    final transport = GameTransport();
    await pumpVsBot(tester, transport);
    final goban = find.byType(GobanView);
    await tester.tapAt(tester.getCenter(goban));
    await settleReal(tester);
    expect(tester.widget<GobanView>(goban).board.stones, hasLength(2));

    // cancel first: the dialog asks before anything moves
    await tester.tap(find.text('Undo'));
    await settleReal(tester);
    expect(find.textContaining('no longer count'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settleReal(tester);
    expect(tester.widget<GobanView>(goban).board.stones, hasLength(2));

    await tester.tap(find.text('Undo'));
    await settleReal(tester);
    await tester.tap(find.text('Continue'));
    await settleReal(tester);
    expect(tester.widget<GobanView>(goban).board.stones, isEmpty);

    // second undoable exchange, the question is settled
    await tester.tapAt(tester.getCenter(goban));
    await settleReal(tester);
    await tester.tap(find.text('Undo'));
    await settleReal(tester);
    expect(find.textContaining('no longer count'), findsNothing);
    expect(tester.widget<GobanView>(goban).board.stones, isEmpty);
  });

  testWidgets('undoing her opening move makes her play again', (tester) async {
    final transport = GameTransport();
    await pumpVsBot(tester, transport, playWhite: true);
    final goban = find.byType(GobanView);
    expect(tester.widget<GobanView>(goban).board.stones, hasLength(1));

    await tester.tap(find.text('Undo'));
    await settleReal(tester);
    await tester.tap(find.text('Continue'));
    await settleReal(tester);

    expect(tester.widget<GobanView>(goban).board.stones, hasLength(1));
    expect(transport.queries, 2);
  });

  testWidgets('the player controls freeze while maka thinks', (tester) async {
    final transport = GameTransport(hold: true);
    await pumpVsBot(tester, transport);
    final goban = find.byType(GobanView);
    await tester.tapAt(tester.getCenter(goban));
    await settleReal(tester);

    bool enabled(String label) =>
        tester
            .widget<OutlinedButton>(
              find.ancestor(
                of: find.text(label),
                matching: find.byType(OutlinedButton),
              ),
            )
            .onPressed !=
        null;
    expect(find.text('Maka is thinking…'), findsOneWidget);
    expect(enabled('Undo'), isFalse);
    expect(enabled('Pass'), isFalse);
    expect(enabled('Analyse'), isFalse);

    transport.release();
    await settleReal(tester);
    expect(tester.widget<GobanView>(goban).board.stones, hasLength(2));
    expect(enabled('Undo'), isTrue);
    expect(enabled('Pass'), isTrue);
  });

  testWidgets('a finished serious game moves the ladder', (tester) async {
    final transport = GameTransport(passOnly: true);
    await pumpVsBot(tester, transport);

    // player passes, the bot passes back, the engine scores the empty
    // board for white (komi), so maka wins and steps down 15 -> 14
    await tester.tap(find.text('Pass'));
    await settleReal(tester);
    await settleReal(tester);

    expect(find.text('Game over. Tap groups to mark them dead.'), findsOne);
    final rating = await tester.runAsync(
      () => user.stringSetting(UserRepository.kvMakaRating),
    );
    expect(rating, '14.0');
    final games = await tester.runAsync(
      () => user.stringSetting(UserRepository.kvMakaGames),
    );
    expect(games, '1');
  });

  testWidgets('a friendly game leaves the ladder alone', (tester) async {
    final transport = GameTransport(passOnly: true);
    await pumpVsBot(tester, transport, friendly: true);

    await tester.tap(find.text('Pass'));
    await settleReal(tester);
    await settleReal(tester);

    final rating = await tester.runAsync(
      () => user.stringSetting(UserRepository.kvMakaRating),
    );
    expect(rating, isNull);
  });

  testWidgets('analysing a serious game asks before dropping her level', (
    tester,
  ) async {
    final transport = GameTransport();
    await pumpVsBot(tester, transport);

    await tester.tap(find.text('Analyse'));
    await settleReal(tester);
    expect(find.textContaining('no longer count'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settleReal(tester);
    expect(find.textContaining('%'), findsNothing);

    // confirming turns the analysis on, and the question stays settled
    await tester.tap(find.text('Analyse'));
    await settleReal(tester);
    await tester.tap(find.text('Continue'));
    await settleReal(tester);
    expect(find.textContaining('%'), findsOneWidget);
  });

  testWidgets('a bot query error surfaces and frees the board', (tester) async {
    final transport = ErrorTransport();
    await pumpVsBot(tester, transport);

    final goban = find.byType(GobanView);
    await tester.tapAt(tester.getCenter(goban));
    await settleReal(tester);
    expect(find.text('The analysis engine stopped'), findsOneWidget);
    // her turn failed, the player stone is alone on the board
    expect(tester.widget<GobanView>(goban).board.stones, hasLength(1));
  });

  testWidgets('the random colour still starts a game', (tester) async {
    final transport = GameTransport();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(user: user, testClient: KatagoClient(transport)),
      ),
    );
    await settleReal(tester);
    await tester.ensureVisible(find.text('Maka'));
    await tester.tap(find.text('Maka'));
    await settleReal(tester);
    await tester.ensureVisible(find.text('Random'));
    await tester.tap(find.text('Random'));
    await settleReal(tester);
    await tester.ensureVisible(find.byIcon(Icons.play_arrow));
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);
    expect(find.byType(GobanView), findsOneWidget);
  });
}
