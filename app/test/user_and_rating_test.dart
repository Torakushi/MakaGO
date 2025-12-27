import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:makago/data/user_repository.dart';
import 'package:makago/domain/rating.dart';

void main() {
  group('rating', () {
    test('solving above your level earns more', () {
      final easy = updatedRating(15, 10, solved: true) - 15;
      final hard = updatedRating(15, 20, solved: true) - 15;
      expect(hard, greaterThan(easy));
      expect(easy, greaterThan(0));
    });

    test('failing below your level costs more', () {
      final easy = 15 - updatedRating(15, 10, solved: false);
      final hard = 15 - updatedRating(15, 20, solved: false);
      expect(easy, greaterThan(hard));
    });

    test('a hint halves the gain', () {
      final full = updatedRating(15, 15, solved: true) - 15;
      final hinted = updatedRating(15, 15, solved: true, hintUsed: true) - 15;
      expect(hinted, closeTo(full / 2, 1e-9));
    });

    test('rating stays on the scale', () {
      expect(updatedRating(0.1, 0, solved: false), greaterThanOrEqualTo(0));
      expect(updatedRating(37.9, 38, solved: true), lessThanOrEqualTo(38));
    });

    test('labels', () {
      expect(rankLabel(0), '30k');
      expect(rankLabel(29), '1k');
      expect(rankLabel(30), '1d');
      expect(ratingLabel(17.6), '~12k');
    });
  });

  group('user repository', () {
    late UserRepository user;

    setUp(() async {
      sqfliteFfiInit();
      user = await UserRepository.open(
        dbFactory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
    });

    test('rating is null before onboarding, then persists', () async {
      expect(await user.rating(), isNull);
      await user.setRating(15);
      expect(await user.rating(), 15);
    });

    test('attempts accumulate, solved is sticky', () async {
      await user.recordAttempt(42, solved: false);
      var p = await user.progressOf(42);
      expect(p!.status, ProgressStatus.failed);
      expect(p.attempts, 1);

      await user.recordAttempt(42, solved: true);
      p = await user.progressOf(42);
      expect(p!.status, ProgressStatus.solved);
      expect(p.attempts, 2);
      expect(p.solvedAt, isNotNull);

      await user.recordAttempt(42, solved: false);
      p = await user.progressOf(42);
      expect(p!.status, ProgressStatus.solved);
      expect(p.attempts, 3);
    });
  });
}
