import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
import 'package:makago/engine/katago_client.dart';
import 'package:makago/l10n/app_localizations.dart';
import 'package:makago/screens/settings_screen.dart';

import 'fixtures/test_db.dart';

// answers every query at once, so the benchmark measures almost nothing
class AutoTransport implements KatagoTransport {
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
    controller.add(
      jsonEncode({
        'id': json['id'],
        'isDuringSearch': false,
        'rootInfo': {'winrate': 0.5, 'scoreLead': 0.0, 'visits': 200},
        'moveInfos': [
          {'move': 'C3', 'winrate': 0.5, 'scoreLead': 0.0, 'order': 0},
        ],
      }),
    );
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late PuzzleRepository repo;
  late UserRepository user;
  late Directory docs;
  String? pickedFile;

  setUpAll(() async {
    repo = PuzzleRepository(await openFixtureDb());
  });

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    docs = await Directory.systemTemp.createTemp('makago-docs');
    pickedFile = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => docs.path,
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/file_selector'),
      (call) async => pickedFile == null ? null : [pickedFile],
    );
  });

  tearDown(() async {
    await user.db.close();
    await docs.delete(recursive: true);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/file_selector'),
      null,
    );
  });

  Future<void> settleReal(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(WidgetTester tester, {KatagoClient? client}) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsScreen(repo: repo, user: user, testClient: client),
      ),
    );
    await settleReal(tester);
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder, 200);
    await tester.pump();
  }

  testWidgets('without a network the import tiles show', (tester) async {
    await pump(tester);
    await scrollTo(tester, find.text('Import the analysis network'));
    expect(find.text('Get the analysis network'), findsOneWidget);
    expect(find.text('Recommended depth'), findsNothing);
  });

  testWidgets('a cancelled picker changes nothing', (tester) async {
    await pump(tester);
    final tile = find.text('Import the analysis network');
    await scrollTo(tester, tile);
    await tester.tap(tile);
    await settleReal(tester);
    expect(
      find.text('This file is not a MakaGO analysis network'),
      findsNothing,
    );
  });

  testWidgets('a wrong file is refused by the sha check', (tester) async {
    // real file writes never complete inside the fake test zone
    final bad = File('${docs.path}/random.bin.gz');
    await tester.runAsync(() => bad.writeAsBytes(List.filled(64, 7)));
    pickedFile = bad.path;

    await pump(tester);
    final tile = find.text('Import the analysis network');
    await scrollTo(tester, tile);
    await tester.tap(tile);
    await settleReal(tester);
    expect(
      find.text('This file is not a MakaGO analysis network'),
      findsOneWidget,
    );
  });

  testWidgets('the installed network shows and remove deletes it', (
    tester,
  ) async {
    final net = File('${docs.path}/katago-net-b6.bin.gz');
    await tester.runAsync(() => net.writeAsBytes(List.filled(16, 1)));

    await pump(tester);
    await scrollTo(tester, find.text('katago-net-b6.bin.gz'));
    expect(find.text('Recommended depth'), findsOneWidget);
    expect(find.text('Import the analysis network'), findsNothing);

    await tester.tap(find.byTooltip('Remove'));
    await settleReal(tester);
    expect(net.existsSync(), isFalse);
    expect(find.text('Analysis network removed'), findsOneWidget);
    await scrollTo(tester, find.text('Import the analysis network'));
  });

  testWidgets('the benchmark stores the depth it measured', (tester) async {
    final net = File('${docs.path}/katago-net-b6.bin.gz');
    await tester.runAsync(() => net.writeAsBytes(List.filled(16, 1)));

    await pump(tester, client: KatagoClient(AutoTransport()));
    final tile = find.text('Recommended depth');
    await scrollTo(tester, tile);
    await tester.tap(tile);
    await settleReal(tester);

    // an instant reply reads as a fast phone, the deep level
    expect(
      await tester.runAsync(
        () => user.stringSetting(UserRepository.settingAnalysisDepth),
      ),
      'deep',
    );
    expect(
      await tester.runAsync(
        () => user.stringSetting(UserRepository.kvAnalysisBench),
      ),
      isNotNull,
    );
    expect(find.textContaining('Analysis depth set to Deep'), findsOneWidget);
  });

  testWidgets('the depth dropdown writes the setting', (tester) async {
    await pump(tester);
    final tile = find.widgetWithText(ListTile, 'Analysis depth');
    await scrollTo(tester, tile);
    await tester.tap(
      find.descendant(of: tile, matching: find.byType(DropdownButton<String>)),
    );
    await settleReal(tester);
    await tester.tap(find.text('Fast').last);
    await settleReal(tester);
    expect(
      await tester.runAsync(
        () => user.stringSetting(UserRepository.settingAnalysisDepth),
      ),
      'fast',
    );
  });
}
