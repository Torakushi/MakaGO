import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/puzzle_repository.dart';
import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/calibration.dart';
import 'package:makago/domain/quick_play.dart';

import 'fixtures/test_db.dart';

void main() {
  late PuzzleRepository puzzles;
  late UserRepository user;
  late QuickPlayPicker picker;

  setUp(() async {
    puzzles = PuzzleRepository(await openFixtureDb());
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
    picker = QuickPlayPicker(puzzles: puzzles, user: user, rng: Random(1));
  });

  tearDown(() => user.db.close());

  test('picks the puzzle closest to the rating', () async {
    final pick = await picker.next(15);
    expect(pick!.id, 91331);
  });

  test('a freshly solved puzzle leaves the pool, the window widens', () async {
    await user.recordAttempt(91331, solved: true);
    final pick = await picker.next(15);
    expect(pick, isNotNull);
    expect(pick!.id, isNot(91331));
  });

  test('a failed puzzle stays in the pool', () async {
    await user.recordAttempt(91331, solved: false);
    final pick = await picker.next(15);
    expect(pick!.id, 91331);
  });

  test('session exclusions are honored', () async {
    final pick = await picker.next(15, excluded: {91331});
    expect(pick, isNotNull);
    expect(pick!.id, isNot(91331));
  });

  test('empty pool returns null', () async {
    for (final id in [19357, 91331, 100569, 102435, 900001001]) {
      await user.recordAttempt(id, solved: true);
    }
    expect(await picker.next(15), isNull);
  });

  test('an old solved puzzle comes back only with spaced repetition on',
      () async {
    final old = DateTime.now()
        .subtract(const Duration(days: 8))
        .millisecondsSinceEpoch;
    await user.db.insert('progress', {
      'puzzle_id': 91331,
      'status': 'solved',
      'attempts': 1,
      'last_seen_at': old,
      'solved_at': old,
    });
    expect((await picker.next(15))!.id, 91331);

    await user.setBoolSetting(UserRepository.settingSpacedRepetition, false);
    final pick = await picker.next(15);
    expect(pick, isNotNull);
    expect(pick!.id, isNot(91331));
  });

  test('ogs rank 0 is quarantined, tutorial rank 0 is served', () async {
    final pick = await picker.next(0);
    expect(pick!.id, 900001001);
  });

  test('ogs rank 0 stays out once the tutorial is solved', () async {
    await user.recordAttempt(900001001, solved: true);
    final pick = await picker.next(0);
    expect(pick!.id, 100569);
  });

  test('a calibrated puzzle rating diverts the matchmaking', () async {
    await user.setPuzzleRating(91331, 5, 1);
    final calibrated = QuickPlayPicker(
      puzzles: puzzles,
      user: user,
      calibration: await Calibration.load(user),
      rng: Random(1),
    );
    final pick = await calibrated.next(15);
    expect(pick!.id, 102435);
  });
}
