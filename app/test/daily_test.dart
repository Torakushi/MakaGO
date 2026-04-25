import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/daily.dart';

import 'fixtures/test_db.dart';

void main() {
  sqfliteFfiInit();
  late PuzzleRepository puzzles;
  late UserRepository user;
  late DailyStore store;
  final monday = DateTime(2026, 8, 17, 9);

  setUp(() async {
    puzzles = PuzzleRepository(await openFixtureDb(extraRanked: true));
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    store = DailyStore(puzzles: puzzles, user: user);
  });

  tearDown(() => user.db.close());

  test('draws three distinct puzzles and keeps them all day', () async {
    final drawn = await store.load(monday, rating: 12);
    expect(drawn!.ids.toSet().length, 3);
    expect(drawn.states, everyElement(DailySlotState.pending));

    // the reload needs no rating, the kv answers
    final reread = await store.load(monday.add(const Duration(hours: 8)));
    expect(reread!.ids, drawn.ids);
  });

  test('a new day redraws and resets the slots', () async {
    final drawn = await store.load(monday, rating: 12);
    await store.record(drawn!, 0, DailySlotState.solved, monday);

    final tuesday = monday.add(const Duration(days: 1));
    final redrawn = await store.load(tuesday, rating: 12);
    expect(redrawn!.states, everyElement(DailySlotState.pending));
    expect(redrawn.day, isNot(drawn.day));
  });

  test('without a rating and without a draw there is no daily', () async {
    expect(await store.load(monday), isNull);
  });

  test('the streak counts full days and breaks on a hole', () async {
    var day = monday;
    var state = await store.load(day, rating: 12);
    for (var slot = 0; slot < 3; slot++) {
      state = await store.record(state!, slot, DailySlotState.failed, day);
    }
    expect(state!.streak, 1);

    // the next day continues the run
    day = day.add(const Duration(days: 1));
    state = await store.load(day, rating: 12);
    for (var slot = 0; slot < 3; slot++) {
      state = await store.record(state!, slot, DailySlotState.solved, day);
    }
    expect(state!.streak, 2);

    // a skipped day starts over
    day = day.add(const Duration(days: 2));
    state = await store.load(day, rating: 12);
    for (var slot = 0; slot < 3; slot++) {
      state = await store.record(state!, slot, DailySlotState.solved, day);
    }
    expect(state!.streak, 1);
  });

  test('two attempted slots leave the streak alone', () async {
    final drawn = await store.load(monday, rating: 12);
    var state = await store.record(drawn!, 0, DailySlotState.solved, monday);
    state = await store.record(state, 1, DailySlotState.failed, monday);
    expect(state.streak, 0);
    expect(state.allAttempted, isFalse);
  });
}
