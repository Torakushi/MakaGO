import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/calibration.dart';

void main() {
  sqfliteFfiInit();

  late UserRepository user;

  setUp(() async {
    user = await UserRepository.open(
      dbFactory: databaseFactoryFfi,
      dbPath: inMemoryDatabasePath,
    );
  });

  tearDown(() => user.db.close());

  test(
    'effective rank starts at the label and follows the stored rating',
    () async {
      final cal = await Calibration.load(user);
      expect(cal.effectiveRank(puzzleId: 1, collectionId: 10, rank: 18), 18);

      await user.setPuzzleRating(1, 12.5, 3);
      final reloaded = await Calibration.load(user);
      expect(
        reloaded.effectiveRank(puzzleId: 1, collectionId: 10, rank: 18),
        12.5,
      );
    },
  );

  test('a solve pushes the puzzle down and the collection bias down', () async {
    final cal = await Calibration.load(user);
    await cal.recordRankedResult(
      puzzleId: 1,
      collectionId: 10,
      rank: 18,
      playerRating: 14,
      solved: true,
    );

    final eff = cal.effectiveRank(puzzleId: 1, collectionId: 10, rank: 18);
    expect(eff, lessThan(18));
    expect(cal.bias(10), lessThan(0));

    final unseen = cal.effectiveRank(puzzleId: 2, collectionId: 10, rank: 18);
    expect(unseen, lessThan(18));
    expect(unseen, greaterThan(eff));
  });

  test('a fail pushes the puzzle up', () async {
    final cal = await Calibration.load(user);
    await cal.recordRankedResult(
      puzzleId: 1,
      collectionId: 10,
      rank: 18,
      playerRating: 22,
      solved: false,
    );
    expect(
      cal.effectiveRank(puzzleId: 1, collectionId: 10, rank: 18),
      greaterThan(18),
    );
    expect(cal.bias(10), greaterThan(0));
  });

  test('a fast solve drops the puzzle more than a slow one', () async {
    final cal = await Calibration.load(user);
    await cal.recordRankedResult(
      puzzleId: 1,
      collectionId: 10,
      rank: 18,
      playerRating: 18,
      solved: true,
      durationMs: 5000,
    );
    await cal.recordRankedResult(
      puzzleId: 2,
      collectionId: 11,
      rank: 18,
      playerRating: 18,
      solved: true,
      durationMs: 300000,
    );
    final fast = cal.effectiveRank(puzzleId: 1, collectionId: 10, rank: 18);
    final slow = cal.effectiveRank(puzzleId: 2, collectionId: 11, rank: 18);
    expect(fast, lessThan(slow));
  });

  test('updates survive a reload', () async {
    final cal = await Calibration.load(user);
    await cal.recordRankedResult(
      puzzleId: 1,
      collectionId: 10,
      rank: 18,
      playerRating: 14,
      solved: true,
    );
    final before = cal.effectiveRank(puzzleId: 1, collectionId: 10, rank: 18);

    final reloaded = await Calibration.load(user);
    expect(
      reloaded.effectiveRank(puzzleId: 1, collectionId: 10, rank: 18),
      before,
    );
    expect(reloaded.bias(10), cal.bias(10));
  });
}
