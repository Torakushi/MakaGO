import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';
import 'package:makago/engine/katago_client.dart';
import 'package:makago/goban/goban_view.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/screens/free_board_screen.dart';

// answers every query at once: black winning, best move C3, whole board
// owned by black so every white stone reads dead
class AutoTransport implements KatagoTransport {
  final controller = StreamController<String>.broadcast();
  int queries = 0;
  int? lastVisits;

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
    lastVisits = json['maxVisits'] as int;
    final w = json['boardXSize'] as int;
    final h = json['boardYSize'] as int;
    controller.add(
      jsonEncode({
        'id': json['id'],
        'isDuringSearch': false,
        'rootInfo': {'winrate': 0.62, 'scoreLead': 3.2, 'visits': 203},
        'moveInfos': [
          {'move': 'C3', 'winrate': 0.62, 'scoreLead': 3.2, 'order': 0},
        ],
        'ownership': List.filled(w * h, 1.0),
      }),
    );
  }
}

// every query comes back as an engine error
class FailTransport implements KatagoTransport {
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
  late AutoTransport transport;

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    await user.setBoolSetting(UserRepository.settingTapDirect, true);
    await user.setBoolSetting(UserRepository.kvFreeIntroSeen, true);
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

  Future<void> pumpBoard(WidgetTester tester, {bool withClient = true}) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(
          user: user,
          testClient: withClient ? KatagoClient(transport) : null,
        ),
      ),
    );
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);
  }

  testWidgets('the first visit gets the sliding tour once', (tester) async {
    // the ffi db answers on a real isolate, unreachable without runAsync
    await tester.runAsync(
      () => user.setBoolSetting(UserRepository.kvFreeIntroSeen, false),
    );
    Future<void> pump() async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FreeBoardScreen(user: user),
        ),
      );
      await settleReal(tester);
    }

    await pump();
    expect(find.text('The free board'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await settleReal(tester);
    expect(find.text('Playing Maka'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await settleReal(tester);
    expect(find.text('The free board'), findsNothing);

    // a fresh screen stays quiet, the tour was seen
    await tester.pumpWidget(const SizedBox());
    await pump();
    expect(find.text('The free board'), findsNothing);
    // the help icon brings it back on demand
    await tester.tap(find.byIcon(Icons.help_outline));
    await settleReal(tester);
    expect(find.text('The free board'), findsOneWidget);
  });

  testWidgets('without an engine the analyse button does not exist', (
    tester,
  ) async {
    await pumpBoard(tester, withClient: false);
    expect(find.text('Analyse'), findsNothing);
  });

  testWidgets('the analyse toggle shows the panel and the move marks', (
    tester,
  ) async {
    await pumpBoard(tester);
    await tester.tap(find.text('Analyse'));
    await settleReal(tester);

    expect(find.textContaining('62%'), findsOneWidget);
    expect(find.textContaining('B+3.2'), findsOneWidget);
    final goban = tester.widget<GobanView>(find.byType(GobanView));
    expect(goban.marks, hasLength(1));
    expect(goban.marks.single.symbol, 'A');

    // off again: panel and marks gone
    await tester.tap(find.text('Analyse'));
    await settleReal(tester);
    expect(find.textContaining('62%'), findsNothing);
    expect(tester.widget<GobanView>(find.byType(GobanView)).marks, isEmpty);
  });

  testWidgets('a played move re-queries the engine', (tester) async {
    await pumpBoard(tester);
    await tester.tap(find.text('Analyse'));
    await settleReal(tester);
    final before = transport.queries;

    await tester.tap(find.byType(GobanView));
    await settleReal(tester);
    expect(transport.queries, greaterThan(before));
  });

  testWidgets('the ai marks the white stones dead on a black board', (
    tester,
  ) async {
    await pumpBoard(tester);
    final goban = find.byType(GobanView);
    final centre = tester.getCenter(goban);
    await tester.tapAt(centre);
    await settleReal(tester);
    await tester.tapAt(centre.translate(60, 0));
    await settleReal(tester);

    await tester.tap(find.text('Pass'));
    await settleReal(tester);
    await tester.tap(find.text('Pass'));
    await settleReal(tester);

    await tester.tap(find.text('Mark dead stones (AI)'));
    await settleReal(tester);

    final view = tester.widget<GobanView>(goban);
    final whites = view.board.stones.entries
        .where((e) => e.value.name == 'white')
        .map((e) => e.key);
    expect(whites, isNotEmpty);
    expect(view.dimmed, containsAll(whites));
    final blacks = view.board.stones.entries
        .where((e) => e.value.name == 'black')
        .map((e) => e.key);
    expect(view.dimmed.intersection(blacks.toSet()), isEmpty);
  });

  testWidgets('the depth picker on the board saves and re-queries', (
    tester,
  ) async {
    await pumpBoard(tester);
    await tester.tap(find.text('Analyse'));
    await settleReal(tester);
    expect(transport.lastVisits, 200);

    await tester.tap(find.text('Fast'));
    await settleReal(tester);
    expect(transport.lastVisits, 50);
    final depth = await tester.runAsync(
      () => user.stringSetting(UserRepository.settingAnalysisDepth),
    );
    expect(depth, 'fast');
  });

  testWidgets('the first query is recorded as the benchmark', (tester) async {
    await pumpBoard(tester);
    await tester.tap(find.text('Analyse'));
    await settleReal(tester);

    final bench = await tester.runAsync(
      () => user.stringSetting(UserRepository.kvAnalysisBench),
    );
    expect(bench, isNotNull);
    // the fake replies at once, so the fast default must not have fired
    final depth = await tester.runAsync(
      () => user.stringSetting(UserRepository.settingAnalysisDepth),
    );
    expect(depth, isNull);
  });

  testWidgets('an engine error stops the analysis with a message', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(
          user: user,
          testClient: KatagoClient(FailTransport()),
        ),
      ),
    );
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);

    await tester.tap(find.text('Analyse'));
    await settleReal(tester);
    expect(find.text('The analysis engine stopped'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });

  testWidgets('the ai dead marking survives an engine error', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(
          user: user,
          testClient: KatagoClient(FailTransport()),
        ),
      ),
    );
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);

    await tester.tap(find.byType(GobanView));
    await settleReal(tester);
    await tester.tap(find.text('Pass'));
    await settleReal(tester);
    await tester.tap(find.text('Pass'));
    await settleReal(tester);
    await tester.tap(find.text('Mark dead stones (AI)'));
    await settleReal(tester);
    expect(tester.widget<GobanView>(find.byType(GobanView)).dimmed, isEmpty);
  });

  testWidgets('pass and undo re-query while the analysis is on', (
    tester,
  ) async {
    await pumpBoard(tester);
    await tester.tap(find.text('Analyse'));
    await settleReal(tester);
    final before = transport.queries;

    await tester.tap(find.text('Pass'));
    await settleReal(tester);
    expect(transport.queries, before + 1);

    await tester.tap(find.text('Undo'));
    await settleReal(tester);
    expect(transport.queries, before + 2);
  });

  testWidgets('the new game button closes the board', (tester) async {
    await pumpBoard(tester);
    await tester.tap(find.byIcon(Icons.restart_alt));
    await settleReal(tester);
    expect(find.byType(GobanView), findsNothing);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
  });

  testWidgets('the tour builds every page to the end', (tester) async {
    await tester.runAsync(
      () => user.setBoolSetting(UserRepository.kvFreeIntroSeen, false),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(user: user),
      ),
    );
    await settleReal(tester);
    expect(find.text('The free board'), findsOneWidget);
    for (var i = 0; i < 10 && find.text('Next').evaluate().isNotEmpty; i++) {
      await tester.tap(find.text('Next'));
      await settleReal(tester);
    }
    // the last page closes the sheet from the same button
    await tester.tap(find.text("Let's go!"));
    await settleReal(tester);
    expect(find.text('The free board'), findsNothing);
  });

  testWidgets('a missing network opens the download sheet everywhere', (
    tester,
  ) async {
    // real file work never completes inside the fake test zone
    final docs = await tester.runAsync(
      () => Directory.systemTemp.createTemp('makago-docs'),
    );
    final bad = File('${docs!.path}/random.bin.gz');
    await tester.runAsync(() => bad.writeAsBytes(List.filled(64, 7)));
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => docs.path,
        );
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/file_selector'),
          (call) async => [bad.path],
        );
    addTearDown(() async {
      await docs.delete(recursive: true);
      TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            null,
          );
      TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/file_selector'),
            null,
          );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: FreeBoardScreen(
          user: user,
          testClient: KatagoClient(transport),
          testNetworkMissing: true,
        ),
      ),
    );
    await settleReal(tester);

    // starting against Maka needs the file, the sheet explains
    await tester.ensureVisible(find.text('Maka'));
    await tester.tap(find.text('Maka'));
    await settleReal(tester);
    await tester.ensureVisible(find.byIcon(Icons.play_arrow));
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);
    expect(find.byType(GobanView), findsNothing);
    expect(find.byIcon(Icons.file_open_outlined), findsOneWidget);

    // importing a wrong file from the sheet is refused by the sha check
    await tester.tap(find.byIcon(Icons.file_open_outlined));
    await settleReal(tester);
    expect(
      find.text('This file is not a MakaGO analysis network'),
      findsOneWidget,
    );

    // the analyse toggle of a running two player game reopens it
    await tester.ensureVisible(find.text('Two players'));
    await tester.tap(find.text('Two players'));
    await settleReal(tester);
    await tester.tap(find.byIcon(Icons.play_arrow));
    await settleReal(tester);
    await tester.tap(find.text('Analyse'));
    await settleReal(tester);
    expect(find.byIcon(Icons.file_open_outlined), findsOneWidget);
  });
}
